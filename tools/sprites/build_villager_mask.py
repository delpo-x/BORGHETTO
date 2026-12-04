"""Builds assets/sprites/villager/villager_sheet.png and villager_mask.png (D-064)
from the SpriteCook views in art_ref/spritecook/. Run from the project root.
Mask: R = zone*40 (1 shirt, 2 hair, 3 skin, 4 trousers, 5 keep, 6 beard), G = light *128.
Also writes art_ref/spritecook/recolor_preview.png."""
from PIL import Image
import colorsys
src='art_ref/spritecook/'
views=['base','retro','destra','sinistra']
W=80
sheet=Image.new('RGBA',(W*4,W),(0,0,0,0)); mask=Image.new('RGBA',(W*4,W),(0,0,0,255))
REF={1:0.59,2:0.42,3:0.93,4:0.22,6:0.42}
counts={}
for k,n in enumerate(views):
    im=Image.open(src+f'abitante_{n}.png').convert('RGBA'); bb=im.getbbox(); c=im.crop(bb)
    ox=k*W+(W-c.width)//2; oy=W-c.height-2
    sheet.paste(c,(ox,oy),c)
    hgt=c.height
    for y in range(c.height):
        for x in range(c.width):
            r,g,b,a=c.getpixel((x,y))
            if a<128: continue
            h,s,v=colorsys.rgb_to_hsv(r/255,g/255,b/255)
            fy=y/hgt; z=5
            if v<0.08: z=5
            elif 0.52<=h<=0.70 and s>0.18 and v>0.40: z=1
            elif (h<=0.14 or h>=0.95) and v>=0.62 and 0.2<=fy<0.62: z=3
            elif (h<=0.12 or h>=0.95) and v>0.18 and 0.34<fy<0.5 and n!='retro': z=6
            elif (h<=0.12 or h>=0.95) and (s>0.35 or fy<0.2) and v>0.18 and fy<0.62: z=2
            elif 0.30<=h<=0.70 and v<=0.34 and v>0.08 and fy>0.5: z=4
            lum=v/REF[z] if z in REF else 1.0
            mask.putpixel((ox+x,oy+y),(z*40,max(0,min(180,int(lum*128))),0,255))
            counts[(n,z)]=counts.get((n,z),0)+1
# second pass: isolated hair pixels inside the face become skin, and back
for it in range(2):
    m2=mask.copy()
    for y in range(1,W-1):
        for x in range(1,W*4-1):
            z=mask.getpixel((x,y))[0]//40
            if z not in (2,3): continue
            nb=[mask.getpixel((x+dx,y+dy))[0]//40 for dx,dy in ((1,0),(-1,0),(0,1),(0,-1),(1,1),(-1,-1),(1,-1),(-1,1))]
            other=3 if z==2 else 2
            if nb.count(other)>=5 and nb.count(z)<=1:
                r,g,b,a=sheet.getpixel((x,y)); import colorsys as cs; v=cs.rgb_to_hsv(r/255,g/255,b/255)[2]
                m2.putpixel((x,y),(other*40,max(0,min(180,int(v/REF[other]*128))),0,255))
    mask=m2
sheet.save('assets/sprites/villager/villager_sheet.png'); mask.save('assets/sprites/villager/villager_mask.png')
print(sorted(counts.items()))
# preview: recolor test
cols={1:(140,59,59),2:(220,200,120),3:(150,100,70),4:(70,60,50),6:(120,80,56)}
pv=sheet.copy()
for y in range(W):
    for x in range(W*4):
        z,g,_,_=mask.getpixel((x,y)); z//=40
        if z in cols and pv.getpixel((x,y))[3]>0:
            f=g/128; pv.putpixel((x,y),tuple(min(255,int(c*f)) for c in cols[z])+(255,))
out=Image.new('RGBA',(W*4,W*2),(200,195,180,255)); out.alpha_composite(sheet,(0,0)); out.alpha_composite(pv,(0,W))
out.resize((W*16,W*8),Image.NEAREST).save('art_ref/spritecook/recolor_preview.png')
