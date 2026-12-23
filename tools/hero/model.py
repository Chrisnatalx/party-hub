"""Modela a los personajes de La magia dormida: cabeza y cola de piel, y un cuerpo con piernas,
brazos, túnica, pantalón y botas. Cada vértice sabe a qué huesos sigue. Todo propio.
Uso: python3 model.py CARPETA   (después: tools/hero/pack.gd los pasa a mallas de Godot)

Por vértice: posición, normal, color (sRGB) y alfa = brillo propio, UV, UV2 = (clase, metal),
cuatro huesos y sus pesos. Clase: .90 piel con pelo · .95 cola · .80 tela que toma el color de la
persona · .82 tela propia · .14 ojo · .16 boca · .18 ceja · otra cosa = aspereza.
En la piel, UV.x = largo del pelo; en la falda, a qué distancia de la pierna se mantiene. El personaje mira hacia +Z y está parado en y = 0."""
import sys, json
import numpy as np
from skimage import measure
V = lambda *a: np.array(a, np.float64)
def rgb(h, k=0.0, to=(1, 1, 1)):
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]); return c * (1 - k) + np.array(to) * k
CREAM = tuple(rgb('fff4e2'))
BONES = ['hips', 'spine', 'chest', 'neck', 'head', 'ear0', 'ear1', 'tail0', 'tail1', 'tail2', 'tail3', 'arm0', 'fore0', 'hand0', 'arm1', 'fore1', 'hand1', 'leg0', 'shin0', 'foot0', 'leg1', 'shin1', 'foot1', 'skirt', 'scarf', 'cape0', 'cape1', 'cape2', 'cape3']
B = {n: i for i, n in enumerate(BONES)}
ARM = V(.66, -.75, 0) / np.hypot(.66, .75)  # brazo en reposo: abierto en A
REST = {'hips': (0, .64, 0), 'spine': (0, .75, 0), 'chest': (0, .91, 0), 'neck': (0, 1.10, 0), 'head': (0, 1.19, .0), 'skirt': (0, .74, 0), 'scarf': (.13, 1.06, .27), 'cape0': (0, 1.07, -.20), 'cape1': (0, .90, -.245), 'cape2': (0, .73, -.29), 'cape3': (0, .55, -.335)}
for i, g in enumerate((-1, 1)):
    s = V(g * .205, 1.03, 0); d = ARM * V(g, 1, 1)
    REST[f'arm{i}'], REST[f'fore{i}'], REST[f'hand{i}'] = s, s + d * .20, s + d * .39
    REST[f'leg{i}'], REST[f'shin{i}'], REST[f'foot{i}'] = (g * .115, .635, 0), (g * .120, .365, .012), (g * .125, .095, 0)

# ---------------------------------------------------------------- formas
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
def spline(path, rad, cuts):
    P, R = np.array(path, float), np.array(rad, float); n = len(P); o, r = [], []
    for i in range(n - 1):
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, n - 1)]
        for t in np.arange(cuts) / cuts:
            o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)); r.append(R[i] + (R[i + 1] - R[i]) * t)
    return np.array(o + [P[-1]]), np.array(r + [R[-1]])
def curve(path, rad, cuts=5): return chain(*spline(path, rad, cuts))
def flat(c, r, roll=0.0):
    m = np.array([[np.cos(roll), -np.sin(roll), 0], [np.sin(roll), np.cos(roll), 0], [0, 0, 1]]); g = ball((0, 0, 0), r); c = V(*c); return lambda p: g((p - c) @ m)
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
                    w = np.clip(.5 + .5 * (d - q) / (k * .5), 0, 1); w = w * w * (3 - 2 * w); c += ((s.base if color is None else np.array(color)) - c) * w[:, None]; L += (long_ - L) * w
                d = d + (q - d) * h - k * h * (1 - h)
            elif op == '-': h = np.clip(.5 - .5 * (d + q) / k, 0, 1); d = d + (-q - d) * h + k * h * (1 - h)
            elif colors:
                w = np.clip(.5 - q / k * .5, 0, 1); w = (w * w * (3 - 2 * w)); c += (np.array(color) - c) * w[:, None]
                if long_ is not None: L += (long_ - L) * w
        return (d, c, L) if colors else d
    def front(s, x, y):
        z = np.linspace(1.4, -.2, 640); d = s.at(np.stack([np.full(640, x), np.full(640, y), z], 1)); return z[np.argmax(d < 0)]
def grad(f, v):
    e = 1e-3; g = np.stack([f(v + e * np.eye(3)[i]) - f(v - e * np.eye(3)[i]) for i in range(3)], 1); return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
def wind(v, n, t):  # Godot dibuja las caras horarias
    a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); bad = np.einsum('ij,ij->i', a, n[t].mean(1)) > 0; t = t.copy(); t[bad] = t[bad][:, ::-1]; return t
