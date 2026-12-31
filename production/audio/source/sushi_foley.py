"""泗寿司首领房的全部音效。离线跑一次，导出到 ../exports/sushi/。用 Earshot 那套环境运行，不是 Godot。

四只各有一种材质，闭着眼也分得开：
  芒果  清亮、多汁：玻璃一样的高音拨片，加一口咬下去的汁水
  鱼籽  圆弹：一颗颗往上跳的泡泡，啵地爆开
  鳗鱼  油亮黏滑：没有音高，全是抹开的酱和海浪
  牛油果  厚实：低低的一团奶油，果核是硬木头
蓄力的提示从抬手那一刻放，长度正好到出手那一步，越到后面越紧，最后一小截收住，听得出什么时候来。
"""
import sys
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf
from earshot.make import make
from scipy import signal

sys.path.insert(0, str(Path(__file__).parent))
from room_foley import RATE, RENDERER, ROOT, band, rms, update_manifest  # noqa: E402

EXPORT = ROOT / "production/audio/exports/sushi"
TICK = 1 / 60
rng = np.random.default_rng(20261231)
used = {}
_cache = {}


# --- 工具 -----------------------------------------------------------------

def secs(n):
    return np.arange(round(n * RATE)) / RATE


def take(sound, seed=1, speed=1.0, dur=None, at=0.0, low=None, high=None):
    """一段 Earshot 现场合成的实物声，从起音处切起。"""
    key = (sound, seed)
    if key not in _cache:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "a.wav"
            result = make(sound=sound, out=str(path), seed=seed, mono=True, sr=RATE, bits=24, space=0)
            assert result["sound"] == sound
            x, sr = sf.read(path)
        assert sr == RATE
        x = x if x.ndim == 1 else x.mean(axis=1)
        loud = np.flatnonzero(np.abs(x) > 0.02 * np.abs(x).max())
        _cache[key] = x[max(loud[0] - 48, 0):]
    used.setdefault(current, []).append(f"{sound}#{seed}")
    x = _cache[key]
    if speed != 1.0:
        x = signal.resample(x, round(len(x) / speed))
    x = x[round(at * RATE):]
    if low or high:
        x = cut(x, low, high)
    if dur:
        x = fade(x[:round(dur * RATE)], 0.001, min(0.12, dur * 0.4))
    return x / (np.abs(x).max() + 1e-9)


def cut(x, low=None, high=None):
    if low:
        x = signal.sosfilt(signal.butter(2, low, fs=RATE, btype="high", output="sos"), x)
    if high:
        x = signal.sosfilt(signal.butter(3, high, fs=RATE, output="sos"), x)
    return x


def fade(x, a=0.002, b=0.05):
    x = x.copy()
    n, m = min(round(a * RATE), len(x)), min(round(b * RATE), len(x))
    if n:
        x[:n] *= np.linspace(0, 1, n)
    if m:
        x[-m:] *= np.linspace(1, 0, m) ** 1.5
    return x


def noise(n):
    return rng.standard_normal(round(n * RATE))


def sweep(dur, f0, f1, q=1.2, curve=1.0):
    """带通中心一路移动的噪声，抹、扫、抽水都用它。"""
    n = round(dur * RATE)
    x = rng.standard_normal(n + 2048)
    f, t, z = signal.stft(x, RATE, nperseg=1024, noverlap=896)
    p = np.clip(t / dur, 0, 1) ** curve
    c = f0 * (f1 / f0) ** p
    z *= np.exp(-(np.log2((f[:, None] + 1) / c[None, :]) * q) ** 2)
    _, y = signal.istft(z, RATE, nperseg=1024, noverlap=896)
    y = y[:n]
    return y / (rms(y, 30) + 1e-9) * 0.35


def tone(dur, f0, f1=None, decay=8.0, parts=((1, 1.0),), curve=1.0):
    t = secs(dur)
    f1 = f1 or f0
    f = f0 * (f1 / f0) ** ((t / dur) ** curve)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    return sum(a * np.sin(phase * k) * np.exp(-t * decay * (0.6 + 0.4 * k)) for k, a in parts)


GLASS = ((1, 1.0), (2.76, 0.45), (5.4, 0.22), (8.93, 0.08))
WOOD = ((1, 1.0), (2.57, 0.55), (4.95, 0.28))
STEEL = ((1, 0.8), (1.52, 0.6), (2.41, 0.5), (3.9, 0.35), (5.6, 0.2))


def bubble(f, dur=0.09, rise=1.9, sharp=26.0):
    """一颗泡：音高往上一跳，圆圆的。"""
    x = tone(dur, f, f * rise, sharp, ((1, 1.0), (2, 0.16)), 0.7)
    return fade(x, 0.0015, 0.02)


def knock(f, dur=0.16, decay=30.0, bite=0.35):
    """硬木头。"""
    t = secs(dur)
    x = tone(dur, f, f * 0.985, decay, WOOD)
    return fade(x + bite * band(rng.standard_normal(len(t)), 900, 4200) * np.exp(-t * 190), 0.0005, 0.03)


