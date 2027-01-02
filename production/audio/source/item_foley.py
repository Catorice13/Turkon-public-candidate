"""早市六件道具和首批天赋的音效。离线运行，不是 Godot，环境和 morning_foley.py 一样。

  python item_foley.py            全部重做
  python item_foley.py 名字 …     只做这几条（名字写开头几个字就行）

取声、切段、登记都借 morning_foley.py 和 sushi_foley_r2.py 的。主体是照真实录音学来的实物声，没有正弦音，也不拿音高排旋律。
导出到 ../exports/items/，每条用了哪段录音、谁录的，写在本目录 item_sources.csv。

六件靠材质分：
  春卷    薄脆皮甩在风里，收尾一把酥渣
  锅盔    干饼闷响；碎是掰裂加一地饼渣；攒满是一片片饼从下往上拍拢
  茶叶蛋  蛋壳磕在石头上，里面是实的
  尖牙夹  两排馍牙咬合，带一点油
  三角冠  稠糖浆冷下来，结成脆壳
  双生花  水、薄镜子碎开、低沉的浪

天赋只有五样有声音：
  春      一口风，满把薄花瓣掀开；没有碎裂声，和破盾分得开
  杜      薄青瓷片：轻磕、碎开、一片片扣拢
  休      一口长长的热气，很轻
  财、开  真铜钱的声音，音高不编排

双生花复活那几条跟画面对步数（view/twin/rebirth.gd）：第 2 步倒下，26 步看见水下，62 步手碰水面，67 步开始翻，
102 步花开，139 步落地。改了时间线要来改这里的长度。
"""
import sys
from pathlib import Path

import numpy as np
from scipy import signal

sys.path.insert(0, str(Path(__file__).parent))
import morning_foley as kin  # noqa: E402
import morning_more_foley as more  # noqa: E402
import sushi_foley_r2 as kit  # noqa: E402
from morning_foley import crust, grit, knock, sesame, shell, slab, step, vary  # noqa: E402
from morning_more_foley import bubbles, crackle, sheet  # noqa: E402
from sushi_foley_r2 import TICK, beats, cut, drips, ease, flesh, loud, mix, secs, smear, strand, warp, weight, windup  # noqa: E402

HERE = Path(__file__).resolve()
OUT = HERE.parents[1] / "exports/items"


# --- 五件 ------------------------------------------------------------------

def roll_whip(k):
    """一张薄脆皮甩着绕一圈，转完碎成一把酥渣。"""
    flakes = [(crackle(j, vary(0.95, 1.25), 0.09), at, -7 - 12 * (at - 0.22) + kit.rng.normal(0, 2)) for j, at in enumerate(beats(0.20, 0.62, 0.022, 0.07, 0.4))]
    return mix(0.72, (cut("whoosh/rope", k, 0.02, 0.36, (0.95, 1.05)[k], lo=90, hi=2600, a=0.012, b=0.2), 0, 0), (sheet(k, 1.35, 0.26), 0.0, -2), (sheet(k + 1, 1.5, 0.2), 0.13, -5),
               (crackle(k, 0.85, 0.16), 0, -4), *flakes)


def guard_hit(k):
    """打在护罩上：厚饼闷闷一声，掉几粒芝麻。比敌人的盾轻、脆。"""
    return mix(0.40, (slab(k, vary(1.18, 1.3)), 0, 0), (crust(k, 1.15, 0.13), 0.002, -4), *sesame(0.34, 0.04, -12, 0.03, 0.07))


def guard_break():
    """裂纹先爬一小段，再整个崩开，饼渣落一地。"""
    creep = [(crust(j, vary(1.1, 1.35), 0.07), at, -8 + 40 * at) for j, at in enumerate(beats(0.0, 0.11, 0.032, 0.02, 0.3))]
    layers = [(slab(0, 0.92), 0.10, 1), (weight(0.32, 0.07, 50, 145), 0.10, -2), (cut("tree/fall", 0, 1.78, 0.4, 1.05, lo=150, hi=4200, die=0.10), 0.10, -3),
              (cut("crisp_packet/rustle", 0, 0.6, 0.5, 0.6, lo=300, hi=4800, die=0.14), 0.11, -6)]
    for j in range(5):
        layers.append((crust(j, vary(0.9, 1.2), 0.28), 0.10 + 0.03 * j + vary(0, 0.012), -2 - 2 * j))
    for j, at in enumerate((0.40, 0.47, 0.55, 0.66, 0.80)):
        layers.append((slab(j, vary(1.4, 1.8)), at, -11 - 1.6 * j))
    return mix(1.20, *creep, *layers, *sesame(1.1, 0.24, -10))


