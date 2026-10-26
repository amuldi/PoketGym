import sys,os; sys.path.insert(0,'.')
import cut, roster
from PIL import Image
os.makedirs('png',exist_ok=True); os.makedirs('contact',exist_ok=True)
only=[int(a) for a in sys.argv[1:]] or range(30)
for n in only:
    oc=None
    for g in (14,10,7,5,3):
        im,comps,bg=cut.cut_sheet('sheets/s%02d.png'%n,grow=g); oc=cut.grid_comps(im,comps)
        if oc is not None: break
    if oc is None:
        im,comps,bg=cut.cut_sheet('sheets/s%02d.png'%n,grow=14)
        import numpy as np
        m=np.zeros((im.height,im.width),bool)
        for c in comps: m|=c[0]
        oc=cut.split_by_projection(im,m); print('projection split',n)
    if g!=14: print('grow',n,g)
    items=roster.SHEETS[n][4]
    cut.BAND = 26 if n in (24,25) else 10
    cut.CLAMP_ALL = n == 28
    cut.GLOBAL_DESPILL = n not in (7,)   # machines sheet has genuine lime-green paint
    W=Image.new('RGBA',(400*5,400*2),(58,58,62,255))
    for i,c in enumerate(oc):
        if c is None: print('MISSING',n,i,items[i][0]); continue
        out='png/%s.png'%items[i][0]
        cut.make_sticker(im,c[0],c[3],out,size=768)
        t=Image.open(out).resize((400,400)); W.paste(t,((i%5)*400,(i//5)*400),t)
    W.save('contact/c%02d.png'%n)
