"""早市第二批前三只的音效：咕噜茶叶蛋、硬核锅盔、甜咸豆花。离线运行，不是 Godot，环境和泗寿司那份一样。

  python morning_foley.py            全部重做
  python morning_foley.py 名字 …     只做这几条（名字写开头几个字就行）

取声、切段、混合、登记都借 sushi_foley_r2.py 的，主体一样是照真实录音学来的实物声，没有正弦音，也不拿音高给连招排队。
导出到 ../exports/morning/，每条用了哪段录音、谁录的，写在本目录 morning_sources.csv。

三只靠材质分：
  茶叶蛋  硬壳磕石板、壳里的碎纹咯吱响，滚起来是一整片石板上的隆隆声，底下带着沙粒
  锅盔    干硬的饼：闷的敲击、掰开的脆茬、芝麻和饼渣；铁锅只在撞人和倒下时露一下，余音很短
  豆花    湿、软、沉：一捧嫩豆腐甩出去、拍在石板上。甜的糖水稠，拖得长、发闷；咸的酱汤稀，水声亮，带榨菜的脆

抬手（_wind）的长度等于出手步数，改了出手时刻要来改同名那条的步数再导一次，foe_sound_test.gd 会查。
"""
import csv
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).parent))
import sushi_foley_r2 as kit  # noqa: E402
from sushi_foley_r2 import RATE, TICK, around, beats, bed, cut, ease, hollow, mix, secs, warp, weight, windup  # noqa: E402

HERE = Path(__file__).resolve()
OUT = HERE.parents[1] / "exports/morning"


def vary(a, b):
    return kit.rng.uniform(a, b)


# --- 茶叶蛋 ----------------------------------------------------------------

EGG = ((430, 1.0), (715, 0.8), (1240, 0.5))


def grit(k, speed=1.0):
    """壳底下碾过的沙粒。"""
    return cut("step/pebbles", k % 4, 0, 0.20, speed * vary(0.92, 1.08), lo=200, hi=5200, onset=True, die=0.06)


def shell(k, speed=1.0):
    """蛋壳上的碎纹挤了一下。"""
    return cut("egg/crack", 0, (0, 0.05, 0.11)[k % 3], 0.16, speed * vary(0.85, 1.1), lo=350, hi=6500, onset=True, die=0.05)


def knock(k, speed=1.0):
    """整颗蛋磕在石头上：硬，里面是实的。"""
    x = mix(0.24, (cut("apple/drop", 0, 0, 0.20, 0.80 * speed, lo=90, hi=3200, onset=True), 0, 0),
            (cut("knock/table", 2 + k % 3, 0, 0.16, 0.72 * speed, lo=110, hi=2600, onset=True, die=0.05), 0.001, -3),
            (weight(0.2, 0.045, 60, 170), 0, -4))
    return x


def egg_wind(ticks=34):
    """缩起脚原地打转，越碾越急。"""
    dur = ticks * TICK
    layers = [(warp("skateboard/roll", 1, 1.0, dur, 0.38, 1.05, 1.2, lo=110, hi=2600, wobble=0.06), 0, -4)]
    for k, at in enumerate(beats(0.0, dur - 0.05, 0.125, 0.052)):
        layers += [(grit(k, 0.9), at, -3 + kit.rng.normal(0, 1.5)), (shell(k), at + 0.02, -12)]
    return windup(mix(dur, *layers), 1.3, 0.22)


def egg_go():
    """脚底一蹬，碾着沙弹出去。"""
    return mix(0.55, (cut("whoosh/low", 2, 0.27, 0.5, 1.25, lo=70, hi=1900, a=0.02, b=0.3), 0, -1),
               (warp("ice_skate/glide", 0, 1.1, 0.24, 1.0, 0.55, 1.0, lo=260, hi=4200) * np.exp(-secs(0.24) / 0.08), 0, -3),
               (knock(0), 0, -2), (grit(1), 0.015, -4), (grit(3), 0.07, -8))


def egg_roll():
    """一整片石板上滚过去：隆隆的底子，蛋不是正圆，一圈一圈轻重不匀。"""
    dur = 2.6
    layers = [(bed("skateboard/roll", (0,), dur, 0.4, 6.2, 0.82, lo=75, hi=2300), 0, 0),
              (bed("office_chair/roll", (0,), dur, 0.4, 6.6, 0.9, lo=60, hi=900), 0, -3)]
    for k, at in enumerate(beats(0.0, dur - 0.06, 0.112, 0.112, 0.16)):
        layers.append((knock(k, vary(0.9, 1.1)), at, -9 + (2 if k % 2 else 0) + kit.rng.normal(0, 1.4)))
        if k % 2:
            layers.append((grit(k), at + vary(0, 0.05), -13 + kit.rng.normal(0, 2)))
    return around(dur, *layers)


