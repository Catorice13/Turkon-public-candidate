"""青团&花生之心 · 乐器和伴奏。整首的写法在 suite.py，amb/ 里是 earshot 合成的环境声。"""
import subprocess
from pathlib import Path

import numpy as np

from sf2 import SR
from sketch import BAR, CHORDS, E8, band, bell, hz, times

HERE = Path(__file__).parent

# 音色库里的筝只有三个不到 0.4 秒的采样，拉长以后就是电子音，不能用；小提琴独奏在高音区偏高四分之一个半音，也不用
YANGQIN, STRINGS, CELLO, PAD, HORNS, TUBA, GUITAR = (0, 15), (0, 48), (0, 42), (0, 89), (0, 60), (0, 58), (0, 24)
IN_TUNE = (STRINGS, CELLO, HORNS, TUBA)  # 采样本身有些音不准，播放前量一下再校正
BASS, MUTED, CLEAN, CHURCH, TUBE, TAIKO, KIT = (0, 34), (0, 28), (0, 27), (8, 14), (0, 14), (0, 116), (128, 16)
KICK, SNARE, HAT, CRASH, RIDE = 36, 38, 42, 49, 51
TOMS = (50, 48, 45, 41)
# 每条轨在全奏里应有的响度（分贝），按量出来的结果自动对齐
LEVEL = {"lead": -14.0, "line": -21.0, "deep": -17.0, "arp": -26.0, "gtr": -17.5, "bass": -16.0, "drum": -13.5,
         "str": -25.0, "high": -21.0, "brass": -19.0, "fill": -24.0, "horn": -25.0, "pad": -27.0, "pulse": -20.0, "heart": -16.5}
WET = {"line": 0.35, "deep": 0.35, "high": 0.35, "brass": 0.35, "fill": 0.25, "arp": 0.25, "str": 0.3, "horn": 0.3, "pad": 0.3, "drum": 0.05, "bell": 0.4, "amb": 0.1}
PENTA = (0, 3, 5, 7, 10)
RNG = np.random.default_rng(11)


class Band:
    def __init__(self, font, bars, e8=E8):
        self.font = font
        self.e8 = e8  # 一个八分音符多少秒
        self.n = int((bars * BAR * e8 + 3.5) * SR)
        self.bus = {}
        self.cache = {}
        self.notes = []
        self.bright = False  # 高潮里扬琴敲得更亮、更硬

    def play(self, bus, voice, at, key, eighths, vel=100, pan=0.0, tail=None, bend=None):
        k = (voice, key, eighths, vel, tail, None if bend is None else len(bend), self.bright and voice == YANGQIN)
        if k not in self.cache:
            sec = eighths * self.e8
            if voice in IN_TUNE:
                off, edge = self.sharp(voice, key)
                bend = np.full(int(sec * SR) + 1, off)
            x = self.font.note(voice[0], voice[1], key, vel, sec, bend, tail)
            if voice == YANGQIN:
                x = even(tame(x, key, self.bright), vel, 4.2 if self.bright else 3.0)
            elif voice in IN_TUNE and edge > 0:
                x = shelf(x, key, edge)
            self.cache[k] = x
        self.add(bus, at, self.cache[k], pan)

    def sharp(self, voice, key):
        """这个采样要校正多少个半音才准，高八度的音又比该有的响多少分贝。"""
        k = ("sharp", voice, key)
        if k not in self.cache:
            x = self.font.note(voice[0], voice[1], key, 100, 0.9, None, 0.1).mean(0)[int(0.15 * SR):int(0.85 * SR)]
            f = np.fft.rfftfreq(1 << 18, 1 / SR)
            power = np.abs(np.fft.rfft(x * np.hanning(len(x)), 1 << 18)) ** 2
            near = (f > hz(key) * 0.965) & (f < hz(key) * 1.035)
            over = (f > hz(key) * 1.94) & (f < hz(key) * 2.06)
            high = 10 * np.log10(power[over].max() / power[near].max())
            self.cache[k] = -12 * np.log2((f[near] * power[near]).sum() / power[near].sum() / hz(key)), min(12.0, high + 5)
        return self.cache[k]

    def add(self, bus, at, x, pan=0.0, late=0.0):
        to = self.bus.setdefault(bus, np.zeros((2, self.n), np.float32))
        a = max(0, int(round((at * self.e8 + late) * SR)))
        b = min(a + x.shape[1], self.n)
        if b > a:
            to[0, a:b] += x[0, :b - a] * np.sqrt(1 - pan)
            to[1, a:b] += x[1, :b - a] * np.sqrt(1 + pan)

    def tune(self, bus, voice, at, key, d, vel=112, roll=False):
        """一个弹拨的旋律音。roll 是轮音：快速连敲，音量慢慢推起来。"""
        if roll:
            strokes = d * 2
            for q in range(strokes):
                swell = 1.0 if q == 0 else 0.55 + 0.35 * q / strokes
                self.play(bus, voice, at + q / 2, key, 0.5 if q < strokes - 1 else 1.5, int(vel * swell), tail=0.3)
        else:
            self.play(bus, voice, at, key, d + 0.5, vel, tail=0.6)

    def sweep(self, at, top, home, span=2.0, vel=84):
        """扬琴的刮奏：沿五声音阶一路上去，在 at 这一刻正好接到 top。"""
        run = [k for k in range(62, top) if (k - home) % 12 in PENTA][-7:]
        for q, k in enumerate(run):
            self.play("lead", YANGQIN, at - span + span * q / len(run), k, 1.0, int(vel * (0.55 + 0.45 * q / len(run))), tail=0.35)

    def sound(self, bus, sec, x, gain=1.0, pan=0.0):
        self.add(bus, 0, x * gain, pan, sec)


