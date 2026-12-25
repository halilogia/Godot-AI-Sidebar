"""Puts new HUD stills beside an earlier before/after picture.

python three_way.py <before-after png> <folder of new stills> <output> <Borda folder>
"""
import sys
from PIL import Image,ImageDraw,ImageFont
old,new,out,root=sys.argv[1:5]; o=Image.open(old).convert("RGB")
rows=[("raid","Baskın"),("low","Can ve mermi az"),("touch","Telefon"),("bomb_touch","Bomba modu, telefon")]
W,H,M,G=1100,619,40,24
r=Image.new("RGB",(W*3+M*2+G*2,130+4*(H+74)+20),"#0b1822"); d=ImageDraw.Draw(r); F=root+"/assets/fonts/BarlowCondensed-Bold.ttf"
big=ImageFont.truetype(F,64); mid=ImageFont.truetype(F,38)
for j,(t,c) in enumerate([("1  ESKİ","#b3c7d1"),("2  ŞİMDİKİ","#b3c7d1"),("3  YENİ","#ffca5c")]): d.text((M+j*(W+G),30),t,font=big,fill=c)
for i,(n,t) in enumerate(rows):
    y=130+i*(H+74); d.text((M,y),t,font=mid,fill="#f4f8fa")
    for j in range(2): r.paste(o.crop((M+j*(W+G),y+50,M+j*(W+G)+W,y+50+H)),(M+j*(W+G),y+50))
    r.paste(Image.open(f"{new}/{n}.png").convert("RGB").resize((W,H),Image.LANCZOS),(M+2*(W+G),y+50))
r.save(out,optimize=True)