def mesh(f, lo, hi, step):
    lo, hi = V(*lo), V(*hi); n = np.ceil((hi - lo) / step).astype(int) + 1
    p = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * step for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
    d = np.concatenate([f(q) for q in np.array_split(p, 8)]).reshape(n)
    v, t, _, _ = measure.marching_cubes(d, 0.0, spacing=(step,) * 3); v = v + lo
    for _ in range(2):  # alisa el escalonado de la grilla y vuelve a apoyar en la forma
        s = np.zeros_like(v); k = np.zeros(len(v))
        for a, b in ((0, 1), (1, 2), (2, 0)):
            np.add.at(s, t[:, a], v[t[:, b]]); np.add.at(k, t[:, a], 1); np.add.at(s, t[:, b], v[t[:, a]]); np.add.at(k, t[:, b], 1)
        v = v + (s / np.maximum(k, 1)[:, None] - v) * .6; n = grad(f, v); v = v - n * f(v)[:, None]
    n = grad(f, v); return v, n, wind(v, n, t)

def pack(v, n, t, c, uv, cls, bones, metal=0.0, glow=0.0):
    """bones: 'nombre' o lista de (nombre, peso por vértice)."""
    k = len(v); bi = np.zeros((k, 4)); bw = np.zeros((k, 4))
    if isinstance(bones, str): bones = [(bones, 1.0)]
    W = np.stack([np.broadcast_to(np.asarray(w, float), (k,)) for _, w in bones], 1); I = np.array([B[b] for b, _ in bones])
    top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); m = w.shape[1]
    bi[:, :m] = I[top]; bw[:, :m] = w; bw /= np.maximum(bw.sum(1, keepdims=True), 1e-9)
    return dict(v=v, n=n, t=t, c=np.concatenate([np.clip(np.broadcast_to(c, (k, 3)), 0, 1), np.full((k, 1), glow)], 1), uv=np.broadcast_to(uv, (k, 2)), uv2=np.stack([np.broadcast_to(cls, k), np.full(k, metal)], 1), b=bi, w=bw)
def join(ps):
    o = {}; off = 0; ts = []
    for p in ps: ts.append(p['t'] + off); off += len(p['v'])
    for q in ('v', 'n', 'c', 'uv', 'uv2', 'b', 'w'): o[q] = np.concatenate([p[q] for p in ps])
    o['t'] = np.concatenate(ts); return o
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def orb(c, r, su=20, sv=14, yaw=0.0):
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, su + 1), np.linspace(0, np.pi, sv + 1)); a, b = a.ravel(), b.ravel()
    q = np.stack([np.cos(a) * np.sin(b), np.sin(a) * np.sin(b), np.cos(b)], 1); r = np.array(r, float)
    m = np.array([[np.cos(yaw), 0, np.sin(yaw)], [0, 1, 0], [-np.sin(yaw), 0, np.cos(yaw)]])
    n = q / r; n /= np.linalg.norm(n, axis=1, keepdims=True)
    t = grid(sv + 1, su + 1); v = (q * r) @ m.T + V(*c); n = n @ m.T
    return v, n, wind(v, n, t), q
def grid(rows, cols):
    i, j = np.meshgrid(np.arange(rows - 1), np.arange(cols - 1), indexing='ij'); o = (i * cols + j).ravel()
    return np.concatenate([np.stack([o, o + 1, o + cols], 1), np.stack([o + 1, o + cols + 1, o + cols], 1)])
def sheet(P):
    """Superficie de una grilla de puntos (filas, columnas, 3), con normales hacia afuera del eje."""
    r, c, _ = P.shape; du = np.gradient(P, axis=1); dv = np.gradient(P, axis=0)
    if np.allclose(P[:, 0], P[:, -1], atol=1e-6): du[:, 0] = du[:, -1] = (P[:, 1] - P[:, -2]) * .5
    n = np.cross(du, dv); n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)
    return P.reshape(-1, 3), n.reshape(-1, 3), grid(r, c)
def tube(path, rad, sides, lobes=None, close=(True, True)):
    """Tubo por un camino; da vértices, normales, triángulos y qué tan lejos va cada uno (0..1)."""
    P, R = np.array(path, float), np.array(rad, float)
    if close[0]: P = np.concatenate([[P[0] - (P[1] - P[0]) * 1e-3], P]); R = np.concatenate([[1e-4], R])
    if close[1]: P = np.concatenate([P, [P[-1] + (P[-1] - P[-2]) * 1e-3]]); R = np.concatenate([R, [1e-4]])
    T = np.gradient(P, axis=0); T[0] = T[1] if close[0] else T[0]; T[-1] = T[-2] if close[1] else T[-1]; T /= np.linalg.norm(T, axis=1, keepdims=True)
    side = V(1, 0, 0) if abs(T[0][0]) < .8 else V(0, 0, 1); rows = []
    a = np.linspace(0, 2 * np.pi, sides + 1)
    for i in range(len(P)):
        side = side - T[i] * (side @ T[i]); side /= np.linalg.norm(side); up = np.cross(T[i], side)
        k = R[i] * (1 + (lobes(i / (len(P) - 1), a) if lobes else 0)); rows.append(P[i] + (np.cos(a)[:, None] * side + np.sin(a)[:, None] * up) * np.reshape(k, (-1, 1)))
    v, n, t = sheet(np.array(rows)); c = np.repeat(P, sides + 1, 0); out = np.einsum('ij,ij->i', n, v - c); n[out < 0] *= -1
    k = np.repeat(np.linspace(0, 1, len(P)), sides + 1); L = np.repeat(np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]), sides + 1); L = L / L.max()
    for q, i in ((close[0], 0), (close[1], len(P) - 1)):
        if q: n[i * (sides + 1):(i + 1) * (sides + 1)] = T[i] * (-1 if i == 0 else 1)
    return v, n, wind(v, n, t), L

