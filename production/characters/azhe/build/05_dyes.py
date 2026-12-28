"""Original cloth and rush pigment layers for the R4 patterns. No reference pixels."""
import importlib
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True
paint = importlib.import_module("03_pigment")
fold = importlib.import_module("05_folds")
rng = np.random.default_rng(6129)


def canvas(w,h):
    y,x = np.mgrid[0:h,0:w].astype(np.float32)
    return x/w,1-y/h


def brush(w,h):
    return paint.field(w,h,w//12,h//39)*.41+paint.field(w,h,w//3,h//12)*.28+paint.tooth(w,h)*.37


def mend(w,h,skirt,raised):
    scale = 3
    cloth = Image.new("RGBA",(w*scale,h*scale))
    pen = ImageDraw.Draw(cloth)
    def p(a,t):
        u = .5+a/np.pi/2
        v = (.05+t)/1.57 if skirt else (.19+t)/1.2
        return (round(u*w*scale),round((1-v)*h*scale))
    # Running stitch follows the turned hem. The thread has worn through in places.
    for a in np.arange(-3.11,3.12,.066 if skirt else .094):
        if rng.random()<.24:
            continue
        t = (.032 if skirt else .016)+rng.uniform(-.002,.002)
        stop = a+rng.uniform(.024,.049)
        pen.line([p(a,t),p((a+stop)*.5,t+.0016),p(stop,t+.001)],
                 fill=(178,164,132,int(rng.integers(67,144))),width=5)
    # A little darn, not a badge. Parallel weak stitches straddle the old split.
    if skirt or not raised:
        x,y = (.59,.119) if skirt else (.50,.134)
        length = .067 if skirt else .033
        cut = [(x+.11*t+.01*np.sin(t*39),y+t) for t in np.arange(-length,length,.005)]
        pen.line([p(a,t) for a,t in cut],fill=(22,26,33,167),width=10)
        for i,(a,t) in enumerate(cut[2:-2:3]):
            l,r = rng.uniform(.024,.050,2)
            end = .004+.005*np.cos(i*2.8)
            seam = [p(a-l,t),p(a,t+end*.5+.0013),p(a+r,t+end)]
            for u,v in (seam[0],seam[-1]):
                pen.ellipse((u-5,v-6,u+5,v+6),fill=(27,28,34,165))
            pen.line(seam,fill=(38,40,42,165),width=10,joint="curve")
            pen.line([(u,v-2) for u,v in seam],fill=(195,175,140,184),width=6,joint="curve")
    return cloth.resize((w,h),Image.Resampling.LANCZOS)


def indigo(name):
    skirt,raised = name=="indigo",name=="oar"
    w,h = (1792,1280) if skirt else (1280,896)
    x,y = canvas(w,h)
    grain = brush(w,h)
    stubble = paint.field(w,h,w//2,h//39)*.47+.30*paint.field(w,h,w//18,h//3)
    broken = .5*paint.field(w,h,81,57)+.3*paint.field(w,h,31,19)+.2*grain
    a = (x-.5)*np.pi*2+.012*broken
    v = y*(1.57 if skirt else 1.20)-(.05 if skirt else .19)+.004*broken
    pressure = fold.robe(a,v,np) if skirt else fold.sleeve(a,v,raised,np)
    pressure *= np.clip((1.035-v)*12,0,1)*np.clip((v+.018)*35,0,1)
    wash = .5*broken+.34*grain+.25*paint.field(w,h,12,10)
    along = .75*stubble+.49*grain
    lift = np.maximum(0,pressure)*6.0
    dye = np.maximum(0,-pressure)*9.5
    edge = .013 if skirt else -.002
    contact = (.24+.76*(.5+.5*np.cos(5*a+(.7 if raised else 1.5)))**2)
    hard = fold.bell((v-edge)/.016,np)
    feather = fold.bell((v-edge)/.081,np)
    scuff = (hard*82+feather*32)*np.maximum(0,contact+along*.50)
    line = fold.bell((v-edge-.035)/.004,np)*(.74+.48*broken)
    damp = np.zeros_like(v)
    if skirt:
        damp = np.clip((.103+.026*np.sin(7*a)+.012*broken-v)*23,0,1)
        seam = fold.bell((a+.31)/.011,np)*np.clip((1-v)*8,0,1)
        dye += seam*88
    else:
        scuff += fold.bell((v-.32)/.164,np)*fold.bell((a-.56)/.24,np)*np.maximum(0,26+32*along)
    streaks = Image.new("RGBA",(w,h))
    pen = ImageDraw.Draw(streaks)
    for _ in range(w*2):
        xx = int(rng.integers(w))
        yy = int(rng.integers(h))
        if feather[yy,xx]<.08 and abs(pressure[yy,xx])<4:
            continue
        dy = rng.uniform(2,17)
        dx = rng.uniform(-3,2)
        if not skirt and not raised and v[yy,xx]>.10:
            dx,dy = dy,.37*dy+dx
        pen.line([(xx,yy),(xx+dx,yy+dy)],fill=(154,162,156,int(rng.integers(24,66))),width=1)
    layers = [
        ("Indigo bath",paint.tint((42,53,71),65+wash*24)),
        ("Cross threads",paint.tint((154,157,154),6+12*along)),
        ("Resist on folds",paint.tint((113,130,140),lift*np.maximum(.08,.82+wash*.43))),
        ("Deep dye",paint.tint((15,22,35),dye*np.maximum(.08,.94+.38*along)+line*84)),
        ("Waterline",paint.tint((27,39,44),damp*82)),
        ("Abraded turnback",paint.tint((173,165,141),scuff)),
        ("Loose threads",streaks),("Mending",mend(w,h,skirt,raised))]
    paint.plate("market_"+name,layers)


def sedge():
    w,h = 768,768
    x,y = canvas(w,h)
    grain = brush(w,h)
    fibre = paint.field(w,h,w//3,6)*.61+paint.field(w,h,w//2,22)*.46
    blade = (x*12)%1
    veins = np.exp(-((blade-.52+.072*np.sin(x*38+5*y)+.018*grain)/.031)**2)
    breaks = np.clip(.48+.48*grain+.35*paint.field(w,h,32,15),0,1)
    pressure = np.maximum(0,.16+fibre*.112-y)
    split = np.exp(-((blade-.30+.024*grain)/.026)**2)*np.maximum(0,1-y*3.8)
    paint.plate("market_sedge",[
        ("Leaf sheath",paint.tint((36,51,49),38+20*grain+33*y+30*fibre)),
        ("Dried veins",paint.tint((200,175,121),(veins*132+28+45*fibre)*breaks)),
        ("Broken tips",paint.tint((196,166,116),pressure*565)),
        ("Split",paint.tint((54,45,39),split*224)),
        ("Long slivers",paint.tint((236,218,171),np.maximum(0,-fibre-1)*110*breaks))])


def sash():
    w,h = 1280,512
    x,y = canvas(w,h)
    grain = paint.tooth(w,h)
    fibre = np.where(y>.8,paint.field(w,h,500,13),paint.field(w,h,28,211))
    edge = (y*5)%1
    wear = .24*grain+.57*fibre+.36*paint.field(w,h,63,34)
    paint.plate("market_sash",[
        ("Flax",paint.tint((98,79,62),53+38*wear)),
        ("Bast",paint.tint((246,218,177),24+47*wear)),
        ("Gather",paint.tint((56,45,40),95*np.exp(-((edge-.25+.04*grain)/.085)**2))),
        ("Twist",paint.tint((96,69,53),88*np.exp(-((edge-.52+.08*np.sin(18*x))/.050)**2)))])


if __name__=="__main__":
    for plate in ("indigo","bell","oar"):
        indigo(plate)
    sedge()
    sash()
