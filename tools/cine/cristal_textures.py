"""Piedra, mármol y metal escaneados (Poly Haven, CC0) para los objetos que se tocan.
Uso: python3 cristal_textures.py CARPETA_ORIGINALES SALIDA PLANTILLA_IMPORT
NOMBRE_c = color y altura/oclusión · NOMBRE_n = relieve en RG, aspereza en B, oclusión en A."""
import glob, sys
from PIL import Image
src, out, tpl = sys.argv[1], sys.argv[2], open(sys.argv[3]).read()
N = 512

def one(folder, kind):
    found = sorted(glob.glob(f'{src}/t/{folder}/textures/*_{kind}*'))
    if not found and kind == 'arm':  # sin oclusión aparte: va blanca
        r = one(folder, 'rough').split()[0]
        return Image.merge('RGB', (Image.new('L', (N, N), 255), r, r))
    im = Image.open(found[0]).convert('RGB')
    return im.resize((N, N), Image.LANCZOS)

for name, folder in [('arenisca', 'sandstone_cracks'), ('marmol', 'marble_01'), ('metal', 'metal_plate_02')]:
    ao, rough, _ = one(folder, 'arm').split()
    r, g, _ = one(folder, 'nor_gl').split()
    c = one(folder, 'diff'); c.putalpha(ao)
    c.save(f'{out}/{name}_c.webp', quality=88, alpha_quality=80, method=6, exact=True)
    Image.merge('RGBA', (r, g, rough, ao)).save(f'{out}/{name}_n.webp', quality=88, alpha_quality=80, method=6, exact=True)
    for k in 'cn':
        open(f'{out}/{name}_{k}.webp.import', 'w').write(tpl.replace('@FILE@', f'res://games/aventura/cristal/tex/{name}_{k}.webp'))
