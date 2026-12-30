from PIL import Image,ImageDraw,ImageFilter
from pathlib import Path
import os
root=Path(os.environ['T'])/'mods/jgmarea/cbr1000rrr'
src=Image.open(root/'uni_CBRlogos.dds').convert('RGBA')
def crop(y,h):
 a=src.crop((0,y,1024,y+h));return a.crop(a.getchannel('A').getbbox())
honda=crop(0,160);cbr=crop(368,88);rr=crop(470,67);fire=crop(550,92);hrc=crop(653,229)
def logo(img,box,a,outline=False):
 x,y,w,h=box;a=a.resize((w,h),Image.Resampling.LANCZOS)
 if outline:
  edge=Image.new('RGBA',(w,h),(13,16,26,255));edge.putalpha(a.getchannel('A').filter(ImageFilter.MaxFilter(11)));img.alpha_composite(edge,(x,y))
 img.alpha_composite(a,(x,y))
def badge(im,x,y,w,h):
 logo(im,(x,y,w,int(.6*h)),cbr,True);logo(im,(x+w//4,y+int(.64*h),int(.55*w),int(.36*h)),rr,True)
atlas=Image.new('RGBA',(2048,2048))
logo(atlas,(64,64,1820,260),honda,True);badge(atlas,64,430,1550,430)
logo(atlas,(64,1000,1150,178),honda,True)
logo(atlas,(64,1380,950,180),fire,True)
old=(Path(os.environ['W'])/'cbrrr_hi_decals.bgra').read_bytes()
Path('fbshop/base.bgra').write_bytes(old[:8]+atlas.tobytes('raw','BGRA'))
N=4096;red='#cc1121';blue='#061b68';white='#f5f5f2';light='#2255bc'
im=Image.new('RGBA',(N,N),red);d=ImageDraw.Draw(im)
for side in [-1,1]:
 def xy(x,y):return (round(N*(.5+side*.49*(x-450)/500)),round(N*((.27 if side<0 else .77)-.45*(300-y)/500)))
 def panel(color,*pts):d.polygon([xy(*p) for p in pts],fill=color)
 def stamp(a,x,y,w,h):
  X,Y=xy(x,y);R,B=xy(x+w,y+h);logo(im,(min(X,R),Y,abs(R-X),B-Y),a)
 panel(white,(43,61),(191,100),(227,136),(72,82))
 panel(blue,(50,64),(192,103),(207,121),(85,81))
 panel(white,(366,139),(580,179),(554,194),(365,153))
 panel(blue,(365,135),(556,165),(594,186),(365,149))
 panel(light,(370,134),(556,163),(548,165),(372,136))
 panel(white,(496,224),(569,196),(732,273),(722,304),(535,244))
 panel(blue,(496,208),(611,164),(849,152),(863,242),(721,301),(703,286),(614,236))
 panel(white,(651,293),(730,320),(712,342),(637,317))
 panel(blue,(646,269),(753,280),(723,320),(649,295))
 panel(white,(690,177),(819,146),(837,194),(763,190))
 stamp(hrc,775,169,35,16)
 stamp(fire,640,222,48,7)
# Front cowl. Symmetric stripes converge at the air intake.
def nose(x,z):return (round(N*(.84+.54*x)),round(N*(.43-.4*z)))
for sign in [-1,1]:
 for color,w in [(white,.139),(blue,.125),(white,.098)]:
  d.polygon([nose(0,.55),nose(w*sign,.47),nose(w*.55*sign,.235),nose(0,.19)],fill=color)
d.polygon([nose(-.088,.54),nose(.088,.54),nose(.046,.447),nose(-.046,.447)],fill=blue)
Path('fbshop/paint.bin').write_bytes(im.tobytes())
Path('fbshop/blank.bin').write_bytes(bytes(4096*4096*4))
im.thumbnail((410,410));im.save('fbshop/paint.png')


