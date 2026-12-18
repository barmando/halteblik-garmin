"""Illustrative layout from actual onUpdate drawing commands in test.cjs.
Fonts and the native Garmin Menu2 rendering are approximations, not simulator output.
"""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import json, math
root=Path(__file__).resolve().parent.parent
j=json.loads((root/'tests/preview-commands.json').read_text())
font_path='/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf'
reg_path='/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed.ttf'
def font(n,regular=False): return ImageFont.truetype(reg_path if regular else font_path,max(1,round(n)))
def center_text(draw,xy,text,size,color,regular=False):
 if not text:return
 f=font(size,regular);b=draw.textbbox((0,0),text,font=f)
 draw.text((xy[0]-(b[2]-b[0])/2-b[0],xy[1]-(b[3]-b[1])/2-b[1]),text,font=f,fill=color)
def col(n):return '#%06x'%n
W=454; S=2
screens=[]
for screen in j['screens']:
 im=Image.new('RGB',(W*S,W*S),'#000000');d=ImageDraw.Draw(im)
 for typ,color,*a in screen:
  c=col(color)
  if typ=='circle':
   pen,x,y,r=a;d.ellipse(tuple(round(z*S) for z in [x-r,y-r,x+r,y+r]),outline=c,width=round(pen*S))
  elif typ=='arc':
   pen,x,y,r,direction,start,end=a
   # Garmin angles: 0 right, 90 top; clockwise from 90 to end.
   span=(start-end)%360
   d.arc(tuple(round(z*S) for z in [x-r,y-r,x+r,y+r]),start=-start,end=-start+span,fill=c,width=round(pen*S))
  elif typ=='rect':
   x,y,w,h,r=a;d.rounded_rectangle(tuple(round(z*S) for z in [x,y,x+w,y+h]),radius=round(r*S),fill=c)
  elif typ=='text':
   x,y,sz,t=a;center_text(d,(x*S,y*S),t,sz*S,c)
 screens.append(im.resize((W,W),Image.Resampling.LANCZOS))
# Native Menu2 approximated with the actual menu labels; scroll reveals further options.
im=Image.new('RGB',(W*S,W*S),'#000000');d=ImageDraw.Draw(im)
center_text(d,(W*S/2,80*S),j['favoriteMenu']['title'],31*S,'#FFFFFF')
for k,it in enumerate(j['favoriteMenu']['items'][:3]):
 y=(148+k*93)*S;d.rounded_rectangle((51*S,(y/S-38)*S,403*S,(y/S+36)*S),radius=18*S,fill='#1d2b37' if k==0 else '#101923')
 center_text(d,(W*S/2,y-13*S),it['label'],32*S,'#50E5BF' if k==0 else '#FFFFFF')
 center_text(d,(W*S/2,y+19*S),it['sub'],25*S,'#CED9E1',True)
center_text(d,(W*S/2,393*S),'↓ Meer opties',24*S,'#CED9E1',True)
screens.append(im.resize((W,W),Image.Resampling.LANCZOS))
canvas=Image.new('RGB',(1120,1260),'#0c1822');d=ImageDraw.Draw(canvas)
center_text(d,(560,43),'HALTEBLIK  /  3.1',27,'#50e5bf')
center_text(d,(560,93),'Eén blik. Op tijd vertrekken.',43,'#FFFFFF')
labels=['1. Vertrekadvies','2. Tijd om te gaan','3. Bij de halte','4. Favorieten']
for i,img in enumerate(screens):
 x=58+(i%2)*550;y=135+(i//2)*545
 mask=Image.new('L',(W,W),0);ImageDraw.Draw(mask).ellipse((0,0,W-1,W-1),fill=255)
 d.ellipse((x-8,y-8,x+W+8,y+W+8),fill='#2b3c49')
 canvas.paste(img,(x,y),mask)
 center_text(d,(x+W/2,y+W+35),labels[i],29,'#ffffff')
center_text(d,(560,1223),'Voorbeeldweergave op 454 px • fictieve ritten • geen Garmin-simulatorbeeld',21,'#b0c5d5',True)
canvas.save(root/'Halteblik-3.1-schermvoorbeeld.png')
