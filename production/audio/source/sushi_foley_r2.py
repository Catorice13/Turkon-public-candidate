"""泗寿司首领房的全部音效（第二轮，正在用的就是这一份）。用 Earshot 那套环境离线运行，不是 Godot。

  python sushi_foley_r2.py            全部重做
  python sushi_foley_r2.py 名字 …     只做这几条（名字写开头几个字就行）

和第一版 sushi_foley.py 的差别：声音主体全是录音学来的实物声，没有一处用正弦音。
脚本自己加的只有两样，都由噪声激发：
  weight  低频的重量（45～150 Hz 的噪声，不是一个往下滑的低音）
  hollow  空腔、硬壳的共振着色（跟着实物声的起伏走，几条共振彼此不成比例、每次略微跑偏）
导出到 ../exports/sushi/，同时更新两份音频清单。每条用了哪段录音、谁录的，写在本目录 sushi_sources.csv。
房间的回声由游戏总线统一加，这里不另铺。
抬手的声音（_wind）长度必须等于出手步数，写在各自的 步数 * TICK 里。战斗时上面压着失真吉他和双踩，
抬手都留了一层细响（edge），在吉他比较空的地方露头。四只各占一段，别挪到一起，不然分不清是谁：
芒果的水星子 4～11 千赫，鱼籽的脆膜 3～9 千赫的短点，鳗鱼的酱丝和浪沫 1.5～4.5 千赫，牛油果的木屑 2～7 千赫；开场的声音切掉低频（PLAN 最后一列），把重击让给鼓。

四只靠材质和动作分：
  芒果    湿果肉一片片甩开：布一样的扑打、湿掌一样的拍击
  鱼籽    一把有弹性的颗粒在手里滚，薄膜啪地弹开
  鳗鱼    稠酱被拉开、抹出去，底下是一股浪
  牛油果  厚果泥闷着，里面一颗硬木核磕来磕去
"""
import csv
import json
import sys
import tempfile
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import earshot
import numpy as np
import soundfile as sf
from earshot.make import make
from scipy import signal
from scipy.ndimage import uniform_filter1d

sys.path.insert(0, str(Path(__file__).parent))
from room_foley import RENDERER, update_manifest  # noqa: E402

RATE = 48000
TICK = 1 / 60
HERE = Path(__file__).resolve()
ROOT = HERE.parents[3]
OUT = HERE.parents[1] / "exports/sushi"
CATALOG = {row["id"]: row for row in json.loads((Path(earshot.__file__).parent / "data/resyn/index.json").read_text(encoding="utf-8"))}
_cache = {}
used = {}
rng = np.random.default_rng(0)


# --- 取声 -----------------------------------------------------------------

def raw(sound, seed=0):
    """一段实物声，原速原长。"""
    key = (sound, seed)
    if key not in _cache:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "a.wav"
            result = make(sound=sound, out=str(path), seed=seed, mono=True, sr=RATE, bits=24, space=0)
            assert result["sound"] == sound
            x, sr = sf.read(path)
        assert sr == RATE and x.ndim == 1
        member = (result.get("takes") or [{}])[0].get("member")
        _cache[key] = (x, (member or {}).get("n"))
    x, n = _cache[key]
    used[key] = n
    return x


def n_of(dur):
    return round(dur * RATE)


def secs(dur):
    return np.arange(n_of(dur)) / RATE


def low(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, fs=RATE, output="sos"), x)


def high(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, fs=RATE, btype="high", output="sos"), x)


def band(x, a, b, order=2):
    return signal.sosfilt(signal.butter(order, (a, b), fs=RATE, btype="bandpass", output="sos"), x)


def loud(x, ms=50):
    return np.sqrt(np.maximum(uniform_filter1d(x * x, n_of(ms / 1000), mode="constant"), 0).max()) + 1e-9


def env(x, ms=8):
    return np.sqrt(np.maximum(uniform_filter1d(x * x, n_of(ms / 1000), mode="constant"), 0))


def ease(x, a=0.002, b=0.03):
    """头尾收圆。尾巴按平方落，不留切口。"""
    x = x.copy()
    a, b = min(n_of(a), len(x)), min(n_of(b), len(x))
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def round_off(x, top):
    return top * np.tanh(x / top)


def cut(sound, seed=0, at=0.0, dur=None, speed=1.0, lo=None, hi=None, a=0.002, b=None, onset=False, back=False, die=None):
    """切一段：从 at 秒起、按 speed 放（慢放变沉），放出来长 dur 秒。
    onset 从起音处算 at；back 倒着放；die 从头按这个时间常数衰减，尾巴自己散掉。"""
    x = raw(sound, seed)
    if onset:
        e = env(x, 3)
        at += max(np.argmax(e > e.max() * 0.12) / RATE - 0.004, 0)
    x = x[n_of(at):]
    if dur:
        x = x[:n_of(dur * speed) + 2]
    if speed != 1.0:
        x = signal.resample_poly(x, 1000, round(1000 * speed))
    if dur:
        x = x[:n_of(dur)]
    if back:
        x = x[::-1]
    if lo:
        x = high(x, lo)
    if hi:
        x = low(x, hi, 3)
    if die:
        x = x * np.exp(-np.arange(len(x)) / RATE / die)
    x = ease(x, a, b if b is not None else min(0.10, len(x) / RATE * 0.35))
    # 尖刺圆一圆，不然小颗粒混进来全是“嗒”。
    return round_off(x / loud(x), 3.4)


def warp(sound, seed, at, dur, v0, v1, curve=1.0, lo=None, hi=None, wobble=0.0):
    """连续变速地读一段：带子提速、绳子越甩越快都用它。wobble 让速度不匀。"""
    x = raw(sound, seed)
    p = secs(dur) / dur
    v = v0 * (v1 / v0) ** (p ** curve)
    if wobble:
        drift = low(rng.standard_normal(len(p) + RATE), 7)[RATE:]
        v = v * (1 + wobble * drift / np.abs(drift).max())
    pos = n_of(at) + np.cumsum(v)
    assert pos[-1] < len(x), (sound, seed, pos[-1] / RATE, len(x) / RATE)
    y = np.interp(pos, np.arange(len(x)), x)
    if lo:
        y = high(y, lo)
    if hi:
        y = low(y, hi, 3)
    return y / loud(y)


# --- 噪声激发的辅助 --------------------------------------------------------

def weight(dur, tau, a=48, b=150, head=0.004):
    """低频重量：一小团低频噪声顶一下就散。"""
    t = secs(dur)
    x = band(rng.standard_normal(len(t) + RATE), a, b)[RATE:]
    return ease(x / loud(x) * np.minimum(t / head, 1) * np.exp(-t / tau), 0, 0.03)


def hollow(x, modes, q=6.0, tail=0.0, drift=0.02):
    """空腔着色：拿实物声的起伏去推一团噪声，再过几条宽共振。q 不高，听到的是材质不是音。"""
    n = n_of(tail)
    x = np.pad(x, (0, n))
    push = 0.55 * x / loud(x) + 0.7 * env(x, 6) / loud(x) * rng.standard_normal(len(x))
    y = np.zeros(len(x))
    for hz, gain in modes:
        b, a = signal.iirpeak(hz * (1 + drift * rng.uniform(-1, 1)), q * rng.uniform(0.85, 1.15), fs=RATE)
        z = signal.lfilter(b, a, push)
        y += gain * z / loud(z)
    return ease(y / loud(y), 0.001, max(tail * 0.6, 0.02))


# --- 拼 -------------------------------------------------------------------

def db(v):
    return 10 ** (v / 20)


def mix(dur, *layers):
    """每层 (声音, 第几秒, 分贝)。各层先统一到同样响，分贝就是真实的主次。"""
    y = np.zeros(n_of(dur))
    for x, at, gain in layers:
        i = n_of(at)
        n = min(len(x), len(y) - i)
        if n > 0:
            y[i:i + n] += db(gain) * x[:n]
    return y


def around(dur, *layers):
    """和 mix 一样，只是首尾相接绕成一圈，给循环用。"""
    y = np.zeros(n_of(dur))
    for x, at, gain in layers:
        idx = (n_of(at) + np.arange(len(x))) % len(y)
        np.add.at(y, idx, db(gain) * x)
    return y


def edge(sound, seed, dur, speed=1.0, at=0.0, lo=2800, hi=9000, die=0.03, onset=True):
    """同一种材质最上面那层细响：水星子、薄膜、木屑。只取高处，很短，给提示在吉他上面露个头。"""
    return round_off(cut(sound, seed, at, dur, speed, lo=lo, hi=hi, onset=onset, die=die), 2.2)


def far(x, tail=0.5, dull=2200):
    """隔着店传过来的：大半是屋子。"""
    return ring_room(np.pad(x, (0, n_of(tail))), 0.20, dull) + 0.25 * np.pad(x, (0, n_of(tail)))


def beats(start, end, first, last, jitter=0.18):
    """越来越密（或越来越疏）的一串时刻，间隔不匀。"""
    out, at = [], start
    while at < end:
        out.append(at)
        p = (at - start) / (end - start)
        at += first * (last / first) ** p * (1 + jitter * rng.uniform(-1, 1))
    return out


