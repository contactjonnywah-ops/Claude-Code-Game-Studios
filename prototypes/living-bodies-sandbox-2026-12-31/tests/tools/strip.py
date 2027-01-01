# strip.py out.jpg "Title" cols label=dir ... : one row of pictures per folder, cropped to the middle
import sys,glob
from PIL import Image,ImageDraw,ImageFont
out,title,n=sys.argv[1],sys.argv[2],int(sys.argv[3]); f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',24); rows=[a.split('=',1) for a in sys.argv[4:]]
w,h=300,380; s=Image.new('RGB',(w*n,46+len(rows)*(h+36)),'white'); d=ImageDraw.Draw(s); d.text((12,9),title,fill='black',font=f); y=46
for label,p in rows:
    d.rectangle((0,y,w*n,y+36),fill=(35,35,40)); d.text((12,y+4),label,fill='white',font=f); y+=36
    for k,q in enumerate(sorted(g for x in p.split(",") for g in glob.glob(x))[:n]):
        i=Image.open(q).convert('RGB'); c=(i.width-i.height*w/h)/2; s.paste(i.crop((int(c),0,int(i.width-c),i.height)).resize((w,h)),(k*w,y))
    y+=h
s.save(out,quality=88)
