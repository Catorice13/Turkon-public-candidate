"""泗寿司战斗曲的乐队：真的七弦电吉他、真的摇滚鼓组，加上失真箱头和箱体的模拟。
时间单位是十六分音符。跑它要带 numpy、scipy、soundfile 的 Python，见 README。"""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "qingtuan"))
from sf2 import SR, SoundFont  # noqa: E402

REF = Path("C:/Turkon/reference")
RNG = np.random.default_rng(4)


# ---- 滤波和响度 ----
def db(x):
    return 10 ** (x / 20)


def cut(x, lo=None, hi=None, order=2):
    if lo:
        x = signal.sosfilt(signal.butter(order, lo, "high", fs=SR, output="sos"), x)
    if hi:
        x = signal.sosfilt(signal.butter(order, hi, fs=SR, output="sos"), x)
    return x


def bell(x, f, gain, q=1.0):
    """某个频率附近抬高或压低几分贝。"""
    a, w = 10 ** (gain / 40), 2 * np.pi * f / SR
    k = np.sin(w) / (2 * q)
    b = np.array([1 + k * a, -2 * np.cos(w), 1 - k * a])
    c = np.array([1 + k / a, -2 * np.cos(w), 1 - k / a])
    return signal.lfilter(b / c[0], c / c[0], x)


def loud(x):
    """响的那些时候有多响（分贝），安静的地方不算。"""
    m = x.mean(0) if x.ndim > 1 else x
    m = cut(m, 100)
    n = len(m) // 4410
    r = np.sqrt((m[:n * 4410].reshape(n, -1) ** 2).mean(1))
    r = r[r > r.max() * 0.15]
    return 20 * np.log10(np.sqrt((r ** 2).mean()) + 1e-9)


def squeeze(x, thresh, ratio, fast=0.004, slow=0.12, make=0.0):
    """压缩：响的压下来，听起来更厚实、更黏。"""
    e = np.abs(x).max(0)[::32]
    a, r = np.exp(-32 / SR / fast), np.exp(-32 / SR / slow)
    y, out = 0.0, np.empty(len(e))
    for i, v in enumerate(e.tolist()):
        k = a if v > y else r
        y = k * y + (1 - k) * v
        out[i] = y
    over = np.maximum(0, 20 * np.log10(out + 1e-9) - thresh)
    gain = np.interp(np.arange(x.shape[1]), np.arange(len(e)) * 32, -over * (1 - 1 / ratio) + make)
    return x * db(gain)


