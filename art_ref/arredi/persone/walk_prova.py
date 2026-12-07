import sys,numpy as np
from PIL import Image
D='art_ref/body_master/altezze/'
def load(n): return np.array(Image.open(D+n+'.png').convert('RGBA'))
def crotch(a):
    al=a[...,3]>0; H=a.shape[0]
    for y in range(H-1,H//2,-1):
        r=np.where(al[y])[0]
        if len(r)==0: continue
        # count runs
        runs=1+int((np.diff(r)>1).sum())
        if runs==1: return y  # lowest row where legs are joined
    return H*2//3
def shift(a,rows,dx,dy,cols=None):
    """move pixels of given rows (and cols) by dx,dy; returns new array."""
    o=a.copy(); H,W=a.shape[:2]
    src=np.zeros_like(a)
    m=np.zeros(a.shape[:2],bool); m[rows[0]:rows[1],:]=True
    if cols is not None: m[:,:cols[0]]=False; m[:,cols[1]:]=False
    o[m]=0
    ys,xs=np.where(m&(a[...,3]>0))
    for y,x in zip(ys,xs):
        ny,nx=y+dy,x+dx
        if 0<=ny<H and 0<=nx<W: o[ny,nx]=a[y,x]
    return o
def front(a):
    c=crotch(a)+1; H,W=a.shape[:2]
    al=a[...,3]>0; mid=int(np.mean(np.where(al[c+1:])[1]))
    # left leg lifted 2px with foot, right leg planted; widen stance by 1
    o=shift(a,(c,H),0,0)
    left=shift(a,(c,H),-1,-2,(0,mid))
    right=shift(a,(c,H),1,0,(mid,W))
    out=np.zeros_like(a); 
    for part in (left,right):
        mm=part[...,3]>0; out[mm]=part[mm]
    keep=a.copy(); keep[c:,:]=0
    mm=out[...,3]>0; keep[mm]=out[mm]
    return keep
def side(a,c0=None):
    c=c0; H,W=a.shape[:2]
    al=a[...,3]>0; xs=np.where(al[c:])[1]; mid=int(np.mean(xs))
    # legs overlap in profile; split by a diagonal: back leg = left half pixels, front = right half
    big=np.zeros((H,W+6,4),np.uint8); big[:,3:3+W]=a
    back=big.copy(); front_=big.copy()
    for y in range(c,H):
        for x in range(big.shape[1]):
            if x<mid+3: front_[y,x]=0
            else: back[y,x]=0
    top=big.copy(); top[c:]=0
    out=top.copy()
    b=shift(back,(c,H),-2,-1); f=shift(front_,(c,H),2,0)
    for part in (b,f):
        mm=part[...,3]>0; out[mm]=part[mm]
    return out
if __name__=='__main__':
    b=sys.argv[1]
    CROTCH=crotch(load(b+'_normale'))+1
    parts=[(b+'_normale',None),(b+'_normale',front),(b+'_retro_normale',None),(b+'_retro_normale',front),(b+'_destra_normale',None),(b+'_destra_normale',lambda a:side(a,CROTCH))]
    ims=[]
    for n,f in parts:
        a=load(n); ims.append(f(a) if f else a)
    W=sum(i.shape[1] for i in ims)+8*len(ims); H=max(i.shape[0] for i in ims)
    c=Image.new('RGBA',(W,H),(155,118,80,255)); x=0
    for i in ims:
        im=Image.fromarray(i); c.paste(im,(x,H-i.shape[0]),im); x+=i.shape[1]+8
    c.resize((c.width*5,c.height*5),0).save(sys.argv[2])
