"""Render the preview bank offline. Run with the Earshot environment, not Godot."""
import csv
import json
import tempfile
from pathlib import Path

import earshot
import numpy as np
import soundfile as sf
import soxr
from earshot.make import make
from scipy import signal
from scipy.ndimage import uniform_filter1d

RATE = 48000
ROOT = Path(__file__).resolve().parents[3]
EXPORT = ROOT / "production/audio/exports/room_props"
RENDERER = "613c86743cc912c1dbbbf7a8c54ac472184b5b05"

# One original gesture per take. Duration, tape speed, upper cutoff, body band,
# body level and friction level relative to the original, then 100 ms RMS target.
RECIPES = {
    "ceramic": ("plate/break", (0, 1), .81, .73, 3650, (120, 610), 1.08, .24, -14),
    "wood": ("land/wood", (0, 1), .55, .91, 3200, (82, 395), .50, .26, -14),
    "furniture": ("heavy_drop/floor", (2, 3), .65, .89, 3200, (78, 420), .56, .21, -14),
    "shards": ("step/pebbles", (2, 3), .32, .80, 3550, (145, 570), .36, .10, -16),
    "board": ("step/floorboard", (0, 1), .38, .86, 1520, (80, 325), .43, .13, -16),
    "step": ("step/concrete", (0, 2, 4), .30, 1.04, 2800, (95, 390), .28, .12, -16),
    "wet": ("step/puddle", (1, 2, 3), .32, .94, 3400, (92, 410), 1.0, .14, -16),
    "swing": ("whoosh/stick", (0, 1), .32, .95, 4600, (135, 700), .20, .13, -16),
    "pop": ("cork/bottle", (0, 3), .26, 1.05, 4200, (125, 530), .33, .18, -15),
    "hit": ("punch/body", (1, 2), .31, .98, 3700, (85, 445), .24, .17, -14),
    "hurt": ("punch/body", (0, 4), .43, .81, 3200, (72, 370), .40, .21, -14),
    "skill": ("whoosh/plank", (0,), .51, .79, 5100, (126, 560), .22, .19, -14),
}


def band(x, low, high):
    return signal.sosfilt(signal.butter(2, (low, high), fs=RATE, btype="bandpass", output="sos"), x)


def rms(x, ms=100):
    return np.sqrt(uniform_filter1d(x*x, int(ms*RATE/1000), mode="constant").max())


def design(raw, name, seed, duration, speed, cutoff, body_band, body, friction, db):
    rng = np.random.default_rng(261226 + seed)
    x = soxr.resample(raw, RATE, round(RATE/speed))
    # Keep the original attack. Quiet lead-in is variable even among single steps.
    energy = uniform_filter1d(x*x, 144, mode="constant")
    start = max(0, np.argmax(energy > energy.max() * .004) - 150)
    if name in ("step", "hit", "hurt"):
        start = max(start, np.argmax(energy > energy.max() * .10) - 240)
    size = round(duration*RATE)
    x = np.pad(x[start:start+size], (0, max(0, start+size-len(x))))
    t = np.arange(size) / RATE
    x = band(x, 60, cutoff)
    if name in ("ceramic", "wet"):
        limit = 2950 if name == "ceramic" else 2380
        x = signal.sosfilt(signal.butter(3, limit, fs=RATE, output="sos"), x)
    if name in ("ceramic", "wood", "wet"):
        # The brittle edge dies sooner than the weight behind it.
        x *= np.exp(-t * (5.5 if name == "ceramic" else 7.0))
    x /= rms(x)
    # Both the roughness and the low-mid resonance are excited by the same
    # contact envelope. No independently triggered ticks or pitched oscillators.
    env = np.sqrt(np.maximum(0, uniform_filter1d(x*x, 420, mode="constant")))
    env = signal.lfilter([.002], [1, -.998], env)
    grain = band(rng.standard_normal(size), 490, min(2450, cutoff)) * env
    excitation = band(x, *body_band)
    air = band(rng.standard_normal(size), *body_band) * env
    resonant = excitation / rms(excitation) + .48 * air / rms(air)
    y = x + body * resonant / rms(resonant) + friction * grain / rms(grain)
    if name in ("board", "step", "furniture"):
        y *= np.exp(-np.maximum(t - .065, 0) * (4.5 if name == "furniture" else 12))
    y *= np.minimum(1, t/.002) * np.minimum(1, (t[-1]-t)/.060)**2
    # Soft peak control, matching the strongest 100 ms rather than normalizing
    # a single sample or boosting the tail of a long take.
    gain = 10**(db/20) / rms(y)
    for _ in range(3):
        out = .84 * np.tanh(y*gain/.84)
        gain *= 10**(db/20) / rms(out)
    return out