def splat(dur=0.30, weight=1.0, bright=1.0):
    """一口汁：低低一团，上面是黏着的水声和几粒小泡。"""
    t = secs(dur)
    low = tone(dur, 170 / weight, 62 / weight, 13.0)
    wet = sweep(dur, 1500 * bright, 380 * bright, 1.0) * np.exp(-t * 15) * (0.6 + 0.4 * np.sin(2 * np.pi * (34 * t - 30 * t * t)))
    out = 0.8 * low + 1.5 * wet
    for _ in range(round(9 * bright)):
        add(out, bubble(rng.uniform(500, 1500) * bright, 0.05, 1.7, 45), rng.uniform(0.02, dur * 0.7), 0.16)
    return fade(out, 0.001, 0.08)


def add(out, x, at=0.0, gain=1.0):
    i = round(at * RATE)
    n = min(len(x), len(out) - i)
    if n > 0:
        out[i:i + n] += gain * x[:n]


def mix(dur, *layers):
    out = np.zeros(round(dur * RATE))
    for x, at, gain in layers:
        add(out, x, at, gain)
    return out


def swell(dur, power=2.0, hold=0.0, drop=0.035):
    """蓄力的响度：越来越响，出手前收住。"""
    t = secs(dur) / dur
    y = 0.12 + 0.88 * t ** power
    y[-round(drop * RATE):] *= np.linspace(1, 0, round(drop * RATE))
    return y


def ticks(n):
    return n * TICK


def loop(x, cross=0.4):
    """首尾交叠，循环时听不出接缝。"""
    n = round(cross * RATE)
    k = np.linspace(0, np.pi / 2, n)
    y = x[n:].copy()
    y[-n:] = y[-n:] * np.cos(k) + x[:n] * np.sin(k)
    return y


def spread(dur, count, make_one, power=1.0, gain=0.3, head=0.0):
    out = np.zeros(round(dur * RATE))
    for i in range(count):
        p = (i / max(count - 1, 1)) ** power
        add(out, make_one(p), head + p * (dur - head) * 0.93, gain * (0.5 + 0.5 * p))
    return out


# --- 芒果 -----------------------------------------------------------------

def mango_wind(dur, top=1.0):
    t = secs(dur)
    whirl = sweep(dur, 1700, 5200 * top, 1.6) * (0.55 + 0.45 * np.sin(2 * np.pi * (7 * t + 11 * t * t / dur)))
    out = 0.8 * whirl * swell(dur, 1.6)
    for i, f in enumerate((1047, 1319, 1760)):
        add(out, tone(0.22, f * top, f * top * 1.01, 15, GLASS), dur * (0.08 + 0.34 * i), 0.20 + 0.10 * i)
    return out


def mango():
    yield "mango_slices_wind", -20, mango_wind(ticks(42))
    yield "mango_row_wind", -19, mix(ticks(46), (mango_wind(ticks(46), 0.84), 0, 1.0), (take("slide/panel", 1, 1.3, 0.5, low=700), 0.05, 0.25))
    for i, s in enumerate((1, 2)):
        yield f"mango_slices_{i + 1}", -15, mix(0.46, (take("whoosh_fast/crisp", s, 1.1, 0.32), 0, 0.9), (splat(0.22, 0.7, 1.7), 0.01, 0.45), (tone(0.3, 1980 - 120 * i, None, 13, GLASS), 0, 0.22))
    yield "mango_row_1", -14, mix(0.8, (take("whoosh_big/cape", 1, 1.15, 0.7), 0, 1.0), (splat(0.3, 0.8, 1.5), 0.02, 0.4), (sweep(0.6, 5200, 1500, 1.4) * np.exp(-secs(0.6) * 5), 0, 0.6))
    # 转到最远停一下，再转身回来。
    t = secs(0.42)
    yield "mango_turn_1", -20, fade(sweep(0.42, 2400, 5600, 2.0) * np.sin(np.pi * t / 0.42) * (0.5 + 0.5 * np.sin(2 * np.pi * 26 * t)), 0.02, 0.1)
    yield "mango_catch_1", -18, mix(0.26, (splat(0.2, 0.7, 1.6), 0, 0.7), (tone(0.24, 1568, None, 16, GLASS), 0.0, 0.25))
    dur = ticks(62)
    t = secs(dur)
    pad = sum(np.sin(2 * np.pi * f * t + i) for i, f in enumerate((784, 1175, 1568, 2349))) * 0.10
    yield "mango_guard_wind", -21, (pad * (0.7 + 0.3 * np.sin(2 * np.pi * (3 * t + 5 * t * t))) + 0.35 * sweep(dur, 2600, 6500, 2.0)) * swell(dur, 1.5)
    yield "mango_guard_1", -14, mix(1.1, (tone(1.1, 1175, None, 3.6, GLASS), 0, 0.5), (tone(1.0, 1760, None, 4.4, GLASS), 0.03, 0.35), (take("glass/set", 2, 0.9), 0, 0.5), (tone(0.2, 190, 90, 16), 0, 0.6))
    dur = ticks(56)
    out = np.zeros(round(dur * RATE))
    for i in range(12):
        p = 1 - (1 - i / 12) ** 1.7
        add(out, take("note/kalimba", 1 + i % 2, 1.0 + 0.5 * p, 0.16), p * dur * 0.94, 0.25 + 0.5 * p)
    yield "mango_encore_wind", -20, out * swell(dur, 0.8) + 0.5 * mango_wind(dur, 1.1)
    for i, f in enumerate((1318, 1568)):
        yield f"mango_beat_{i + 1}", -15, mix(0.55, (tone(0.5, f, None, 8, GLASS), 0, 0.45), (take("tock/glass", 1 + i, 1.0), 0, 0.5), (tone(0.22, 150, 66, 15), 0, 0.8), (splat(0.2, 0.8, 1.6), 0, 0.25))
    yield "mango_pop_1", -18, mix(0.22, (splat(0.2, 0.7, 1.7), 0, 0.9), (tone(0.15, 2093, None, 24, GLASS), 0, 0.2))


