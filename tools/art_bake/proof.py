"""Build a local registration PSD on Live_FirstWave. The original is retained as layer zero."""
from math import atan2, hypot, degrees
import json, sys
from pathlib import Path
from PIL import Image, ImageOps, ImageFilter
from psd_tools import PSDImage
from psd_tools.api.layers import PixelLayer
import numpy as np
from plates import IDS, ROOT, folder, open_res

out=Path(sys.argv[1]).resolve()
ref=Image.open(sys.argv[2]).convert('RGBA')
assert ref.size==(1280,720)
preview=ref.copy()
source=PSDImage.new('RGB',ref.size,color=(255,255,255))
PixelLayer.frompil(ref,source,name='Live_FirstWave | original')
def layer(im,name,x=0,y=0):
    PixelLayer.frompil(im,source,name=name,top=y,left=x)
    preview.alpha_composite(im,(x,y))

# Restore only the background behind the old gate and gun silhouettes. Match the reversed
# corridor, landscape parallax and paper wash to the supplied frame, keeping the HUD intact.
corridor=ImageOps.mirror(Image.open(ROOT/'assets/art/bg_corridor.png').convert('RGB'))
clean=Image.new('RGB',(740,567))
sky=corridor.crop((0,0,1280,572))
best=None
for dy in range(7,14):
    strip=sky.resize((768,450+dy),Image.Resampling.LANCZOS)
    for dx in range(7,22):
        a=np.asarray(ref.crop((173,83,302,219)).convert('RGB'),float)
        b=np.asarray(strip.crop((163+dx,16+dy,292+dx,152+dy)),float)
        score=np.mean(abs(a-.83*b-42))
        if best is None or score<best[0]:
            best=score,dx,dy,strip
score,dx,dy,strip=best
print('Corridor registration',dx,dy,round(score,2))
clean.paste(strip,(-dx,-dy))
floor=corridor.crop((0,572,1280,720)).resize((752,123),Image.Resampling.LANCZOS)
clean.paste(floor,(-6,450))
row=np.arange(567)[:,None,None]
wash=.16+.08*row/567
mist=np.where(row<450,np.clip((row-406)/44,0,1)*.48,0.)
alpha=1-(1-wash)*(1-mist)
clean=Image.fromarray(np.clip((1-alpha)*np.asarray(clean)+alpha*np.array([246,245,239]),0,255).astype('uint8'))
patch=Image.new('L',clean.size)
for rect in [(0,0,151,567),(0,150,221,246),(0,265,265,372),(0,411,225,487)]:
    patch.paste(255,rect)
clean.putalpha(patch.filter(ImageFilter.GaussianBlur(3.5)))
layer(clean,'Clear old gate | bg_corridor',10,67)

def record(i):
    return json.loads((folder(IDS[i])/(IDS[i]+'.json')).read_text())
def tex(entry,kind='albedo'):
    return Image.open(open_res(entry['textures'][kind])).convert('RGBA')
def model(doc,strength=1.):
    obj=tex(doc,'shadow')
    obj.putalpha(obj.getchannel('A').point(lambda a:int(a*strength)))
    obj.alpha_composite(tex(doc))
    return obj
wall=record(2)
layer(model(wall,.72).resize((567,567),Image.Resampling.LANCZOS),IDS[2],10,67)
gun=record(1)
pivot=gun['pivot']
bore=hypot(*np.subtract(gun['sockets']['muzzle'],pivot))
for i in (0,2,1):
    x,y=np.array(wall['sockets'][f'mount_{i}'])*567/1024+[10,67]
    # Aim the bow only. The bearing stays at the installation point.
    angle=degrees(atan2(514-y,668-x))
    plate=tex(gun,'shadow')
    plate.putalpha(plate.getchannel('A').point(lambda a:round(.46*a)))
    plate.alpha_composite(tex(gun['parts'][0]))
    plate.alpha_composite(tex(gun['parts'][1]).rotate(-angle,Image.Resampling.BICUBIC,center=pivot))
    length=[82,100,82][i]
    width=round(512*length/bore)
    layer(plate.resize((width,width),Image.Resampling.LANCZOS),f'Ballista | mount {i}',
          round(x-pivot[0]*width/512),round(y-pivot[1]*width/512))
# Keep the blue grid, connection points, titles, non-pilot SVGs and lock positions.
paper=ref.crop((985,216,990,223)).resize((104,92),Image.Resampling.NEAREST)
for i,x,y in [(4,1019,188),(0,1172,188),(3,1019,341),(4,1019,494),(0,1172,494)]:
    plate=Image.new('RGBA',ref.size)
    plate.paste(paper,(x-52,y-42))
    if i==3:
        plate.paste(paper.crop((0,0,28,6)),(1024,294))
    if y>200 and x==1019:
        y+=7  # keep the upper rim clear of the incoming socket
    plate.alpha_composite(model(record(i)).resize((132,132),Image.Resampling.LANCZOS),(x-66,y-66))
    layer(plate,IDS[i])
source.save(out/'source'/'FirstWave.psd')
preview.convert('RGB').save(out/'FirstWave.png',optimize=True)
assert len(PSDImage.open(out/'source'/'FirstWave.psd'))==11
assert np.array_equal(np.asarray(preview)[:64],np.asarray(ref)[:64])
assert np.array_equal(np.asarray(preview)[:,300:940],np.asarray(ref)[:,300:940])

# Unscaled inspection strip on paper. No animated frames are shipped.
paper=Image.new('RGBA',(1440,980),ref.getpixel((985,216)))
paper.alpha_composite(model(wall).resize((970,970),Image.Resampling.LANCZOS),(10,5))
for i,x,y in [(0,397,0),(1,924,0),(3,397,466),(4,924,466)]:
    paper.alpha_composite(model(record(i)),(x,y))
paper.convert('RGB').save(out/'Specimens.png',optimize=True)
