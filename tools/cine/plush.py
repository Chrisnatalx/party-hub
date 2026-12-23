"""Modela los peluches: cuerpo, cabeza, orejas y cola fundidos en una sola piel (campos de
distancia), con la ropa y los ojos aparte. Todo propio, sin originales.
Uso: python3 plush.py CARPETA_DE_SALIDA   (después: tools/cine/plush.gd los pasa a mallas de Godot)

Por vértice: posición, normal, color (sRGB) y alfa = brillo propio, UV y UV2 = (clase, metal).
Clase: .90 pelo · .95 cola · .80 tela que toma el color de la persona · .82 tela propia ·
.14 ojo (UV = lugar en el ojo) · otra cosa = aspereza."""
import sys, json
import numpy as np
from skimage import measure
out = sys.argv[1]
V = lambda *a: np.array(a, np.float64)
def rgb(h, k=0.0, to=(1, 1, 1)):
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]); return c * (1 - k) + np.array(to) * k
CREAM = tuple(rgb('fff4e2'))

# ---- formas
def ball(c, r):
    c, r = V(*c), V(*r)
    def f(p):
        q = p - c; k0 = np.linalg.norm(q / r, axis=1); k1 = np.linalg.norm(q / (r * r), axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
    return f
def cone(a, b, ra, rb):
    a, b = V(*a), V(*b); ab = b - a; L = ab @ ab
    def f(p):
        t = np.clip((p - a) @ ab / L, 0, 1); return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)
    return f
def chain(path, rad):
    fs = [cone(path[i], path[i + 1], rad[i], rad[i + 1]) for i in range(len(path) - 1)]
    return lambda p: np.min([f(p) for f in fs], axis=0)
def curve(path, rad, cuts=5):
    P, R = np.array(path, float), np.array(rad, float); n = len(P); o, r = [], []
    for i in range(n - 1):
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, n - 1)]
        for t in np.arange(cuts) / cuts:
            o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)); r.append(R[i] + (R[i + 1] - R[i]) * t)
    return chain(o + [P[-1]], r + [R[-1]])
def flat(c, r, tilt=0.0, roll=0.0):
    """Elipsoide girado: orejas chatas."""
    x, z = np.array([[1, 0, 0], [0, np.cos(tilt), -np.sin(tilt)], [0, np.sin(tilt), np.cos(tilt)]]), np.array([[np.cos(roll), -np.sin(roll), 0], [np.sin(roll), np.cos(roll), 0], [0, 0, 1]])
    m = z @ x; g = ball((0, 0, 0), r); c = V(*c); return lambda p: g((p - c) @ m)

class Skin:
    def __init__(s, color): s.parts, s.base = [], np.array(color)
    def add(s, f, color=None, k=.08, long_=1.0): s.parts.append(('+', f, color, k, long_)); return s
    def cut(s, f, k=.04): s.parts.append(('-', f, None, k, 1)); return s
    def dye(s, f, color, soft=.05, long_=None): s.parts.append(('c', f, color, soft, long_)); return s
    def both(s, op, f, *a, **k):
        for sg in (-1, 1): getattr(s, op)(f(sg), *a, **k)
        return s
    def at(s, p, colors=False):
        d = np.full(len(p), 9.0); c = np.tile(s.base, (len(p), 1)); L = np.ones(len(p))
        for op, f, color, k, long_ in s.parts:
            q = f(p)
            if op == '+':
                h = np.clip(.5 + .5 * (d - q) / k, 0, 1)
                if colors:
                    w = np.clip(.5 + .5 * (d - q) / (k * .5), 0, 1); w = w * w * (3 - 2 * w)
                    if color is not None: c += (np.array(color) - c) * w[:, None]
                    else: c += (s.base - c) * w[:, None]
                    L += (long_ - L) * w
                d = d + (q - d) * h - k * h * (1 - h)
            elif op == '-':
                h = np.clip(.5 - .5 * (d + q) / k, 0, 1); d = d + (-q - d) * h + k * h * (1 - h)
            elif colors:
                w = np.clip(.5 - q / k * .5, 0, 1); w = (w * w * (3 - 2 * w)); c += (np.array(color) - c) * w[:, None]
                if long_ is not None: L += (long_ - L) * w
        return (d, c, L) if colors else d
    def front(s, x, y):
        z = np.linspace(1.4, -.2, 400); d = s.at(np.stack([np.full(400, x), np.full(400, y), z], 1)); return z[np.argmax(d < 0)]