def guard_full():
    """饼片从脚到头一圈圈拍拢，越往上越小越紧；最后一片扣上，一口气扫过去。画面第 20 步开始拢，35 步扣上。"""
    layers = []
    for j, (at, speed, gain) in enumerate(((0.07, 1.05, -5), (0.13, 1.12, -6), (0.24, 1.22, -4), (0.31, 1.28, -5), (0.41, 1.4, -3), (0.47, 1.46, -4))):
        layers += [(slab(j, speed * vary(0.98, 1.04)), at, gain), (crust(j, 1.1, 0.09), at + 0.003, gain - 6)]
    layers += [(slab(1, 1.12), 0.60, 1), (cut("book/shut", 0, 0, 0.2, 1.0, lo=110, hi=3000, onset=True, die=0.05), 0.60, -2),
               (cut("whoosh/airy", 0, 0.02, 0.38, 0.8, lo=220, hi=4200, a=0.16, b=0.2), 0.52, -7), (cut("glass/tap", 0, 0, 0.25, 0.62, lo=300, hi=3200, onset=True, die=0.07), 0.64, -13)]
    return mix(1.05, *layers, *sesame(0.98, 0.64, -13))


def egg_primed():
    """茶叶蛋攒好了：壳上轻轻裂一道，冒一口热气。"""
    return mix(0.42, (shell(0, 0.95), 0, 0), (shell(1, 1.1), 0.05, -5), (knock(1, 1.55), 0, -6), (cut("blow/puff", 0, 0.05, 0.3, 0.8, lo=300, hi=3000, a=0.05, b=0.18), 0.06, -10))


def egg_knock(k):
    """小茶叶蛋磕在墙上：硬一声，壳掉一片。"""
    return mix(0.34, (knock(k, vary(1.35, 1.5)), 0, 0), (shell(k, 1.1), 0.002, -2), (shell(k + 1, 1.25), 0.05, -9), (grit(k, 1.4), 0.12, -14))


def crit_bite(k):
    """两排馍牙咬合：先一口风，啪地合上，脆壳里带一点油。"""
    return mix(0.38, (cut("swish/fast", 1 + k % 2, 0, 0.1, 1.1, lo=200, hi=3000, b=0.04), 0, -9), (cut("apple/bite", k, 0, 0.26, vary(0.70, 0.78), lo=130, hi=4600, onset=True, die=0.07), 0.055, 0),
               (cut("book/shut", k % 2, 0, 0.16, 0.95, lo=90, hi=2800, onset=True, die=0.045), 0.055, 0), (crust(k, 1.0, 0.15), 0.057, -4), (flesh(k, 0.10, 0.9), 0.065, -9), *sesame(0.34, 0.11, -15))


def crown_form():
    """糖浆拉丝往上提，冷下来结成一圈脆壳。"""
    set_hard = [(cut("ice/crack", j % 2, 0.1 + 0.07 * j, 0.09, vary(0.95, 1.2), lo=420, hi=5200, onset=True, die=0.03), at, -7 - 2 * j) for j, at in enumerate((0.34, 0.40, 0.44, 0.50, 0.58))]
    return mix(0.80, (smear(1, 0.36, 0.55), 0, -1), (strand(0), 0.06, -3), (strand(2), 0.20, -3), (cut("pan/sizzle", 0, 0.8, 0.4, 0.8, lo=500, hi=4200, a=0.1, b=0.25), 0.04, -13),
               (cut("glass/tap", 0, 0, 0.2, 0.55, lo=220, hi=2600, onset=True, die=0.05), 0.42, -6), *set_hard)


# --- 天赋 ------------------------------------------------------------------

def petal(k, speed=1.0, die=0.045):
    """一片薄花瓣被风掀一下：纸页那样软的一声，没有硬头。"""
    return cut(*(("paper/page", k % 2), ("cloth/rustle", k % 3), ("cards/shuffle", k % 2))[k % 3], 0.05 + 0.06 * (k % 4), 0.16, speed * vary(1.0, 1.35), lo=420, hi=5200, a=0.018, die=die)


