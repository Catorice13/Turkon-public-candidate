"""R3 fitting sheets. Keep the small orthographic crops at native resolution."""
import importlib
import json
from pathlib import Path
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.dont_write_bytecode = True
prev = importlib.import_module("03_board")
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"review/market"
TONE = OUT/"tone"
FRONTS = [ROOT/"review/forms/material/material_front.png",OUT/"head/material_front.png"]


def page(w,h,title,revision="03"):
    sheet = Image.new("RGB",(w,h),"#F6F5F0")
    draw = ImageDraw.Draw(sheet)

    def text(x,y,label,px=21,anchor="mm",font="msyh.ttc",fill=prev.INK):
        draw.text((x,y),label,font=ImageFont.truetype("C:/Windows/Fonts/"+font,px),
                  anchor=anchor,fill=fill)

    text(47,57,"阿折",57,"lm","simkai.ttf")
    text(191,58,title,27,"lm","simkai.ttf")
    text(w-50,57,"TURKON    /    "+revision,23,"rm","georgiai.ttf","#AB5436")
    draw.line((50,107,w-50,107),fill="#C9D2CA",width=2)
    return sheet,text


def panel(sheet, name, x,y,w,h):
    return prev.panel(sheet,TONE/f"material_{name}.png",x,y,w,h)


def boards():
    sheet,text = page(1550,1280,"雾渡   /   早市 · 篷客")
    panel(sheet,"ref",370,693,637,1080)
    detail = Image.open(TONE/"detail.png").convert("RGBA")
    detail.thumbnail((752,540),Image.Resampling.LANCZOS)
    sheet.paste(detail,(741,130),detail)
    ImageDraw.Draw(sheet).line((741,130+detail.height,1493,130+detail.height),fill="#C9D2CA",width=2)
    for x,view,label in [(845,"side","执桨"),(1105,"back3","披蓑"),(1370,"overhead","俯视   32°")]:
        panel(sheet,view,x,934,247,441)
        text(x,1202,label,20)
    sheet.save(OUT/"AZhe_03.png")
    sheet,text = page(1460,777,"共用头   /   同机位眼墨对照")
    for x,path,label in zip([380,1080],FRONTS,["二稿","三稿   /   等比放大 15%"]):
        prev.panel(sheet,path,x,334,650,362)
        crop = Image.open(path).crop((400,440,1040,630))
        sheet.paste(crop,(x-320,534))
        text(x,748,label,19)
    sheet.save(OUT/"eyes.png")
    sheet,text = page(1260,1024,"雾渡   /   正交试镜")
    sizes = {}
    for x,name,label in [(243,"bank","岸边   15°"),(635,"boat","船上   8.6°"),(1024,"overhead","俯视   32°")]:
        panel(sheet,name,x,383,342,480)
        text(x,648,label)
        w,h = prev.panel(sheet,TONE/f"native_{name}.png",x,827,204,308)
        sizes[name] = [w,h]
        text(x,982,f"1080p     /     {w} × {h} px",18)
    ImageDraw.Draw(sheet).line((50,684,1210,684),fill="#C9D2CA",width=2)
    sheet.save(OUT/"cameras.png")
    contact = Image.new("RGB",(1440,888),"#E4E7E4")
    for i in range(8):
        prev.panel(contact,OUT/"clay"/f"clay_turntable_{i:02}.png",
                   (i%4)*360+180,(i//4)*444+222,334,405)
    contact.save(OUT/"spin.png")
    return sizes


def eyes(path):
    img = np.array(Image.open(path).convert("RGBA"))
    roi = img[440:631,395:1045]
    ink = (cv2.cvtColor(roi,cv2.COLOR_RGBA2GRAY)<116).astype(np.uint8)
    _,labels,stats,_ = cv2.connectedComponentsWithStats(ink)
    boxes = sorted(stats[1:],key=lambda b:-b[4])[:2]
    boxes = sorted(boxes,key=lambda b:b[0])
    r,g,b = np.moveaxis(roi[:,:,:3].astype(int),2,0)
    gold = (r-g>39)&(g-b>21)&(r>95)
    xx = [np.where(gold[:,x:x+w])[1].mean()+x+395 for x,y,w,h,k in boxes]
    return {"ink_wh":[[int(w),int(h)] for x,y,w,h,k in boxes],
            "inner_gap":int(boxes[1][0]-boxes[0][0]-boxes[0][2]),
            "amber_centers_x":np.round(xx,2).tolist(),"amber_spacing":round(float(xx[1]-xx[0]),2)}


def report(sizes):
    m = prev.measure
    ref = m.ref_mask(m.load(ROOT/"ref/A_market_measure.png"))
    mask = m.render_mask(m.load(OUT/"silhouette/silhouette_ref.png"))
    metrics = json.loads((OUT/"outline.json").read_text())
    old,new = map(eyes,FRONTS)
    summary = {"centroid_dx_dy_on_256px":(prev.silhouette(mask)-prev.silhouette(ref)).round(2).tolist(),
               "max_width_delta":max(map(abs,metrics["band_width_diff"])),"iou":metrics["iou"],
               "native_sizes":sizes,"R2":old,"R3":new}
    print(summary)
    assert abs(new["amber_spacing"]-old["amber_spacing"])<2
    assert new["inner_gap"]<old["inner_gap"]
    assert summary["iou"]>=.85 and summary["max_width_delta"]<=.05
    (OUT/"shape_checks.json").write_text(json.dumps(summary,indent=2,allow_nan=False)+"\n")


if __name__ == "__main__":
    report(boards())
