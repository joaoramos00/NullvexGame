from PIL import Image, ImageDraw
import math
base=Image.open('kenshin/A_5.png').convert('RGBA')
OUT=(16,6,21,255);FILL=(63,12,92,255);MID=(85,46,90,255);LIT=(106,63,111,255);ORG=(243,175,105,255)
# patch original front fist/forearm with torso/hip colour
patched=base.copy();pd=ImageDraw.Draw(patched)
pd.polygon([(146,104),(170,100),(166,126),(150,124)],fill=(0,0,0,0))
pd.polygon([(146,104),(162,108),(160,122),(148,120)],fill=MID)
S=(138,72)
def limb(d,a,b,w):
    d.line([a,b],fill=OUT,width=w+4)
def draw_arm(img,el,fist,w=17):
    d=ImageDraw.Draw(img)
    for a,b in ((S,el),(el,fist)):
        d.line([a,b],fill=OUT,width=w+4)
    for a,b in ((S,el),(el,fist)):
        d.line([a,b],fill=FILL,width=w)
        d.line([(a[0]-1,a[1]-2),(b[0]-1,b[1]-2)],fill=MID,width=3)
    d.ellipse([el[0]-w//2-2,el[1]-w//2-2,el[0]+w//2+2,el[1]+w//2+2],fill=OUT)
    d.ellipse([el[0]-w//2,el[1]-w//2,el[0]+w//2,el[1]+w//2],fill=FILL)
    d.rectangle([el[0]-2,el[1]-2,el[0]+2,el[1]+1],fill=ORG)
    r=11
    d.ellipse([fist[0]-r-2,fist[1]-r-2,fist[0]+r+2,fist[1]+r+2],fill=OUT)
    d.ellipse([fist[0]-r,fist[1]-r,fist[0]+r,fist[1]+r],fill=FILL)
    d.line([(fist[0]-3,fist[1]-4),(fist[0]+3,fist[1]-4)],fill=LIT,width=2)
K=[((151,100),(157,117)),((158,92),(154,112)),((164,80),(150,108)),((172,72),(168,94)),((182,70),(198,78)),((184,68),(214,70)),((184,66),(224,66))]
frames=[]
for el,fist in K:
    im=patched.copy(); draw_arm(im,el,fist); frames.append(im)
for i,f in enumerate(frames): f.save('arm_draw/f%02d.png'%i)
sh=Image.new('RGBA',(256*len(frames),256),(60,60,60,255))
for i,f in enumerate(frames): sh.alpha_composite(f,(i*256,0))
sh.save('/tmp/claude-1000/arm_draw.png')
