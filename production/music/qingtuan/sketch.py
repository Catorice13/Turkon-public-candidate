"""青团&花生之心 · 主旋律小样。只用 numpy 合成，不含任何外部音源。

用法：python sketch.py <输出目录>
每条写出 <名>.wav 和 <名>.mid。三条编曲相同，只有旋律、和弦和鼓的骨架不同，方便比较旋律。
"""
import struct
import sys
import wave

import numpy as np

SR = 44100
BPM = 180
E8 = 60 / BPM / 2  # 八分音符，正好是游戏的 10 步
BAR = 8
RNG = np.random.default_rng(7)
NAMES = {"C": 0, "C#": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}

# 和弦：根音（低八度 MIDI 号）与三个和弦音
CHORDS = {
    "Dm": (38, (62, 65, 69)), "Bb": (34, (58, 62, 65)), "C": (36, (60, 64, 67)), "F": (41, (60, 65, 69)),
    "Gm": (43, (58, 62, 67)), "Am": (45, (60, 64, 69)), "A": (45, (61, 64, 69)),
}

# 每小节一串“音名 长度”，长度单位是八分音符，每小节加起来等于 8；r 是休止
TUNES = {
    "A_冲锋": {
        "drums": "drive",
        "chords": "Dm Dm Bb C Dm Dm Bb C Bb C Dm Am Gm C Am Dm",
        "bars": """A4 2 D5 3 C5 1 D5 2|F5 3 G5 1 F5 2 D5 2|D5 3 F5 3 G5 2|G5 3 F5 1 G5 2 C5 2
A5 3 G5 3 F5 2|A5 2 C6 2 A5 2 G5 2|F5 3 G5 3 F5 2|G5 4 E5 4
F5 2 F5 1 G5 1 A5 2 F5 2|G5 3 E5 3 C5 2|D5 2 F5 2 A5 4|C6 3 A5 3 G5 2
Bb5 3 A5 3 G5 2|G5 3 A5 3 C6 2|C6 4 A5 2 C6 2|D6 8""",
    },
    "B_弹跳": {
        "drums": "bounce",
        "chords": "Dm Dm Gm Dm Bb C Dm Dm Gm Gm Dm Dm Bb C A Dm",
        "bars": """D5 1 D6 2 D5 1 F5 1 G5 1 A5 2|A5 1 G5 2 F5 1 G5 1 F5 1 D5 2|G5 1 Bb5 2 G5 1 F5 1 G5 1 D5 2|F5 1 A5 2 F5 1 D5 4
D5 1 D6 2 Bb5 1 C6 1 Bb5 1 F5 2|E5 1 C6 2 G5 1 A5 1 G5 1 E5 2|F5 1 F5 1 G5 1 A5 3 C6 2|A5 2 r 1 A5 1 D6 4
D6 3 C6 3 Bb5 2|G5 1 A5 1 Bb5 2 D6 4|A5 3 G5 3 F5 2|D5 1 F5 1 G5 2 A5 4
Bb5 1 Bb5 2 A5 1 G5 1 F5 1 D5 2|G5 1 G5 2 A5 1 C6 1 A5 1 G5 2|A5 1 E6 2 C#6 1 A5 1 C#6 1 E6 2|D6 3 D5 3 D6 2""",
    },
    "C_压阵": {
        "drums": "half",
        "chords": "Dm Bb F C Dm Bb Gm A Bb C Dm F Gm Bb A Dm",
        "bars": """D5 4 A5 4|Bb5 3 A5 1 F5 4|A5 4 C6 4|G5 6 F5 1 E5 1
F5 4 D6 4|C6 2 Bb5 2 A5 1 Bb5 1 F5 2|G5 4 Bb5 4|A5 4 C#6 2 E6 2
F6 4 D6 4|E6 3 D6 1 C6 4|D6 3 C6 1 A5 4|C6 3 A5 1 F5 4
Bb5 2 C6 2 D6 4|F6 3 D6 1 Bb5 4|A5 2 C#6 2 E6 4|D6 8""",
    },
}


def midi(name):
    return NAMES[name[:-1]] + 12 * (int(name[-1]) + 1)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def parse(tune):
    bars = []
    for text in tune["bars"].replace("\n", "|").split("|"):
        w = text.split()
        notes = [(None if w[i] == "r" else midi(w[i]), int(w[i + 1])) for i in range(0, len(w), 2)]
        assert sum(n[1] for n in notes) == BAR, text
        bars.append(notes)
    chords = tune["chords"].split()
    assert len(bars) == len(chords) == 16
    return bars, chords


# ---- 音色 ----
def times(sec):
    return np.arange(int(sec * SR)) / SR