def windup(x, power=1.4, floor=0.16, shut=0.045):
    """抬手：越近越紧，出手前收住。"""
    p = np.arange(len(x)) / len(x)
    y = x * (floor + (1 - floor) * p ** power)
    n = n_of(shut)
    y[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 1.5
    return y


# --- 铃 -------------------------------------------------------------------

def dominant(x):
    x = x[n_of(0.03):n_of(0.9)]
    s = np.abs(np.fft.rfft(x * np.hanning(len(x)), 1 << 19))
    f = np.fft.rfftfreq(1 << 19, 1 / RATE)
    ok = (f > 900) & (f < 4000)
    return f[ok][s[ok].argmax()]


def serve_bell(lead, shake, hush, dur):
    """手摇上餐铃。lead 秒由轻摇到重，到点重重一下（对着亮相那一步），再连着摇 shake 秒；
    手停下来时掌心捂住铃身，余音在 hush 秒里退下去，不盖后面的跃下。"""
    # 同一只铃，几次不同的敲法。各录音主音对到同一处，听着才是一只铃；敲的位置不同，泛音多少各异。
    pitch = 1190.0
    rings = []
    for seed in (0, 1, 2, 3):
        x = raw("bell/desk", seed)
        speed = pitch / dominant(x)
        rings.append(cut("bell/desk", seed, 0, 2.6, speed, lo=300, hi=9000, onset=True, b=0.9))
    # 铃身不止一个音：借铜盖和店门铃的余音，补上几条不成比例的泛音。
    shell = [cut("pot_lid/set", 0, 0, 1.1, 0.43, lo=200, hi=6000, onset=True, die=0.40, b=0.5),
             cut("pot_lid/set", 1, 0, 1.1, 0.455, lo=200, hi=6000, onset=True, die=0.34, b=0.5),
             cut("bell/shop", 0, 0, 1.6, 0.50, lo=300, hi=5500, die=0.45, b=0.7)]
    metal = [cut("pot_lid/set", 0, 0, 0.30, 0.62, hi=7000, onset=True, die=0.07),
             cut("lock/latch", 0, 0, 0.10, 0.8, lo=300, hi=6500, onset=True, die=0.03),
             cut("belt/buckle", 0, 0, 0.16, 0.7, hi=7500, onset=True, die=0.05),
             cut("pot/clang", 2, 0, 0.35, 0.9, lo=350, hi=5500, onset=True, die=0.08)]
    grip = [cut("knock/hollow", 0, 0, 0.10, 0.75, hi=1800, onset=True), cut("tap/fingertip", 1, 0, 0.10, 0.8, hi=2200, onset=True)]
    strikes, at, side = [], 0.0, 0
    end = lead + shake
    if lead:
        # 起手摇起来，越来越有劲。
        for at in beats(0.0, lead - 0.07, 0.115, 0.085):
            strikes.append((at, -15 + 11 * at / lead + rng.normal(0, 1.2)))
    at = lead
    while at < end:
        p = (at - lead) / shake
        # 一边重一边轻，头一下最重，快停时手松下来。
        gap = 0.092 + 0.035 * p
        push = (0 if side % 2 == 0 else -4.0) + (rng.normal(0, 1.5) if side else 2.0) - 6 * max(p - 0.6, 0) / 0.4
        strikes.append((at, push))
        if rng.random() < 0.3:
            # 铃舌弹回来又蹭了一下。
            strikes.append((at + rng.uniform(0.021, 0.036), push - rng.uniform(8, 13)))
        at += gap * (1 + rng.uniform(-0.16, 0.16)) * (1.10 if side % 2 == 0 else 0.90)
        side += 1
    y = np.zeros(n_of(dur))
    grit = np.zeros(n_of(dur))
    for k, (at, push) in enumerate(strikes):
        i = n_of(at)
        hard = np.clip(1 + push / 14, 0.15, 1)
        a, b = rng.choice(4, 2, replace=False)
        n = min(len(rings[a]), len(rings[b]))
        ring = rings[a][:n] + rng.uniform(0.2, 0.6) * rings[b][:n]
        for x, g in ((shell[k % 2], -4), (shell[2], -9)):
            m = min(len(x), n)
            ring[:m] += db(g + rng.normal(0, 1.5)) * x[:m]
        # 敲得轻，高的泛音就少。
        ring = low(ring, 2000 + 4500 * hard, 1)
        n = min(len(ring), len(y) - i)
        # 上一下的余音被铃舌碰哑一点，不会越堆越响。
        y[i:] *= 1 - 0.30 * hard
        y[i:i + n] += db(push) * ring[:n]
        for x, g in ((metal[k % 4], -3), (metal[rng.integers(4)], -8), (grip[k % 2], -7)):
            j = i + n_of(rng.uniform(0, 0.003))
            n = min(len(x), len(grit) - j)
            grit[j:j + n] += db(push + g + rng.normal(0, 1.5)) * x[:n]
    # 铃在手里来回晃：离耳朵忽近忽远，响度和音高都轻轻摆，两瓣铃身差一点点，余音里有慢拍。
    t = np.arange(len(y)) / RATE
    swing = low(rng.standard_normal(len(y) + RATE), 6)[RATE:]
    swing /= np.abs(swing).max()
    hand = np.interp(t, [0, end, end + 0.25], [1, 0.8, 0.0])
    move = np.sin(2 * np.pi * np.cumsum(np.full(len(t), 5.1)) / RATE + 1.3 * swing)
    pos = np.arange(len(y)) + 15 * hand * move + 4 * swing
    y = np.interp(pos, np.arange(len(y)), y) * (1 + 0.16 * hand * move)
    twin = np.interp(np.arange(len(y)) * 1.0021, np.arange(len(y)), y)
    y = y + 0.42 * twin
    # 高处那条泛音原录音里太冒尖，按下去一些。
    y -= 0.55 * signal.sosfiltfilt(signal.butter(1, (2750, 3800), fs=RATE, btype="bandpass", output="sos"), y)
    y /= loud(y, 100)
    grit /= loud(grit, 100)
    # 衣袖跟着每一摇窸窣一下。
    sleeve = np.zeros(len(y))
    for at in beats(0.0, end, 0.17, 0.20):
        x = cut("cloth/rustle", int(rng.integers(1, 3)), rng.uniform(0, 0.1), 0.24, rng.uniform(0.85, 1.15), lo=140, hi=4200, a=0.05, b=0.12)
        i = n_of(at)
        sleeve[i:i + len(x)] += x * db(rng.uniform(-5, 0))
    body = hollow(grit, ((310, 1.0), (540, 0.8), (905, 0.6)), 4, drift=0.03)
    out = y + db(-7) * grit + db(-15) * sleeve / loud(sleeve, 100) + db(-12) * body[:len(y)]
    out *= np.exp(-np.maximum(t - end - 0.03, 0) / hush)
    return ease(out, 0.002, min(0.5, dur - end))


def bell_lead():
    """起手那几下轻的，单独一条，主铃接在它后面。"""
    return serve_bell(20 * TICK, 0.03, 0.10, 0.9) * np.interp(secs(0.9), (0, 20 * TICK - 0.012, 20 * TICK), (1, 1, 0.0))


# --- 餐罩（亚克力）---------------------------------------------------------

SHELL = ((395, 1.0), (668, 0.8), (1120, 0.55), (1790, 0.3))


def dome_open():
    """罩口先蹭一下盘沿，带起一口气，罩腔打开。"""
    dur = 0.85
    scrape = warp("window/open", 1, 0.6, 0.26, 0.8, 1.4, lo=250, hi=5200, wobble=0.12) * np.hanning(n_of(0.26))
    pop = cut("microwave/open", 0, 0, 0.35, 0.92, lo=130, hi=4800, onset=True, die=0.11)
    air = cut("whoosh/airy", 1, 0, 0.42, 0.85, lo=160, hi=4200, a=0.03, b=0.2)
    breath = cut("whoosh/low", 3, 0.05, 0.6, 1.15, lo=120, hi=3200, a=0.03, b=0.35)
    rim = cut("plate/set", 1, 0, 0.28, 0.86, hi=4200, onset=True, die=0.09)
    shell = hollow(mix(0.45, (scrape, 0, -5), (pop, 0.05, 0)), SHELL, 5, tail=0.12)
    return mix(dur, (scrape, 0.0, -7), (pop, 0.045, -1), (rim, 0.05, -11), (shell, 0.0, -4), (air, 0.07, -3), (breath, 0.09, -5),
               (cut("tap/fingertip", 1, 0, 0.12, 0.9, hi=2500, onset=True), 0.045, -8))


def dome_hit(k):
    """敲在厚亚克力罩子上：闷、空、不碎，罩口在盘上轻轻抖两下。"""
    # 真人用指节敲玻璃门的录音，一串里取单独一下。
    x = raw("glass/knock", k)
    e = env(x, 4)
    peaks, _ = signal.find_peaks(e, height=e.max() * 0.4, distance=n_of(0.13))
    at = max(peaks[1 + k] / RATE - 0.009, 0)
    knock = cut("glass/knock", k, at, 0.19, 0.88 + 0.05 * k, lo=90, hi=4600, die=0.09)
    lid = cut("bin/lid", 1 + k, 0, 0.30, 1.22 - 0.06 * k, lo=110, hi=3600, onset=True, die=0.10)
    hit = cut("knock/table", 1 + 2 * k, 0, 0.14, 0.72, hi=2600, onset=True, die=0.05)
    shell = hollow(knock, SHELL, 7, tail=0.16)
    rattle = cut("plate/set", 1, 0.01, 0.22, 1.0 + 0.07 * k, lo=300, hi=3800, onset=True, die=0.08)
    chatter = cut("cutlery/plate", 1, 0.05, 0.2, 0.8, lo=300, hi=3200, die=0.06)
    return mix(0.52, (knock, 0, 0), (lid, 0, -5), (hit, 0, -4), (shell, 0.001, -5), (weight(0.16, 0.035, 70, 190), 0, -8),
               (rattle, 0.052, -15), (chatter, 0.10 + 0.02 * k, -20))


def dome_shut():
    """罩子扣回来：底下的气先被压出去，罩口磕在盘沿上，弹一下坐稳。"""
    press = cut("whoosh/airy", 2, 0, 0.14, 0.8, lo=200, hi=3200, a=0.05, b=0.05)
    lid = cut("bin/lid", 1, 0, 0.34, 1.05, lo=90, hi=3600, onset=True, die=0.11)
    knock = cut("glass/knock", 1, 0, 0.16, 0.80, lo=90, hi=3800, onset=True, die=0.07)
    rim = cut("plate/set", 1, 0, 0.24, 0.92, lo=250, hi=4200, onset=True, die=0.08)
    shell = hollow(mix(0.3, (lid, 0, 0), (knock, 0, -3)), SHELL, 6, tail=0.15)
    return mix(0.62, (press, 0, -9), (lid, 0.02, -1), (knock, 0.02, -2), (rim, 0.022, -6), (shell, 0.02, -4),
               (cut("land/wood", 0, 0, 0.14, 0.8, hi=900, onset=True, die=0.05), 0.02, -4),
               (cut("plate/set", 1, 0, 0.16, 1.08, lo=300, hi=3800, onset=True, die=0.05), 0.095, -12),
               (cut("plate/set", 1, 0, 0.16, 1.02, lo=300, hi=3400, onset=True, die=0.05), 0.15, -18))


# --- 芒果 -----------------------------------------------------------------

def flesh(k, dur=0.13, speed=1.0):
    """湿果肉拍一下。水洼里的一脚切出最前面那点，压掉水花的尖。"""
    s = ("step/puddle", "step/mud", "step/puddle", "egg/crack")[k % 4]
    seed = (1, 1, 3, 0)[k % 4]
    return cut(s, seed, 0, dur, speed * (0.82, 0.95, 0.74, 0.7)[k % 4], lo=170, hi=4300, onset=True, die=dur * 0.42)


def drops(k, speed=1.0):
    """甩出来的汁水星子。"""
    return edge("step/puddle", k % 4, 0.10, speed * rng.uniform(1.0, 1.3), lo=4000, hi=11000, die=0.035)


def mango_wind(ticks=42, first=0.165, last=0.072, deep=1.0):
    """手里几片湿果肉越甩越快：每一圈扑一下、拍一下，不是一个声音往上升。"""
    dur = ticks * TICK
    layers = []
    for k, at in enumerate(beats(0.015, dur - 0.10, first, last, 0.12)):
        p = at / dur
        sweep = cut("cloth/flag", k % 3, 0.12 + 0.13 * (k % 4 if k % 3 < 2 else 0), 0.19, deep * (0.80 + 0.40 * p), lo=95, hi=1500, a=0.045, b=0.08)
        air = cut("whoosh/airy", (3, 1, 2)[k % 3], 0, 0.15, 1.0 + 0.4 * p, lo=3000, hi=11000, a=0.04, b=0.07)
        layers += [(sweep, at, -2 + rng.normal(0, 1.2)), (air, at + 0.01, -5 + rng.normal(0, 1)), (flesh(k, 0.10, 0.9 + 0.2 * p), at + 0.055, -4 + rng.normal(0, 1.5)),
                   (cut("apple/drop", 0, 0, 0.12, 0.8 + 0.15 * p, lo=80, hi=700, onset=True, die=0.05), at + 0.055, -4),
                   (drops(k), at + 0.05, -3 + rng.normal(0, 1))]
    layers.append((warp("step/mud", 2, 0.06, 0.5, 0.75, 1.1, lo=300, hi=3000), 0.1, -13))
    return windup(mix(dur, *layers), 1.3, 0.20)


def mango_slices(k):
    """甩出去：手腕一抖，湿片离手啪地一声，几片散着扑远。"""
    return mix(0.62,
               (cut("whip/swish", 0, 0, 0.26, 0.80 + 0.06 * k, lo=130, hi=5200, onset=True, die=0.12), 0, -1),
               (cut("whoosh/airy", 3, 0, 0.34, 0.80 - 0.05 * k, lo=120, hi=5000, onset=True), 0, -3),
               (flesh(2 * k, 0.16, 1.0), 0.012, -1), (flesh(1 + 2 * k, 0.14, 0.9), 0.036, -6),
               (cut("punch/body", 5, 0, 0.14, 1.05, lo=70, hi=900, onset=True, die=0.05), 0.004, -6),
               (cut("cloth/flag", 2 - k, 0.12, 0.44, 1.25, lo=180, hi=3600, a=0.03, b=0.3, die=0.16), 0.08, -8))


def mango_row_wind():
    """转台上要甩一整排：幅度更大更沉，快出手时一叠果肉在手里啪啦啦捻开。"""
    dur = 46 * TICK
    layers = [(flesh(k, 0.08, 1.15), at, -9 + 12 * (at - 0.38)) for k, at in enumerate(beats(0.38, dur - 0.07, 0.046, 0.030, 0.25))]
    return mix(dur, (mango_wind(46, 0.19, 0.085, 0.82), 0, 0), (windup(mix(dur, *layers)), 0, 0))


def mango_row():
    """一整排脱手：一把抡开，一片接一片啪啪离手，呼地扫过去。"""
    layers = [(cut("whip/swish", 0, 0, 0.34, 0.62, lo=100, hi=5200, onset=True, die=0.15), 0, -1),
              (cut("cloth/flag", 1, 0.14, 0.62, 0.95, lo=110, hi=4200, a=0.02, b=0.4, die=0.28), 0.02, -3),
              (cut("whoosh/low", 3, 0.10, 0.6, 1.0, lo=90, hi=3600, a=0.02, b=0.35), 0, -4),
              (cut("punch/body", 5, 0, 0.16, 0.9, lo=60, hi=900, onset=True, die=0.06), 0.004, -5)]
    for k, at in enumerate(beats(0.006, 0.27, 0.030, 0.045, 0.3)):
        layers += [(flesh(k, 0.14, 1.05), at, -2 - 18 * at + rng.normal(0, 1)), (drops(k), at + 0.01, -11 - 14 * at)]
    return mix(0.8, *layers)


def mango_turn():
    """飞到头打个旋：湿片子扑棱两三下，掉头回来。"""
    dur = 0.42
    layers = []
    for k, at in enumerate(beats(0.01, 0.30, 0.078, 0.060, 0.15)):
        layers += [(cut("cloth/flag", k % 2, 0.20, 0.13, 1.35, lo=160, hi=5200, a=0.04, b=0.06), at, -1),
                   (cut("whoosh/airy", 3, 0, 0.12, 1.2, lo=250, hi=7000, a=0.03, b=0.05), at + 0.01, -5), (drops(k), at + 0.04, -10)]
    return ease(mix(dur, *layers) * np.sin(np.pi * np.minimum(secs(dur) / dur + 0.12, 1)) ** 0.8, 0.005, 0.1)


def mango_catch():
    """湿片子拍回掌心里，攥住。"""
    return mix(0.28, (flesh(1, 0.17, 0.92), 0, 0), (flesh(2, 0.12, 1.0), 0.012, -5), (cut("punch/body", 5, 0, 0.12, 1.2, lo=90, hi=1100, onset=True, die=0.04), 0, -4),
               (cut("leather/grab", 1, 0, 0.16, 1.1, lo=200, hi=3800, a=0.03), 0.05, -12), (drops(1), 0.006, -8))


def mango_guard_wind():
    """把汁水和果肉甩成一圈兜起来：大幅的呼呼声一圈圈收紧，汁水一直在转。"""
    dur = 62 * TICK
    juice = warp("drink/pour", 1, 0.6, dur, 0.65, 1.25, lo=320, hi=9000, wobble=0.15)
    layers = [(juice, 0, -8)]
    for k, at in enumerate(beats(0.0, dur - 0.16, 0.235, 0.105, 0.10)):
        p = at / dur
        layers += [(cut("whoosh/rope", 0, 0.02, 0.28, 0.75 + 0.3 * p, lo=90, hi=2600, a=0.08, b=0.12), at, -5),
                   (cut("cloth/flag", k % 2, 0.14, 0.26, 0.72 + 0.35 * p, lo=90, hi=1800, a=0.07, b=0.12), at + 0.01, -1 + rng.normal(0, 1)),
                   (flesh(k, 0.13, 0.85 + 0.15 * p), at + 0.10, -5 + rng.normal(0, 1.3)), (drops(k), at + 0.10, -5)]
    return windup(mix(dur, *layers), 1.2, 0.24)


def mango_guard():
    """一大张湿果肉啪地抖开绷住，汁水甩出去，再慢慢往下滴。"""
    layers = [(cut("cloth/flag", 0, 0.30, 0.55, 0.66, lo=80, hi=4600, a=0.004, b=0.35, die=0.17), 0, 1),
              (cut("punch/body", 3, 0, 0.20, 0.72, lo=120, hi=4200, onset=True, die=0.06), 0.002, -3),
              (cut("punch/body", 2, 0, 0.26, 0.9, lo=50, hi=800, onset=True, die=0.08), 0, -3),
              (cut("whoosh/low", 3, 0.12, 0.7, 0.9, lo=90, hi=3000, a=0.01, b=0.45), 0, -4),
              (cut("splash/plunge", 0, 0, 0.5, 0.85, lo=350, hi=5200, onset=True, die=0.12), 0.01, -8),
              (flesh(1, 0.2, 0.8), 0.02, -2), (flesh(2, 0.18, 0.9), 0.07, -6)]
    for k, at in enumerate((0.33, 0.47, 0.58, 0.76, 0.93)):
        layers.append((cut("step/puddle", k % 4, 0, 0.09, 1.2, lo=500, hi=4200, onset=True, die=0.02), at, -15 - 5 * at))
    return mix(1.1, *layers)


def mango_encore_wind():
    """安可：湿果肉当手掌，啪、啪、啪地拍，越拍越齐越急，远处有人跟着起哄。"""
    dur = 56 * TICK
    crowd = cut("crowd/cheer", 0, 0.6, dur, 1.0, lo=350, hi=4200, a=0.25, b=0.05)
    layers = [(crowd, 0, -12)]
    for k, at in enumerate(beats(0.0, dur - 0.09, 0.205, 0.092, 0.05)):
        layers += [(flesh(1 + k % 2, 0.14, 0.95), at, -1), (cut("punch/body", 3, 0, 0.10, 1.05 + 0.05 * (k % 3), lo=500, hi=7500, onset=True, die=0.028), at + 0.001, -5),
                   (cut("apple/drop", 0, 0, 0.12, 0.8, lo=70, hi=700, onset=True, die=0.05), at, -5), (drops(k), at + 0.003, -4),
                   (cut("cloth/flag", k % 2, 0.14, 0.15, 0.95, lo=120, hi=4200, a=0.06, b=0.06), at + 0.04, -8)]
    return windup(mix(dur, *layers), 1.0, 0.30)


def mango_beat(k):
    """安可的一拍：跺下去，一圈湿片子同时拍开，旁边的人跟着拍手。"""
    clap = cut("applause/audience", 1 + k, 0.5, 0.42, 1.1, lo=450, hi=5200, a=0.004, b=0.25, die=0.10)
    layers = [(cut("ball/kick", 1, 0, 0.24, 0.9, lo=60, hi=1200, onset=True, die=0.07), 0, 0), (cut("punch/body", 3, 0, 0.16, 0.85 + 0.08 * k, lo=200, hi=5600, onset=True, die=0.05), 0, -2),
              (cut("cloth/flag", k, 0.28, 0.34, 0.9, lo=110, hi=4200, a=0.004, b=0.2, die=0.10), 0, -3), (clap, 0.012, -11)]
    for i, at in enumerate((0.0, 0.012, 0.027, 0.045)):
        layers.append((flesh(i + k, 0.14, rng.uniform(0.9, 1.1)), at, -2 - 2.2 * i))
    return mix(0.55, *layers, (drops(k), 0.01, -7))


def mango_pop(k):
    """一片掉在地上，啪唧。打在芒果身上也用它，所以多做几条轮着来。"""
    return mix(0.24, (flesh(k, 0.18, 1.0 - 0.06 * k), 0, 0), (flesh(3 - k, 0.12, 1.2), 0.016 + 0.008 * k, -7), (cut("apple/drop", 0, 0, 0.12, 0.95, lo=90, hi=900, onset=True, die=0.04), 0, -4), (drops(2 + k), 0.004, -7))


# --- 鱼籽 -----------------------------------------------------------------

def bead(k, speed=1.0):
    """一颗有弹性的籽：气泡膜压破的声音，去掉塑料的尖。"""
    return round_off(cut("bubblewrap/pop", k % 3, 0, 0.07, speed * rng.uniform(0.50, 0.80), lo=200, hi=rng.uniform(1700, 3000), onset=True, die=0.020), 1.9)


def snap(k, speed=1.0):
    """籽膜最脆的那一点。"""
    return edge("bubblewrap/pop", k % 3, 0.05, speed * rng.uniform(0.8, 1.1), lo=3200, hi=9500, die=0.011)


def roe_wind(ticks=36, first=0.066):
    """一把籽在手心里滚，越滚越快、越攥越紧。"""
    dur = ticks * TICK
    roll = warp("hail/car", 0, 3.0, dur, 0.75, 1.7, 1.2, lo=380, hi=2300, wobble=0.10)
    grit = warp("step/pebbles", 4, 0.12, dur, 0.8, 1.5, 1.0, lo=450, hi=2300, wobble=0.10)
    layers = [(roll, 0, -6), (grit, 0, -7)]
    for k, at in enumerate(beats(0.02, dur - 0.07, first, 0.027, 0.5)):
        push = rng.normal(0, 3)
        layers += [(bead(k, 1 + 0.15 * at / dur), at, -1 + push), (snap(k), at, -5 + push)]
    skin = cut("leather/grab", 1, 0, 0.32, 0.85, lo=160, hi=3200, a=0.05)
    palm = cut("hands/rub", 0, 0.55, 0.5, 0.6, lo=250, hi=3600, a=0.1)
    layers += [(skin, max(dur - 0.38, 0), -7), (palm, 0.05, -15)]
    return windup(mix(dur, *layers), 1.2, 0.22)


def roe_shot(k):
    """薄膜绷断弹出去：短、圆，后面跟着几颗小的滚落。"""
    skin = cut("balloon/burst", k % 2, 0, 0.12, (0.95, 1.12, 1.03)[k], lo=130, hi=3400, onset=True, die=0.032)
    snap = cut("bubblewrap/pop", k, 0, 0.09, (0.72, 0.8, 0.66)[k], lo=200, hi=3600, onset=True, die=0.022)
    belly = cut("apple/drop", 0, 0, 0.11, (1.15, 1.3, 1.22)[k], lo=80, hi=900, onset=True, die=0.05)
    air = cut("whoosh/stick", k % 3, 0, 0.16, 1.2, lo=200, hi=3800, onset=True, die=0.08)
    spill = [(bead(i, 1.1), at, -15 + rng.normal(0, 2.5)) for i, at in enumerate(beats(0.05, 0.20, 0.022, 0.045, 0.5))]
    tail = cut("hail/car", 0, 6.0 + k, 0.2, 1.3, lo=300, hi=3000, a=0.03, die=0.07)
    return mix(0.30, (skin, 0, 0), (snap, 0.001, -4), (belly, 0.002, -3), (air, 0.006, -9), (tail, 0.03, -16), *spill)


def spill(a, b, first, last, top, fall, speed=1.0):
    """一把籽撒在地上，噼里啪啦地滚散，越来越稀、越来越轻。"""
    out = []
    for k, at in enumerate(beats(a, b, first, last, 0.5)):
        gain = top - fall * (at - a) + rng.normal(0, 2.5)
        out += [(bead(k, speed), at, gain), (snap(k), at, gain - 8)]
    return out


def roe_spray():
    """一把撒出去：手一扬，几十颗绷着弹开，落了一地。"""
    return mix(0.5, (cut("whoosh/stick", 1, 0, 0.24, 0.95, lo=150, hi=4200, onset=True, die=0.10), 0, -3),
               (cut("balloon/burst", 0, 0, 0.12, 1.1, lo=160, hi=3600, onset=True, die=0.03), 0.004, -4), (cut("balloon/burst", 0, 0, 0.10, 1.35, lo=200, hi=3600, onset=True, die=0.025), 0.030, -7),
               (cut("apple/drop", 0, 0, 0.11, 1.0, lo=80, hi=900, onset=True, die=0.05), 0.002, -4),
               (cut("hail/car", 0, 10.6, 0.42, 1.3, lo=300, hi=4200, a=0.01, b=0.2, die=0.13), 0.02, -6), *spill(0.008, 0.40, 0.013, 0.040, -1, 26))


def roe_big_wind():
    """两只手把一把籽搓成一大颗：搓一下、紧一下，越搓越急，里面越来越沉，颗粒一颗颗并进去。"""
    dur = 98 * TICK
    # 同一段滚动越放越慢，听着是东西变大了。
    roll = warp("hail/car", 0, 3.0, dur, 1.5, 0.62, 1.0, lo=180, hi=2600, wobble=0.12)
    heavy = warp("drawer/wood", 1, 0.02, dur, 0.55, 0.42, 1.0, lo=60, hi=500, wobble=0.1)
    layers = [(roll, 0, -8), (heavy, 0, -12)]
    for k, at in enumerate(beats(0.02, dur - 0.24, 0.285, 0.120, 0.10)):
        p = at / dur
        size = 1.15 - 0.50 * p
        layers += [(cut("leather/grab", k % 2, 0, 0.26, size, lo=260, hi=3200, a=0.05, b=0.12), at, -1 + rng.normal(0, 1)),
                   (cut("hands/rub", 0, 0.60 + 0.05 * (k % 6), 0.22, 0.75, lo=500, hi=7500, a=0.07, b=0.10), at, -6),
                   (cut("sofa/sit", 0, (1.75, 2.35, 1.95)[k % 3], 0.26, size, lo=55, hi=700, a=0.06, b=0.12), at + 0.02, -7 + 6 * p)]
    for k, at in enumerate(beats(0.05, dur - 0.08, 0.05, 0.075, 0.5)):
        push = rng.normal(0, 3)
        layers += [(bead(k, 1.1 - 0.35 * at / dur), at, -6 + push), (snap(k, 1.0 - 0.2 * at / dur), at, -6 + push)]
    return windup(mix(dur, *layers), 1.0, 0.30)


def roe_big():
    """大鱼籽脱手：沉沉一推，绷着的皮颤两下，滚出去。"""
    return mix(0.7, (cut("punch/body", 1, 0, 0.3, 0.85, lo=45, hi=1400, onset=True, die=0.10), 0, 0), (cut("ball/kick", 1, 0, 0.3, 0.7, lo=45, hi=1600, onset=True, die=0.08), 0, -1),
               (cut("balloon/burst", 0, 0, 0.16, 0.55, lo=90, hi=2600, onset=True, die=0.05), 0.003, -3), (cut("whoosh/low", 3, 0.10, 0.6, 0.85, lo=60, hi=2600, a=0.01, b=0.4), 0, -4),
               (cut("leather/grab", 1, 0, 0.2, 0.7, lo=90, hi=2600, onset=True, die=0.07), 0.07, -7), (cut("leather/grab", 0, 0, 0.2, 0.65, lo=90, hi=2400, onset=True, die=0.07), 0.16, -11), *spill(0.05, 0.45, 0.04, 0.07, -11, 16))


def roe_chase():
    """大鱼籽滚着追人：又沉又弹，一圈圈压过地面，里面的籽跟着晃。程序按快慢改速度。"""
    dur = 2.4
    roll = bed("skateboard/roll", (0,), dur, 2.2, 6.0, 0.62, lo=80, hi=1100, piece=2.4)
    gel = bed("hail/car", (0,), dur, 8.0, 16.0, 0.8, lo=300, hi=3600, piece=2.4)
    layers = []
    for k in range(10):
        at = 0.24 * k + rng.uniform(-0.02, 0.02) + 0.03
        layers += [(smear(k, 0.20, 0.7), at, -1 + rng.normal(0, 1)), (cut("apple/drop", 0, 0, 0.13, 0.62 + 0.06 * (k % 3), lo=60, hi=700, onset=True, die=0.05), at, -1), (bead(k), at + rng.uniform(0.04, 0.16), -6), (snap(k), at + rng.uniform(0.04, 0.16), -8)]
    body = around(dur, *layers)
    return db(-5) * roll + db(-12) * gel + body / np.sqrt((body * body).mean())


def roe_burst():
    """大颗爆开：厚皮崩断，一兜汁水泼出来，籽哗啦撒一地。"""
    return mix(1.1, (cut("balloon/burst", 0, 0, 0.22, 0.62, lo=90, hi=5200, onset=True, die=0.06), 0, 1), (cut("punch/body", 2, 0, 0.3, 0.9, lo=45, hi=2200, onset=True, die=0.08), 0, -1),
               (cut("splash/plunge", 0, 0, 0.62, 0.78, lo=180, hi=5600, onset=True, die=0.18), 0.006, 0), (cut("water/plop", 0, 0, 0.5, 0.7, lo=120, hi=2600, onset=True, die=0.14), 0.03, -5),
               (flesh(0, 0.22, 0.8), 0.02, -4), (cut("hail/car", 0, 10.6, 0.8, 1.1, lo=250, hi=4200, a=0.03, b=0.4, die=0.22), 0.06, -8), *spill(0.07, 0.98, 0.016, 0.085, -4, 17))


def roe_pop(k):
    """一颗小的，啪。"""
    return mix(0.15, (cut("bubblewrap/pop", k, 0, 0.09, 0.78 + 0.1 * k, lo=200, hi=4200, onset=True, die=0.022), 0, 0), (cut("balloon/burst", 0, 0, 0.08, 1.4 + 0.15 * k, lo=200, hi=3000, onset=True, die=0.02), 0, -6),
               (cut("apple/drop", 0, 0, 0.09, 1.4, lo=100, hi=1000, onset=True, die=0.035), 0.001, -5), (flesh(2, 0.08, 1.3), 0.008, -8))


def roe_shades_wind():
    """变身：海苔在手里哗啦抖开，人影嗖嗖地转，籽跟着滚。"""
    dur = 40 * TICK
    nori = warp("crisp_packet/rustle", 0, 1.75, dur, 0.75, 1.3, lo=900, hi=7500, wobble=0.1)
    layers = [(nori, 0, -4)]
    for k, at in enumerate(beats(0.0, dur - 0.10, 0.145, 0.060, 0.12)):
        p = at / dur
        layers += [(cut("whoosh/stick", k % 3, 0, 0.16, 0.95 + 0.25 * p, lo=380, hi=4200, a=0.03, b=0.07), at, -3), (cut("page/turn", k % 3, (0.36, 0.36, 0.68)[k % 3], 0.11, 1.0, lo=900, hi=8000, a=0.02, b=0.05), at + 0.03, -5)]
    for k, at in enumerate(beats(0.03, dur - 0.07, 0.07, 0.035, 0.5)):
        layers.append((bead(k), at, -6 + rng.normal(0, 2.5)))
    return windup(mix(dur, *layers), 1.1, 0.26)


def roe_smoke():
    """噗地一团烟：一口气顶开，布角一抖，几颗籽掉下来。"""
    return mix(0.75, (cut("blow/puff", 0, 0, 0.35, 0.72, lo=120, hi=4200, onset=True, die=0.10), 0, 0), (cut("fire/whoosh", 0, 0.10, 0.6, 1.3, lo=70, hi=2200, a=0.004, b=0.4, die=0.16), 0, -1),
               (cut("punch/body", 0, 0, 0.16, 0.9, lo=60, hi=900, onset=True, die=0.05), 0, -4), (cut("whoosh/airy", 1, 0, 0.4, 0.7, lo=200, hi=5200, onset=True, die=0.15), 0.005, -3),
               (cut("cloth/flag", 2, 0.12, 0.3, 0.95, lo=150, hi=4200, a=0.02, die=0.12), 0.05, -7), *spill(0.14, 0.60, 0.05, 0.10, -11, 14))


def roe_star():
    """海苔镖甩出手：薄片弹一下，嗖地飞走。"""
    return mix(0.34, (cut("swish/fast", 0, 0.28, 0.26, 1.15, lo=250, hi=8000, a=0.004, b=0.14, die=0.10), 0, 0), (cut("page/turn", 0, 0.36, 0.12, 1.2, lo=700, hi=7500, a=0.002, b=0.05, die=0.035), 0, -2),
               (cut("whip/swish", 0, 0, 0.2, 1.1, lo=150, hi=4800, onset=True, die=0.07), 0, -4), (bead(1, 1.2), 0.004, -5))


# --- 鳗鱼 -----------------------------------------------------------------

def crest(sound, dur, speed=1.0):
    """这段浪里最响的那一秒从哪开始。"""
    x = raw(sound, 0)
    e = uniform_filter1d(x * x, n_of(0.4))[:-n_of(dur * speed + 0.5)]
    return max(np.argmax(e) / RATE - 0.10 * dur, 0)


def smear(k, dur, speed=0.6):
    """稠酱抹开：泥里拔脚的录音放慢，去掉水花的亮。"""
    return cut("step/mud", k % 4, 0.02 * (k % 3), dur, speed, lo=110, hi=2300, a=0.03, b=dur * 0.5)


def strand(k, speed=1.0):
    """酱拉出丝来，黏着又扯开的那一点脆响。"""
    return edge("step/mud", k % 4, 0.16, speed * rng.uniform(0.75, 1.0), at=0.02 * (k % 3), lo=1500, hi=4500, die=0.07)


def eel_wind(ticks=44, first=0.21, last=0.13, sea=0.0):
    """酱被一股一股拉起来，水往回抽。sea 是底下的浪再大几分贝。"""
    dur = ticks * TICK
    back = cut("waves/pebbles", 0, crest("waves/pebbles", dur), dur, 1.0, lo=120, hi=3400, back=True, a=0.05, b=0.01)
    pull = warp("whoosh/low", 1, 0.15, dur, 0.7, 1.15, lo=60, hi=1400)
    gulp = warp("drain/gurgle", 1, 1.2, dur, 0.65, 0.95, lo=160, hi=1300, wobble=0.15)
    foam = warp("stream/brook", 0, 2.0, dur, 0.8, 1.2, lo=1700, hi=4200)
    layers = [(back, 0, -4 + sea), (pull, 0, -4 + sea), (gulp, 0, -6), (foam, 0, -8 + sea)]
    for k, at in enumerate(beats(0.0, dur - 0.18, first, last, 0.2)):
        push = rng.normal(0, 1.3)
        layers += [(smear(k, 0.30, 0.55 + 0.12 * at / dur), at, -1 + push), (strand(k), at + 0.04, -4 + push)]
    return windup(mix(dur, *layers), 1.3, 0.20, 0.05)


def eel_charge():
    """踩着板冲出去：先是酱被压开的一声闷，接着整股浪推着走，边走边散。"""
    dur = 1.45
    t = secs(dur)
    rush = cut("toilet/flush", 1, 0.20, dur, 0.80, lo=110, hi=3600, a=0.012, b=0.8) * np.exp(-t * 1.5)[:n_of(dur)]
    surf = cut("waves/rocks", 0, crest("waves/rocks", dur, 0.9), dur, 0.9, lo=90, hi=3000, a=0.02, b=0.8)
    layers = [(rush[:n_of(dur)], 0, -2), (surf, 0.02, -5),
              (cut("whoosh/low", 0, 0.16, 0.95, 1.0, lo=50, hi=1600, a=0.02, b=0.5), 0, -3),
              (cut("punch/body", 2, 0, 0.25, 0.8, lo=45, hi=700, onset=True, die=0.08), 0, -3)]
    for k, at in enumerate(beats(0.0, 0.85, 0.15, 0.24, 0.25)):
        layers.append((smear(k, 0.36, 0.72 - 0.15 * at), at, -2 - 9 * at + rng.normal(0, 1)))
    return mix(dur, *layers)


def drips(a, b, top, fall, first=0.07, last=0.14):
    """泼出去以后滴滴答答落下来的。"""
    return [(cut("step/puddle", k % 4, 0, 0.10, rng.uniform(0.85, 1.25), lo=400, hi=4600, onset=True, die=0.022), at, top - fall * (at - a) + rng.normal(0, 2)) for k, at in enumerate(beats(a, b, first, last, 0.4))]


def eel_brake():
    """板子一横刹住，酱在地上拖出长长一道。"""
    return mix(0.55, (cut("ice_skate/glide", 1, 1.50, 0.46, 0.85, lo=250, hi=4800, a=0.01, b=0.3, die=0.16), 0, -2), (smear(1, 0.34, 0.95), 0, 0), (smear(2, 0.30, 0.8), 0.07, -4), (strand(0), 0.01, -6), (strand(2), 0.10, -10),
               (cut("whoosh/low", 3, 0.16, 0.35, 1.2, lo=100, hi=2400, a=0.01, b=0.2), 0, -7), *drips(0.24, 0.48, -14, 20))


def eel_dab(k):
    """打在鳗鱼身上：厚酱被拍得往两边挤，黏住又扯开。"""
    return mix(0.24, (smear(k, 0.17, 0.85 + 0.08 * k), 0, 0), (strand(k + 1, 1.2), 0.03 + 0.01 * k, -5), (cut("punch/body", 5, 0, 0.13, 1.0, lo=80, hi=900, onset=True, die=0.045), 0, -3), (flesh(2 * k, 0.10, 0.8), 0.002, -8))


def eel_crash():
    """一头撞上台桌：整个身子闷闷砸上去，桌上的碟子跳起来，酱和水泼一墙，往下淌。"""
    return mix(1.15, (cut("punch/body", 2, 0, 0.34, 0.78, lo=45, hi=2200, onset=True, die=0.11), 0, 1), (cut("car_trunk/slam", 0, 0, 0.34, 0.82, lo=70, hi=2600, onset=True, die=0.11), 0, -1),
               (cut("bin/lid", 2, 0, 0.4, 0.85, lo=70, hi=3000, onset=True, die=0.12), 0.002, -3), (cut("splash/plunge", 0, 0, 0.6, 0.72, lo=150, hi=5000, onset=True, die=0.17), 0.012, -1), (smear(0, 0.45, 0.7), 0.02, -2), (smear(3, 0.5, 0.5), 0.16, -7),
               *[(cut("plate/set", 1, 0, 0.2, rng.uniform(0.85, 1.1), lo=300, hi=4400, onset=True, die=0.05), at, g) for at, g in ((0.05, -7), (0.13, -10), (0.19, -13), (0.30, -18))], *drips(0.30, 1.05, -11, 12))


def eel_rise():
    """浪从脚下拱起来，把它托上去。"""
    dur = 33 * TICK
    swellup = cut("waves/rocks", 0, crest("waves/rocks", dur, 0.9), dur, 0.9, lo=90, hi=3600, a=0.25, b=0.15)
    foam = warp("stream/brook", 0, 5.0, dur, 0.9, 1.3, lo=1700, hi=4500)
    layers = [(swellup, 0, 0), (foam, 0, -6), (cut("whoosh/low", 1, 0.55, dur, 1.0, lo=60, hi=1600, a=0.15, b=0.2), 0, -2), (strand(1), 0.05, -5), (strand(2), 0.2, -4), (strand(3), 0.33, -5)]
    layers += [(smear(k, 0.26, 0.65), at, -2) for k, at in enumerate((0.0, 0.13, 0.25))]
    return ease(mix(dur, *layers) * (0.3 + 0.7 * np.sin(np.pi * np.minimum(secs(dur) / dur * 0.85, 1))), 0.01, 0.12)


def eel_fall_wind():
    """从浪尖往下扑：风贴着耳朵越压越紧，水头跟着塌下来。"""
    dur = 40 * TICK
    wind = warp("whoosh/low", 1, 0.45, dur, 1.5, 0.95, lo=70, hi=2400)
    water = warp("waves/rocks", 0, crest("waves/rocks", dur, 1.2), dur, 1.35, 0.85, lo=100, hi=4200)
    foam = warp("stream/brook", 0, 8.0, dur, 1.4, 0.9, lo=1700, hi=4800)
    layers = [(wind, 0, -3), (water, 0, 0), (foam, 0, -5)]
    for k, at in enumerate(beats(0.02, dur - 0.10, 0.10, 0.055, 0.15)):
        layers += [(cut("cloth/flag", k % 2, 0.16, 0.13, 1.2, lo=110, hi=4800, a=0.03, b=0.06), at, -3), (strand(k), at, -6)]
    return windup(mix(dur, *layers), 1.3, 0.20)


def eel_slam():
    """整股浪连它一起拍在地上，水往四面炸开。"""
    dur = 1.25
    tail = cut("waves/rocks", 0, crest("waves/rocks", 1.1, 0.95), 1.1, 0.95, lo=100, hi=4200, a=0.01, b=0.7, die=0.36)
    return mix(dur, (cut("splash/plunge", 1, 0, 0.7, 0.55, lo=120, hi=6000, onset=True, die=0.19), 0, 0), (cut("splash/plunge", 0, 0, 0.6, 0.62, lo=110, hi=4600, onset=True, die=0.2), 0.008, 0),
               (cut("land/concrete", 0, 0, 0.3, 0.68, lo=45, hi=1800, onset=True, die=0.10), 0, 1), (cut("explosion/far", 1, 0, 0.7, 1.1, lo=45, hi=700, onset=True, die=0.16), 0, -3), (tail, 0.03, -3),
               (smear(0, 0.4, 0.7), 0.01, -3), *drips(0.28, 1.1, -10, 12, 0.05, 0.12))


def eel_crescent():
    """一弯水刃贴地削出去。"""
    return mix(0.65, (cut("whip/swish", 0, 0, 0.3, 0.72, lo=150, hi=5600, onset=True, die=0.12), 0, -1), (cut("splash/plunge", 0, 0, 0.42, 1.0, lo=500, hi=6500, onset=True, die=0.13), 0.01, -3),
               (cut("toilet/flush", 1, 0.3, 0.6, 1.1, lo=250, hi=4800, a=0.02, b=0.4, die=0.2), 0, -2), (smear(2, 0.3, 0.9), 0.0, -3), *drips(0.25, 0.6, -14, 14))


def eel_surge():
    """怒涛：一堵水墙轰地推过去，很长，后面拖着碎浪。"""
    dur = 2.1
    t = secs(dur)
    wall = cut("waves/rocks", 0, crest("waves/rocks", dur, 0.78), dur, 0.78, lo=70, hi=4200, a=0.02, b=1.0)
    rush = cut("toilet/flush", 1, 0.25, dur, 0.72, lo=100, hi=4600, a=0.01, b=1.1)
    sand = cut("waves/sand", 0, crest("waves/sand", dur), dur, 1.0, lo=300, hi=6000, a=0.05, b=1.0)
    layers = [(wall * np.exp(-t * 0.9), 0, 1), (rush * np.exp(-t * 1.2), 0, 0), (sand * np.exp(-t * 0.7), 0.0, -4), (cut("explosion/far", 1, 0, 1.0, 0.85, lo=40, hi=600, onset=True, die=0.26), 0, -1),
              (cut("punch/body", 2, 0, 0.3, 0.7, lo=45, hi=1200, onset=True, die=0.10), 0, -1), (cut("splash/plunge", 1, 0, 0.6, 0.6, lo=250, hi=6000, onset=True, die=0.16), 0.01, -5)]
    layers += [(smear(k, 0.42, 0.62), at, -3 - 7 * at) for k, at in enumerate(beats(0.0, 1.2, 0.19, 0.28, 0.2))]
    return mix(dur, *layers, *drips(0.9, 1.95, -15, 7, 0.09, 0.18))


def eel_wave():
    """从转台上推下来一道浪。"""
    dur = 1.05
    t = secs(dur)
    roll = cut("waves/pebbles", 0, crest("waves/pebbles", dur, 0.95), dur, 0.95, lo=110, hi=5000, a=0.02, b=0.6)
    rush = cut("toilet/flush", 1, 0.25, dur, 0.95, lo=130, hi=4600, a=0.01, b=0.6)
    return mix(dur, (roll * np.exp(-t * 1.6), 0, -1), (rush * np.exp(-t * 2.4), 0, 0), (cut("splash/plunge", 0, 0, 0.5, 0.8, lo=200, hi=5200, onset=True, die=0.14), 0, -3),
               (cut("whoosh/low", 3, 0.14, 0.6, 1.0, lo=80, hi=1800, a=0.01, b=0.35), 0, -4), (smear(0, 0.3, 0.8), 0, -3), (smear(1, 0.3, 0.7), 0.17, -7), *drips(0.45, 1.0, -14, 10))


def eel_surf():
    """踩着板滑：浪在板下面一直翻，酱一股股地抹过去。"""
    dur = 3.6
    surf = bed("waves/rocks", (0,), dur, 0.3, 5.0, 0.9, lo=110, hi=3600, piece=3.6)
    brook = bed("stream/brook", (1,), dur, 1.0, 18.0, 1.1, lo=500, hi=7000, piece=3.6)
    lick = around(dur, *[(smear(k, 0.36, 0.72), 0.3 * k + rng.uniform(0, 0.08), rng.normal(0, 1.5)) for k in range(12)])
    return surf + db(-7) * brook + db(-2) * lick / np.sqrt((lick * lick).mean())


# --- 牛油果 ---------------------------------------------------------------

def kernel(k, speed=1.0):
    """硬木核磕一下。几段不同的敲木头录音轮着来，每次轻重、位置都不同。"""
    s, seed = (("knock/table", 1), ("door/knock", 1), ("knock/table", 4), ("knock/hollow", 0), ("knock/table", 0), ("land/wood", 0), ("door/knock", 2))[k % 7]
    return cut(s, seed, 0, 0.11, speed * rng.uniform(0.68, 0.84), lo=90, hi=rng.uniform(1700, 2900), onset=True, die=0.034)


def mash(k, dur, speed=0.5):
    """厚果泥：很慢的泥声加沙发皮面被压下去，只留闷的部分。"""
    x = cut("step/mud", (0, 3, 2, 1)[k % 4], 0.03, dur, speed, lo=70, hi=1050, a=0.03, b=dur * 0.5)
    y = cut("sofa/sit", 0, (1.75, 2.35, 1.95)[k % 3], dur, 0.9, lo=60, hi=900, a=0.03, b=dur * 0.5)
    n = min(len(x), len(y))
    return x[:n] + 0.8 * y[:n]


def chip(k, speed=1.0):
    """木核最硬的那一点脆。"""
    return edge("dice/throw", k % 2, 0.05, speed * rng.uniform(0.8, 1.05), lo=2200, hi=7500, die=0.012)


def avocado_wind(ticks=40, first=0.125, last=0.043, heavy=1.0):
    """木核在厚果泥围成的碗里转，越转越急。heavy 小于 1 就更沉。"""
    dur = ticks * TICK
    roll = warp("drawer/wood", 0, 0.12, dur, 0.55 * heavy, 1.15 * heavy, 1.1, lo=80, hi=1700, wobble=0.14)
    layers = [(roll, 0, -4), (mash(0, 0.4), 0.0, -6), (mash(1, 0.36), 0.42 * dur, -5)]
    for k, at in enumerate(beats(0.01, dur - 0.06, first, last, 0.30)):
        push = rng.normal(0, 2.2)
        layers += [(kernel(k, heavy * (0.95 + 0.15 * at / dur)), at, -1 + push), (chip(k), at, -6 + push)]
    return windup(mix(dur, *layers), 1.1, 0.26)


def avocado_bowl():
    """整颗核甩出去：果泥闷闷一送，木核砸上地面，磕着滚远。"""
    dur = 0.95
    roll = cut("drawer/wood", 0, 0.25, 0.75, 0.72, lo=80, hi=1500, a=0.02, b=0.5, die=0.26)
    layers = [(cut("punch/body", 1, 0, 0.30, 0.85, lo=45, hi=1100, onset=True, die=0.10), 0, 1), (cut("ball/kick", 0, 0, 0.25, 0.8, lo=40, hi=400, onset=True, die=0.09), 0, -2), (mash(2, 0.34, 0.62), 0.0, -3),
              (cut("land/wood", 1, 0, 0.26, 0.74, lo=70, hi=2400, onset=True, die=0.09), 0.014, -2),
              (cut("dumbbell/place", 1, 0, 0.3, 0.8, lo=70, hi=1500, onset=True, die=0.10), 0.014, -6), (roll, 0.08, -11)]
    for k, at in enumerate(beats(0.13, 0.78, 0.082, 0.135, 0.25)):
        layers.append((kernel(k, 0.95), at, -7 - 17 * (at - 0.13) + rng.normal(0, 2)))
    return mix(dur, *layers)


def lumps(a, b, top, fall, first=0.06, last=0.12):
    """果泥一坨坨掉回地上。"""
    return [(cut("step/mud", k % 4, 0.02, 0.15, rng.uniform(0.6, 0.85), lo=110, hi=2600, onset=True, die=0.04), at, top - fall * (at - a) + rng.normal(0, 2)) for k, at in enumerate(beats(a, b, first, last, 0.4))]


def splinters(a, b, top, fall, first=0.025, last=0.09):
    """木屑和碎核崩开，弹几下。"""
    out = []
    for k, at in enumerate(beats(a, b, first, last, 0.5)):
        gain = top - fall * (at - a) + rng.normal(0, 2.5)
        out += [(kernel(k, rng.uniform(1.3, 1.8)), at, gain), (chip(k), at, gain - 4)]
    return out


def avocado_bombs_wind():
    """两手攥果泥，一下一下挤，越挤越急，泥从指缝里冒出来。"""
    dur = 32 * TICK
    layers = []
    for k, at in enumerate(beats(0.0, dur - 0.12, 0.150, 0.085, 0.12)):
        layers += [(mash(k, 0.22, 0.62), at, 0), (cut("leather/grab", k % 2, 0, 0.18, 0.8, lo=110, hi=3200, a=0.04, b=0.08), at, -5),
                   (edge("step/mud", k % 4, 0.14, 0.7, lo=900, hi=2600, die=0.05), at + 0.03, -7 + rng.normal(0, 1)), (kernel(k), at + 0.02, -3), (chip(k), at + 0.02, -6)]
    return windup(mix(dur, *layers), 1.0, 0.32)


def avocado_lob(k):
    """一坨果泥从手心里挤脱出去，噗。"""
    return mix(0.34, (cut("pop/mouth", (0, 2, 1)[k], 0, 0.16, 0.72 + 0.06 * k, lo=120, hi=2600, onset=True, die=0.04), 0, -3), (cut("punch/body", 1, 0, 0.2, 1.05, lo=50, hi=1100, onset=True, die=0.07), 0, 0),
               (mash(k, 0.24, 0.75), 0, -2), (strand(k + 1), 0.006, -8), (cut("whoosh/stick", 2 + k, 0, 0.2, 0.9, lo=90, hi=2200, onset=True, die=0.09), 0.01, -6))


def avocado_fuse_wind():
    """落地粘住，里面开始咕嘟，皮越撑越紧，嘶嘶地要漏。"""
    dur = 38 * TICK
    boil = warp("pot/boil", 1, 0.35, dur, 0.75, 1.6, lo=140, hi=2600, wobble=0.15)
    hiss = warp("pan/sizzle", 1, 0.5, dur, 0.8, 1.5, lo=2600, hi=8000)
    land = mix(dur, (mash(0, 0.26, 0.7), 0, 0), (flesh(1, 0.18, 0.7), 0, -3))
    layers = [(boil, 0, 0), (hiss, 0, -9)]
    for k, at in enumerate(beats(0.10, dur - 0.08, 0.13, 0.05, 0.25)):
        layers += [(cut("straw/bubbles", k % 3, (0.50, 0.44, 0.56)[k % 3], 0.10, 0.8 + 0.3 * at / dur, lo=150, hi=3000, a=0.01, b=0.05), at, -3), (cut("leather/grab", 1, 0, 0.14, 0.9 + 0.3 * at / dur, lo=150, hi=4200, a=0.04, b=0.06), at, -7), (strand(k, 1.2), at + 0.02, -8)]
    return mix(dur, (land, 0, -3), (windup(mix(dur, *layers), 1.5, 0.12), 0, 0))


def avocado_burst(k):
    """闷爆：厚果泥噗地炸开，糊一地，泥块噼啪往下掉。"""
    return mix(0.85, (cut("explosion/near", 0, 0, 0.5, 0.85 + 0.08 * k, lo=60, hi=3000, onset=True, die=0.09), 0, 0), (cut("punch/body", 0, 0, 0.3, 0.75, lo=45, hi=1600, onset=True, die=0.10), 0, 1),
               (mash(2 * k, 0.45, 0.55), 0, -1), (cut("splash/plunge", 0, 0, 0.5, 0.62 + 0.05 * k, lo=130, hi=3800, onset=True, die=0.13), 0.008, -3), (flesh(1 + 2 * k, 0.24, 0.75), 0.02, -4), *lumps(0.14, 0.75, -7, 16))


def avocado_knock(k):
    """果核撞在台桌上弹开：实木砸石头，硬、沉、短。"""
    return mix(0.30, (cut("land/wood", k % 2, 0, 0.2, 0.86 + 0.06 * k, lo=90, hi=3800, onset=True, die=0.06), 0, 0), (kernel(k, 1.15), 0.001, 0), (cut("punch/body", 1, 0, 0.16, 1.1, lo=60, hi=800, onset=True, die=0.05), 0, -4),
               (cut("dumbbell/place", 1, 0, 0.2, 1.0, lo=100, hi=1800, onset=True, die=0.05), 0.002, -8), (chip(k), 0, -5), (kernel(k + 3, 1.3), 0.06, -13))


def avocado_break():
    """果核裂开：木头咔地劈断，碎块磕着散开。"""
    return mix(0.75, (cut("twigs/snap", 2, 0, 0.3, 0.50, lo=150, hi=6500, onset=True, die=0.06), 0, 0), (cut("twigs/snap", 0, 0, 0.2, 0.62, lo=150, hi=6000, onset=True, die=0.05), 0.035, -3),
               (cut("land/wood", 1, 0, 0.24, 0.95, lo=80, hi=2600, onset=True, die=0.07), 0, 0), (kernel(0), 0.002, -2), (mash(1, 0.2, 0.8), 0.02, -8), *splinters(0.05, 0.66, -5, 18))


def avocado_duel_wind():
    """对攻前的大蓄力：整个人拧着劲，木核在泥里碾，越碾越重。"""
    dur = 46 * TICK
    strain = warp("tree/fall", 0, 0.35, dur, 0.45, 0.85, lo=90, hi=3600)
    layers = [(avocado_wind(46, 0.17, 0.060, 0.80), 0, 0), (windup(strain, 1.3, 0.15), 0, -6)]
    layers += [(windup(mix(dur, *[(mash(k, 0.28, 0.5), at, 0) for k, at in enumerate(beats(0.0, dur - 0.15, 0.20, 0.12, 0.1))]), 1.0, 0.3), 0, -4)]
    return mix(dur, *layers)


def avocado_duel():
    """一整颗大核抡出去：沉沉一送，风被顶开。"""
    return mix(0.9, (cut("punch/body", 1, 0, 0.34, 0.72, lo=45, hi=1400, onset=True, die=0.11), 0, 1), (cut("land/wood", 1, 0, 0.3, 0.66, lo=60, hi=3200, onset=True, die=0.10), 0.004, 0), (kernel(1, 0.95), 0.004, -2), (chip(1), 0.004, -7),
               (mash(0, 0.36, 0.55), 0, -3), (cut("whoosh/low", 3, 0.10, 0.8, 0.72, lo=50, hi=2600, a=0.01, b=0.5), 0.01, -1), (cut("whip/swish", 0, 0, 0.4, 0.6, lo=100, hi=4200, onset=True, die=0.16), 0, -4), *splinters(0.16, 0.6, -14, 14, 0.09, 0.12))


def avocado_return():
    """玩家一棒打回去：结实的木头迎面一脆响，弹得老远。四下里数这一声最干脆。"""
    return mix(0.55, (cut("knock/table", 1, 0, 0.16, 0.95, lo=150, hi=6500, onset=True, die=0.040), 0, 1), (cut("land/wood", 1, 0, 0.24, 1.05, lo=80, hi=5200, onset=True, die=0.06), 0, 0), (cut("racket/hit", 0, 0, 0.2, 0.68, lo=200, hi=6500, onset=True, die=0.05), 0, -3),
               (cut("twigs/snap", 2, 0, 0.1, 0.7, lo=900, hi=8500, onset=True, die=0.02), 0, -4), (cut("ball/kick", 1, 0, 0.25, 0.95, lo=50, hi=900, onset=True, die=0.08), 0, -1), (cut("whip/swish", 0, 0, 0.34, 0.8, lo=200, hi=5200, onset=True, die=0.12), 0.03, -7))


def avocado_parry():
    """它用厚身子挡回来：同样是木头，闷在果泥里，又沉又短。"""
    return mix(0.5, (cut("land/wood", 0, 0, 0.26, 0.72, lo=70, hi=2400, onset=True, die=0.08), 0, 0), (kernel(2, 0.9), 0, -1), (mash(1, 0.3, 0.7), 0, -2), (flesh(1, 0.2, 0.75), 0.004, -5),
               (cut("punch/body", 1, 0, 0.26, 0.85, lo=45, hi=900, onset=True, die=0.09), 0, 0), (chip(0), 0, -8), (cut("whoosh/stick", 2, 0, 0.26, 0.75, lo=80, hi=2000, onset=True, die=0.10), 0.02, -7))


def avocado_core():
    """炸核：大木头从中间崩开，果泥轰地掀起来，碎木和泥块落一地。"""
    return mix(1.6, (cut("explosion/near", 0, 0, 1.1, 0.72, lo=45, hi=4200, onset=True, die=0.20, b=0.4), 0, 1), (cut("boom/heavy", 1, 0, 1.0, 1.0, lo=40, hi=320, onset=True, die=0.20, b=0.4), 0, -2),
               (cut("punch/body", 1, 0, 0.34, 0.68, lo=45, hi=1200, onset=True, die=0.11), 0, 0), (cut("tree/fall", 0, 1.80, 1.0, 1.1, lo=110, hi=5200, a=0.002, b=0.6, die=0.24), 0.01, -1), (cut("twigs/snap", 2, 0, 0.3, 0.42, lo=120, hi=6000, onset=True, die=0.07), 0, -2),
               (mash(0, 0.7, 0.45), 0.01, -2), (cut("splash/plunge", 0, 0, 0.7, 0.55, lo=110, hi=3400, onset=True, die=0.18), 0.02, -5), *lumps(0.25, 1.45, -8, 9), *splinters(0.10, 1.3, -8, 10, 0.035, 0.13))


# --- 四只都有的 -------------------------------------------------------------

def hop():
    """蹬地蹿起来：软身子一缩一弹，衣布似的带风。"""
    return mix(0.5, (cut("sofa/sit", 0, 2.35, 0.16, 1.5, lo=80, hi=1400, a=0.01, b=0.08), 0, -3), (cut("punch/body", 5, 0, 0.14, 0.95, lo=70, hi=1000, onset=True, die=0.05), 0.01, -4),
               (cut("whoosh/low", 3, 0.08, 0.46, 1.35, lo=130, hi=4200, a=0.03, b=0.3), 0.01, 0), (cut("cloth/rustle", 2, 0.05, 0.26, 1.1, lo=150, hi=4200, a=0.02, b=0.15), 0.02, -4))


def land():
    """软墩墩落地：米饭一样又密又弹的一下。"""
    return mix(0.45, (cut("bag/drop", 2, 0, 0.3, 0.82, lo=60, hi=2600, onset=True, die=0.08), 0, 0), (cut("punch/body", 1, 0, 0.24, 1.0, lo=50, hi=700, onset=True, die=0.08), 0, 0), (cut("land/grass", 0, 0, 0.2, 0.85, lo=60, hi=1800, onset=True, die=0.06), 0, -2),
               (cut("step/powder", 0, 0.38, 0.26, 1.1, lo=300, hi=4200, a=0.01, b=0.15, die=0.08), 0.01, -8))


def seat():
    """一屁股坐进碟子里，碟子磕在钢片上，带着旁边的碟子响一下。"""
    return mix(0.55, (cut("plate/set", 1, 0, 0.3, 0.78, lo=180, hi=5200, onset=True, die=0.08), 0, 0), (cut("microwave/close", 0, 0, 0.16, 1.05, lo=130, hi=3600, onset=True, die=0.04), 0.002, -3), (cut("bag/drop", 2, 0, 0.24, 0.9, lo=60, hi=1400, onset=True, die=0.07), 0, -1),
               (cut("plate/set", 1, 0, 0.2, 1.05, lo=300, hi=4400, onset=True, die=0.05), 0.075, -9), (cut("plate/set", 1, 0, 0.2, 0.96, lo=300, hi=4000, onset=True, die=0.05), 0.15, -15), (cut("car_trunk/slam", 1, 0, 0.1, 1.2, lo=200, hi=2600, onset=True, die=0.03), 0.07, -12))


def topping():
    """头上那块料被扯下来：黏着的地方撕开，啪地甩在地上。"""
    return mix(0.85, (cut("cloth/tear", 0, 0.62, 0.20, 0.72, lo=250, hi=5600, a=0.01, b=0.06), 0, -5), (cut("step/mud", 2, 0.05, 0.24, 0.62, lo=150, hi=4200, a=0.01, b=0.1), 0, -2), (strand(1), 0.03, -4), (strand(3), 0.10, -5),
               (flesh(1, 0.30, 0.72), 0.15, 2), (flesh(0, 0.26, 0.8), 0.158, 0), (cut("punch/body", 2, 0, 0.3, 0.85, lo=45, hi=1600, onset=True, die=0.09), 0.15, 2), (cut("splash/plunge", 0, 0, 0.4, 0.8, lo=250, hi=4800, onset=True, die=0.11), 0.155, -3), *drips(0.36, 0.78, -12, 14))


def broken():
    """破韧：架势垮了。身上一记重的，硬撑着的那层壳裂开，碎碴落下来。"""
    layers = [(cut("punch/body", 2, 0, 0.36, 0.76, lo=45, hi=3000, onset=True, die=0.11), 0, 2), (cut("plate/break", 0, 0, 0.7, 0.62, lo=180, hi=6000, onset=True, die=0.13), 0.006, -1), (cut("ice/crack", 0, 0, 0.5, 0.55, lo=200, hi=5200, onset=True, die=0.12), 0, -1),
              (cut("land/wood", 1, 0, 0.3, 0.7, lo=60, hi=2200, onset=True, die=0.09), 0, 0), (cut("twigs/snap", 2, 0, 0.2, 0.5, lo=200, hi=6000, onset=True, die=0.05), 0.01, -3)]
    for k, at in enumerate(beats(0.20, 0.85, 0.05, 0.11, 0.4)):
        layers.append((cut("plate/ceramic", 0, 0.28 + 0.03 * (k % 4), 0.08, rng.uniform(0.6, 0.85), lo=400, hi=5200, a=0.002, die=0.02), at, -12 - 14 * (at - 0.2)))
    return mix(1.0, *layers)


def dizzy():
    """晕：脑袋一圈圈晃，带起一点风，脚底下拖着蹭，越来越慢。"""
    dur = 1.9
    layers = []
    for k, at in enumerate(beats(0.0, dur - 0.34, 0.25, 0.36, 0.08)):
        p = at / dur
        layers += [(cut("whoosh/rope", 0, 0.02, 0.34, 0.85 - 0.2 * p, lo=120, hi=3200, a=0.10, b=0.18), at, -2 - 6 * p), (cut("cloth/rustle", 1 + k % 2, 0.03, 0.26, 0.85, lo=250, hi=4600, a=0.08, b=0.14), at + 0.06, -3 - 6 * p),
                   (cut("step/powder", k % 3, 0.36, 0.17, 0.95, lo=300, hi=4200, a=0.04, b=0.10), at + 0.17, -6 - 6 * p), (cut("bag/drop", 3, 0, 0.14, 0.8, lo=70, hi=900, onset=True, die=0.04), at + 0.17, -7 - 6 * p)]
    return ease(mix(dur, *layers), 0.02, 0.5)


def rage_wind():
    """憋火：灶眼嗒地打着，火一口口往上顶，油开始炸，越来越急。"""
    dur = 84 * TICK
    fire = warp("fire/large", 0, 4.6, dur, 0.55, 1.25, lo=60, hi=3600, wobble=0.1)
    oil = warp("pan/sizzle", 1, 0.3, dur, 0.55, 1.35, lo=1400, hi=8500)
    camp = warp("fire/small", 0, 6.4, dur, 0.8, 1.5, lo=200, hi=7500)
    layers = [(fire, 0, -1), (oil, 0, -8), (camp, 0, -5), (cut("gas_stove/ignite", 0, 0, 0.3, 0.9, lo=150, hi=7500, onset=True, die=0.05), 0.0, 2)]
    for k, at in enumerate(beats(0.10, dur - 0.16, 0.24, 0.085, 0.12)):
        p = at / dur
        layers += [(cut("fire/whoosh", 0, 0.24, 0.26, 1.1 + 0.3 * p, lo=70, hi=2600, a=0.05, b=0.12), at, -2), (cut("cloth/flag", k % 2, 0.16, 0.2, 0.8 + 0.3 * p, lo=100, hi=5200, a=0.05, b=0.09), at, -5)]
    return windup(mix(dur, *layers), 1.5, 0.14, 0.05)


def fire():
    """一直烧着：火苗呼呼，油时不时炸一颗。"""
    dur = 9.0
    roar = bed("fire/large", (0, 1), dur, 0.2, 11.8, 1.0, lo=70, hi=2600, piece=3.0)
    small = bed("fire/small", (0, 1), dur, 0.2, 11.8, 1.0, lo=250, hi=6500, piece=3.0)
    # 炸得太尖的那几颗圆一圆，循环听久了才不扎耳朵。
    return round_off(roar + db(-5) * round_off(small, 3.0), 3.6)


def twinkle():
    """飞到老远，撞上哪家店的杯架：隔着中庭，两三只杯子碰了一下。"""
    y = mix(0.7, (cut("glass/cheers", 2, 0, 0.26, 0.82, lo=900, hi=6000, onset=True, die=0.05), 0, 0), (cut("glass/cheers", 4, 0, 0.3, 0.7, lo=900, hi=5200, onset=True, die=0.05), 0.07, -4), (cut("bag/drop", 2, 0, 0.2, 0.8, lo=90, hi=1400, onset=True, die=0.06), 0, -1),
            (cut("glass/cheers", 2, 0, 0.26, 0.74, lo=900, hi=5200, onset=True, die=0.04), 0.19, -10))
    return ease(far(y, 0.5, 3000), 0.001, 0.4)


def ride_over():
    """带子刹停：钢片越磕越稀，电机泄了劲，最后一顿，碟子全往前滑一下。"""
    dur = 1.05
    belt = warp("garage_door/open", 0, 2.0, 0.72, 1.45, 0.40, 0.9, lo=130, hi=4600, wobble=0.05)
    motor = warp("train/pass", 0, 0.9, 0.72, 1.0, 0.35, 0.9, lo=70, hi=2000, wobble=0.04)
    layers = [(ease(belt, 0.01, 0.15), 0, -4), (ease(motor, 0.01, 0.2), 0, -5), (cut("gate/metal", 0, 0.45, 0.4, 0.95, lo=70, hi=3000, a=0.002, b=0.25, die=0.09), 0.62, 0), (cut("car_trunk/slam", 0, 0, 0.3, 0.9, lo=60, hi=2000, onset=True, die=0.08), 0.62, -2)]
    for k, at in enumerate(beats(0.02, 0.60, 0.062, 0.150, 0.12)):
        layers.append((slat(k), at, -2 + rng.normal(0, 1.5)))
    for at, g in ((0.64, -4), (0.70, -7), (0.79, -10), (0.90, -15)):
        layers.append((cut("plate/set", 1, 0, 0.18, rng.uniform(0.85, 1.1), lo=300, hi=4600, onset=True, die=0.05), at, g))
    return ease(mix(dur, *layers), 0.004, 0.2)


def ride_spin():
    """绕场时带子一直快跑：钢片一节节过滚轮，碟子在上面细细地抖。"""
    dur = 6.0
    motor = bed("garage_door/open", (0,), dur, 0.8, 7.0, 1.15, lo=110, hi=3600, piece=2.0)
    wheel = bed("skateboard/roll", (0,), dur, 1.8, 6.4, 0.85, lo=90, hi=1800, piece=2.0)
    layers = [(slat(k), 0.125 * k + rng.uniform(-0.008, 0.008) + 0.01, rng.normal(0, 2)) for k in range(48)]
    layers += [(cut("plate/set", 1, 0.02, 0.14, rng.uniform(0.85, 1.15), lo=400, hi=4600, onset=True, die=0.035), at, -5 + rng.normal(0, 2.5)) for at in beats(0.05, dur - 0.1, 0.27, 0.27, 0.5)]
    clack = around(dur, *layers)
    return motor + db(-2) * wheel + db(-3) * clack / np.sqrt((clack * clack).mean())


# --- 大动静 ---------------------------------------------------------------

def slat(k):
    """一节钢片压过滚轮。"""
    return cut(("microwave/close", "cupboard/shut", "car_trunk/slam")[k % 3], 0, 0, 0.09, rng.uniform(1.0, 1.35), lo=170, hi=3400, onset=True, die=0.022)


def ride():
    """带子提速：电机吃上力，钢片一节节压过滚轮越来越密，带上的碟子跟着抖。"""
    dur = 1.05
    motor = warp("train/pass", 0, 0.5, dur, 0.40, 1.05, 0.8, lo=70, hi=2100, wobble=0.04)
    belt = warp("garage_door/open", 0, 1.5, dur, 0.5, 1.45, 0.8, lo=140, hi=4200, wobble=0.05)
    spin = warp("vacuum/cleaner", 0, 0.28, dur, 0.22, 0.42, 0.8, lo=60, hi=900)
    layers = [(motor, 0, -5), (belt, 0, -6), (spin, 0, -9), (cut("switch/industrial", 0, 0, 0.18, 0.75, lo=90, hi=3200, onset=True, die=0.06), 0, -5)]
    for k, at in enumerate(beats(0.04, 0.93, 0.155, 0.058, 0.15)):
        slat = cut(("microwave/close", "cupboard/shut", "car_trunk/slam")[k % 3], 0, 0, 0.09, rng.uniform(1.0, 1.35), lo=170, hi=3000, onset=True, die=0.022)
        layers.append((slat, at, -1 + rng.normal(0, 2)))
    for at in (0.16, 0.37, 0.52, 0.71):
        layers.append((cut("plate/set", 1, 0.01, 0.16, rng.uniform(0.85, 1.1), lo=300, hi=3600, onset=True, die=0.05), at + rng.uniform(-0.03, 0.03), -11))
    y = mix(dur, *layers)
    p = secs(dur) / dur
    return ease(y * (0.42 + 0.58 * np.minimum(p / 0.62, 1) ** 1.2), 0.004, 0.24)


def rage():
    """炉火轰地一下起来：气先顶开，火跟着卷上去，油在火里炸着响，慢慢落。"""
    dur = 2.3
    t = secs(dur)
    fall = np.exp(-np.maximum(t - 0.25, 0) * 1.7)
    x = raw("fire/whoosh", 1)
    top = np.argmax(uniform_filter1d(x * x, n_of(0.05))) / RATE
    flame = cut("fire/whoosh", 1, max(top - 0.13, 0), 1.7, 0.88, lo=60, hi=5200, a=0.03, b=0.9)
    deep = cut("fire/whoosh", 0, 0.05, 1.7, 0.95, lo=35, hi=1800, a=0.01, b=0.9)
    burst = cut("explosion/near", 0, 0, 0.8, 0.82, lo=50, hi=3000, onset=True, die=0.17, b=0.3)
    catch = cut("gas_stove/ignite", 1, 1.98, 0.8, 0.85, lo=90, hi=5200, a=0.004, b=0.4, die=0.25)
    thump = cut("boom/heavy", 2, 0, 1.0, 1.1, lo=35, hi=260, onset=True, die=0.22, b=0.4)
    oil = cut("pan/sizzle", 1, 0.3, dur, 0.62, lo=700, hi=5200, a=0.12, b=1.2)[:len(t)]
    spit = cut("fire/camp", 0, 2.0, dur, 0.85, lo=200, hi=5000, a=0.1, b=1.1)[:len(t)]
    roar = cut("fire/large", 0, 3.0, dur, 1.0, lo=60, hi=2600, a=0.08, b=1.2)[:len(t)]
    return mix(dur, (burst, 0, -1), (thump, 0, -1), (flame, 0.0, 0), (deep, 0, -4), (catch, 0.0, -6),
               (roar * fall[:len(roar)], 0, -6), (oil * fall[:len(oil)], 0, -17), (spit * fall[:len(spit)], 0, -13))


def thrown():
    """结结实实一下，然后整只翻着跟头飞远：风声一圈比一圈疏、比一圈闷。"""
    dur = 1.6
    layers = [(cut("ball/kick", 1, 0, 0.32, 0.80, lo=40, hi=4200, onset=True, die=0.10), 0, 3), (weight(0.30, 0.075), 0, -1),
              (cut("punch/body", 4, 0, 0.24, 0.85, lo=50, hi=3600, onset=True, die=0.08), 0.001, -1),
              (cut("car_trunk/slam", 0, 0, 0.30, 0.95, lo=80, hi=2400, onset=True, die=0.10), 0.002, -5),
              (flesh(1, 0.20, 0.85), 0.006, -6)]
    far = cut("pass/flyby", 1, 0.62, 1.4, 1.15, lo=70, hi=1900, a=0.05, b=1.0, die=0.45)
    layers.append((far, 0.05, -7))
    for k, at in enumerate(beats(0.075, 1.15, 0.105, 0.185, 0.10)):
        p = at / 1.15
        spin = cut("whoosh/rope", 0, 0.02, 0.24, 1.25 - 0.5 * p, lo=110, hi=4200 - 3200 * p, a=0.05, b=0.11)
        flap = cut("cloth/flag", k % 3, 0.15, 0.20, 1.2 - 0.45 * p, lo=130, hi=3800 - 2800 * p, a=0.04, b=0.10)
        layers += [(spin, at, -5 - 19 * p + rng.normal(0, 1)), (flap, at + 0.02, -8 - 19 * p + rng.normal(0, 1))]
    return ease(mix(dur, *layers), 0.0005, 0.5)


def shutter():
    """卷帘一路哗啦下来，底边砸在地上，帘片余震着停住。"""
    dur = 1.6
    fall = 0.60
    # 真的电动卷帘录音，越放越快就是松了手往下掉。
    roll = warp("garage_door/open", 0, 2.6, fall + 0.05, 1.15, 2.1, lo=110, hi=5200, wobble=0.05)
    under = warp("garage_door/open", 0, 5.0, fall + 0.05, 0.6, 1.0, lo=70, hi=1300, wobble=0.05)
    p = secs(fall + 0.05) / fall
    shape = (0.40 + 0.60 * p ** 1.3)
    layers = [(ease(roll * shape, 0.02, 0.04), 0, -4), (ease(under * shape, 0.02, 0.04), 0, -4)]
    for k, at in enumerate(beats(0.03, fall - 0.03, 0.085, 0.034, 0.25)):
        slat = cut(("car_trunk/slam", "microwave/close", "cupboard/shut", "metal/drop")[k % 4], 0, 0, 0.09, rng.uniform(1.0, 1.4), lo=200, hi=3600, onset=True, die=0.020)
        layers.append((slat, at, -4 + rng.normal(0, 2)))
    g = raw("gate/metal", 0)
    slam = np.argmax(env(g, 4) > env(g, 4).max() * 0.35) / RATE
    layers += [(cut("gate/metal", 0, slam, 0.95, 0.88, lo=60, hi=3400, a=0.001, b=0.6, die=0.20), fall, 5),
               (cut("door/slam", 1, 0, 0.45, 0.80, lo=55, hi=2600, onset=True, die=0.12), fall, 3),
               (cut("car_door/slam", 0, 0, 0.45, 0.9, lo=45, hi=900, onset=True, die=0.14), fall, 5),
               (cut("garage_door/open", 0, 7.05, 0.75, 1.1, lo=160, hi=4000, a=0.01, b=0.45, die=0.24), fall + 0.05, -10)]
    for at in (0.075, 0.135, 0.215, 0.33):
        layers.append((cut("car_trunk/slam", 1, 0, 0.10, rng.uniform(0.95, 1.25), lo=180, hi=2600, onset=True, die=0.026), fall + at, -11 - 26 * at))
    return ease(mix(dur, *layers), 0.004, 0.45)


# --- 店里和演出 -------------------------------------------------------------

def shutter_up():
    """卷帘升起来：慢慢拉上去，到顶卡住，帘片晃两下。"""
    rise = 1.15
    roll = warp("garage_door/open", 0, 1.0, rise, 0.95, 1.5, lo=120, hi=5200, wobble=0.05)
    layers = [(ease(roll * (1 - 0.35 * secs(rise) / rise), 0.03, 0.08), 0, 0)]
    layers += [(cut(("car_trunk/slam", "microwave/close", "cupboard/shut")[k % 3], 0, 0, 0.09, rng.uniform(1.05, 1.4), lo=200, hi=3600, onset=True, die=0.018), at, -5 + rng.normal(0, 2)) for k, at in enumerate(beats(0.02, rise - 0.05, 0.085, 0.060, 0.2))]
    layers += [(cut("gate/metal", 0, 0.45, 0.45, 1.1, lo=110, hi=3600, a=0.002, b=0.3, die=0.08), rise, 0), (cut("car_trunk/slam", 1, 0, 0.2, 1.0, lo=120, hi=2600, onset=True, die=0.05), rise, -2), (cut("car_trunk/slam", 1, 0, 0.1, 1.2, lo=180, hi=2600, onset=True, die=0.026), rise + 0.10, -12)]
    return ease(mix(1.6, *layers), 0.01, 0.25)


def flap():
    """石英台桌那段活板：石头磨着边走，到位沉沉一合。"""
    grind = warp("office_chair/roll", 0, 0.25, 0.54, 0.55, 0.75, lo=90, hi=2400, wobble=0.1)
    grit = warp("step/pebbles", 4, 0.20, 0.54, 0.55, 0.9, lo=300, hi=3600, wobble=0.1)
    return mix(0.9, (ease(grind, 0.05, 0.05), 0, -2), (ease(grit, 0.06, 0.05), 0, -6), (cut("drawer/wood", 2, 0.78, 0.3, 0.75, lo=70, hi=2200, a=0.002, die=0.08), 0.50, -1), (cut("book/shut", 4, 0.18, 0.3, 0.9, lo=45, hi=1200, a=0.004, die=0.09), 0.50, 0),
               (cut("land/concrete", 0, 0, 0.26, 0.75, lo=60, hi=2200, onset=True, die=0.07), 0.50, 0), (cut("land/concrete", 1, 0, 0.16, 0.9, lo=100, hi=2000, onset=True, die=0.04), 0.58, -11))


def lamp(k):
    """拨大闸：铁壳开关扎实一合，灯管跟着嗡一下。"""
    hum = cut("fridge/hum", 0, 2.0, 0.5, 1.9, lo=150, hi=1800, a=0.03, die=0.11)
    return mix(0.55, (cut("switch/industrial", k, 0, 0.3, 0.92 + 0.06 * k, lo=130, hi=6000, onset=True, die=0.07), 0, 0), (cut("switch/wall", 4 - k, 0, 0.1, 0.8, lo=300, hi=6500, onset=True, die=0.025), 0.004, -5), (hum, 0.03, -13))


def slide_in():
    """带子载着四个罩着的碟子滑过来，钢片声由密到疏，停下时罩子和碟子轻轻磕一串。"""
    dur = 1.6
    belt = warp("garage_door/open", 0, 2.4, 1.36, 1.15, 0.42, 1.0, lo=160, hi=4200, wobble=0.06)
    wheel = warp("skateboard/roll", 0, 2.0, 1.36, 1.1, 0.5, 1.0, lo=160, hi=2200, wobble=0.06)
    layers = [(ease(belt, 0.15, 0.3), 0, -1), (ease(wheel, 0.15, 0.3), 0, -3)]
    layers += [(slat(k), at, -5 + rng.normal(0, 1.5)) for k, at in enumerate(beats(0.05, 1.30, 0.075, 0.190, 0.10))]
    layers += [(cut("plate/set", 1, 0, 0.18, rng.uniform(0.85, 1.12), lo=350, hi=4600, onset=True, die=0.05), at, g) for at, g in ((0.22, -9), (0.47, -8), (0.80, -9), (1.28, -3), (1.35, -5), (1.43, -8))]
    return ease(mix(dur, *layers), 0.02, 0.2)


def hello_mango():
    """手里的湿片子转一圈，啪地捏住。"""
    return mix(0.45, (cut("cloth/flag", 0, 0.22, 0.2, 1.1, lo=130, hi=4800, a=0.05, b=0.08), 0, -1), (cut("cloth/flag", 1, 0.20, 0.16, 1.25, lo=140, hi=5200, a=0.04, b=0.07), 0.11, -2), (flesh(1, 0.15, 1.0), 0.21, 1), (drops(1), 0.21, -6))


def hello_roe():
    """籽在头顶上蹦两下。"""
    return mix(0.36, *[(roe_pop(k % 2), at, g) for k, (at, g) in enumerate(((0.0, 0), (0.085, -2), (0.135, -4)))], *spill(0.15, 0.30, 0.03, 0.05, -10, 20))


def hello_eel():
    """酱拉长，一甩。"""
    return mix(0.5, (smear(0, 0.34, 0.65), 0, 0), (strand(0), 0.05, -4), (strand(2), 0.14, -5), (cut("whip/swish", 0, 0, 0.24, 0.85, lo=150, hi=4600, onset=True, die=0.08), 0.17, -2), (smear(2, 0.24, 0.9), 0.17, -3))


def hello_avocado():
    """拿核磕两下自己的肚皮。"""
    return mix(0.36, (kernel(0), 0, 0), (mash(0, 0.18, 0.8), 0, -5), (chip(0), 0, -8), (kernel(2, 1.1), 0.12, 1), (mash(1, 0.2, 0.8), 0.12, -4), (chip(1), 0.12, -7))


def crouch():
    """四只一起蹲下去，软软地压扁。"""
    return mix(0.26, (cut("sofa/sit", 0, 2.35, 0.22, 1.2, lo=110, hi=1800, a=0.03, b=0.10), 0, 0), (cut("leather/grab", 1, 0, 0.2, 0.9, lo=130, hi=3600, a=0.04, b=0.08), 0, -2), (cut("cloth/rustle", 2, 0.04, 0.2, 1.0, lo=200, hi=4200, a=0.03, b=0.08), 0.01, -4))


def case():
    """展示柜一格灯啪地亮了，吃空的碟子搁进去，晃两圈停住。"""
    layers = [(cut("switch/lamp", 1, 0, 0.12, 0.9, lo=300, hi=7000, onset=True, die=0.03), 0, -2), (cut("plate/set", 1, 0, 0.3, 0.9, lo=200, hi=5200, onset=True, die=0.08), 0.24, 0), (cut("cutlery/plate", 1, 0, 0.24, 0.8, lo=300, hi=4200, onset=True, die=0.06), 0.24, -8)]
    at, gap, push = 0.36, 0.115, -5
    while gap > 0.022:
        layers.append((cut("plate/set", 1, 0, 0.10, rng.uniform(0.98, 1.12), lo=350, hi=4200, onset=True, die=0.022), at, push + rng.normal(0, 1)))
        at, gap, push = at + gap, gap * 0.84, push - 1.3
    return ease(mix(1.3, *layers), 0.0005, 0.2)


def won():
    """吃完了：铃轻轻摇两下，杯子碰在一起，旁边几桌人笑着叫好，慢慢落下去。"""
    dur = 2.9
    bell = serve_bell(0.0, 0.34, 0.60, 1.9)
    crowd = far(cut("crowd/cheer", 2, 1.3, 2.3, 1.0, lo=250, hi=4200, a=0.35, b=1.5), 0.5, 2600)
    layers = [(bell, 0.0, -2), (crowd, 0.15, -6)]
    for k, (at, g) in enumerate(((0.42, 0), (0.50, -4), (0.61, -2), (0.80, -6), (1.02, -9))):
        layers.append((cut("glass/cheers", (0, 4, 2, 3, 1)[k], 0, 0.45, 0.66 + 0.03 * k, lo=500, hi=6000, onset=True, die=0.10), at, g - 2))
    return ease(mix(dur, *layers), 0.002, 0.9)


# --- 店里的底子 -----------------------------------------------------------

def bed(sound, seeds, dur, a, b, speed=1.0, lo=None, hi=None, piece=3.2):
    """把一段录音切成长短不一的片，首尾相接绕成一圈。片与片等能量交叠，所以循环处和别处没有两样。"""
    total = n_of(dur)
    out = np.zeros(total)
    at = 0
    cross = n_of(0.9)
    lens = [total] if piece >= dur else []
    while sum(lens) < total:
        lens.append(n_of(piece * rng.uniform(0.75, 1.25)))
    lens[-1] -= sum(lens) - total
    if lens[-1] < cross:
        lens[-2] += lens.pop()
    for i, n in enumerate(lens):
        x = raw(sound, seeds[i % len(seeds)])
        need = round((n + cross) * speed) + 4
        first, last = n_of(a), min(n_of(b), len(x)) - need
        assert last > first, (sound, need / RATE)
        s = int(rng.integers(first, last))
        y = x[s:s + need]
        if speed != 1.0:
            y = signal.resample_poly(y, 1000, round(1000 * speed))
        y = y[:n + cross].copy()
        k = np.linspace(0, np.pi / 2, cross)
        y[:cross] *= np.sin(k)
        y[-cross:] *= np.cos(k)
        out[(at + np.arange(len(y))) % total] += y
        at += n
    # 滤波也绕着圈滤，接缝处没有起落。
    y = np.concatenate([out[-RATE * 2:], out])
    if lo:
        y = high(y, lo)
    if hi:
        y = low(y, hi)
    y = y[RATE * 2:]
    # 忽大忽小的地方拉平一半，底子才稳得住；也是绕着圈算。
    slow = np.sqrt(np.maximum(uniform_filter1d(y * y, n_of(1.0), mode="wrap"), 1e-12))
    y = y / (slow / slow.mean()) ** 0.6
    return y / np.sqrt((y * y).mean())


def ring_room(x, tau=0.28, dull=1500, gap=0.021):
    """远处传过来的声音带着屋子：只给环境里的人声和碗碟用。绕圈卷积，不留接缝。"""
    t = secs(1.0)
    ir = low(rng.standard_normal(len(t)), dull) * np.exp(-t / tau) * (t > gap)
    ir /= np.sqrt((ir * ir).sum())
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir, len(x)), len(x))


