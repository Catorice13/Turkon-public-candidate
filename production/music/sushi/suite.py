"""泗寿司战斗曲，每一段的谱子。用法：suite.py <段名> <输出目录>
  shop 店外的爵士   intro 锁门到开打（完整、简短两种）   fight 混战，鼓和吉他一条，四只的乐器各一条
  mango、roe、eel、avocado 各自的狂暴   end 打赢
另外写出 <段名>.json，记着每一段从第几秒开始，游戏里的 music.gd 要和它一致。"""
import json
import sys

import numpy as np
import soundfile as sf
from scipy import signal

from band import (ACCORDION, BASS, BRASS, BRUSH, CLEAN, EPIANO, FUNK, LEVELS, PIANO, ROOTS, SHAMISEN, SLAP, STICK, STRINGS, TAIKO, THEME, TROMBONE, TUBA,
                  UPPER, UPPER_AT, UPRIGHT, VIBES, Players, lilt, master, glue, seam, theme)
from rig import RNG, SR, bell, ceiling, cut, db, loud, vibrato

OUT = ""
DRUMS = ("kick", "snare", "tom", "metal", "stick", "clap", "boom")
BACK = ("gtr_L", "gtr_R", "bass", *DRUMS, "pad", "air", "trombone", "strings", "funk")

A1 = [(0, "P", 40, 3), (3, "c", 40, 1), (4, "c", 40, 2), (6, "P", 43, 2), (8, "c", 40, 1), (9, "c", 40, 1), (10, "P", 45, 2), (12, "P", 46, 1), (13, "P", 45, 1), (14, "P", 43, 2)]
A2 = [(0, "P", 40, 3), (3, "c", 40, 1), (4, "c", 40, 2), (6, "P", 38, 2), (8, "c", 40, 1), (9, "c", 40, 1), (10, "P", 43, 3), (13, "c", 40, 1), (14, "P", 42, 1), (15, "P", 41, 1)]
A3 = [(0, "P", 40, 3), (3, "c", 40, 1), (4, "c", 40, 2), (6, "P", 38, 2), (8, "P", 43, 2), (10, "P", 45, 2), (12, "P", 47, 4)]
TRIADS = ((64, 67, 71), (64, 72, 76), (62, 67, 71), (62, 66, 69), (64, 67, 71), (64, 67, 71), (64, 69, 72), (63, 66, 71))


def save(name, x):
    sf.write(f"{OUT}/{name}.wav", x.T.astype(np.float32), SR, subtype="FLOAT")
    print("%-14s %6.2f 秒 峰值 %.2f 响度 %.1f" % (name, x.shape[1] / SR, np.abs(x).max(), loud(x)))


def note(name, marks):
    json.dump(marks, open(f"{OUT}/{name}.json", "w", encoding="utf-8"), ensure_ascii=False)


def count(p, bars):
    """第几小节是第几个采样点。"""
    return int(round(bars * 16 * p.s.step * SR))


def noise(sec, low, high, shape):
    """一阵风或浪：噪声，音量按 shape 走。"""
    n = int(sec * SR)
    x = np.stack([cut(RNG.standard_normal(n), low, high) for _ in range(2)])
    at, val = zip(*shape)
    return x / np.sqrt((x ** 2).mean()) * 0.1 * np.interp(np.linspace(0, 1, n), at, val)


def buzz(p, at, k, d, vel, pan=0.0, every=1):
    """三味线的长音：一串快拨，越拨越响。"""
    steps = int(round(d / every))
    for q in range(steps):
        p.s.sf("shamisen", SHAMISEN, at + q * every, k, every * 0.95, int(vel * ((0.84 + 0.16 * q / steps) if q else 1.0)), pan, 0.35)


def pluck(p, at, k, d, vel=112, pan=0.35):
    p.s.sf("shamisen", SHAMISEN, at, k, d + 0.6, vel, pan, 0.35)


def squeezebox(p, at, k, d, vel=108, low=True, pan=-0.35):
    p.s.sf("accordion", ACCORDION, at, k, d * 0.94, vel, pan, 0.06)
    if low:
        p.s.sf("accordion", ACCORDION, at, k - 12, d * 0.94, vel - 12, pan, 0.06)


def horns(p, at, keys, d, vel=114, bus="brass", voice=BRASS, pan=0.3):
    for k in keys:
        p.s.sf(bus, voice, at, k, d * 0.92, vel, pan, 0.08)


def strike(p, at, root=40, d=14, both=True):
    """全队一起砸一下。"""
    p.riff(at, [(0, "P", root, d)])
    p.kick(at, 1.0)
    p.snare(at, 1.0)
    p.hit("CrashL", at, 1.0)
    if both:
        p.hit("CrashR", at, 1.0)


# ---- 店里的喇叭 ----
def jazz():
    """爵士小调：钢琴慢慢弹主题，第二遍颤音琴接话。第 0 小节是钢琴起头，从第 1 小节起循环。"""
    p = Players(96, 18)
    s = p.s
    comp = ((55, 59, 62, 66), (52, 55, 59, 64), (54, 57, 59, 62), (54, 60, 64, 66), (55, 59, 62, 66), (52, 55, 59, 64), (55, 60, 64, 67), (51, 57, 60, 63))
    walk = ((40, 43, 47, 50), (48, 47, 45, 44), (43, 47, 50, 52), (50, 48, 47, 45), (40, 42, 43, 47), (48, 52, 50, 47), (45, 48, 52, 48), (47, 45, 42, 41))
    for q, k in enumerate((64, 66, 67, 69)):
        s.sf("piano", PIANO, 8 + lilt(q * 2), k, 2, 62 + q * 4, 0.1, 0.4)
    for lap in range(2):
        for n in range(8):
            at = 16 + (lap * 8 + n) * 16
            for q, k in enumerate(walk[n]):
                s.sf("bass2", UPRIGHT, at + q * 4, k - 12 if k > 45 else k, 3.8, 92 + 6 * (q % 2), 0, 0.15, 0.004 * (q % 2))
            for w, d in ((0, 3), (6, 2)) if n % 2 == 0 else ((2, 2), (8, 4), (14, 2)):
                for k in comp[n]:
                    s.sf("keys", EPIANO, at + lilt(w), k, d, 58, -0.25, 0.3)
            for q in range(4):
                s.sf("brush", BRUSH, at + q * 4, 51, 1, 62, 0.2, 0.2)
                if q % 2:
                    s.sf("brush", BRUSH, at + q * 4 + lilt(2), 51, 1, 50, 0.2, 0.2)
                    s.sf("brush", BRUSH, at + q * 4, 38, 1, 56, -0.1, 0.2)
                    s.sf("brush", BRUSH, at + q * 4, 44, 1, 50, -0.2, 0.2)
        for w, k, d, n in theme():
            late = RNG.normal(0.02, 0.008)
            at = 16 + lap * 128 + lilt(w) if w % 2 == 0 else w
            if lap == 0 or n % 2 == 0:
                s.sf("piano", PIANO, at, k - 12, d * 0.95, 84 if w % 16 == 4 else 72, 0.1, 0.4, late)
            else:
                s.sf("vibes", VIBES, at, k, d * 0.95, 76, 0.35, 0.8, late)
                if d >= 4:
                    s.sf("vibes", VIBES, at, UPPER_AT.get((n, k), UPPER[k]) - 12, d * 0.95, 64, 0.35, 0.8, late)
    levels = {**LEVELS, "piano": (-17, .25, .3), "vibes": (-19, .3, .3), "keys": (-24, .2, .3), "bass2": (-19, 0, .15), "brush": (-25, .1, .3)}
    x = p.groups(levels, {"all": ("piano", "vibes", "keys", "bass2", "brush")}, 4, 1.2)["all"]
    # 从店里的小喇叭放出来：两头都没有，左右也窄
    mid, side = x.mean(0), (x[0] - x[1]) / 2
    mid = np.tanh(bell(cut(mid, 210, 4600), 1500, 3, 0.7) * 2.2) / 2.2
    side = cut(side, 400, 4000) * 0.35
    return p, np.stack([mid + side, mid - side])