def string(f, sec, bright=1.0, decay=1.0, spot=0.13, stiff=0.0, strings=1, spread=0.0):
    """拨弦或敲弦：一组各自衰减的泛音。"""
    t = times(sec)
    out = np.zeros_like(t)
    for s in range(strings):
        g = f * 2 ** (spread * (s - (strings - 1) / 2) / 1200)
        for k in range(1, 60):
            p = g * k * np.sqrt(1 + stiff * k * k)
            if p > 12000:
                break
            a = abs(np.sin(np.pi * k * spot)) / k ** (1.45 - 0.5 * bright)
            out += a * np.exp(-t * decay * (1.1 + 0.09 * k * k ** 0.5)) * np.sin(2 * np.pi * p * t + RNG.uniform(0, 6.28))
    edge = min(int(0.0012 * SR), len(t))
    out[:edge] *= np.linspace(0, 1, edge)
    tail = min(int(0.02 * SR), len(t))
    out[-tail:] *= np.linspace(1, 0, tail)
    return out / (np.abs(out).max() + 1e-9)


def yangqin(f, sec):
    out = string(f, sec, 1.25, 2.4, 0.11, 0.00012, 3, 5)
    tap = RNG.normal(size=len(out)) * np.exp(-times(sec + 1)[: len(out)] * 420)
    return out + 0.16 * tap


def lead(f, sec):
    """主旋律用的持续音：三个错开音高的锯齿波，起音略微滑入。"""
    t = times(sec)
    slide = 2 ** (-0.6 * np.exp(-t * 60) / 12)
    vib = 1 + 0.0055 * np.sin(2 * np.pi * 5.8 * t) * np.clip((t - 0.16) / 0.18, 0, 1)
    out = np.zeros_like(t)
    for cents in (-7, 0, 7):
        phase = 2 * np.pi * np.cumsum(f * 2 ** (cents / 1200) * slide * vib) / SR
        for k in range(1, 26):
            if f * k > 11000:
                break
            shape = 1 / k * (1.7 if 900 < f * k < 3200 else 1.0) * np.exp(-f * k / 5200)
            out += shape * np.sin(k * phase + cents)
    env = np.minimum(1, t / 0.008) * (0.78 + 0.22 * np.exp(-t * 7))
    tail = min(int(0.03 * SR), len(t))
    env[-tail:] *= np.linspace(1, 0, tail)
    return out * env / 2.6


def bell(f, sec=4.0):
    """钟声：非整数倍泛音，低的留得久。"""
    t = times(sec)
    out = np.zeros_like(t)
    for r, a, d in ((0.5, .5, .7), (1, 1, 1.0), (1.19, .5, 1.5), (1.51, .4, 1.9), (2.0, .55, 2.2), (2.66, .3, 3.4), (3.9, .22, 5.5), (5.3, .14, 8)):
        out += a * np.exp(-t * d) * np.sin(2 * np.pi * f * r * t)
    return out * np.minimum(1, t / 0.002) / 2.4


def kick():
    t = times(0.24)
    return np.sin(2 * np.pi * (48 * t + 95 / 38 * (1 - np.exp(-38 * t)))) * np.exp(-t * 15) + 0.5 * RNG.normal(size=len(t)) * np.exp(-t * 500)


def snare():
    t = times(0.26)
    n = np.diff(RNG.normal(size=len(t) + 1))
    return 0.55 * n * np.exp(-t * 19) + 0.75 * np.sin(2 * np.pi * (185 * t + 1.4 * (1 - np.exp(-60 * t)))) * np.exp(-t * 24)


def hat(open_=False):
    t = times(0.3 if open_ else 0.06)
    n = np.diff(np.diff(RNG.normal(size=len(t) + 2)))
    return 0.2 * n * np.exp(-t * (14 if open_ else 75))


def crash():
    t = times(2.2)
    return 0.22 * np.diff(RNG.normal(size=len(t) + 1)) * np.exp(-t * 2.4)


def tom(f):
    t = times(0.4)
    return np.sin(2 * np.pi * (f * t + f / 60 * (1 - np.exp(-22 * t)))) * np.exp(-t * 9) + 0.15 * RNG.normal(size=len(t)) * np.exp(-t * 160)


def band(x, lo, hi, slope=2):
    f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-6
    gain = 1 / np.sqrt(1 + (lo / f) ** (2 * slope)) / np.sqrt(1 + (f / hi) ** (2 * slope))
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