# ---------------------------------------------------------------- cabezas
H = V(0, 1.60, .04); H2 = V(0, 1.625, .045); K = .955
def o(x, y, z): return tuple(H + V(x, y, z))
FUR = ['f0701c', '6f86b4', 'a9602c', 'd9b48a', '7a4d32', 'd9cdef', '74b84a', 'c98a52']
IRIS = ['c8781e', 'f0a818', '7a4a20', '5a3c22', '5a3820', '9a5fb0', 'e0a81c', '6a4224']
EARS = {0: .30, 1: .36, 2: .34, 4: .30, 5: .40, 7: .12}  # alto (sobre la cabeza) donde empieza a doblarse la oreja
def head(kind):
    fur = rgb(FUR[kind]); pale = rgb(FUR[kind], .80, CREAM); s = Skin(fur); wide = {4: 1.12, 6: 1.1, 5: .94}.get(kind, 1.0)
    s.add(ball(o(0, .02, 0), (.49 * wide, .45, .46)), k=.10)
    s.both('add', lambda g: ball(o(g * .25, -.13, .12), (.27 * wide, .25, .27)), k=.14)   # cachetes
    s.both('add', lambda g: ball(o(g * .17, .20, .25), (.17, .12, .15)), k=.14)            # cejas
    eye, ey, er = .205, .035, V(.102, .120, .072); nose = None; horn = beak = False; mouth = (-.205, .105); ear = None
    if kind == 0:  # zorro
        s.both('add', lambda g: chain([o(g * .27, .30, -.02), o(g * .40, .62, -.04), o(g * .46, .86, -.07)], [.19, .115, .025]), k=.10); ear = (.33, .34, -.03)
        s.both('cut', lambda g: ball(o(g * .385, .56, .13), (.085, .22, .10)), k=.06); s.both('dye', lambda g: ball(o(g * .385, .54, .06), (.09, .21, .10)), pale * .92, .05, .5)
        s.both('dye', lambda g: ball(o(g * .50, .90, -.08), (.20, .20, .20)), rgb('2a1712'), .10)
        s.add(chain([o(0, -.09, .34), o(0, -.115, .60)], [.165, .075]), k=.12, long_=.45); s.both('dye', lambda g: ball(o(g * .22, -.20, .34), (.25, .17, .34)), pale, .07); s.dye(ball(o(0, -.20, .50), (.16, .10, .24)), pale, .05)
        nose = (o(0, -.065, .665), (.062, .050, .045)); mouth = (-.185, .085)
    elif kind == 1:  # búho
        s.both('add', lambda g: chain([o(g * .24, .34, .05), o(g * .42, .60, .0)], [.13, .02]), k=.10); ear = (.30, .38, .03)
        s.both('dye', lambda g: ball(o(g * .19, .03, .42), (.225, .235, .22)), rgb('f7efdf'), .05, .5); eye, ey, er = .19, .04, V(.128, .140, .075); beak = True; mouth = None
    elif kind == 2:  # ardilla
        s.both('add', lambda g: flat(o(g * .29, .50, -.03), (.12, .22, .065), -g * .22), k=.08); ear = (.29, .36, -.03); s.both('dye', lambda g: ball(o(g * .29, .48, .04), (.07, .14, .06)), pale, .04, .5)
        s.both('add', lambda g: chain([o(g * .33, .68, -.04), o(g * .37, .86, -.05)], [.03, .008]), fur * .42, k=.04); s.both('dye', lambda g: ball(o(g * .15, -.17, .36), (.20, .16, .22)), pale, .07)
        s.add(ball(o(0, -.12, .40), (.15, .12, .14)), pale, k=.10, long_=.45); nose = (o(0, -.05, .545), (.050, .038, .035)); mouth = (-.16, .085)
    elif kind == 3:  # erizo: la espalda es de púas largas
        s.both('add', lambda g: ball(o(g * .37, .24, .12), (.12, .13, .07)), k=.05); s.both('dye', lambda g: ball(o(g * .37, .24, .18), (.075, .085, .06)), rgb('e8a890'), .04, .4)
        s.add(ball(o(0, .06, -.14), (.55, .50, .45)), rgb('6a4a34'), k=.05, long_=1.75); s.add(chain([o(0, -.08, .34), o(0, -.075, .60)], [.15, .055]), k=.12, long_=.45); nose = (o(0, -.045, .645), (.066, .056, .052)); mouth = (-.20, .08)
    elif kind == 4:  # oso
        s.both('add', lambda g: ball(o(g * .41, .38, -.03), (.185, .185, .11)), k=.06); ear = (.36, .30, -.03); s.both('dye', lambda g: ball(o(g * .41, .38, .07), (.11, .11, .08)), pale * .85, .05, .5)
        s.add(ball(o(0, -.12, .42), (.215, .165, .19)), pale, k=.08, long_=.5); nose = (o(0, -.045, .605), (.085, .058, .045)); mouth = (-.175, .105)
    elif kind == 5:  # conejo
        s.both('add', lambda g: chain([o(g * .16, .34, -.02), o(g * .22, .70, -.07), o(g * .29, 1.02, -.15), o(g * .32, 1.15, -.20)], [.09, .115, .085, .03]), k=.08); ear = (.17, .40, -.03)
        s.both('cut', lambda g: ball(o(g * .225, .74, .08), (.055, .30, .07)), k=.05); s.both('dye', lambda g: ball(o(g * .225, .74, .03), (.065, .32, .08)), rgb('f2b6c4'), .05, .35)
        s.both('add', lambda g: ball(o(g * .085, -.13, .37), (.135, .110, .125)), pale, k=.10, long_=.42); nose = (o(0, -.045, .505), (.046, .034, .032)); mouth = (-.17, .075)
    elif kind == 6:  # sapo: ojos arriba, piel cortita
        s.both('add', lambda g: ball(o(g * .27, .35, .14), (.20, .20, .19)), k=.07); s.dye(ball(o(0, -.20, .22), (.50, .22, .46)), rgb('e4f0b4'), .10); eye, ey, er = .275, .38, V(.130, .130, .075); mouth = (-.10, .27)
    else:  # ciervo
        s.both('add', lambda g: flat(o(g * .50, .20, -.02), (.24, .115, .06), g * .22), k=.07); ear = (.40, .16, -.02); s.both('dye', lambda g: ball(o(g * .52, .20, .05), (.17, .07, .06)), pale, .04, .5)
        s.add(chain([o(0, -.10, .32), o(0, -.13, .50)], [.17, .115]), pale, k=.12, long_=.45); nose = (o(0, -.065, .605), (.070, .048, .042)); horn = True; mouth = (-.19, .085)
        for x, y, z in [(.18, .36, -.2), (-.22, .33, -.18), (0, .42, -.26), (.34, .12, -.30), (-.33, .14, -.3), (.1, .16, -.44), (-.12, .2, -.42)]: s.dye(ball(o(x, y, z), (.05, .05, .06)), pale, .03)
    s.add(cone(o(0, -.35, -.04), o(0, -.56, -.05), .20, .17), k=.08)  # cuello
    ez = s.front(eye, H[1] + ey) - er[2] * .30; yaw = .30 if kind != 1 else .16
    s.both('cut', lambda g: ball((g * eye, H[1] + ey, ez + .05), er * 1.10), k=.035)
    v, n, t = mesh(s.at, (-1.0, .95, -.70), (1.0, 2.95 if kind == 5 else 2.65, .85), .047)
    keep = (v[t][:, :, 1] > 1.08).any(1); use = np.unique(t[keep]); new = np.full(len(v), -1); new[use] = np.arange(len(use)); v, n, t = v[use], n[use], new[t[keep]]
    _, c, L = s.at(v, True); L = L * (1 - .60 * np.clip((v[:, 2] - .22) / .25, 0, 1) * np.clip((v[:, 1] - 1.15) / .12, 0, 1))
    if mouth: L = L * (1 - .72 * np.exp(-(np.abs(v[:, 0]) / (mouth[1] + .05)) ** 4 - ((v[:, 1] - H[1] - mouth[0]) / .07) ** 2) * (v[:, 2] > .2))
    for g in (-1, 1): L = L * (1 - .6 * np.exp(-(((v[:, 0] - g * eye) / (er[0] * 1.45)) ** 2 + ((v[:, 1] - H[1] - ey) / (er[1] * 1.45)) ** 2) ** 2) * (v[:, 2] > 0))
    if kind == 6: L = np.full(len(v), .16)
    q = v - H; w0 = w1 = np.zeros(len(v))
    if ear:  # la oreja sigue a su hueso cada vez más: se dobla en arco
        far = sm(EARS[kind], EARS[kind] + (.45 if kind == 5 else .28), q[:, 1]) if kind != 7 else sm(.42, .66, np.abs(q[:, 0])) * (q[:, 1] > .02)
        far = far * (np.abs(q[:, 0]) > .06); w0, w1 = far * (q[:, 0] < 0), far * (q[:, 0] >= 0)
    nk = (1 - sm(1.14, 1.28, v[:, 1])); W = [('head', (1 - w0 - w1) * (1 - nk)), ('neck', nk), ('ear0', w0), ('ear1', w1)]
    hair = pack(v, n, t, c, np.stack([np.clip(L, .10, 2.0), np.zeros(len(v))], 1), .90, W); hard = []
    for g in (-1, 1):
        v, n, t, q = orb((g * eye, H[1] + ey, ez), er, 22, 12, g * yaw); keep = (q[t][:, :, 2] > -.35).all(1); hard.append(pack(v, n, t[keep], rgb(IRIS[kind]), q[:, :2] * np.where(q[:, 2:3] > 0, 1, 3), .14, 'head'))
    if nose: v, n, t, q = orb(nose[0], nose[1], 14, 9); hard.append(pack(v, n, t, rgb('17100f') if kind != 5 else rgb('e58aa4'), 0, .22, 'head'))
    if beak:
        at = o(0, -.09, .47)
        for up in (1, 0):  # pico de dos piezas
            b = Skin(rgb('e8982c')).add(cone(at, tuple(V(*at) + (V(0, -.10, .11) if up else V(0, -.11, .05))), .072 if up else .05, .012)); v, n, t = mesh(b.at, V(*at) - .25, V(*at) + .25, .022); hard.append(pack(v, n, t, rgb('e8982c') * (1 if up else .7), 0, .35, 'head'))
    if horn:
        for g in (-1, 1):
            a = V(*o(g * .19, .38, -.05)); bone = rgb('8a6a48'); tip = rgb('efe2c4')
            for path, rad in (([a, a + V(g * .2, .3, -.06), a + V(g * .24, .62, 0), a + V(g * .13, .86, .05)], [.055, .045, .034, .012]), ([a + V(g * .17, .26, -.05), a + V(g * .36, .42, .02), a + V(g * .42, .60, .05)], [.036, .028, .010]), ([a + V(g * .235, .57, 0), a + V(g * .36, .72, -.04)], [.028, .009])):
                p, r = spline(path, rad, 4); v, n, t, k = tube(p, r, 8, lambda i, x: .08 * np.sin(x * 4 + i * 9)); hard.append(pack(v, n, t, bone + (tip - bone) * np.clip((v[:, 1:2] - 2.0) / .5, 0, 1), 0, .5, 'head'))
    if mouth:  # tira pegada al hocico: el juego la curva y la abre
        x = np.linspace(-1, 1, 15); y = V(-1, -.4, .3, 1); X, Y = np.meshgrid(x, y); X, Y = X.ravel(), Y.ravel(); px = X * mouth[1]; P = np.stack([px, np.full(60, H[1] + mouth[0]), np.zeros(60)], 1); z = np.array([s.front(a, P[0][1]) for a in x * mouth[1]]); P[:, 2] = np.tile(z, 4) + .026
        n = grad(s.at, P - V(0, 0, .026)); hard.append(pack(P, n, wind(P + np.stack([X * 0, Y * .01, X * 0], 1), n, grid(4, 15)), rgb('2a100e'), np.stack([X, Y], 1), .16, 'head'))
    for g in (-1, 1) if kind not in (1, 6) else ():  # cejas; el búho y el sapo no llevan
        x = np.linspace(-1, 1, 9); yy = ey + er[1] * 1.45; px = g * (eye - .01) + x * .062; z = np.array([s.front(a, H[1] + yy) for a in px]) + .020
        v, n, t, k = tube(np.stack([px, H[1] + yy + .018 * (1 - x * x), z], 1), .0065 * np.sqrt(np.clip(1.08 - x * x, .02, 1)), 6); hard.append(pack(v, n, t, fur * .70, np.stack([(k * 2 - 1) * g, np.zeros(len(v))], 1), .18, 'head'))
    for q in [hair] + hard: q['v'] = H2 + (q['v'] - H) * K
    e = V(*ear) if ear else V(.3, .3, 0)
    return hair, hard, [tuple(H2 + e * V(g, 1, 1) * K) for g in (-1, 1)]