# --- 鱼籽 -----------------------------------------------------------------

def gurgle(dur, f0, f1, count, power=0.75):
    return spread(dur, count, lambda p: bubble(f0 * (f1 / f0) ** p * rng.uniform(0.92, 1.08), 0.085, 1.6, 24), power, 0.8)


def roe():
    yield "roe_string_wind", -20, gurgle(ticks(36), 260, 900, 9) * swell(ticks(36), 0.8)
    yield "roe_spray_wind", -19, mix(ticks(28), (gurgle(ticks(28), 420, 1250, 9), 0, 1.0), (sweep(ticks(28), 500, 1700, 1.2) * swell(ticks(28), 1.6), 0, 0.3))
    for i, f in enumerate((430, 500, 570)):
        yield f"roe_shot_{i + 1}", -16, mix(0.2, (bubble(f, 0.14, 2.1, 19), 0, 1.0), (take("pop/mouth", 1 + i, 1.0 + 0.1 * i, 0.16), 0, 0.5))
    yield "roe_spray_1", -14, mix(0.42, *[(bubble(rng.uniform(420, 1000), 0.11, 1.9, 22), 0.012 * k, 0.55) for k in range(8)], (take("whoosh/airy", 1, 1.3, 0.35), 0, 0.5))
    # 在两手之间越搓越大：泡泡越来越沉，搓得越来越急。
    dur = ticks(98)
    t = secs(dur)
    p = t / dur
    rub = sweep(dur, 1300, 330, 1.1) * (0.35 + 0.65 * np.maximum(0, np.sin(2 * np.pi * (2.6 * t + 1.7 * t * t))) ** 1.5)
    body = np.sin(2 * np.pi * np.cumsum(330 * (125 / 330) ** p * (1 + 0.10 * np.sin(2 * np.pi * (2.6 * t + 1.7 * t * t)))) / RATE)
    yield "roe_big_wind", -19, (0.9 * rub + 0.5 * body * (0.4 + 0.6 * p)) * swell(dur, 0.9)
    yield "roe_big_1", -13, mix(0.6, (bubble(150, 0.4, 2.4, 8), 0, 1.0), (take("whoosh_big/thump", 1, 1.0, 0.55), 0, 0.7), (splat(0.3, 1.3, 0.9), 0, 0.3))
    # 追人时的底声，越快音越高，由程序改速度。
    n = 1.6
    t = secs(n + 0.3)
    chase = np.sin(2 * np.pi * np.cumsum(165 * (1 + 0.16 * np.sin(2 * np.pi * 5 * t))) / RATE) * (0.55 + 0.45 * np.sin(2 * np.pi * 5 * t + 1.0))
    yield "roe_chase_loop", -22, loop(0.8 * chase + 0.55 * sweep(n + 0.3, 520, 560, 1.4) * (0.6 + 0.4 * np.sin(2 * np.pi * 10 * t)), 0.3)
    yield "roe_burst_1", -12, mix(0.95, (splat(0.5, 1.5, 1.0), 0, 1.0), (take("splash/small", 1, 0.9, 0.8), 0.01, 0.55), (bubble(120, 0.3, 0.55, 9), 0, 0.9), (gurgle(0.45, 1100, 380, 12, 1.0), 0.10, 0.4))
    for i in range(2):
        yield f"roe_pop_{i + 1}", -19, mix(0.14, (bubble(720 + 130 * i, 0.09, 1.7, 34), 0, 1.0), (take("pop/bubble", 2 + i, 1.2, 0.12), 0, 0.4))
    dur = ticks(40)
    yield "roe_shades_wind", -19, mix(dur, (take("crisp_packet/rustle", 1, 0.8, dur, low=500) * np.pad(swell(min(dur, 0.6), 1.0), (0, 10 ** 6))[:round(dur * RATE)][:len(take("crisp_packet/rustle", 1, 0.8, dur, low=500))], 0, 0.8), (gurgle(dur, 300, 620, 6), 0, 0.45))
    yield "roe_smoke_1", -16, mix(0.7, (take("paper/rip", 1, 1.15, 0.35, low=400), 0, 0.6), (take("whoosh_fast/sleeve", 1, 0.9, 0.5), 0, 0.8), (bubble(300, 0.2, 2.6, 12), 0.03, 0.8))
    yield "roe_star_1", -17, mix(0.3, *[(bubble(f, 0.12, 1.8, 20), 0.022 * k, 0.8) for k, f in enumerate((520, 660, 830))])