AIR = 28.0


def side_air(ear):
    """店里的空气，一只耳朵一份：冷柜和抽风的低频、几桌人含糊的说话、偶尔碰一下的碗碟。"""
    fan = bed("room_tone/quiet", (0,), AIR, 0.2, 19.5, 0.72, lo=55, hi=620)
    vent = bed("subway/arrive", (0,), AIR, 1.0, 6.4, 0.55, lo=70, hi=420, piece=4.0)
    fridge = bed("fridge/hum", (0, 1), AIR, 0.2, 19.5, 1.0, lo=45, hi=330, piece=5.0)
    crowd = bed("cafe/busy", (ear, 1 - ear), AIR, 0.2, 19.5, 0.97, lo=170, hi=1900, piece=6.0)
    talk = 0.6 * crowd + 0.8 * ring_room(crowd)
    dishes = np.zeros(n_of(AIR))
    for k, at in enumerate(DISHES):
        x = cut(*(("cutlery/plate", 1), ("plate/set", 1), ("cutlery/plate", 0), ("spoon/stir", 0))[k % 4], 0, 0.5, 0.9, lo=300, hi=2600)
        i = n_of(at) + np.arange(len(x))
        dishes[i % len(dishes)] += x * db(-3 * abs((k % 2) - ear))
    dishes = 0.25 * dishes + ring_room(dishes)
    dishes /= loud(dishes, 100)
    talk /= np.sqrt((talk * talk).mean())
    return db(-6) * fan + db(-8) * vent + db(-10) * fridge + db(-4) * talk + db(-8) * dishes


