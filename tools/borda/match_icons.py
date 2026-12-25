"""Cuts Borda's match icons out of two generated sheets.

python match_icons.py <supports on magenta> <12 white pictograms on black> <Borda folder>
Writes assets/ui/supports.png (2 cells, 128 px) and assets/ui/actions.png (4 x 3 cells, 80 px).
"""
import sys
import numpy as np
from PIL import Image, ImageFilter
supports,actions,root=sys.argv[1:4]
def place(sheet,part,cell,fill,col,row):
    part=part.crop(part.getchannel("A").point(lambda v:255*(v>60)).getbbox())
    k=fill/max(part.size); part=part.convert("RGBa").resize((round(part.width*k),round(part.height*k)),Image.LANCZOS).convert("RGBA")
    sheet.alpha_composite(part,(col*cell+(cell-part.width)//2,row*cell+(cell-part.height)//2))
a=np.asarray(Image.open(supports).convert("RGB")).astype(float); back=np.array([255,0,255.])
alpha=np.clip((np.linalg.norm(a-back,axis=2)-90)/90,0,1)
c=np.where(alpha[...,None]>.02,(a-back*(1-alpha[...,None]))/np.maximum(alpha[...,None],.02),0)
for i in (0,2): c[...,i]=np.minimum(c[...,i],c[...,1]+70 if i==0 else c[...,1]+30) # Nothing here is pink.
full=Image.fromarray(np.dstack([np.clip(c,0,255),alpha*255]).astype("uint8"),"RGBA"); w,h=full.size
sheet=Image.new("RGBA",(256,128))
for i in range(2): place(sheet,full.crop((i*w//2,0,(i+1)*w//2,h)),128,122,i,0)
sheet.save(root+"/assets/ui/supports.png",optimize=True)
g=np.asarray(Image.open(actions).convert("L")).astype(float); g=np.clip((g-40)/175,0,1)
full=Image.fromarray(np.dstack([np.full(g.shape,255)]*3+[g*255]).astype("uint8"),"RGBA"); w,h=full.size
sheet=Image.new("RGBA",(320,240))
for i in range(12): place(sheet,full.crop((i%4*w//4,i//4*h//3,(i%4+1)*w//4,(i//4+1)*h//3)),80,74,i%4,i//4)
sheet.save(root+"/assets/ui/actions.png",optimize=True)