def mesh(f, lo, hi, step):
    lo, hi = V(*lo), V(*hi); n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    p = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
    d = np.concatenate([f(q) for q in np.array_split(p, 8)]).reshape(n)
    v, t, _, _ = measure.marching_cubes(d, 0.0, spacing=(step,) * 3)
    v = v + lo; e = 1e-3
    g = np.stack([f(v + e * np.eye(3)[i]) - f(v - e * np.eye(3)[i]) for i in range(3)], 1)
    n = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); bad = np.einsum('ij,ij->i', a, n[t].mean(1)) > 0
    t = t.copy(); t[bad] = t[bad][:, ::-1]  # Godot dibuja las caras horarias
    return v, n, t

def pack(v, n, t, c, uv, cls, metal=0.0, glow=0.0):
    k = len(v); return dict(v=v, n=n, t=t, c=np.concatenate([np.broadcast_to(c, (k, 3)), np.full((k, 1), glow)], 1), uv=np.broadcast_to(uv, (k, 2)), uv2=np.stack([np.broadcast_to(cls, k), np.full(k, metal)], 1))
def join(ps):
    o = {}; off = 0; ts = []
    for p in ps: ts.append(p['t'] + off); off += len(p['v'])
    for q in ('v', 'n', 'c', 'uv', 'uv2'): o[q] = np.concatenate([p[q] for p in ps])
    o['t'] = np.concatenate(ts); return o
def orb(c, r, color, cls, metal=0.0, eye=False, su=20, sv=14, glow=0.0, yaw=0.0):
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, su + 1), np.linspace(0, np.pi, sv + 1)); a, b = a.ravel(), b.ravel()
    q = np.stack([np.cos(a) * np.sin(b), np.sin(a) * np.sin(b), np.cos(b)], 1); r = np.array(r, float)
    m = np.array([[np.cos(yaw), 0, np.sin(yaw)], [0, 1, 0], [-np.sin(yaw), 0, np.cos(yaw)]])
    v, n = q * r, q / r; n /= np.linalg.norm(n, axis=1, keepdims=True)
    t = [(i * (su + 1) + j, i * (su + 1) + j + 1, (i + 1) * (su + 1) + j) for i in range(sv) for j in range(su)] + [(i * (su + 1) + j + 1, (i + 1) * (su + 1) + j + 1, (i + 1) * (su + 1) + j) for i in range(sv) for j in range(su)]
    t = np.array(t); w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); bad = np.einsum('ij,ij->i', w, n[t].mean(1)) > 0; t[bad] = t[bad][:, ::-1]
    uv = q[:, :2] * np.where(q[:, 2:3] > 0, 1, 3) if eye else np.zeros(2)
    return pack(v @ m.T + V(*c), n @ m.T, t, color, uv, cls, metal, glow)

# ---- los ocho
H = V(0, 1.60, .04)
def o(x, y, z): return tuple(H + V(x, y, z))
FUR = ['f0701c', '6f86b4', 'a9602c', 'd9b48a', '7a4d32', 'd9cdef', '74b84a', 'c98a52']
IRIS = ['c8781e', 'f0a818', '7a4a20', '5a3c22', '5a3820', '9a5fb0', 'e0a81c', '6a4224']