def egg_bounce(k):
    hit = mix(0.5, (knock(k, 0.86), 0, 1), (cut("heavy_drop/floor", 0, 0, 0.32, 1.0, lo=50, hi=900, onset=True, die=0.08), 0, -3),
              (shell(k, 0.8), 0.004, -4), (shell(k + 1), 0.05, -9), (grit(k), 0.03, -8), (grit(k + 2), 0.13, -13))
    return mix(0.55, (hit, 0, 0), (hollow(hit[:round(0.12 * RATE)], EGG, 4, 0.05), 0, -9))


def egg_brake():
    """急刹：壳在石板上蹭出一道，越来越慢，最后晃两晃。"""
    dur = 0.85
    drag = warp("ice_skate/glide", 1, 1.4, 0.62, 0.95, 0.34, 0.8, lo=170, hi=3600, wobble=0.10) * (1 - secs(0.62) / 0.62) ** 0.8
    layers = [(drag, 0, 0), (warp("skateboard/roll", 1, 2.0, 0.6, 0.9, 0.3, 0.8, lo=80, hi=1800) * (1 - secs(0.6) / 0.6), 0, -4)]
    for k, at in enumerate(beats(0.0, 0.66, 0.05, 0.17)):
        layers.append((grit(k, 0.95), at, -6 - 7 * at))
    return ease(mix(dur, *layers, (knock(1, 0.8), 0.63, -8), (knock(2, 0.84), 0.76, -13)), 0.004, 0.06)


def egg_dizzy():
    """原地晃着转晕，壳底一下一下磕地，越晃越慢。"""
    layers = []
    for k, at in enumerate(beats(0.02, 1.05, 0.15, 0.27, 0.10)):
        layers += [(knock(k, 0.95), at, -2 - 6 * at), (grit(k, 0.8), at + 0.03, -7 - 5 * at)]
    return mix(1.3, *layers)


def egg_bump():
    """撞在人身上：闷，壳跟着响。"""
    return mix(0.42, (cut("punch/body", 0, 0, 0.30, 0.92, lo=55, hi=2600, onset=True), 0, 0), (knock(2, 0.9), 0.004, -2),
               (shell(1, 0.9), 0.012, -8), (cut("cloth/rustle", 1, 0.05, 0.22, 1.0, lo=150, hi=3200), 0.03, -14))


def egg_hurt(k):
    return mix(0.28, (shell(k, 0.9), 0, 0), (cut("apple/drop", 0, 0, 0.18, vary(0.95, 1.1), lo=120, hi=2800, onset=True), 0, -2),
               (shell(k + 1, 1.1), 0.045, -8), (weight(0.16, 0.035, 70, 190), 0, -7))


def egg_down():
    """整颗压碎：脆壳一层层塌，里面是软的。"""
    layers = [(knock(0, 0.78), 0, 0), (cut("step/mud", 1, 0, 0.4, 0.78, lo=90, hi=2600, onset=True, die=0.13), 0.02, -3),
              (cut("egg/crack", 0, 0, 0.6, 0.7, lo=250, hi=6000, onset=True, die=0.2), 0, 0)]
    for k, at in enumerate(beats(0.03, 0.62, 0.035, 0.12, 0.35)):
        layers.append((shell(k, vary(0.75, 1.15)), at, -5 - 12 * at + kit.rng.normal(0, 2)))
    for k, at in enumerate(beats(0.28, 0.78, 0.07, 0.14, 0.35)):
        layers.append((grit(k, 1.1), at, -15 - 6 * at))
    return mix(1.05, *layers)


# --- 锅盔 ------------------------------------------------------------------

BREAD = ((235, 1.0), (410, 0.8), (690, 0.45))


def crust(k, speed=1.0, dur=0.22):
    """掰开干饼的脆茬。"""
    sound, seed = (("step/twigs", 1), ("step/leaves", 1), ("step/twigs", 2), ("step/leaves", 3))[k % 4]
    return cut(sound, seed, 0, dur, speed * vary(0.62, 0.78), lo=260, hi=5200, onset=True, die=0.07)


def slab(k, speed=1.0):
    """一厚块饼敲在硬东西上：闷、干、没有余音。"""
    x = mix(0.26, (cut("knock/table", k % 2, 0, 0.20, 0.66 * speed, lo=85, hi=2200, onset=True, die=0.06), 0, 0),
            (cut("dumbbell/place", 0, 0, 0.24, 0.95 * speed, lo=60, hi=1500, onset=True, die=0.07), 0, -2),
            (weight(0.2, 0.05, 55, 150), 0, -5))
    return mix(0.30, (x, 0, 0), (hollow(x[:round(0.1 * RATE)], BREAD, 3.5, 0.04), 0, -8))


