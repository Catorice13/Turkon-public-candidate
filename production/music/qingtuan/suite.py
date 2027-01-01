"""青团&花生之心 · 整首。分段渲染，游戏里按战斗进度接起来。

用法：python suite.py <音色库.sf2> <输出目录> <near|one|two|end>
      python suite.py - <输出目录> demo      把渲染好的几段照游戏里的接法拼成一条试听

near 走近水池（循环），one 苏醒加一阶段，two 转阶段加二阶段，end 击败后的收尾。
one 和 two 都是先放完整段，放完还没打完就从 json 里记的 loop_from 循环。

全程 180 拍/分。只有两条旋律：主旋律「冲锋」归扬琴，「压阵」低八度给大提琴和圆号，用在平缓的地方。
调性：一阶段前后 A 小调，高潮回到 D 小调原调；二阶段 F 小调。
"""
import json
import sys
import wave

import numpy as np

import arrange as A
from arrange import BASS, CELLO, CRASH, GUITAR, HAT, HORNS, KICK, KIT, PAD, SNARE, STRINGS, TAIKO, TOMS, TUBA, YANGQIN
from sf2 import SR, SoundFont
from sketch import BAR, CHORDS, E8, TUNES, band, midi, save_midi, save_wav, times

STEP = 1 / 60
WAKE = 270 * STEP    # 锁门到落地
CHANGE = 150 * STEP  # 血条打空到花生之心迸出来
SEAM = 4             # 循环点往后挪几小节，让前一段的余音先散完
LOW, HOME, HEART = -5, 0, 3  # A 小调、D 小调、F 小调

# 音名 长度（八分音符），每小节加起来是 8。都按 D 小调写，换调时整体平移。
SONG = {
    "冲锋": (TUNES["A_冲锋"]["chords"], TUNES["A_冲锋"]["bars"].replace("\n", "|")),
    # 二阶段的冲锋：节奏和走向不变，只把每个乐句的句尾改到 A 大和弦上，多了升 C，更紧
    "冲锋_心": ("Dm Dm Gm A Dm Dm Bb A Bb C Dm Am Gm A A Dm",
              "A4 2 D5 3 C5 1 D5 2|F5 3 G5 1 A5 4|Bb5 3 A5 3 G5 2|A5 3 G5 1 E5 4|A5 3 G5 3 F5 2|A5 2 C6 2 A5 2 G5 2|F5 3 G5 3 A5 2|E5 4 C#5 4|"
              "F5 2 F5 1 G5 1 A5 2 F5 2|G5 3 E5 3 C5 2|D5 2 F5 2 A5 4|C6 3 A5 3 G5 2|Bb5 3 A5 3 G5 2|A5 3 G5 3 E5 2|C#6 4 A5 2 C#6 2|D6 8"),
    # 铜管托在冲锋下面的长音。从压阵的头两个音长出来，配的是冲锋的和弦
    "托": (TUNES["A_冲锋"]["chords"],
          "D5 4 A5 4|A5 6 F5 2|F5 4 Bb5 4|G5 4 E5 4|D5 4 A5 4|F5 4 D5 4|D5 4 F5 4|E5 4 G5 4|F5 4 D5 4|G5 4 E5 4|A5 4 F5 4|E5 4 C5 4|D5 4 G5 4|E5 4 G5 4|E5 4 A5 4|D5 8"),
    "托_心": ("Dm Dm Gm A Dm Dm Bb A Bb C Dm Am Gm A A Dm",
            "D5 4 A5 4|A5 6 F5 2|G5 4 D5 4|A5 4 E5 4|D5 4 A5 4|F5 4 D5 4|D5 4 F5 4|E5 4 C#5 4|F5 4 D5 4|G5 4 E5 4|A5 4 F5 4|E5 4 C5 4|D5 4 G5 4|E5 4 A5 4|C#5 4 E5 4|D5 8"),
    "压阵": (TUNES["C_压阵"]["chords"], TUNES["C_压阵"]["bars"].replace("\n", "|")),
}
# 用轮音的地方：（小节，第几个音）。都在句尾的长音上，约占旋律的 18%
ROLLS = {"冲锋": {(3, 0), (7, 0), (10, 2), (14, 0), (15, 0)}, "冲锋_心": {(3, 2), (7, 1), (10, 2), (14, 0), (15, 0)}}
SHORT = (0, 1, 2, 3, 4, 5, 14, 15)  # 冲锋的八小节版