def shelf(x, key, down):
    """把本音以上的部分整体压低几分贝。"""
    f = np.fft.rfftfreq(x.shape[1], 1 / SR)
    edge = 1 / (1 + (hz(key) * 1.45 / np.maximum(f, 1)) ** 8)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (-down * edge / 20), x.shape[1])


def tame(x, key, bright=False):
    """扬琴从 D5 往上，采样里高八度的那个音反而比本音响，听起来又尖又假。把本音以上的部分压下来。"""
    if key < 74:
        return x
    f = np.fft.rfftfreq(x.shape[1], 1 / SR)
    return shelf(np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / (hz(key) * (9 if bright else 5))) ** 4), x.shape[1]), key, (6.5 if key < 89 else 5.0) - (2.5 if bright else 0))


def even(x, vel, crest):
    """扬琴敲下去那几毫秒的尖峰比后面的音高出十六七分贝，一叠起来就顶破；不同采样之间还差着七分贝。
    把尖峰按圆，再让每个音一样响。"""
    head = slice(0, int(0.2 * SR))
    peak = np.abs(x).max(0)
    size = int(0.003 * SR)
    peak = np.lib.stride_tricks.sliding_window_view(np.pad(peak, (size, size)), 2 * size + 1).max(1)
    cap = crest * np.sqrt((x[:, head] ** 2).mean())
    gain = np.minimum(1, cap / np.maximum(peak, 1e-9))
    x = x * np.convolve(np.pad(gain, (size, size), mode="edge"), np.hanning(2 * size + 1) / size, "valid")
    return x * 0.055 * (vel / 112) ** 1.6 / np.sqrt((x[:, head] ** 2).mean())


def amp(di):
    """失真箱：推满再滤掉两头，左右两把各走一遍。"""
    out = []
    for x in di:
        x = band(x, 110, 7000)
        x = x / (np.sqrt((x ** 2).mean()) + 1e-9) * 0.1
        x = np.tanh(x * 16) * 0.7 + np.tanh(x * 5) * 0.3
        out.append(band(x, 90, 4600, 3) - 0.35 * band(x, 380, 640))
    return np.stack(out)


def ring(s, at, key, slow, gain=1.0):
    """编钟一口钟能敲出两个音：教堂钟垫底，再叠上隔小三度的两声。"""
    s.play("bell", CHURCH, at, key - 12, 8, 90, tail=2.5)
    s.play("bell", TUBE, at, key, 8, 105, -0.2, tail=2.5)
    x, y = bell(hz(key), 4.0), bell(hz(key + 3), 3.0)
    s.add("bell", at, np.stack([x, x]) * 0.5 * gain, -0.1)
    s.add("bell", at + (4 if slow else 2), np.stack([y, y]) * 0.32 * gain, 0.25)