def body(kind):
    fur = rgb(FUR[kind]); pale = rgb(FUR[kind], .80, CREAM); dark = fur * .42
    s = Skin(fur)
    s.add(cone((0, .42, .0), (0, .98, .0), .315, .225), k=.05)          # torso
    s.dye(ball((0, .62, .36), (.24, .42, .24)), pale, .10)
    wide = {4: 1.12, 6: 1.1, 5: .94}.get(kind, 1.0)
    s.add(ball(o(0, .02, 0), (.49 * wide, .45, .46)), k=.10)
    s.both('add', lambda g: ball(o(g * .25, -.13, .12), (.27 * wide, .25, .27)), k=.14)   # cachetes
    s.both('add', lambda g: ball(o(g * .17, .20, .25), (.17, .12, .15)), k=.14)            # cejas
    eye, ey, er = .205, .035, V(.100, .116, .072)
    nose = None; tail = None; extra = []
    if kind == 0:  # zorro
        s.both('add', lambda g: chain([o(g * .27, .30, -.02), o(g * .40, .62, -.04), o(g * .46, .86, -.07)], [.19, .115, .025]), k=.10)
        s.both('cut', lambda g: ball(o(g * .385, .56, .13), (.085, .22, .10)), k=.06)
        s.both('dye', lambda g: ball(o(g * .385, .54, .06), (.09, .21, .10)), pale * .92, .05, .5)
        s.both('dye', lambda g: ball(o(g * .50, .90, -.08), (.20, .20, .20)), rgb('2a1712'), .10)
        s.add(chain([o(0, -.09, .34), o(0, -.115, .60)], [.165, .075]), k=.12, long_=.45)
        s.both('dye', lambda g: ball(o(g * .22, -.20, .34), (.25, .17, .34)), pale, .07)
        s.dye(ball(o(0, -.20, .50), (.16, .10, .24)), pale, .05)
        nose = (o(0, -.065, .665), (.062, .050, .045))
        tail = ([(0, .34, -.28), (.02, .30, -.62), (.12, .42, -.98), (.24, .76, -1.20), (.29, 1.12, -1.18), (.26, 1.38, -1.04)], [.10, .17, .245, .255, .175, .02], (.28, 1.30, -1.12), .30, pale)
    elif kind == 1:  # búho
        s.both('add', lambda g: chain([o(g * .24, .34, .05), o(g * .42, .60, .0)], [.13, .02]), k=.10)
        s.both('dye', lambda g: ball(o(g * .19, .03, .42), (.225, .235, .22)), rgb('f7efdf'), .05, .5)
        s.both('add', lambda g: ball((g * .37, .74, -.05), (.12, .36, .24)), fur * .80, k=.06)
        s.dye(ball((0, .62, .36), (.26, .40, .24)), rgb('efe4cf'), .10)
        eye, ey, er = .19, .04, V(.125, .135, .075)
        extra.append(('beak', o(0, -.09, .47)))
    elif kind == 2:  # ardilla
        s.both('add', lambda g: flat(o(g * .29, .50, -.03), (.12, .22, .065), -.1, -g * .22), k=.08)
        s.both('dye', lambda g: ball(o(g * .29, .48, .04), (.07, .14, .06)), pale, .04, .5)
        s.both('add', lambda g: chain([o(g * .33, .68, -.04), o(g * .37, .86, -.05)], [.03, .008]), dark, k=.04)
        s.both('dye', lambda g: ball(o(g * .15, -.17, .36), (.20, .16, .22)), pale, .07)
        s.add(ball(o(0, -.12, .40), (.15, .12, .14)), pale, k=.10, long_=.45)
        nose = (o(0, -.05, .545), (.050, .038, .035))
        tail = ([(0, .32, -.28), (0, .42, -.70), (0, .92, -1.00), (0, 1.50, -1.02), (0, 1.94, -.80), (0, 2.02, -.52), (0, 1.86, -.38)], [.11, .24, .31, .33, .27, .17, .06], None, 0, None)
    elif kind == 3:  # erizo: la espalda es de púas largas
        s.both('add', lambda g: ball(o(g * .37, .24, .12), (.12, .13, .07)), k=.05)
        s.both('dye', lambda g: ball(o(g * .37, .24, .18), (.075, .085, .06)), rgb('e8a890'), .04, .4)
        s.add(ball(o(0, .06, -.14), (.55, .50, .45)), rgb('6a4a34'), k=.05, long_=1.75)
        s.dye(ball((0, .7, -.42), (.36, .55, .36)), rgb('6a4a34'), .10, 1.5)
        s.add(chain([o(0, -.08, .34), o(0, -.075, .60)], [.15, .055]), k=.12, long_=.45)
        nose = (o(0, -.045, .645), (.066, .056, .052))
    elif kind == 4:  # oso
        s.both('add', lambda g: ball(o(g * .41, .38, -.03), (.185, .185, .11)), k=.06)
        s.both('dye', lambda g: ball(o(g * .41, .38, .07), (.11, .11, .08)), pale * .85, .05, .5)
        s.add(ball(o(0, -.12, .42), (.215, .165, .19)), pale, k=.08, long_=.5)
        nose = (o(0, -.045, .605), (.085, .058, .045))
        tail = ([(0, .42, -.30), (0, .46, -.42)], [.12, .11], None, 0, None)
    elif kind == 5:  # conejo
        s.both('add', lambda g: chain([o(g * .16, .34, -.02), o(g * .22, .70, -.07), o(g * .29, 1.02, -.15), o(g * .32, 1.15, -.20)], [.09, .115, .085, .03]), k=.08)
        s.both('cut', lambda g: ball(o(g * .225, .74, .08), (.055, .30, .07)), k=.05)
        s.both('dye', lambda g: ball(o(g * .225, .74, .03), (.065, .32, .08)), rgb('f2b6c4'), .05, .35)
        s.both('add', lambda g: ball(o(g * .10, -.13, .37), (.135, .115, .13)), pale, k=.05, long_=.5)
        nose = (o(0, -.045, .505), (.046, .034, .032))
        tail = ([(0, .44, -.34), (0, .47, -.45)], [.16, .15], (0, .46, -.45), .4, rgb('fffaf2'))
    elif kind == 6:  # sapo: ojos arriba, piel cortita
        s.both('add', lambda g: ball(o(g * .27, .35, .14), (.20, .20, .19)), k=.07)
        s.dye(ball(o(0, -.20, .22), (.50, .22, .46)), rgb('e4f0b4'), .10)
        s.cut(curve([o(-.33, -.02, .34), o(-.18, -.10, .46), o(0, -.12, .49), o(.18, -.10, .46), o(.33, -.02, .34)], [.012] * 5), k=.03)
        eye, ey, er = .275, .38, V(.125, .125, .075)
    else:  # ciervo
        s.both('add', lambda g: flat(o(g * .50, .20, -.02), (.24, .115, .06), .0, g * .22), k=.07)
        s.both('dye', lambda g: ball(o(g * .52, .20, .05), (.17, .07, .06)), pale, .04, .5)
        s.add(chain([o(0, -.10, .32), o(0, -.13, .50)], [.17, .115]), pale, k=.12, long_=.45)
        nose = (o(0, -.065, .605), (.070, .048, .042))
        for x, y, z in [(.18, .36, -.2), (-.22, .33, -.18), (0, .42, -.26), (.34, .12, -.30), (-.33, .14, -.3), (.1, .16, -.44), (-.12, .2, -.42)]: s.dye(ball(o(x, y, z), (.05, .05, .06)), pale, .03)
        tail = ([(0, .44, -.30), (0, .52, -.42)], [.10, .07], None, 0, None)
        extra.append(('horn', None))
    if tail is not None:
        s.add(curve(tail[0], tail[1]), k=.07, long_=1.55)
        if tail[4] is not None: s.dye(ball(tail[2], (tail[3],) * 3), tail[4], .10)
    long_face = lambda p: 1 - .60 * np.clip((p[:, 2] - .22) / .25, 0, 1) * np.clip((p[:, 1] - 1.15) / .12, 0, 1)
    yaw = .30 if kind != 1 else .16
    ez = s.front(eye, H[1] + ey) - er[2] * .30
    s.both('cut', lambda g: ball((g * eye, H[1] + ey, ez + .05), er * 1.10), k=.035)
    top = 2.95 if kind == 5 else 2.65
    v, n, t = mesh(s.at, (-.95, .05, -1.65), (.95, top, .85), .044)
    hid = (np.hypot(v[:, 0], v[:, 2]) < .40) & (v[:, 1] < 1.0); keep = ~hid[t].all(1)  # lo que tapa la túnica no se dibuja
    use = np.unique(t[keep]); new = np.full(len(v), -1); new[use] = np.arange(len(use)); v, n, t = v[use], n[use], new[t[keep]]
    d, c, L = s.at(v, True)
    cls = np.where((v[:, 2] < -.30) & (v[:, 1] < (2.3 if kind == 2 else 1.5)) & (tail is not None) & (np.abs(v[:, 0]) < .62) & (v[:, 2] < -.47 - .0 * v[:, 1]), .95, .90)
    if kind == 2: cls = np.where((v[:, 2] < -.47) & (np.abs(v[:, 0]) < .40), .95, cls)
    hair = pack(v, n, t, np.clip(c, 0, 1), np.stack([np.clip(L * long_face(v), .15, 2.0), np.zeros(len(v))], 1), cls)
    if kind == 6: hair['uv'] = np.tile([.16, 0.0], (len(v), 1))
    hard = []
    for g in (-1, 1): hard.append(orb((g * eye, H[1] + ey, ez), er, rgb(IRIS[kind]), .14, eye=True, su=24, sv=16, yaw=g * yaw))
    if nose: hard.append(orb(nose[0], nose[1], rgb('17100f') if kind != 5 else rgb('e58aa4'), .22, su=14, sv=10))
    for q, at in extra:
        if q == 'beak': b = Skin(rgb('e8982c')).add(cone(at, tuple(V(*at) + V(0, -.12, .10)), .07, .012)); v, n, t = mesh(b.at, V(*at) - .25, V(*at) + .25, .018); hard.append(pack(v, n, t, rgb('e8982c'), np.zeros(2), .35))
        if q == 'horn':
            b = Skin(rgb('d8c4a0'))
            for g in (-1, 1):
                a = V(*o(g * .19, .38, -.05)); b.add(curve([a, a + V(g * .2, .3, -.06), a + V(g * .24, .62, 0), a + V(g * .13, .86, .05)], [.055, .045, .034, .010]), k=.02).add(curve([a + V(g * .18, .27, -.05), a + V(g * .36, .42, .02), a + V(g * .42, .60, .05)], [.036, .028, .008]), k=.03).add(curve([a + V(g * .24, .58, 0), a + V(g * .36, .72, -.04)], [.028, .007]), k=.02)
            v, n, t = mesh(b.at, o(-.8, .2, -.35), o(.8, 1.35, .3), .024); c = rgb('8a6a48') + (rgb('efe2c4') - rgb('8a6a48')) * np.clip((v[:, 1:2] - 2.0) / .5, 0, 1); hard.append(pack(v, n, t, c, np.zeros(2), .5))
    # cinturón de cuero con hebilla
    a = np.linspace(0, 2 * np.pi, 33)[:-1]; R = lambda y: .372 if y < 0 else .366
    b = lambda p: np.maximum(np.maximum(np.hypot(p[:, 0], p[:, 2]) - .405, .375 - np.hypot(p[:, 0], p[:, 2])), np.abs(p[:, 1] - .60) - .045) - .010
    v, n, t = mesh(b, (-.46, .50, -.46), (.46, .70, .46), .036); hard.append(pack(v, n, t, rgb('4a2c1a'), np.zeros(2), .46))
    q = lambda p: np.maximum(np.abs(np.maximum(np.abs(p[:, 0]), np.abs(p[:, 1] - .60)) - .055) - .013, np.abs(p[:, 2] - .415) - .014) - .006
    v, n, t = mesh(q, (-.1, .5, .36), (.1, .7, .47), .014); hard.append(pack(v, n, t, rgb('d8b060'), np.zeros(2), .28, 1.0))
    return hair, join(hard)

