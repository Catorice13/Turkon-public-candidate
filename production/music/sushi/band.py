"""泗寿司战斗曲：主题、各件乐器的弹法和混音。每一段怎么写在 suite.py。
时间单位是十六分音符，一小节 16 个。音高是 MIDI 编号，E4 = 64。"""
import numpy as np

from rig import (REF, RNG, SR, Guitar, Kit, Part, Song, SoundFont, amp, bell, ceiling, cut, db, hall, loud, signal, squeeze, vibrato, wet)

SHAMISEN, ACCORDION, BRASS, BASS, PIANO = (0, 106), (0, 21), (0, 61), (0, 34), (0, 0)
SLAP, UPRIGHT, FUNK, CLEAN, EPIANO, VIBES = (0, 36), (0, 32), (8, 28), (0, 27), (0, 4), (0, 11)
STRINGS, TROMBONE, TUBA, PAD, TAIKO = (0, 48), (0, 57), (0, 58), (0, 89), (0, 116)
STICK, BRUSH = (128, 0), (128, 40)

# ---- 主题 ----
# 头四个音“咪咪·啦——”是钩子：两个短音往上一跳，停在长音上。每两小节来一次，第二次跳得更高。
THEME = [
    [(0, 71, 2), (2, 71, 2), (4, 76, 6), (10, 74, 2), (12, 76, 4)],
    [(0, 79, 6), (6, 78, 2), (8, 76, 4), (12, 74, 4)],
    [(0, 71, 2), (2, 71, 2), (4, 79, 6), (10, 78, 2), (12, 79, 4)],
    [(0, 81, 6), (6, 79, 2), (8, 78, 4), (12, 74, 4)],
    [(0, 71, 2), (2, 71, 2), (4, 76, 6), (10, 74, 2), (12, 76, 4)],
    [(0, 79, 4), (4, 81, 4), (8, 83, 8)],
    [(0, 84, 6), (6, 83, 2), (8, 81, 4), (12, 79, 4)],
    [(0, 78, 6), (6, 79, 2), (8, 78, 4), (12, 75, 4)],
]
ROOTS = [40, 36, 43, 38, 40, 36, 45, 35]  # Em C G D | Em C Am B
# 高三度的和声，只用当时和弦里站得住的音
UPPER = {71: 74, 74: 78, 75: 78, 76: 79, 78: 81, 79: 83, 81: 84, 83: 88, 84: 88}
UPPER_AT = {(6, 84): 88, (6, 83): 86, (6, 81): 84, (6, 79): 84, (7, 78): 83, (7, 79): 84, (7, 75): 78, (5, 83): 88, (1, 79): 84, (5, 79): 84, (3, 81): 86}
SCALE = [0, 2, 3, 5, 7, 8, 10]


def lilt(w):
    """把平均的八分音符改成一长一短，给爵士和船歌用。"""
    return w // 4 * 4 + {0: 0, 1: 4 / 3, 2: 8 / 3, 3: 10 / 3}[w % 4]


def theme(bars=range(8)):
    for k, n in enumerate(bars):
        for at, key, d in THEME[n]:
            yield k * 16 + at, key, d, n