def chord(s, at, root, d, vel=112):
    voice = MUTED if d < 1 else CLEAN
    for side in (0, 1):
        for iv in (0, 7, 12):
            hold = d * (0.72 if d < 1 else 0.95)
            k = ("di", voice, root + iv, d, side)
            if k not in s.cache:
                off = np.full(int(hold * s.e8 * SR) + 1, 0.05 if side else -0.05)
                x = s.font.note(voice[0], voice[1], root + iv, vel, hold * s.e8, off, 0.03).sum(0)
                s.cache[k] = np.stack([x, x * 0]) if side == 0 else np.stack([x * 0, x])
            s.add("gtr", at, s.cache[k], 0.0, RNG.uniform(0, 0.007))


def thump(f0, f1, sec):
    """心跳的一下：音高往下掉的低音。叠一点两倍频，小喇叭也听得见。"""
    t = times(sec)
    f = f1 + (f0 - f1) * np.exp(-t * 22)
    p = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(p) + 0.35 * np.sin(2 * p) + 0.12 * np.sin(3 * p)) * np.exp(-t * 4.2 / sec) * np.minimum(1, t / 0.006)
    x[-400:] *= np.linspace(1, 0, 400)
    return np.stack([x, x])


def heartbeat(s, at, gain=1.0):
    """咚——哒。两下隔一个八分音符，跟着曲子的拍子跳。"""
    s.add("heart", at, thump(92, 46, 0.34) * gain)
    s.add("heart", at + 1, thump(104, 54, 0.26) * 0.62 * gain)


def pulse(s, at, root, bars, depth):
    """低频脉动：锯齿波低音，每个八分音符张开一次；depth 是越来越亮的程度。"""
    n = int(bars * BAR * s.e8 * SR)
    t = np.arange(n) / SR
    f = hz(root)
    beat = np.mod(t / s.e8, 1.0)
    gate = np.minimum(1, beat / 0.06) * np.exp(-beat * 2.6)
    x = np.zeros(n)
    for k in range(1, 28):
        if f * k > 3000:
            break
        # 高的泛音在每一下开头才冒出来，听着像在一张一合
        x += np.sin(2 * np.pi * f * k * t) / k * gate ** (1 + 0.22 * k * (1.3 - depth))
    x[-600:] *= np.linspace(1, 0, 600)
    s.add("pulse", at, np.stack([x, x]))


def touch(f=2960, sec=3.2):
    """碰铃：两片小铜铃相碰，两组几乎同高的音互相打颤。"""
    t = times(sec)
    x = np.zeros_like(t)
    for r, a, d in ((1, 1, 1.3), (1.0035, .8, 1.4), (2.71, .35, 2.6), (2.722, .3, 2.7), (5.1, .12, 6)):
        if f * r < 15000:
            x += a * np.exp(-t * d) * np.sin(2 * np.pi * f * r * t)
    x *= np.minimum(1, t / 0.001)
    return np.stack([x, x]) / 2.5