# --- 鳗鱼 -----------------------------------------------------------------

def slick(dur, f0, f1, wobble=9.0):
    """酱被抹开：窄一点的噪声来回扭。"""
    t = secs(dur)
    return sweep(dur, f0, f1, 1.9) * (0.62 + 0.38 * np.sin(2 * np.pi * wobble * t + 2.2 * np.sin(2 * np.pi * 3.1 * t)))


def sea(dur, seed=1, speed=1.0):
    x = take("waves/sand", seed, speed)
    x = np.tile(x, int(np.ceil(dur * RATE / len(x))) + 1)[:round(dur * RATE)]
    return x / (rms(x) + 1e-9) * 0.3


def drawback(dur):
    """浪往回抽：低处一直压着，沙沙声越收越高。"""
    return (0.9 * sweep(dur, 300, 1500, 0.9, 1.6) + 0.8 * sweep(dur, 90, 150, 1.4)) * swell(dur, 1.7)


def eel():
    dur = ticks(44)
    yield "eel_charge_wind", -19, 0.8 * drawback(dur) + 0.8 * slick(dur, 420, 1500, 8) * swell(dur, 1.2)
    dur = ticks(28)
    yield "eel_again_wind", -19, 0.7 * drawback(dur) + 0.9 * slick(dur, 600, 1900, 12) * swell(dur, 1.0)
    t = secs(1.25)
    yield "eel_charge_1", -13, fade(mix(1.25, (take("whoosh_big/gust", 1, 1.0, 1.2), 0, 0.8), (slick(1.25, 1500, 480, 13) * np.exp(-t * 1.7), 0, 1.1), (tone(0.35, 120, 60, 9), 0, 0.8), (take("splash/small", 2, 1.1, 0.7), 0, 0.35)), 0.001, 0.4)
    yield "eel_brake_1", -18, mix(0.5, (slick(0.5, 1900, 520, 17) * np.exp(-secs(0.5) * 6), 0, 1.0), (splat(0.25, 1.0, 1.0), 0.02, 0.4))
    yield "eel_crash_1", -11, mix(0.95, (take("land/heavy", 1, 0.9, 0.5), 0, 0.9), (take("plate/set", 1, 0.8, 0.5), 0.01, 0.5), (splat(0.55, 1.5, 0.9), 0.01, 1.0), (take("splash/small", 3, 0.85, 0.8), 0.03, 0.6))
    dur = 0.55
    yield "eel_rise_1", -18, mix(dur, (take("whoosh/pass", 1, 1.0, 0.5), 0, 0.6), (slick(dur, 380, 1500, 10) * np.sin(np.pi * secs(dur) / dur), 0, 0.9))
    # 从浪尖往下砸：越来越低地压下来，正好砸在落地那一步。
    dur = ticks(40)
    p = secs(dur) / dur
    fall = np.sin(2 * np.pi * np.cumsum(720 * (170 / 720) ** p) / RATE)
    yield "eel_fall_wind", -18, (0.35 * fall + 0.9 * sweep(dur, 2600, 500, 1.2)) * swell(dur, 1.1)
    yield "eel_slam_1", -11, mix(1.0, (take("splash/big", 1, 1.0, 0.95), 0, 0.9), (tone(0.4, 110, 45, 8), 0, 1.0), (splat(0.5, 1.5, 0.9), 0, 0.7))
    yield "eel_crescent_1", -16, mix(0.6, (take("swish/blade", 1, 0.75, 0.4), 0, 0.5), (slick(0.6, 1500, 600, 11) * np.exp(-secs(0.6) * 5), 0, 1.0))
    yield "eel_surge_wind", -17, drawback(ticks(56)) + 0.35 * sea(ticks(56), 1) * swell(ticks(56), 1.0)
    dur = 2.1
    t = secs(dur)
    yield "eel_surge_1", -11, fade(mix(dur, (take("waves/rocks", 1, 1.0, dur), 0, 0.9), (sweep(dur, 1500, 350, 0.8) * np.exp(-t * 1.8), 0, 1.0), (tone(0.7, 85, 42, 4.5), 0, 0.9)), 0.004, 0.7)
    dur = ticks(30)
    yield "eel_wave_wind", -18, drawback(dur) + 0.5 * slick(dur, 700, 1700, 10) * swell(dur, 1.0)
    yield "eel_wave_1", -14, fade(mix(1.0, (take("waves/pebbles", 2, 1.25, 1.0), 0, 0.8), (sweep(1.0, 1700, 420, 0.9) * np.exp(-secs(1.0) * 3.4), 0, 1.0)), 0.003, 0.4)
    x = 0.8 * sea(3.4, 1, 1.1) + 0.6 * slick(3.4, 700, 760, 5)
    yield "eel_surf_loop", -23, loop(x, 0.5)


# --- 牛油果 ---------------------------------------------------------------