class Players:
    shared = []

    def __init__(self, bpm, bars):
        # 音色库和鼓只读一次，连着渲很多小段时快很多
        if not Players.shared:
            Players.shared.extend((SoundFont(REF / "FluidR3_GM.sf2"), Kit()))
        self.s, self.kit = Song(bpm, bars, Players.shared[0]), Players.shared[1]
        self.left, self.right = Part(self.s, 0), Part(self.s, 1, 0.004)
        self.lead, self.second = Part(self.s, 0, 0.004, 0.002), Part(self.s, 1, 0.006, 0.002)
        self.foot = 0
        self.drive = 26

    # ---- 节奏吉他和贝斯一起弹 ----
    def riff(self, at, rows, vel=1.0, who="LR", bass=True):
        for w, kind, key, d in rows:
            for name, part in (("L", self.left), ("R", self.right)):
                if name in who:
                    part.play({"P": "power", "c": "chug"}[kind], at + w, key, d * (0.97 if kind == "P" else 0.92), vel * (1.0 if kind == "P" else 0.9))
            if bass:
                self.s.sf("bass", BASS, at + w, key - 12, d * 0.95, int(112 * vel) if kind == "P" else int(100 * vel), tail=0.03)

    def sing(self, part, at, key, d, vel=1.0, slide=0.0):
        """主音吉他：长音揉弦，短音干净。"""
        bend = vibrato(0.24, 5.7, 0.2, slide) if d >= 4 else (vibrato(0, 5, 9, slide) if slide else None)
        part.play("single", at, key, d * 0.98, vel, bend)

    # ---- 鼓 ----
    def kick(self, at, vel=0.9, double=False):
        side = "KdrumL" if double and self.foot else "KdrumR"
        self.foot ^= 1
        self.kit.hit(self.s, side, at, vel, "kick", 0.0, 0.055 if double else 0.12)

    def snare(self, at, vel=0.92):
        self.kit.hit(self.s, "Snare", at, vel, "snare")

    def hit(self, name, at, vel=0.8):
        self.kit.hit(self.s, name, at, vel, "tom" if name.startswith("Tom") else "metal")

    def beat(self, at, kicks, snares=(4, 12), ride="HihatClosed", grid=2, vel=0.7, crash=None, double=False):
        for w in kicks:
            self.kick(at + w, 0.92 if w % 4 == 0 else 0.8, double)
        for w in snares:
            self.snare(at + w)
        for w in range(0, 16, grid):
            if crash and w == 0:
                continue
            self.hit(ride, at + w, vel + (0.12 if w % 4 == 0 else -0.08))
        if crash:
            self.hit(crash, at, 0.9)

    def fill(self, at, beats=4):
        """一串鼓：军鼓起，从高到低滚下来。"""
        order = ["Snare", "Snare", "Tom1", "Tom1", "Tom2", "Tom2", "Tom3", "Tom3", "Tom4", "Tom4", "Tom4", "Snare", "Snare", "Snare", "Snare", "Snare"]
        steps = beats * 4
        for q in range(steps):
            name = order[int(q * 16 / steps)] if steps < 16 else order[q]
            self.hit(name, at + q, 0.62 + 0.3 * q / steps) if name != "Snare" else self.snare(at + q, 0.62 + 0.3 * q / steps)

    # ---- 混音 ----
    def groups(self, levels, split, echo=3, big=1.7):
        """split：组名 → 这一组有哪些轨。每组各带各的混响，加起来就是整首。levels：轨 → [响度, 板式混响, 房间]。"""
        s, b = self.s, self.s.bus
        for name, part, seed, pan in (("L", self.left, 3, -0.92), ("R", self.right, 8, 0.92)):
            if np.abs(part.x).max() > 0:
                x = amp(part.x, 34, seed)
                b["gtr_" + name] = np.stack([x * np.sqrt((1 - pan) / 2), x * np.sqrt((1 + pan) / 2)])
        for name, part, seed, pan in (("lead", self.lead, 21, -0.08), ("lead2", self.second, 34, 0.25)):
            if np.abs(part.x).max() > 0:
                x = bell(amp(part.x, self.drive, seed, 180, 5.0), 1400, 2.0, 0.8)
                b[name] = np.stack([x * np.sqrt((1 - pan) / 2), x * np.sqrt((1 + pan) / 2)])
        if "bass" in b:
            # 贝斯分两层：低的那层干净，上面一层过箱，在小喇叭里也听得见
            m = b["bass"].mean(0).astype(float)
            low = cut(m, 32, 190)
            low /= np.sqrt((low ** 2).mean()) + 1e-9
            dirt = cut(amp(m, 14, 55, 90), 220, 3200)
            dirt /= np.sqrt((dirt ** 2).mean()) + 1e-9
            b["bass"] = squeeze(np.stack([low + 0.55 * dirt] * 2) * 0.1, -22, 4, 0.006, 0.15)
        plate, room = hall(big, 5200, 7), hall(0.55, 6500, 3, 0.004)
        out, d = {}, int(round(echo * s.step * SR))
        for group, names in split.items():
            dry, send, near = (np.zeros((2, s.n)) for _ in range(3))
            for name in names:
                if name not in b or np.abs(b[name]).max() < 1e-6:
                    continue
                x = b[name].astype(float)
                lev, far, amb = levels[name]
                if name in SUNG:
                    x = squeeze(x, loud(x) + 3, 3, 0.003, 0.1)
                x = x * db(lev - loud(x))
                if name in ("kick", "snare", "tom"):
                    # 鼓头那几毫秒的尖峰按圆，不然整首歌都被它往下拽
                    m = np.abs(x).max(0)
                    top = np.percentile(m[m > 0.02], 98)
                    x = np.tanh(x / top) * top
                dry += x
                send += x * far
                near += x * amb
            bounce = np.zeros_like(send)
            for k, g in ((1, 0.30), (2, 0.16), (3, 0.08)):
                y = cut(send[::-1] if k % 2 else send, 300, 3800)
                bounce[:, d * k:] += y[:, :-d * k] * g
            x = dry + wet(send + bounce, plate) * 0.55 + bounce * 0.5 + wet(near, room) * 0.6
            out[group] = cut(x, 30)
        left = set(b) - {n for names in split.values() for n in names}
        assert not left, f"没混进去的轨：{left}"
        return out

    def level(self, points):
        """按小节走的音量线，单位分贝。"""
        at, val = zip(*points)
        return db(np.interp(np.arange(self.s.n) / SR / self.s.step / 16, at, val))