def shop():
    p, x = jazz()
    x = x * db(-20.0 - loud(x))
    save("shop", seam(x, count(p, 17), count(p, 1)))
    note("shop", {"loop": 16 * p.s.step, "end": 17 * 16 * p.s.step})


# ---- 锁门到开打 ----
def intro(kind):
    """每个重音都踩在画面的那一步上。150 拍的十六分音符正好是 6 步，所以步数除以 6 就是谱子上的位置。"""
    lamps, lids, pose, crouch, land = {"full": ([10, 20, 30, 40, 50], [116, 126, 136, 146], 172, 224, 266), "brief": ([10, 14, 18, 22, 26], [42, 45, 48, 51], 60, 76, 118)}[kind]
    p = Players(150, 7)
    s = p.s
    # 唱片被按停
    _, song = jazz()
    song = song[:, int(2.5 * SR):int(4.5 * SR)]
    n = int(0.42 * SR)
    pos = np.cumsum(np.linspace(1, 0.05, n) ** 1.3)
    stop = np.stack([np.interp(pos, np.arange(song.shape[1]), c) for c in song]) * np.linspace(1, 0.2, n) ** 0.7
    s.add("air", 0, stop * db(-22 - loud(stop)))
    # 吉他插上电：咔的一声，然后低低的嗡嗡
    hum_from, hum_to = lamps[-1] / 60 - 0.05, pose / 60
    t = np.arange(int((hum_to - hum_from) * SR)) / SR
    hum = sum(np.sin(2 * np.pi * 50 * h * t + h) / h ** 0.8 for h in (1, 2, 3, 4, 6, 8, 12)) + RNG.standard_normal(len(t)) * 0.5
    hum = cut(hum, 70, 2600) * np.clip(t / 0.08, 0, 1) * np.linspace(0.55, 1.0, len(t))
    hum[:int(0.006 * SR)] += RNG.standard_normal(int(0.006 * SR)) * 6
    s.add("air", 0, np.stack([hum, hum]) * 0.006, 1.0, 0.0, hum_from)
    # 灯一盏一盏亮，鼓一下一下敲
    for q, w in enumerate(lamps):
        p.hit(("Tom4", "Tom4", "Tom3", "Tom3", "Snare")[q], w / 6, 0.45 + 0.11 * q)
        p.kick(w / 6, 0.5 + 0.1 * q)
    if kind == "full":
        # 军鼓从很轻滚起来，滚到掀第一个盖
        for w in np.arange(62, 116, 5):
            p.snare(w / 6, 0.05 + 0.4 * ((w - 62) / 54) ** 1.5)
        p.sing(p.second, 70 / 6, 59, (116 - 70) / 6, 0.35)
    # 掀一个盖亮一件乐器，合起来正好是主题的头四个音
    d = (pose - lids[0]) / 6
    gap = (lids[1] - lids[0]) / 6
    for k, (who, key) in enumerate((("eel", 71), ("mango", 71), ("roe", 76), ("avocado", 79))):
        at = lids[k] / 6
        rest = d - gap * k
        if who == "eel":
            squeezebox(p, at, key, min(rest, 3), 112)
        elif who == "mango":
            p.sing(p.lead, at, key, min(rest, 3), 1.0)
        elif who == "roe":
            buzz(p, at, key, max(2, round(min(rest, 3))), 118, 0.35)
        else:
            horns(p, at, (67, 71, 79), rest * 0.8, 118)
        p.hit("Tom2" if k < 2 else "Tom1", at, 0.7 + 0.08 * k)
        p.kick(at, 0.8)
    # 一起亮相，齐奏一个长音
    at = pose / 6
    hold = (crouch - pose) / 6
    strike(p, at, 40, hold)
    p.sing(p.lead, at, 76, hold, 1.0, 1.0)
    p.sing(p.second, at, 83, hold, 0.9)
    buzz(p, at, 88, round(hold), 116, 0.35)
    for k in (64, 67, 71):
        squeezebox(p, at, k, hold, 100, False)
    horns(p, at, (52, 64, 71), hold, 116)
    # 蹲下、跃出去：一串鼓接到落地
    for q in range(7):
        w = crouch / 6 + q
        p.riff(w, [(0, "c", 40 if q < 4 else 42, 1)], 0.8 + 0.03 * q)
        name = ("Snare", "Snare", "Tom1", "Tom1", "Tom3", "Tom4", "Tom4")[q]
        p.hit(name, w, 0.7 + 0.04 * q) if name != "Snare" else p.snare(w, 0.75)
        if q % 2 == 0:
            p.kick(w, 0.85)
    for q, k in enumerate((64, 67, 69, 71, 74, 76, 78)):
        p.sing(p.lead, crouch / 6 + q, k, 1, 0.95)
    x = p.groups({**LEVELS, "air": (-27, 0, 0)}, {"all": (*BACK, "lead", "lead2", "shamisen", "accordion", "brass")})["all"]
    x, pressed = master(x, -13.0)
    end = int(land / 60 * SR)
    # 落地以后只留余音，和混战的第一拍叠在一起
    x = x[:, :end + int(0.35 * SR)]
    x[:, end:] *= np.linspace(1, 0, x.shape[1] - end) ** 2
    save("intro_" + kind, x)


