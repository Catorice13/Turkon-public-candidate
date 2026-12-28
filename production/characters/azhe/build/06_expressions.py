"""Repose the original seven OpenRaster layers in the two R3 ink windows."""
from io import BytesIO
import importlib
import json
from pathlib import Path
import sys
from xml.etree import ElementTree as ET
from zipfile import ZipFile

import cv2
import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
paint = importlib.import_module("03_pigment")
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"review/dialogue"
OUT.mkdir(parents=True,exist_ok=True)
COLS = 5
W,H = 400,320
Y,X = np.mgrid[:H,:W].astype("float32")
X = (X+.5)/4-43
Y = (Y+.5)/4-40
LAYERS = ["Dilution","Iris","Tea amber","Honey granulation","Upper lid","Brush tips","Reserved paper"]
POSES = [("listen",0)] + [(kind,i/n) for kind,n in
                          [("smile",8),("wide",5),("blink",6),("glance",5)] for i in range(1,n+1)]


def load(side):
    with ZipFile(paint.OUT/f"eye{side}.ora") as doc:
        stack = ET.fromstring(doc.read("stack.xml")).find("stack")
        layers = {layer.get("name"): Image.open(BytesIO(doc.read(layer.get("src")))).convert("RGBA")
                  for layer in reversed(stack)}
    assert list(layers) == LAYERS
    return layers


def pose(layers,kind,t,sign):
    # The writing axes are mirrored. Only gaze travels in world space.
    smile = t if kind=="smile" else 0
    wide = t if kind=="wide" else 0
    blink = t if kind=="blink" else 0
    glance = t*sign if kind=="glance" else 0
    x = X - glance*2.2
    u = np.clip((x-3)/24,-1,1)
    arch = np.sqrt(1-u*u)
    top = np.where(x<3,10-30*arch,-20+.042*(x-3)**2-.00056*(x-3)**3)
    base = np.where(x<3,10-19*arch,-9+.026*(x-3)**2-.00034*(x-3)**3)
    base += 2.4*np.exp(-((x-19)/11)**2)
    top = np.minimum(top+2.3*np.exp(-((x-30)/8)**2),base-.5)
    outer = np.clip((x-9)/25,0,1)
    mid = (top+base)*.5-3.05*outer
    # Two distinct closures: raised crescent and relaxed, bowed lash line.
    grin = -3.9 + .016*(x-4)**2 - 4*outer
    shut = 9.5 - .009*(x-5)**2 + 1.5*outer
    line = mid*(1-smile-blink)+grin*smile+shut*blink-9.0*wide*(1-outer)
    thickness = 1-.32*smile-.48*blink-.1*wide
    lid_y = mid+(Y-line)/thickness
    iris_x = (X+1-7.6*glance)/(1+.235*wide-.16*smile)-1
    iris_y = (Y-1.2+2.4*wide+1.1*abs(glance)+4*smile)/(1+.365*wide-.56*smile)+1.2
    # The lower lid rises in a smile; the iris never scales down on closing.
    floor = (21.5-.008*(x+1)**2)*(1-smile-blink)+smile*grin+blink*shut+4*wide
    gate = np.clip((floor-Y)*1.9,0,1)*np.clip((Y-line)*1.9,0,1)
    gate *= min(1,(1-smile-blink)*7)
    gate = np.maximum(gate, max(0,1-(smile+blink)*7))
    result = []
    for name,layer in layers.items():
        if kind=="listen":
            result.append(layer.resize((W,H),Image.Resampling.LANCZOS))
            continue
        lid = name in ("Upper lid","Brush tips","Dilution")
        a,b = (x,lid_y) if lid else (iris_x,iris_y)
        if name=="Reserved paper":
            b = iris_y - smile*6
        if name=="Dilution":
            # Stretch only a narrow wash around the lash when closed.
            b = mid+(Y-line)/(1-.72*(smile+blink))
        coverage = cv2.remap(np.asarray(layer.getchannel("A")),(a+43)*8,(b+40)*8,
                             cv2.INTER_LINEAR)
        if not lid:
            coverage = coverage*gate
        if name=="Reserved paper":
            coverage = coverage*(1+.14*wide)
        result.append(paint.tint(layer.getpixel((0,0))[:3],coverage))
    return result


def atlas(side):
    layers = load(side)
    sheets = [Image.new("RGBA",(W*COLS,H*COLS)) for _ in LAYERS]
    for i,(kind,t) in enumerate(POSES):
        cells = pose(layers,kind,t,1 if side=="L" else -1)
        for sheet,cell in zip(sheets,cells):
            sheet.paste(cell,((i%COLS)*W,(i//COLS)*H))
    for i in (8,19):
        for j in (1,2,3,6):
            x,y = (i%COLS)*W,(i//COLS)*H
            assert not sheets[j].crop((x,y,x+W,y+H)).getbbox()
    paint.plate("dialogue"+side,list(zip(LAYERS,sheets)))


def timeline():
    track = [0]*144
    def step(start,keys):
        for i,value in enumerate(keys):
            track[start-1+i] = value
    step(12,[15,18,19,18,16,14])
    step(23,[1,2,3]+[4]*13+[3,2,1])
    step(48,[20,22,24]+[24]*12+[23,21,20])
    step(67,[9,11,12,13]+[13]*10+[12,11,10,9])
    step(94,[1,2,3,4,5,6,7]+[8]*16+[7,6,5,4,4,3,3,2,1])
    markers = {1:"倾听",14:"眨眼",26:"微眯",50:"引路",70:"睁大",101:"弯眼笑",126:"回望"}
    info = {"fps":24,"grid":[COLS,COLS],"tile_px":[W,H],"origin":"top left, row major",
            "tiles":POSES,"markers":markers,"tile_by_frame_from_1":track,
            "head_delta_degrees":[[1,0,0,0],[10,-.3,.2,0],[16,1,0,0],[31,-1.7,-2,.7],
                                  [45,-.8,-1,.1],[57,-2,.3,5],[65,-2,.1,4],[72,-4,1,-.3],
                                  [86,-1,.5,0],[96,-.2,-.2,0],[105,3.3,-1,-1],
                                  [119,1.7,-1.8,-.5],[132,-.5,-.35,0],[144,0,0,0]]}
    (ROOT/"paint/dialogue.json").write_text(json.dumps(info,indent=2,ensure_ascii=False)+"\n",encoding="utf8")
    page = Image.new("RGB",(840,900),"#f8e2be")
    for j,side in enumerate(("R","L")):
        source = Image.open(paint.OUT/f"dialogue{side}.png")
        for k,i in enumerate(markers):
            pos = track[i-1]
            x,y = (pos%COLS)*W,(pos//COLS)*H
            eye = source.crop((x,y,x+W,y+H))
            if not j:
                eye = eye.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            eye.thumbnail((230,180))
            page.paste(eye,(210+420*(k//4)+(-204 if not j else -24),16+215*(k%4)),eye)
    page.save(OUT/"ink.png")


if __name__=="__main__":
    for side in ("L","R"):
        atlas(side)
    timeline()