def clip(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(HERE / "amb" / (name + ".ogg")), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").reshape(-1, 2).T.astype(float)


def full_bar(s, at, n, i, name, up, level, last=False):
    """n 是这一段全奏里的第几小节，level 逐段加厚。"""
    root, tones = CHORDS[name]
    root += up
    root -= 12 if root > 43 else 0
    root += 12 if root < 33 else 0
    tones = [t + up for t in tones]
    if n % 8 == 0:
        ring(s, at, 62 + up, False)
        s.play("drum", TAIKO, at, 45, 4, 120, tail=1.0)
    if n % 4 == 0:
        s.play("drum", KIT, at, CRASH, 8, 112, 0.3)
    # 伴奏音型：拨弦的八分分解和弦，低一个八度，不和扬琴抢
    scale = list(tones) + [tones[0] + 12]
    for q in range(8):
        s.play("arp", GUITAR, at + q, scale[(0, 2, 1, 2, 3, 2, 1, 2)[q]] - 12, 1.5, 96 if q % 4 == 0 else 78, -0.4, tail=0.4)
    for w, d in [(0, 1), (1, .5), (1.5, .5), (2, 1), (3, .5), (3.5, .5), (4, 1), (5, .5), (5.5, .5), (6, 1), (7, 1)]:
        chord(s, at + w, root, d)
        s.play("bass", BASS, at + w, root, d * 0.95, 115 if d >= 1 else 98, tail=0.04)
    if level >= 2:
        # 3+3+2 的长和弦压在密集的扫弦上面，重音错开，才不会一板一眼像进行曲
        for w, d in ((0, 3), (3, 3), (6, 2)):
            chord(s, at + w, root, d, 118)
            s.play("drum", KIT, at + w, CRASH, 4, 84 if w else 104, 0.35, tail=0.4)
    if level and n % 4 == 1:
        # 每句中间扬琴用十六分在低处推一把，句尾留给轮音
        for q in range(16):
            s.play("fill", YANGQIN, at + q / 2, scale[(0, 1, 2, 1, 3, 2, 1, 2)[q % 8]], 0.5, 104 if q % 4 == 0 else 82, 0.35, tail=0.25)
    fill = n % 8 == 7
    for q in range(16):
        if q % 4 != 1 and not (fill and q >= 8 and q % 2):
            s.play("drum", KIT, at + q / 2, KICK, 1, 120 if q % 4 == 0 else 100)
    for w in (2, 6):
        s.play("drum", KIT, at + w, SNARE, 1, 122)
    if fill:
        for q in range(8):
            s.play("drum", KIT, at + 4 + q / 2, TOMS[q // 2], 1, 104 + 2 * q, 0.4 - q / 9)
    for w in range(0, 4 if fill else 8):
        s.play("drum", KIT, at + w, RIDE if level else HAT, 1, 96 if w % 2 == 0 else 74, -0.35)
    for t in tones:
        s.play("pad", PAD, at, t - 12, BAR, 90, tail=0.4)
        if level or n >= 4:
            s.play("str", STRINGS, at, t, BAR, 100, tail=0.15)
    if level:
        for t in (tones[0] - 12, tones[2] - 12):
            s.play("horn", HORNS, at, t, BAR * 0.97, 108, tail=0.1)


def finish(s, end, up):
    chord(s, end, 38 + up, 6)
    s.play("bass", BASS, end, 38 + up, 6, 118, tail=0.3)
    s.play("drum", KIT, end, KICK, 1, 124)
    s.play("drum", KIT, end, CRASH, 10, 120)
    s.play("drum", TAIKO, end, 45, 4, 124, tail=1.2)
    s.tune("lead", YANGQIN, end, 74 + up, 4, 116, True)
    s.play("line", CELLO, end, 62 + up, 5, 96, tail=0.6)
    ring(s, end, 62 + up, True)
    s.notes.append((end, 4, 74 + up))


def build(s, at, name, bars, up=0, gap=0):
    """gap 是最后空出来的几个八分音符，吸一口气再砸下去。"""
    tones = [t + up for t in CHORDS[name][1]]
    for q in range(bars * 12):
        w = q * bars * BAR / (bars * 12)
        go = w / (bars * BAR)
        if w >= bars * BAR - gap:
            break
        s.play("drum", KIT, at + w, TOMS[int(go * 3.99)], 1, int(66 + 56 * go), 0.4 - 0.8 * go)
        if q % 3 == 0:
            s.play("drum", TAIKO, at + w, 50, 2, int(70 + 50 * go), tail=0.6)
    for t in tones:
        s.play("str", STRINGS, at, t, bars * BAR - gap, 105, tail=0.1)


def loud(x):
    return 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-9)


def room(x, amount):
    t = times(1.9)
    out = []
    for c in x:
        ir = band(RNG.normal(size=len(t)) * np.exp(-t * 3.8), 280, 6500)
        ir /= np.sqrt((ir ** 2).sum())
        size = 1 << int(np.ceil(np.log2(len(c) + len(ir))))
        out.append(np.fft.irfft(np.fft.rfft(c, size) * np.fft.rfft(ir, size), size)[:len(c)])
    return np.stack(out) * amount
