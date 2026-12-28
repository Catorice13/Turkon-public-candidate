"""Lay out the Blender review frames and the three native-size camera probes."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont


OUT = Path(__file__).resolve().parents[1] / "review"
INK = "#193F43"
MUTED = "#516B6C"
SIGN = "#A65334"
FONT = Path("C:/Windows/Fonts")
board = Image.new("RGB", (1480, 990), "#F7F6F1")
draw = ImageDraw.Draw(board)


def label(x, y, text, size=22, color=INK, font="msyh.ttc", anchor="lm"):
    draw.text((x,y), text, font=ImageFont.truetype(str(FONT/font),size),
              fill=color, anchor=anchor)


def panel(view, cx, cy, w, h):
    img = Image.open(OUT/"tone"/f"material_{view}.png").convert("RGBA")
    img = img.crop(img.getbbox())
    img.thumbnail((w,h),Image.Resampling.LANCZOS)
    board.paste(img, (cx-img.width//2,cy-img.height//2), img)


label(56,62,"阿折",68,font="simkai.ttf")
label(218,62,"双卷来客",32,font="simkai.ttf")
label(969,58,"TURKON     /     01",24,SIGN,"georgiai.ttf")
label(1424,58,"无帽头模  ·  形体审看",22,MUTED,anchor="rm")
draw.line((56,114,1424,114),fill="#CDD7D2",width=2)
panel("listening",451,485,790,660)
panel("front",1167,289,454,258)
panel("threequarter",1167,641,454,258)
label(451,825,"偏头听你说话",26,INK,"simkai.ttf","mm")
label(1167,453,"正面",20,MUTED,anchor="mm")
label(1167,808,"侧前方",20,MUTED,anchor="mm")
draw.line((56,872,1424,872),fill="#CDD7D2",width=2)
label(56,930,"镜头试摆",22)
label(170,930,"1080p  /  原尺寸",18,MUTED)
for x, name, text in ((397,"bank","岸边  15°"),(735,"boat","船上  8.6°"),(1073,"overhead","俯视试镜  32°")):
    img = Image.open(OUT/"tone"/f"native_{name}.png").convert("RGBA")
    board.paste(img, (x,882), img)
    left, top, right, bottom = img.getbbox()
    label(x+144,912,text,19)
    label(x+144,944,f"{right-left} × {bottom-top} px",17,MUTED)
board.save(OUT/"AZhe.png")

angles = Image.new("RGB",(1520,446),"#ECEFED")
for i, view in enumerate(("left","bank","overhead","side")):
    img = Image.open(OUT/"tone"/f"material_{view}.png").convert("RGBA")
    img = img.crop(img.getbbox())
    img.thumbnail((350,283),Image.Resampling.LANCZOS)
    mid = i*380+190
    angles.paste(img, (mid-img.width//2,155-img.height//2), img)
    mask = img.getchannel("A")
    mask.thumbnail((154,92),Image.Resampling.LANCZOS)
    angles.paste(INK,(mid-mask.width//2,366-mask.height//2,
                     mid-mask.width//2+mask.width,366-mask.height//2+mask.height),mask)
angles.save(OUT/"angles.png")