def sesame(dur, a, top, first=0.016, last=0.06):
    """芝麻和饼渣撒在石板上。"""
    return [(cut("step/pebbles", 1 + k % 3, 0, 0.06, vary(1.2, 1.7), lo=900, hi=6200, onset=True, die=0.014), at, top - 14 * (at - a) + kit.rng.normal(0, 2.5))
            for k, at in enumerate(beats(a, dur, first, last, 0.45))]


def step(k, speed=1.0):
    """它自己的脚步，沉。"""
    return mix(0.28, (cut("land/concrete", k % 2, 0, 0.24, 0.74 * speed, lo=55, hi=1700, onset=True, die=0.07), 0, 0), (grit(k, 0.8), 0.01, -9))


def pan(k, speed=1.0, die=0.07):
    """铁锅：厚、哑，只响一小截。"""
    sound, seed = (("pot/clang", 2), ("saucepan/hit", 1), ("pot/clang", 2), ("saucepan/hit", 0))[k % 4]
    return cut(sound, seed, 0, 0.40, 0.56 * speed, lo=130, hi=3600, onset=True, die=die)


def guokui_charge_wind():
    """沉下身子，把盾往地上一顿，跺两下脚。"""
    dur = 38 * TICK
    return windup(mix(dur, (slab(0), 0.02, 2), (warp("ice_skate/glide", 0, 2.2, dur, 0.28, 0.55, 1.2, lo=120, hi=2400, wobble=0.15), 0, -6),
                      (crust(0), 0.03, -8), (step(0), 0.22, -1), (step(1), 0.41, 1), (grit(2, 0.8), 0.47, -5),
                      (cut("leather/grab", 1, 0, 0.3, 0.7, lo=120, hi=2600), 0.14, -6)), 0.9, 0.42)


def guokui_charge():
    return mix(0.62, (cut("whoosh/heavy", 0, 0.36, 0.5, 0.9, lo=45, hi=1700, a=0.02, b=0.25), 0, 0), (step(0, 0.9), 0, 0),
               (warp("ice_skate/glide", 0, 1.0, 0.45, 0.5, 0.75, 1.0, lo=130, hi=3000) * np.exp(-secs(0.45) / 0.2), 0.01, -4), (crust(1), 0.02, -9))


def guokui_push():
    """盾沿刮着石板往前推，脚步一下重一下轻地跟着，锅在头上轻轻磕。"""
    dur = 2.1
    layers = [(bed("ice_skate/glide", (0,), dur, 0.5, 6.0, 0.52, lo=110, hi=2300), 0, 0),
              (bed("saw/wood", (0,), 1.5, 0.05, 2.65, 0.55, lo=130, hi=1800), 0.3, -9)]
    for k, at in enumerate(beats(0.0, dur - 0.1, 0.235, 0.235, 0.07)):
        layers.append((step(k, vary(0.92, 1.06)), at, 2 if k % 2 == 0 else -1))
        layers.append((crust(k), at + 0.04, -14 + kit.rng.normal(0, 2)))
        if k % 3 == 1:
            layers.append((pan(1, 0.9, 0.025), at + 0.05, -19))
    return around(dur, *layers)


def guokui_crash():
    """连盾带人撞停：先一声闷的，饼崩了渣，头上的锅跟着一震。"""
    return mix(0.95, (slab(0, 0.82), 0, 2), (cut("heavy_drop/floor", 0, 0, 0.6, 0.85, lo=45, hi=1700, onset=True, die=0.13), 0, 0),
               (weight(0.35, 0.09, 48, 135), 0, 3), (crust(0, 0.9, 0.3), 0.005, -3), (crust(2, 1.0), 0.07, -8), (pan(0, 0.95, 0.06), 0.035, -9), (step(1), 0.30, -8),
               *sesame(0.75, 0.10, -12))


def guokui_smash_wind():
    """把盾从身前举过头顶：饼离地，胳膊使劲，越举越高。"""
    dur = 48 * TICK
    return windup(mix(dur, (slab(1, 1.1), 0, -5), (cut("leather/grab", 1, 0, 0.35, 0.55, lo=90, hi=2200), 0.05, 0),
                      (warp("door/creak", 0, 0.5, 0.6, 0.35, 0.55, 1.0, lo=110, hi=1500, wobble=0.12), 0.12, -8),
                      (cut("whoosh/plank", 0, 0, 0.45, 0.62, lo=50, hi=1400, a=0.1, b=0.2), 0.28, -1),
                      (cut("cloth/flag", 1, 0.1, 0.4, 0.62, lo=90, hi=1800, a=0.1), 0.38, -5), (crust(1), 0.33, -12)), 0.8, 0.45)