DISHES = (2.3, 5.1, 9.6, 10.15, 14.8, 18.9, 21.2, 25.7)


def room_air():
    return np.stack([side_air(0), side_air(1)], 1)


def belt():
    """传送带：电机和钢片摩擦，片与片过滚轮的轻磕。真卷帘和滑轮的录音放慢压暗。"""
    motor = bed("garage_door/open", (0,), 16.0, 0.8, 6.8, 0.55, lo=110, hi=2300, piece=2.2)
    wheel = bed("skateboard/roll", (1,), 16.0, 0.4, 5.0, 0.62, lo=90, hi=1500, piece=2.0)
    return db(-1) * motor + db(-4) * wheel


def tank():
    """鱼缸过滤：细水流和缸里翻的泡。"""
    flow = bed("stream/brook", (0,), 14.0, 0.2, 19.5, 0.75, lo=260, hi=3000)
    bubbles = bed("pot/boil", (1,), 14.0, 0.2, 3.4, 0.82, lo=140, hi=1500, piece=1.1)
    pump = bed("fridge/hum", (1,), 14.0, 0.2, 19.0, 1.3, lo=60, hi=300)
    return db(-6) * flow + bubbles + db(-9) * pump


# 名字、最响 100 毫秒定在多少分贝、做法；最后一列是低频从哪里切起，不写就是 35 赫兹。
PLAN = [
    ("mango_slices_wind", -17.5, mango_wind),
    ("mango_row_wind", -18, mango_row_wind),
    ("mango_slices_1", -15, lambda: mango_slices(0)),
    ("mango_slices_2", -15, lambda: mango_slices(1)),
    ("mango_row_1", -14, mango_row),
    ("mango_turn_1", -19, mango_turn),
    ("mango_catch_1", -17, mango_catch),
    ("mango_guard_wind", -18, mango_guard_wind),
    ("mango_guard_1", -14, mango_guard),
    ("mango_encore_wind", -18, mango_encore_wind),
    ("mango_beat_1", -14, lambda: mango_beat(0)),
    ("mango_beat_2", -14, lambda: mango_beat(1)),
    ("mango_pop_1", -18, lambda: mango_pop(0)),
    ("mango_pop_2", -18, lambda: mango_pop(1)),
    ("mango_pop_3", -18, lambda: mango_pop(2)),
    ("roe_string_wind", -17.5, roe_wind),
    ("roe_spray_wind", -15.5, lambda: roe_wind(28, 0.052)),
    ("roe_shot_1", -16, lambda: roe_shot(0)),
    ("roe_shot_2", -16, lambda: roe_shot(1)),
    ("roe_shot_3", -16, lambda: roe_shot(2)),
    ("roe_spray_1", -14, roe_spray),
    ("roe_big_wind", -18, roe_big_wind),
    ("roe_big_1", -13, roe_big),
    ("roe_chase_loop", -22, roe_chase),
    ("roe_burst_1", -12, roe_burst),
    ("roe_pop_1", -19, lambda: roe_pop(0)),
    ("roe_pop_2", -19, lambda: roe_pop(1)),
    ("roe_pop_3", -19, lambda: roe_pop(2)),
    ("roe_shades_wind", -18, roe_shades_wind),
    ("roe_smoke_1", -15, roe_smoke),
    ("roe_star_1", -17, roe_star),
    ("eel_charge_wind", -17, eel_wind),
    ("eel_again_wind", -18, lambda: eel_wind(28, 0.15, 0.10)),
    ("eel_charge_1", -13, eel_charge),
    ("eel_brake_1", -18, eel_brake),
    ("eel_dab_1", -18, lambda: eel_dab(0)),
    ("eel_dab_2", -18, lambda: eel_dab(1)),
    ("eel_dab_3", -18, lambda: eel_dab(2)),
    ("eel_crash_1", -11, eel_crash),
    ("eel_rise_1", -17, eel_rise),
    ("eel_fall_wind", -17, eel_fall_wind),
    ("eel_slam_1", -11, eel_slam),
    ("eel_crescent_1", -16, eel_crescent),
    ("eel_surge_wind", -16, lambda: eel_wind(56, 0.24, 0.13, 4.0)),
    ("eel_surge_1", -11, eel_surge),
    ("eel_wave_wind", -17, lambda: eel_wind(30, 0.15, 0.10, 2.0)),
    ("eel_wave_1", -14, eel_wave),
    ("eel_surf_loop", -23, eel_surf),
    ("avocado_bombs_wind", -17, avocado_bombs_wind),
    ("avocado_lob_1", -16, lambda: avocado_lob(0)),
    ("avocado_lob_2", -16, lambda: avocado_lob(1)),
    ("avocado_lob_3", -16, lambda: avocado_lob(2)),
    ("avocado_fuse_wind", -14.5, avocado_fuse_wind),
    ("avocado_burst_1", -12, lambda: avocado_burst(0)),
    ("avocado_burst_2", -12, lambda: avocado_burst(1)),
    ("avocado_bowl_wind", -18, avocado_wind),
    ("avocado_ride_wind", -17, lambda: avocado_wind(30, 0.095, 0.040)),
    ("avocado_bowl_1", -13, avocado_bowl),
    ("avocado_knock_1", -15, lambda: avocado_knock(0)),
    ("avocado_knock_2", -15, lambda: avocado_knock(1)),
    ("avocado_knock_3", -15, lambda: avocado_knock(2)),
    ("avocado_break_1", -14, avocado_break),
    ("avocado_duel_wind", -16, avocado_duel_wind),
    ("avocado_duel_1", -11, avocado_duel),
    ("avocado_return_1", -13, avocado_return),
    ("avocado_parry_1", -13.5, avocado_parry),
    ("avocado_core_1", -9, avocado_core),
    ("hop_1", -17, hop),
    ("land_1", -14, land),
    ("seat_1", -15, seat),
    ("dome_shut_1", -14, dome_shut),
    ("dome_open_1", -16, dome_open, 130),
    ("dome_hit_1", -17, lambda: dome_hit(0)),
    ("dome_hit_2", -17, lambda: dome_hit(1)),
    ("topping_1", -12, topping),
    ("broken_1", -11, broken),
    ("dizzy_1", -20, dizzy),
    ("rage_wind", -13, rage_wind),
    ("rage_1", -9, rage),
    ("fire_loop", -25, fire),
    ("thrown_1", -10, thrown),
    ("twinkle_1", -20, twinkle),
    ("ride_1", -15, ride),
    ("ride_over_1", -15, ride_over),
    ("ride_loop", -23, ride_spin),
    ("room_air_loop", -30, room_air),
    ("belt_loop", -32, belt),
    ("tank_loop", -31, tank),
    ("shutter_down_1", -14, shutter, 95),
    ("shutter_up_1", -17, shutter_up),
    ("flap_1", -17, flap, 80),
    ("lamp_1", -17, lambda: lamp(0), 150),
    ("lamp_2", -17, lambda: lamp(1), 150),
    ("slide_in_1", -17, slide_in, 150),
    # 完整开场：亮相前 20 步先轻轻摇起来，亮相那步重重一下，再摇 0.75 秒，跃下那一步（亮相后 66 步）余音已经退下去。
    ("pose_lead_1", -20, bell_lead, 250),
    ("pose_1", -15, lambda: serve_bell(0.0, 0.75, 0.11, 1.6), 250),
    ("hello_mango_1", -17, hello_mango, 130),
    ("hello_roe_1", -17, hello_roe, 130),
    ("hello_eel_1", -17, hello_eel, 130),
    ("hello_avocado_1", -16, hello_avocado, 130),
    ("crouch_1", -20, crouch, 110),
    ("case_1", -18, case),
    ("won_1", -14, won),
]