def ceiling(x, top=0.89, ahead=0.004, back=0.09):
    """限幅：提前几毫秒把音量按下去，再慢慢放回来，不削顶。"""
    size = int(ahead * SR)
    need = np.minimum(1, top / np.maximum(np.abs(x).max(0), 1e-9))
    need = np.min(np.lib.stride_tricks.sliding_window_view(np.pad(need, (size, size), mode="edge"), 2 * size + 1), 1)
    block = need[:len(need) // 16 * 16].reshape(-1, 16).min(1)
    k, y, out = np.exp(-16 / SR / back), 1.0, np.empty(len(block))
    for i, v in enumerate(block.tolist()):
        y = min(v, 1 - (1 - y) * k)
        out[i] = y
    gain = np.interp(np.arange(x.shape[1]), np.arange(len(block)) * 16 + 8, out)
    gain = np.convolve(np.pad(gain, (size // 2, size - size // 2 - 1), mode="edge"), np.ones(size) / size, "valid")
    y = x * np.minimum(gain[:x.shape[1]], 1)
    return np.clip(y, -0.98, 0.98), 20 * np.log10(gain.min())


def shape(points, n=4096, rough=0.0, seed=0):
    """按几个频率点上的分贝做出一个最小相位的箱体响应。"""
    f = np.fft.rfftfreq(n, 1 / SR)
    x, y = zip(*points)
    g = np.interp(np.log(np.maximum(f, 20)), np.log(x), y)
    if rough:
        rng = np.random.default_rng(seed)
        knots = np.geomspace(150, 9000, 26)
        g += np.interp(np.log(np.maximum(f, 20)), np.log(knots), rng.normal(0, rough, 26))
    c = np.fft.irfft(g / 20 * np.log(10), n)
    c[1:n // 2] *= 2
    c[n // 2 + 1:] = 0
    h = np.fft.irfft(np.exp(np.fft.rfft(c)), n)
    return h[:2048] * np.hanning(4096)[2048:]


def hall(sec, dark=5000, seed=1, pre=0.012):
    """一间屋子的回声，左右不一样。"""
    rng = np.random.default_rng(seed)
    n = int(sec * 1.3 * SR)
    t = np.arange(n) / SR
    out = np.zeros((2, n + int(pre * SR)))
    for c in range(2):
        tail = rng.standard_normal(n) * 10 ** (-3 * t / sec)
        tail = 0.55 * cut(tail, 250, dark) + 0.45 * cut(tail, 250, dark * 0.45) * 1.6
        tail *= np.clip(t / 0.02, 0.15, 1)
        for d in rng.uniform(0.004, 0.045, 9):
            tail[int(d * SR)] += rng.choice([-1, 1]) * 9 * (0.05 - d) / 0.05
        out[c, int(pre * SR):] = tail
    return out / np.sqrt((out ** 2).sum(1, keepdims=True))


def wet(x, room):
    return np.stack([signal.fftconvolve(x[c], room[c])[:x.shape[1]] for c in range(2)])


# ---- 吉他 ----
CAB = ((20, -40), (60, -16), (85, -3), (115, 3), (170, 1.5), (300, 1.5), (480, -0.5), (800, -0.5), (1300, 1), (2200, 3.5), (3300, 4.5), (4300, 2),
       (5400, -6), (7000, -18), (10000, -40), (20000, -70))


def amp(di, drive=30.0, seed=0, tight=110, mids=0.0):
    """高增益箱头：先收紧低音、顶一下中频，再连推三级，最后过箱体。四倍采样算，免得刮耳朵。"""
    x = cut(di, tight)
    x = x + 0.9 * cut(x, 500, 1100, 1)
    x = x / (np.percentile(np.abs(x[np.abs(x) > 1e-5]), 95) + 1e-9) * 0.25
    x = signal.resample_poly(x, 4, 1)
    hp = signal.butter(1, 90, "high", fs=4 * SR, output="sos")
    lp = signal.butter(1, 7500, fs=4 * SR, output="sos")
    x = np.tanh(x * drive * 0.25 + 0.12) - np.tanh(0.12)
    x = signal.sosfilt(lp, signal.sosfilt(hp, x))
    x = np.tanh(x * drive * 0.12 - 0.18) + np.tanh(0.18)
    x = signal.sosfilt(lp, signal.sosfilt(hp, x))
    x = np.tanh(x * 2.2)
    x = signal.resample_poly(x, 1, 4)[:len(di)]
    x = bell(bell(x, 560, -1.5 + mids, 0.8), 2600, 2.0, 0.9)
    return signal.fftconvolve(x, shape(CAB, rough=1.4, seed=seed))[:len(di)]


class Song:
    def __init__(self, bpm, bars, font):
        self.step = 60 / bpm / 4  # 一个十六分音符多少秒
        self.n = int((bars * 16 * self.step + 4) * SR)
        self.bus, self.font, self.cache = {}, font, {}
        self.notes = []

    def add(self, bus, at, x, gain=1.0, pan=0.0, late=0.0):
        """at 是第几个十六分音符，pan 从 -1 到 1。"""
        to = self.bus.setdefault(bus, np.zeros((2, self.n), np.float32))
        if x.ndim == 1:
            x = np.stack([x, x])
        a = int(round((at * self.step + late) * SR))
        if a < 0:
            x, a = x[:, -a:], 0
        b = min(a + x.shape[1], self.n)
        if b > a:
            to[0, a:b] += x[0, :b - a] * gain * np.sqrt(min(1, 1 - pan))
            to[1, a:b] += x[1, :b - a] * gain * np.sqrt(min(1, 1 + pan))

    def sf(self, bus, voice, at, key, d, vel=100, pan=0.0, tail=0.15, late=0.0, bend=None):
        """音色库里的乐器。先量准不准再放。"""
        k = (voice, key, round(d, 3), vel, tail)
        if k not in self.cache or bend is not None:
            off = self.tuned(voice, key)
            line = np.full(int(d * self.step * SR) + 1, off)
            if bend is not None:
                line += bend(np.arange(len(line)) / SR)
            self.cache[k] = self.font.note(voice[0], voice[1], key, vel, d * self.step, line, tail)
        self.add(bus, at, self.cache[k], 1.0, pan, late)

    def tuned(self, voice, key):
        if voice[0] == 128:
            return 0.0
        k = ("tune", voice, key)
        if k not in self.cache:
            x = self.font.note(voice[0], voice[1], key, 100, 0.8, None, 0.1).mean(0)[int(0.06 * SR):int(0.7 * SR)]
            self.cache[k] = -drift(x, key)
        return self.cache[k]


def drift(x, key):
    """一个音偏了多少个半音，只在上下半个音里找。"""
    n = 1 << 18
    f = np.fft.rfftfreq(n, 1 / SR)
    p = np.abs(np.fft.rfft(x * np.hanning(len(x)), n)) ** 2
    base = 440 * 2 ** ((key - 69) / 12)
    # 前四个谐波一起投票，比只看一根准
    tries = np.arange(-0.5, 0.501, 0.01)
    score = [sum(np.interp(base * h * 2 ** (c / 12), f, p) ** 0.5 for h in (1, 2, 3, 4)) for c in tries]
    return float(tries[int(np.argmax(score))])


# ---- 鼓 ----
OWN = {"KdrumL": ("KdrumL", "Trigger"), "KdrumR": ("KdrumR", "Trigger"), "Snare": ("Snare_top", "Snare_bottom"), "HihatClosed": ("Hihat",), "HihatOpen": ("Hihat",),
       "RideL": ("RideL",), "RideLBell": ("RideL",), "Tom1": ("Tom1",), "Tom2": ("Tom2",), "Tom3": ("Tom3",), "Tom4": ("Tom4",), "China": (), "CrashL": (), "CrashR": ()}


class Kit:
    """Muldjord 鼓组：每一下由近处的话筒、头顶一对、房间一对混出来。"""
    def __init__(self):
        self.root = REF / "drums_muldjord/samples"
        self.takes, self.last, self.done = {}, {}, {}

    def load(self, name):
        if name in self.takes:
            return self.takes[name]
        ids = sorted({int(p.name.split("-")[0]) for p in (self.root / name).glob("*-OHL.flac")})
        out = []
        for i in ids:
            def mic(m):
                p = self.root / name / f"{i}-{name}-{m}.flac"
                x, sr = sf.read(p, dtype="float32")
                assert sr == SR, sr
                return x if x.ndim == 1 else x.mean(1)
            try:
                own = [mic(m) for m in OWN[name]]
                over, amb = np.stack([mic("OHL"), mic("OHR")]), np.stack([mic("AmbL"), mic("AmbR")])
            except (sf.LibsndfileError, RuntimeError):
                continue
            n = max([over.shape[1], amb.shape[1]] + [len(x) for x in own])
            n = min(n, int(3.2 * SR))
            if n < SR // 4:
                continue  # 原包里有一条只录到几个点

            def fit(x):
                x = x[..., :n]
                return np.pad(x, [(0, 0)] * (x.ndim - 1) + [(0, n - x.shape[-1])])
            y = self.blend(name, [fit(x) for x in own], fit(over), fit(amb))
            y[:, -2000:] *= np.linspace(1, 0, 2000)
            out.append((float(np.sqrt((y[:, :int(0.12 * SR)] ** 2).mean())), y))
        out.sort(key=lambda r: r[0])
        self.takes[name] = out
        return out

    @staticmethod
    def blend(name, own, over, amb):
        def even(x, to):
            return x / (np.abs(x).max() + 1e-9) * to
        # 每只话筒录的音量不同，先按这一下最响处对齐，再照比例混
        size = max([np.abs(x).max() for x in own] + [np.abs(over).max()])
        amb = even(cut(amb, 90), 1)
        over = even(cut(over, 350 if name[0] in "KST" else 250), 1)
        if name.startswith("Kdrum"):
            c = even(own[0], 1)
            c = bell(bell(bell(c, 62, 5, 1.1), 330, -7, 0.9), 4200, 8, 0.8)
            y = even(c, 1.0) + 0.10 * over + 0.16 * amb
        elif name == "Snare":
            c = even(own[0], 1) + 0.45 * even(cut(own[1], 400), 1)
            c = bell(bell(bell(c, 190, 4, 1.2), 500, -4, 1.2), 5200, 5, 0.7)
            y = even(c, 1.0) + 0.42 * over + 0.40 * amb
        elif name.startswith("Tom"):
            c = bell(bell(even(own[0], 1), 95, 5, 1.0), 420, -7, 0.9)
            y = even(bell(c, 4500, 5, 0.8), 1.0) + 0.35 * over + 0.30 * amb
        elif own:
            y = 0.5 * even(cut(own[0], 400), 1) + 0.9 * over + 0.25 * amb
        else:
            y = over + 0.35 * amb
        return (y * size).astype(np.float32)

    def hit(self, song, name, at, vel=1.0, bus="drum", late=0.0, short=None):
        """vel 从 0 到 1，决定用哪一档力度录的那一下。连着两下不用同一个采样。"""
        rows = self.load(name)
        k = int(np.clip(vel * (len(rows) - 1) + RNG.normal(0, 0.8), 0, len(rows) - 1))
        if self.last.get(name) == k:
            k = k - 1 if k else min(1, len(rows) - 1)
        self.last[name] = k
        top = rows[-1][0]
        x = rows[k][1] * (0.25 / top)
        if short:
            # 踩得很密时把每一下的尾音收短，不然低音糊成一片
            x = x[:, :int(short * 3 * SR)] * np.exp(-np.maximum(0, np.arange(min(x.shape[1], int(short * 3 * SR))) / SR - short) / (short * 0.35))
        song.add(bus, at, x, 0.75 + 0.25 * vel, 0.0, late + RNG.normal(0, 0.0022))


# ---- 吉他手 ----
class Guitar:
    """七弦吉他的直录信号。chug 闷音强力和弦，power 放开的强力和弦，single 单音。
    同一个音左右两把用不同的采样（借隔壁半音的那条变过来），叠起来才像两个人弹。"""
    KIND = {"chug": (0, 35, 21), "power": (21, 35, 21), "single": (42, 35, 54)}
    store = {}

    def raw(self, kind, key):
        first, low, many = self.KIND[kind]
        i = min(max(key - low, 0), many - 1)
        k = (kind, i)
        if k not in self.store:
            p = next((REF / "guitar_7string/wav").glob(f"Sample{first + i:02d} *.wav"))
            x, sr = sf.read(p, dtype="float64")
            x = x if x.ndim == 1 else x.mean(1)
            if sr != SR:
                x = signal.resample_poly(x, SR, sr)
            x = cut(x, 35)
            a = np.flatnonzero(np.abs(x) > 0.06 * np.abs(x).max())[0]
            x = x[max(0, a - 60):]
            body = x[int(0.05 * SR):int(0.6 * SR)]
            self.store[k] = x / np.sqrt((x[:int(0.25 * SR)] ** 2).mean()) * 0.1, drift(body, low + i)
        return *self.store[k], low + i

    def note(self, kind, key, sec, take=0, bend=None, fade=0.012):
        x, off, have = self.raw(kind, key + take)
        n = int((sec + fade) * SR)
        move = np.full(n, key - have - off)
        if bend is not None:
            move += bend(np.arange(n) / SR)
        pos = np.concatenate(([0.0], np.cumsum(2 ** (move / 12))[:-1]))
        y = np.interp(pos, np.arange(len(x)), x, right=0.0)
        y[-int(fade * SR):] *= np.linspace(1, 0, int(fade * SR))
        return y


def vibrato(depth=0.22, rate=5.6, wait=0.18, slide=0.0):
    """先稳住再揉弦；slide 是从低几个半音滑上来。"""
    return lambda t: depth * np.sin(2 * np.pi * rate * (t - wait)) * np.clip((t - wait) / 0.25, 0, 1) - slide * np.clip(1 - t / 0.05, 0, 1)


class Part:
    """一把吉他弹的一条线，先写成直录信号，最后整条过一次箱。"""
    def __init__(self, song, take=0, late=0.0, loose=0.0035):
        self.song, self.take, self.late, self.loose = song, take, late, loose
        self.x = np.zeros(song.n)
        self.end = 0
        self.guitar = Guitar()

    def play(self, kind, at, key, d, vel=1.0, bend=None):
        a = max(0, int((at * self.song.step + self.late + RNG.normal(0, self.loose)) * SR))
        y = self.guitar.note(kind, key, d * self.song.step, self.take, bend) * vel
        # 下一个音一来，上一个音就断，和真的弦一样
        stop = min(len(self.x), a + 4 * SR)
        k = min(120, stop - a)
        self.x[a:a + k] *= np.linspace(1, 0, k)
        self.x[a + k:stop] = 0
        b = min(a + len(y), len(self.x))
        self.x[a:b] += y[:b - a]