def tunic():
    """Túnica con vuelo y pliegues, y bufanda gruesa con un nudo. Toma el color de la persona."""
    def f(p):
        r = np.hypot(p[:, 0], p[:, 2]); a = np.arctan2(p[:, 0], p[:, 2]); y = p[:, 1]
        low = np.clip((.62 - y) / .42, 0, 1); up = np.clip((y - .62) / .44, 0, 1)
        R = .385 + .20 * low ** 1.3 - .115 * up ** 1.4 + .030 * low * np.cos(a * 11 + 1.2 * np.sin(a * 2)) + .012 * low * np.cos(a * 23)
        R += -.022 * np.exp(-((y - .60) / .05) ** 2)
        d = np.abs(r - R) - .020; hem = .235 + .018 * np.cos(a * 11); return np.maximum(np.maximum(d, hem - y), y - 1.10) * .8 - .008
    v, n, t = mesh(f, (-.70, .16, -.70), (.70, 1.16, .70), .044)
    low = np.clip((.31 - v[:, 1:2]) / .05, 0, 1); inside = (np.einsum('ij,ij->i', n[:, [0, 2]], v[:, [0, 2]]) < 0)[:, None]
    c = np.ones(3) * (1 - .45 * inside) * (1 + .0 * low)
    a = pack(v, n, t, np.clip(c, 0, 1), np.zeros(2), .80)
    def g(p):
        q = p - V(0, 1.13, .02); an = np.arctan2(q[:, 0], q[:, 2]); r = np.hypot(q[:, 0], q[:, 2])
        d = 9
        for i, (R, y, w) in enumerate([(.325, -.030, .070), (.295, .050, .062)]):
            yy = y + .018 * np.sin(an * 2 + i * 2) - .03 * np.cos(an); d = np.minimum(d, np.hypot(r - R - .012 * np.sin(an * 9 + i), (q[:, 1] - yy) * 1.0) - w * (1 + .10 * np.sin(an * 13 + i * 2)))
        return d
    s = Skin((1, 1, 1)).add(g, k=.03).add(ball((.16, 1.06, .36), (.070, .066, .055)), k=.02).add(curve([(.16, 1.03, .36), (.20, .84, .41), (.18, .68, .44)], [.036, .056, .050]), k=.03).add(curve([(.13, 1.03, .37), (.07, .88, .415), (.05, .79, .43)], [.034, .050, .042]), k=.03)
    v, n, t = mesh(s.at, (-.5, .52, -.5), (.5, 1.32, .60), .040)
    b = pack(v, n, t, np.ones(3) * .93, np.zeros(2), .80)
    return join([a, b])