# ---- 编排 ----
class Song:
    def __init__(self, bars):
        self.n = int((bars * BAR * E8 + 3.0) * SR)
        self.bus = {k: np.zeros((2, self.n)) for k in ("lead", "yang", "gtr", "bass", "drum", "bell")}
        self.notes = []
        self.cache = {}

    def put(self, bus, at, x, gain=1.0, pan=0.0):
        a = int(round(at * E8 * SR))
        b = min(a + len(x), self.n)
        if b > a:
            x = x[: b - a] * gain
            self.bus[bus][0, a:b] += x * np.sqrt((1 - pan) / 2)
            self.bus[bus][1, a:b] += x * np.sqrt((1 + pan) / 2)

    def voice(self, make, m, eighths, over=0.0):
        key = (make.__name__, m, eighths, over)
        if key not in self.cache:
            self.cache[key] = make(hz(m), eighths * E8 + over)
        return self.cache[key]


def write(tune):
    bars, chords = parse(tune)
    kind = tune["drums"]
    # 8 小节只有扬琴 + 2 小节推进 + 16 小节全奏 + 8 小节升调再来一遍
    plan = [("bare", i, 0) for i in range(8)] + [("build", 14, 0), ("build", 14, 0)]
    plan += [("full", i, 0) for i in range(16)] + [("full", i, 3) for i in (0, 1, 2, 3, 4, 5, 14, 15)]
    s = Song(len(plan))
    K, S, H, O, C = kick(), snare(), hat(), hat(True), crash()
    T = [tom(f) for f in (150, 120, 92, 70)]
    di = np.zeros((2, s.n))

    def chug(at, root, ring):
        for side in (0, 1):
            a = int(round(at * E8 * SR)) + int(RNG.uniform(0, 0.006) * SR)
            sec = ring * E8
            key = ("gtr", root, ring, side)
            if key not in s.cache:
                x = np.zeros(int(sec * SR))
                for iv, g in ((0, 1.0), (7, .8), (12, .55)):
                    x += g * string(hz(root + iv) * (1 + (0.0016 if side else -0.0016)), sec, 0.8, 9.0 if ring <= 1 else 1.2, 0.09)
                s.cache[key] = x
            x = s.cache[key]
            b = min(a + len(x), s.n)
            di[side, a:b] += x[: b - a]

    for n, (part, i, up) in enumerate(plan):
        at = n * BAR
        root, tones = CHORDS[chords[i]]
        root += up
        while root > 43:
            root -= 12
        while root < 33:
            root += 12
        # 主旋律
        if part != "build":
            pos = at
            for m, d in bars[i]:
                if m is not None:
                    m += up
                    s.notes.append((pos, d, m))
                    if part == "bare":
                        s.put("yang", pos, s.voice(yangqin, m, d, 0.8), 0.95)
                    else:
                        s.put("lead", pos, s.voice(lead, m, d), 1.0)
                        s.put("yang", pos, s.voice(yangqin, m + 12, d, 0.25), 0.34, 0.15)
                pos += d
        if part == "bare":
            if n % 2 == 0:
                s.put("bass", at, string(hz(root + 12), 2 * BAR * E8, 0.3, 0.6), 0.32)
            continue
        if part == "build":
            step = n - 8
            for q in range(8 if step == 0 else 16):
                w = q if step == 0 else q / 2
                s.put("drum", at + w, T[min(3, int(w / 2))], 0.35 + 0.045 * w + 0.15 * step, 0.5 - w / 8)
            for q in range(0, 16):
                s.put("yang", at + q / 2, s.voice(yangqin, (tones[q % 3] + 12 * (1 + q // 6 % 2)), 1), 0.24 + 0.02 * q, -0.3)
            continue
        # 段落开头：钟声和镲
        if n in (10, 18, 26):
            s.put("bell", at, bell(hz(62 + up)), 1.0, -0.2)
            s.put("bell", at, bell(hz(69 + up)), 0.6, 0.25)
        if (n - 10) % 4 == 0:
            s.put("drum", at, C, 0.9, 0.3)
        # 扬琴的十六分音型
        order = (0, 1, 2, 1, 3, 2, 1, 2)
        scale = list(tones) + [tones[0] + 12]
        for q in range(16):
            s.put("yang", at + q / 2, s.voice(yangqin, scale[order[q % 8]] + 12 + up, 1), 0.2 if q % 4 else 0.3, -0.35)
        # 吉他、贝斯和鼓
        if kind == "drive":
            hits = [(0, 1), (1, .5), (1.5, .5), (2, 1), (3, .5), (3.5, .5), (4, 1), (5, .5), (5.5, .5), (6, 1), (7, 1)]
            kicks = [q / 2 for q in range(16) if q % 4 != 1]
            snares = (2, 6)
        elif kind == "bounce":
            hits = [(0, 1), (1, 1), (2, 1), (3, 1), (4, 1), (5, 1), (6, 2)]
            kicks = [0, 1, 1.5, 3, 3.5, 4, 5, 5.5, 6.5, 7]
            snares = (2, 6)
        else:
            hits = [(0, 4), (4, 3), (7, 1)]
            kicks = [q / 2 for q in range(16) if q not in (8,)]
            snares = (4,)
        for w, d in hits:
            jump = 12 if kind == "bounce" and w in (1, 4) else 0
            chug(at + w, root + jump, d)
            s.put("bass", at + w, string(hz(root), max(d, 1) * E8, 0.45, 2.2, 0.2), 1.0)
        last = (n - 10) % 8 == 7
        for w in kicks:
            s.put("drum", at + w, K, 0.95 if w % 2 == 0 else 0.72)
        for w in snares:
            s.put("drum", at + w, S, 1.0, 0.05)
        for w in range(8):
            if not (last and w >= 4):
                s.put("drum", at + w, O if kind == "half" and w % 2 == 0 else H, 0.8 if w % 2 == 0 else 0.5, -0.4)
        if last:
            for q in range(8):
                s.put("drum", at + 4 + q / 2, T[q // 2], 0.8, 0.5 - q / 8)
    # 收尾一击
    end = len(plan) * BAR
    root = 41
    chug(end, root, 6)
    s.put("drum", end, K)
    s.put("drum", end, C, 1.0)
    s.put("bell", end, bell(hz(65)), 1.0)
    s.put("lead", end, lead(hz(77), 4 * E8), 0.9)
    s.notes.append((end, 4, 77))
    for side in (0, 1):
        s.bus["gtr"][side] = band(np.tanh(band(di[side], 90, 9000) * 7.0), 95, 4300, 3)
    s.bus["bass"] = np.stack([band(np.tanh(x * 1.6), 34, 900) for x in s.bus["bass"]])
    return s


def mix(s):
    # 主旋律响的时候，吉他和扬琴音型略微让开
    env = np.convolve(np.abs(s.bus["lead"]).sum(0)[::64], np.ones(40) / 40, "same")
    env = np.interp(np.arange(s.n), np.arange(len(env)) * 64, env)
    duck = 1 - 0.22 * np.clip(env / (env.max() + 1e-9) * 2, 0, 1)
    gains = {"lead": 0.62, "yang": 0.8, "gtr": 0.36, "bass": 0.62, "drum": 0.72, "bell": 0.42}
    dry = sum(s.bus[k] * g * (duck if k == "gtr" else 1) for k, g in gains.items())
    send = s.bus["lead"] * 0.2 + s.bus["yang"] * 0.28 + s.bus["bell"] * 0.35 + s.bus["drum"] * 0.05
    t = times(1.8)
    wet = []
    for side in (0, 1):
        ir = band(RNG.normal(size=len(t)) * np.exp(-t * 3.6), 250, 6500)
        ir /= np.sqrt((ir ** 2).sum())
        size = 1 << int(np.ceil(np.log2(s.n + len(ir))))
        wet.append(np.fft.irfft(np.fft.rfft(send[side], size) * np.fft.rfft(ir, size), size)[: s.n])
    x = dry + np.stack(wet) * 0.8
    x = np.stack([band(c, 28, 17000) for c in x])
    x = np.tanh(x / np.percentile(np.abs(x), 99.7) * 0.95)
    x[:, -int(0.5 * SR):] *= np.linspace(1, 0, int(0.5 * SR))
    return x / np.abs(x).max() * 0.89


def save_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x.T * 32767).astype("<i2").tobytes())


def save_midi(path, notes):
    """只存主旋律，以后换真实音色时直接用。一个八分音符 240 tick。"""
    def var(v):
        out = [v & 127]
        while v > 127:
            v >>= 7
            out.append(v & 127 | 128)
        return bytes(reversed(out))
    ev = sorted([(a * 240, 1, m) for a, d, m in notes] + [((a + d) * 240 - 10, 0, m) for a, d, m in notes])
    body = b"\x00\xff\x51\x03" + struct.pack(">I", 60000000 // BPM)[1:]
    now = 0
    for t, on, m in ev:
        body += var(int(t) - now) + bytes((0x90 if on else 0x80, m, 100 if on else 0))
        now = int(t)
    body += b"\x00\xff\x2f\x00"
    with open(path, "wb") as f:
        f.write(b"MThd" + struct.pack(">IHHH", 6, 0, 1, 480) + b"MTrk" + struct.pack(">I", len(body)) + body)


if __name__ == "__main__":
    only = sys.argv[2:] or [k[0] for k in TUNES]
    for name, tune in TUNES.items():
        if name[0] in only:
            song = write(tune)
            x = mix(song)
            save_wav(f"{sys.argv[1]}/{name}.wav", x)
            save_midi(f"{sys.argv[1]}/{name}.mid", song.notes)
            print(name, "%.1f s" % (song.n / SR), {k: round(20 * np.log10(np.sqrt((v ** 2).mean()) + 1e-9), 1) for k, v in song.bus.items()})