def spring_bloom():
    """那一击落进一团花瓣里：先一声软的闷响，接着一口风把满把花瓣掀开，越飘越散。"""
    flakes = [(petal(j), at, -3 - 13 * at + kit.rng.normal(0, 1.8)) for j, at in enumerate(beats(0.05, 1.15, 0.030, 0.13, 0.4))]
    return mix(1.35, (cut("cloth/flag", 0, 0.1, 0.34, 0.8, lo=90, hi=1900, a=0.006, b=0.2), 0, -1), (weight(0.22, 0.05, 60, 170), 0, -6),
               (cut("whoosh/airy", 0, 0.02, 0.55, 0.72, lo=240, hi=4600, a=0.05, b=0.36), 0.02, 0), (cut("blow/puff", 0, 0.04, 0.5, 0.7, lo=260, hi=3200, a=0.05, b=0.35), 0.10, -5), *flakes)


def glaze(k, speed=1.0, die=0.045, hi=6000):
    """薄瓷片轻磕一下，闷一点，不让它“叮”。"""
    sound, seed = (("plate/ceramic", 0), ("cup/set", 0), ("plate/set", 0))[k % 3]
    return cut(sound, seed, 0, 0.24, speed * vary(0.94, 1.08), lo=260, hi=hi, onset=True, die=die)


def glaze_hit(k):
    """打在青瓷罩上：手掌拍瓷盆那样一声，跟着细细一道开片。"""
    return mix(0.36, (glaze(k, 0.82), 0, 0), (weight(0.18, 0.04, 80, 210), 0, -5), (shell(k, 1.25), 0.012, -10), (glaze(k + 1, 1.25, 0.02), 0.035, -12))


def glaze_break():
    """开片爬满，整个罩子散成瓷片落下来。"""
    creeping = [(shell(j, vary(1.2, 1.5)), at, -9 + 40 * at) for j, at in enumerate(beats(0.0, 0.10, 0.030, 0.02, 0.3))]
    falling = [(glaze(j, vary(0.95, 1.4), 0.03), at, -7 - 12 * (at - 0.2) + kit.rng.normal(0, 2)) for j, at in enumerate(beats(0.20, 0.95, 0.045, 0.14, 0.4))]
    return mix(1.15, *creeping, (cut("plate/break", 0, 0, 0.95, 0.94, lo=170, hi=6200, onset=True, die=0.22), 0.09, 0), (weight(0.3, 0.06, 55, 160), 0.09, -4), *falling)


def glaze_full():
    """青瓷片从脚到头一圈圈扣拢，最后一片合上，一口气扫过去。时刻和锅盔护罩那条一样。"""
    layers = [(glaze(j, speed, 0.035, 5200), at, gain) for j, (at, speed, gain) in enumerate(((0.07, 0.80, -7), (0.13, 0.86, -8), (0.24, 0.94, -6), (0.31, 1.0, -7), (0.41, 1.1, -5), (0.47, 1.16, -6)))]
    return mix(1.05, *layers, (glaze(1, 0.86, 0.08), 0.60, 0), (cut("book/shut", 0, 0, 0.2, 1.05, lo=130, hi=2600, onset=True, die=0.05), 0.60, -5),
               (cut("whoosh/airy", 0, 0.02, 0.38, 0.8, lo=220, hi=4200, a=0.16, b=0.2), 0.52, -6))


def rest_warm():
    """坐下来，长长地呼出一口热气。"""
    return mix(1.30, (cut("blow/puff", 0, 0.03, 0.62, 0.52, lo=170, hi=2100, a=0.22, b=0.36), 0, 0), (cut("whoosh/soft", 0, 0, 0.8, 0.45, lo=150, hi=1700, a=0.25, b=0.4), 0.22, -5),
               (cut("cloth/rustle", 0, 0.05, 0.35, 0.8, lo=200, hi=2400, a=0.05, b=0.2), 0.04, -12))


def coin_extra(k):
    """多出来的一枚：拇指一弹，落下来在石头上磕两下。"""
    return mix(0.85, (cut("coin/flip", k % 2, 0, 0.42, vary(0.94, 1.04), lo=500, hi=5800, onset=True, die=0.14), 0, -3),
               (cut("coin/drop", k % 2, 0, 0.46, vary(0.96, 1.08), lo=380, hi=5600, onset=True, die=0.13), 0.30, 0))


