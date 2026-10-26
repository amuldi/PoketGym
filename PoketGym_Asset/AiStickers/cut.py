import sys,numpy as np
from PIL import Image,ImageFilter
from scipy import ndimage as ndi
def square_dilate(m,r):
    return ndi.maximum_filter(m.astype(np.uint8),size=2*r+1)>0
def cut_sheet(path,n=10,rows=2,cols=5):
    im=Image.open(path).convert('RGB'); a=np.asarray(im).astype(np.int16)
    h,w,_=a.shape
    edge=np.concatenate([a[:8].reshape(-1,3),a[-8:].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3)])
    bg=np.median(edge,axis=0)
    d=np.abs(a-bg).sum(axis=2)
    m=d>70
    m=ndi.binary_opening(m,iterations=1); m=ndi.binary_closing(m,iterations=3)
    lab,k=ndi.label(m)
    sizes=ndi.sum(m,lab,range(1,k+1))
    keep=[i+1 for i,s in enumerate(sizes) if s>0.004*h*w]
    comps=[]
    for i in keep:
        mm=ndi.binary_fill_holes(lab==i)
        ys,xs=np.where(mm); comps.append((mm,xs.mean(),ys.mean(),(xs.min(),ys.min(),xs.max(),ys.max())))
    return im,comps,bg
def order(comps,rows=2,cols=5):
    cs=sorted(comps,key=lambda c:c[2]); top=cs[:len(cs)//2] if len(cs)==10 else cs[:cols]; bot=cs[len(top):]
    return sorted(top,key=lambda c:c[1])+sorted(bot,key=lambda c:c[1])
def make_sticker(im,mm,bbox,out,size=768,border_frac=0.028,pad=0.06):
    x0,y0,x1,y1=bbox; w=x1-x0+1; hgt=y1-y0+1; L=max(w,hgt)
    r=int(L*border_frac)
    m_er=ndi.binary_erosion(mm,iterations=3)
    big=square_dilate(mm,r)
    # soften corners slightly so border is chunky but not razor-sharp
    big=ndi.binary_closing(big,iterations=2)
    pad_px=int(r*2.5)
    X0=max(0,x0-pad_px);Y0=max(0,y0-pad_px);X1=min(im.width,x1+pad_px+1);Y1=min(im.height,y1+pad_px+1)
    crop=np.asarray(im)[Y0:Y1,X0:X1]; big=big[Y0:Y1,X0:X1]; sub=m_er[Y0:Y1,X0:X1]; orig=mm[Y0:Y1,X0:X1]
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
