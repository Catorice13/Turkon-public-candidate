"""青团&花生之心 · A 冲锋，用音色库里的真实乐器编。

用法：python arrange.py <音色库.sf2> <输出目录> <1|2|3|compare>
1 扬琴领奏，2 唢呐领奏，3 琵琶领奏；compare 是同一句旋律换六种弹拨音色各弹一遍。
编曲相同，只换高潮里谁拿主旋律。
"""
import sys

import numpy as np

from sf2 import SR, SoundFont
from sketch import BAR, CHORDS, E8, TUNES, band, bell, hz, parse, save_midi, save_wav, times

YANGQIN, TAISHO, KOTO, SHAMISEN = (0, 15), (8, 107), (0, 107), (0, 106)
HARPSI, TWELVE, SHENAI, STRINGS, HORNS = (8, 6), (8, 25), (0, 111), (0, 48), (0, 60)
BASS, MUTED, CLEAN, CHURCH, TUBE, TAIKO, KIT = (0, 34), (0, 28), (0, 27), (8, 14), (0, 14), (0, 116), (128, 16)
KICK, SNARE, HAT, CRASH, RIDE = 36, 38, 42, 49, 51
TOMS = (50, 48, 45, 41)
LEADS = {"1": ("扬琴领奏", YANGQIN), "2": ("唢呐领奏", SHENAI), "3": ("琵琶领奏", SHAMISEN)}
COMPARE = [("扬琴", YANGQIN), ("大正琴", TAISHO), ("筝", KOTO), ("三味线", SHAMISEN), ("羽管键琴", HARPSI), ("十二弦吉他", TWELVE)]
# 每条轨在全奏里应有的响度（分贝），按量出来的结果自动对齐
LEVEL = {"lead": -14.0, "yang": -22.0, "gtr": -15.5, "bass": -15.5, "drum": -13.0, "str": -22.5, "horn": -22.5}
RNG = np.random.default_rng(11)


class Band:
    def __init__(self, font, bars):
        self.font = font
        self.n = int((bars * BAR * E8 + 3.5) * SR)
        self.bus = {}
        self.cache = {}
        self.notes = []

    def play(self, bus, voice, at, key, eighths, vel=100, pan=0.0, tail=None, bend=None):
        k = (voice, key, eighths, vel, tail, None if bend is None else len(bend))
        if k not in self.cache:
            self.cache[k] = self.font.note(voice[0], voice[1], key, vel, eighths * E8, bend, tail)
        self.add(bus, at, self.cache[k], pan)

    def add(self, bus, at, x, pan=0.0, late=0.0):
        to = self.bus.setdefault(bus, np.zeros((2, self.n)))
        a = int(round((at * E8 + late) * SR))
        b = min(a + x.shape[1], self.n)
        if b > a:
            to[0, a:b] += x[0, :b - a] * np.sqrt(1 - pan)
            to[1, a:b] += x[1, :b - a] * np.sqrt(1 + pan)

    def tune(self, bus, voice, at, key, d, vel=112):
        """一个主旋律音。弹拨乐器的长音用轮音，吹奏乐器滑进去再起颤音。"""
        if voice == SHENAI:
            t = np.arange(int(d * E8 * SR)) / SR
            slide = -1.0 * np.exp(-t * 32)
            vib = 0.28 * np.sin(2 * np.pi * 6.2 * t) * np.clip((t - 0.22) / 0.2, 0, 1)
            self.play(bus, voice, at, key, d * 0.97, vel, bend=slide + vib, tail=0.08)
        elif d >= 3:
            strokes = d * 2
            for q in range(strokes):
                swell = 1.0 if q == 0 else 0.62 + 0.25 * q / strokes
                self.play(bus, voice, at + q / 2, key, 0.5 if q < strokes - 1 else 1.5, int(vel * swell), tail=0.3)
        else:
            self.play(bus, voice, at, key, d, vel, tail=0.35)


def amp(di):
    """失真箱：推满再滤掉两头，左右两把各走一遍。"""
    out = []
    for x in di:
        x = band(x, 110, 7000)
        x = x / (np.sqrt((x ** 2).mean()) + 1e-9) * 0.1
        x = np.tanh(x * 16) * 0.7 + np.tanh(x * 5) * 0.3
        out.append(band(x, 90, 4600, 3) - 0.35 * band(x, 380, 640))
    return np.stack(out)


