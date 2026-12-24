"""Run after recording both variants with replay.gd. Compare observed traces."""
import csv
import hashlib
import json
import math
from pathlib import Path
import sys

root = Path(sys.argv[1])
results = {}


def read(case, suffix, filename="arms.csv"):
    with (root / f"{case}-{suffix}" / filename).open(newline="") as handle:
        return {int(row["tick"]): row for row in csv.DictReader(handle)}


def vec(text):
    return tuple(map(float, text.strip("()").split(",")))


def step(a, b, side, *, local=False):
    if local:
        return math.dist(vec(a[f"{side}_local_wrist"]), vec(b[f"{side}_local_wrist"]))
    def rel(row):
        return [x-y for x, y in zip(vec(row[f"{side}_wrist"]), vec(row["root"]))]
    return math.dist(rel(a), rel(b))


cases = ("arm_walk", "arm_hold", "arm_link", "arm_chain", "arm_cancel", "double_thrust", "charge_slash", "heavy", "combo")
for case in cases:
    names = ["legacy-60", "before-60", "new-60", "new-30", "new-120"]
    rows = [(root / f"{case}-{name}" / "logic.csv").read_bytes() for name in names]
    assert all(x == rows[0] for x in rows), case
    new, old = read(case, "new-60"), read(case, "legacy-60")
    assert len(new) == len(old) == 190
    status = json.loads((root / f"{case}-new-60" / "run.json").read_text())
    results[case] = {"logic_sha256": hashlib.sha256(rows[0]).hexdigest(), "compared": names, "hits":status["hits"]}

walk = results["arm_walk"]
for side in ("legacy", "new"):
    trace = read("arm_walk", side + "-60")
    walk[side + "_max_upper_from_down_deg"] = round(max(float(trace[t][hand+"_upper_deg"])
        for t in range(20,95) for hand in ("left", "right")), 2)
assert walk["new_max_upper_from_down_deg"] <= 28

hold = results["arm_hold"]
trace = read("arm_hold", "new-60")
first = next(t for t in trace if trace[t]["phase"] == "Hold")
assert all(trace[t]["phase"] == "Hold" for t in range(first, first+30))
assert trace[first+30]["phase"] == "Return"
assert abs(float(trace[first+48]["progress"]) - 0.5) < 1e-5
assert trace[first+60]["phase"] == "Relaxed"
assert all(float(trace[t]["progress"]) < float(trace[t+1]["progress"]) for t in range(first+30, first+60))
hold["hold_ticks"], hold["half_tick"], hold["relaxed_tick"] = 30, first+48, first+60
hold["local_right_drift_mm"] = round(1000*max(step(trace[t-1], trace[t], "right", local=True)
    for t in range(first+1, first+30)), 3)
assert hold["local_right_drift_mm"] < 1.0
for cadence in (30, 120):
    other = read("arm_hold", f"new-{cadence}")
    other_first = next(t for t in other if other[t]["phase"] == "Hold")
    half = min((t for t in other if other[t]["phase"] == "Return"),
               key=lambda t: abs(float(other[t]["progress"]) - .5))
    end = next(t for t in other if t > other_first and other[t]["phase"] == "Relaxed")
    assert abs((half - other_first) - 48) <= 1
    assert abs((end - other_first) - 60) <= 1
    hold[f"render_{cadence}_ticks"] = [other_first, half, end]

settled = read("arm_link", "new-60")
assert settled[109]["phase"] == "Relaxed" and settled[110]["phase"] == "Attack"
link = results["arm_chain"]
for mode in ("legacy", "new"):
    trace = read("arm_chain", mode+"-60")
    left = max(step(trace[t-1], trace[t], "left") for t in range(80,98))
    right = max(step(trace[t-1], trace[t], "right") for t in range(80,98))
    link[mode] = {"right_handoff_mm": round(1000*step(trace[79], trace[80], "right"),3),
                  "left_handoff_mm": round(1000*step(trace[79], trace[80], "left"),3),
                  "right_worst_step_mm":round(right*1000, 3), "left_worst_step_mm":round(left*1000, 3)}
