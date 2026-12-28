"""Proof sheets and a synchronized, silent playback of both Cycles takes."""
import importlib
from io import BytesIO
import json
from pathlib import Path
import subprocess
import sys
from zipfile import ZipFile

from PIL import Image, ImageDraw, ImageChops

sys.dont_write_bytecode = True
layout = importlib.import_module("04_board")
panel = layout.prev.panel
measure = layout.prev.measure
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"review/mall"
TONE = OUT/"tone"
ACT = ROOT/"review/dialogue"
INFO = json.loads((ROOT/"paint/dialogue.json").read_text(encoding="utf8"))


def boards():
    sheet,label = layout.page(1370,1230,"百货 · 电梯接待   /   这边请","05")
    panel(sheet,TONE/"material_ref.png",317,660,524,1030)
    close = Image.open(ACT/"mall/still_101.png").convert("RGBA")
    close.thumbnail((713,540),Image.Resampling.LANCZOS)
    sheet.paste(close,(610,123),close)
    ImageDraw.Draw(sheet).line((610,660,1321,660),fill="#C9D2CA",width=2)
    for i,(name,title) in enumerate([("side","侧身"),("back3","背面"),("overhead","俯视  32°")]):
        x = 716+i*238
        panel(sheet,TONE/f"material_{name}.png",x,903,218,407)
        label(x,1159,title,20)
    sheet.save(OUT/"AZhe_05.png")
    sheet,label = layout.page(1480,1010,"对话特写   /   同一双眼睛","05")
    for i,(frame,title) in enumerate([(1,"倾听"),(26,"微眯"),(50,"侧望"),(70,"睁大"),(14,"眨眼"),(101,"弯眼笑")]):
        x = 40+472*(i%3)
        y = 135+426*(i//3)
        outfit = "market" if i in (1,3,5) else "mall"
        shot = Image.open(ACT/outfit/f"still_{frame:03}.png").convert("RGBA")
        shot.thumbnail((452,339),Image.Resampling.LANCZOS)
        sheet.paste(shot,(x,y),shot)
        label(x+226,y+372,title,24,font="simkai.ttf")
    sheet.save(ACT/"expressions.png")
    for n,path,mode in ((8,"clay","clay"),(12,"spin","material")):
        board = Image.new("RGB",(1360,n//4*400),"#EBEDE8")
        for i in range(n):
            panel(board,OUT/path/f"{mode}_turntable_{i:02}.png",170+340*(i%4),
                  200+400*(i//4),320,369)
        board.save(OUT/(mode+"_spin.png"))
    sizes = {}
    sheet,label = layout.page(1250,500,"百货 · 接待   /   1080p 原尺寸与灰度","05")
    for i,(view,title) in enumerate([("bank","15°"),("boat","8.6°"),("overhead","32°")]):
        im = Image.open(TONE/f"native_{view}.png").convert("RGBA")
        x = 230+i*395
        assert im.getbbox()[1]>0 and im.getbbox()[3]<im.height
        im = im.crop(im.getbbox())
        sizes[view] = im.size
        for j,img in enumerate((im,im.convert("L").convert("RGB"))):
            sheet.paste(img,(x-85+170*j-im.width//2,266-im.height//2),im)
        label(x,439,f"{title}     {im.width} × {im.height} px",19)
    sheet.save(OUT/"cameras.png")
    ref = measure.ref_mask(measure.load(ROOT/"ref/A_mall_measure.png"))
    mask = measure.render_mask(measure.load(OUT/"silhouette/silhouette_ref.png"))
    metrics = json.loads((OUT/"outline.json").read_text())
    result = {"centroid_dx_dy_on_256px":(layout.prev.silhouette(mask)-layout.prev.silhouette(ref)).round(2).tolist(),
              "max_width_delta":max(map(abs,metrics["band_width_diff"])),"iou":metrics["iou"],
              "native_sizes":sizes}
    print(result)
    (OUT/"shape_checks.json").write_text(json.dumps(result,indent=2)+"\n")


def pair(frame):
    canvas = Image.new("RGB",(1280,480),"#f4efe7")
    ImageDraw.Draw(canvas).rectangle((0,0,639,479),fill="#e1e9e4")
    for i,name in enumerate(("market","mall")):
        image = Image.open(ACT/name/f"shot_{frame:03}.png").convert("RGBA")
        assert image.size==(640,480) and image.getbbox()
        canvas.paste(image,(640*i,0),image)
    return canvas


def film():
    for side in ("L","R"):
        with ZipFile(ROOT/f"paint/dialogue{side}.ora") as doc:
            merged = Image.open(BytesIO(doc.read("mergedimage.png")))
            atlas = Image.open(ROOT/f"paint/dialogue{side}.png")
            assert not ImageChops.difference(merged,atlas).getbbox(alpha_only=False)
    fps = INFO["fps"]
    n = len(INFO["tile_by_frame_from_1"])
    clip = ACT/"AZhe_05.mp4"
    args = ["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgb24","-s","1280x480",
            "-framerate",str(fps),"-i","pipe:0","-an","-c:v","libx264","-crf","15",
            "-pix_fmt","yuv420p","-movflags","+faststart",str(clip)]
    previews = []
    with subprocess.Popen(args,stdin=subprocess.PIPE) as pipe:
        for frame in range(1,n+1):
            image = pair(frame)
            pipe.stdin.write(image.tobytes())
            previews.append(image.resize((832,312),Image.Resampling.LANCZOS))
    assert pipe.returncode==0
    # A single palette keeps the paper still over the course of a blink.
    samples = Image.new("RGB",(832,312*6))
    for i,index in enumerate([1,14,26,50,70,101]):
        samples.paste(previews[index-1],(0,312*i))
    palette = samples.quantize(256)
    frames = [im.quantize(palette=palette,dither=Image.Dither.NONE) for im in previews]
    intervals = [10*(round((i+1)*100/fps)-round(i*100/fps)) for i in range(n)]
    frames[0].save(ACT/"AZhe_05.gif",save_all=True,append_images=frames[1:],
                   loop=0,optimize=False,duration=intervals)


if __name__=="__main__":
    boards()
    if "--film" in sys.argv:
        film()