# ---- 混战 ----
def lick(p, who, at, nth):
    """轮到谁插话，就弹一小节自己的。"""
    if who == "mango":
        rows = (((0, 76, 2), (2, 79, 1), (3, 76, 1), (4, 74, 2), (6, 71, 2), (8, 74, 1), (9, 76, 3), (12, 79, 4)),
                ((0, 83, 3), (3, 81, 1), (4, 79, 2), (6, 76, 2), (8, 79, 2), (10, 81, 2), (12, 78, 4)),
                ((0, 64, 1), (1, 67, 1), (2, 69, 1), (3, 71, 1), (4, 74, 1), (5, 76, 1), (6, 79, 1), (7, 81, 1), (8, 83, 8)))[nth % 3]
        for w, k, d in rows:
            p.sing(p.lead, at + w, k, d, 1.0, 1.5 if d >= 4 else 0.0)
    elif who == "roe":
        rows = (((0, 71, 1), (1, 71, 1), (2, 76, 2), (4, 77, 1), (5, 76, 1), (6, 74, 1), (7, 76, 1), (8, 79, 1), (9, 76, 1), (10, 74, 1), (11, 71, 1), (12, 76, 4)),
                ((0, 83, 1), (1, 83, 1), (2, 81, 1), (3, 79, 1), (4, 81, 1), (5, 79, 1), (6, 77, 1), (7, 76, 1), (8, 77, 1), (9, 76, 1), (10, 74, 1), (11, 71, 1), (12, 72, 2), (14, 71, 2)))[nth % 2]
        for w, k, d in rows:
            buzz(p, at + w, k, d, 116, 0.35) if d >= 4 else pluck(p, at + w, k, d, 118)
    elif who == "eel":
        rows = ((76, 79, 83, 81, 79, 76, 78, 79, 78, 76, 74, 71), (83, 81, 79, 83, 81, 79, 76, 79, 81, 79, 78, 74))[nth % 2]
        for q, k in enumerate(rows):
            squeezebox(p, at + q * 4 / 3, k, 1.2, 112)
    else:
        rows = (((0, 1, 0), (3, 1, 0), (6, 2, 1), (10, 1, 0), (12, 4, 1)), ((2, 1, 0), (4, 2, 0), (8, 1, 1), (10, 2, 1), (14, 2, 2)))[nth % 2]
        for w, d, c in rows:
            horns(p, at + w, ((64, 67, 71), (66, 69, 74), (67, 71, 76))[c], d, 118)


WHO = ("mango", "roe", "eel", "avocado")


def chorus(p, at, heavy, lead_up=True):
    """四只一起唱主题，缺了谁都还听得出来。heavy 0 放开弹，1 加闷音和重唱，2 双踩。"""
    for n in range(8):
        here, root, last = at + n * 16, ROOTS[n], n == 7
        if heavy == 0:
            rows = [(0, "P", root, 6), (6, "P", root, 4), (10, "P", root, 6)]
        elif heavy == 1:
            rows = [(0, "P", root, 3), (3, "c", root, 1), (4, "c", root, 1), (5, "c", root, 1), (6, "P", root, 4), (10, "P", root, 2), (12, "c", root, 1), (13, "c", root, 1), (14, "P", root, 2)]
        else:
            rows = [r for w in (0, 8) for r in ((w, "P", root, 2), (w + 2, "c", root, 1), (w + 3, "c", root, 1), (w + 4, "P", root, 2), (w + 6, "c", root, 1), (w + 7, "c", root, 1))]
        p.riff(here, rows)
        kicks = ((0, 6, 10), (0, 2, 3, 6, 8, 10, 11, 14), range(16))[heavy]
        p.beat(here, kicks, (4, 12) if not last else (4,), "CrashR" if n % 4 == 3 else "RideL", 4 if heavy != 1 else 2, 0.62 + 0.05 * heavy, "CrashL" if n % 2 == 0 else None, heavy == 2)
        if last:
            p.fill(here + 8, 2)
        for t in TRIADS[n]:
            p.s.sf("accordion", ACCORDION, here, t, 15.6, 74, -0.35, 0.06)
    for w, k, d, n in theme():
        here = at + w
        p.sing(p.lead, here, k, d, 1.0, 1.0 if d >= 6 else 0.0)
        if heavy:
            p.sing(p.second, here, UPPER_AT.get((n, k), UPPER[k]), d, 0.95)
        buzz(p, here, k, d, 114, 0.35, 1 if heavy == 2 else 2) if d >= 4 else pluck(p, here, k, d)
        squeezebox(p, here, k, d, 110)
        horns(p, here, (k - 12,), d, 114)
        if heavy == 2 and d >= 4:
            horns(p, here, (UPPER_AT.get((n, k), UPPER[k]) - 12,), d, 108)


