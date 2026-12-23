"""Arma la lámina de follaje: cuatro ramitas compuestas hoja por hoja con hojas escaneadas (Poly
Haven, CC0), y la lámina de hojas sueltas para las que caen o tapan el sendero.
Uso: python3 leaves.py CARPETA_ORIGINALES SALIDA PLANTILLA_IMPORT"""
import glob, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
src, out, TEMPLATE = sys.argv[1], sys.argv[2], open(sys.argv[3]).read()
rng = np.random.default_rng(11)

def load(folder, what, size=1024):
    f = sorted(glob.glob(f'{src}/m/{folder}/textures/*leaves_{what}*'))[-1]
    return np.asarray(Image.open(f).convert('RGB').resize((size, size), Image.LANCZOS)).astype(np.float32) / 255

def alpha(folder, size=1024):
    return np.asarray(Image.open(f'{src}/a/{folder}__leaves_alpha.png').convert('L').resize((size, size), Image.LANCZOS)).astype(np.float32) / 255

def pieces(folder, least, size=1024):
    """Separa cada hoja de la lámina: [color, normal, recorte], con el cabo abajo."""
    c, n, a = load(folder, 'diff', size), load(folder, 'nor_gl', size), alpha(folder, size)
    lab, k = ndimage.label(a > .5)
    res = []
    for i, s in enumerate(ndimage.find_objects(lab)):
        mask = lab[s] == i + 1
        if mask.sum() < least: continue
        s = tuple(slice(max(0, q.start - 3), q.stop + 3) for q in s)
        k = a[s] * ndimage.binary_dilation(lab[s] == i + 1, iterations=2)
        res.append([bleed(c[s], np.where(k > .85, 1, 0)), n[s], k])  # el fondo negro de la lámina no tiene que asomar por el borde
    return res

def spin(leaf, deg, scale, wide=1.0):
    """Gira y escala una hoja; las normales giran con ella."""
    c, n, a = leaf
    rgba = np.dstack([c, a]); h, w = a.shape
    def turn(x, fill):
        im = [Image.fromarray(x[..., i]).resize((max(2, int(w * scale * wide)), max(2, int(h * scale))), Image.LANCZOS).rotate(deg, Image.BICUBIC, expand=True, fillcolor=fill[i]) for i in range(x.shape[2])]
        return np.dstack([np.asarray(i) for i in im])
    q = turn(rgba, (0, 0, 0, 0)); m = turn(n, (.5, .5, 1))
    t = np.deg2rad(deg); x, y = m[..., 0] * 2 - 1, m[..., 1] * 2 - 1
    m[..., 0], m[..., 1] = (x * np.cos(t) - y * np.sin(t)) * .5 + .5, (x * np.sin(t) + y * np.cos(t)) * .5 + .5
    return q, m

class Cell:
    def __init__(s, size):
        s.n = size; s.c = np.zeros((size, size, 3), np.float32); s.a = np.zeros((size, size), np.float32)
        s.m = np.zeros((size, size, 3), np.float32); s.m[...] = (.5, .5, 1)
    def put(s, q, m, x, y, shade=.45):
        h, w = q.shape[:2]; x0, y0 = int(x - w / 2), int(y - h / 2)
        def drop(a, dx, dy, k):  # sombra de esta hoja sobre las de abajo: sin esto es una mancha
            X, Y = x0 + dx, y0 + dy
            sx, sy = max(0, -X), max(0, -Y); ex, ey = min(w, s.n - X), min(h, s.n - Y)
            if ex > sx and ey > sy: s.c[Y + sy:Y + ey, X + sx:X + ex] *= (1 - k * a[sy:ey, sx:ex])[..., None]
        drop(ndimage.gaussian_filter(q[..., 3], s.n * .006), int(s.n * .004), int(s.n * .011), shade)
        sx, sy = max(0, -x0), max(0, -y0); ex, ey = min(w, s.n - x0), min(h, s.n - y0)
        if ex <= sx or ey <= sy: return
        a = np.clip(q[sy:ey, sx:ex, 3], 0, 1)[..., None]; S = (slice(y0 + sy, y0 + ey), slice(x0 + sx, x0 + ex))
        col = q[sy:ey, sx:ex, :3] 
        s.c[S] = s.c[S] * (1 - a) + col * a; s.m[S] = s.m[S] * (1 - a) + m[sy:ey, sx:ex] * a
        s.a[S] = np.maximum(s.a[S], a[..., 0])
    def twig(s, p0, p1, r0, r1, color):
        n = int(np.hypot(*(np.subtract(p1, p0)))) + 1
        for t in np.linspace(0, 1, n):
            x, y = p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t; r = r0 + (r1 - r0) * t
            x0, x1, y0, y1 = int(x - r - 1), int(x + r + 2), int(y - r - 1), int(y + r + 2)
            if x0 < 0 or y0 < 0 or x1 >= s.n or y1 >= s.n: continue
            Y, X = np.mgrid[y0:y1, x0:x1]; d = np.hypot(X - x, Y - y) / r; k = d < 1
            s.c[y0:y1, x0:x1][k] = (np.asarray(color) * (1.15 - .5 * d[..., None]))[k]; s.a[y0:y1, x0:x1][k] = 1
            s.m[y0:y1, x0:x1][k] = np.dstack([(X - x) / r * .4 + .5, .5 - (Y - y) / r * .4, np.full_like(d, .9)])[k]