def master(x, level, loop, floor=35):
    """只做去低频和软压峰，响度按最响的 100 毫秒对齐。"""
    if not loop:
        x = high(x, floor, 2 if floor < 60 else 3)
    first = x if x.ndim == 1 else x.mean(axis=1)
    gain = db(level) / loud(first, 100)
    for _ in range(4):
        y = 0.82 * np.tanh(x * gain / 0.82)
        gain *= db(level) / loud(y if y.ndim == 1 else y.mean(axis=1), 100)
    return y


# 设计者听过的那版铃用的是这个名字做种子。
SEED = {"pose_1": "serve_bell_1", "pose_lead_1": "serve_bell_1"}


def credit(sound, n):
    """这段声音学自哪条录音。目录里没有单列作者的，是 earshot 自带的 CC0 素材合成。"""
    if sound in CATALOG and n:
        c = CATALOG[sound]["members"][n - 1]["credit"]
        assert c["licence"].startswith("CC0"), (sound, c)
        return f"{c['author']} {c['page']}"
    return "earshot 1.0.0 built-in (MIT code, CC0 recordings)"


def one(name):
    """做一条。每条自己的种子由名字定，单独重做一条不会带动别的。"""
    global rng
    _, level, build, *floor = next(row for row in PLAN if row[0] == name)
    seed = zlib.crc32(SEED.get(name, name).encode()) % 100000
    rng = np.random.default_rng(seed)
    used.clear()
    loop = name.endswith("_loop")
    y = master(build(), level, loop, *floor)
    if not loop:
        y = ease(y, 0.0005, 0.012)
        y[0] = y[-1] = 0
    assert np.isfinite(y).all() and np.abs(y).max() < 0.84, name
    sf.write(OUT / f"{name}.wav", y, RATE, subtype="PCM_16")
    print(f"{name:20} {len(y) / RATE:6.2f}s 峰 {20 * np.log10(np.abs(y).max()):6.1f} dB  音源 {len(used)} 段", flush=True)
    sources = [[name, sound, str(s), str(n or ""), str(seed), "CC0 1.0", credit(sound, n)] for (sound, s), n in sorted(used.items())]
    return name, sources, y.ndim, round(len(y) / RATE, 5)


