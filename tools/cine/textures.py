"""Prepara las texturas del bosque de cine a partir de los originales CC0 de Poly Haven.
Uso: python3 textures.py CARPETA_ORIGINALES CARPETA_RAMAS_HORNEADAS SALIDA
Cada material queda en dos archivos: NOMBRE_c (color + recorte o altura) y NOMBRE_n
(relieve en RG, aspereza en B, oclusión en A)."""
import glob, sys
import numpy as np
from PIL import Image
src, baked, out = sys.argv[1:4]
TEMPLATE = open(sys.argv[4]).read()
ONLY = sys.argv[5:]  # nombres sueltos, para rehacer sólo esos

def one(pattern, mode='RGB', size=None):
    f = sorted(glob.glob(f'{src}/{pattern}'))
    assert f, pattern
    im = Image.open(f[0])
    if im.mode.startswith('I'):
        a = np.asarray(im).astype(float); im = Image.fromarray((a / max(a.max(), 1) * 255).astype('uint8'))
    im = im.convert(mode)
    return im.resize((size, size), Image.LANCZOS) if size and im.size != (size, size) else im

def blur(a, r):
    for axis in (0, 1):
        n = a.shape[axis]; c = np.concatenate([np.zeros_like(np.take(a, [0], axis)), np.cumsum(a, axis)], axis)
        hi, lo = np.minimum(np.arange(n) + r + 1, n), np.maximum(np.arange(n) - r, 0)
        a = (np.take(c, hi, axis) - np.take(c, lo, axis)) / (2 * r + 1)
    return a

def bleed(rgb, a):
    """Estira el color por fuera del recorte: sin esto las hojas tienen borde negro."""
    acc, w = np.asarray(rgb).astype(float) * (np.asarray(a)[..., None] > 128), (np.asarray(a) > 128).astype(float)
    res, done = acc.copy(), w.copy()
    for r in (2, 6, 18, 60):
        b = [blur(acc[..., i], r) for i in range(3)]
        q = blur(w, r)
        fill = (done < .5) & (q > 1e-3)
        for i in range(3): res[..., i][fill] = b[i][fill] / q[fill]
        done[fill] = 1
    res[done < .5] = res[done >= .5].mean(0)
    return Image.fromarray(np.clip(res, 0, 255).astype('uint8'))

def save(name, rgb, a, nor, rough, ao):
    if ONLY and name not in ONLY: return
    c = rgb.convert('RGB').copy(); c.putalpha(a); c.save(f'{out}/{name}_c.webp', quality=90, alpha_quality=95, method=4, exact=True)
    r, g, _ = nor.split(); Image.merge('RGBA', (r, g, rough, ao)).save(f'{out}/{name}_n.webp', quality=92, alpha_quality=90, method=4, exact=True)
    for k in 'cn': open(f'{out}/{name}_{k}.webp.import', 'w').write(TEMPLATE.replace('@FILE@', f'res://games/cine/tex/{name}_{k}.webp'))

def surface(name, folder, size, height=None):
    t = f't/{folder}/textures/*'
    arm = glob.glob(f'{src}/{t}_arm_*')
    rough = one(f'{t}_arm_*', size=size).split()[1] if arm else one(f'{t}_rough_*', 'L', size)
    ao = one(f'{t}_arm_*', size=size).split()[0] if arm else Image.new('L', (size, size), 255)
    save(name, one(f'{t}_diff*', size=size), one(f'a/{folder}__disp.*', 'L', size) if height else Image.new('L', (size, size), 255), one(f'{t}_nor_gl_*', size=size), rough, ao)

def model(name, folder, size, alpha=None):
    t = f'm/{folder}/textures/*'
    if glob.glob(f'{src}/{t}_arm_*'): ao, rough, _ = one(f'{t}_arm_*', size=size).split()
    else: ao, rough = Image.new('L', (size, size), 255), one(f'{t}_rough_*', 'L', size)
    rgb = one(f'{t}_diff_*', size=size)
    a = one(f'a/{alpha}.png', 'L', size) if alpha else Image.new('L', (size, size), 255)
    save(name, bleed(rgb, a) if alpha else rgb, a, one(f'{t}_nor_gl_*', size=size), rough, ao)

for q in [('bark', 'bark_brown_02', 2048, 1), ('litter', 'forest_leaves_02', 2048, 1), ('path', 'forest_ground_04', 2048, 1), ('mossy', 'forrest_ground_01', 2048, 1), ('wool', 'knitted_fleece', 1024)]:
    if not ONLY or q[0] in ONLY: surface(*q)
for q in [('rocks_a', 'rock_moss_set_01', 2048), ('rocks_b', 'rock_moss_set_02', 2048), ('log', 'dead_tree_trunk', 2048), ('twigs', 'dry_branches_medium_01', 1024),
          ('fern', 'fern_02', 2048, 'fern_02__Alpha'), ('grass', 'grass_medium_01', 1024, 'grass_medium_01__Alpha'), ('reed', 'grass_medium_02', 1024, 'grass_medium_02__Alpha'),
          ('celandine', 'celandine_01', 1024, 'celandine_01__Alpha'), ('periwinkle', 'periwinkle_plant', 1024, 'periwinkle_plant__opacity'), ('weed', 'weed_plant_02', 1024, 'weed_plant_02__Alpha'), ('nettle', 'nettle_plant', 1024, 'nettle_plant__Alpha')]:
    if not ONLY or q[0] in ONLY: model(*q)

# follaje: cuatro ramas horneadas de árboles escaneados, con borde irregular
col, nor = Image.new('RGBA', (2048, 2048)), Image.new('RGB', (2048, 2048), (128, 128, 255))
rng = np.random.default_rng(3)
for i, (f, box) in enumerate([('isl', (60, 520, 1060, 1520)), ('isl', (1010, 520, 2010, 1520)), ('sma', (560, 520, 1560, 1520)), ('is2', (520, 520, 1520, 1520))]):
    c = Image.open(f'{baked}/{f}_c.png').convert('RGBA').crop(box).resize((1000, 1000), Image.LANCZOS)
    n = Image.open(f'{baked}/{f}_n.png').convert('RGBA').crop(box).resize((1000, 1000), Image.LANCZOS)
    y, x = np.mgrid[-1:1:1000j, -1:1:1000j]
    rough = np.asarray(Image.fromarray(rng.random((14, 14)).astype('float32')).resize((1000, 1000), Image.BICUBIC)) + .5 * np.asarray(Image.fromarray(rng.random((70, 70)).astype('float32')).resize((1000, 1000), Image.BICUBIC))
    keep = np.hypot(x, y) + (rough - .75) * .55 < .90
    a = np.asarray(c.split()[3]) * keep
    at = (i % 2 * 1024 + 12, i // 2 * 1024 + 12)
    al = Image.fromarray(a.astype('uint8')); b = bleed(c.convert('RGB'), al); b.putalpha(al); col.paste(b, at)
    nn = n.convert('RGB'); nor.paste(bleed(nn, al), at)
save('leaves', col.convert('RGB'), col.split()[3], nor, Image.new('L', col.size, 150), Image.new('L', col.size, 255))