TAILS = {0: ([(0, .60, -.20), (.01, .50, -.48), (.07, .56, -.80), (.17, .84, -1.02), (.22, 1.16, -1.02), (.20, 1.40, -.90)], [.08, .15, .225, .235, .16, .02]), 1: ([(0, .60, -.18), (0, .48, -.34), (0, .36, -.52)], [.12, .15, .05]),
    2: ([(0, .60, -.20), (0, .56, -.56), (0, .94, -.86), (0, 1.44, -.90), (0, 1.84, -.72), (0, 1.94, -.48), (0, 1.80, -.36)], [.09, .19, .27, .30, .25, .16, .05]), 3: ([(0, .62, -.20), (0, .58, -.36)], [.09, .05]),
    4: ([(0, .64, -.22), (0, .67, -.36)], [.11, .09]), 5: ([(0, .64, -.22), (0, .69, -.40)], [.13, .13]), 7: ([(0, .66, -.22), (0, .76, -.40)], [.09, .05])}
def tail(kind):
    """Cola y los cuatro huesos que la doblan."""
    if kind not in TAILS: return None, [(0, .6, -.2 - .1 * i) for i in range(4)]
    path, rad = TAILS[kind]; p, r = spline(path, rad, 5 if len(path) > 3 else 6); long_ = len(path) > 3
    r = r * np.where(np.arange(len(r)) > len(r) - 3, V(*([1] * (len(r) - 2) + [.8, .45])), 1) if not long_ else r
    v, n, t, k = tube(p, r, 12 if long_ else 10); fur = rgb(FUR[kind]); pale = rgb(FUR[kind], .80, CREAM); c = np.tile(fur, (len(v), 1))
    if kind == 0: c = c + (pale - c) * sm(.70, .80, k)[:, None]
    if kind == 5: c[:] = rgb('fffaf2')
    if kind == 1: c = c * (.75 + .25 * np.sin(k * 20))[:, None]
    if kind == 3: c[:] = rgb('6a4a34')
    if kind == 7: c = c + (pale - c) * (n[:, 1:2] < 0)
    at = [0, .22, .46, .70]; L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); L /= L[-1]; bones = [tuple(np.array([np.interp(a, L, p[:, i]) for i in range(3)])) for a in at]
    up = [np.ones(len(v))] + [sm(a - .12, a + .12, k) for a in at[1:]] + [np.zeros(len(v))]
    return pack(v, n, t, c, np.stack([np.clip((1.75 if long_ else 1.2) * np.ones(len(v)), .1, 2), np.zeros(len(v))], 1), .95, [(f'tail{i}', up[i] - up[i + 1]) for i in range(4)]), bones