def coin_rain():
    """一小把铜钱从头顶洒下来，由密到疏。画面一共 34 步。"""
    layers = [(cut("coins/handful", 0, 0, 0.95, 0.96, lo=300, hi=5800, a=0.02, b=0.3), 0.10, 0), (cut("coins/floor", 0, 0, 0.75, 0.94, lo=280, hi=5600, a=0.004, b=0.25), 0.34, -1)]
    for j, at in enumerate(beats(0.28, 1.35, 0.06, 0.17, 0.4)):
        layers.append((cut("coin/drop", j % 2, 0, 0.22, vary(0.92, 1.18), lo=400, hi=5800, onset=True, die=0.05), at, -6 - 7 * at + kit.rng.normal(0, 1.8)))
    return mix(1.70, *layers)


# --- 双生花：镜面和水 --------------------------------------------------------
# 镜子是一整面薄玻璃：灯泡爆、玻璃碎、薄冰裂的实录，原速或略快，1 千赫以下全收掉。放慢、留中低频就成了瓷碗。

# 碎片各取录音里单独的一小片：(录音, 种子, 第几秒)。
SPLINTERS = (("glass/break", 0, 0.385), ("bulb/burst", 2, 0.064), ("glass/break", 1, 0.272), ("bulb/burst", 1, 0.229), ("glass/break", 0, 0.452), ("bulb/burst", 2, 0.104),
             ("glass/break", 3, 0.345), ("bulb/burst", 0, 0.114), ("glass/break", 2, 0.439), ("glass/break", 0, 0.545), ("bulb/burst", 1, 0.144), ("glass/break", 2, 0.376))


def dull(x, hz, amount=0.7, q=3.0):
    """把录音里最响的那一个音压下去，听到的是碎，不是“叮”。"""
    b, a = signal.iirpeak(hz, q, fs=kit.RATE)
    return x - amount * signal.lfilter(b, a, x)


def shard(k, speed=1.0, die=0.020, hi=9800):
    """一小片薄镜子磕一下，亮，马上就没。"""
    sound, seed, at = SPLINTERS[k % len(SPLINTERS)]
    return cut(sound, seed, at, 0.11, speed * vary(0.96, 1.18), lo=1500, hi=hi, a=0.0008, die=die * vary(0.7, 1.3))


def fissure(k, speed=1.0):
    """裂纹往前爬一格：喀。"""
    return cut("ice/crack", k % 2, (0.02, 0.33, 0.19, 0.41, 0.26, 0.55)[k % 6], 0.06, speed * vary(1.0, 1.3), lo=1100, hi=9000, onset=True, a=0.0006, die=0.011)


def creep(a, b, first, last, top, climb=0.0):
    """裂纹一路爬开。climb 是爬到头比开头响多少。"""
    return [(fissure(j), at, top + climb * (at - a) / (b - a) + kit.rng.normal(0, 1.6)) for j, at in enumerate(beats(a, b, first, last, 0.45))]


def pane(k=0, hi=9800, die=0.16):
    """整面薄镜子裂开的那一下：灯泡那样薄的一声脆响，后面跟着真玻璃碎开。"""
    snap = cut("bulb/burst", (1, 2, 0)[k % 3], 0, 0.3, vary(1.0, 1.05), lo=1000, hi=hi, onset=True, a=0.0005, die=0.05)
    split = cut("glass/break", (0, 2)[k % 2], 0, 0.4, vary(1.0, 1.06), lo=1000, hi=hi, onset=True, a=0.0005, die=0.06)
    fall = dull(cut("glass/break", (1, 3)[k % 2], 0, 0.6, vary(1.06, 1.14), lo=1200, hi=hi, onset=True, a=0.001, die=die), 4400)
    return mix(0.62, (split, 0, 0), (snap, 0.001, -1), (fall, 0.004, -4))


def scatter(a, b, top, fall, first=0.02, last=0.08, speed=1.0, hi=9800):
    """碎片一片片散开，由密到疏，越往后越小越高。"""
    return [(shard(j, speed * (1 + 0.12 * (at - a) / (b - a)), hi=hi), at, top - fall * (at - a) + kit.rng.normal(0, 2.4)) for j, at in enumerate(beats(a, b, first, last, 0.5))]