def cream(dur, f0=150, f1=95):
    """厚厚一团奶油被攥住：低，闷，慢慢地扭。"""
    t = secs(dur)
    return 0.7 * tone(dur, f0, f1, 1.2) * (0.6 + 0.4 * np.sin(2 * np.pi * 6 * t)) + 0.9 * sweep(dur, 260, 620, 1.3) * (0.5 + 0.5 * np.sin(2 * np.pi * (5 * t + 7 * t * t)))


def rolling(dur, f=340, first=7.0, last=26.0):
    """硬木果核在碗里转，越转越急。"""
    out = np.zeros(round(dur * RATE))
    at, k = 0.0, 0
    while at < dur * 0.95:
        p = at / dur
        add(out, knock(f * rng.uniform(0.94, 1.06), 0.09, 48, 0.25), at, 0.35 + 0.65 * p)
        at += 1 / (first + (last - first) * p)
        k += 1
    return out


def avocado():
    yield "avocado_bombs_wind", -17, cream(ticks(32), 130, 210) * swell(ticks(32), 1.0)
    for i in range(2):
        yield f"avocado_lob_{i + 1}", -16, mix(0.32, (bubble(135 + 20 * i, 0.2, 1.7, 13), 0, 1.0), (take("pro_pop/thup", 1 + i, 0.8, 0.25), 0, 0.7), (splat(0.2, 1.4, 0.6), 0, 0.4))
    dur = ticks(38)
    t = secs(dur)
    yield "avocado_fuse_wind", -18, mix(dur, (splat(0.2, 1.3, 0.7), 0, 0.7), (sweep(dur, 380, 1500, 2.0) * (0.4 + 0.6 * np.sin(2 * np.pi * (6 * t + 22 * t * t)) ** 2) * swell(dur, 1.4), 0, 0.9))
    for i in range(2):
        yield f"avocado_burst_{i + 1}", -12, mix(0.7, (splat(0.55, 1.7 - 0.15 * i, 0.75), 0, 1.0), (tone(0.35, 125, 48, 9), 0, 1.0), (take("splash/small", 4 + i, 0.75, 0.6, high=3500), 0.01, 0.4))
    yield "avocado_bowl_wind", -18, rolling(ticks(40)) + 0.3 * cream(ticks(40)) * swell(ticks(40), 1.0)
    yield "avocado_ride_wind", -16.5, rolling(ticks(30), 390, 9, 28) + 0.3 * cream(ticks(30)) * swell(ticks(30), 1.0)
    yield "avocado_bowl_1", -13, mix(0.6, (knock(210, 0.3, 14, 0.4), 0, 1.0), (take("hit/wood", 1, 0.8, 0.35), 0, 0.6), (rolling(0.6, 260, 22, 10)[::1] * np.exp(-secs(0.6) * 4), 0.06, 0.6))
    for i, f in enumerate((290, 330, 372)):
        yield f"avocado_knock_{i + 1}", -15, mix(0.28, (knock(f, 0.26, 20, 0.5), 0, 1.0), (take("tock/wood", 1 + i, 0.9, 0.2), 0, 0.5), (tone(0.12, 120, 70, 24), 0, 0.4))
    yield "avocado_break_1", -14, mix(0.6, (take("twigs/snap", 1, 0.8, 0.4), 0, 0.8), (knock(250, 0.2, 20), 0, 0.8), *[(knock(rng.uniform(500, 1100), 0.06, 60), 0.05 + 0.035 * k, 0.35) for k in range(8)])
    dur = ticks(46)
    t = secs(dur)
    yield "avocado_duel_wind", -17, 0.8 * rolling(dur, 235, 5, 21) + (0.7 * cream(dur, 90, 150) + 0.6 * sweep(dur, 160, 700, 1.2)) * swell(dur, 1.4)
    yield "avocado_duel_1", -11, mix(0.75, (knock(150, 0.45, 9, 0.5), 0, 1.0), (take("whoosh_big/thump_deep", 1, 1.1, 0.7), 0, 0.8), (take("hit/wood", 2, 0.7, 0.4), 0, 0.6))
    # 对攻：玩家打回去是清脆的棒球一击，它挡回来是沉一点的木桩。每个来回由程序往上提音。
    yield "avocado_return_1", -11, mix(0.5, (knock(560, 0.3, 15, 0.8), 0, 1.0), (knock(1130, 0.12, 40, 0.6), 0, 0.5), (tone(0.2, 170, 80, 15), 0, 0.8), (tone(0.35, 2240, None, 14, GLASS), 0, 0.12))
    yield "avocado_parry_1", -12, mix(0.5, (knock(330, 0.35, 12, 0.7), 0, 1.0), (tone(0.25, 130, 66, 12), 0, 0.9), (splat(0.2, 1.4, 0.7), 0, 0.3))
    yield "avocado_core_1", -9, mix(1.3, (take("hit/wood", 3, 0.6, 0.6), 0, 0.9), (tone(0.8, 95, 38, 4.5), 0, 1.1), (splat(0.8, 1.8, 0.9), 0.01, 0.9), (take("tree/fall", 1, 1.3, 0.9), 0.03, 0.4), *[(knock(rng.uniform(380, 900), 0.08, 45), 0.12 + 0.05 * k, 0.35) for k in range(9)])


