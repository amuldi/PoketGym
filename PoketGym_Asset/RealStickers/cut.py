import sys,numpy as np
from PIL import Image,ImageFilter
from scipy import ndimage as ndi
def square_dilate(m,r):
    return ndi.maximum_filter(m.astype(np.uint8),size=2*r+1)>0
THRESH=24
def cut_sheet(path,n=10,rows=2,cols=5,grow=14):
    im=Image.open(path).convert('RGB'); a=np.asarray(im).astype(np.int16)
    h,w,_=a.shape
    edge=np.concatenate([a[:8].reshape(-1,3),a[-8:].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3)])
    bg=np.median(edge,axis=0)
    d=np.abs(a-bg).sum(axis=2)
    near=ndi.uniform_filter(d.astype(np.float32),size=3)<=THRESH
    lab_bg,_=ndi.label(near)
    border=np.unique(np.concatenate([lab_bg[0],lab_bg[-1],lab_bg[:,0],lab_bg[:,-1]])); border=border[border>0]
    bgmask=np.isin(lab_bg,border)
    gs=a[...,1]-np.maximum(a[...,0],a[...,2])
    # enclosed background (between legs, inside wheels): same flat colour, any position
    neon=ndi.uniform_filter(((gs>170)&(a[...,1]>215)).astype(np.float32),size=3)>0.6
    m=~(bgmask|neon)
    m=ndi.binary_opening(m,iterations=2)
    # fill only tiny holes
    holes=ndi.binary_fill_holes(m)&~m; hl,hk=ndi.label(holes)
    if hk:
        hs=ndi.sum(holes,hl,range(1,hk+1)); small=np.isin(hl,[i+1 for i,v in enumerate(hs) if v<120]); m|=small
    # merge fragments (tails, flames) that sit close together, keep separate subjects apart
    grown=ndi.binary_dilation(m,iterations=grow)
    lab,k=ndi.label(grown)
    comps=[]
    for i in range(1,k+1):
        mm=m&(lab==i)
        if mm.sum()<0.004*h*w: continue
        ys,xs=np.where(mm); comps.append((mm,xs.mean(),ys.mean(),(xs.min(),ys.min(),xs.max(),ys.max())))
    return im,comps,bg
def grid_comps(im,comps,rows=2,cols=5):
    if len(comps)!=rows*cols: return None
    cs=sorted(comps,key=lambda c:c[2]); top=sorted(cs[:cols],key=lambda c:c[1]); bot=sorted(cs[cols:],key=lambda c:c[1])
    return top+bot