def expanse(x, tail=1.1, wet=-13):
    """四周很空：几下疏的回声，再慢慢散掉。只给镜子用，水还是贴着人的。"""
    t = secs(tail)
    hall = kit.rng.standard_normal(len(t))
    hall = kit.high(0.55 * kit.low(hall, 7500) * np.exp(-t / (tail * 0.16)) + 0.45 * kit.low(hall, 3800) * np.exp(-t / (tail * 0.27)), 900)
    hall *= np.minimum(t / 0.035, 1)
    for at, gain in ((0.019, 9), (0.031, -8), (0.047, 6), (0.071, -5)):
        hall[kit.n_of(at)] += gain
    wash = signal.fftconvolve(x, hall)[:len(x)]
    return x + wash / loud(wash) * loud(x) * kit.db(wet)


def mirror(dur, *layers, wet=-13, tail=1.1):
    """镜子的各层合成一件，放进同一片空旷里。"""
    x = expanse(mix(dur, *layers), tail, wet)
    return ease(x / loud(x), 0, 0.12)


def deep(k, dur, speed=0.5, a=0.1, b=0.3):
    """隔着水听见的一大团水在动。"""
    return cut(("whoosh/low", "drain/gurgle")[k % 2], k // 2, (0.1, 0.3)[k % 2], dur, speed, lo=45, hi=(520, 780)[k % 2], a=a, b=b)


def rise_drop():
    """最后一点力气没了：身子沉下去，四周的声音像被水没过头顶。"""
    return mix(1.05, (weight(0.45, 0.12, 42, 120), 0.0, 1), (cut("bag/drop", 2, 0, 0.35, 0.62, lo=50, hi=900, onset=True, die=0.11), 0.03, -2), (cut("water/plop", 0, 0.02, 0.7, 0.5, lo=70, hi=1000, a=0.02, b=0.4), 0.10, 0),
               (cut("whoosh/low", 1, 0.1, 0.9, 0.6, lo=45, hi=700, a=0.14, b=0.5), 0.05, -2), *bubbles(0.30, 0.95, -12, 10, 0.10, 0.17, 1000))


def rise_under():
    """水下：很静，低低的水压，几串泡，心还跳着，两下。远处镜子绷着，轻轻裂了两下。"""
    dur = 1.45
    beat = lambda at, gain: [(cut("heart/beat", 0, 0.0, 0.55, 0.82, lo=38, hi=420, onset=True, b=0.2), at, gain)]
    return mix(dur, (deep(1, dur, 0.42, 0.25, 0.6), 0, -5), (deep(0, dur, 0.5, 0.3, 0.6), 0, -4), *beat(0.04, 1), *beat(0.84, 3), *bubbles(0.18, 1.25, -8, 2, 0.16, 0.22, 1300),
               (mirror(0.9, (shard(0, hi=3600), 0, 0), (fissure(1), 0.05, -5), (shard(5, hi=3600), 0.20, -2), wet=-7), 0.30, -16))


def rise_touch():
    """指尖碰到水面：一滴水，镜面被点出一道细纹，一圈一圈往外走。"""
    return mix(0.95, (cut("water/plop", 2, 0.02, 0.35, 0.95, lo=180, hi=3600, a=0.002, b=0.2), 0, 0), (cut("step/puddle", 1, 0, 0.12, 1.0, lo=350, hi=4200, onset=True, die=0.03), 0, -5),
               (mirror(0.95, (shard(1, 1.0, 0.03), 0, 0), (fissure(0), 0.002, -3), *creep(0.05, 0.20, 0.035, 0.05, -9, -4), *[(shard(j + 2), at, -6 - 14 * at) for j, at in enumerate((0.11, 0.17, 0.23, 0.31, 0.37, 0.46, 0.52, 0.64))], wet=-10), 0.0, -4))


def rise_turn():
    """整片水翻过来：低处的水往上卷，越卷越快，在花开前一刻收住。镜面跟着绷紧，末了喀喀地爬出裂纹。"""
    dur = 36 * TICK
    water = windup(mix(dur, (warp("whoosh/low", 1, 0.15, dur, 0.55, 1.5, 1.2, lo=45, hi=1400), 0, 1), (warp("drain/gurgle", 1, 0.4, dur, 0.5, 1.25, 1.2, lo=90, hi=1900, wobble=0.1), 0, -2),
                       (warp("hose/spray", 0, 0.3, dur, 0.45, 0.95, 1.4, lo=300, hi=3800), 0, -9), *bubbles(0.02, dur - 0.06, -6, -9, 0.08, 0.035, 2600)), 1.5, 0.22)
    taut = mirror(dur, *creep(0.14, dur - 0.05, 0.085, 0.020, -9, 9), (shard(1), 0.33, -5), (shard(3), 0.47, -3), (shard(4), dur - 0.06, 0), wet=-14)
    return mix(dur, (water / loud(water), 0, 0), (taut, 0, -8))


def rise_bloom():
    """破水，镜面碎开：干脆一声裂到底，裂纹喀喀爬满，碎片由密到疏散进空旷里；水还是托起来的一大把，底下一口长气。"""
    spout = cut("hose/spray", 0, 0.3, 0.7, 0.7, lo=160, hi=5000, a=0.01, b=0.45) * np.exp(-secs(0.7) / 0.2)
    return mix(1.75, (cut("splash/plunge", 1, 0, 0.6, 0.6, lo=55, hi=4400, onset=True), 0, 1), (weight(0.5, 0.14, 42, 130), 0, 2), (spout, 0.01, -5), (cut("whoosh/heavy", 0, 0.36, 0.5, 0.75, lo=45, hi=1500, a=0.01, b=0.3), 0, -1),
               (cut("blow/puff", 1, 0.08, 0.6, 0.55, lo=140, hi=2400, a=0.08, b=0.35), 0.05, -6),
               (mirror(1.75, (pane(0), 0, 0), *creep(0.03, 0.26, 0.016, 0.034, -5, -5), (pane(1), 0.085, -6), *scatter(0.07, 1.30, -4, 9.5, 0.016, 0.085), wet=-11), 0, 2), *drips(0.35, 1.5, -13, 7, 0.05, 0.13))


def rise_land():
    """脚落在水面上，轻但有分量；水圈推开，剩下的镜片一起碎成光点。"""
    return mix(1.55, (step(0, 0.92), 0, 0), (weight(0.34, 0.08, 46, 135), 0, 1), (cut("step/puddle", 2, 0, 0.5, 0.72, lo=130, hi=4200, onset=True, die=0.14), 0, 0), (cut("splash/plunge", 2, 0, 0.5, 0.8, lo=120, hi=4600, onset=True, die=0.16), 0.004, -4),
               (cut("cloth/flag", 1, 0.12, 0.3, 0.8, lo=110, hi=2200, a=0.03, b=0.15), 0.02, -9),
               (mirror(1.55, (pane(2, die=0.10), 0, 0), *creep(0.02, 0.14, 0.02, 0.035, -6, -5), *scatter(0.05, 1.20, -3, 8, 0.017, 0.09, 1.05)), 0.008, -1), *drips(0.25, 1.3, -14, 8))


def wave(sweet):
    """一道浪推出去。粉的清亮，浪尖全是碎镜片；蓝的低沉，像一大片水贴着地压过去。"""
    if sweet:
        spray = cut("hose/spray", 0, 0.3, 0.9, 0.85, lo=300, hi=6000, a=0.03, b=0.6) * np.exp(-secs(0.9) / 0.32)
        return mix(1.45, (cut("splash/plunge", 0, 0, 0.6, 0.85, lo=110, hi=5200, onset=True), 0, 0), (weight(0.3, 0.07, 55, 160), 0, -2), (spray, 0.0, -3), (cut("whoosh/airy", 0, 0, 0.5, 0.62, lo=120, hi=3600, a=0.02, b=0.3), 0.01, -1),
                   (mirror(1.45, (pane(1, die=0.10), 0, -2), *scatter(0.02, 1.15, -3, 10, 0.016, 0.08, 1.05), wet=-15), 0.0, -2), *drips(0.45, 1.3, -14, 9))
    roll = cut("whoosh/low", 1, 0.2, 1.5, 0.85, lo=42, hi=900, a=0.03, b=0.9)
    spray = cut("hose/spray", 0, 0.2, 1.0, 0.5, lo=120, hi=2600, a=0.05, b=0.7) * np.exp(-secs(1.0) / 0.36)
    return mix(1.9, (cut("splash/plunge", 1, 0, 0.8, 0.5, lo=45, hi=2800, onset=True), 0, 1), (weight(0.6, 0.18, 38, 110), 0, 3), (roll, 0.0, 2), (spray, 0.02, -5), (cut("whoosh/heavy", 0, 0.36, 0.55, 0.62, lo=42, hi=1100, a=0.02, b=0.35), 0, 1),
               (mirror(1.5, (pane(0, 6500), 0, 0), *scatter(0.06, 1.2, -5, 8, 0.035, 0.12, 0.98, 6500), wet=-12), 0.03, -9), *drips(0.6, 1.7, -15, 7, 0.06, 0.16))


def petal_hit(k):
    """浪扫到敌人：一团水拍上去，花瓣崩开。"""
    return mix(0.50, (cut("step/puddle", 1 + k, 0, 0.26, 0.8, lo=140, hi=4200, onset=True, die=0.07), 0, 0), (cut("punch/body", 1 + k % 3, 0, 0.2, 0.9, lo=60, hi=1700, onset=True, die=0.05), 0, -1),
               (mirror(0.45, (pane(k, die=0.05), 0, 0), *scatter(0.025, 0.36, -4, 20, 0.018, 0.06), wet=-16, tail=0.5), 0.003, -3))


def lily_open(k):
    """水面上一朵花打开：冒一个小泡，花瓣轻轻碰一下。"""
    return mix(0.34, (cut("water/plop", k, 0.02, 0.2, vary(1.2, 1.5), lo=260, hi=3600, a=0.004, b=0.1), 0, -1), (mirror(0.30, (shard(3 * k + 1, 1.0, 0.026), 0, 0), (shard(3 * k + 2), 0.022, -6), (shard(3 * k), 0.055, -5), wet=-13, tail=0.5), 0.025, -1))


# 名字、响度（最响 100 毫秒，分贝）、做法、给试听单看的一句话
PLAN = [
    *[(f"roll_whip_{k + 1}", -16.5, lambda k=k: roll_whip(k), "春卷 皮甩一圈，碎成酥渣") for k in range(2)],
    *[(f"guard_hit_{k + 1}", -17, lambda k=k: guard_hit(k), "护罩 挨一下") for k in range(3)],
    ("guard_break", -14, guard_break, "护罩 碎掉"),
    ("guard_full", -17, guard_full, "护罩 攒满，饼片拼拢"),
    ("egg_primed", -21, egg_primed, "茶叶蛋 攒好了"),
    *[(f"egg_knock_{k + 1}", -18, lambda k=k: egg_knock(k), "茶叶蛋 磕在墙上") for k in range(3)],
    *[(f"crit_bite_{k + 1}", -15.5, lambda k=k: crit_bite(k), "尖牙夹 暴击，咬合") for k in range(3)],
    ("crown_form", -19, crown_form, "三角冠 糖浆结成冠"),
    ("rise_drop", -14.5, rise_drop, "双生花 倒下，声音没进水里"),
    ("rise_under", -16, rise_under, "双生花 水下，两下心跳"),
    ("rise_touch", -16.5, rise_touch, "双生花 手碰水面"),
    ("rise_turn", -14.5, rise_turn, "双生花 整片水翻过来"),
    ("rise_bloom", -12.5, rise_bloom, "双生花 破水，花绽开"),
    ("rise_land", -13.5, rise_land, "双生花 落在水面上"),
    ("wave_sweet", -13, lambda: wave(True), "双生花 粉浪，清亮"),
    ("wave_salty", -12.5, lambda: wave(False), "双生花 蓝浪，低沉"),
    *[(f"petal_hit_{k + 1}", -16, lambda k=k: petal_hit(k), "双生花 浪扫到敌人，花瓣崩开") for k in range(3)],
    *[(f"lily_open_{k + 1}", -24, lambda k=k: lily_open(k), "双生花 水面上开一朵花") for k in range(3)],
    ("spring_bloom", -15, spring_bloom, "天赋春 护盾化成花瓣，接住那一击"),
    *[(f"glaze_hit_{k + 1}", -18, lambda k=k: glaze_hit(k), "天赋杜 青瓷护罩挨一下") for k in range(3)],
    ("glaze_break", -15, glaze_break, "天赋杜 青瓷护罩碎掉"),
    ("glaze_full", -18, glaze_full, "天赋杜 攒满，瓷片扣拢"),
    ("rest_warm", -25, rest_warm, "天赋休 开始回血，呼出一口热气"),
    *[(f"coin_extra_{k + 1}", -19, lambda k=k: coin_extra(k), "天赋财 多跳出来一枚") for k in range(2)],
    ("coin_rain", -18, coin_rain, "天赋开 洒下来一把"),
]


def one(name):
    return kin.one(name, PLAN, OUT)


if __name__ == "__main__":
    kin.run(sys.argv[1:], HERE, PLAN, OUT, one)