# --- 四只都有的 -----------------------------------------------------------

def common():
    yield "hop_1", -17, mix(0.5, (bubble(210, 0.22, 2.5, 10), 0, 0.8), (take("whoosh_fast/tight", 1, 0.95, 0.42), 0.02, 0.8))
    yield "land_1", -14, mix(0.42, (tone(0.25, 140, 62, 14), 0, 1.0), (take("land/soft", 1, 1.0, 0.35), 0, 0.6), (splat(0.16, 1.2, 0.7), 0, 0.35))
    # 坐进带子：碟子磕在钢片上。
    yield "seat_1", -15, mix(0.55, (take("plate/set", 2, 1.0, 0.4), 0, 0.8), (tone(0.4, 620, None, 11, STEEL), 0, 0.3), (tone(0.16, 130, 70, 18), 0, 0.7))
    yield "dome_shut_1", -14, mix(0.9, (tone(0.9, 932, None, 5.0, GLASS), 0, 0.45), (take("glass/set", 1, 0.8, 0.5), 0, 0.7), (tone(0.15, 210, 110, 20), 0, 0.7))
    yield "dome_open_1", -16, mix(0.85, (tone(0.8, 1245, 1270, 5.2, GLASS), 0.03, 0.35), (sweep(0.4, 1500, 6000, 1.6) * np.sin(np.pi * secs(0.4) / 0.4), 0, 0.6), (take("whoosh_fast/crisp", 3, 0.95, 0.35), 0, 0.45))
    for i, f in enumerate((1480, 1661)):
        # 打在罩子上：听着就知道没打动。
        yield f"dome_hit_{i + 1}", -17, mix(0.5, (tone(0.5, f, None, 9, GLASS), 0, 0.55), (take("glass/tap", 1 + i, 0.8, 0.3), 0, 0.6), (tone(0.08, 260, 170, 30), 0, 0.4))
    yield "topping_1", -12, mix(0.75, (take("paper/tear", 1, 1.3, 0.3, low=600), 0, 0.35), (splat(0.4, 1.0, 1.4), 0.05, 1.0), (bubble(520, 0.3, 0.42, 8), 0.02, 0.7), (tone(0.2, 180, 80, 14), 0.05, 0.6))
    yield "broken_1", -11, mix(0.9, (take("plate/break", 1, 1.0, 0.6), 0, 0.55), (tone(0.4, 160, 52, 8), 0, 1.0), (take("hit/crit", 1, 0.9, 0.5), 0, 0.6), (splat(0.3, 1.2, 1.0), 0.02, 0.5))
    # 晕：两颗小铃绕着头转。
    dur = 1.7
    t = secs(dur)
    ring = np.zeros(len(t))
    for i in range(9):
        add(ring, tone(0.3, (1397, 1760)[i % 2] * (1 - 0.012 * i), None, 11, GLASS), 0.19 * i, 0.55 * (1 - 0.07 * i))
    yield "dizzy_1", -20, ring + 0.10 * np.sin(2 * np.pi * np.cumsum(620 + 90 * np.sin(2 * np.pi * 2.6 * t)) / RATE) * np.exp(-t * 1.2)
    dur = ticks(84)
    p = secs(dur) / dur
    x = take("fire/small", 1)
    x = np.tile(x, 8)[:round(dur * RATE)]
    x = x / (rms(x) + 1e-9) * 0.3
    growl = np.sin(2 * np.pi * np.cumsum(58 * (2.6 ** p) * (1 + 0.05 * np.sin(2 * np.pi * 19 * secs(dur)))) / RATE)
    yield "rage_wind", -16, (0.8 * x + 0.8 * sweep(dur, 180, 2600, 0.9, 1.3) + 0.45 * growl) * swell(dur, 1.8)
    yield "rage_1", -9, fade(mix(1.6, (take("fire/whoosh", 1, 0.9, 1.4), 0, 1.0), (tone(0.8, 105, 36, 4.0), 0, 1.0), (sweep(1.3, 3200, 260, 0.8) * np.exp(-secs(1.3) * 3.2), 0, 0.9)), 0.001, 0.5)
    x = np.tile(take("fire/small", 2), 6)[:round(4.6 * RATE)]
    yield "fire_loop", -25, loop(x / (rms(x) + 1e-9) * 0.3 + 0.10 * sweep(4.6, 190, 200, 1.0), 0.6)
    # 打飞：先是结结实实一下，再是越飞越高的一条弧，最后叮的一亮。
    dur = 1.15
    p = secs(dur) / dur
    arc = np.sin(2 * np.pi * np.cumsum(420 * (3.6 ** (p ** 0.8)) * (1 + 0.02 * np.sin(2 * np.pi * 17 * secs(dur)))) / RATE) * (1 - p) ** 0.7
    yield "thrown_1", -10, mix(1.35, (take("hit/punch", 1, 0.8, 0.4), 0, 1.0), (tone(0.35, 150, 45, 8), 0, 1.0), (take("hit/crit", 2, 0.9, 0.4), 0, 0.5), (take("whoosh/long", 1, 1.0, 1.1), 0.09, 0.5), (arc, 0.09, 0.16))
    yield "twinkle_1", -20, mix(0.9, (tone(0.8, 2637, None, 5.5, GLASS), 0, 0.5), (tone(0.7, 3951, None, 7, GLASS), 0.05, 0.3))
    # 绕场：带子提速、一圈一圈地跑、停下来。
    dur = 0.9
    t = secs(dur)
    chug = np.maximum(0, np.sin(2 * np.pi * (5 * t + 11 * t * t))) ** 3
    yield "ride_1", -15, mix(dur, (sweep(dur, 260, 1500, 1.1) * swell(dur, 0.8, drop=0.15), 0, 0.8), (band(rng.standard_normal(len(t)), 900, 3800) * chug * 0.6, 0, 0.6), (tone(dur, 90, 210, 0.6), 0, 0.5))
    yield "ride_over_1", -15, mix(0.85, (sweep(0.8, 1700, 230, 1.2), 0, 0.7), (tone(0.8, 1300, 420, 3.5, STEEL), 0, 0.16), (tone(0.2, 120, 60, 14), 0.55, 0.9), (take("plate/set", 3, 0.9, 0.3), 0.55, 0.5))
    t = secs(2.4)
    chug = np.maximum(0, np.sin(2 * np.pi * 15 * t)) ** 3
    yield "ride_loop", -23, loop(0.6 * band(rng.standard_normal(len(t)), 700, 3200) * (0.25 + chug) + 0.55 * band(rng.standard_normal(len(t)), 90, 340) * (0.6 + 0.4 * chug) + 0.05 * np.sin(2 * np.pi * 118 * t), 0.4)


