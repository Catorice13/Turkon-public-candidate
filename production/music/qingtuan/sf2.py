"""读取 SoundFont 2 音色库，把一个音渲染成双声道波形。只用 numpy，不需要音乐软件。"""
import struct

import numpy as np

SR = 44100
# 发生器编号，见 SoundFont 2.01 规范 8.1 节
START, END, LOOP_A, LOOP_B, START_C, END_C = 0, 1, 2, 3, 4, 12
FC, PAN, DELAY, ATTACK, HOLD, DECAY, SUSTAIN, RELEASE = 8, 17, 33, 34, 35, 36, 37, 38
INST, KEYS, VELS, LOOP_A_C, ATTEN, LOOP_B_C, COARSE, FINE = 41, 43, 44, 45, 48, 50, 51, 52
SAMPLE, MODES, SCALE, ROOT = 53, 54, 56, 58
DEFAULT = {FC: 13500, DELAY: -12000, ATTACK: -12000, HOLD: -12000, DECAY: -12000, RELEASE: -12000, SCALE: 100, ROOT: -1}
ADDITIVE = (FC, PAN, DELAY, ATTACK, HOLD, DECAY, SUSTAIN, RELEASE, ATTEN, COARSE, FINE)


class SoundFont:
    def __init__(self, path):
        data = open(path, "rb").read()
        assert data[:4] == b"RIFF" and data[8:12] == b"sfbk"
        c = {}
        p = 12
        while p < len(data):
            size = struct.unpack("<I", data[p + 4:p + 8])[0]
            if data[p:p + 4] == b"LIST":
                q = p + 12
                while q < p + 8 + size:
                    n = struct.unpack("<I", data[q + 4:q + 8])[0]
                    c[data[q:q + 4]] = (q + 8, n)
                    q += 8 + n + (n & 1)
            p += 8 + size + (size & 1)

        def rows(tag, fmt):
            a, n = c[tag]
            return list(struct.iter_unpack(fmt, data[a:a + n]))
        a, n = c[b"smpl"]
        self.pcm = np.frombuffer(data, "<i2", n // 2, a)
        self.heads = rows(b"shdr", "<20sIIIIIBbHH")
        self.insts = self._zones([(r[1],) for r in rows(b"inst", "<20sH")], rows(b"ibag", "<HH"), rows(b"igen", "<Hh"), SAMPLE)
        ph = rows(b"phdr", "<20sHHHIII")
        zones = self._zones([(r[3],) for r in ph], rows(b"pbag", "<HH"), rows(b"pgen", "<Hh"), INST)
        self.presets = {(r[2], r[1]): z for r, z in zip(ph, zones)}
        self.names = {(r[2], r[1]): r[0].split(b"\0")[0].decode("latin1") for r in ph[:-1]}

    @staticmethod
    def _zones(heads, bags, gens, last):
        out = []
        for i in range(len(heads) - 1):
            common, zones = {}, []
            for b in range(heads[i][0], heads[i + 1][0]):
                g = dict(gens[bags[b][0]:bags[b + 1][0]])
                if last in g:
                    zones.append({**common, **g})
                elif b == heads[i][0]:
                    common = g
            out.append(zones)
        return out

    @staticmethod
    def _fits(z, key, vel):
        for tag, v in ((KEYS, key), (VELS, vel)):
            if tag in z:
                r = z[tag] & 0xFFFF
                if not (r & 255) <= v <= (r >> 8):
                    return False
        return True

    def note(self, bank, program, key, vel, sec, bend=None, tail=None):
        """sec 是按住多久；bend 是每个采样点偏多少个半音；tail 限制松手后的余音。"""
        n_bend = 0 if bend is None else len(bend)
        parts = []
        for pz in self.presets[(bank, program)]:
            if not self._fits(pz, key, vel):
                continue
            for iz in self.insts[pz[INST]]:
                if self._fits(iz, key, vel):
                    g = {**DEFAULT, **iz}
                    for t in ADDITIVE:
                        if t in pz:
                            g[t] = g.get(t, 0) + pz[t]
                    parts.append(self._voice(g, key, vel, sec, bend if n_bend else None, tail))
        assert parts, (bank, program, key, vel)
        out = np.zeros((2, max(p.shape[1] for p in parts)))
        for p in parts:
            out[:, :p.shape[1]] += p
        return out

    def _voice(self, g, key, vel, sec, bend, tail):
        _, a, b, la, lb, rate, root, corr, _, _ = self.heads[g[SAMPLE]]
        a += g.get(START, 0) + 32768 * g.get(START_C, 0)
        b += g.get(END, 0) + 32768 * g.get(END_C, 0)
        la += g.get(LOOP_A, 0) + 32768 * g.get(LOOP_A_C, 0) - a
        lb += g.get(LOOP_B, 0) + 32768 * g.get(LOOP_B_C, 0) - a
        if g[ROOT] >= 0:
            root = g[ROOT]
        semis = (key - root) * g[SCALE] / 100 + g.get(COARSE, 0) + (g.get(FINE, 0) + corr) / 100

        def tc(tag):
            return 2 ** (g[tag] / 1200) if g[tag] > -12000 else 0.0
        rel = max(0.012, tc(RELEASE))
        if tail is not None:
            rel = min(rel, tail)
        n = int((sec + rel) * SR)
        step = np.full(n, rate / SR * 2 ** (semis / 12))
        if bend is not None:
            m = min(n, len(bend))
            step[:m] *= 2 ** (bend[:m] / 12)
            step[m:] *= 2 ** (bend[m - 1] / 12)
        pos = np.concatenate(([0.0], np.cumsum(step)[:-1]))
        mode = g.get(MODES, 0) & 3
        if mode and lb > la + 1:
            over = pos >= lb
            pos[over] = la + np.mod(pos[over] - la, lb - la)
        else:
            pos = pos[pos < b - a - 1]
            n = len(pos)
        i = pos.astype(np.int64)
        f = pos - i
        wave_ = self.pcm[a:b + 1]
        x = (wave_[i] * (1 - f) + wave_[np.minimum(i + 1, len(wave_) - 1)] * f) / 32768.0
        # 音量包络：衰减按分贝直线走，SF2 的衰减时间指走满 100 分贝
        t = np.arange(n) / SR
        at, hold, dec = tc(ATTACK), tc(HOLD), max(tc(DECAY), 1e-3)
        floor = min(100.0, max(0, g.get(SUSTAIN, 0)) / 10)
        env = 10 ** (-np.clip((t - at - hold) / dec * 100, 0, floor) / 20)
        if at > 0:
            env *= np.clip(t / at, 0, 1)
        env *= 10 ** (-np.clip((t - sec) / rel * 60, 0, 90) / 20)
        cut = min(64, n)
        env[n - cut:] *= np.linspace(1, 0, cut)
        x = x * env * 10 ** (-max(0, g.get(ATTEN, 0)) * 0.4 / 200) * (vel / 127) ** 1.6
        fc = 8.176 * 2 ** (g[FC] / 1200)
        if fc < 12000 and n > 16:
            q = np.fft.rfftfreq(n, 1 / SR)
            x = np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (q / fc) ** 4), n)
        pan = np.clip(g.get(PAN, 0) / 1000 + 0.5, 0, 1)
        return np.stack([x * np.sqrt(1 - pan), x * np.sqrt(pan)])
