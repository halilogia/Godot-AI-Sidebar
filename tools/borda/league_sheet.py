"""Cuts the six Borda league emblems out of a magenta sheet.

python league_sheet.py <generated image> <Borda>/assets/badges/leagues.png
The result has three cells in a row, 256 pixels each, with clear background.
"""
import sys
import numpy as np
from PIL import Image, ImageFilter
source,target=sys.argv[1:3]
CELL=256; FILL=244
image=np.asarray(Image.open(source).convert("RGB")).astype(float)
near=np.linalg.norm(image-np.array([255,0,255.]),axis=2)
alpha=np.clip((near-70)/80,0,1)
back=np.array([255,0,255.])
colour=np.where(alpha[...,None]>.02,(image-back*(1-alpha[...,None]))/np.maximum(alpha[...,None],.02),0)
# The outline is dark, so any magenta left in a narrow band is background.
solid=Image.fromarray((alpha*255).astype("uint8")).filter(ImageFilter.MinFilter(7))
band=np.asarray(solid)<250
limit=colour[...,1]+10
for c in (0,2):
    spill=band&(np.minimum(colour[...,0],colour[...,2])>limit)
    colour[...,c]=np.where(spill,np.minimum(colour[...,c],limit),colour[...,c])
full=Image.fromarray(np.dstack([np.clip(colour,0,255),alpha*255]).astype("uint8"),"RGBA")
w,h=full.size; sheet=Image.new("RGBA",(CELL*3,CELL*2))
boxes=[]
for i in range(6):
    part=full.crop((i%3*w//3,i//3*h//2,(i%3+1)*w//3,(i//3+1)*h//2))
    box=part.getchannel("A").point(lambda v:255*(v>60)).getbbox(); boxes.append(part.crop(box))
for i,part in enumerate(boxes):
    k=FILL/max(part.size); part=part.convert("RGBa").resize((round(part.width*k),round(part.height*k)),Image.LANCZOS).convert("RGBA")
    sheet.alpha_composite(part,(i%3*CELL+(CELL-part.width)//2,i//3*CELL+(CELL-part.height)//2))
sheet.save(target,optimize=True); print(target,sheet.size,[p.size for p in boxes])