# ---------------------------------------------------------------- cuerpo
GOLD = rgb('c89a48'); WHITE = np.ones(3)
def trunk_w(v):
    """Pesos del torso y de la falda: la falda acompaña a la pierna de su lado."""
    y, x = v[:, 1], v[:, 0]; ch = sm(.83, .99, y); sp = sm(.70, .82, y) - ch; low = 1 - ch - sp; s = sm(.73, .55, y); side = sm(-.13, .13, x); f = s * (.26 * sm(.02, .13, np.abs(x)) + .04)
    return [('chest', ch), ('spine', sp), ('hips', low * (1 - s)), ('skirt', low * s - low * f), ('leg0', low * f * (1 - side)), ('leg1', low * f * side)]
def coat_r(y, a):
    low = np.clip((.735 - y) / .30, 0, 1); up = np.clip((y - .74) / .36, 0, 1)
    return .270 + .190 * low ** 1.15 - .075 * up ** 1.5 + .022 * np.exp(-((y - .90) / .10) ** 2) + low * .026 * np.cos(a * 9 + .9 * np.sin(a * 2)) - .016 * np.exp(-((y - .735) / .04) ** 2)
def skirt_grid(cs, rs, base=0):
    """Triángulos de la túnica (81 columnas, 17 filas y 5 de forro) salteando columnas y filas."""
    c = np.arange(0, 81 - cs, cs); t = []
    def rows(top, seq, back):
        for a, b in zip(seq[:-1], seq[1:]):
            A, B = top + a * 81 + c, top + b * 81 + c; q = np.concatenate([np.stack([A, B, A + cs], 1), np.stack([A + cs, B, B + cs], 1)]); t.append(q[:, ::-1] if back else q)
    rows(0, list(range(0, 17, rs)), True); rows(17 * 81, list(range(0, 5, rs)), False)
    A, B = 16 * 81 + c, 21 * 81 + c; t.append(np.concatenate([np.stack([A, A + cs, B], 1), np.stack([A + cs, B + cs, B], 1)])); return np.concatenate(t) + base
