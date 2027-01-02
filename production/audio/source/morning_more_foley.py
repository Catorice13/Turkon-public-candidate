"""早市第二批后三只的音效：潜水肉夹馍、旋风春卷、烫嘴糖三角。离线运行，不是 Godot，环境和前三只那份一样。

  python morning_more_foley.py            全部重做
  python morning_more_foley.py 名字 …     只做这几条（名字写开头几个字就行）

取声、切段、登记都借前三只那份和 sushi_foley_r2.py 的。主体是照真实录音学来的实物声，没有正弦音，也不拿音高给连招排队。
导出到 ../exports/morning_more/，每条用了哪段录音、谁录的，写在本目录 morning_more_sources.csv。

三只靠材质分：
  肉夹馍  厚面饼合上的闷响、带汁的肉、屁股后面一把油纸；下了水是咕噜声，冲出来是一整片水
  春卷    薄脆皮的细碎爆裂、一长条面皮甩在风里扑扑响，里面是豆芽胡萝卜丝
  糖三角  发面的软、滚烫的糖浆又稠又黏，糖落到哪里哪里滋啦一小声

抬手（_wind）的长度等于出手步数，改了出手时刻要来改同名那条的步数再导一次，foe_sound_test.gd 会查。
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import morning_foley as kin  # noqa: E402
import sushi_foley_r2 as kit  # noqa: E402
from morning_foley import broth, crisp, crust, grit, jelly, sesame, step, vary  # noqa: E402
from sushi_foley_r2 import TICK, around, beats, bed, cut, drips, ease, flesh, lumps, mash, mix, secs, smear, strand, warp, weight, windup  # noqa: E402

HERE = Path(__file__).resolve()
OUT = HERE.parents[1] / "exports/morning_more"


# --- 肉夹馍 ----------------------------------------------------------------

def paper(k, dur=0.22, speed=1.0):
    """屁股后面那把油纸抖一下。厚纸，不要塑料袋的尖。"""
    return cut("paper/ball", k % 4, (0.22, 0.52, 0.86, 1.18)[k % 4], dur, speed * vary(0.58, 0.72), lo=170, hi=3200, a=0.008, die=dur * 0.5)


def bun(k, speed=1.0):
    """厚面饼墩在石板上：外面一层薄壳，里面是软的。"""
    return mix(0.30, (cut("bag/drop", 1 + k % 3, 0, 0.24, 0.82 * speed, lo=60, hi=1600, onset=True, die=0.07), 0, 0),
               (cut("land/concrete", k % 2, 0, 0.2, 0.7 * speed, lo=55, hi=1300, onset=True, die=0.05), 0, -4), (crust(k, 1.1, 0.12), 0.003, -13))


def jaw(k, speed=1.0):
    """两片馍合上：一本厚书啪地合拢那样，中间夹着带汁的肉。"""
    return mix(0.34, (cut("book/shut", k % 2, 0, 0.24, 0.74 * speed, lo=70, hi=2600, onset=True, die=0.07), 0, 0),
               (cut("punch/body", 1 + k % 3, 0, 0.22, 0.85 * speed, lo=55, hi=1500, onset=True, die=0.06), 0, -2),
               (flesh(2 * k, 0.16, 0.72), 0.004, -4), (smear(k, 0.2, 0.8), 0.02, -9), (crust(k, 1.0, 0.14), 0.002, -11))


def slap(k, speed=1.0):
    """湿身子拍在水洼里。"""
    return mix(0.40, (bun(k, speed), 0, 0), (cut("step/puddle", 1 + k % 3, 0, 0.32, 0.82 * speed, lo=170, hi=4200, onset=True, die=0.09), 0, -2), (flesh(k, 0.14, 0.7), 0.005, -6))


def bubbles(a, b, top, fall, first, last, hi=1500):
    """水底冒上来的泡，一串一串，大小不一。"""
    return [(cut("straw/bubbles", k % 4, vary(0.1, 0.9), vary(0.12, 0.24), vary(0.45, 0.8), lo=90, hi=hi, a=0.02, b=0.06), at, top - fall * (at - a) + kit.rng.normal(0, 2)) for k, at in enumerate(beats(a, b, first, last, 0.35))]


def rou_leap_wind():
    """往下一蹲，张嘴吸一大口气，油纸尾巴绷紧，蹬地跳起来。"""
    dur = 30 * TICK
    return windup(mix(dur, (cut("gasp/breath", 1, 0.02, 0.34, 0.55, lo=90, hi=2200, a=0.04, b=0.1), 0.0, -2), (mash(0, 0.24, 0.55), 0.0, -3), (paper(0, 0.2), 0.05, -7),
                      (grit(1, 0.8), 0.17, -6), (bun(1, 1.1), 0.21, -3), (cut("whoosh/plank", 0, 0, 0.26, 0.85, lo=60, hi=1700, a=0.03, b=0.08), 0.22, -1), (paper(2, 0.2), 0.27, -8)), 0.8, 0.5)


def rou_dive():
    """一头扎进去：先拍开水面，水合拢，再咕噜噜沉下去。"""
    return mix(1.15, (cut("splash/plunge", 0, 0, 0.7, 0.78, lo=70, hi=4200, onset=True), 0, 1), (slap(1, 0.85), 0, -3), (weight(0.3, 0.07, 50, 140), 0, -3),
               (cut("water/plop", 0, 0.02, 0.6, 0.6, lo=70, hi=1300), 0.06, -2), (cut("drain/gurgle", 1, 0.3, 0.7, 0.55, lo=80, hi=900, a=0.1, b=0.4), 0.2, -5),
               *bubbles(0.24, 1.0, -8, 10, 0.07, 0.15), *drips(0.3, 0.85, -14, 14))


def rou_swim():
    """水下游动：隔着水听，闷，尾巴一下一下推水，身边带着几串泡。"""
    dur = 2.6
    layers = [(bed("drain/gurgle", (0,), dur, 0.3, 4.6, 0.5, lo=70, hi=950), 0, -2), (bed("whoosh/low", (1,), dur, 0.1, 1.9, 0.5, lo=45, hi=420, piece=1.1), 0, -7)]
    for k, at in enumerate(beats(0.05, dur - 0.1, 0.43, 0.43, 0.08)):
        layers.append((cut("sofa/sit", k % 2, 0.4 + 0.2 * (k % 3), 0.34, 0.6, lo=55, hi=520, a=0.1, b=0.16), at, 0 if k % 2 else -2))
        layers.append((cut("water/plop", k % 4, 0.03, 0.3, 0.55, lo=90, hi=1200, a=0.03), at + 0.14, -4 + kit.rng.normal(0, 1.5)))
    return around(dur, *layers, *bubbles(0.1, dur - 0.3, -7, 0, 0.19, 0.19, 1000))


def rou_lurk_wind():
    """停在脚下张开嘴：水往下抽，泡越冒越密，整片水鼓起来。"""
    dur = 30 * TICK
    return windup(mix(dur, (warp("drain/gurgle", 1, 0.5, dur, 0.45, 1.0, 1.3, lo=75, hi=1500, wobble=0.15), 0, 0), (warp("whoosh/low", 1, 0.15, dur, 0.5, 1.2, 1.2, lo=45, hi=900), 0, -3),
                      (warp("pot/boil", 0, 1.2, dur, 0.5, 1.1, 1.0, lo=250, hi=2800), 0, -1), *bubbles(0.02, dur - 0.08, -3, -10, 0.09, 0.035, 2600)), 1.2, 0.35)


def rou_breach():
    """竖着冲出来：脚下一整片水炸开，水柱往上扯，水花过一会儿才噼里啪啦落回来。"""
    spout = cut("hose/spray", 0, 0.3, 0.8, 0.62, lo=130, hi=5200, a=0.015, b=0.5) * np.exp(-secs(0.8) / 0.22)
    return mix(1.65, (cut("splash/plunge", 1, 0, 0.8, 0.62, lo=50, hi=4600, onset=True), 0, 2), (cut("splash/plunge", 0, 0, 0.7, 0.85, lo=160, hi=5600, onset=True), 0.018, -1),
               (cut("whoosh/heavy", 0, 0.36, 0.55, 0.85, lo=45, hi=1700, a=0.01, b=0.3), 0, 0), (weight(0.45, 0.12, 42, 125), 0, 3), (spout, 0.01, -3),
               (slap(2, 0.8), 0.0, -4), (paper(1, 0.3), 0.07, -9), (cut("step/puddle", 2, 0, 0.5, 0.7, lo=180, hi=4200, onset=True, die=0.16), 0.62, -8),
               (cut("step/puddle", 3, 0, 0.5, 0.78, lo=200, hi=4600, onset=True, die=0.16), 0.80, -9), *drips(0.55, 1.5, -8, 9, 0.035, 0.11))


def rou_snap():
    """顶上那一口：两片厚馍啪地合死，四周一下子静了，只掉几滴水。"""
    return mix(0.75, (jaw(0, 0.82), 0, 3), (jaw(1, 1.05), 0.006, -3), (weight(0.26, 0.06, 55, 160), 0, 1), (cut("knuckles/crack", 0, 0, 0.12, 0.6, lo=180, hi=2600, onset=True, die=0.03), 0.004, -10), *drips(0.26, 0.66, -19, 8, 0.09, 0.15))


def rou_beach():
    """肚皮朝天摔回来：沉沉一拍，水往四面推开，油纸糊在地上。"""
    return mix(1.35, (slap(0, 0.66), 0, 2), (cut("heavy_drop/floor", 0, 0, 0.7, 0.8, lo=40, hi=1500, onset=True, die=0.15), 0, 0), (weight(0.4, 0.10, 44, 125), 0, 2),
               (cut("splash/plunge", 2, 0, 0.7, 0.72, lo=110, hi=4600, onset=True), 0.004, -1), (cut("step/puddle", 1, 0, 0.6, 0.6, lo=150, hi=3600, onset=True, die=0.2), 0.12, -6),
               (paper(3, 0.3), 0.05, -9), (jaw(2, 1.0), 0.09, -9), *drips(0.3, 1.2, -11, 11, 0.05, 0.13))


def rou_flop(k):
    """搁浅了扑腾：肚子弹起来又拍下去，尾巴跟着甩一下。"""
    return mix(0.52, (slap(k, vary(0.85, 1.0)), 0, 0), (paper(k + 1, 0.24), 0.04, -6), (cut("step/puddle", k % 4, 0, 0.16, 1.0, lo=300, hi=4600, onset=True, die=0.05), 0.11, -9), (mash(k, 0.2, 0.7), 0.01, -8), *drips(0.2, 0.44, -16, 12))


def rou_bite_wind():
    """往后一缩，馍盖子嘎吱张开，肉汁在里面拉丝。"""
    dur = 27 * TICK
    return windup(mix(dur, (cut("leather/grab", 1, 0, 0.3, 0.6, lo=100, hi=2200), 0.0, -2), (smear(1, 0.3, 0.55), 0.04, 0), (strand(0), 0.12, -7), (strand(2), 0.24, -6), (crust(0, 0.9, 0.16), 0.09, -11),
                      (crust(2, 1.0, 0.14), 0.25, -10), (paper(0, 0.2), 0.03, -8), (grit(2, 0.8), 0.28, -5), (cut("gasp/breath", 0, 0.08, 0.3, 0.7, lo=120, hi=2000, a=0.06), 0.13, -7)), 0.9, 0.42)


def rou_bite(k):
    """窜出去咬一口：风声短，紧跟着两片馍合上。"""
    return mix(0.48, (cut("swish/fast", 1 + k, 0, 0.2, 0.72, lo=60, hi=2000), 0, -3), (step(k, 1.15), 0, -6), (jaw(k, (0.98, 1.06)[k]), 0.075, 1), (paper(k, 0.2), 0.05, -11))


def rou_chomp(k):
    """咬在人身上：馍软，闷，肉汁溅出来。"""
    return mix(0.45, (jaw(k + 1, 0.9), 0, 0), (cut("punch/body", 2 * k, 0, 0.28, 0.88, lo=55, hi=2200, onset=True), 0, 0), (weight(0.22, 0.05, 55, 150), 0, -3), (broth(k, 0.85, 0.28), 0.015, -8), (jelly(k, 0.85), 0.03, -7))


def rou_hurt(k):
    """打在馍上：皮裂一小口，里面的肉颤一下。"""
    return mix(0.34, (bun(k, vary(1.0, 1.12)), 0, 0), (crust(k, 0.95, 0.16), 0.002, -6), (jelly(k, 0.95, 0.2), 0.006, -5), (paper(k, 0.16), 0.05, -14))


def rou_down():
    """上盖翻开，肉一块块滚出来，油纸最后才瘪下去。"""
    layers = [(bun(0, 0.74), 0, 2), (cut("bag/drop", 2, 0, 0.4, 0.7, lo=50, hi=1500, onset=True), 0, 0), (weight(0.3, 0.07, 48, 135), 0, -2), (jaw(0, 0.8), 0.20, -4), (smear(2, 0.5, 0.5), 0.1, -4)]
    for k in range(4):
        layers.append((crust(k, vary(0.8, 1.05), 0.26), 0.01 + 0.055 * k, -4 - 2 * k))
    for k, at in enumerate((0.26, 0.36, 0.43, 0.56, 0.71)):
        layers.append((jelly(k, vary(0.9, 1.15)), at, -3 - 1.8 * k))
    return mix(1.4, *layers, (cut("paper/ball", 0, 0.3, 0.55, 0.55, lo=150, hi=2800, a=0.05, b=0.3), 0.62, -9), *sesame(1.0, 0.2, -16))


# --- 春卷 ------------------------------------------------------------------

def crackle(k, speed=1.0, dur=0.12):
    """炸过的薄皮绷出一道细纹。"""
    sound, seed = (("step/leaves", 1), ("crisp_packet/rustle", 0), ("step/leaves", 3), ("step/twigs", 1))[k % 4]
    return cut(sound, seed, 0.05 * (k % 3), dur, speed * vary(0.85, 1.05), lo=650, hi=6200, onset=True, die=dur * 0.35)


def sheet(k, speed=1.0, dur=0.3):
    """一长条面皮在风里扑一下。"""
    return mix(dur, (cut("cloth/flag", k % 4, 0.12 + 0.1 * (k % 2), dur, 0.62 * speed, lo=75, hi=1900, a=0.05, b=0.12), 0, 0), (cut("cloth/rustle", k % 3, 0.05, dur, 0.7 * speed, lo=160, hi=3000, a=0.03, b=0.1), 0.01, -6))


def shreds(a, b, top, fall):
    """胡萝卜丝、豆芽、木耳掉在石板上，软的脆的掺着。"""
    out = []
    for k, at in enumerate(beats(a, b, 0.045, 0.12, 0.45)):
        gain = top - fall * (at - a) + kit.rng.normal(0, 2)
        out.append((crisp(k), at, gain - 3) if k % 3 else (cut("step/mud", k % 4, 0.02, 0.12, vary(0.9, 1.2), lo=160, hi=2800, onset=True, die=0.03), at, gain))
    return out


def juan_wind():
    """拧紧身子：皮一道道绷住，越拧越密，脚在石板上碾。"""
    dur = 37 * TICK
    layers = [(warp("door/creak", 0, 0.5, dur, 0.28, 0.5, 1.2, lo=120, hi=1700, wobble=0.14), 0, -7), (cut("leather/grab", 1, 0, 0.34, 0.5, lo=90, hi=2000), 0.02, -1), (cut("leather/grab", 0, 0, 0.32, 0.58, lo=90, hi=2200), 0.28, 0),
              (mash(1, 0.4, 0.5), 0.05, -5)]
    for k, at in enumerate(beats(0.03, dur - 0.05, 0.11, 0.035, 0.25)):
        layers.append((crackle(k), at, -12 + 7 * at / dur + kit.rng.normal(0, 1.5)))
    return windup(mix(dur, *layers, (grit(0, 0.8), 0.10, -6), (grit(2, 0.85), 0.36, -4)), 1.1, 0.35)


def juan_whirl():
    """一松劲，皮哗地甩出去。"""
    return mix(0.62, (cut("whoosh/rope", 0, 0.02, 0.5, 0.75, lo=60, hi=2000, a=0.015, b=0.25), 0, 0), (sheet(0, 1.2, 0.34), 0, 0), (cut("whip/swish", 1, 0, 0.3, 0.6, lo=120, hi=3000, b=0.12), 0.03, -5),
               (crackle(0, 0.8, 0.2), 0, -5), (crackle(2, 0.9, 0.16), 0.06, -8), (step(1, 1.2), 0, -5))


def juan_spin():
    """原地转：皮每扫过一圈扑一大下，脚底沙沙地磨，丝在里面颠。"""
    dur = 2.6
    turn = dur / 4
    layers = [(bed("whoosh/spin", (0,), dur, 0.1, 2.4, 0.6, lo=55, hi=900), 0, -4)]
    for k in range(4):
        at = k * turn + vary(-0.02, 0.02) + 0.03
        layers += [(sheet(k, vary(0.95, 1.1), 0.44), at, 1 + kit.rng.normal(0, 0.8)), (cut("whoosh/rope", k % 2, 0.02, 0.42, vary(0.62, 0.72), lo=55, hi=1500, a=0.1, b=0.18), at + 0.04, -1)]
        layers += [(cut("broom/sweep", k, 0.3, 0.5, 0.6, lo=150, hi=2400, a=0.15, b=0.2), at + 0.12, -8), (crackle(k), at + 0.10, -13), (crackle(k + 1), at + 0.37, -15), (grit(k, 0.9), at + 0.24, -11), (jelly(k, 1.2, 0.16), at + 0.30, -11)]
    return around(dur, *layers)


def juan_lash(k):
    """皮抽在人身上：一条湿软的面皮，啪一下贴上去又滑开。"""
    return mix(0.42, (cut("cloth/flag", 2, 0.14, 0.14, 0.9, lo=110, hi=3200, onset=True, die=0.04), 0, 0), (cut("punch/body", 1 + k, 0, 0.26, 0.95, lo=60, hi=2200, onset=True), 0, 0), (flesh(k, 0.14, 0.8), 0.002, -4),
               (cut("whip/crack", 1 + 2 * k, 0, 0.16, 0.5, lo=130, hi=2400, onset=True, die=0.03), 0, -8), (sheet(k + 1, 1.1, 0.26), 0.05, -7), (crackle(k, 0.9), 0.004, -9))


def juan_stop():
    """脚跟刹住，皮落在地上软下来，身子晃两晃。"""
    return mix(0.85, (warp("ice_skate/glide", 0, 1.0, 0.34, 0.7, 0.3, 0.9, lo=140, hi=3000) * np.exp(-secs(0.34) / 0.14), 0, -3), (sheet(1, 0.8, 0.4), 0.02, -1), (cut("bag/drop", 3, 0, 0.3, 0.85, lo=70, hi=1700, onset=True, die=0.09), 0.16, -2),
               (cut("cloth/rustle", 1, 0.05, 0.4, 0.6, lo=130, hi=2600, a=0.02, b=0.2), 0.18, -5), (step(0, 1.2), 0.34, -7), (step(1, 1.25), 0.56, -11), *shreds(0.1, 0.5, -11, 12))


def juan_reel():
    """一把一把把皮卷回来，三把。拍子对着画面：每把 16 步。"""
    layers = []
    for k in range(3):
        at = 0.02 + k * 16 * TICK
        layers += [(cut("cloth/rustle", k, 0.02, 0.25, (0.62, 0.68, 0.72)[k], lo=130, hi=3000, a=0.05, b=0.08), at, 0), (cut("leather/grab", k % 2, 0, 0.2, 0.7, lo=110, hi=2200), at + 0.03, -3),
                   (sheet(k, 0.9, 0.24), at, -3), (crackle(k, 0.9), at + 0.16, -7), (step(k, 1.25), at + 0.19, -6)]
    return mix(0.98, *layers, (bun(1, 1.25), 0.82, -5), (crackle(3), 0.83, -7))


def juan_hurt(k):
    """打在皮上：脆皮裂一点，里面是实的软的。"""
    return mix(0.32, (crackle(k, 0.85, 0.16), 0, -1), (cut("bag/drop", 1 + k, 0, 0.2, 1.02, lo=80, hi=1900, onset=True, die=0.055), 0, 0), (crust(k, 1.1, 0.13), 0.002, -5), (jelly(k, 1.15, 0.16), 0.01, -7), (crackle(k + 1, 1.0), 0.06, -11))


def juan_down():
    """整卷散开：脆皮一路碎下去，菜丝撒一地，那条皮最后盖下来。"""
    layers = [(bun(0, 0.86), 0, 0), (jelly(1, 0.8, 0.35), 0.03, -3), (cut("crisp_packet/rustle", 0, 0.6, 0.6, 0.6, lo=300, hi=4800, a=0.004, die=0.2), 0, -3)]
    for k, at in enumerate(beats(0.0, 0.55, 0.05, 0.12, 0.3)):
        layers.append((crust(k, vary(0.85, 1.1), 0.22), at, -3 - 9 * at))
        layers.append((crackle(k, 0.9), at + 0.03, -7 - 9 * at))
    return mix(1.35, *layers, *shreds(0.16, 1.0, -5, 9), (sheet(1, 0.7, 0.5), 0.48, -5), (cut("bag/drop", 3, 0, 0.3, 0.8, lo=70, hi=1400, onset=True, die=0.09), 0.72, -7))


# --- 糖三角 ----------------------------------------------------------------

def dough(k, dur=0.24, speed=1.0):
    """发面按下去又鼓起来，软，几乎没有头。"""
    return mix(dur, (mash(k, dur, 0.62 * speed), 0, 0), (cut("leather/grab", k % 2, 0.03, dur, 0.55 * speed, lo=80, hi=1300, a=0.03, b=dur * 0.5), 0, -7))


def sizzle(k, dur=0.3, die=0.09):
    """糖浆烫到东西，滋啦一小声。湿石板的声音放慢，去掉尖。"""
    return cut("water/sizzle", k % 4, 0.02, dur, vary(0.6, 0.75), lo=420, hi=5200, a=0.015, die=die)


def syrup(k, speed=1.0, dur=0.28):
    """一坨滚烫的糖稀：稠，落下去摊开，边上扯丝。"""
    return mix(dur, (cut("step/mud", k % 4, 0, dur, 0.66 * speed, lo=85, hi=2300, onset=True, die=0.08), 0, 0), (cut("water/plop", k % 4, 0.02, dur, 0.62 * speed, lo=80, hi=1200, die=0.09), 0, -5), (strand(k), 0.04, -10))


def tang_wind():
    """憋气：面皮一点点撑开，里面的糖咕嘟咕嘟滚起来，两个角绷得发紧。"""
    dur = 33 * TICK
    layers = [(warp("pot/boil", 0, 1.2, dur, 0.38, 0.85, 1.2, lo=85, hi=1900, wobble=0.1), 0, 0), (warp("floor/creak", 0, 0.1, 0.42, 0.28, 0.46, 1.0, lo=130, hi=1600, wobble=0.12), dur - 0.44, -9),
              (cut("gasp/breath", 2, 0.05, 0.4, 0.55, lo=100, hi=1800, a=0.1, b=0.12), 0.0, -5), (cut("leather/grab", 1, 0, 0.3, 0.46, lo=80, hi=1700, a=0.06), 0.22, -2)]
    for k, at in enumerate((0.0, 0.17, 0.31)):
        layers.append((dough(k, 0.22, 0.9 + 0.08 * k), at, -1 + k))
    return windup(mix(dur, *layers, *bubbles(0.06, dur - 0.06, -7, -6, 0.10, 0.045, 1800)), 1.0, 0.38)


def tang_squirt(k):
    """两头同时挤出一坨：噗地一声，糖稀扯着丝离开。"""
    return mix(0.40, (cut("blow/puff", k, 0.22, 0.2, 0.8, lo=90, hi=2400, a=0.006, b=0.1), 0, -2), (syrup(k, vary(0.95, 1.1)), 0, 0), (smear(k, 0.24, 0.9), 0.02, -5), (strand(k + 1, 1.1), 0.06, -7), (dough(k, 0.18, 1.1), 0, -6), (sizzle(k, 0.24, 0.06), 0.03, -14))


def tang_glob():
    """飞着的糖坨：里面还在咕嘟，外皮滋滋冒汽，贴着地拖过去。"""
    dur = 2.4
    return around(dur, (bed("pan/sizzle", (0, 1), dur, 0.3, 3.6, 0.62, lo=300, hi=3000), 0, -8), (bed("pot/boil", (0, 1), dur, 0.5, 3.3, 0.6, lo=90, hi=1400), 0, 0), (bed("whoosh/low", (1,), dur, 0.1, 1.9, 0.6, lo=60, hi=700, piece=1.1), 0, -6),
                  *[(smear(k, 0.3, 0.6), 0.2 + 0.55 * k, -8) for k in range(4)])


def tang_meet():
    """两头的糖在中间撞上，糊成一摊，滋啦一片。"""
    layers = [(syrup(0, 0.8, 0.4), 0, 2), (syrup(1, 0.9, 0.36), 0.012, 0), (cut("bag/drop", 2, 0, 0.3, 0.8, lo=60, hi=1400, onset=True), 0, -2), (weight(0.24, 0.05, 55, 150), 0, -3), (sizzle(0, 0.6, 0.2), 0.03, -6), (sizzle(2, 0.5, 0.16), 0.10, -9)]
    return mix(0.95, *layers, *lumps(0.16, 0.66, -7, 12), (smear(2, 0.4, 0.55), 0.08, -6))


def tang_land(k):
    return mix(0.42, (syrup(k, 1.05), 0, 0), (sizzle(k, 0.34, 0.1), 0.02, -7), (syrup(k + 1, 1.35, 0.16), 0.07, -10))


def tang_hit(k):
    """糊在人身上，又黏又烫。"""
    return mix(0.50, (syrup(k, 0.85), 0, 0), (cut("punch/body", 2 * k, 0, 0.22, 0.95, lo=60, hi=1700, onset=True), 0, -1), (sizzle(k + 1, 0.42, 0.13), 0.02, -4), (strand(k, 0.9), 0.10, -7), (smear(k + 1, 0.26, 0.7), 0.05, -7))


def tang_sag():
    """糖挤空了，面皮瘪下来，长长地泄一口气。"""
    return mix(0.95, (cut("sigh/person", 0, 0.1, 0.8, 0.95, lo=180, hi=2600, a=0.05, b=0.4), 0.02, -5), (cut("blow/puff", 1, 0.1, 0.55, 0.55, lo=90, hi=1600, a=0.05, b=0.3), 0, -3), (dough(0, 0.4, 0.75), 0.04, 0), (dough(2, 0.34, 0.85), 0.36, -3), (smear(3, 0.3, 0.55), 0.2, -8))


def tang_hurt(k):
    """打在发面上：陷进去，慢慢弹回来，里头的糖晃一下。"""
    return mix(0.36, (cut("punch/body", 1 + k, 0, 0.18, 0.8, lo=60, hi=1200, onset=True, die=0.05), 0, 0), (dough(k, 0.26, 1.1), 0.01, 0), (cut("bag/drop", 1 + k, 0, 0.2, 0.9, lo=70, hi=1300, onset=True, die=0.06), 0, -3), (syrup(k, 1.2, 0.18), 0.05, -9))


def tang_down():
    """面皮破了，滚烫的糖摊一地，汽冒完才没声。"""
    layers = [(dough(0, 0.4, 0.8), 0, 0), (cut("bag/drop", 2, 0, 0.4, 0.72, lo=50, hi=1400, onset=True), 0, 1), (syrup(0, 0.7, 0.45), 0.06, 1), (syrup(1, 0.8, 0.4), 0.2, -2), (cut("step/mud", 2, 0.05, 0.7, 0.5, lo=90, hi=1900, a=0.04, b=0.35), 0.14, -2),
              (cut("blow/puff", 0, 0.1, 0.6, 0.5, lo=100, hi=1900, a=0.05, b=0.35), 0.05, -5), (sizzle(1, 0.9, 0.3), 0.12, -7), (sizzle(3, 0.8, 0.28), 0.34, -10)]
    return mix(1.4, *layers, *lumps(0.35, 1.0, -7, 10), *bubbles(0.4, 1.15, -10, 10, 0.09, 0.2, 1600))


# 名字、响度（最响 100 毫秒，分贝）、做法、给试听单看的一句话
PLAN = [
    ("rou_leap_wind", -18, rou_leap_wind, "肉夹馍 吸一口气，蹬地起跳"),
    ("rou_dive", -14.5, rou_dive, "肉夹馍 一头扎进水里"),
    ("rou_swim_loop", -19, rou_swim, "肉夹馍 水下游动，一直响"),
    ("rou_lurk_wind", -16, rou_lurk_wind, "肉夹馍 停在脚下张嘴，水往上鼓"),
    ("rou_breach", -12.5, rou_breach, "肉夹馍 冲出水面"),
    ("rou_snap", -13, rou_snap, "肉夹馍 在最高处合嘴"),
    ("rou_beach", -13, rou_beach, "肉夹馍 摔回地上"),
    *[(f"rou_flop_{k + 1}", -18, lambda k=k: rou_flop(k), "肉夹馍 搁浅扑腾") for k in range(3)],
    ("rou_bite_wind", -18, rou_bite_wind, "肉夹馍 往后一缩，准备连咬"),
    *[(f"rou_bite_{k + 1}", -15.5, lambda k=k: rou_bite(k), "肉夹馍 咬一口") for k in range(2)],
    *[(f"rou_chomp_{k + 1}", -14, lambda k=k: rou_chomp(k), "肉夹馍 咬到人") for k in range(2)],
    *[(f"rou_hurt_{k + 1}", -17, lambda k=k: rou_hurt(k), "肉夹馍 挨打") for k in range(3)],
    ("rou_down", -13.5, rou_down, "肉夹馍 倒下"),
    ("juan_wind", -18, juan_wind, "春卷 拧紧身子，蓄力"),
    ("juan_whirl", -15, juan_whirl, "春卷 皮甩出去"),
    ("juan_whirl_loop", -18, juan_spin, "春卷 自转，一直响"),
    *[(f"juan_lash_{k + 1}", -14, lambda k=k: juan_lash(k), "春卷 皮抽到人") for k in range(2)],
    ("juan_stop", -17, juan_stop, "春卷 刹住，皮落地"),
    ("juan_reel", -19, juan_reel, "春卷 三把把皮卷回来"),
    *[(f"juan_hurt_{k + 1}", -17, lambda k=k: juan_hurt(k), "春卷 挨打") for k in range(3)],
    ("juan_down", -14, juan_down, "春卷 倒下"),
    ("tang_wind", -18, tang_wind, "糖三角 憋气鼓起来"),
    *[(f"tang_squirt_{k + 1}", -15.5, lambda k=k: tang_squirt(k), "糖三角 两角挤出一对糖") for k in range(3)],
    ("tang_glob_loop", -23, tang_glob, "糖坨 在地上绕过来，一直响"),
    ("tang_meet", -15, tang_meet, "糖坨 两头撞上"),
    *[(f"tang_land_{k + 1}", -19, lambda k=k: tang_land(k), "糖坨 落地") for k in range(3)],
    *[(f"tang_hit_{k + 1}", -15, lambda k=k: tang_hit(k), "糖坨 糊在人身上") for k in range(2)],
    ("tang_sag", -19, tang_sag, "糖三角 挤空了瘪下去"),
    *[(f"tang_hurt_{k + 1}", -17, lambda k=k: tang_hurt(k), "糖三角 挨打") for k in range(3)],
    ("tang_down", -14, tang_down, "糖三角 倒下"),
]


def one(name):
    return kin.one(name, PLAN, OUT)


if __name__ == "__main__":
    kin.run(sys.argv[1:], HERE, PLAN, OUT, one)