# --- 店里和演出 -----------------------------------------------------------

def shop():
    t = secs(5.0)
    slat = np.maximum(0, np.sin(2 * np.pi * 3.4 * t)) ** 10
    yield "belt_loop", -30, loop(0.5 * band(rng.standard_normal(len(t)), 1500, 4200) * (0.10 + slat) + 0.04 * np.sin(2 * np.pi * 96 * t) + 0.30 * band(rng.standard_normal(len(t)), 110, 420), 0.6)
    x = np.zeros(round(6.4 * RATE))
    for _ in range(74):
        add(x, bubble(rng.uniform(420, 1300), 0.07, rng.uniform(1.3, 1.9), 34), rng.uniform(0, 6.2), rng.uniform(0.15, 0.6))
    y = take("stream/trickle", 1)
    y = np.tile(y, 6)[:len(x)]
    yield "tank_loop", -28, loop(x + 0.35 * y / (rms(y) + 1e-9) * 0.3 + 0.25 * np.sin(2 * np.pi * 100 * secs(6.4)) * 0.2, 0.6)
    yield "shutter_down_1", -14, mix(0.95, (take("garage_door/open", 1, 1.5, 0.66), 0, 0.8), (band(noise(0.6), 700, 4200) * np.maximum(0, np.sin(2 * np.pi * (14 * secs(0.6) + 14 * secs(0.6) ** 2))) ** 2, 0, 0.6), (tone(0.35, 92, 46, 9), 0.60, 1.2), (tone(0.35, 410, None, 13, STEEL), 0.60, 0.5))
    yield "shutter_up_1", -17, mix(1.25, (take("garage_door/open", 2, 1.2, 1.1), 0, 0.8), (band(noise(1.1), 700, 3800) * np.maximum(0, np.sin(2 * np.pi * (18 * secs(1.1) - 4 * secs(1.1) ** 2))) ** 2, 0, 0.45), (tone(0.2, 520, None, 18, STEEL), 1.05, 0.35))
    # 石英台那段活板升起、沉下。
    yield "flap_1", -17, mix(0.75, (sweep(0.5, 180, 420, 1.2), 0, 0.7), (take("slide/panel", 2, 0.75, 0.5), 0, 0.4), (tone(0.25, 105, 58, 12), 0.50, 1.1), (knock(300, 0.12, 34), 0.50, 0.3))
    # 店里的灯：厚实的开关一拍，灯管轻轻一嗡。
    for i in range(2):
        t = secs(0.5)
        yield f"lamp_{i + 1}", -17, mix(0.5, (take("switch/industrial", 1 + i, 0.9, 0.25), 0, 0.9), (tone(0.12, 170, 90, 26), 0, 0.8), ((np.sin(2 * np.pi * 200 * t) + 0.5 * np.sin(2 * np.pi * 400 * t)) * np.exp(-t * 9), 0.01, 0.15))
    yield "slide_in_1", -17, fade(mix(1.35, (sweep(1.35, 1900, 520, 1.0) * np.exp(-secs(1.35) * 1.5), 0, 0.8), (band(noise(1.35), 1200, 4200) * np.maximum(0, np.sin(2 * np.pi * (17 * secs(1.35) - 5.6 * secs(1.35) ** 2))) ** 4, 0, 0.5), (take("glass/clink", 1, 0.9, 0.4), 1.16, 0.4)), 0.05, 0.2)
    # 四只一起亮相：四种材质叠成一下。
    yield "pose_1", -11, mix(1.3, (tone(1.2, 1175, None, 4.2, GLASS), 0, 0.35), (tone(1.1, 1760, None, 4.8, GLASS), 0.012, 0.25), (knock(262, 0.3, 14, 0.6), 0, 0.8), (bubble(330, 0.2, 2.2, 13), 0.01, 0.7), (splat(0.4, 1.2, 1.1), 0, 0.5), (tone(0.4, 120, 50, 8), 0, 1.0), (take("sparkle/burst", 1, 1.0, 1.0), 0.03, 0.25))
    # 亮相前各自掀盖时应一声：芒果叮、鱼籽啵、鳗鱼哗、牛油果咚。
    yield "hello_mango_1", -17, mix(0.4, (tone(0.4, 1568, None, 9, GLASS), 0, 0.5), (splat(0.16, 0.7, 1.7), 0, 0.3))
    yield "hello_roe_1", -17, mix(0.3, (bubble(420, 0.12, 2.0, 18), 0, 0.9), (bubble(640, 0.12, 2.0, 18), 0.08, 0.8))
    yield "hello_eel_1", -17, slick(0.42, 500, 1700, 11) * np.sin(np.pi * secs(0.42) / 0.42)
    yield "hello_avocado_1", -16, mix(0.3, (knock(240, 0.2, 20, 0.5), 0, 0.9), (knock(300, 0.2, 22, 0.5), 0.09, 0.7))
    yield "crouch_1", -20, mix(0.24, (tone(0.24, 300, 150, 7), 0, 0.6), (sweep(0.24, 700, 300, 1.2) * swell(0.24, 0.6), 0, 0.5))
    # 展示柜一格亮起来，吃空的碟子落进去转两圈。
    dish = np.zeros(round(1.0 * RATE))
    at, gap = 0.0, 0.13
    while at < 0.75 and gap > 0.02:
        add(dish, tone(0.12, 1720 * rng.uniform(0.98, 1.02), None, 32, STEEL), at, 0.5 * gap / 0.13 + 0.1)
        at += gap
        gap *= 0.80
    yield "case_1", -18, mix(1.3, (take("switch/lamp", 1, 1.0, 0.15), 0, 0.5), (take("plate/set", 4, 1.1, 0.3), 0.22, 0.7), (dish, 0.24, 0.45), (tone(0.9, 1397, None, 5, GLASS), 0.02, 0.18))
    # 打赢：一串杯碟轻碰着往上走，最后灯全亮。不成旋律。
    out = np.zeros(round(2.4 * RATE))
    for i, f in enumerate((784, 988, 1175, 1568, 1976)):
        add(out, tone(1.2, f, None, 3.6, GLASS), 0.11 * i, 0.28)
        add(out, take("glass/clink", 1 + i % 3, 0.9 + 0.06 * i, 0.3), 0.11 * i, 0.22)
    add(out, take("sparkle/magic", 1, 1.0, 1.5), 0.5, 0.22)
    add(out, tone(0.6, 130, 65, 5), 0.0, 0.6)
    yield "won_1", -13, out