def body():
    ps = []; a = np.linspace(0, 2 * np.pi, 81); hem = lambda x: .440 + .008 * np.cos(x * 9)
    rows = []  # túnica: por fuera de arriba abajo y vuelve por dentro
    for y in np.linspace(1.12, .44, 17): yy = np.maximum(y, 0) + (hem(a) - .44) * np.clip((.72 - y) / .28, 0, 1); r = coat_r(yy, a); rows.append(np.stack([np.sin(a) * r, yy, np.cos(a) * r * .94], 1))
    v, n, t = sheet(np.array(rows)); n[np.einsum('ij,ij->i', n[:, [0, 2]], v[:, [0, 2]]) < 0] *= -1; C = 81; m = len(v); lo = v[-5 * C:]; tt = wind(v, n, t)
    # forro: los mismos vértices del ruedo para adentro; el sombreador los corre apenas. Una tira cierra el borde
    fl = tt[(tt >= m - 5 * C).all(1)][:, ::-1] + 5 * C; e = np.arange(C - 1); lip = np.concatenate([np.stack([m - C + e, m - C + e + 1, m + 4 * C + e], 1), np.stack([m - C + e + 1, m + 4 * C + e + 1, m + 4 * C + e], 1)])
    fade = sm(.735, .69, v[:, 1]); V2 = np.concatenate([v, lo]); N2 = np.concatenate([n, -n[-5 * C:]])
    probe = V2.copy(); probe[m:] -= n[-5 * C:] * .016; lip = wind(probe, np.tile(V(0, -1, 0), (len(V2), 1)), lip)
    ps.append(pack(V2, N2, np.concatenate([tt, fl, lip]), WHITE * np.repeat([1, .45], [m, 5 * C])[:, None], np.stack([np.concatenate([fade, fade[-5 * C:] + 2]), np.full(m + 5 * C, .144)], 1), .80, trunk_w(V2)))
    b = lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 2] / .94) - .272) - .016, np.abs(p[:, 1] - .735) - .038) - .010
    v, n, t = mesh(b, (-.38, .66, -.38), (.38, .81, .38), .036); ps.append(pack(v, n, t, rgb('4a2c1a'), 0, .46, [('hips', .5), ('spine', .5)]))
    q = lambda p: np.maximum(np.abs(np.maximum(np.abs(p[:, 0]), np.abs(p[:, 1] - .735)) - .046) - .012, np.abs(p[:, 2] - .288) - .012) - .005
    v, n, t = mesh(q, (-.09, .65, .24), (.09, .82, .34), .015); ps.append(pack(v, n, t, rgb('d8b060'), 0, .28, [('hips', .5), ('spine', .5)], 1.0))
    for i, g in enumerate((-1, 1)):
        sh, d = V(*REST[f'arm{i}']), ARM * V(g, 1, 1); el, wr = sh + d * .20, sh + d * .39
        L = V(-.10, -.055, 0, .05, .10, .15, .20, .25, .30, .335); p = sh + d * L[:, None]; r = V(.066, .106, .118, .114, .108, .106, .110, .120, .134, .146)
        v, n, t, k = tube(p, r, 14, lambda i, x: .05 * np.sin(x * 3 + i * 17) * i, close=(True, False)); l = (v - sh) @ d; fo = sm(.15, .25, l); at = 1 - sm(-.06, .05, l)
        W = [(f'arm{i}', (1 - fo) * (1 - at)), (f'fore{i}', fo), ('chest', at)]; ps.append(pack(v, n, t, WHITE * .97, 0, .80, W))
        v, n, t, k = tube(np.array([sh + d * .31, sh + d * .336]), V(.138, .07), 14, close=(False, False)); ps.append(pack(v, n, t, WHITE * .5, 0, .80, f'fore{i}'))
        # pierna: pantalón que se arruga en la rodilla y entra en la bota
        th, kn, an = V(*REST[f'leg{i}']), V(*REST[f'shin{i}']), V(*REST[f'foot{i}']); Y = np.array([.70, .66, .60, .54, .48, .43, .395, .365, .335, .30, .26, .22]); p = np.stack([np.interp(-Y, [-th[1], -kn[1], -an[1]], [th[0], kn[0], an[0]]), Y, np.interp(-Y, [-th[1], -kn[1], -an[1]], [0, .012, .0])], 1)
        r = V(.095, .112, .114, .108, .101, .097, .096, .097, .094, .092, .090, .080); v, n, t, k = tube(p, r, 14, lambda i, x: .035 * np.sin(i * 34 + x) * i, close=(True, False)); s_ = 1 - sm(.31, .42, v[:, 1]); ps.append(pack(v, n, t, rgb('75665a'), 0, .82, [(f'leg{i}', 1 - s_), (f'shin{i}', s_)]))
        s = Skin(rgb('5a3820')).add(ball((an[0] + g * .005, .080, .085), (.108, .085, .185)), k=.05).add(cone((an[0], .10, -.015), (an[0], .235, -.005), .092, .104), k=.06).cut(lambda q: q[:, 1] - .010, k=.01)
        s.add(lambda q, a=an[0], g=g: np.maximum(ball((a + g * .005, .03, .085), (.120, .10, .197))(q), np.abs(q[:, 1] - .022) - .014) - .004, k=.008)
        v, n, t = mesh(s.at, (an[0] - .2, -.04, -.2), (an[0] + .2, .36, .36), .029); hot = v[:, 1:2] < .042; c = np.where(hot, rgb('241710')[None], rgb('6b4226')[None]); c = c + (rgb('8a5a34') - c) * (sm(.17, .22, v[:, 2]) * (v[:, 1] > .045))[:, None]; f = 1 - sm(.11, .19, v[:, 1]); ps.append(pack(v, n, t, c, 0, .48, [(f'foot{i}', f), (f'shin{i}', 1 - f)]))
        x = np.linspace(0, 2 * np.pi, 21); ring = np.stack([an[0] + np.cos(x) * .098, .245 + .006 * np.sin(x * 3), np.sin(x) * .098 - .005], 1); v, n, t, k = tube(ring, .034 * (1 + .14 * np.sin(x * 5)), 8, close=(False, False)); ps.append(pack(v, n, t, rgb('efe0c4') * .92, 0, .82, f'shin{i}'))
        for y, z, tl in ((.120, .03, .3),): x = np.linspace(-.1, np.pi + .1, 11); p = np.stack([an[0] + np.cos(x) * .104, y + .012 * np.sin(x), z + np.sin(x) * .088], 1); v, n, t, k = tube(p, np.full(11, .011), 6); ps.append(pack(v, n, t, rgb('2e1a10'), 0, .46, f'foot{i}'))
    # bufanda: dos vueltas que se cruzan, y una punta que cuelga adelante
    for R, y, w, ph in ((.262, 1.085, .066, 0.0), (.238, 1.155, .058, 1.9)):
        x = np.linspace(0, 2 * np.pi, 33); ring = np.stack([np.sin(x) * R, y + .016 * np.sin(x * 2 + ph) - .024 * np.cos(x), np.cos(x) * (R + .01) + .012], 1); v, n, t, k = tube(ring, w * (1 + .07 * np.sin(x * 7 + ph)), 10, lambda i, z: .06 * np.sin(z * 5 + i * 40), close=(False, False)); ps.append(pack(v, n, t, WHITE * .80, 0, .80, [('chest', .45), ('neck', .55)]))
    s = Skin(WHITE).add(ball((.115, 1.075, .270), (.060, .055, .050)), k=.02); v, n, t = mesh(s.at, (.02, .98, .18), (.21, 1.16, .36), .028); ps.append(pack(v, n, t, WHITE * .78, 0, .80, [('chest', .6), ('neck', .4)]))
    for q, (dx, long_, w) in enumerate(((.035, .30, .062), (-.040, .22, .052))):
        P = []; y = np.linspace(0, 1, 9)
        for k in y: c = V(.115 + dx * k * 1.3, 1.065 - long_ * k, .285 + .030 * np.sin(k * 2.6) + .02 * q); u = w * (.55 + .45 * min(1, k * 3)); x = np.linspace(0, 2 * np.pi, 11); P.append(c + np.stack([np.cos(x) * u, np.zeros(11), np.sin(x) * .016 + .008 * np.cos(np.cos(x) * 5)], 1))
        v, n, t = sheet(np.array(P)); cc = np.repeat(np.array(P).mean(1), 11, 0); n[np.einsum('ij,ij->i', n, v - cc) < 0] *= -1; k = np.repeat(y, 11); ps.append(pack(v, n, wind(v, n, t), np.where((k > .84)[:, None], WHITE * .80, WHITE * .80), 0, .80, [('scarf', sm(0, .3, k)), ('chest', 1 - sm(0, .3, k))]))
    # capa: una hoja con derecho y revés; UV = lugar en la tela, para el ribete y las ondas
    y = np.linspace(0, 1, 15); u = np.linspace(-1, 1, 21); P = np.zeros((15, 21, 3))
    for j, k in enumerate(y):
        a = u * (1.42 - .36 * sm(0, 1, k)); R = .262 + .020 * k + .175 * k ** 1.2 + .013 * k * np.cos(u * 14); Y = 1.115 - .715 * k - .05 * k * (1 - u * u) * 0 + .02 * k * np.cos(u * 14 + 1)
        P[j] = np.stack([np.sin(a) * R * (1.0 - .04 * k), Y + .035 * (1 - k) * np.abs(u) ** 2, -np.cos(a) * R * (.86 + .02 * k)], 1)
    v, n, t = sheet(P); n[n[:, 2] > 0] *= -1; Yv = v[:, 1]; w = [1 - sm(.88, .96, Yv)] ; c1 = 1 - sm(.80, 1.0, Yv); c2 = 1 - sm(.63, .83, Yv); c3 = 1 - sm(.44, .66, Yv); top = sm(1.03, 1.11, Yv)
    W = [('cape0', (1 - c1) * (1 - top)), ('chest', (1 - c1) * top), ('cape1', c1 - c2), ('cape2', c2 - c3), ('cape3', c3)]
    U, K2 = np.meshgrid(u * .5 + .5, y); uv = np.stack([U.ravel(), K2.ravel()], 1)
    ps.append(pack(v, n, wind(v, n, t), WHITE, uv, .78, W)); ps.append(pack(v - n * .010, -n, wind(v, -n, t), WHITE * .5, uv, .78, W))
    return ps
