"""Gemini furniture sheet (green background) to one native-pixel PNG per piece.

python furniture_to_native.py DIR PIECES PITCH_MIN PITCH_MAX [COLOURS]
DIR holds src.jpg. PIECES is JSON {"name": [x0, x1, y0, y1]} in source pixels.
PITCH is how many source pixels make one drawn pixel: try 9 15, or 4 9 for
wide pieces. ALL_GREEN=1 keys every green pixel, for pieces with gaps (bars). Writes DIR/name.png and DIR/prev.png. Needs numpy, scipy, Pillow.
"""
import sys,numpy as np
from PIL import Image
d=sys.argv[1]; a=np.asarray(Image.open(d+'/src.jpg').convert('RGB')).astype(int)
g=(a[...,1]>110)&(a[...,1]-a[...,0]>50)&(a[...,1]-a[...,2]>50)
g0=g.copy()
# keep only green connected to the sheet border: leaves green foliage inside pieces
import os
from scipy import ndimage as _nd
_bg=np.median(np.concatenate([a[0],a[-1],a[:,0],a[:,-1]]),axis=0); g=g&(np.abs(a-_bg).sum(-1)<70)
_l,_n=_nd.label(g); _e=set(_l[0].tolist()+_l[-1].tolist()+_l[:,0].tolist()+_l[:,-1].tolist())-{0}
g=np.isin(_l,list(_e)) if not os.environ.get('ALL_GREEN') else g0
def best(e):
    b=(-1,)
    pos=np.arange(len(e))+1
    for p in np.arange(float(sys.argv[3]),float(sys.argv[4]),.01):
        z=abs((e*np.exp(2j*np.pi*pos/p)).sum())/e.sum()
        if z>b[0]: b=(z,p,(np.angle((e*np.exp(2j*np.pi*pos/p)).sum())/(2*np.pi)*p)%p)
    return b
import json
P=json.loads(sys.argv[2])
for n,(x0,x1,y0,y1) in P.items():
    s=a[y0:y1,x0:x1]; k=g[y0:y1,x0:x1]
    ex=np.abs(np.diff(s,axis=1)).sum(-1); ey=np.abs(np.diff(s,axis=0)).sum(-1)
    ex=np.where(ex>40,ex,0).sum(0).astype(float); ey=np.where(ey>40,ey,0).sum(1).astype(float)
    bx,by=best(ex),best(ey); print(n,'x',np.round(bx,2),'y',np.round(by,2))
    cx=np.arange(bx[2]+bx[1]/2,s.shape[1]-3,bx[1]).astype(int); cy=np.arange(by[2]+by[1]/2,s.shape[0]-3,by[1]).astype(int)
    o=np.zeros((len(cy),len(cx),4),np.uint8)
    for j,y in enumerate(cy):
        for i,x in enumerate(cx):
            q=s[y-2:y+3,x-2:x+3].reshape(-1,3); m=k[y-2:y+3,x-2:x+3].reshape(-1)
            if m.mean()>.4: continue
            o[j,i,:3]=np.median(q[~m],axis=0); o[j,i,3]=255
    # drop specks: keep rows/cols with >3 px
    al=o[...,3]>0; r=np.where(al.sum(1)>3)[0]; c=np.where(al.sum(0)>3)[0]; o=o[r[0]:r[-1]+1,c[0]:c[-1]+1]
    im=Image.fromarray(o); q=np.asarray(im.convert('RGB').quantize(int(sys.argv[5]) if len(sys.argv)>5 else 20,method=Image.Quantize.MEDIANCUT).convert('RGBA')).copy(); q[...,3]=o[...,3]; q[q[...,3]==0]=0
    im=Image.fromarray(q); im.save(d+'/'+n+'.png'); print(im.size)
o=Image.new('RGBA',(1700,640),(155,118,80,255)); x=20
for n in P:
    i=Image.open(d+'/'+n+'.png'); i=i.resize((i.width*7,i.height*7),0); o.paste(i,(x,20),i); x+=i.width+40
o.save(d+'/prev.png')
