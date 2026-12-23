"""Texturas de Montaña de la Aurora a partir de originales CC0 de Poly Haven.
Uso: python3 textures.py CARPETA_ORIGINALES CARPETA_RAMAS_HORNEADAS SALIDA PLANTILLA_IMPORT
NOMBRE_c = color + recorte o altura; NOMBRE_n = relieve en RG, aspereza en B, oclusión en A."""
import glob, sys
import numpy as np
from PIL import Image, ImageFilter
src, baked, out, tpl = sys.argv[1:5]
TEMPLATE = open(tpl).read()

def one(t, mode='RGB', size=1024):
    im = Image.open(sorted(glob.glob(f'{src}/{t}'))[0])
    if im.mode.startswith('I'):
        a = np.asarray(im).astype(float); im = Image.fromarray((a / max(a.max(), 1) * 255).astype('uint8'))
    return im.convert(mode).resize((size, size), Image.LANCZOS)

def save(name, rgb, a, nor, rough, ao):
    c = rgb.convert('RGB').copy(); c.putalpha(a); c.save(f'{out}/{name}_c.webp', quality=88, method=4, exact=True)
    r, g, _ = nor.convert('RGB').split(); Image.merge('RGBA', (r, g, rough, ao)).save(f'{out}/{name}_n.webp', quality=88, method=4, exact=True)
    for k in 'cn': open(f'{out}/{name}_{k}.webp.import', 'w').write(TEMPLATE.replace('@FILE@', f'res://games/aventura/tex_aurora/{name}_{k}.webp'))

for name, folder in [('snow', 'snow_02'), ('rock', 'rock_face')]:
    t = f't/{folder}/textures/*'
    arm = glob.glob(f'{src}/{t}_arm_*')
    rough = one(f'{t}_arm_*').split()[1] if arm else one(f'{t}_rough_*', 'L')
    ao = one(f'{t}_arm_*').split()[0] if arm else Image.new('L', (1024, 1024), 255)
    rgb = one(f'{t}_diff*')
    save(name, rgb, rgb.convert('L').filter(ImageFilter.GaussianBlur(1)), one(f'{t}_nor_gl_*'), rough, ao)

# ramas de abeto: el abeto joven escaneado, de costado, hace de rama; dos tomas juntas la hacen tupida
col, nor = Image.new('RGBA', (1024, 1024)), Image.new('RGBA', (1024, 1024))
for i, pair in enumerate([('f1', 'f2'), ('f2', 'f3')]):
    for j, f in enumerate(pair):
        for k, to in (('c', col), ('n', nor)):
            im = Image.open(f'{baked}/{f}_{k}.png').convert('RGBA').crop((120, 20, 904, 1004))
            if j == 1 and k == 'c': im = im.transpose(Image.FLIP_LEFT_RIGHT)
            if j == 1 and k == 'n':
                im = im.transpose(Image.FLIP_LEFT_RIGHT); r, g, b, a = im.split(); im = Image.merge('RGBA', (r.point(lambda v: 255 - v), g, b, a))
            im = im.resize((500, 1012), Image.LANCZOS)
            to.alpha_composite(im, (i * 512 + 6, 6))
def blur(a, r):
    for axis in (0, 1):
        n = a.shape[axis]; c = np.concatenate([np.zeros_like(np.take(a, [0], axis)), np.cumsum(a, axis)], axis)
        hi, lo = np.minimum(np.arange(n) + r + 1, n), np.maximum(np.arange(n) - r, 0)
        a = (np.take(c, hi, axis) - np.take(c, lo, axis)) / (2 * r + 1)
    return a
def fill(im):  # estira el color fuera del recorte
    rgb = np.asarray(im.convert('RGBA')).astype(float); a = rgb[..., 3:] / 255
    acc, w = rgb[..., :3] * a, a
    res, done = acc.copy(), w.copy()
    for r in (2, 6, 20, 80):
        b, q = blur(acc, r), blur(w, r)
        m = (done[..., 0] < .5) & (q[..., 0] > 1e-3)
        res[m] = (b / np.maximum(q, 1e-4))[m]; done[m] = 1
    return Image.fromarray(np.clip(res, 0, 255).astype('uint8'))
save('fir', fill(col), col.split()[3], fill(nor), Image.new('L', col.size, 180), Image.new('L', col.size, 255))