def write(font, lead):
    tune = TUNES["A_冲锋"]
    bars, chords = parse(tune)
    plan = [("bare", i, 0) for i in range(8)] + [("build", 14, 0), ("build", 14, 0)]
    plan += [("full", i, 0) for i in range(16)] + [("full", i, 3) for i in (0, 1, 2, 3, 4, 5, 14, 15)]
    s = Band(font, len(plan))
    front = lead if lead != SHENAI else YANGQIN

    def ring(at, key, slow):
        # 编钟一口钟能敲出两个音：教堂钟垫底，再叠上隔小三度的两声
        s.play("bell", CHURCH, at, key - 12, 8, 90, tail=2.5)
        s.play("bell", TUBE, at, key, 8, 105, -0.2, tail=2.5)
        x, y = bell(hz(key), 4.0), bell(hz(key + 3), 3.0)
        s.add("bell", at, np.stack([x, x]) * 0.5, -0.1)
        s.add("bell", at + (4 if slow else 2), np.stack([y, y]) * 0.32, 0.25)

    def chord(at, root, d, vel=112):
        voice = MUTED if d < 1 else CLEAN
        for side in (0, 1):
            for iv in (0, 7, 12):
                hold = d * (0.72 if d < 1 else 0.95)
                k = ("di", voice, root + iv, d, side)
                if k not in s.cache:
                    off = np.full(int(hold * E8 * SR) + 1, 0.05 if side else -0.05)
                    x = font.note(voice[0], voice[1], root + iv, vel, hold * E8, off, 0.03).sum(0)
                    s.cache[k] = np.stack([x, x * 0]) if side == 0 else np.stack([x * 0, x])
                s.add("gtr", at, s.cache[k], 0.0, RNG.uniform(0, 0.007))

    for n, (part, i, up) in enumerate(plan):
        at = n * BAR
        root, tones = CHORDS[chords[i]]
        root += up
        while root > 43:
            root -= 12
        while root < 33:
            root += 12
        tones = [t + up for t in tones]
        if part != "build":
            pos = at
            for m, d in bars[i]:
                if m is not None:
                    m += up
                    s.notes.append((pos, d, m))
                    if part == "bare":
                        s.tune("solo", front, pos, m, d, 104)
                    else:
                        s.tune("lead", lead, pos, m, d)
                        if n >= 26 or (lead == SHENAI and n >= 18):
                            s.tune("lead", YANGQIN, pos, m + (0 if m > 82 else 12), d, 78)
                        if n >= 26 and lead != SHENAI:
                            s.tune("lead", SHENAI, pos, m, d, 92)
                pos += d
        if part == "bare":
            if n in (0, 4):
                ring(at, 62, True)
            if n >= 4:
                for t in tones:
                    s.play("pad", STRINGS, at, t, BAR, 70, tail=0.4)
            continue
        if part == "build":
            step = n - 8
            hits = 8 if step == 0 else 16
            for q in range(hits):
                w = q * BAR / hits
                s.play("drum", KIT, at + w, TOMS[int(w / 2)], 1, int(70 + 5 * w + 12 * step), 0.4 - w / 9)
                if q % 2 == 0:
                    s.play("drum", TAIKO, at + w, 50, 2, int(70 + 5 * w + 12 * step), tail=0.6)
            for q in range(16):
                s.play("yang", YANGQIN, at + q / 2, tones[q % 3] + 12 * (q // 6 % 2), 0.5, 80 + 2 * q, -0.3, tail=0.3)
            for t in tones:
                s.play("pad", STRINGS, at, t, BAR, 90 + 15 * step, tail=0.2)
            continue
        if n in (10, 18, 26):
            ring(at, 62 + up, False)
            s.play("drum", TAIKO, at, 45, 4, 120, tail=1.0)
        if (n - 10) % 4 == 0:
            s.play("drum", KIT, at, CRASH, 8, 112, 0.3)
        scale = list(tones) + [tones[0] + 12]
        for q in range(16):
            s.play("yang", YANGQIN, at + q / 2, scale[(0, 1, 2, 1, 3, 2, 1, 2)[q % 8]] + 12, 0.5, 104 if q % 4 == 0 else 78, -0.4, tail=0.25)
        # 马蹄节奏：长短短，吉他、贝斯、底鼓咬在一起
        for w, d in [(0, 1), (1, .5), (1.5, .5), (2, 1), (3, .5), (3.5, .5), (4, 1), (5, .5), (5.5, .5), (6, 1), (7, 1)]:
            chord(at + w, root, d)
            s.play("bass", BASS, at + w, root, d * 0.95, 115 if d >= 1 else 98, tail=0.04)
        fill = (n - 10) % 8 == 7
        for q in range(16):
            if q % 4 != 1 and not (fill and q >= 8 and q % 2):
                s.play("drum", KIT, at + q / 2, KICK, 1, 120 if q % 4 == 0 else 100)
        for w in (2, 6):
            s.play("drum", KIT, at + w, SNARE, 1, 122)
        if fill:
            for q in range(8):
                s.play("drum", KIT, at + 4 + q / 2, TOMS[q // 2], 1, 104 + 2 * q, 0.4 - q / 9)
        for w in range(0, 4 if fill else 8):
            s.play("drum", KIT, at + w, RIDE if n >= 18 else HAT, 1, 96 if w % 2 == 0 else 74, -0.35)
        # 后半段逐层加厚：先弦乐，再圆号
        if n >= 14:
            for t in tones:
                s.play("str", STRINGS, at, t, BAR, 100, tail=0.15)
        if n >= 18:
            for t in (tones[0] - 12, tones[2] - 12):
                s.play("horn", HORNS, at, t, BAR * 0.97, 108, tail=0.1)
    end = len(plan) * BAR
    chord(end, 41, 6)
    s.play("bass", BASS, end, 41, 6, 118, tail=0.3)
    s.play("drum", KIT, end, KICK, 1, 124)
    s.play("drum", KIT, end, CRASH, 10, 120)
    s.play("drum", TAIKO, end, 45, 4, 124, tail=1.2)
    s.tune("lead", lead, end, 77, 4)
    ring(end, 65, True)
    s.notes.append((end, 4, 77))
    s.bus["gtr"] = amp(s.bus["gtr"])
    s.bus["bass"] = np.stack([band(np.tanh(x * 3) * 0.6 + x, 36, 1800) for x in s.bus["bass"]])
    return s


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


def master(x, tail=0.6):
    x = np.stack([band(c, 30, 17500) for c in x])
    x = np.tanh(x / np.percentile(np.abs(x), 99.6) * 0.95)
    n = int(tail * SR)
    x[:, -n:] *= np.linspace(1, 0, n)
    return x / np.abs(x).max() * 0.89


def mix(s):
    per = BAR * E8 * SR
    full = slice(int(18 * per), int(26 * per))
    mixed = np.zeros((2, s.n))
    send = np.zeros((2, s.n))
    wet = {"lead": 0.22, "yang": 0.25, "str": 0.3, "horn": 0.3, "drum": 0.05}
    env = np.convolve(np.abs(s.bus["lead"]).sum(0)[::64], np.ones(60) / 60, "same")
    env = np.interp(np.arange(s.n), np.arange(len(env)) * 64, env)
    duck = 1 - 0.2 * np.clip(env / np.percentile(env[full], 90), 0, 1)
    for k, level in LEVEL.items():
        x = s.bus[k] * 10 ** ((level - loud(s.bus[k][:, full])) / 20)
        if k in ("gtr", "yang", "str"):
            x = x * duck
        mixed += x
        send += x * wet.get(k, 0)
    solo = slice(0, int(8 * per))
    for k, level, w in (("solo", -19.0, 0.3), ("pad", -29.0, 0.3)):
        x = s.bus[k] * 10 ** ((level - loud(s.bus[k][:, solo])) / 20)
        mixed += x
        send += x * w
    b = s.bus["bell"] * (0.2 / np.abs(s.bus["bell"]).max())
    mixed += b
    send += b * 0.4
    return master(mixed + room(send, 0.9))


def compare(font):
    bars, _ = parse(TUNES["A_冲锋"])
    s = Band(font, len(COMPARE) * 5)
    for v, (_, voice) in enumerate(COMPARE):
        one = Band(font, 5)
        pos = 0
        for b in bars[:4]:
            for m, d in b:
                one.tune("x", voice, pos, m, d, 108)
                pos += d
        x = one.bus["x"]
        x = x * 10 ** ((-20 - loud(x[:, :int(4 * BAR * E8 * SR)])) / 20)
        s.add("x", v * 5 * BAR, x)
    x = s.bus["x"]
    return master(x + room(x, 0.25))


if __name__ == "__main__":
    font, out, which = SoundFont(sys.argv[1]), sys.argv[2], sys.argv[3]
    if which == "compare":
        save_wav(f"{out}/A_音色对比.wav", compare(font))
    else:
        name, voice = LEADS[which]
        song = write(font, voice)
        save_wav(f"{out}/A{which}_{name}.wav", mix(song))
        save_midi(f"{out}/A{which}_{name}.mid", song.notes)
