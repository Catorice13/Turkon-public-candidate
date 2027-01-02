"""把早市这几只的声音拼成试听。和 morning_foley.py 同一套环境运行。

  python morning_mix.py 输出目录                  一条接一条，前后留空；同时写出第几秒是什么
  python morning_mix.py 输出目录 记录目录          再把 foe_sound_test.gd 用 dump= 记下的对局混成“游戏里听到的样子”
  python morning_mix.py 输出目录 记录目录 名字 …   只要名字这样开头的，比如 rou juan tang（逐条和对局都筛）

试听里按游戏里的轻重放。没有加玩家自己的挥击、脚步和房间回声。
"""
import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).parent))
import morning_foley  # noqa: E402
import morning_more_foley  # noqa: E402

WHERE = {row[0]: part.OUT for part in (morning_foley, morning_more_foley) for row in part.PLAN}
PLAN = morning_foley.PLAN + morning_more_foley.PLAN

RATE = 48000


def load(name):
    return sf.read(WHERE[name] / f"{name}.wav")[0]


def reel(folder, words=()):
    """同一种声音的几条挨着放，持续声放两圈。"""
    parts, notes, at = [], [], 0.4
    parts.append(np.zeros(int(0.4 * RATE)))
    last = ""
    for name, _, _, what in PLAN:
        if words and not name.startswith(tuple(words)):
            continue
        x = load(name)
        if name.endswith("_loop"):
            x = np.tile(x, 2)
            n = int(0.25 * RATE)
            x[:n] *= np.linspace(0, 1, n)
            x[-n:] *= np.linspace(1, 0, n)
        if what != last:
            notes.append(f"| {int(at // 60)}:{at % 60:04.1f} | {what} | {name.rstrip('0123456789').rstrip('_')} |")
        last = what
        parts += [x, np.zeros(int(0.55 * RATE))]
        at += len(x) / RATE + 0.55
    sf.write(folder / "逐条试听.wav", np.concatenate(parts), RATE, subtype="PCM_16")
    (folder / "逐条试听-顺序.md").write_text("| 时间 | 是什么 | 文件名 |\n|---|---|---|\n" + "\n".join(notes) + "\n", encoding="utf-8")


def bout(path, folder, first=0, last=None):
    """照记录重放：哪一步响、多大、偏哪边。"""
    log = json.loads(path.read_text(encoding="utf-8"))
    takes = {}
    for name, *_ in PLAN:
        key = name.rsplit("_", 1)[0] if name.rsplit("_", 1)[1].isdigit() else name
        takes.setdefault(key, []).append(load(name))
    end = last or max(r["tick"] for r in log["said"]) + 90
    y = np.zeros((int((end - first + 90) / 60 * RATE), 2))

    def put(x, i, side):
        if i < 0:
            return
        n = min(len(x), len(y) - i)
        if n > 0:
            y[i:i + n, 0] += x[:n] * np.cos((side + 1) * np.pi / 4) * 1.414
            y[i:i + n, 1] += x[:n] * np.sin((side + 1) * np.pi / 4) * 1.414

    for r in log["said"]:
        if not first <= r["tick"] < end:
            continue
        x = takes[r["key"]][int(r["take"])] * 10 ** (r["db"] / 20)
        x = np.interp(np.arange(0, len(x) - 1, r["speed"]), np.arange(len(x)), x)
        if r["cut"] >= 0:
            n = int((r["cut"] - r["tick"]) / 60 * RATE)
            x = x[:n + 4000]
            x[n:] *= np.linspace(1, 0, len(x[n:]))
        put(x, int((r["tick"] - first) / 60 * RATE), r["side"])
    step = RATE // 60
    for key in {h[1] for h in log["hums"]}:
        x, pos, gain, before = takes[key][0], 0.0, 0.0, -9
        for tick, _, db, speed, side in [h for h in log["hums"] if h[1] == key]:
            if tick != before + 1:
                gain = 0.0
            before = tick
            if first <= tick < end:
                goal = 10 ** (db / 20)
                idx = (pos + np.arange(step) * speed) % (len(x) - 1)
                put(np.interp(idx, np.arange(len(x)), x) * np.linspace(gain, goal, step), int(tick - first) * step, side)
                gain = goal
            pos += step * speed
    top = np.abs(y).max()
    print(path.stem, f"{len(y) / RATE:.1f}s 峰 {20 * np.log10(top):.1f} dB")
    sf.write(folder / f"对局-{path.stem}.wav", 0.79 * np.tanh(y / 0.79), RATE, subtype="PCM_16")


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    reel(folder, sys.argv[3:])
    for path in sorted(Path(sys.argv[2]).glob("*.json")) if len(sys.argv) > 2 else []:
        if len(sys.argv) < 4 or path.stem.startswith(tuple(sys.argv[3:])):
            bout(path, folder)
