"""Prepara las texturas del bosque gigante a partir de los originales CC0 de Poly Haven.
Uso: python3 tools/grove/textures.py CARPETA_DE_ORIGINALES   (desde la raíz del repo)
La carpeta tiene un subdirectorio por modelo (moss_01, dandelion_01) con sus `textures/`
en 2K, y al lado el recorte de cada uno: moss_01_alpha.png, dandelion_01_alpha.png."""
import ast, glob, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '../../games/aventura/grove_tex')
SIZE = 2048

# `blur` y `bleed` son las mismas de tools/cine/textures.py, que no se puede importar porque corre al cargarse.
tree = ast.parse(open(os.path.join(HERE, '../cine/textures.py')).read())
tree.body = [n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name in ('blur', 'bleed')]
exec(compile(tree, 'cine/textures.py', 'exec'))

def main(src):
    template = open(os.path.join(HERE, '../cine/texture.import.txt')).read()
    os.makedirs(OUT, exist_ok=True)
    for name, model in [('moss', 'moss_01'), ('dandelion', 'dandelion_01')]:
        def one(kind):
            return Image.open(glob.glob(f'{src}/{model}/textures/*_{kind}_*')[0]).convert('RGB').resize((SIZE, SIZE), Image.LANCZOS)
        a = Image.open(f'{src}/{model}_alpha.png').convert('L').resize((SIZE, SIZE), Image.LANCZOS)
        c = bleed(one('diff'), a).convert('RGB')
        c.putalpha(a)
        c.save(f'{OUT}/{name}_c.webp', quality=86, alpha_quality=92, method=5, exact=True)
        r, g, _ = one('nor_gl').split()
        ao, rough, _ = one('arm').split()
        n = Image.merge('RGBA', (r, g, rough, ao)).resize((SIZE // 2, SIZE // 2), Image.LANCZOS)
        n.save(f'{OUT}/{name}_n.webp', quality=86, alpha_quality=80, method=5, exact=True)
        for k in 'cn':
            open(f'{OUT}/{name}_{k}.webp.import', 'w').write(template.replace('@FILE@', f'res://games/aventura/grove_tex/{name}_{k}.webp'))

main(sys.argv[1])