def order(comps,rows=2,cols=5):
    cs=sorted(comps,key=lambda c:c[2]); top=cs[:len(cs)//2] if len(cs)==10 else cs[:cols]; bot=cs[len(top):]
    return sorted(top,key=lambda c:c[1])+sorted(bot,key=lambda c:c[1])
GLOBAL_DESPILL=True
BAND=10
CLAMP_ALL=False
def make_sticker(im,mm,bbox,out,size=768,border_frac=0.010,pad=0.06):
    x0,y0,x1,y1=bbox; w=x1-x0+1; hgt=y1-y0+1; L=max(w,hgt)
    r=int(L*border_frac)
    m_er=ndi.binary_erosion(mm,iterations=4)
    big=square_dilate(mm,r)
    # soften corners slightly so border is chunky but not razor-sharp
    big=ndi.binary_closing(big,iterations=2)
    pad_px=int(r*2.5)
    X0=max(0,x0-pad_px);Y0=max(0,y0-pad_px);X1=min(im.width,x1+pad_px+1);Y1=min(im.height,y1+pad_px+1)
    crop=np.asarray(im)[Y0:Y1,X0:X1]; big=big[Y0:Y1,X0:X1]; sub=m_er[Y0:Y1,X0:X1]; orig=mm[Y0:Y1,X0:X1]
    # despill: pull green fringe out of the outer band of the subject
    band=orig if CLAMP_ALL else orig & ~ndi.binary_erosion(orig,iterations=BAND)
    c16=crop.astype(np.int16)
    lim=np.maximum(c16[...,0],c16[...,2])+8
    c16[...,1]=np.where(band&(c16[...,1]>lim-4),np.minimum(c16[...,1],lim-4),c16[...,1])
    if GLOBAL_DESPILL:
        gs2=c16[...,1]-np.maximum(c16[...,0],c16[...,2])
        hot=(gs2>110)&(c16[...,1]>175)
        c16[...,1]=np.where(hot,np.maximum(c16[...,0],c16[...,2])+4,c16[...,1])
    crop=c16.astype(np.uint8)
    H,W=big.shape
    out_rgba=np.zeros((H,W,4),np.uint8)
    # shadow + thin outline
    outline=square_dilate(big,max(2,r//4))
    sh=np.roll(np.roll(outline,int(r*.5),axis=0),int(r*.15),axis=1)
    sh_img=Image.fromarray((sh*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r*.25))
    shadow=np.asarray(sh_img).astype(np.float32)/255*0.28
    base=np.zeros((H,W,4),np.float32)
    base[...,:3]=(27,37,64); base[...,3]=shadow*255
    # outline layer
    ol=outline.astype(np.float32)*0.55
    base_rgb=np.where(outline[...,None],np.array([27,37,64]),base[...,:3])
    alpha=np.maximum(base[...,3],ol*255)
    # white border
    white=big
    rgb=np.where(white[...,None],np.array([252,251,246]),base_rgb).astype(np.float32)
    alpha=np.where(white,255,alpha)
    # subject on top (eroded mask, feathered)
    sm=Image.fromarray((sub*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    sa=np.asarray(sm).astype(np.float32)/255
    rgb=rgb*(1-sa[...,None])+crop.astype(np.float32)*sa[...,None]
    res=np.dstack([rgb,alpha]).astype(np.uint8)
    img=Image.fromarray(res,'RGBA')
    bb=img.getchannel('A').point(lambda v:255 if v>8 else 0).getbbox(); img=img.crop(bb)
    s=size*(1-2*pad)/max(img.size); img=img.resize((max(1,int(img.width*s)),max(1,int(img.height*s))),Image.LANCZOS)
    canvas=Image.new('RGBA',(size,size),(0,0,0,0)); canvas.paste(img,((size-img.width)//2,(size-img.height)//2),img); canvas.save(out)
if __name__=='__main__':
    p=sys.argv[1]; im,comps,bg=cut_sheet(p); print(len(comps),'components',bg)
    oc=order(comps)
    for i,c in enumerate(oc): make_sticker(im,c[0],c[3],'t_%d.png'%i)


def split_by_projection(im,m,rows=2,cols=5):
    """Fallback for sheets whose subjects touch: cut the mask along the emptiest lines near the expected grid."""
    H,W=m.shape
    rs=m.sum(axis=1); lo,hi=int(H*.4),int(H*.6); yc=lo+int(np.argmin(rs[lo:hi]))
    bands=[(0,yc),(yc,H)]; out=[]
    for (y0,y1) in bands:
        cs=m[y0:y1].sum(axis=0); cuts=[0]
        for k in range(1,cols):
            c=int(W*k/cols); w=int(W*0.05); a=max(c-w,cuts[-1]+10); b=min(c+w,W-10)
            cuts.append(a+int(np.argmin(cs[a:b])))
        cuts.append(W)
        for i in range(cols):
            mm=np.zeros_like(m); mm[y0:y1,cuts[i]:cuts[i+1]]=m[y0:y1,cuts[i]:cuts[i+1]]
            lab,k=ndi.label(ndi.binary_dilation(mm,iterations=6))
            if k>1:
                sizes=ndi.sum(mm,lab,range(1,k+1)); keep=[j+1 for j,v in enumerate(sizes) if v>0.03*max(sizes)]
                mm=mm&np.isin(lab,keep)
            ys,xs=np.where(mm); out.append((mm,xs.mean(),ys.mean(),(xs.min(),ys.min(),xs.max(),ys.max())))
    return out
