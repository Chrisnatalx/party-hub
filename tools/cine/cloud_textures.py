"""Texturas de la Ciudad de las Nubes, a partir de los originales CC0 de Poly Haven.
Uso: python3 -I cloud_textures.py CARPETA_ORIGINALES SALIDA PLANTILLA_IMPORT
Igual que textures.py: NOMBRE_c (color) y NOMBRE_n (relieve en RG, aspereza en B, oclusión en A)."""
import glob, sys
from PIL import Image
src, out, tpl = sys.argv[1:4]
TEMPLATE = open(tpl).read()

def one(folder, kind, mode, size):
    f = sorted(glob.glob(f'{src}/t/{folder}/textures/*_{kind}*'))
    return Image.open(f[0]).convert(mode).resize((size, size), Image.LANCZOS) if f else None

for name, folder, size, color in [('stone', 'white_sandstone_blocks_02', 1024, 1), ('cliff', 'marble_cliff_04', 1024, 1), ('tile', 'marble_01', 1024, 1), ('plain', 'sandstone_cracks', 1024, 1), ('cloth', 'quatrefoil_jacquard_fabric', 512, 0)]:
    arm = one(folder, 'arm', 'RGB', size)
    rough = arm.split()[1] if arm else one(folder, 'rough', 'L', size)
    ao = arm.split()[0] if arm else Image.new('L', (size, size), 255)
    r, g, _ = one(folder, 'nor_gl', 'RGB', size).split()
    Image.merge('RGBA', (r, g, rough, ao)).save(f'{out}/{name}_n.webp', quality=88, alpha_quality=85, method=4, exact=True)
    if color:
        im = one(folder, 'diff', 'RGB', size)
        if name == 'plain':  # la misma piedra, sin el naranja: mármol crema
            im = Image.blend(im, im.convert('L').convert('RGB'), 0.72).point(lambda v: min(255, int(v * 1.18)))
        im.save(f'{out}/{name}_c.webp', quality=88, method=4)
    for k in 'cn'[0 if color else 1:]: open(f'{out}/{name}_{k}.webp.import', 'w').write(TEMPLATE.replace('@FILE@', f'res://games/aventura/cloud/{name}_{k}.webp'))