def guokui_smash():
    """盾拍进地里：最沉的一下，石板跟着震，缝里的水和饼渣落回来。"""
    return mix(1.25, (slab(1, 0.7), 0, 2), (cut("heavy_drop/floor", 0, 0, 0.9, 0.72, lo=38, hi=1900, onset=True, die=0.2), 0, 2), (cut("heavy_drop/floor", 2, 0.18, 0.6, 0.8, lo=38, hi=1100, die=0.16), 0.01, -1), (weight(0.5, 0.14, 42, 120), 0, 5),
               (crust(2, 0.85, 0.35), 0.006, -3), (cut("step/puddle", 2, 0, 0.5, 0.8, lo=220, hi=4200, onset=True, die=0.16), 0.05, -8),
               (pan(0, 0.9, 0.05), 0.05, -13), *sesame(1.05, 0.14, -12))


def guokui_pull():
    """扶着盾来回撬，石缝里咯吱咯吱，最后拔出来。长度对着拔盾那一段。"""
    dur = 50 * TICK
    layers = []
    for k, at in enumerate((0.0, 0.20, 0.38)):
        layers += [(cut("step/pebbles", (4, 6, 6)[k], (0.45, 0.35, 0.80)[k], 0.20, 0.55, lo=130, hi=2800, a=0.03, b=0.08), at, -2 + k), (crust(k, 0.9), at + 0.05, -8)]
    # 剩 18 步时盾离地。
    return mix(dur, *layers, (warp("door/creak", 1, 0.4, 0.5, 0.4, 0.6, 1.0, lo=120, hi=1700, wobble=0.15), 0.02, -10),
               (slab(0, 1.15), 0.535, 0), (cut("bag/drop", 3, 0, 0.1, 0.8, lo=80, hi=1600, onset=True), 0.535, -6), (grit(0), 0.56, -6))


def guokui_up():
    return mix(0.40, (slab(1, 1.05), 0, 0), (cut("leather/grab", 0, 0, 0.2, 0.7, lo=150, hi=2600), 0.02, -7), (grit(1), 0.03, -12))


def guokui_block(k):
    """打在盾上：厚饼闷闷一声，掉几粒芝麻。"""
    return mix(0.42, (slab(k, vary(0.98, 1.1)), 0, 0), (crust(k, 1.05, 0.12), 0.002, -7), *sesame(0.32, 0.05, -15, 0.03, 0.08))


def guokui_ice():
    """盾面结上一层冰，咔咔地爬开。"""
    return mix(0.85, (cut("ice/crack", 0, 0.1, 0.6, 0.72, lo=260, hi=5600, onset=True, die=0.2), 0, 0), (cut("ice/crack", 1, 0.58, 0.4, 0.85, lo=400, hi=6000, die=0.12), 0.13, -5),
               (cut("step/powder", 1, 0.25, 0.5, 0.7, lo=300, hi=4800, a=0.04), 0.06, -5), (slab(0, 1.15), 0, -7))


def guokui_shatter():
    """整张饼裂成八块，往前崩出去，一块块落在石板上。"""
    layers = [(slab(0, 0.74), 0, 2), (weight(0.4, 0.09, 45, 130), 0, -1), (cut("tree/fall", 0, 1.78, 0.5, 0.9, lo=120, hi=3800, die=0.13), 0, -3),
              (cut("crisp_packet/rustle", 0, 0.6, 0.5, 0.55, lo=300, hi=4600, die=0.16), 0.01, -6)]
    for k in range(5):
        layers.append((crust(k, vary(0.8, 1.1), 0.3), 0.004 + 0.032 * k + vary(0, 0.012), -1 - 2 * k))
    for k, at in enumerate((0.36, 0.45, 0.50, 0.61, 0.70, 0.84)):
        layers.append((slab(k, vary(1.15, 1.5)), at, -9 - 1.5 * k))
    return mix(1.35, *layers, *sesame(1.15, 0.2, -11))


def guokui_butt_wind():
    """低头，铁锅往下一扣，脚在后面刨。"""
    dur = 28 * TICK
    return windup(mix(dur, (pan(1, 1.0, 0.035), 0.01, -5), (cut("leather/grab", 1, 0, 0.25, 0.8, lo=130, hi=2600), 0.03, -2),
                      (grit(0, 0.8), 0.13, 0), (grit(1, 0.8), 0.28, 2), (step(0, 1.15), 0.28, -2)), 0.8, 0.5)