def fight():
    """三层，各 32 小节：四只都在、倒了一只、倒了两只以上。"""
    p = Players(150, 97)
    s = p.s
    # 第一层 0～31：律动，四只轮流插话
    for n in range(16):
        at = n * 16
        p.riff(at, A1 if n % 2 == 0 else (A3 if n % 4 == 3 else A2))
        p.beat(at, (0, 3, 6, 10, 14) if n % 2 == 0 else (0, 3, 6, 8, 10), (4, 12) if n % 8 != 7 else (4,), "HihatClosed" if n < 8 else "RideL", 2, 0.62, "CrashL" if n % 8 == 0 else ("CrashR" if n % 8 == 4 else None))
        if n % 8 == 7:
            p.fill(at + 8, 2)
        if n % 2 == 1:
            lick(p, ("roe", "eel", "avocado", "mango")[n // 2 % 4], at, n // 8 + (1 if n == 7 else 0))
    for k, who in enumerate(("mango", "avocado", "roe", "eel")):
        lick(p, who, (8 + k * 2) * 16, k)
    for n in range(16, 24):
        # 松下来半拍，主题的头几个音在四只之间传
        at, root = n * 16, (40, 40, 36, 38, 40, 40, 45, 47)[n - 16]
        p.riff(at, [(0, "P", root, 8), (8, "P", root, 6), (14, "c", root, 1), (15, "c", root, 1)])
        p.beat(at, (0, 7, 10), (8,), "RideL", 4, 0.6, "CrashL" if n % 4 == 0 else None)
    for k, (who, notes) in enumerate((("eel", ((0, 71, 2), (2, 71, 2), (4, 76, 10), (16, 74, 4), (20, 71, 8))), ("mango", ((0, 71, 2), (2, 71, 2), (4, 79, 10), (16, 78, 4), (20, 74, 8))),
                                     ("roe", ((0, 71, 2), (2, 71, 2), (4, 76, 10), (16, 79, 4), (20, 76, 8))), ("avocado", ((0, 76, 2), (2, 76, 2), (4, 81, 10), (16, 81, 4), (20, 78, 8))))):
        for w, key, d in notes:
            at = (16 + k * 2) * 16 + w
            if who == "eel":
                squeezebox(p, at, key, d)
            elif who == "mango":
                p.sing(p.lead, at, key, d, 1.0, 1.0 if d >= 8 else 0.0)
            elif who == "roe":
                buzz(p, at, key, d, 114, 0.35) if d >= 4 else pluck(p, at, key, d)
            else:
                horns(p, at, (key - 12, key - 5 if key != 81 else 76), d)
    for n in range(24, 32):
        # 一路往上推
        at, grow = n * 16, (n - 24) / 8
        root = (40, 40, 42, 42, 43, 43, 45, 47)[n - 24]
        p.riff(at, [(w, "P" if w in (0, 6, 12) else "c", root, 2) for w in range(0, 16, 2)], 0.85 + 0.15 * grow)
        p.beat(at, (0, 4, 8, 12) if n < 28 else (0, 2, 4, 6, 8, 10, 12, 14), (4, 12) if n < 31 else (), "Tom4", 2, 0.5 + 0.3 * grow, "CrashL" if n in (24, 28) else None)
        if n == 31:
            p.fill(at, 4)
        lick(p, WHO[n % 4], at, n)
    # 第二层 32～63：副歌两遍，互相抢话，再来一遍
    chorus(p, 32 * 16, 0)
    chorus(p, 40 * 16, 1)
    for n in range(48, 56):
        at = n * 16
        p.riff(at, A1 if n % 2 == 0 else (A3 if n % 4 == 3 else A2))
        p.beat(at, (0, 2, 3, 6, 8, 10, 11, 14), (4, 12) if n < 55 else (4,), "RideL", 2, 0.66, "CrashL" if n % 4 == 0 else None, True)
        lick(p, ("mango", "roe", "eel", "avocado")[(n - 48) // 2], at, n)
        if n == 55:
            p.fill(at + 8, 2)
    chorus(p, 56 * 16, 1)
    # 第三层 64～95：双踩，抢得更急，副歌两遍
    for n in range(64, 72):
        at, root = n * 16, (40, 40, 43, 42, 40, 40, 45, 47)[n - 64]
        p.riff(at, [r for w in (0, 4, 8, 12) for r in ((w, "P" if w in (0, 12) else "c", root, 2), (w + 2, "c", root, 1), (w + 3, "c", root, 1))])
        p.beat(at, range(16), (4, 12) if n < 71 else (4,), "CrashR" if n % 2 else "RideL", 4, 0.72, "CrashL" if n % 4 == 0 else None, True)
        for k in (0, 1):
            # 两只一组对飙，无论剩哪两只都轮得到
            lick(p, WHO[(n + k * 2) % 4], at, n // 2 + k)
        if n == 71:
            p.fill(at + 8, 2)
    chorus(p, 72 * 16, 2)
    chorus(p, 80 * 16, 1)
    chorus(p, 88 * 16, 2)
    parts = p.groups({**LEVELS, "brass": (-17.8, 0.22, 0.25), "accordion": (-19.2, 0.22, 0.2)}, {"back": BACK, "mango": ("lead", "lead2"), "roe": ("shamisen",), "eel": ("accordion",), "avocado": ("brass",)})
    end = count(p, 96)
    swell = p.level(((0, -0.8), (15.9, -0.8), (16, -1.6), (24, -1.2), (31.5, 0), (32, 0.3), (63.9, 0.4), (64, 1.5), (97, 1.5)))
    parts = {k: x * swell for k, x in parts.items()}
    gain = -13.3 - loud(sum(parts.values())[:, :end])
    out = {}
    for k, x in parts.items():
        x = glue(x) if k == "back" else x
        if k == "back":
            x = x * db(loud(parts[k]) - loud(x))
        out[k], pressed = ceiling(x * db(gain), 0.80 if k == "back" else 0.6)
        out[k] = seam(out[k], end, count(p, 64))
        save("fight_" + k, out[k])
        print("    限幅最多", round(float(pressed), 1))
    mixed, pressed = ceiling(sum(out.values()))
    save("fight", mixed)
    bar = 16 * s.step
    note("fight", {"一层": 0, "二层": 32 * bar, "三层": 64 * bar, "end": 96 * bar})


# ---- 四段狂暴 ----
PRE = 1.5  # 引燃到爆火，正好 90 步


def rage(p, name, bars, loop, marks, levels, arc, target, echo=3, drive=None):
    """收尾工序：前面留 1.5 秒的引子，第 0 小节落在爆火那一刻。"""
    if drive:
        p.drive = drive
    x = p.groups(levels, {"all": tuple(p.s.bus) + ("gtr_L", "gtr_R", "lead", "lead2")}, echo)["all"]
    bar = 16 * p.s.step
    at, val = zip(*arc)
    x = x * db(np.interp((np.arange(p.s.n) / SR - PRE) / bar, at, val))
    x, pressed = master(x, target)
    end, back = int(round((PRE + bars * bar) * SR)), int(round((PRE + loop * bar) * SR))
    save(name, seam(x, end, back))
    print("    限幅最多", round(float(pressed), 1))
    note(name, {"bar": bar, "loop": PRE + loop * bar, "end": PRE + bars * bar, **{k: PRE + v * bar for k, v in marks.items()}})


def start(bpm, bars):
    """谱子整体往后挪 1.5 秒，给引子留地方。返回乐队和第 0 小节的位置（十六分音符）。"""
    p = Players(bpm, bars + 2)
    zero = PRE / p.s.step
    # 混战被掐断的那一下，余音垫在引子底下
    strike(p, 0, 40, PRE / p.s.step * 0.8)
    swell = noise(1.35, 500, 9000, ((0, 0), (0.6, 0.15), (0.97, 1), (1, 0)))
    p.s.add("air", 0, swell, 1.0, 0.0, 0.15)
    return p, zero


def mango():
    """安可：迪斯科放克。和弦换成 C D Em Bm，一下子亮起来。"""
    p, z = start(120, 36)
    s = p.s
    roots = (36, 38, 40, 35, 36, 43, 45, 47)
    stab = ((64, 67, 71), (66, 69, 74), (67, 71, 74), (66, 69, 74), (64, 67, 71), (67, 71, 74), (67, 72, 76), (69, 75, 78))

    def slap(at, r, busy, vel=108):
        for w, o, d in ((0, 0, 2), (3, 12, 1), (4, 0, 1), (6, 12, 2), (8, 0, 2), (10, 7, 1), (11, 12, 1), (12, 10, 2), (14, 12, 2)) if busy else ((0, 0, 3), (6, 12, 1), (7, 0, 1), (10, 7, 2), (14, 10, 2)):
            s.sf("bass", SLAP, at + w, r + o, d * 0.9, vel if o == 0 else vel - 6, 0, 0.04)

    def chank(at, chord, vel, thick=True):
        for w in range(16) if thick else (2, 5, 8, 11, 14):
            open_ = w in (0, 3, 6, 11, 14)
            for k in chord:
                s.sf("funk", FUNK, at + w, k, 0.9 if open_ else 0.35, vel if open_ else vel - 34, 0.55, 0.03)

    def clap(at, vel):
        for w in (4, 12):
            for q in range(3):
                s.sf("clap", STICK, at + w, 39, 1, vel - q * 12, (-0.5, 0.5, 0)[q], 0.15, q * 0.011 + RNG.normal(0, 0.003))
    for q, k in enumerate((64, 67, 69, 71, 74, 76)):
        horns(p, z - 6 + q, (k,), 0.9, 92 + q * 4)
    for n in range(36):
        at, r = z + n * 16, roots[n % 8]
        low, push, peak, solo = n < 8, 8 <= n < 12, 12 <= n < 28, n >= 28
        slap(at, r, not low or n >= 4, 96 if low else 110)
        if low:
            # 一束聚光灯：响指、贝斯，观众慢慢跟着拍手
            for w in (4, 12):
                s.sf("stick", STICK, at + w, 37, 1, 84, 0.2, 0.2)
            if n >= 2:
                for w in range(0, 16, 2):
                    p.hit("HihatClosed", at + w, 0.18 + 0.03 * n)
            if n >= 4:
                clap(at, 66 + 8 * (n - 4))
                p.kick(at, 0.6)
                p.kick(at + 8, 0.6)
                chank(at, stab[n], 70, False)
        else:
            for w in (0, 4, 8, 12):
                p.kick(at + w, 0.92)
            for w in range(0, 16, 2):
                p.hit("HihatOpen" if w % 4 == 2 else "HihatClosed", at + w, 0.55 if w % 4 == 2 else 0.4)
            clap(at, 104)
            if not solo:
                chank(at, stab[n % 8], 92)
            if not (n in (11, 27, 35)):
                for w in (4, 12):
                    p.snare(at + w, 0.72)
            else:
                p.snare(at + 4, 0.75)
                p.fill(at + 8, 2)
            if n in (8, 12, 16, 20, 24, 28, 32):
                p.hit("CrashL", at, 0.85)
        if push:
            for k in stab[n % 8]:
                s.sf("strings", STRINGS, at, k + (n - 8) * 0, 15, 70 + 12 * (n - 8), -0.3, 0.1)
            for w, d in ((0, 1), (3, 1), (6, 2)):
                horns(p, at + w, stab[n % 8], d, 88 + 8 * (n - 8))
            for w in range(8, 16):
                s.sf("strings", STRINGS, at + w, (64, 66, 67, 69, 71, 74, 76, 78)[w - 8] + (12 if n == 11 else 0), 0.9, 84 + 6 * (n - 8), -0.3, 0.06)
        if peak:
            for w, d in ((2, 1), (6, 1), (10, 2), (14, 1)) if n % 2 == 0 else ((2, 1), (6, 1), (8, 1), (10, 1), (12, 3)):
                horns(p, at + w, stab[n % 8], d, 106)
            p.riff(at, [(0, "P", r if r >= 35 else r + 12, 7), (8, "P", r if r >= 35 else r + 12, 7)], 0.5, "LR", False)
            # 弦乐从高处往下冲
            if n % 4 == 3:
                for q, k in enumerate((88, 86, 83, 81, 79, 78, 76, 74)):
                    s.sf("strings", STRINGS, at + 8 + q, k, 0.95, 100, -0.3, 0.06)
    # 低：主题只弹一半，弹得懒洋洋的，用干净的电吉他
    for w, k, d, n in theme(range(8)):
        if n in (0, 1, 2, 4, 5):
            s.sf("guitar", CLEAN, z + w, k - 12, d * 0.9, 84, -0.2, 0.25)
            s.sf("guitar", CLEAN, z + w, k, d * 0.9, 66, -0.2, 0.25)
    for lap in range(2):
        for w, k, d, n in theme():
            at = z + (12 + lap * 8) * 16 + w
            p.sing(p.lead, at, k, d, 1.0, 1.0 if d >= 6 else 0.0)
            s.sf("strings", STRINGS, at, k + (12 if k < 79 else 0), d * 0.95, 92, -0.3, 0.1)
            horns(p, at, (k - 12,), d, 100) if d >= 4 else None
            if lap:
                p.sing(p.second, at, UPPER_AT.get((n, k), UPPER[k]), d, 0.95)
    solo = ((0, 83, 3), (3, 81, 1), (4, 79, 2), (6, 76, 2), (8, 79, 1), (9, 81, 1), (10, 83, 6), (16, 86, 3), (19, 83, 1), (20, 81, 2), (22, 79, 2), (24, 81, 8),
            (32, 83, 1), (33, 86, 1), (34, 88, 4), (38, 86, 2), (40, 83, 2), (42, 81, 2), (44, 79, 4), (48, 78, 3), (51, 79, 1), (52, 81, 2), (54, 83, 2), (56, 81, 4), (60, 78, 4),
            (64, 79, 2), (66, 76, 2), (68, 79, 2), (70, 83, 2), (72, 88, 8), (80, 86, 2), (82, 83, 2), (84, 81, 2), (86, 79, 2), (88, 83, 8),
            (96, 84, 2), (98, 83, 2), (100, 81, 2), (102, 79, 2), (104, 81, 1), (105, 83, 1), (106, 84, 1), (107, 86, 1), (108, 88, 4), (112, 87, 6), (118, 83, 2), (120, 81, 2), (122, 78, 2), (124, 75, 4))
    for w, k, d in solo:
        p.sing(p.lead, z + 28 * 16 + w, k, d, 1.0, 1.5 if d >= 4 else 0.0)
    for n in range(28, 36):
        for w in (2, 6, 11):
            horns(p, z + n * 16 + w, stab[n % 8], 1, 92)
        for w in (0, 3, 6, 10, 14):
            for k in stab[n % 8]:
                s.sf("funk", FUNK, z + n * 16 + w, k, 0.8, 88, 0.55, 0.03)
    levels = {**LEVELS, "gtr_L": (-27, 0, .1), "gtr_R": (-27, 0, .1), "guitar": (-18.5, .3, .2), "lead": (-16.5, .25, .1), "strings": (-20.5, .3, .2), "brass": (-19.5, .2, .25),
              "funk": (-22.5, .1, .15), "bass": (-16.5, 0, 0), "kick": (-16.5, 0, .05), "metal": (-26, 0, .1)}
    rage(p, "mango", 36, 8, {"低": 0, "推": 8, "高潮": 12, "高潮二": 20, "变化": 28}, levels, ((-1, -2), (0, -3.8), (7.9, -3), (8, -2.5), (11.5, -1), (12, 0.5), (40, 0.5)), -13.2, 3, 14)


def roe():
    """影分身：三味线速度金属。"""
    p, z = start(180, 48)
    s = p.s
    for q, k in enumerate((88, 83, 79, 77, 76, 72, 71, 65)):
        pluck(p, z - 10 + q * 1.1, k, 2, 70 + 5 * q, 0.7 - 0.2 * q)
    talk = [(0, -0.75, ((0, 59, 2), (2, 59, 2), (4, 64, 6))), (1, 0.75, ((2, 65, 2), (4, 64, 6))), (2, -0.75, ((0, 59, 2), (2, 59, 2), (4, 67, 6))), (3, 0.75, ((0, 69, 2), (2, 67, 2), (4, 65, 2), (6, 64, 6))),
            (4, 0.75, ((0, 59, 2), (2, 59, 2), (4, 64, 6))), (4, -0.75, ((8, 71, 2), (10, 71, 2), (12, 76, 4))), (5, 0.0, ((2, 77, 2), (4, 76, 4), (10, 72, 2), (12, 71, 4))),
            (6, -0.75, ((0, 59, 2), (2, 59, 2), (4, 67, 4))), (6, 0.75, ((8, 71, 2), (10, 71, 2), (12, 79, 4))), (7, 0.0, ((0, 81, 2), (2, 79, 2), (4, 77, 2), (6, 76, 2), (8, 72, 2), (10, 71, 2), (12, 65, 2), (14, 64, 2)))]
    for n, pan, notes in talk:
        for w, k, d in notes:
            pluck(p, z + n * 16 + w, k, d + 0.9, 92 + n * 3, pan)
    for n in range(8):
        for w in (0, 3, 6, 10, 12):
            s.sf("stick", STICK, z + n * 16 + w, 37, 1, 96 if w in (0, 12) else 74, 0.1, 0.1)
        if n >= 2:
            for w in range(0, 16, 2):
                p.hit("HihatClosed", z + n * 16 + w, 0.2 + 0.02 * n + (0.1 if w % 4 == 0 else 0))
                s.sf("bass", BASS, z + n * 16 + w, 28 if n % 4 != 3 else 29, 1.0, 70 + n * 3, tail=0.02)
    for n in range(8, 14):
        grow, root, fast, at = (n - 8) / 6, (40, 40, 41, 41, 36, 38)[n - 8], n >= 12, z + n * 16
        p.riff(at, [(w, "c", root, 1 if fast else 2) for w in range(0, 16, 1 if fast else 2)], 0.62 + 0.36 * grow)
        for w in range(0, 16, 2):
            p.hit("Tom4" if w % 4 else "Tom3", at + w, 0.35 + 0.4 * grow)
        if fast:
            for w in range(16):
                p.kick(at + w, 0.7, True)
        if n >= 10:
            for w in (4, 12):
                p.snare(at + w, 0.6 + 0.2 * grow)
        for w, k in ((0, 64), (8, 65)) if n < 10 else ((0, 67), (8, 69)) if n < 12 else ((0, 72), (8, 76)) if n == 12 else ((0, 74), (8, 78)):
            buzz(p, at + w, k, 8, 88 + 22 * grow, -0.7 if (w == 0) == (n % 2 == 0) else 0.7)
    top = z + 14 * 16
    p.riff(top, [(0, "P", 35, 16), (16, "P", 35, 4), (20, "P", 35, 4), (24, "P", 35, 3)])
    p.hit("CrashL", top, 0.9)
    for q in range(27):
        p.snare(top + q, 0.4 + 0.55 * q / 27)
        p.kick(top + q, 0.75, True)
    for q, k in enumerate((71, 72, 75, 76, 78, 79, 81, 83)):
        buzz(p, top + q * 2, k, 2, 112)
    buzz(p, top + 16, 83, 11, 118)
    for q, k in enumerate((71, 75, 78)):
        pluck(p, top + 29 + q, k, 1, 124, 0.0)

    def run(base, lap):
        for n in range(8):
            at, root = base + n * 16, ROOTS[n]
            p.riff(at, [r for w in (0, 8) for r in ((w, "P", root, 2), (w + 2, "c", root, 1), (w + 3, "c", root, 1), (w + 4, "P" if w == 8 else "c", root, 2), (w + 6, "c", root, 1), (w + 7, "c", root, 1))])
            last = n == 7
            if lap == 0:
                p.beat(at, range(16), (4, 12), "RideL", 4, 0.75, "CrashL" if n % 2 == 0 else None, True)
            else:
                p.beat(at, (0, 3, 4, 7, 8, 11, 12, 15), (2, 6, 10, 14) if not last else (2, 6), "CrashR" if n % 2 else "RideL", 4, 0.72, "CrashL" if n % 2 == 0 else None, True)
            if last:
                p.fill(at + 8, 2)
        for w, k, d, n in theme():
            buzz(p, base + w, k, d, 116, 0.0 if lap == 0 else -0.45)
            p.sing(p.lead, base + w, k - (12 if lap == 0 else 0), d, 1.0, 1.0 if d >= 6 else 0.0)
            if lap:
                p.sing(p.second, base + w, UPPER_AT.get((n, k), UPPER[k]), d, 0.95)
    run(z + 16 * 16, 0)
    run(z + 24 * 16, 1)
    # 变化：鼓放慢一半，三个分身一人一小节，最后叠在一起
    for n in range(32, 40):
        at, root = z + n * 16, (40, 41, 40, 38, 40, 41, 43, 35)[n - 32]
        p.riff(at, [(0, "P", root, 6), (6, "c", root, 2), (8, "P", root, 4), (12, "c", root, 1), (13, "c", root, 1), (14, "c", root, 2)])
        p.beat(at, (0, 6, 7, 12, 13, 14), (8,) if n < 39 else (), "CrashR", 4, 0.66, "CrashL" if n % 4 == 0 else None, True)
        if n == 39:
            p.fill(at, 4)
        rows = (((0, 76), (1, 77), (2, 76), (3, 71), (4, 72), (5, 71), (6, 69), (7, 71), (8, 76), (9, 77), (10, 79), (11, 77), (12, 76), (13, 72), (14, 71), (15, 69)),
                ((0, 77), (1, 79), (2, 77), (3, 76), (4, 77), (5, 76), (6, 72), (7, 76), (8, 77), (9, 81), (10, 79), (11, 77), (12, 76), (13, 77), (14, 76), (15, 72)),
                ((0, 83), (1, 81), (2, 79), (3, 81), (4, 79), (5, 77), (6, 79), (7, 77), (8, 76), (9, 77), (10, 76), (11, 72), (12, 76), (13, 72), (14, 71), (15, 65)))[n % 3]
        for w, k in rows:
            pluck(p, at + w, k, 0.5, 118 if w % 4 == 0 else 104, (-0.75, 0.75, 0.0)[n % 3])
    run(z + 40 * 16, 1)
    levels = {**LEVELS, "bass": (-20.0, 0, 0), "shamisen": (-16.5, 0.24, 0.25), "lead": (-17.5, 0.3, 0.1)}
    rage(p, "roe", 48, 8, {"低": 0, "推": 8, "高潮": 16, "高潮二": 24, "变化": 32, "最后": 40}, levels, ((-1, -3), (0, -2.2), (3.9, -2.8), (4, -4), (7.9, -4.3), (8, -4.8), (13.9, -2), (15.7, 0), (16, 0.8), (32, 0.2), (40, 0.8), (51, 0.8)), -13.0)


def eel():
    """踩板冲浪：海盗金属。每拍三连，像船在浪上颠。"""
    p, z = start(150, 40)
    s = p.s

    def sail(w):
        return lilt(w)
    for q, k in enumerate((59, 64, 67, 71)):
        squeezebox(p, z - 5.34 + q * 4 / 3, k, 1.3, 84 + 8 * q)

    def drum(at, vel):
        s.sf("boom", TAIKO, at, 45, 4, int(127 * vel), -0.1, 0.5)
        p.hit("Tom4", at, vel * 0.8)
    roots = ROOTS
    for n in range(8):
        # 低：浪一下一下拍过来，手风琴在远处
        at = z + n * 16
        drum(at, 0.75 + 0.02 * n)
        drum(at + 8 + 8 / 3, 0.45 + 0.03 * n)
        drum(at + 12, 0.6 + 0.03 * n)
        if n % 2 == 0:
            s.add("air", at, noise(3.1, 200, 5000, ((0, 0.1), (0.35, 1), (0.6, 0.5), (1, 0))), 1.0, -0.4 if n % 4 else 0.4)
        s.sf("bass", BASS, at, (28, 24, 31, 26, 28, 24, 33, 35)[n], 15, 84, tail=0.1)
        for k in TRIADS[n]:
            s.sf("accordion", ACCORDION, at, k - 12, 15.5, 58, -0.3, 0.1)
    for w, k, d, n in theme():
        squeezebox(p, z + sail(w), k - 12, d, 88 + n, False, 0.0)
    for n in range(8, 16):
        # 推：奔马的节奏从闷音里起来
        at, grow, root = z + n * 16, (n - 8) / 8, (40, 40, 43, 43, 45, 45, 47, 47)[n - 8]
        p.riff(at, [(b * 4 + t * 4 / 3, "P" if t == 0 and (b == 0 or n >= 12) else "c", root, 4 / 3) for b in range(4) for t in range(3) if t != 1 or n >= 10], 0.65 + 0.35 * grow)
        for b in range(4):
            p.kick(at + b * 4, 0.75 + 0.15 * grow)
            if n >= 12:
                p.kick(at + b * 4 + 8 / 3, 0.75, True)
            p.hit("Tom3" if b % 2 else "Tom4", at + b * 4, 0.5 + 0.3 * grow)
            if n >= 10:
                p.hit("HihatClosed", at + b * 4, 0.45 + 0.2 * grow)
        if n >= 10:
            for w in (4, 12):
                p.snare(at + w, 0.65 + 0.25 * grow)
        up = ((64, 67, 71), (64, 67, 71), (67, 71, 74), (67, 71, 74), (69, 72, 76), (69, 72, 76), (71, 75, 78), (71, 75, 78))[n - 8]
        for q in range(12):
            squeezebox(p, at + q * 4 / 3, up[(0, 1, 2, 1)[q % 4] if n < 12 else q % 3] + (12 if n >= 14 and q >= 6 else 0), 1.25, int(82 + 26 * grow))
        if n == 15:
            for q in range(6):
                p.snare(at + 8 + q * 4 / 3, 0.65 + 0.06 * q)
                p.hit(("Tom1", "Tom1", "Tom2", "Tom2", "Tom4", "Tom4")[q], at + 8 + q * 4 / 3, 0.7)

    def sea(base, lap):
        for n in range(8):
            at, root, last = base + n * 16, roots[n], n == 7
            p.riff(at, [(b * 4 + t * 4 / 3, "P" if t == 0 else "c", root, 4 / 3) for b in range(4) for t in range(3)])
            for b in range(4):
                for t in (0, 2) if lap == 0 else (0, 1, 2):
                    p.kick(at + b * 4 + t * 4 / 3, 0.9 if t == 0 else 0.75, True)
                if not (last and b >= 2):
                    p.hit("RideL" if lap == 0 else ("CrashR" if b % 2 == 0 and n % 2 else "RideL"), at + b * 4, 0.7)
                    p.hit("RideL", at + b * 4 + 8 / 3, 0.5)
            for w in (4, 12) if not last else (4,):
                p.snare(at + w, 0.92)
            if last:
                for q in range(6):
                    p.hit(("Tom1", "Tom2", "Tom2", "Tom3", "Tom4", "Tom4")[q], at + 8 + q * 4 / 3, 0.8)
                    p.snare(at + 8 + q * 4 / 3, 0.6 + 0.05 * q)
            if n % 2 == 0:
                p.hit("CrashL", at, 0.9)
            horns(p, at, (TRIADS[n][0] - 12, TRIADS[n][2] - 12), 7, 100, "trombone", TROMBONE, 0.3)
            horns(p, at + 8, (TRIADS[n][1] - 12, TRIADS[n][2] - 12), 7, 100, "trombone", TROMBONE, 0.3)
        for w, k, d, n in theme():
            at = base + sail(w)
            squeezebox(p, at, k, d, 114, True, -0.25)
            p.sing(p.lead, at, k - (12 if lap == 0 else 0), d, 1.0, 1.0 if d >= 6 else 0.0)
            if lap:
                p.sing(p.second, at, UPPER_AT.get((n, k), UPPER[k]), d, 0.95)
                squeezebox(p, at, UPPER_AT.get((n, k), UPPER[k]), d, 96, False, -0.25)
    sea(z + 16 * 16, 0)
    sea(z + 24 * 16, 1)
    # 变化：浪退下去一点，手风琴转着圈独奏，一路转回推进段
    spin = ((76, 79, 83, 79, 76, 79, 83, 86, 83, 79, 76, 74), (72, 76, 79, 76, 72, 76, 79, 84, 79, 76, 72, 71), (74, 79, 83, 79, 74, 79, 83, 86, 83, 79, 78, 76), (74, 78, 81, 78, 74, 78, 81, 86, 81, 78, 74, 71),
            (76, 78, 79, 81, 83, 81, 79, 78, 76, 78, 79, 81), (84, 83, 81, 79, 76, 79, 84, 83, 81, 79, 76, 72), (81, 84, 88, 84, 81, 84, 88, 86, 84, 83, 81, 79), (78, 83, 87, 83, 78, 83, 87, 86, 83, 81, 78, 75))
    for n in range(32, 40):
        at, root = z + n * 16, roots[n - 32]
        p.riff(at, [(0, "P", root, 7), (8, "P", root, 4), (12, "c", root, 4 / 3), (12 + 4 / 3, "c", root, 4 / 3), (12 + 8 / 3, "c", root, 4 / 3)])
        p.beat(at, (0, 8 / 3, 12), (8,), "CrashR" if n % 2 else "RideL", 4, 0.62, "CrashL" if n % 4 == 0 else None)
        drum(at, 0.9)
        drum(at + 12, 0.7)
        for q, k in enumerate(spin[n - 32]):
            squeezebox(p, at + q * 4 / 3, k, 1.25, 114 if q % 3 == 0 else 102)
    levels = {**LEVELS, "accordion": (-17.0, .25, .2), "lead": (-18.5, .3, .1), "trombone": (-24.0, .25, .3), "boom": (-18.0, .3, .5), "air": (-25.0, .2, 0)}
    rage(p, "eel", 40, 8, {"低": 0, "推": 8, "高潮": 16, "高潮二": 24, "变化": 32}, levels, ((-1, -3), (0, -6), (7.9, -5), (8, -5), (15.5, -0.5), (16, 0.6), (32, 0), (43, 0.4)), -13.1)


def avocado():
    """果核对攻：又慢又沉，吉他和铜管一来一回。"""
    p, z = start(100, 28)
    s = p.s
    for q in range(4):
        p.hit("Tom4", z - 4 + q, 0.5 + 0.12 * q)
    grind = [(0, "P", 40, 2), (3, "c", 40, 1), (6, "c", 40, 1), (7, "c", 40, 1), (8, "P", 35, 2), (11, "c", 40, 1), (12, "c", 40, 1), (14, "P", 41, 1), (15, "P", 40, 1)]
    grind2 = [(0, "P", 40, 2), (3, "c", 40, 1), (5, "c", 40, 1), (6, "c", 40, 1), (8, "P", 43, 2), (11, "P", 42, 1), (12, "P", 40, 1), (14, "P", 38, 2)]
    hits = (0, 3, 6, 7, 11, 12, 14)

    def answer(at, n, vel=112):
        """铜管接话。"""
        for w, d, c in (((4, 1, 0), (6, 2, 1), (10, 1, 0), (12, 4, 2)), ((2, 2, 1), (6, 1, 0), (8, 2, 2), (12, 4, 2)))[n % 2]:
            keys = ((52, 59, 64), (54, 61, 66), (55, 62, 67))[c]
            horns(p, at + w, keys, d, vel)
            horns(p, at + w, (keys[0] - 12,), d, vel, "trombone", TUBA, 0.1)
    for n in range(4):
        # 低：一记一记，中间空着
        at = z + n * 16
        for w, k, d in ((0, 40, 5), (10, 35, 2), (12, 36, 4)) if n % 2 == 0 else ((0, 40, 5), (8, 43, 2), (10, 42, 2), (12, 38, 4)):
            p.riff(at + w, [(0, "P", k, d)], 0.85)
            p.kick(at + w, 0.9)
            s.sf("boom", TAIKO, at + w, 43, 4, 104, 0, 0.5)
        p.snare(at + 8, 0.7)
        p.hit("RideL", at, 0.5)
        p.hit("RideL", at + 8, 0.45)
        for w, k, d in (((6, 59, 1), (7, 59, 1), (8, 64, 6)), ((4, 67, 3), (7, 66, 1), (8, 64, 6)))[n % 2]:
            horns(p, at + w, (k, k - 12), d, 84 + 4 * n)
    for n in range(4, 8):
        at, grow = z + n * 16, (n - 4) / 4
        root = (40, 41, 43, 47)[n - 4]
        p.riff(at, [(w, "P" if w in (0, 6, 12) else "c", root, 2) for w in range(0, 16, 2)], 0.8 + 0.2 * grow)
        p.beat(at, (0, 3, 6, 8, 11, 14), (4, 12) if n < 7 else (4,), "Tom4", 2, 0.5 + 0.3 * grow, "CrashL" if n == 4 else None)
        for w in (0, 6, 12):
            horns(p, at + w, (root + 12, root + 19, root + 24, root + 24 + (3 if n < 7 else 4)), 2 if w < 12 else 4, int(94 + 20 * grow))
        if n == 7:
            p.fill(at + 8, 2)
    for lap in range(2):
        base = z + (8 + lap * 8) * 16
        for n in range(8):
            at, last, shift = base + n * 16, n == 7, ROOTS[n] - 40
            rows = grind if n % 2 == 0 else grind2
            if lap == 0:
                p.riff(at, [(w, kind, max(35, k + (shift if kind == "c" or w == 0 else shift)), d) for w, kind, k, d in rows])
            else:
                r = ROOTS[n]
                p.riff(at, [(0, "P", r, 3), (3, "c", r, 1), (4, "c", r, 2), (6, "P", r, 2), (8, "P", r, 2), (10, "c", r, 1), (11, "c", r, 1), (12, "P", r, 4)])
            p.beat(at, hits if lap == 0 else (0, 2, 3, 6, 8, 10, 11, 14, 15), (4, 12) if not last else (4,), "CrashR" if n % 4 == 3 else "RideL", 4 if lap == 0 else 2, 0.7, "CrashL" if n % 2 == 0 else None, True)
            if last:
                p.fill(at + 8, 2)
        for w, k, d, n in theme():
            at = base + w
            # 第一遍一人唱两小节，第二遍一起唱
            if lap or n % 4 < 2:
                horns(p, at, (k, k - 12), d, 116)
                horns(p, at, (k - 24 if k != 83 else 55,), d, 108, "trombone", TUBA, 0.1)
            if lap or n % 4 >= 2:
                p.sing(p.lead, at, k, d, 1.05, 1.0 if d >= 6 else 0.0)
                p.sing(p.second, at, UPPER_AT.get((n, k), UPPER[k]) if lap else k - 12, d, 0.95)
    for n in range(24, 28):
        # 变化：一人一小节，越接越快，像球来回打
        at = z + n * 16
        p.riff(at, grind if n % 2 == 0 else grind2)
        p.beat(at, hits, (8,) if n < 27 else (), "CrashR", 4, 0.68, "CrashL" if n % 2 == 0 else None, True)
        answer(at, n, 116)
        lick(p, "mango", at, n) if n % 2 else None
        if n == 27:
            p.fill(at, 4)
    levels = {**LEVELS, "brass": (-17.5, .22, .28), "trombone": (-20.0, .2, .3), "lead": (-17.0, .3, .1), "gtr_L": (-19.5, 0, .18), "gtr_R": (-19.5, 0, .18), "boom": (-20, .3, .5)}
    rage(p, "avocado", 28, 4, {"低": 0, "推": 4, "高潮": 8, "高潮二": 16, "变化": 24}, levels, ((-1, -3), (0, -4.5), (3.9, -4), (4, -3.5), (7.5, -0.5), (8, 0.5), (30, 0.5)), -13.1, 2)


# ---- 打赢 ----
def end():
    """最后一击：全队砸在收尾和弦上，几秒后店里的喇叭又响起来。"""
    p = Players(150, 5)
    s = p.s
    strike(p, 0, 40, 40)
    for q, w in enumerate((3, 6)):
        p.kick(w, 0.9)
        p.snare(w, 0.85)
    p.sing(p.lead, 0, 76, 3, 1.0)
    p.sing(p.lead, 3, 79, 3, 1.0)
    p.sing(p.lead, 6, 88, 34, 1.0, 2.0)
    p.sing(p.second, 6, 83, 34, 0.9, 2.0)
    p.riff(6, [(0, "P", 40, 34)])
    p.hit("CrashR", 6, 1.0)
    p.hit("China", 6, 0.8)
    for k in (52, 64, 71, 76):
        horns(p, 6, (k,), 22, 114)
    for k in (64, 67, 71, 76):
        squeezebox(p, 6, k, 24, 108, False)
    buzz(p, 6, 88, 14, 118, 0.35)
    for q, k in enumerate((88, 83, 79, 76, 71, 67, 64)):
        pluck(p, 21 + q * (1 + 0.12 * q), k, 3, 104 - q * 6, 0.35)
    x = p.groups(LEVELS, {"all": (*BACK, "lead", "lead2", "shamisen", "accordion", "brass")})["all"]
    x, _ = master(x, -13.2)
    n = int(5.2 * SR)
    x = x[:, :n] * np.interp(np.arange(n) / SR, (0, 2.5, 5.2), (1, 0.9, 0)) ** 1.5
    j, song = jazz()
    song *= db(-20.0 - loud(song))
    song = seam(song, count(j, 17), count(j, 1))
    at = int(4.4 * SR)
    out = np.zeros((2, at + song.shape[1]))
    out[:, :n] += x
    rise = np.clip(np.arange(song.shape[1]) / SR / 1.5, 0, 1)
    out[:, at:] += song * rise
    save("end", out)
    note("end", {"loop": at / SR + 16 * j.s.step})


if __name__ == "__main__":
    OUT = sys.argv[2]
    job = sys.argv[1]
    if job.startswith("intro_"):
        intro(job[6:])
    else:
        {"shop": shop, "fight": fight, "mango": mango, "roe": roe, "eel": eel, "avocado": avocado, "end": end}[job]()