assert float(trace[79]["progress"]) == 0.5 and trace[80]["phase"] == "Attack"
assert int(trace[80]["action"]) == int(trace[79]["action"]) + 1
assert link["new"]["right_handoff_mm"] <= 5.0 and link["new"]["left_handoff_mm"] <= 20.0
assert link["new"]["right_worst_step_mm"] < link["legacy"]["right_worst_step_mm"] * .6
assert link["new"]["left_worst_step_mm"] < link["legacy"]["left_worst_step_mm"] * .6

cancel = read("arm_cancel", "new-60")
assert cancel[48]["phase"] == "Interrupted" and cancel[67]["phase"] == "Attack"
assert results["double_thrust"]["hits"] == 2 and results["combo"]["hits"] == 5
double = read("double_thrust", "new-60")
logic = read("double_thrust", "new-60", "logic.csv")
def along_strike(t):
    x, _, z = vec(double[t]["root"])
    wx, _, wz = vec(double[t]["right_wrist"])
    tx, _, tz = vec(logic[t]["tip"])
    return ((wx-x)*(tx-x) + (wz-z)*(tz-z)) / math.hypot(tx-x, tz-z)
drive = [along_strike(t) for t in (35, 38, 41)]
assert drive[0] - drive[1] > .07 and drive[2] - drive[1] > .07
assert double[40]["phase"] == "Attack"
results["double_thrust"]["right_wrist_along_strike_m_at_display_peaks_and_drawback"] = drive

for case in (*cases, "stride", "front", "strafe", "retreat", "movement", "heavy_b"):
    before = root / f"{case}-before-60" / "logic.csv"
    log = before.read_bytes()
    entry = results.setdefault(case, {"logic_sha256": hashlib.sha256(log).hexdigest()})
    assert all((root / f"{case}-new-{fps}" / "logic.csv").read_bytes() == log for fps in (30,60,120)), case
    if case != "heavy_b":
        for version in ("before-60", "new-60", "new-30"):
            rows = read(case, version, "overlap.csv")
            assert len(rows) == len(read(case, version)), (case, version)
            hits = [t for t, r in rows.items() if int(r["left_pairs"]) + int(r["right_pairs"])]
            entry[version+"_hand_body_intersections"] = [len(hits), len(rows)]
            if version.startswith("new"):
                assert not hits, (case, version, hits)
assert results["heavy_b"]["logic_sha256"] != results["heavy"]["logic_sha256"]

for case in ("stride", "front", "retreat", "strafe"):
    planted = read(case, "before-60", "pose.csv")
    current = read(case, "new-60", "pose.csv")
    assert len(current) == len(planted) == 260
    for t, row in planted.items():
        for side in ("left", "right"):
            if row[side+"_planted"] == "true":
                assert row[side+"_markers"] == current[t][side+"_markers"], (case, t, side)
    for version in ("before-60","new-30","new-60","new-120"):
        gait = read(case, version, "gait.csv")
        walk = [t for t in gait if gait[t]["state"] == "Walk"]
        run = [t for t in gait if gait[t]["state"] == "Run" and float(gait[t]["run"]) >= .999]
        assert walk and run and all(gait[t]["flight"] == "false" for t in walk)
        flight = [t for t in run if gait[t]["flight"] == "true"]
        def sole(t):
            return min(float(gait[t][s+"_sole_y"]) for s in ("left","right"))
        def bend(ts):
            return max(float(gait[t][s+"_knee_deg"]) for t in ts for s in ("left","right"))
        def width(ts):
            arms = read(case, version)
            return sum(abs(vec(arms[t][s+"_local_wrist"])[0]) for t in ts for s in ("left","right")) / (2*len(ts))
        results[case][version] = {
            "run_flight_ticks":flight, "max_both_clear_mm":round(1000*max(map(sole,flight)),2),
            "walk_knee_deg":round(bend(walk),2), "run_knee_deg":round(bend(run),2),
            "walk_wrist_offset_mm":round(1000*width(walk),2), "run_wrist_offset_mm":round(1000*width(run),2)
        }
        if version.startswith("new"):
            assert max(map(sole,flight)) > .045 and bend(run) > bend(walk) + 15, (case, version)
            assert width(run) > width(walk), (case, version)
(root / "arm_comparison.json").write_text(json.dumps(results, indent=2)+"\n", encoding="utf-8")
