import sys,re
sys.argv=['x','','','','/dev/null']
src=open('/home/user/wt/grove/tools/cine/textures.py').read()
src=src[:src.index("for q in [('bark'")].replace("TEMPLATE = open(sys.argv[4]).read()","TEMPLATE=''")
exec(src)
H='/tmp/claude-0/s/959188292020/scratchpad/grove/hv'
T=open('/home/user/wt/grove/tools/cine/texture.import.txt').read()
import os
out='/home/user/wt/grove/games/aventura/grove_tex'; os.makedirs(out,exist_ok=True)
for name,m,size in [('moss','moss_01',2048),('dandelion','dandelion_01',2048)]:
    g=lambda k:Image.open(glob.glob(f'{H}/{m}/textures/*_{k}_*')[0]).convert('RGB').resize((size,size),Image.LANCZOS)
    a=Image.open(f'{H}/{m}_alpha.png').convert('L').resize((size,size),Image.LANCZOS)
    rgb=bleed(g('diff'),a); c=rgb.convert('RGB'); c.putalpha(a); c.save(f'{out}/{name}_c.webp',quality=86,alpha_quality=92,method=5,exact=True)
    r,gg,_=g('nor_gl').split(); ao,ro,_=g('arm').split()
    n=Image.merge('RGBA',(r,gg,ro,ao)).resize((1024,1024),Image.LANCZOS); n.save(f'{out}/{name}_n.webp',quality=86,alpha_quality=80,method=5,exact=True)
    for k in 'cn': open(f'{out}/{name}_{k}.webp.import','w').write(T.replace('@FILE@',f'res://games/aventura/grove_tex/{name}_{k}.webp'))
