"""Original pigment plates in scroll coordinates. No concept pixels enter these maps."""
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree as ET
from zipfile import ZipFile, ZIP_STORED

import cv2
import numpy as np
from PIL import Image, ImageDraw


OUT = Path(__file__).resolve().parents[1] / "paint"
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(3107)


def png(image):
    buf = BytesIO()
    image.save(buf, "PNG")
    return buf.getvalue()


def plate(name, layers):
    """Krita/OpenRaster: the topmost layer goes first in stack.xml."""
    size = layers[0][1].size
    flat = Image.new("RGBA",size)
    for _,layer in layers:
        flat.alpha_composite(layer)
    flat.save(OUT / (name+".png"))
    root = ET.Element("image",version="0.0.3",w=str(size[0]),h=str(size[1]))
    stack = ET.SubElement(root,"stack")
    with ZipFile(OUT/(name+".ora"),"w",ZIP_STORED) as doc:
        doc.writestr("mimetype","image/openraster")
        for index,(title,layer) in enumerate(reversed(layers)):
            path = f"data/{index}.png"
            doc.writestr(path,png(layer))
            ET.SubElement(stack,"layer",name=title,src=path,opacity="1.0",visibility="visible",
                          x="0",y="0",**{"composite-op":"svg:src-over"})
        doc.writestr("stack.xml",ET.tostring(root,encoding="utf-8"))
        doc.writestr("mergedimage.png",png(flat))


def field(w,h,nx,ny):
    return cv2.resize(rng.standard_normal((ny,nx)).astype("float32"),(w,h),
                      interpolation=cv2.INTER_CUBIC)


def tint(rgb,alpha):
    image = Image.new("RGBA",(alpha.shape[1],alpha.shape[0]),rgb)
    image.putalpha(Image.fromarray(np.clip(alpha,0,255).astype("uint8")))
    return image


