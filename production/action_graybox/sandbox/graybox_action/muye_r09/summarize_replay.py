"""Summarize real replay output; no frame synthesis."""
import csv
import hashlib
import json
import math
from pathlib import Path
import re
import sys

root = Path(sys.argv[1])
report = {}


def vector(text):
    return tuple(map(float, text.strip("()").split(",")))


def foot_marker(row, side, marker):
    return vector(re.search(rf'"{marker}": (\([^)]+\))', row[side+"_markers"])[1])


for case in ("movement", "combo", "heavy", "heavy_b", "double_thrust", "charge_slash"):
    group = [root / f"{case}-{suffix}" for suffix in ("white-60", "r09-30", "r09-60", "r09-120")]
    logs = [d.joinpath("logic.csv").read_bytes() for d in group]
    runs = [json.loads(d.joinpath("run.json").read_text()) for d in group]
    assert all(run["physics_steps"] == 190 for run in runs)
    assert [run["r09"] for run in runs] == [False, True, True, True]
    assert all(log == logs[0] for log in logs)
    assert runs[0]["hits"] == {"movement": 0, "combo": 5, "heavy": 1, "heavy_b": 1,
                              "double_thrust": 2, "charge_slash": 1}[case]
    with group[2].joinpath("pose.csv").open(newline="") as f:
        rows = list(csv.DictReader(f))
    assert len(rows) == 190
    peaks = {}
    for col in ("ground_error_m", "reach_m", "wrist_error_m"):
        entries = [(abs(float(row[side+"_"+col])), int(row["tick"]), side)
                   for row in rows for side in ("left", "right")
                   if col != "ground_error_m" or row[side+"_planted"] == "true"]
        value, tick, side = max(entries, default=(0,0,""))
        peaks[col] = {"mm": round(value*1000, 3), "tick":tick, "side":side}
    slip = (0.0, 0, "")
    for a, b in zip(rows, rows[1:]):
        for side in ("left", "right"):
            if (a[side+"_planted"] != "true" or b[side+"_planted"] != "true"
                    or a[side+"_pivot"] != b[side+"_pivot"]
                    or a[side+"_anchor"] != b[side+"_anchor"]):
                continue
            pivot = a[side+"_pivot"]
            p, q = [foot_marker(row, side, pivot) for row in (a, b)]
            slip = max(slip, (math.hypot(p[0]-q[0],p[2]-q[2]), int(b["tick"]), side))
    peaks["same_anchor_same_pivot_step"] = {"mm":round(slip[0]*1000,3),"tick":slip[1],"side":slip[2]}
    report[case] = {"logic_identical":True,"sha256":hashlib.sha256(logs[0]).hexdigest(),
                    "hits":runs[0]["hits"],"r09_capture_frames":runs[2]["captured"],"peak_pose":peaks}
assert report["heavy"]["sha256"] != report["heavy_b"]["sha256"], "Replay did not exercise the A/B rule"
root.joinpath("comparison.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