def paw(i):
    """Mano con antebrazo. Blanca: el color se lo pone quien la usa. La 1 agarra la varita."""
    g = (-1, 1)[i]; sh, d = V(*REST[f'arm{i}']), ARM * V(g, 1, 1); wr = sh + d * .39; ha = wr + d * .055; f = V(0, 0, 1); u = np.cross(d, f) * g
    s = Skin(WHITE).add(chain([sh + d * .27, wr], [.074, .080]), k=.03, long_=.9).add(ball(ha, (.100, .098, .096)), k=.05, long_=.7)
    for k in (-1, 0, 1): e = ha + d * .055 + f * k * .042; s.add(curve([e, e + d * .045 - u * .012, e + d * (.060 if not i else .045) - u * (.050 if not i else .075)], [.038, .036, .032], 3), k=.022, long_=.30)
    s.add(chain([ha + f * .055 + d * .0, ha + f * .085 + d * .045 - u * .03], [.034, .027]), k=.02, long_=.30)
    lo = np.minimum(sh, ha + d * .2) - .16; v, n, t = mesh(s.at, lo, np.maximum(sh, ha + d * .2) + .16, .030); keep = (((v - sh) @ d)[t] > .28).any(1); use = np.unique(t[keep]); new = np.full(len(v), -1); new[use] = np.arange(len(use)); v, n, t = v[use], n[use], new[t[keep]]
    _, c, L = s.at(v, True); L = L * sm(.30, .37, (v - sh) @ d); k = sm(.355, .425, (v - sh) @ d); return pack(v, n, t, WHITE, np.stack([np.clip(L, .1, 2), np.zeros(len(v))], 1), .90, [(f'fore{i}', 1 - k), (f'hand{i}', k)])