def tooth(w,h):
    return (.47*field(w,h,w//23,h//11) + .54*field(w,h,w//4,h//7)
            + .39*field(w,h,w//2,h//2) + .30*field(w,h,w,h))


def scroll(name,base,dark,light,blue=False,fold=False):
    w,h = (512,512) if fold else (1024,2048)
    y,x = np.mgrid[0:h,0:w].astype("float32")
    x /= w
    y /= h
    grain = tooth(w,h)
    cloud = field(w,h,8,14)*.54 + field(w,h,26,35)*.30 + field(w,h,45,83)*.14
    # Sizing at the cut edge catches more pigment than the broad writing surface.
    dist = np.minimum(x,1-x)
    uneven = dist + .002*cloud + .0007*grain
    stain = np.exp(-dist*14)
    band = np.exp(-((uneven-.058)/.003)**2)
    rim = np.exp(-dist*260)
    if fold:
        band = np.exp(-((x-.13+.05*y+.008*cloud)/.012)**2)
        stain += np.exp(-y*12)
    relief = (.64+stain*.72)*(1 if not blue else 1.42)
    pigment = (22+17*cloud+16*grain)*relief
    dry = (13-15*cloud-9*grain)*relief
    darken = (79*stain + 118*rim + 54*band)*(.94+.16*cloud+.16*grain)
    if blue:
        darken *= .78
    brighten = np.exp(-((uneven-.063)/.003)**2)*57
    strokes = Image.new("RGBA",(w,h))
    pen = ImageDraw.Draw(strokes)
    for i in range(w*h//145):
        xx,yy = rng.uniform(0,w),rng.uniform(0,h)
        edge = min(xx,w-xx)/w
        dx,dy = rng.normal(3,5),rng.normal(5,5)
        if edge < .1:
            dx *= .43
            dy *= 1.6
        pen.line([(xx,yy),(xx+dx*.44,yy+dy*.57),(xx+dx,yy+dy)],
                 (*[dark,light][i%2], int(rng.uniform(15,54)*(.42+.57*np.exp(-edge*15)))),1)
    layers = [("Paper stock", Image.new("RGBA",(w,h),base)),
              ("Sizing wash",tint(dark,pigment)),("Dry lift",tint(light,dry)),
              ("Turned margin",tint(dark,darken)),("Crease",tint(light,brighten)),
              ("Short fibres",strokes)]
    plate(name,layers)


def eyes(name):
    # One ink window = 100 x 80 mm. The outer brush ends at the pupil equator,
    # not below the iris. The peak sits above the pupil rather than in the brow.
    w,h = 800,640
    y,x = np.mgrid[0:h,0:w].astype("float32")
    x = (x-400)/8+7
    y = (y-320)/8
    paper = tooth(w,h)
    x += field(w,h,40,28)*.105 + paper*.063
    y += field(w,h,32,42)*.12 + paper*.062
    density = field(w,h,18,20)
    nx,ny = (x+1.)/14.3,(y-1.2)/15.8
    radius = np.hypot(nx,ny)
    disk = np.clip((1-radius+paper*.014)*17,0,1)
    # An asymmetric half ellipse flows into a short, dry outer stroke.
    u = np.clip((x-3)/24,-1,1)
    arch = np.sqrt(1-u*u)
    upper = np.where(x<3,10-30*arch,-20+.042*(x-3)**2-.00056*(x-3)**3)
    lower = np.where(x<3,10-19*arch,-9+.026*(x-3)**2-.00034*(x-3)**3)
    lower += 2.4*np.exp(-((x-19)/11)**2)
    upper += 2.3*np.exp(-((x-30)/8)**2)
    upper = np.minimum(upper,lower-.5)
    outer = np.clip((x-9)/25,0,1)
    upper -= 3.3*outer
    lower -= 2.8*outer
    shape = np.minimum(y-upper,lower-y)
    taper = np.minimum(x+21,37-x)
    ink = np.minimum(taper,shape)
    wash = np.clip(1.2-radius,0,.35)*145 + np.clip((ink+4)*.16,0,1)*84
    wash += 56*np.exp(-((x-6)/19)**2-((y-14)/3.6)**2)
    wash *= np.clip((41-x)/5,0,1)*np.clip((x+25)/5,0,1)
    dark = np.clip(ink*2.6+.4+paper*.64,0,1)
    amber = np.clip((y-6.8+nx**2*3+paper*.8)/6,0,1)*disk
    flecks = np.clip((y-10.7+nx**2*2+1.3*paper)*.56,0,1)*disk
    border = np.clip((.975-radius)*13,0,1)
    # Fine split bristles sweep away from the wet body of the lid.
    wisps = np.zeros_like(x)
    for j in range(25):
        start = rng.uniform(-8,15)
        stop = rng.uniform(26,42)
        offset = rng.uniform(-4.4,5.3)
        v = np.clip((x-start)/(stop-start),0,1)
        track = upper*.49+lower*.51+offset*(.65+v)+rng.uniform(-4,1)*v**2
        strength = np.sin(np.pi*v)*rng.uniform(.28,1.)
        weight = (1-v)*rng.uniform(.3,2.)+.04
        wisps = np.maximum(wisps,np.exp(-((y-track)/weight)**2)*strength)
    for j in range(18):
        start = rng.uniform(-4,14)
        stop = rng.uniform(30,42)
        v = np.clip((x-start)/(stop-start),0,1)
        track = lower + rng.uniform(-1,4) - rng.uniform(0,4)*v
        weight = .15+(1-v)*rng.uniform(.4,1.8)
        wisps = np.maximum(wisps,np.exp(-((y-track)/weight)**2)*np.maximum(np.sin(np.pi*v),0)**.65)
    ground = np.clip((y-9)/9,0,1)
    disk *= 1-.16*ground
    glow = np.clip((1.52-np.hypot(x+3.6,y+.6))*3,0,1)
    glow += np.clip((.72-np.hypot(x+4.7,y+6.8))*4,0,1)*.72
    layers = [
        ("Dilution",tint((102,65,43),wash*(1+.25*paper))),
        ("Iris",tint((32,22,18),disk*(261+4*density+5*paper))),
        ("Tea amber",tint((157,90,40),amber*border*(215+18*density))),
        ("Honey granulation",tint((233,164,70),flecks*border*(130+47*paper))),
        ("Upper lid",tint((30,19,17),dark*(258+6*density+7*paper))),
        ("Brush tips",tint((46,31,26),wisps*(220+26*paper))),
        ("Reserved paper",tint((255,244,213),glow*245)),
    ]
    plate(name,layers)


if __name__ == "__main__":
    scroll("ivory",(255,226,185),(149,83,39),(255,252,235))
    scroll("indigo",(53,86,92),(19,36,46),(148,180,177),blue=True)
    scroll("crease",(246,205,152),(125,68,34),(255,248,221),fold=True)
    for side in ("L","R"):
        eyes("eye"+side)