def arm(right):
    """Brazo desde el hombro (el origen), con manga y mano. La derecha agarra la varita."""
    fur = np.ones(3) * .96  # blanca: el color del pelaje se lo pone el juego
    el, ha = (V(.15, -.20, .10), V(.19, -.13, .34)) if right else (V(-.17, -.24, .02), V(-.20, -.40, .16))
    s = Skin(fur).add(chain([V(0, 0, 0), el, ha], [.10, .088, .080]), k=.03, long_=.8).add(ball(ha, (.105, .105, .105)), fur, k=.05, long_=.5)
    if right:
        w = ha + V(.02, .02, .075)
        for y in (-.055, .0, .055): s.add(curve([ha + V(.085, y, .03), w + V(.055, y, .035), w + V(-.015, y, .060), w + V(-.055, y, .01)], [.034, .034, .033, .030], 3), k=.022, long_=.35)
        s.add(chain([ha + V(-.07, .05, .02), w + V(-.045, .085, .0)], [.036, .030]), k=.02, long_=.35)
    else:
        for x in (-.05, .0, .05): s.add(chain([ha + V(x, -.05, .05), ha + V(x * 1.15, -.115, .085)], [.040, .032]), k=.022, long_=.35)
        s.add(chain([ha + V(.07, -.01, .05), ha + V(.105, -.06, .09)], [.036, .030]), k=.02, long_=.35)
    v, n, t = mesh(s.at, np.minimum(np.minimum(0, el), ha) - .24, np.maximum(np.maximum(0, el), ha) + .26, .027)
    d, c, L = s.at(v, True); hair = pack(v, n, t, np.clip(c, 0, 1), np.stack([np.clip(L, .15, 2), np.zeros(len(v))], 1), .90)
    ax = ha - el; ax /= np.linalg.norm(ax); cu = el + (ha - el) * .52
    def f(p):
        q = chain([V(0, .0, 0), el, cu], [.135, .128, .150])(p); w = chain([V(0, 0, 0), el, cu + ax * .2], [.11, .10, .118])(p)
        return np.maximum(np.maximum(np.maximum(q, -w), (p - cu) @ ax), 0 * q - 9) - .006
    v, n, t = mesh(f, np.minimum(np.minimum(0, el), ha) - .26, np.maximum(np.maximum(0, el), ha) + .26, .036)
    return hair, pack(v, n, t, np.ones(3) * .97, np.zeros(2), .80)