def run(words):
    OUT.mkdir(parents=True, exist_ok=True)
    names = [p[0] for p in PLAN]
    table = HERE.with_name("sushi_sources.csv")
    rows, licenses, assets = [], [], []
    script = HERE.relative_to(ROOT).as_posix()
    if table.is_file():
        with table.open(encoding="utf-8-sig", newline="") as stream:
            rows = list(csv.reader(stream))[1:]
    with ProcessPoolExecutor(4) as pool:
        for name, fresh, sides, length in pool.map(one, [n for n in names if not words or any(n.startswith(w) for w in words)]):
            rows = [r for r in rows if r[0] != name] + fresh
            asset = "SFX-SUSHI-" + name.upper().replace("_", "-")
            pages = sorted({r[6].rsplit(" ", 1)[1] for r in fresh if r[6].rsplit(" ", 1)[1].startswith("http")})
            people = sorted({r[6].rsplit(" ", 1)[0] for r in fresh if r[6].rsplit(" ", 1)[1].startswith("http")})
            licenses.append([asset, f"{name}.wav", " ; ".join(pages), " ; ".join(people) or "Earshot", "CC0 1.0 source models", "Yes", "No", "Yes", "2026-12-31",
                             f"Earshot {RENDERER[:7]} " + " ".join(f"{r[1]}#{r[2]}" for r in fresh) + "; Turkon offline processing; per-recording credits in sushi_sources.csv"])
            assets.append([asset, "SFX", script, script, (OUT / f"{name}.wav").relative_to(ROOT).as_posix(), RATE, sides, "PCM16 WAV", length, asset, "TechnicalOnly", "Preview", ""])
    rows = sorted((r for r in rows if r[0] in names), key=lambda r: (names.index(r[0]), r[1], r[2]))
    with table.open("w", encoding="utf-8-sig", newline="") as stream:
        out = csv.writer(stream, lineterminator="\n")
        out.writerow(["声音", "earshot 音源", "音源种子", "第几份录音", "脚本种子", "授权", "录音作者与出处"])
        out.writerows(rows)
    update_manifest(ROOT / "production/manifests/audio_manifest.csv", assets)
    update_manifest(HERE.with_name("audio_license_manifest.csv"), licenses)


if __name__ == "__main__":
    run(sys.argv[1:])