def guokui_butt():
    return mix(0.42, (cut("swish/fast", 1, 0, 0.28, 0.72, lo=60, hi=2200), 0, 0), (step(1, 1.1), 0, -1), (cut("whoosh/plank", 1, 0, 0.3, 0.85, lo=60, hi=1600), 0.02, -2), (grit(2), 0.01, -8))


def guokui_pot(k):
    """铁锅磕在人身上：当的一声立刻被捂住。"""
    return mix(0.52, (pan(0, (1.0, 1.07)[k], 0.085), 0, 0), (cut("punch/body", 1, 0, 0.3, 0.9, lo=55, hi=2000, onset=True), 0, 0), (weight(0.22, 0.05, 60, 160), 0, -4), (pan(1, 0.93, 0.03), 0.004, (-7, -10)[k]))


def guokui_miss():
    """头槌撞空，收住脚。"""
    return mix(0.42, (step(0, 1.1), 0, 0), (warp("ice_skate/glide", 0, 3.0, 0.3, 0.7, 0.3, 1.0, lo=200, hi=3000) * np.exp(-secs(0.3) / 0.1), 0.01, -5), (pan(1, 1.05, 0.025), 0.05, -13))


def guokui_winded():
    """连撞三下，呼哧呼哧喘两口，身子跟着起伏。"""
    puff = [cut("breath/pant", 0, a, 0.42, 0.62, lo=110, hi=2300, a=0.08, b=0.2) for a in (0.6, 2.0)]
    return mix(1.15, (puff[0], 0.03, 0), (puff[1], 0.58, -2), (cut("leather/grab", 1, 0, 0.3, 0.55, lo=90, hi=1500), 0.1, -9), (cut("cloth/rustle", 1, 0, 0.3, 0.6, lo=100, hi=2000), 0.62, -10), (step(0), 0, -6))


def guokui_hurt(k):
    """背后那块芯子挨打：外脆里软。"""
    return mix(0.34, (crust(k, 0.95), 0, -1), (cut("bag/drop", 1 + k % 3, 0, 0.24, 0.9, lo=70, hi=1800, onset=True, die=0.07), 0, 0), (slab(k, 1.05), 0, -4))


def guokui_down():
    """一大块饼塌下去，锅扣在石板上晃两晃。"""
    layers = [(slab(0, 0.7), 0, 1), (cut("bag/drop", 1, 0, 0.4, 0.75, lo=50, hi=1500, onset=True), 0, 0)]
    for k in range(5):
        layers.append((crust(k, vary(0.8, 1.05), 0.3), 0.01 + 0.06 * k, -2 - 2 * k))
    for k, at in enumerate((0.42, 0.60, 0.73, 0.82, 0.885)):
        layers.append((pan(k, 1.0, 0.07), at, -5 - 3.2 * k))
    return mix(1.4, *layers, *sesame(1.1, 0.2, -13))


# --- 豆花 ------------------------------------------------------------------

def jelly(k, speed=1.0, dur=0.24):
    """嫩豆腐颤一下、拍一下。"""
    sound, seed = (("step/mud", 1), ("step/mud", 2), ("step/mud", 3))[k % 3]
    return mix(dur, (cut(sound, seed, 0, dur, speed * vary(0.66, 0.78), lo=85, hi=2400, onset=True, die=0.075), 0, 0),
               (cut("sofa/sit", 0, 0.1, dur, 1.0 * speed, lo=70, hi=900, onset=True, die=0.06), 0, -5))


def broth(k, speed=1.0, dur=0.4):
    """一勺汤水。"""
    return cut("step/puddle", 1 + k % 3, 0, dur, speed * vary(0.88, 1.05), lo=220, hi=5200, onset=True, die=0.12)


def crisp(k):
    """榨菜丁。"""
    return cut("apple/bite", k % 2, 0, 0.12, vary(0.6, 0.75), lo=700, hi=5200, onset=True, die=0.03)


def ladle(k, speed=1.0):
    """铜勺磕碗沿，捂着的。"""
    return cut("cutlery/plate", k % 2, 0, 0.14, 0.55 * speed, lo=300, hi=3400, onset=True, die=0.03)


def dip(ticks, last):
    """勺子舀下去、压住、往后绷紧。last 是勺柄绷了多久。"""
    dur = ticks * TICK
    layers = [(ladle(0), 0.01, -7), (jelly(0, 0.95), 0.05, -1), (cut("water/plop", 0, 0.05, 0.5, 0.8, lo=110, hi=1700), 0.07, -5), (jelly(1, 1.05), 0.22, -2),
              (warp("floor/creak", 0, 0.1, last, 0.32, 0.50, 1.0, lo=180, hi=2100, wobble=0.1), dur - last - 0.02, -8),
              (cut("leather/grab", 1, 0, last, 0.5, lo=90, hi=1800, a=0.08), dur - last, -5)]
    for k, at in enumerate(beats(dur * 0.45, dur - 0.05, 0.13, 0.06)):
        layers.append((jelly(k, 1.15, 0.14), at, -6 + 5 * at / dur))
    return windup(mix(dur, *layers), 0.8, 0.45)