def dump(name, parts, bones, robe):
    head = []; blob = b''; at = sum(len(parts[i][1]['v']) for i in range(len(parts) - 1)) + robe
    grids = [skirt_grid(c, r, at).ravel().tolist() for c, r in ((1, 1), (2, 2), (4, 4))]  # la túnica se simplifica a mano: el simplificador automático le muerde el ruedo
    for key, m in parts:
        head.append([key, len(m['v']), len(m['t'])])
        for q in ('v', 'n', 'c', 'uv', 'uv2', 'b', 'w'): blob += np.asarray(m[q], '<f4').tobytes()
        blob += np.asarray(m['t'], '<i4').tobytes()
    open(f'{out}/{name}.json', 'w').write(json.dumps({'parts': head, 'rest': [list(map(float, q)) for q in bones], 'robe': grids, 'robe_at': [at, at + 22 * 81]})); open(f'{out}/{name}.bin', 'wb').write(blob); print(name, head)

if __name__ == '__main__':
    out = sys.argv[1]; common = body(); hands = [paw(0), paw(1)]
    for k in range(8):
        hair, hard, ears = head(k); tl, tb = tail(k); rest = dict(REST); rest['ear0'], rest['ear1'] = ears
        for i in range(4): rest[f'tail{i}'] = tb[i]
        fur = [hair]
        for h in hands: h = dict(h); c = h['c'].copy(); c[:, :3] = rgb(FUR[k]) * (.96 if k != 3 else 1); h['c'] = c; fur.append(h)
        if k == 6: fur = [hair] + [dict(q, uv=np.tile([.16, 0.0], (len(q['v']), 1))) for q in fur[1:]]
        if tl: fur.append(tl)
        dump(f'hero_{k}', [('hair', join(fur)), ('hard', join(hard + common))], [rest[b] for b in BONES], sum(len(q['v']) for q in hard))
