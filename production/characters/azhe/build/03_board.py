"""Lay out the R1 and R2 review cameras, with no retouching or relighting."""
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT.parents[3] / ".agents/skills/blender-image-to-3d/scripts"))
import compose_review as measure

OUT = ROOT / "review/forms"
NEW = OUT / "material"
OLD = ROOT / "review/tone"
INK = "#203F41"


def page(size,title):
    sheet = Image.new("RGB",size,"#F6F5F0")
    draw = ImageDraw.Draw(sheet)

    def text(x,y,label,px=21,anchor="mm",font="msyh.ttc",fill=INK):
        draw.text((x,y),label,font=ImageFont.truetype("C:/Windows/Fonts/"+font,px),
                  anchor=anchor,fill=fill)

    text(47,57,"阿折",57,"lm","simkai.ttf")
    text(191,58,title,27,"lm","simkai.ttf")
    text(size[0]-50,57,"TURKON    /    02",23,"rm","georgiai.ttf","#AB5436")
    draw.line((50,107,size[0]-50,107),fill="#C9D2CA",width=2)
    return sheet,text


def panel(sheet, source, x,y,w,h):
    img = Image.open(source).convert("RGBA")
    box = img.getbbox()
    assert box and box[0]>0 and box[1]>0 and box[2]<img.width and box[3]<img.height, source
    img = img.crop(box)
    img.thumbnail((w,h),Image.Resampling.LANCZOS)
    sheet.paste(img,(x-img.width//2,y-img.height//2),img)
    return img.size


def boards():
    sheet,text = page((1520,982),"双卷来客   /   眼墨与卷口")
    panel(sheet,NEW/"material_listening.png",461,488,824,657)
    panel(sheet,NEW/"material_front.png",1200,293,490,275)
    panel(sheet,NEW/"material_curl.png",1200,645,483,287)
    text(1200,464,"正面",19)
    text(1200,823,"回卷与纸背",19)
    ImageDraw.Draw(sheet).line((50,867,1470,867),fill="#C9D2CA",width=2)
    text(50,923,"1080p     /     试镜原尺寸",20,"lm")
    for x,file,caption in [(422,"bank","岸边   15°"),(797,"boat","船上   8.6°"),(1160,"overhead","俯视   32°")]:
        w,h = panel(sheet,NEW/f"native_{file}.png",x,923,136,92)
        text(x+76,923,f"{caption}     {w} × {h} px",18,"lm")
    sheet.save(OUT/"AZhe_02.png")
    sheet,text = page((1430,866),"无帽头模   /   同机位对照")
    for y,folder,label in [(306,OLD,"初稿"),(664,NEW,"精修")]:
        text(107,y,label,27,font="simkai.ttf")
        panel(sheet,folder/"material_front.png",537,y,605,321)
        panel(sheet,folder/"material_side.png",1142,y,400,321)
    ImageDraw.Draw(sheet).line((50,485,1380,485),fill="#D9DAD1")
    sheet.save(OUT/"before_after.png")
    contact = Image.new("RGB",(1440,600),"#E4E7E4")
    for i in range(8):
        panel(contact,OUT/"clay"/f"clay_turntable_{i:02}.png",
              (i%4)*360+180,(i//4)*300+150,332,255)
    contact.save(OUT/"spin.png")


def silhouette(mask):
    cropped = mask.crop(mask.getbbox())
    width = int(cropped.width*256/cropped.height)
    sampled = cropped.resize((width,256),Image.Resampling.NEAREST)
    yy,xx = np.where(np.asarray(sampled)>127)
    return np.array([xx.mean()-width//2,yy.mean()-128])


def report():
    ref = measure.ref_mask(measure.load(ROOT/"ref/A_portrait_measure.png"))
    mask = measure.render_mask(measure.load(OUT/"silhouette/silhouette_ref.png"))
    side = []
    for folder in [ROOT/"review",OUT]:
        alpha = measure.render_mask(measure.load(folder/"silhouette/silhouette_side.png"))
        side.append(round(float(np.asarray(alpha.crop(alpha.getbbox())).mean()/255),4))
    metrics = json.loads((OUT/"outline.json").read_text())
    summary = {"centroid_dx_dy_on_256px":(silhouette(mask)-silhouette(ref)).round(2).tolist(),
               "side_coverage_old_new":side,"max_width_delta":max(map(abs,metrics["band_width_diff"])),
               "iou":metrics["iou"]}
    print(summary)
    assert summary["iou"] >= .90 and summary["max_width_delta"] <= .03
    assert side[1] > side[0]
    (OUT/"shape_checks.json").write_text(json.dumps(summary,indent=2)+"\n")


if __name__ == "__main__":
    boards()
    report()