def splash(sweet):
    """一大把泼出去：勺柄弹开，豆花甩成一片。"""
    layers = [(cut("whoosh/plank", 1, 0, 0.35, 0.8, lo=60, hi=1700), 0, -2), (ladle(1, 0.9), 0.0, -7)]
    for k in range(4):
        layers.append((jelly(k, 0.9 if sweet else 1.1), 0.015 + 0.033 * k, -1 - 1.5 * k))
    if sweet:
        layers += [(cut("step/mud", 2, 0.05, 0.55, 0.62, lo=300, hi=2300, a=0.03, b=0.3), 0.05, -4), (jelly(1, 0.8, 0.3), 0.09, -4), (broth(0, 0.7), 0.04, -7)]
    else:
        layers += [(broth(1, 1.05), 0.02, -1), (broth(2, 1.1), 0.09, -5), (crisp(0), 0.06, -12), (crisp(1), 0.13, -15)]
    return mix(0.75, *layers)


def clash():
    """甜咸两拨撞在半空，糊成一团落下来。"""
    layers = [(cut("splash/plunge", 0, 0, 0.55, 0.66, lo=110, hi=4200, onset=True), 0, -1), (cut("bag/drop", 2, 0, 0.3, 0.8, lo=60, hi=1400, onset=True), 0, -1)]
    for k, at in enumerate((0, 0.03, 0.07, 0.12, 0.31, 0.38, 0.47, 0.60)):
        layers.append((jelly(k, vary(0.85, 1.15)), at, (-1 if k < 4 else -7) - 0.7 * k))
    return mix(0.95, *layers, (broth(0), 0.05, -5), (broth(1, 0.9), 0.34, -10), (crisp(0), 0.08, -14))


def pour(sweet, k):
    """连着泼的一小勺。"""
    wet = [(cut("step/mud", k, 0.08, 0.28, 0.6, lo=120, hi=2000, a=0.02, b=0.15), 0.03, -4)] if sweet else [(broth(k, 1.1, 0.25), 0.01, -3), (crisp(k), 0.05, -16)]
    return mix(0.34, (jelly(k, 0.95 if sweet else 1.12), 0, 0), (cut("swish/fast", 1 + k % 2, 0, 0.2, 0.8, lo=80, hi=1900), 0, -4), *wet)


def curd_land(k):
    """豆花块落地散开。"""
    return mix(0.30, (jelly(k, 1.15, 0.2), 0, 0), (jelly(k + 1, 1.3, 0.14), 0.035, -7), (broth(k, 1.0, 0.18), 0.01, -9))


def curd_hit(k):
    """糊在人身上。"""
    return mix(0.36, (jelly(k, 0.8), 0, -2), (jelly(k + 1, 0.85), 0, 0), (cut("punch/body", 2, 0, 0.2, 0.9, lo=60, hi=1500, onset=True), 0, -2), (broth(k, 0.9, 0.25), 0.02, -9))


def slosh():
    """走动时碗里的豆花晃荡。"""
    dur = 2.6
    layers = [(bed("drain/gurgle", (0,), dur, 0.3, 4.6, 0.6, lo=110, hi=1300), 0, -9)]
    for k, at in enumerate(beats(0.05, dur - 0.1, 0.33, 0.33, 0.14)):
        layers.append((jelly(k, vary(0.85, 1.0)), at, 0 if k % 2 else -3))
        layers.append((cut("water/plop", k % 2, 0.05, 0.3, 0.75, lo=100, hi=1300), at + 0.05, -6))
    return around(dur, *layers)


def shocked():
    """愣住：勺子磕了一下碗沿，豆花一颤一颤停下来。"""
    layers = [(ladle(0), 0, -2), (ladle(1, 0.9), 0.06, -7), (cut("breath/pant", 1, 0.5, 0.2, 0.8, lo=200, hi=2200, a=0.03), 0.02, -12)]
    for k, at in enumerate(beats(0.08, 0.72, 0.09, 0.16)):
        layers.append((jelly(k, 1.1, 0.16), at, -1 - 11 * at))
    return mix(0.9, *layers)


def douhua_hurt(k):
    return mix(0.32, (jelly(k, 0.92), 0, 0), (cut("bag/drop", 1 + k % 3, 0, 0.2, 1.0, lo=70, hi=1300, onset=True, die=0.06), 0, -3), (jelly(k + 1, 1.2, 0.16), 0.06, -7), (broth(k, 1.0, 0.2), 0.01, -10))


