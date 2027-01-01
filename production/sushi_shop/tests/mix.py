"""把声音离线混成文件，不用声卡。
  mix.py game 记录.json 输出.wav   记录由 boss_listen.gd 写，次序和轻重与游戏里一致，房间回声是照总线设置仿的
  mix.py full 记录.json 输出.wav [音乐分贝] [音效|音乐]
                                  音效和音乐一起混，换段、收掉分轨、压低都照记录；最后一个词只出其中一半
  mix.py show 输出.mp3 音乐 音乐分贝 记录.json 从几秒 到几秒 [记录.json 从 到 …]
                                  把几段战斗接起来，底下压着音乐：第一段开场落地时进，打赢时退
  mix.py reel 输出.wav 时间表.md   试听：按招式排好，抬手、出手、后续都照真实步数放
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.ndimage import maximum_filter1d, uniform_filter1d

RATE = 48000
EXPORTS = Path(__file__).resolve().parents[2] / "audio/exports"
DIR = EXPORTS / "sushi"
bank = {}
for path in sorted(DIR.glob("*.wav")):
    word = path.stem
    key = word.rsplit("_", 1)[0] if word.rsplit("_", 1)[1].isdigit() else word
    bank.setdefault(key, []).append(sf.read(path)[0])


def put(out, key, take, at, db, speed=1.0, side=0.0, cut=None):
    lay(out, bank[key][take % len(bank[key])], at, db, speed, side, cut)


def lay(out, x, at, db, speed=1.0, side=0.0, cut=None):
    if abs(speed - 1) > 0.002:
        x = signal.resample(x, round(len(x) / speed))
    if cut is not None:
        n = max(round(cut * RATE), 1)
        x = x[:n + 4000].copy()
        x[n:] *= np.linspace(1, 0, len(x[n:])) ** 2 if len(x) > n else 1
    i = round(at * RATE)
    if i < 0 or i >= len(out):
        return
    x = x[:len(out) - i] * 10 ** (db / 20)
    if x.ndim == 2:
        out[i:i + len(x)] += x * 0.92
        return
    a = (side * 0.85 + 1) * np.pi / 4
    out[i:i + len(x), 0] += x * np.cos(a) * 1.3
    out[i:i + len(x), 1] += x * np.sin(a) * 1.3


def room(wet):
    """foley.gd 那条总线的混响，大致仿一份：26 毫秒后回来，高处先散。"""
    t = np.arange(round(1.1 * RATE)) / RATE
    rng = np.random.default_rng(7)
    out = wet.copy()
    for ear in range(2):
        x = rng.standard_normal(len(t))
        dull = signal.sosfilt(signal.butter(1, 1600, fs=RATE, output="sos"), x)
        ir = (0.5 * x * np.exp(-t / 0.07) + 2.2 * dull * np.exp(-t / 0.17)) * (t > 0.026)
        ir *= 10 ** (-15 / 20) / np.sqrt((ir ** 2).sum())
        out[:, ear] += signal.fftconvolve(wet[:, ear], ir)[:len(wet)]
    return out


def limit(out, top):
    """和游戏里的硬限幅差不多：只在超过的那一刻把整体压一下，很快放开，不把波形削平。"""
    need = maximum_filter1d(np.abs(out).max(1), round(0.004 * RATE))
    gain = np.minimum(1, 10 ** (top / 20) / np.maximum(need, 1e-6))
    gain = uniform_filter1d(-maximum_filter1d(-gain, round(0.05 * RATE)), round(0.003 * RATE))
    return np.clip(out * gain[:, None], -10 ** (top / 20), 10 ** (top / 20))


def finish(out, path):
    peak = np.abs(out).max()
    out = limit(out, -0.5)
    sf.write(path, out, RATE)
    level = 20 * np.log10(np.sqrt((out ** 2).mean()) + 1e-9)
    print(f"{path}  {len(out) / RATE:.1f} 秒  混音峰值 {20 * np.log10(peak):.1f} dB  平均 {level:.1f} dB")


def battle(source):
    """一段记录混成声音，含玩家自己的。"""
    data = json.loads(Path(source).read_text(encoding="utf8"))
    out = np.zeros((round((data["steps"] / 60 + 1.5) * RATE), 2))
    for tick, key, take, db, speed, side, cut in data["said"]:
        put(out, key, take, tick / 60, db, speed, side, (cut - tick) / 60 if cut > tick else None)
    # 底声逐步拼起来，读到哪接着读。
    step = RATE // 60
    head = {}
    level = {}
    for tick, key, db, speed, side in data["hums"]:
        x = bank[key][0]
        x = x if x.ndim == 1 else x.T
        i = round(tick * step)
        pos = head.get(key, 0.0)
        want = 10 ** (db / 20)
        last = level.get(key, 0.0)
        idx = (pos + np.arange(step) * speed) % x.shape[-1]
        head[key] = pos + step * speed
        level[key] = want
        if 0 <= i < len(out) - step:
            y = x[..., idx.astype(int)] * np.linspace(last, want, step)
            if y.ndim == 2:
                out[i:i + step] += y.T * 0.92
                continue
            a = (side * 0.8 + 1) * np.pi / 4
            out[i:i + step, 0] += y * np.cos(a) * 1.3
            out[i:i + step, 1] += y * np.sin(a) * 1.3
    dry = np.zeros_like(out)
    for tick, file, db, speed, side, clean in data["mine"]:
        lay(dry if clean else out, sf.read(EXPORTS / f"{file}.wav")[0], tick / 60, db, speed, side)
    return limit(room(out) + dry, -1.5), data


def game(source, path):
    finish(battle(source)[0], path)


TUNES = Path(__file__).resolve().parents[2] / "music/sushi/game"
LOOPS = {"shop": 2.5, "fight": 102.4, "mango": 17.5, "roe": 1.5 + 32 / 3, "eel": 14.3, "avocado": 11.1, "end": 6.9}


def tune(name):
    x, rate = sf.read(TUNES / f"{name}.ogg")
    return signal.resample_poly(x, RATE, rate) if rate != RATE else x


def score(calls, steps):
    """照 music.gd 换段的记录把音乐拼出来，还没乘总音量。"""
    n = round((steps / 60 + 1.5) * RATE)
    out = np.zeros((n, 2))

    def curve(rows, start, speed=None):
        """rows：[第几步, 目标分贝, 几秒到]；没给几秒就按每秒 speed 分贝走。"""
        at, val, now = [0], [start], start
        for tick, goal, sec in rows:
            t = tick / 60
            now = float(np.interp(t, at, val))
            at, val = [a for a in at if a < t] + [t], val[:sum(a < t for a in at)] + [now]
            at.append(t + max(abs(goal - now) / speed if speed else sec, 0.001))
            val.append(goal)
        return 10 ** (np.interp(np.arange(n) / RATE, at, val) / 20)

    plays = [c for c in calls if c[1] in ("play", "stop")]
    held = {}
    for k, c in enumerate(plays):
        if c[1] == "stop":
            continue
        name, spot, rise = c[2], c[3], c[4]
        after = plays[k + 1] if k + 1 < len(plays) else None
        fall = 0 if after is None else after[5] if after[1] == "play" else after[2]
        if name not in held:
            held[name] = [tune(f"fight_{w}") for w in ("back", "mango", "roe", "eel", "avocado")] if name == "fight" else [tune(name)]
        i = round(c[0] / 60 * RATE)
        end = n if after is None else min(n, round((after[0] / 60 + fall) * RATE))
        idx = round(spot * RATE) + np.arange(end - i)
        size = len(held[name][0])
        back = round(LOOPS.get(name, 0) * RATE)
        quiet = idx >= size if name not in LOOPS else np.zeros(len(idx), bool)
        idx = np.where(idx >= size, back + (idx - size) % max(size - back, 1), idx)
        x = np.zeros((end - i, 2))
        for s, stem in enumerate(held[name]):
            g = curve([(b[0], b[3], b[4]) for b in calls if b[1] == "blend" and b[2] == s], 0.0)[i:end, None] if s else 1.0
            x += stem[idx] * g
        x[quiet] = 0
        if rise > 0:
            m = round(rise * RATE)
            x[:m] *= np.linspace(0, 1, m)[:len(x), None]
        if after is not None and fall > 0:
            m = min(round(fall * RATE), len(x))
            x[-m:] *= np.linspace(1, 0, m)[:, None]
        out[i:end] += x
    return out * curve([(c[0], c[2], 0) for c in calls if c[1] == "duck"], 0.0, 12.0)[:, None]


def full(source, path, loud="-7", half=""):
    x, data = battle(source)
    music = score(data["music"], data["steps"]) * 10 ** (float(loud) / 20)
    finish(music if half == "音乐" else x if half == "音效" else x + music, path)


def show(path, tune, loud, *parts):
    """几段战斗接起来，音乐从第一次落地响到打赢。主输出照游戏里的硬限幅，封在 -0.5 分贝。"""
    cross = RATE // 2
    out = np.zeros((0, 2))
    start = stop = None
    for source, a, b in zip(parts[::3], parts[1::3], parts[2::3]):
        x, data = battle(source)
        a, b = float(a), float(b)
        x = x[round(a * RATE):round(b * RATE)].copy()
        base = max(len(out) - cross, 0) / RATE
        for tick, key, *_ in data["said"]:
            at = base + tick / 60 - a
            if a <= tick / 60 < b:
                print(f"{at:6.2f}  {key}")
                start = at if start is None and key == "land" else start
                stop = at if key == "won" else stop
        if len(out):
            k = np.linspace(0, np.pi / 2, cross)[:, None]
            out[-cross:] = out[-cross:] * np.cos(k) + x[:cross] * np.sin(k)
            x = x[cross:]
        out = np.concatenate([out, x])
    music, rate = sf.read(tune)
    music = signal.resample_poly(music, RATE, rate) if rate != RATE else music
    i, n = round(start * RATE), round((stop - start) * RATE)
    music = music[np.arange(n) % len(music)] * 10 ** (float(loud) / 20)
    fade = round(0.5 * RATE)
    music[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
    out[i:i + n] += music
    end = RATE
    out[-end:] *= np.linspace(1, 0, end)[:, None]
    over = (np.abs(out).max(1) > 10 ** (-0.5 / 20)).mean()
    wav = Path(path).with_suffix(".tmp.wav")
    print(f"音乐 {start:.1f}～{stop:.1f} 秒，碰到限幅的采样 {over * 100:.3f}%")
    finish(out, wav)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-b:a", "256k", str(path)], check=True)
    wav.unlink()


# 每条：名字、[(第几步, 声音, 第几条, 分贝, 速度), …]
def reel():
    T, R, B, S = 3.5, -2.5, 0.0, -2.0
    bounce = [(74 + 26 * k, "avocado_knock", k, S, 1 + 0.02 * k) for k in range(6)]
    duel = [(45, "avocado_duel_wind", 0, T, 1), (91, "avocado_duel", 0, B, 1)]
    for k in range(4):
        duel += [(130 + 78 * k, "avocado_return", 0, B + .4 * k, 1 + 0.025 * k), (170 + 78 * k, "avocado_parry", 0, B + .4 * k, 1 + 0.025 * (k + 1))]
    duel += [(442, "avocado_return", 0, B + 1.6, 1.1), (478, "avocado_core", 0, B, 1)]
    beats, at = [(0, "mango_encore_wind", 0, T, 1)], 56
    for k, gap in enumerate([96, 84, 72, 60, 50]):
        beats.append((at, "mango_beat", k, 1 + .4 * k, 1 + 0.015 * k))
        at += gap
    surge = []
    for k in range(3):
        surge += [(190 * k, "eel_surge_wind", 0, T, 1), (190 * k + 56, "eel_surge", 0, B, 1)]
    return [
        ("进店：鱼缸", [(0, "tank_loop", 0, 3, 1)]),
        ("进店：传送带", [(0, "belt_loop", 0, 4, 1)]),
        ("锁门：卷帘落下、台桌活板升起", [(0, "shutter_down", 0, S, 1), (8, "flap", 0, S, 1)]),
        ("开场：灯依次亮，餐罩滑进来，依次掀盖，亮相，蹲下跃出，扣回罩子", [(10 * k, "lamp", k, -2, .97 + .015 * k) for k in range(5)] + [(16, "slide_in", 0, 0, 1)]
            + [(106 + 10 * k, "dome_open", 0, R, .96 + .025 * k) for k in range(4)] + [(106, "hello_eel", 0, 1, 1), (116, "hello_mango", 0, 1, 1), (126, "hello_roe", 0, 1, 1), (136, "hello_avocado", 0, 1, 1)]
            + [(142, "pose_lead", 0, R, 1), (162, "pose", 0, B, 1), (214, "crouch", 0, -1, 1), (228, "hop", 0, 0, 1), (242, "dome_shut", 0, -6, 1), (246, "dome_shut", 0, -6, 1.05), (256, "land", 0, 0, 1), (268, "dome_shut", 0, R, 1)]),
        ("芒果·飞芒三片：抬手、飞出、掉头、接住", [(0, "mango_slices_wind", 0, T, 1), (42, "mango_slices", 0, R, 1), (78, "mango_turn", 0, 0, 1), (138, "mango_catch", 0, S, 1)]),
        ("芒果·护驾：抬手、张开护罩", [(0, "mango_guard_wind", 0, T, 1), (62, "mango_guard", 0, -.5, 1), (62, "land", 0, 1, 1)]),
        ("芒果·安可（绝技）：亮相、五拍越来越快", beats),
        ("芒果·转台一整排", [(0, "mango_row_wind", 0, T, 1), (46, "mango_row", 0, R, 1), (130, "mango_turn", 0, 0, 1)]),
        ("鱼籽·一串五颗", [(0, "roe_string_wind", 0, T, 1)] + [(36 + 10 * k, "roe_shot", k, R + .5 * k, 1 + .02 * k) for k in range(5)]),
        ("鱼籽·大鱼籽：搓大、甩出、越追越快、打爆", [(0, "roe_big_wind", 0, T, 1), (98, "roe_big", 0, R, 1)] + [(104 + 6 * k, "chase", k, 0, 1) for k in range(40)] + [(346, "roe_burst", 0, B, 1)]),
        ("鱼籽·影分身（绝技）：变身、轮流甩镖、打到真身", [(0, "roe_shades_wind", 0, T, 1), (40, "roe_smoke", 0, R, 1)] + [(78 + 38 * k, "roe_star", 0, R, 1) for k in range(4)] + [(230, "roe_smoke", 0, R, 1)]),
        ("鱼籽·转台撒三把", [(0, "roe_spray_wind", 0, T, 1)] + [(28 + 24 * k, "roe_spray", 0, R + .7 * k, 1 + .02 * k) for k in range(3)]),
        ("鳗鱼·踩板冲锋两次、第二次撞墙", [(0, "eel_charge_wind", 0, T, 1), (44, "eel_charge", 0, R, 1), (112, "eel_brake", 0, 0, 1), (154, "eel_again_wind", 0, T, 1), (182, "eel_charge", 0, R, 1.1), (226, "eel_crash", 0, B, 1)]),
        ("鳗鱼·跃浪砸地：起浪、压下来、砸地、月牙浪", [(27, "eel_rise", 0, T, 1), (102, "eel_fall_wind", 0, T, 1), (142, "eel_slam", 0, B, 1), (152, "eel_crescent", 0, R, 1)]),
        ("鳗鱼·三连怒涛（绝技）", surge),
        ("鳗鱼·转台推浪", [(0, "eel_wave_wind", 0, T, 1), (30, "eel_wave", 0, R, 1)]),
        ("牛油果·果汁炸弹三颗：抛、滋、爆", [(0, "avocado_bombs_wind", 0, T, 1)] + [(32 + 15 * k, "avocado_lob", k, R, 1) for k in range(3)] + [(66 + 15 * k, "avocado_fuse_wind", 0, R, 1) for k in range(3)] + [(104 + 15 * k, "avocado_burst", k, R, 1) for k in range(3)]),
        ("牛油果·滚核保龄：转核、滚出、越弹越急、碎", [(0, "avocado_bowl_wind", 0, T, 1), (40, "avocado_bowl", 0, R, 1), (44, "avocado_ride_wind", 0, T, 1), (74, "avocado_bowl", 0, R, 1)] + bounce + [(240, "avocado_break", 0, R, 1)]),
        ("牛油果·果核对攻（绝技）：蓄力、来回越打越高、炸核", duel),
        ("牛油果·转台滚一颗", [(0, "avocado_ride_wind", 0, T, 1), (30, "avocado_bowl", 0, R, 1)]),
        ("上转台：带子提速、跳上去、坐稳扣罩", [(0, "ride", 0, R, 1), (0, "hop", 0, 0, 1), (28, "seat", 0, R, 1), (32, "dome_shut", 0, -4, 1), (46, "ride_loop", 0, 0, 1)]),
        ("餐罩挨打（打不动）", [(24 * k, "dome_hit", k, 0, 1) for k in range(4)]),
        ("下转台：带子刹停、摔下来、晕", [(0, "ride_over", 0, R, 1), (4, "dome_open", 0, R, 1), (22, "land", 0, 0, 1), (38, "dizzy", 0, R, 1)]),
        ("掉料", [(0, "topping", 0, B, 1)]),
        ("破韧，然后晕", [(0, "broken", 0, B, 1), (16, "dizzy", 0, R, 1)]),
        ("狂暴：憋着、爆火、火一直烧", [(6, "rage_wind", 0, 0, 1), (90, "rage", 0, B, 1), (100, "fire_loop", 0, 2, 1)]),
        ("打飞、远处一闪、展示柜亮起一格", [(0, "thrown", 0, B, 1), (14, "case", 0, 1, 1), (79, "twinkle", 0, -1, 1)]),
        ("获胜、卷帘升起", [(10, "won", 0, B, 1), (24, "shutter_up", 0, S, 1), (20, "flap", 0, S, 1)]),
    ]


def write_reel(path, table):
    rows = reel()
    at, starts = 0.4, []
    for name, items in rows:
        end = max(t / 60 + (min(len(bank[k][0]) / RATE, 3.2) if k != "chase" else 0.2) for t, k, *_ in items)
        starts.append((at, name, items))
        at += end + 0.9
    out = np.zeros((round((at + 0.5) * RATE), 2))
    lines = ["| 时间 | 内容 |", "|---|---|"]
    for start, name, items in starts:
        lines.append(f"| {int(start // 60)}:{start % 60:04.1f} | {name} |")
        for t, key, take, db, speed in items:
            if key == "chase":
                x = bank["roe_chase_loop"][0]
                fast = (take / 39) ** 1.3
                n = RATE // 10
                pos = getattr(write_reel, "pos", 0.0) if take else 0.0
                idx = (pos + np.arange(n) * (0.85 + 0.6 * fast)) % len(x)
                write_reel.pos = pos + n * (0.85 + 0.6 * fast)
                i = round((start + t / 60) * RATE)
                out[i:i + n] += (x[idx.astype(int)] * 10 ** ((1 + 5 * fast) / 20))[:, None] * 0.92
            else:
                loop = key.endswith("_loop")
                put(out, key, take, start + t / 60, db, speed, 0.0, 3.0 if loop else None)
    finish(out, path)
    Path(table).write_text("\n".join(lines) + "\n", encoding="utf8")


if __name__ == "__main__":
    if sys.argv[1] == "game":
        game(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == "full":
        full(*sys.argv[2:])
    elif sys.argv[1] == "show":
        show(*sys.argv[2:])
    else:
        write_reel(sys.argv[2], sys.argv[3])