def read(name):
    names, text = SONG[name]
    out = []
    for n, bar in enumerate(text.split("|")):
        w = bar.split()
        notes = [(midi(w[i]), float(w[i + 1]), (n, i // 2) in ROLLS.get(name, ())) for i in range(0, len(w), 2)]
        assert sum(n[1] for n in notes) == BAR, (name, bar)
        out.append(notes)
    names = names.split()
    assert len(names) == len(out), name
    return list(zip(names, out))


def place(name, up):
    root, tones = CHORDS[name]
    root += up
    root -= 12 if root > 43 else 0
    root += 12 if root < 33 else 0
    return root, [t + up for t in tones]


def sing(s, at, notes, up, vel=108, line=88, rolls=False, grand=False):
    """扬琴唱一小节，大提琴低八度把音连起来。grand 是高潮的唱法：越往上越用力，低八度双打，小提琴声部齐奏。"""
    pos = at
    for m, d, roll in notes:
        hit = vel
        if grand:
            hit = int(min(126, vel + (6 if pos == at else 0) + max(-6, (m - 76) * 0.9)))
        m += up
        s.notes.append((pos, d, m))
        s.tune("lead", YANGQIN, pos, m, int(d) if roll else d, hit, roll and rolls)
        if grand:
            if not roll:
                s.play("lead", YANGQIN, pos, m - 12, d + 0.3, int(hit * 0.72), 0.1, tail=0.4)
            s.play("high", STRINGS, pos - 0.08, m, d + 0.15, min(124, hit), 0.15, tail=0.2)
        if line:
            s.play("line", CELLO, pos - 0.12, m - 12, d + 0.25, line, tail=0.25)
        pos += d


def hum(s, at, notes, up, vel=104, horn=88):
    """大提琴和圆号低八度唱「压阵」，长音之间不断开。"""
    pos = at
    for m, d, _ in notes:
        m += up - 12
        s.low.append((pos, d, m))
        s.play("deep", CELLO, pos - 0.15, m, d + 0.35, vel, -0.1, tail=0.35)
        if horn:
            s.play("deep", HORNS, pos, m, d + 0.1, horn, 0.2, tail=0.25)
        pos += d


def shoulder(s, p, name, up, bars=None, vel=108):
    """铜管在冲锋下面托着：圆号低八度，大号再低八度。桥段的低音就这样接进高潮。"""
    for _, notes in rows(name, bars):
        pos = p
        for m, d, _ in notes:
            m += up
            s.low.append((pos, d, m - 12))
            s.play("brass", HORNS, pos, m - 12, d + 0.1, vel, -0.15, tail=0.2)
            s.play("brass", TUBA, pos, m - 24, d + 0.05, vel, 0.1, tail=0.15)
            pos += d
        p += BAR


def groove(s, at, n, name, up, feel, fill=False):
    """平缓段落的伴奏。feel：静 只有拨弦和铺底，缓 半速鼓，走 八分往前走，压 重鼓半速。"""
    root, tones = place(name, up)
    scale = tones + [tones[0] + 12]
    for t in tones:
        s.play("pad", PAD, at, t - 12, BAR, 86, tail=0.6)
    for q in range(8):
        s.play("arp", GUITAR, at + q, scale[(0, 2, 1, 2, 3, 2, 1, 2)[q]] - 12, 1.5, (92 if q % 4 == 0 else 72) - (10 if feel == "静" else 0), -0.4, tail=0.5)
    if feel == "静":
        return
    hits = {"缓": [(0, 4), (4, 3), (7, 1)], "走": [(w, 1) for w in range(8)], "压": [(0, 4), (4, 3), (7, 1)]}[feel]
    for w, d in hits:
        s.play("bass", BASS, at + w, root, d * 0.92, 108 if w in (0, 4) else 88, tail=0.05)
        if feel == "压" or (feel == "走" and w in (0, 3, 4, 6)):
            A.chord(s, at + w, root, d if feel == "压" else 0.9, 112)
    for w in {"缓": (0, 3), "走": (0, 2, 4, 6), "压": (0, .5, 3, 5.5, 7)}[feel]:
        s.play("drum", KIT, at + w, KICK, 1, 112 if w in (0, 4) else 92)
    for w in (2, 6) if feel == "走" else (4,):
        s.play("drum", KIT, at + w, SNARE, 1, {"缓": 82, "走": 100, "压": 120}[feel])
    for w in range(0, 4 if fill else 8):
        s.play("drum", KIT, at + w, HAT, 1, (78 if w % 2 == 0 else 60) - (12 if feel == "缓" else 0), -0.35)
    if fill:
        for q in range(8):
            s.play("drum", KIT, at + 4 + q / 2, TOMS[q // 2], 1, 84 + 4 * q, 0.4 - q / 9)
    if n % 8 == 0:
        s.play("drum", TAIKO, at, 45, 4, 104, tail=1.0)
        s.play("drum", KIT, at, CRASH, 8, 74 if feel == "缓" else 98, 0.3)
    if feel != "缓":
        for t in tones:
            s.play("str", STRINGS, at, t, BAR, 92, tail=0.2)


def rows(name, bars=None):
    all_ = read(name)
    return all_ if bars is None else [all_[i] for i in bars]


def calm(s, p, name, feel, up, bars=None, last=True, **how):
    """平缓的一段。冲锋给扬琴，压阵给大提琴和圆号。last 是末小节加不加过门。"""
    part = rows(name, bars)
    for n, (chord, notes) in enumerate(part):
        groove(s, p, n, chord, up, feel, last and n == len(part) - 1 and feel != "静")
        (hum if name == "压阵" else sing)(s, p, notes, up, **how)
        p += BAR
    return p


def full(s, p, name, up, level, bars=None, beat=0.0, throb=0.0, vel=112, brass=False, bells=False):
    """全奏的一段。beat 是心跳，throb 是低频脉动，brass 是铜管托底，bells 是每四小节一声编钟，都只在二阶段用。"""
    s.bright = True
    if brass:
        shoulder(s, p, "托_心" if name == "冲锋_心" else "托", up, bars)
    for n, (chord, notes) in enumerate(rows(name, bars)):
        A.full_bar(s, p, n, n, chord, up, level)
        sing(s, p, notes, up, vel, 94, True, True)
        if bells and n % 4 == 0:
            A.ring(s, p, (62 if n % 8 == 0 else 69) + up, False, 1.3)
        if throb:
            A.pulse(s, p, place(chord, up)[0], 1, throb)
        if beat:
            A.heartbeat(s, p, beat)
            A.heartbeat(s, p + 4, beat * 0.9)
        p += BAR
    s.bright = False
    return p


def lift(s, p, up, top, brass=False):
    """两小节推进：停在下一个调的属和弦上，鼓越来越密，最后一拍全体停住，只剩扬琴刮上去接旋律。
    brass 时铜管从桥段的低音一级一级往上叫。"""
    A.build(s, p, "A", 2, up, 2)
    root, tones = place("A", up)
    for q in range(14):
        s.play("bass", BASS, p + q, root, 0.9, 84 + 2 * q, tail=0.04)
    for t in tones:
        s.play("horn", HORNS, p, t - 12, 2 * BAR - 2, 100, tail=0.1)
    if brass:
        for w, d, t, vel in ((0, 4, tones[0] - 12, 92), (4, 4, tones[2] - 12, 102), (8, 6, tones[0], 116)):
            s.play("brass", HORNS, p + w, t, d, vel, -0.15, tail=0.15)
            s.play("brass", TUBA, p + w, t - 12, d, vel, 0.1, tail=0.15)
            s.low.append((p + w, d, t))
    p += 2 * BAR
    s.bright = True
    s.sweep(p, top, 62 + up, 3.0, 108)
    s.bright = False
    return p


def loop_clip(name, sec, over=1.2):
    """环境声接成任意长，接头处交叉淡化。"""
    x = A.clip(name)
    k = int(over * SR)
    ramp = np.linspace(0, 1, k)
    out = x
    while out.shape[1] < sec * SR:
        out = np.concatenate([out[:, :-k], out[:, -k:] * np.sqrt(1 - ramp) + x[:, :k] * np.sqrt(ramp), x[:, k:]], 1)
    return out[:, :int(sec * SR)]


def water(s, a, b, gain, rise=1.2, drop=1.2):
    """从 a 秒到 b 秒的水声和竹叶。"""
    n = int((b - a) * SR)
    t = np.arange(n) / SR
    shape = np.clip(t / rise, 0, 1) * np.clip((b - a - t) / drop, 0, 1) * gain
    for name, g in (("brook", 1.0), ("trees", 0.8)):
        s.sound("amb", a, loop_clip(name, b - a + 0.1)[:, :n] * shape, g)


def drips(s, rows):
    for sec, name, g, pan in rows:
        s.sound("amb", sec, A.clip(name), g, pan)


# ---- 早市的回响：只加在音乐文件里，不经过游戏的音效混响 ----
def lake(x):
    """空旷的水面：两下越来越远、一左一右的回声，再是一片长长的余响。"""
    n = x.shape[1]
    dry = np.stack([band(c, 300, 6000) for c in x])
    far = np.zeros_like(dry)
    for eighths, g, hi, side in ((3, .34, 3200, .7), (6, .16, 2200, -.7)):
        k = int(eighths * E8 * SR)
        moved = band(np.concatenate([np.zeros(k), dry.mean(0)[:-k]]), 300, hi)
        far += np.stack([moved * np.sqrt(1 - side), moved * np.sqrt(1 + side)]) * g
    tail = times(3.2)
    rng = np.random.default_rng(5)
    hall = []
    for c in dry + far * 0.4:
        noise = rng.normal(size=len(tail))
        # 高音先散、低音留得久；头 45 毫秒空着，听起来墙很远
        ir = band(noise, 300, 1500) * np.exp(-tail * 1.8) * 1.3 + band(noise, 1500, 4500) * np.exp(-tail * 3.2)
        ir *= np.clip((tail - 0.045) / 0.03, 0, 1)
        ir /= np.sqrt((ir ** 2).sum())
        size = 1 << int(np.ceil(np.log2(n + len(ir))))
        hall.append(np.fft.irfft(np.fft.rfft(c, size) * np.fft.rfft(ir, size), size)[:n])
    return far + np.stack(hall) * 0.5


def curve(s, points):
    """points 是 (小节, 值)，中间直线过渡。"""
    where = np.arange(0, s.n, 512) / SR / (E8 * BAR)
    bars, values = zip(*points)
    return np.interp(np.arange(s.n), np.arange(0, s.n, 512), np.interp(where, bars, values))


def limit(x, top=0.89):
    """限幅：提前 6 毫秒把音量按下去，慢慢放回来。波形不削顶，不会有破音。"""
    size = 64
    n = x.shape[1] // size + 1
    peak = np.zeros(n)
    for c in np.abs(x):
        peak = np.maximum(peak, np.pad(c, (0, n * size - len(c))).reshape(n, size).max(1))
    want = np.minimum(1, top / np.maximum(peak, 1e-9))
    ahead = np.lib.stride_tricks.sliding_window_view(np.pad(want, (4, 4), constant_values=1), 9).min(1)
    gain = np.ones(n)
    now = 1.0
    back = 1 - np.exp(-size / SR / 0.12)
    for i, w in enumerate(ahead):
        now = w if w < now else now + (w - now) * back
        gain[i] = now
    gain = np.convolve(np.pad(gain, (2, 2), mode="edge"), np.ones(5) / 5, "valid")
    return x * np.interp(np.arange(x.shape[1]), np.arange(n) * size + size / 2, gain), gain


def mix(s, levels, full, target, wet, arc=((0, 0),)):
    """full 是对响度用的那几小节，target 是这几小节混好以后的响度。wet 是主奏乐器进水面回响的量。"""
    per = BAR * E8 * SR
    span = slice(int(full[0] * per), int(full[1] * per))
    if "gtr" in s.bus:
        s.bus["gtr"] = A.amp(s.bus["gtr"])
    if "bass" in s.bus:
        s.bus["bass"] = np.stack([band(np.tanh(x * 3) * 0.6 + x, 36, 1800) for x in s.bus["bass"]])
    env = np.convolve(np.abs(s.bus["lead"]).sum(0)[::64], np.ones(60) / 60, "same")
    env = np.interp(np.arange(s.n), np.arange(len(env)) * 64, env)
    duck = 1 - 0.22 * np.clip(env / (np.percentile(env[span], 90) + 1e-9), 0, 1)
    give = 1.0
    if "heart" in s.bus:
        h = np.convolve(np.abs(s.bus["heart"][0])[::64], np.ones(30) / 30, "same")
        give = 1 - 0.45 * np.clip(np.interp(np.arange(s.n), np.arange(len(h)) * 64, h / h.max() * 1.6), 0, 1)
    out, near, far = (np.zeros((2, s.n)) for _ in range(3))
    amount = curve(s, wet)
    for k in list(s.bus):
        x = s.bus.pop(k)
        part = x[:, span]
        if np.abs(part).max() < 1e-4:
            part = x[:, np.abs(x).sum(0) > 1e-4]
        if k == "far":
            x = A.room(x, 1.6) + x * 0.35
        elif k == "bell":
            x = x * (levels[k] / np.abs(x).max())
        else:
            x = x * 10 ** ((levels[k] - A.loud(part)) / 20)
        if k in ("gtr", "arp", "str", "pad"):
            x = x * duck
        if k == "drum":
            # 鼓头那一下的尖峰单独压圆，免得限幅时把整首往下拽
            x = np.tanh(x / 0.42) * 0.42
        if k in ("bass", "pulse"):
            x = x * give
        out += x
        if k == "lead":
            far += x * amount
        elif k == "bell":
            far += x * 0.8
        else:
            near += x * A.WET.get(k, 0)
    out += A.room(near, 0.8) + lake(far)
    out = np.stack([band(c, 30, 17500) for c in out]) * 10 ** (curve(s, arc) / 20)
    out *= 10 ** ((target - A.loud(out[:, span])) / 20)
    out, gain = limit(out)
    s.pressed = 20 * np.log10(gain)
    return out


SOFT = {**A.LEVEL, "gtr": -21.0, "bell": 0.16, "amb": -33.0, "far": 0}
HARD = {**A.LEVEL, "heart": -19.5, "bell": 0.26, "amb": -33.0, "far": 0}


def start(font, bars):
    s = A.Band(font, bars)
    s.low = []
    return s


# ---- 几段 ----
def near(font):
    """走近水池。前 4 秒只有水声，然后伴奏慢慢渗进来，扬琴最后才从水对面飘过来。16 小节一圈。
    第一圈是渐入，从第二圈的开头起循环。"""
    late = 22
    s = start(font, 16 + late)
    total = (16 + late) * BAR * E8
    lap = 16 * BAR * E8
    water(s, 0, total, 1.0, 0.8, 0.01)
    for turn in (0, lap):
        for sec, name, g, pan in ((1.6, "paper_1", .16, -.5), (2.7, "drop_1", .35, .4), (5.2, "drop_3", .3, -.3), (7.4, "paper_3", .12, .6), (9.0, "drop_2", .32, .1),
                                  (12.6, "drop_4", .3, -.4), (14.9, "paper_2", .15, .2), (17.8, "drop_1", .3, .3)):
            if turn + sec < total - 3:
                drips(s, [(turn + sec, name, g, pan)])
        for sec, g, pan in ((2.3, .08, .6), (10.6, .06, -.55)):
            if turn + sec < total - 3:
                s.sound("far", turn + sec, A.touch(), g, pan)
    for n in range(16 + late):
        groove(s, n * BAR, n, ("Dm", "Dm", "Bb", "Bb", "Dm", "Dm", "C", "C")[n % 8], LOW, "静")
    # 主旋律的头几个音，放慢一倍，像刚睡醒
    tune = ((4, 77, 6), (4.75, 79, 2), (5, 77, 4), (5.5, 74, 8), (9, 69, 4), (9.5, 74, 6), (10.25, 72, 2), (10.5, 74, 6),
            (12, 77, 6), (12.75, 79, 2), (13, 77, 4), (13.5, 74, 8), (17, 69, 4), (17.5, 74, 6), (18.25, 72, 2), (18.5, 74, 6))
    # 第一圈的扬琴：先只有句尾落下来的那一声，第二句开始才说完整，越来越近
    first = [(5.5, 74, 8, 44), (9.5, 74, 6, 48), (10.5, 74, 6, 52)] + [(b, m, d, 58 + (b - 12) * 2.2) for b, m, d in tune if b >= 12]
    again = [(b + lap, m, d, 78) for lap in (16, 32) for b, m, d in tune if b + lap < 16 + late]
    for b, m, d, vel in first + again:
        s.play("lead", YANGQIN, b * BAR, m + LOW, d, int(vel), tail=0.9)
        s.notes.append((b * BAR, d, m + LOW))
    sec = np.arange(s.n) / SR
    into = np.clip((sec - 4.0) / 5.0, 0, 1) ** 1.5
    for k in ("arp", "pad"):
        s.bus[k] = s.bus[k] * into
    # 远的声音高频先没掉：开头是闷的，走近了才亮
    close = np.clip((sec / (BAR * E8) - 5) / 15, 0, 1)
    dull = np.stack([band(c, 80, 1500) for c in s.bus["lead"]])
    s.bus["lead"] = dull * (1 - close) + s.bus["lead"] * close
    s.bus["lead"] *= 0.45 + 0.55 * close
    levels = {**SOFT, "lead": -20.0, "arp": -25.0, "pad": -29.0, "amb": -25.0}
    return s, mix(s, levels, (22, 32), -27.0, ((0, 2.4), (6, 2.4), (20, .9))), (16, 16 + late)


def one(font):
    """锁门、苏醒、落地，然后一阶段：平缓地起，中段原调高潮，再平缓地收，把劲留给二阶段。"""
    e = WAKE / E8
    s = start(font, int(e / BAR) + 1 + 118 + SEAM)
    leap = 216 * STEP
    water(s, 0, WAKE, 1.0, 0.05, 0.7)
    drips(s, [(0.9, "drop_4", .5, 0), (1.6, "drop_1", .55, .2), (2.2, "drop_3", .6, -.2)])
    A.ring(s, 0, 57, True, 1.1)
    for k, sec in enumerate((0.7, 1.7, 2.5, 3.1)):
        s.sound("heart", sec, A.thump(92, 46, 0.34), 0.42 + 0.14 * k)
    # 走近时的音型一直推到落地，从落地往回数拍子
    for q in range(26):
        go = q / 26
        s.play("arp", GUITAR, e - 26 + q, (57, 64, 60, 64, 69, 64, 60, 64)[(q - 26) % 8] - 12, 1.5, int(66 + 46 * go), -0.3, tail=0.5)
        if q >= 10:
            s.play("bass", BASS, e - 26 + q, 33, 0.9, int(48 + 50 * go), tail=0.05)
        if q >= 18:
            s.play("drum", TAIKO, e - 26 + q, 50, 2, 50 + 7 * (q - 18), tail=0.5)
    for t in (57, 60, 64):
        s.play("pad", PAD, 0, t - 12, e, 80, tail=0.1)
        s.play("str", STRINGS, leap / E8, t, e - leap / E8, 96, tail=0.05)
    p = e
    A.ring(s, p, 57, False, 0.8)
    s.play("drum", TAIKO, p, 45, 4, 120, tail=1.0)
    p = calm(s, p, "冲锋", "走", LOW, vel=102, line=80)
    p = calm(s, p, "压阵", "缓", LOW)
    turn = p
    p = calm(s, p, "冲锋", "走", LOW, vel=106, line=88)
    p = lift(s, p, HOME, 69)
    peak = p
    A.ring(s, p, 62, False, 1.0)
    p = full(s, p, "冲锋", HOME, 1, range(8))
    p = full(s, p, "冲锋", HOME, 1, range(8, 16))
    p = full(s, p, "冲锋", HOME, 2, SHORT)
    down = p
    # 落下来：余音里只剩扬琴和水声
    A.ring(s, p, 50, True, 0.8)
    s.play("drum", KIT, p, CRASH, 8, 96)
    q0 = p
    p = calm(s, p, "冲锋", "静", HOME, range(4), vel=88, line=0)
    water(s, q0 * E8, p * E8, 1.0)
    p = calm(s, p, "压阵", "缓", HOME)
    p = calm(s, p, "冲锋", "走", LOW, vel=102, line=80)
    p = calm(s, p, "压阵", "缓", LOW, range(8), vel=98, horn=76)
    size = round((p - turn) / BAR)
    assert round((p - e) / BAR) == 118
    # 再往后接一小段循环开头，用来对接缝
    calm(s, p, "冲锋", "走", LOW, range(SEAM), last=False, vel=106, line=88)
    e, peak, down = e / BAR, peak / BAR, down / BAR
    end_ = e + 118
    wet = [(0, .9), (e, .5), (peak - 1, .45), (peak, .28), (down, .28), (down + .2, 1.0), (down + 4, 1.0), (down + 5, .55), (end_ + SEAM, .5)]
    # 落地前一瞬收住，落地才显得重。高潮前后都比高潮低
    arc = [(0, -2), (.6, -5), (e - .1, -3), (e - .03, -10), (e, -1.5), (peak - 2, -1.5), (peak - .1, 0), (peak, .5), (down, .5), (down + .1, -1.5), (end_ + SEAM, -1.5)]
    s.marks = {"落地": e, "一阶段高潮": peak, "高潮结束": down}
    return s, mix(s, SOFT, (peak + 8, down), -14.8, wet, arc), (size, end_ + SEAM)


def two(font):
    """转阶段和二阶段。前 2.5 秒只有心跳，花生之心迸出来那一下才爆发。"""
    e = CHANGE / E8
    up = HEART
    s = start(font, int(e / BAR) + 1 + 2 + 126 + SEAM)
    for k, sec in enumerate((0.25, 0.95, 1.5)):
        A.heartbeat(s, sec / E8, 0.6 + 0.12 * k)
    for sec in (1.9, 2.2):
        s.sound("heart", sec, A.thump(96, 48, 0.24), 0.9)
    A.pulse(s, 0, 41, e / BAR, 0.15)
    for t in (65, 68, 72):
        s.play("pad", PAD, 0, t - 12, e, 90, tail=0.1)
    # 倒放的镲：从没有声音吸到爆发那一刻
    crash = s.font.note(128, 16, CRASH, 118, 2.2, tail=0.3)[:, :int(2.0 * SR)][:, ::-1]
    s.sound("drum", CHANGE - crash.shape[1] / SR, crash * np.linspace(0, 1, crash.shape[1]) ** 2, 0.9)

    def stabs(p, chords):
        """齐奏重击，扬琴敲和弦音，最后一下接到旋律。"""
        for chord, hits in chords:
            root, tones = place(chord, up)
            for w in hits:
                A.chord(s, p + w, root, 1.5)
                s.play("bass", BASS, p + w, root, 1.4, 118, tail=0.05)
                s.play("drum", KIT, p + w, KICK, 1, 122)
                s.play("drum", KIT, p + w, SNARE if w else CRASH, 6, 116)
                s.play("drum", TAIKO, p + w, 45, 3, 116, tail=0.8)
                for t in tones:
                    s.play("str", STRINGS, p + w, t, 1.6, 110, tail=0.2)
                s.play("lead", YANGQIN, p + w, tones[2], 1.5, 108, tail=0.6)
                s.play("lead", YANGQIN, p + w, tones[0], 1.5, 96, tail=0.6)
            A.pulse(s, p, root, 1, 0.9)
            A.heartbeat(s, p, 0.9)
            p += BAR
        return p
    p = e
    A.ring(s, p, 65, False, 1.2)
    p = stabs(p, (("Dm", (0, 3, 6)), ("A", (0, 3, 6, 7))))
    first = p
    p = full(s, p, "冲锋_心", up, 1, beat=0.7, throb=0.7)
    p = full(s, p, "冲锋_心", up, 1, throb=0.8)
    turn = p

    def core(p, bars=None):
        """花生之心的一段：压阵的旋律压在最低处，心跳最响，鼓慢一倍。"""
        part = rows("压阵", bars)
        for n, (chord, notes) in enumerate(part):
            groove(s, p, n, chord, up, "压", n == len(part) - 1)
            hum(s, p, notes, up, 112, 104)
            A.pulse(s, p, place(chord, up)[0], 1, 0.8)
            A.heartbeat(s, p, 1.0)
            A.heartbeat(s, p + 4, 0.8)
            p += BAR
        return p
    p = core(p)
    p = lift(s, p, up, 72, True)
    A.ring(s, p, 65, False, 1.0)
    p = full(s, p, "冲锋", up, 2, throb=0.8, brass=True)
    rest = p
    # 喘息：扬琴独自把主旋律唱一句，心跳还在底下
    s.play("drum", KIT, p, CRASH, 8, 100)
    for w in range(8):
        A.heartbeat(s, p + w * 8, 0.6)
    p = calm(s, p, "冲锋", "静", up, range(8), vel=94, line=0, rolls=True)
    for n in range(8):
        A.pulse(s, p + n * BAR, place(TUNES["C_压阵"]["chords"].split()[n], up)[0], 1, 0.15 + 0.08 * n)
        A.heartbeat(s, p + n * BAR, 0.8)
    p = calm(s, p, "压阵", "走", up, range(8), vel=108, horn=96)
    p = lift(s, p, up, 72, True)
    peak = p
    p = full(s, p, "冲锋_心", up, 2, beat=0.7, throb=0.9, brass=True, bells=True)
    A.ring(s, p, 65, False, 1.2)
    p = full(s, p, "冲锋", up, 2, beat=0.7, throb=0.9, vel=116, brass=True, bells=True)
    p = full(s, p, "冲锋", up, 1, SHORT, beat=0.8, throb=1.0, vel=116, brass=True, bells=True)
    p = stabs(p, (("Gm", (0, 3, 6)), ("A", (0, 3, 6, 7))))
    size = round((p - turn) / BAR)
    assert round((p - first) / BAR) == 126, (p - first) / BAR
    core(p, range(SEAM))
    f, turn, rest, peak, end_ = (v / BAR for v in (first, turn, rest, peak, p))
    b = e / BAR
    wet = [(0, .5), (b, .28), (rest, .28), (rest + .2, 1.0), (rest + 8, 1.0), (rest + 9, .3), (end_ + SEAM, .28)]
    arc = [(0, -10), (b - .1, -4), (b - .02, -8), (b, 0), (f, -.8), (turn, -.8), (rest, -.4), (rest + 8, 0), (peak - 2, -1.5), (peak - .1, 0), (peak, 0), (end_, .5), (end_ + .1, -.8), (end_ + SEAM, -.8)]
    s.marks = {"爆发": b, "花生之心": turn, "主旋律回来": turn + 18, "喘息": rest, "最后高潮": peak}
    return s, mix(s, HARD, (peak, peak + 16), -11.8, wet, arc), (size, end_ + SEAM)


def end(font):
    """击败后：最后一击，然后扬琴把主旋律的头一句慢慢放回水面上。"""
    s = start(font, 10)
    up = HEART
    A.finish(s, 0, up)
    for t in (53, 60, 65):
        s.play("pad", PAD, 0, t, 2.4 * BAR, 100, tail=1.0)
    A.heartbeat(s, 6, 0.8)
    A.heartbeat(s, 14, 0.5)
    for b, m, d in ((2.0, 69, 4), (2.5, 74, 6), (3.25, 72, 2), (3.5, 74, 4), (4.0, 77, 6), (4.75, 79, 2), (5.0, 77, 4), (5.5, 74, 14)):
        s.play("lead", YANGQIN, b * BAR, m + up, d, 84, tail=1.2)
        s.notes.append((b * BAR, d, m + up))
    for b, name, d in ((2.4, "Bb", 1.6), (4, "Dm", 4)):
        for t in place(name, up)[1]:
            s.play("pad", PAD, b * BAR, t - 12, d * BAR, 80, tail=1.4)
    A.ring(s, 5.5 * BAR, 65, True, 0.7)
    water(s, 0.4, 10 * BAR * E8 + 2, 1.0, 1.2, 2.5)
    drips(s, [(5.4, "drop_2", .35, .3), (8.3, "drop_1", .3, -.3)])
    levels = {**HARD, "lead": -16.0, "pad": -25.0, "amb": -30.0, "drum": -11.0, "gtr": -14.0}
    x = mix(s, levels, (0, 1), -13.0, ((0, .4), (1, .5), (1.5, 1.0)))
    x[:, -int(2 * SR):] *= np.linspace(1, 0, int(2 * SR))
    return s, x, None


PIECES = {"near": near, "one": one, "two": two, "end": end}


def trim(s, x, loop):
    """切到循环终点，并把最后 15 毫秒接到循环起点前面那一小段，绕回去没有断口。"""
    if loop is None:
        return x, None
    bar = BAR * E8 * SR
    size = int(round(loop[0] * bar))
    stop = int(round(loop[1] * bar))
    x = x[:, :stop].copy()
    back = stop - size
    k = int(0.015 * SR)
    ramp = np.linspace(0, 1, k)
    x[:, -k:] = x[:, -k:] * (1 - ramp) + x[:, back - k:back] * ramp
    return x, back


def load(path):
    with wave.open(str(path)) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, 2).T / 32768


def demo(out):
    """照游戏里的接法：走近 11 秒锁门；一阶段放完整段后渐隐；转阶段渐入；二阶段放完整段后收尾。"""
    info = {k: json.load(open(f"{out}/{k}.json")) for k in ("near", "one", "two")}
    parts = {k: load(f"{out}/{k}.wav") for k in PIECES}
    track = np.zeros((2, int(480 * SR)))

    def put(x, at, stop=None, fade=0.0, rise=0.0):
        x = x.copy()
        if stop is not None:
            a = int(stop * SR)
            x = x[:, :a + int(fade * SR)]
            tail = x.shape[1] - a
            x[:, a:] *= np.cos(np.linspace(0, np.pi / 2, tail))
        if rise:
            k = int(rise * SR)
            x[:, :k] *= np.linspace(0, 1, k)
        a = int(at * SR)
        track[:, a:a + x.shape[1]] += x
    lock = 11.0
    change = lock + info["one"]["full"]
    over = change + info["two"]["full"]
    put(parts["near"], 0, lock, 1.0)
    put(parts["one"], lock, info["one"]["full"], 1.2)
    put(parts["two"], change, info["two"]["full"] - 0.12, 0.12, 0.3)
    put(parts["end"], over)
    marks = {"锁门": lock, **{k: lock + v for k, v in info["one"]["marks"].items()}, "转阶段": change, **{k: change + v for k, v in info["two"]["marks"].items()}, "收尾": over}
    track = track[:, :int(over * SR) + parts["end"].shape[1]]
    print({k: "%d:%04.1f" % (v // 60, v % 60) for k, v in marks.items()}, "%.1f s" % (track.shape[1] / SR), "peak %.3f" % np.abs(track).max())
    save_wav(f"{out}/full.wav", np.clip(track, -0.99, 0.99))
    # 两个循环片段的接头，各听终点前 10 秒和绕回去以后 10 秒，中间隔一秒
    span = 10 * SR
    seams = []
    for k in ("one", "two"):
        back = int(round(info[k]["loop_from"] * SR))
        x = np.concatenate([parts[k][:, -span:], parts[k][:, back:back + span]], 1)
        x[:, :SR // 2] *= np.linspace(0, 1, SR // 2)
        x[:, -SR:] *= np.linspace(1, 0, SR)
        seams += [x, np.zeros((2, SR))]
    save_wav(f"{out}/seams.wav", np.concatenate(seams, 1))


if __name__ == "__main__":
    out, what = sys.argv[2], sys.argv[3]
    if what == "demo":
        demo(out)
    else:
        song, sound, loop = PIECES[what](SoundFont(sys.argv[1]))
        # 文件末尾是循环终点；full 是第一遍完整放完的时刻
        sound, back = trim(song, sound, loop)
        save_wav(f"{out}/{what}.wav", sound)
        save_midi(f"{out}/{what}.mid", song.notes)
        length = sound.shape[1] / SR
        row = {"seconds": length, "loop_from": back and back / SR, "full": loop and length - SEAM * BAR * E8,
               "marks": {k: round(v * BAR * E8, 1) for k, v in getattr(song, "marks", {}).items()},
               "notes": [(a * E8, d * E8, m) for a, d, m in song.notes], "low": [(a * E8, d * E8, m) for a, d, m in song.low]}
        json.dump(row, open(f"{out}/{what}.json", "w"))
        print(what, {k: v for k, v in row.items() if k not in ("notes", "low")}, "peak %.3f" % np.abs(sound).max(), "limiter max %.1f dB, over 2 dB %.1f%%" % (-song.pressed.min(), 100 * (song.pressed < -2).mean()))