def down(sweet):
    """翻了：甜的是粗陶碗磕碎，咸的是竹筒滚倒，豆花摊一地。"""
    layers = [(jelly(0, 0.72, 0.4), 0, 1), (cut("step/mud", 2, 0.05, 0.7, 0.55, lo=90, hi=2000, a=0.02, b=0.35), 0.06, -2)]
    for k, at in enumerate((0.05, 0.12, 0.22, 0.35)):
        layers.append((jelly(k, 0.95), at, -3 - 2 * k))
    if sweet:
        layers += [(cut("plate/break", 0, 0, 0.5, 0.50, lo=180, hi=3200, onset=True, die=0.10), 0.02, -5), (cut("plate/set", 0, 0, 0.3, 0.55, lo=150, hi=2200, onset=True, die=0.06), 0, -4), (broth(0, 0.7), 0.05, -7)]
    else:
        layers += [(cut("land/wood", 0, 0, 0.4, 0.9, lo=80, hi=2400, onset=True, die=0.09), 0, -2), (broth(1), 0.04, -2), (crisp(0), 0.1, -13)]
        layers += [(cut("knock/table", k % 2, 0, 0.18, 0.8, lo=140, hi=2000, onset=True, die=0.05), at, -8 - 3 * k) for k, at in enumerate((0.30, 0.47, 0.59))]
    return mix(1.1, *layers, (ladle(0, 0.9), 0.26, -9), (ladle(1), 0.36, -14))


# 名字、响度（最响 100 毫秒，分贝）、做法、给试听单看的一句话
PLAN = [
    ("egg_wind", -18, egg_wind, "茶叶蛋 缩脚原地打转，蓄力"),
    ("egg_go", -15, egg_go, "茶叶蛋 弹射出去"),
    ("egg_roll_loop", -19, egg_roll, "茶叶蛋 滚动，一直响"),
    *[(f"egg_bounce_{k + 1}", -14, lambda k=k: egg_bounce(k), "茶叶蛋 撞墙弹开") for k in range(3)],
    ("egg_bump", -14, egg_bump, "茶叶蛋 撞到人"),
    ("egg_brake", -16, egg_brake, "茶叶蛋 急刹"),
    ("egg_dizzy", -20, egg_dizzy, "茶叶蛋 原地晃晕"),
    *[(f"egg_hurt_{k + 1}", -18, lambda k=k: egg_hurt(k), "茶叶蛋 挨打") for k in range(3)],
    ("egg_down", -14, egg_down, "茶叶蛋 倒下"),
    ("guokui_charge_wind", -17, guokui_charge_wind, "锅盔 顶盾，准备冲"),
    ("guokui_charge", -14, guokui_charge, "锅盔 冲出去"),
    ("guokui_push_loop", -18, guokui_push, "锅盔 推着盾冲，一直响"),
    ("guokui_crash", -13.5, guokui_crash, "锅盔 撞墙停下"),
    ("guokui_smash_wind", -18, guokui_smash_wind, "锅盔 举盾过头"),
    ("guokui_smash", -13, guokui_smash, "锅盔 砸地"),
    ("guokui_pull", -17, guokui_pull, "锅盔 拔盾"),
    ("guokui_up", -18, guokui_up, "锅盔 重新举好"),
    *[(f"guokui_block_{k + 1}", -16, lambda k=k: guokui_block(k), "锅盔 盾挡下") for k in range(3)],
    ("guokui_ice", -16, guokui_ice, "锅盔 盾结冰"),
    ("guokui_shatter", -13, guokui_shatter, "锅盔 盾碎"),
    ("guokui_butt_wind", -18, guokui_butt_wind, "锅盔 低头，准备铁锅头槌"),
    ("guokui_butt", -16, guokui_butt, "锅盔 头槌冲出"),
    *[(f"guokui_pot_{k + 1}", -14, lambda k=k: guokui_pot(k), "锅盔 铁锅撞到人") for k in range(2)],
    ("guokui_miss", -20, guokui_miss, "锅盔 头槌落空"),
    ("guokui_winded", -19, guokui_winded, "锅盔 连撞三下后喘气"),
    *[(f"guokui_hurt_{k + 1}", -17, lambda k=k: guokui_hurt(k), "锅盔 本体挨打") for k in range(3)],
    ("guokui_down", -13.5, guokui_down, "锅盔 倒下"),
    ("douhua_quarrel_wind", -18, lambda: dip(66, 0.50), "豆花 对泼前舀满、压勺"),
    ("douhua_pour_wind", -18, lambda: dip(48, 0.34), "豆花 朝人泼前压勺"),
    ("sweet_splash", -15, lambda: splash(True), "甜豆花 一大把泼出"),
    ("salty_splash", -15, lambda: splash(False), "咸豆花 一大把泼出"),
    ("douhua_clash", -14, clash, "两拨在中间撞上"),
    *[(f"sweet_pour_{k + 1}", -17, lambda k=k: pour(True, k), "甜豆花 连泼的一勺") for k in range(3)],
    *[(f"salty_pour_{k + 1}", -17, lambda k=k: pour(False, k), "咸豆花 连泼的一勺") for k in range(3)],
    *[(f"curd_land_{k + 1}", -20, lambda k=k: curd_land(k), "豆花块落地") for k in range(3)],
    *[(f"curd_hit_{k + 1}", -15, lambda k=k: curd_hit(k), "豆花块糊在人身上") for k in range(2)],
    ("douhua_slosh_loop", -24, slosh, "豆花 走动时晃荡，一直响"),
    ("douhua_shocked", -18, shocked, "豆花 另一只倒下，愣住"),
    *[(f"douhua_hurt_{k + 1}", -17, lambda k=k: douhua_hurt(k), "豆花 挨打") for k in range(3)],
    ("sweet_down", -14, lambda: down(True), "甜豆花 倒下"),
    ("salty_down", -14, lambda: down(False), "咸豆花 倒下"),
]