SUNG = ("accordion", "shamisen", "brass", "piano", "funk", "strings", "vibes", "trombone")


def glue(x):
    """整体粘一层：慢的压得匀，快的接住鼓头。"""
    x = squeeze(x, loud(x) + 2, 2.0, 0.02, 0.18)
    x = squeeze(x, loud(x) + 7, 4.0, 0.0006, 0.05)
    return np.stack([bell(bell(c, 90, 1.0, 0.7), 9000, 2.0, 0.6) for c in x])


def master(x, target):
    x = glue(x)
    return ceiling(x * db(target - loud(x)))


def seam(x, end, loop, width=0.04):
    """循环的接缝：最后几十毫秒慢慢换成循环点之前的声音，跳回去时波形正好接上。end、loop 是第几个采样点。"""
    n = int(width * SR)
    x = x[:, :end].copy()
    t = np.linspace(0, 1, n)
    x[:, -n:] = x[:, -n:] * np.cos(t * np.pi / 2) + x[:, loop - n:loop] * np.sin(t * np.pi / 2)
    # 最后一小截完全等于循环点之前的那一截，保证没有跳变
    x[:, -64:] = x[:, loop - 64:loop]
    return x


# 每条轨：[响度分贝, 送多少板式混响, 送多少房间]
LEVELS = {"gtr_L": (-20.5, 0.0, 0.18), "gtr_R": (-20.5, 0.0, 0.18), "bass": (-18.5, 0, 0.0), "kick": (-18.0, 0, 0.05), "snare": (-17.5, 0.06, 0.30),
          "tom": (-18.5, 0.04, 0.3), "metal": (-24.0, 0.0, 0.1), "lead": (-16.5, 0.30, 0.1), "lead2": (-20.5, 0.30, 0.1), "shamisen": (-18.5, 0.22, 0.25),
          "accordion": (-20.0, 0.22, 0.2), "brass": (-19.5, 0.22, 0.25), "piano": (-20.0, 0.3, 0.2), "stick": (-27.0, 0.25, 0.4), "clap": (-22.0, 0.15, 0.5),
          "funk": (-23.0, 0.1, 0.15), "strings": (-23.0, 0.3, 0.2), "trombone": (-20.0, 0.25, 0.3), "vibes": (-22.0, 0.3, 0.2), "pad": (-26.0, 0.4, 0.0),
          "air": (-26.0, 0.2, 0.0), "boom": (-17.0, 0.3, 0.4)}
