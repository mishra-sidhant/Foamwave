"""Build two seamless crest cuts and a paper grain tile from curves and noise."""
from pathlib import Path
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / 'addons/foamwave/print/cuts'
W, H = 1280, 256
SCALE = 2


def bezier(points, t):
    a, b, c, d = np.asarray(points)
    return (1-t)**3*a + 3*(1-t)**2*t*b + 3*(1-t)*t*t*c + t**3*d


def plate(artist):
    rng = random.Random(104 if artist == 1 else 317)
    alpha = Image.new("L", (W*SCALE, H*SCALE))
    wash = Image.new("L", alpha.size)
    incision = Image.new("L", alpha.size)

    def polygon(target, ps, value=255):
        for shift in (-W, 0, W):
            ImageDraw.Draw(target).polygon([((x+shift)*SCALE, y*SCALE) for x,y in ps], fill=value)

    def blade(target, controls, radius, end=0.1, value=255):
        curve = np.array([bezier(controls, t) for t in np.linspace(0,1,44)])
        delta = np.gradient(curve, axis=0)
        side = delta[:,::-1] * [-1,1]
        side /= np.maximum(.0001, np.linalg.norm(side,axis=1))[:,None]
        t = np.linspace(0,1,len(curve))
        width = radius*(1-t)**.76 + end*t
        polygon(target, np.concatenate([curve+side*width[:,None], (curve-side*width[:,None])[::-1]]),value)

    def contour(target, start, curves, transform, value=255):
        outline=[start]
        for c in curves:
            ctrl=[outline[-1],*c]
            outline.extend(bezier(ctrl,t) for t in np.linspace(.08,1,14))
        polygon(target,[transform(*v) for v in outline],value)

    # The hooked silhouette and its pale second impression follow separate continuous cuts.
    def bed(x):
        return 204 + 14*math.sin(x/W*math.tau*3+.3) + 7*math.sin(x/W*math.tau*7+1.4)
    polygon(alpha, [(x,bed(x)) for x in range(0,W+1,2)]+[(W,H+2), (0,H+2)])
    fingers=[
        [(13,66),(11,54),(13,42)],[(14,30),(21,21),(28,15)],
        [(41,3),(65,1),(77,9)],[(89,16),(93,31),(88,41)],
        [(87,44),(84,46),(82,46)],[(88,28),(75,23),(63,26)],
        [(58,27),(54,33),(52,39)],[(66,30),(79,39),(78,49)],
        [(78,54),(75,60),(70,61)],[(74,49),(64,48),(59,52)],
        [(49,56),(51,65),(46,70)],[(54,61),(66,63),(65,72)],
        [(65,79),(58,85),(54,85)],[(58,78),(57,74),(52,75)],
        [(41,78),(40,97),(31,108)],[(-4,114),(-19,111),(-20,110)]]
    lace=[
        [(8,79),(19,62),(16,48)],[(9,33),(17,17),(29,13)],
        [(29,20),(35,22),(42,16)],[(48,13),(53,7),(55,5)],
        [(60,13),(55,23),(53,27)],[(65,21),(73,22),(79,18)],
        [(82,27),(73,36),(65,38)],[(73,38),(81,36),(84,33)],
        [(83,46),(70,50),(58,52)],[(67,54),(69,58),(78,54)],
        [(76,64),(66,68),(57,66)],[(56,72),(62,76),(69,73)],
        [(65,84),(50,78),(43,89)],[(41,100),(37,104),(32,111)],
        [(9,120),(-14,112),(-20,110)]]
    n=17 if artist==1 else 29
    for j in range(n):
        x=(j+rng.uniform(-.15,.18))*W/n
        height=rng.uniform(77,163) if artist==1 else rng.uniform(42,133)
        width=rng.uniform(81,137) if artist==1 else rng.uniform(37,72)
        sign=-1 if j%7 in (0,1) else 1
        lean=rng.uniform(-.37,.55)
        y0=bed(x)+13
        def tr(u,v):
            return np.array([x+sign*((u-32)*width/100.+(110-v)*lean), y0+(v-105)*height/100.])
        if artist==1:
            # Interleave solitary tips, forked claws and full three-part crowns.
            variant=j%5
            if variant in (1,4):
                branch=fingers[:7]+[[(48,38),(42,41),(40,53)],[(39,65),(48,73),(40,90)],
                    [(35,100),(34,106),(31,108)],fingers[-1]]
            elif variant==3:
                branch=fingers[:10]+[[(38,67),(48,82),(39,94)],[(33,101),(33,107),(31,108)],fingers[-1]]
            else:branch=fingers
        else:
            branch=lace if j%3 else lace[:10]+[[(48,61),(51,82),(39,94)],[(33,104),(33,108),(32,111)],lace[-1]]
        contour(alpha,(-20,110),branch,tr)
        if artist==1:
            contour(wash,(2,89),[
                [(15,74),(18,62),(19,44)],[(21,24),(40,9),(54,10)],
                [(69,8),(78,14),(82,21)],[(61,13),(42,23),(37,42)],
                [(31,63),(16,77),(2,89)]],tr,rng.randint(140,230))
            for ix,curve in enumerate([[(31,34),(37,17),(63,12),(74,24)],[(34,57),(40,39),(61,37),(68,45)],[(29,79),(33,65),(49,60),(57,64)]]):
                if (variant in (1,4) and ix>0) or (variant==3 and ix>1):continue
                pts=[tr(*v) for v in curve]
                # Round the entry of each incised arc, and let it taper to paper.
                blade(incision,pts,rng.uniform(1.1,2.55),.13)
        else:
            contour(wash,(2,93),[[(17,69),(19,37),(22,31)],[(30,29),(21,46),(36,39)],
                [(43,42),(29,61),(26,67)],[(22,79),(11,90),(2,93)]],tr,145)
            for curve in [[(27,41),(35,29),(44,32),(49,26)],[(32,58),(44,46),(54,48),(63,41)]]:
                blade(incision,[tr(*v) for v in curve],1.3,.12)
    if artist == 2:
        # Crossing Satta tufts can enclose angular pinholes. Flood the open sky
        # before cutting the keyline, keeping the outside serrations intact.
        outside = alpha.copy()
        ImageDraw.floodfill(outside, (W*SCALE//2, 0), 128)
        alpha = Image.fromarray(np.where(np.asarray(outside)==128, 0, 255).astype("uint8"))
    rim = np.asarray(alpha.filter(ImageFilter.MinFilter(7 if artist==1 else 5)),dtype=float)
    a = np.asarray(alpha,dtype=float)
    inner = np.minimum(255, (a-rim) + np.asarray(incision,dtype=float))
    pale, tint, line = [(250,244,225),(189,215,208),(49,74,88)] if artist==1 else [(234,225,194),(143,166,151),(42,65,62)]
    ink = np.asarray(pale) + (np.asarray(tint)-pale)*(np.asarray(wash)/255.)[:,:,None]
    ink += (np.asarray(line)-ink)*(inner/255.)[:,:,None]
    image = Image.fromarray(np.dstack([ink,a]).clip(0,255).astype('uint8'))
    image.resize((W,H),Image.Resampling.LANCZOS).save(OUT/('kanagawa.png' if artist==1 else 'satta.png'))


def foam_knots():
    # Small comma cuts inside a connected patch of whitewater.
    rng=random.Random(1829)
    dim=768
    sheet=Image.new("RGBA",(dim*2,dim*2),(0,0,0,0))
    draw=ImageDraw.Draw(sheet)
    def stroke(ctrl,width,col):
        points=np.asarray([bezier(ctrl,t) for t in np.linspace(0,1,27)])
        delta=np.gradient(points,axis=0)
        normal=delta[:,::-1]*[-1,1]
        normal/=np.maximum(.001,np.linalg.norm(normal,axis=1))[:,None]
        radius=width*np.sin(np.linspace(.02,math.pi-.02,len(points)))**.63
        loop=np.concatenate((points+normal*radius[:,None],(points-normal*radius[:,None])[::-1]))
        for dx in (-dim,0,dim):
            for dy in (-dim,0,dim):
                draw.polygon([((x+dx)*2,(y+dy)*2) for x,y in loop],fill=col)
    for _ in range(52):
        x,y=rng.random()*dim,rng.random()*dim
        tilt=rng.uniform(-1.3,1.3)
        scale=rng.uniform(.48,1.23)
        flip=rng.choice([-1,1])
        for j in range(rng.randrange(2,6)):
            length=rng.uniform(12,29)
            ox=j*5+rng.uniform(-3,3)
            oy=j*rng.uniform(6,10)
            def tr(u,v):
                a,b=(u+ox)*scale*flip,(v+oy)*scale
                return np.array([x+a*math.cos(tilt)-b*math.sin(tilt),y+a*math.sin(tilt)+b*math.cos(tilt)])
            stroke([tr(-2,2),tr(length*.17,-13),tr(length*.99,-15),tr(length+2,2)],rng.uniform(2.3,4.6)*scale,(180,208,202,210))
            stroke([tr(0,3),tr(length*.22,-8),tr(length*.98,-10),tr(length,5)],rng.uniform(1.15,2.1)*scale,(45,72,86,235))
    sheet.resize((dim,dim),Image.Resampling.LANCZOS).save(OUT/'foam_knots.png')


def grain():
    rng = np.random.default_rng(1858)
    size=512
    def band(res):
        field=Image.fromarray(rng.integers(0,256,(res,res),dtype=np.uint8))
        # Filter across tile boundaries. Clamping the coarse noise at either edge
        # creates a visible vertical join when the sky repeats the paper.
        tiled=Image.fromarray(np.tile(np.asarray(field),(3,3)))
        periodic=tiled.resize((3*size,3*size),Image.Resampling.BICUBIC).crop((size,size,2*size,2*size))
        return np.asarray(periodic,float)-128
    paper = 131 + .22*band(24) + .12*band(70) + rng.normal(0,17,(size,size))
    img=Image.fromarray(paper.clip(0,255).astype('uint8'))
    draw=ImageDraw.Draw(img)
    for _ in range(2400):
        x,y=rng.integers(size,size=2)
        dx,dy=rng.normal([1.7,-1.3],[1.3,1.5])
        tone=int(rng.integers(98,159))
        for sx in (-size,0,size):
            for sy in (-size,0,size):
                draw.line((x+sx,y+sy,x+sx+dx,y+sy+dy),fill=tone)
    img.save(OUT/'paper.png')


if __name__=='__main__':
    plate(1)
    plate(2)
    grain()
    foam_knots()