def boot():
    s = Skin(rgb('5a3820')).add(ball((0, .105, .10), (.155, .115, .235)), k=.05).add(cone((0, .12, -.02), (0, .36, -.03), .135, .150), k=.07)
    s.cut(cone((0, .33, -.03), (0, .5, -.03), .118, .125), k=.015).cut(lambda p: p[:, 1] - .012, k=.01)
    v, n, t = mesh(s.at, (-.25, -.06, -.25), (.25, .48, .42), .030)
    c = np.where(v[:, 1:2] < .045, rgb('2a1a10')[None], rgb('6b4226')[None]); a = pack(v, n, t, c, np.zeros(2), .48)
    cuff = lambda p: np.hypot(np.hypot(p[:, 0], p[:, 2] + .03) - .150, (p[:, 1] - .36) * .75) - .036 * (1 + .12 * np.sin(np.arctan2(p[:, 0], p[:, 2] + .03) * 9))
    v, n, t = mesh(cuff, (-.25, .26, -.26), (.25, .46, .22), .032)
    return join([a, pack(v, n, t, np.ones(3) * .9 * rgb('efe0c4'), np.zeros(2), .82)])

def dump(name, parts):
    head = []; blob = b''
    for key, m in parts:
        head.append([key, len(m['v']), len(m['t'])])
        for q in ('v', 'n', 'c', 'uv', 'uv2'): blob += np.asarray(m[q], '<f4').tobytes()
        blob += np.asarray(m['t'], '<i4').tobytes()
    open(f'{out}/{name}.json', 'w').write(json.dumps(head)); open(f'{out}/{name}.bin', 'wb').write(blob); print(name, head)

for k in range(8):
    h, x = body(k); dump(f'plush_{k}', [('hair', h), ('hard', x)])
for r in (0, 1): h, x = arm(r); dump(f'paw_{r}', [('hair', h), ('cloth', x)])
dump('tunic', [('cloth', tunic())]); dump('boot', [('hard', boot())])