def update_manifest(path, entries):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        rows = list(csv.reader(stream))
    ids = {row[0] for row in entries}
    retained = [row for row in rows if row and row[0] not in ids]
    with path.open("w", encoding="utf-8", newline="") as stream:
        csv.writer(stream, lineterminator="\n").writerows(retained + entries)


def render(recipes, process, script, export, prefix):
    manifest = ROOT / "production/manifests/audio_manifest.csv"
    with manifest.open(encoding="utf-8-sig", newline="") as stream:
        approved = {row["AssetID"]: ROOT / row["ExportPath"] for row in csv.DictReader(stream)
                    if row["ApprovalStatus"] == "Approved"}
    catalog = Path(earshot.__file__).parent / "data/resyn/index.json"
    designs = {item["id"]: item for item in json.loads(catalog.read_text(encoding="utf-8"))}
    export.mkdir(parents=True, exist_ok=True)
    licenses, assets = [], []
    project = Path(script).resolve().relative_to(ROOT).as_posix()
    with tempfile.TemporaryDirectory() as tmp:
        for name, (sound, seeds, *settings) in recipes.items():
            members = designs[sound]["members"]
            assert all(m["credit"]["licence"].startswith("CC0") for m in members)
            for variant, seed in enumerate(seeds, 1):
                asset = f"{prefix}{name.upper()}-{variant:02d}"
                path = export / f"{name}_{variant}.wav"
                if asset in approved or path in approved.values():
                    if approved.get(asset) != path or not path.is_file():
                        raise ValueError(f"Approved export missing or moved: {asset}")
                    continue
                src = Path(tmp) / "take.wav"
                result = make(sound=sound, out=str(src), seed=seed, mono=True,
                              sr=RATE, bits=24, space=0, events=1)
                assert result["sound"] == sound
                take = result["takes"][0]
                member = members[take["member"]["n"] - 1]
                credit = member["credit"]
                raw, sr = sf.read(src)
                assert sr == RATE and raw.ndim == 1
                out = process(raw, name, seed, *settings)
                sf.write(path, out, RATE, subtype="PCM_16")
                check, sr = sf.read(path)
                assert sr == RATE and check.ndim == 1 and np.max(abs(check)) < .85
                assert check[0] == check[-1] == 0 and rms(check) > .10
                peak = np.max(abs(check))
                print(f"{asset} {len(check)/RATE:.2f}s peak {20*np.log10(peak):.1f} dBFS "
                      f"max RMS100 {20*np.log10(rms(check)):.1f} dBFS")
                licenses.append([asset, path.name, credit["page"], credit["author"], "CC0 1.0 source models",
                                 "Yes", "No", "Yes", "2026-12-26",
                                 f"Earshot {RENDERER[:7]} {sound} seed={seed} {member['file']}; Turkon offline processing"])
                assets.append([asset, "SFX", project, project, path.relative_to(ROOT).as_posix(),
                               RATE, 1, "PCM16 WAV", len(check)/RATE, asset, "TechnicalOnly", "Preview", ""])
    update_manifest(manifest, assets)
    update_manifest(Path(__file__).with_name("audio_license_manifest.csv"), licenses)


if __name__ == "__main__":
    render(RECIPES, design, __file__, EXPORT, "SFX-ROOM-")