def tone(q, bright, warm):
    q = q.copy(); q[..., :3] = np.clip(q[..., :3] * bright * np.array([1 + warm, 1.0, 1 - .6 * warm], np.float32), 0, 1); return q

def tilt(m, x, y):
    m = m.copy(); m[..., 0] = np.clip(m[..., 0] + x, 0, 1); m[..., 1] = np.clip(m[..., 1] + y, 0, 1); return m

def spray(leaves, size, count, boughs, base_scale, hue=(1.0, 0.0), spread=58):
    """Una rama con ramitas: nace abajo al medio y se abre."""
    s = Cell(size); twigs = []
    wood = np.array([.26, .19, .12]) 
    def grow(p, ang, length, r, depth):
        steps = 7; path = [p]; a = ang
        for i in range(steps):
            a += rng.normal(0, 5); q = path[-1]
            path.append((q[0] + np.sin(np.deg2rad(a)) * length / steps, q[1] - np.cos(np.deg2rad(a)) * length / steps))
        twigs.append((path, a, r, depth))
        if depth == 0:
            for i in range(boughs):
                t = .16 + .72 * i / max(1, boughs - 1); k = path[int(t * steps)]; sg = 1 if i % 2 else -1
                grow(k, ang + sg * rng.uniform(34, spread), length * rng.uniform(.40, .56) * (1.12 - .5 * t), r * .55, 1)
    grow((size * .5, size * .985), rng.normal(0, 3), size * .80, size * .0075, 0)
    for path, a, r, d in twigs:
        for i in range(len(path) - 1): s.twig(path[i], path[i + 1], r * (1 - .09 * i), r * (1 - .09 * (i + 1)), wood)
    todo = []
    for path, a, r, d in twigs:
        n = count if d else int(count * 1.1)
        for i in range(n):
            t = (i + .6) / n * .97 + .03
            if d == 0 and t < .3: continue
            j = min(int(t * 7), 6); f = t * 7 - j; p, q = path[j], path[j + 1]
            x, y = p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f
            ang = np.rad2deg(np.arctan2(q[0] - p[0], p[1] - q[1])); sg = 1 if i % 2 else -1
            todo.append((x, y, ang + (sg * rng.uniform(38, 66) * (1 - .75 * (i >= n - 1)) + rng.normal(0, 9)), rng.uniform(.72, 1.08) * (1.0 - .25 * t), rng.random()))
    todo.sort(key=lambda q: q[4])
    for x, y, ang, sc, z in todo:
        leaf = leaves[rng.integers(len(leaves))]
        k = base_scale * sc * size / 1024
        q, m = spin(leaf, -ang, k, rng.uniform(.62, 1.0))
        h = leaf[2].shape[0] * k * .5
        q = tone(q, hue[0] * rng.uniform(.78, 1.22) * (.62 + .5 * z), hue[1] + rng.normal(0, .06))
        s.put(q, tilt(m, rng.normal(0, .13), rng.normal(0, .13)), x + np.sin(np.deg2rad(ang)) * h, y - np.cos(np.deg2rad(ang)) * h)
    return s