def one(name, plan=PLAN, out=OUT):
    _, level, build, _ = next(row for row in plan if row[0] == name)
    seed = zlib.crc32(name.encode()) % 100000
    kit.rng = np.random.default_rng(seed)
    kit.used.clear()
    loop = name.endswith("_loop")
    y = kit.master(build(), level, loop)
    if not loop:
        y = ease(y, 0.0005, 0.012)
        y[0] = y[-1] = 0
    assert np.isfinite(y).all() and np.abs(y).max() < 0.84, name
    sf.write(out / f"{name}.wav", y, RATE, subtype="PCM_16")
    rows = [[name, sound, str(s), str(n or ""), str(seed), "CC0 1.0", kit.credit(sound, n)] for (sound, s), n in sorted(kit.used.items())]
    return name, rows, round(len(y) / RATE, 5)


def run(words, source=HERE, plan=PLAN, folder=OUT, job=one):
    """morning_more_foley.py 也用这一套登记，只是换成自己的清单和文件夹。"""
    folder.mkdir(parents=True, exist_ok=True)
    names = [p[0] for p in plan]
    table = source.with_name(source.stem.replace("_foley", "_sources") + ".csv")
    rows, licenses, assets = [], [], []
    script = source.relative_to(kit.ROOT).as_posix()
    if table.is_file():
        with table.open(encoding="utf-8-sig", newline="") as stream:
            rows = list(csv.reader(stream))[1:]
    with ProcessPoolExecutor(4) as pool:
        for name, fresh, length in pool.map(job, [n for n in names if not words or any(n.startswith(w) for w in words)]):
            rows = [r for r in rows if r[0] != name] + fresh
            asset = "SFX-MORNING-" + name.upper().replace("_", "-")
            named = [r[6].rsplit(" ", 1) for r in fresh if r[6].rsplit(" ", 1)[1].startswith("http")]
            licenses.append([asset, f"{name}.wav", " ; ".join(sorted({p for _, p in named})), " ; ".join(sorted({a for a, _ in named})) or "Earshot", "CC0 1.0 source models", "Yes", "No", "Yes", "2027-01-01",
                             f"Earshot {kit.RENDERER[:7]} " + " ".join(f"{r[1]}#{r[2]}" for r in fresh) + f"; Turkon offline processing; per-recording credits in {table.name}"])
            assets.append([asset, "SFX", script, script, (folder / f"{name}.wav").relative_to(kit.ROOT).as_posix(), RATE, 1, "PCM16 WAV", length, asset, "TechnicalOnly", "Preview", ""])
    rows = sorted((r for r in rows if r[0] in names), key=lambda r: (names.index(r[0]), r[1], r[2]))
    with table.open("w", encoding="utf-8-sig", newline="") as stream:
        out = csv.writer(stream, lineterminator="\n")
        out.writerow(["声音", "earshot 音源", "音源种子", "第几份录音", "脚本种子", "授权", "录音作者与出处"])
        out.writerows(rows)
    kit.update_manifest(kit.ROOT / "production/manifests/audio_manifest.csv", assets)
    kit.update_manifest(HERE.with_name("audio_license_manifest.csv"), licenses)
    print(len(assets), "条")


if __name__ == "__main__":
    run(sys.argv[1:])