def master(x, db):
    x = x - x.mean()
    x = cut(x, 32)
    gain = 10 ** (db / 20) / (rms(x) + 1e-9)
    for _ in range(4):
        y = 0.84 * np.tanh(x * gain / 0.84)
        gain *= 10 ** (db / 20) / (rms(y) + 1e-9)
    return y


current = ""


def run():
    global current
    EXPORT.mkdir(parents=True, exist_ok=True)
    licenses, assets = [], []
    project = Path(__file__).resolve().relative_to(ROOT).as_posix()
    for group in (mango, roe, eel, avocado, common, shop):
        rows = group()
        while True:
            used.pop("", None)
            current = ""
            row = next(rows, None)
            if row is None:
                break
            name, db, x = row
            sources = sorted(set(used.pop("", [])))
            y = master(x, db)
            if not name.endswith("_loop"):
                y = fade(y, 0.0005, 0.012)
                y[0] = y[-1] = 0
            path = EXPORT / f"{name}.wav"
            sf.write(path, y, RATE, subtype="PCM_16")
            peak = np.abs(y).max()
            assert 0.01 < peak < 0.85, (name, peak)
            print(f"{name:22} {len(y) / RATE:5.2f}s  峰 {20 * np.log10(peak):6.1f}  响 {20 * np.log10(rms(y)):6.1f}  {' '.join(sources)}")
            asset = "SFX-SUSHI-" + name.upper().replace("_", "-")
            licenses.append([asset, path.name, "", "Turkon", "Original synthesis" + ("; CC0 1.0 source models" if sources else ""), "Yes", "No", "Yes", "2026-12-31",
                             (f"Earshot {RENDERER[:7]} " + " ".join(sources) + "; " if sources else "") + "Turkon offline synthesis"])
            assets.append([asset, "SFX", project, project, path.relative_to(ROOT).as_posix(), RATE, 1, "PCM16 WAV", round(len(y) / RATE, 5), asset, "TechnicalOnly", "Preview", ""])
    update_manifest(ROOT / "production/manifests/audio_manifest.csv", assets)
    update_manifest(Path(__file__).with_name("audio_license_manifest.csv"), licenses)


if __name__ == "__main__":
    run()
