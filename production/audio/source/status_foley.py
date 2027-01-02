"""五种状态的音效：冻结、冻伤、燃烧、中毒、反胃。离线运行，不是 Godot，环境和 morning_foley.py 一样。

  python status_foley.py            全部重做
  python status_foley.py 名字 …     只做这几条（名字写开头几个字就行）

取声、切段、登记都借 morning_foley.py 和 sushi_foley_r2.py 的，主体是照真实录音学来的实物声，没有正弦音。
导出到 ../exports/status/，每条用了哪段录音、谁录的，写在本目录 status_sources.csv。

  *_on     挂上的那一声
  *_bite   每跳一次，三个变化轮着放。一场里会响很多次，所以短、轻、不带尖
材质：冻结是冰一下子冻实；冻伤是霜粒爬开；燃烧是油锅；中毒是稠汤冒泡；反胃是肚子里咕噜。
反胃自己不跳伤，它带着的中毒会响。
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import morning_foley as kin  # noqa: E402
import sushi_foley_r2 as kit  # noqa: E402
from morning_foley import vary  # noqa: E402
from morning_more_foley import bubbles  # noqa: E402
from sushi_foley_r2 import beats, cut, mix, warp, weight  # noqa: E402

HERE = Path(__file__).resolve()
OUT = HERE.parents[1] / "exports/status"


def grain(k, speed=1.0, die=0.012):
    """一小粒冰裂开。"""
    return cut("ice/crack", k % 2, (0.02, 0.33, 0.19, 0.41, 0.26, 0.55)[k % 6], 0.07, speed * vary(0.9, 1.15), lo=700, hi=6800, onset=True, a=0.0008, die=die)


def hoar(k, dur, speed=0.8, a=0.05):
    """踩在干粉雪上那种细碎的挤压声，当作霜在长。"""
    return cut("step/powder", k % 3, 0.2, dur, speed, lo=420, hi=6000, a=a, b=dur * 0.45)


def freeze_on(k):
    """裂纹飞快地往里收，末了一声实的：整块冻住了。"""
    run = [(grain(j + k, 0.95 + 0.02 * j), at, -9 + 34 * at) for j, at in enumerate(beats(0.0, 0.17, 0.034, 0.014, 0.3))]
    return mix(0.72, *run, (hoar(k, 0.24, 0.9, 0.10), 0, -7), (cut("ice/cubes", k, 0.0, 0.34, (0.52, 0.56)[k], lo=110, hi=3200, onset=True, die=0.060), 0.18, 1),
               (cut("ice/crack", k, 0.1, 0.5, 0.62, lo=170, hi=3800, onset=True, die=0.11), 0.18, -1), (weight(0.25, 0.05, 60, 190), 0.18, -4),
               *[(grain(j + 3, 0.8), at, -13 - 20 * (at - 0.3)) for j, at in enumerate((0.31, 0.38, 0.50))])


def frost_on(k):
    """一层霜从脚边爬上来：细碎、发干，越爬越密，轻轻停住。"""
    climb = [(grain(j + 2 * k, vary(1.0, 1.25), 0.008), at, -11 + 10 * at + kit.rng.normal(0, 2)) for j, at in enumerate(beats(0.02, 0.46, 0.060, 0.026, 0.5))]
    return mix(0.62, (hoar(k, 0.56, 0.78, 0.16), 0, 0), (hoar(k + 1, 0.34, 1.0, 0.10), 0.20, -5), *climb)


def frost_bite(k):
    """掉一片冰屑：喀，带一点霜粉。"""
    return mix(0.26, (grain(2 * k + 1, 0.86, 0.018), 0, 0), (cut("ice/crack", k % 2, (0.1, 0.33, 0.55)[k], 0.16, 0.74, lo=320, hi=4200, onset=True, die=0.026), 0, -2), (hoar(k, 0.16, 1.0, 0.004), 0.01, -7), (grain(k, 1.1, 0.007), 0.07, -9))


def burn_on(k):
    """油锅里忽地蹿起一团火，跟着滋滋响。"""
    puff = cut("fire/whoosh", k, 0.02, 0.5, (0.95, 1.06)[k], lo=110, hi=3000, a=0.03, b=0.26)
    return mix(0.74, (puff, 0, 0), (cut("pan/sizzle", k, 0.3, 0.66, 0.86, lo=480, hi=5200, a=0.05, b=0.40), 0.05, -3), *spit(0.10, 0.60, -8, 9))


def spit(a, b, top, fall):
    """油星子炸开，啪啪几下。"""
    return [(cut("pan/sizzle", j % 3, 0.5 + 0.21 * j, 0.05, vary(0.9, 1.3), lo=600, hi=5600, a=0.001, die=0.010), at, top - fall * (at - a) + kit.rng.normal(0, 2.5)) for j, at in enumerate(beats(a, b, 0.05, 0.10, 0.5))]


def burn_bite(k):
    """滋——啪。煎锅上沾了一滴水。"""
    return mix(0.34, (cut("water/sizzle", k, 0.02, 0.32, vary(0.72, 0.84), lo=480, hi=4800, a=0.006, die=0.085), 0, 0), (cut("pan/sizzle", k, 0.6 + 0.3 * k, 0.28, 0.9, lo=500, hi=4600, a=0.01, b=0.16), 0, -4), *spit(0.0, 0.16, -4, 30))


def poison_on(k):
    """一锅放坏的稠汤翻上来：底下一坨挪动，几个大泡。"""
    return mix(0.84, (cut("step/mud", 1 + k, 0, 0.40, 0.58, lo=80, hi=1900, onset=True, die=0.12), 0, -1), (cut("pot/boil", 0, 0.4 + 0.7 * k, 0.78, 0.52, lo=90, hi=1500, a=0.08, b=0.4), 0, -4),
               *bubbles(0.06, 0.66, 0, 7, 0.12, 0.16, 1500))


def blup(k, speed=1.0):
    """一个黏泡鼓起来、破掉。"""
    return mix(0.30, (cut("water/plop", k % 4, 0.02, 0.20, 0.66 * speed, lo=130, hi=1700, a=0.006, die=0.055), 0, 0), (cut("straw/bubbles", k % 4, 0.3 + 0.2 * (k % 3), 0.15, 0.62 * speed, lo=110, hi=1500, a=0.015, b=0.07), 0, -3),
               (cut("step/mud", k % 4, 0, 0.12, 0.85 * speed, lo=150, hi=2200, onset=True, die=0.022), 0.035, -8))


def poison_bite(k):
    """咕嘟：一大一小两个泡。"""
    return mix(0.36, (blup(k, (1.0, 0.90, 1.08)[k]), 0, 0), (blup(k + 2, (1.35, 1.25, 1.45)[k]), (0.115, 0.095, 0.13)[k], -6))


def nausea_on(k):
    """肚子里咕噜噜一长串，往下坠，末了再翻一下。"""
    length = (1.10, 1.22, 1.02)[k]
    roll = warp("drain/gurgle", k % 2, 0.35 + 0.3 * k, length * 0.86, 0.62, 0.40, 1.1, lo=70, hi=1050, wobble=0.16)
    roll = roll * np.interp(np.arange(len(roll)) / len(roll), [0, 0.08, 0.45, 0.6, 0.78, 1], [0, 0.8, 1, 0.45, 0.9, 0])
    lumps = [(cut("straw/bubbles", j % 4, 0.2 + 0.13 * j, 0.13, vary(0.34, 0.46), lo=70, hi=800, a=0.014, b=0.06), at, -4 - 5 * at) for j, at in enumerate(beats(0.05, length - 0.22, 0.085, 0.12, 0.45))]
    return mix(length, (roll, 0, 0), *lumps, (cut("sofa/sit", 0, 0.1, 0.4, 0.55, lo=50, hi=420, a=0.06, b=0.25), 0.02, -9))


# 名字、响度（最响 100 毫秒，分贝）、做法、给试听单看的一句话
PLAN = [
    *[(f"freeze_on_{k + 1}", -16, lambda k=k: freeze_on(k), "冻结 一下子冻实") for k in range(2)],
    *[(f"frost_on_{k + 1}", -21, lambda k=k: frost_on(k), "冻伤 霜爬上来") for k in range(2)],
    *[(f"frost_bite_{k + 1}", -23, lambda k=k: frost_bite(k), "冻伤 掉一片冰屑") for k in range(3)],
    *[(f"burn_on_{k + 1}", -18.5, lambda k=k: burn_on(k), "燃烧 火苗蹿起来") for k in range(2)],
    *[(f"burn_bite_{k + 1}", -22.5, lambda k=k: burn_bite(k), "燃烧 滋啦一下") for k in range(3)],
    *[(f"poison_on_{k + 1}", -19, lambda k=k: poison_on(k), "中毒 稠汤翻上来") for k in range(2)],
    *[(f"poison_bite_{k + 1}", -21.5, lambda k=k: poison_bite(k), "中毒 咕嘟两个泡") for k in range(3)],
    *[(f"nausea_on_{k + 1}", -18, lambda k=k: nausea_on(k), "反胃 肚子咕噜叫") for k in range(3)],
]


def one(name):
    return kin.one(name, PLAN, OUT)


if __name__ == "__main__":
    kin.run(sys.argv[1:], HERE, PLAN, OUT, one)
