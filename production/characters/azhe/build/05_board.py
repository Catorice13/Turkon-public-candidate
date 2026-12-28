"""Render-only evidence, with registered silhouette checks against the approved fitting."""
import importlib
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True
last = importlib.import_module("04_board")
panel = last.prev.panel
measure = last.prev.measure
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"review/market_worn"
TONE = OUT/"tone"


def proof():
    sheet,label = last.page(1460,1280,"早市 · 篷客   /   一蓑烟雨","04")
    panel(sheet,TONE/"material_ref.png",367,690,630,1088)
    for i,(name,title) in enumerate((("shoulder","蓑草"),("pleats","拢褶"),("hem","补针"))):
        y = 143+370*i
        im = Image.open(TONE/(name+".png")).convert("RGBA")
        im = im.crop((12,148,1468,922)).resize((622,331),Image.Resampling.LANCZOS)
        sheet.paste(im,(702,y),im)
        label(1372,y+165,title,22,font="simkai.ttf")
        if i!=2:
            ImageDraw.Draw(sheet).line((702,y+350,1408,y+350),fill="#C9D2CA")
    sheet.save(OUT/"AZhe_04.png")
    sheet,label = last.page(1390,1060,"雾渡   /   同光同机位","04")
    for i,folder in enumerate((last.TONE,TONE)):
        x = 355+680*i
        panel(sheet,folder/"material_ref.png",x-75,531,480,785)
        panel(sheet,folder/"material_back3.png",x+238,765,153,304)
        label(x,995,("三稿   /   试装","四稿   /   衣褶与旧色")[i],23,font="simkai.ttf")
    sheet.save(OUT/"before_after.png")
    for n,path,mode in ((8,"clay","clay"),(12,"spin","material")):
        board = Image.new("RGB",(1360,n//4*400),"#EBEDE8")
        for i in range(n):
            panel(board,OUT/path/f"{mode}_turntable_{i:02}.png",170+340*(i%4),
                  200+400*(i//4),320,369)
        board.save(OUT/(mode+"_spin.png"))
    sizes = {}
    sheet,label = last.page(1250,500,"雾渡   /   1080p 原尺寸 · 正交代理","04")
    for i,(view,title) in enumerate((("bank","岸边 15°"),("boat","船上 8.6°"),("overhead","俯视 32°"))):
        im = Image.open(TONE/f"native_{view}.png").convert("RGBA")
        x = 230+i*395
        im = im.crop(im.getbbox())
        sizes[view] = im.size
        for j,img in enumerate((im,im.convert("L").convert("RGB"))):
            sheet.paste(img,(x-85+170*j-im.width//2,266-im.height//2),im)
        label(x,439,f"{title}     {im.width} × {im.height} px",19)
    sheet.save(OUT/"cameras.png")
    return sizes


def checks():
    data = {}
    for view in ("front","side","threequarter","ref"):
        masks = [measure.render_mask(measure.load(folder/"silhouette"/f"silhouette_{view}.png"))
                 for folder in (last.OUT,OUT)]
        a,b = (np.asarray(m)>0 for m in masks)
        assert a.shape==b.shape
        px = masks[0].getbbox()
        scale = 256/(px[3]-px[1])
        delta = (np.argwhere(b).mean(axis=0)-np.argwhere(a).mean(axis=0))[::-1]*scale
        overlap = (a&b).sum()/(a|b).sum()
        width = np.abs(np.subtract(*(measure.profile(m)["band_widths"] for m in masks))).max()
        data[view] = {"iou":round(float(overlap),4),"centroid_dx_dy_256":delta.round(2).tolist(),
                      "max_width_delta":round(float(width),4)}
        assert overlap>=.95 and width<=.03 and np.linalg.norm(delta)<=2, data[view]
    return data


if __name__=="__main__":
    result = {"R3_to_R4":checks(),"native_sizes":proof()}
    print(result)
    (OUT/"shape_checks.json").write_text(json.dumps(result,indent=2)+"\n")