def bleed(c, a):
    i = ndimage.distance_transform_edt(a < .5, return_distances=False, return_indices=True)
    return c[i[0], i[1]]

def save(name, cells, side, quality=90):
    n = cells[0].n; w = side * n; h = (len(cells) + side - 1) // side * n
    c, m, a = np.zeros((h, w, 3), np.float32), np.zeros((h, w, 3), np.float32), np.zeros((h, w), np.float32)
    for i, s in enumerate(cells):
        S = (slice(i // side * n, i // side * n + n), slice(i % side * n, i % side * n + n))
        s.a[:6] = 0; s.a[-6:] = 0; s.a[:, :6] = 0; s.a[:, -6:] = 0
        c[S], m[S], a[S] = bleed(s.c, s.a), bleed(s.m, s.a), s.a
    u8 = lambda x: (np.clip(x, 0, 1) * 255 + .5).astype('uint8')
    Image.fromarray(np.dstack([u8(c), u8(a)])).save(f'{out}/{name}_c.webp', quality=quality, alpha_quality=92, method=4, exact=True)
    Image.fromarray(np.dstack([u8(m[..., 0]), u8(m[..., 1]), np.full(a.shape, 135, 'uint8'), np.full(a.shape, 255, 'uint8')])).save(f'{out}/{name}_n.webp', quality=quality - 4, alpha_quality=80, method=4, exact=True)
    for k in 'cn': open(f'{out}/{name}_{k}.webp.import', 'w').write(TEMPLATE.replace('@FILE@', f'res://games/cine/tex/{name}_{k}.webp'))

isl = pieces('island_tree_02', 4000)
jac = []
jc, jn = load('jacaranda_tree', 'diff'), load('jacaranda_tree', 'nor_gl')
ja = np.clip((ndimage.gaussian_filter(jc.max(2), .7) - .13) * 9, 0, 1)
for x0, y0, x1, y1, k in [(150, 20, 1015, 480, 1), (0, 330, 440, 712, 1), (240, 600, 1015, 1020, 3)]:  # cada hoja, con el cabo abajo
    p = [np.rot90(q[y0:y1, x0:x1], k).copy() for q in (jc, jn, ja)]
    lab, n = ndimage.label(p[2] > .3); big = lab == 1 + np.argmax(ndimage.sum(p[2], lab, range(1, n + 1)))
    p[2] = p[2] * ndimage.binary_dilation(big, iterations=2)
    x, y = p[1][..., 0].copy(), p[1][..., 1].copy(); sg = 1 if k == 1 else -1
    p[1][..., 0], p[1][..., 1] = .5 + sg * (.5 - y), .5 + sg * (x - .5); jac.append(p)
if __name__ == '__main__':
    save('leaves', [spray(isl, 1024, 15, 11, .32, (1.16, .0)), spray(isl, 1024, 13, 10, .37, (.98, -.12), 66),
                   spray(isl, 1024, 12, 9, .40, (1.05, .05), 76), spray(jac, 1024, 6, 8, .44, (1.25, -.04), 70)], 2)
    # hojas sueltas: ocho, de verde a marrón seco, para el aire y el suelo
    loose = []
    for i, (warm, k) in enumerate([((.95, .62, .26), .9), ((.74, .44, .22), .8), ((.55, .33, .19), .85), ((1.0, .78, .28), .55), ((.62, .40, .24), .9), ((.90, .50, .18), .85), ((.50, .34, .22), .95), ((.8, .9, .4), .25)]):
        s = Cell(256); leaf = isl[i % len(isl)]
        q, m = spin(leaf, 0, 236 / leaf[2].shape[0], 1.15)
        g = q[..., :3].mean(2, keepdims=True) * 2.1
        q[..., :3] = np.clip(q[..., :3] * (1 - k) + g * np.array(warm, np.float32) * k, 0, 1)
        s.put(q, m, 128, 128, 0); loose.append(s)
    save('loose', loose, 4)
