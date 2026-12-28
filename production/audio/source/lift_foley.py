"""One soft arrival strike in a steel cabin, sliding doors, a masonry shaft.
Run in the project's local Earshot environment. No music or UI sounds.
"""
import csv
import json
import sys
import tempfile
from pathlib import Path

import earshot
import numpy as np
import soundfile as sf
import soxr
from earshot.make import make
from scipy import signal
from scipy.ndimage import uniform_filter1d
from room_foley import RATE, RENDERER, ROOT, band, rms, update_manifest

OUT = ROOT / "production/audio/exports/ambience"
CAT = Path(earshot.__file__).parent / "data/resyn/index.json"
SOUNDS = {item["id"]: item for item in json.loads(CAT.read_text(encoding="utf8"))}
RNG = np.random.default_rng(28361)
credits = {}


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def level(x, db=0):
    return x * (10**(db/20) / max(rms(x), 1e-9))


def raw(sound, seed, speed):
    members = SOUNDS[sound]["members"]
    assert all(m["credit"]["licence"].startswith("CC0") for m in members)
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        path = Path(tmp) / "source.wav"
        info = make(sound=sound, seed=seed, out=str(path), sr=RATE,
                    bits=24, mono=True, space=0, events=1)
        source = members[info["takes"][0]["member"]["n"]-1]
        credits[f"{sound} {seed} {source['file']}"] = source["credit"]
        x, sr = sf.read(path)
        assert sr == RATE and x.ndim == 1
    energy = uniform_filter1d(x*x, 144)
    x = x[max(0, np.argmax(energy > energy.max()*.008)-220):]
    return soxr.resample(x, RATE, round(RATE/speed))


def chamber(x, seconds, low, high, wet, deep=False):
    # Same hit and reflections, not a succession of chimes. Dampen late highs
    # and decorrelate the walls, preserving a stable centre in mono.
    t = time(seconds)
    stereo = []
    for side in [-1, 1]:
        air = band(RNG.normal(size=len(t)), low, high)
        tail = air*np.exp(-6.3*t/seconds)*np.clip((t-.026)*45, 0, 1)
        ir = tail/np.linalg.norm(tail)
        for i, delay in enumerate((.012, .023, .047, .079, .114)):
            offset = delay*(1.7 if deep else 1) + side*.0014*(-1)**i
            ir[round(offset*RATE)] += .71*.78**i
        reflected = signal.fftconvolve(x, ir)
        stereo.append(np.pad(x, (0, len(t)-1)) + level(reflected)*rms(x)*wet)
    return np.array(stereo).T


def bell():
    x = raw("elevator/ding", 0, .76)
    t = time(1.94)
    x = np.pad(x[:len(t)], (0, max(0, len(t)-len(x))))
    x = level(band(x, 182, 3900))*np.exp(-.74*t)*np.clip(t/.011, 0, 1)
    # Simulate the sheet metal flexing in sympathy with the striker.
    impulse = x[:round(.036*RATE)]*np.hanning(round(.036*RATE))
    for hz, decay, gain in [(138, 7., -.67), (232, 4.8, .66), (367, 4.3, .42), (713, 4.9, .12)]:
        mode = np.sin(2*np.pi*hz*t)*np.exp(-t*decay)
        x += gain*level(signal.fftconvolve(impulse, mode)[:len(t)])
    x *= np.clip((t[-1]-t)/.31, 0, 1)
    return chamber(x, 1.65, 106, 3060, .45)


def door():
    t = time(.83)
    slide = raw("gate/metal", 1, .77)
    motion = np.sin(np.pi*t/.83)**1.25
    rail = level(band(slide[:len(t)], 95, 1150))
    rubber = level(band(RNG.normal(size=len(t)), 220, 2020))
    x = (.59*rail + .43*rubber)*motion
    stop = np.maximum(0, t-.723)
    x += 1.6*level(band(rail, 87, 308))*np.exp(-36*stop)*np.clip(stop/.008, 0, 1)
    return chamber(x, .63, 91, 1380, .24)


def cable():
    t = time(2.38)
    motor = raw("garage_door/open", 0, .82)
    x = level(band(motor[2*RATE:2*RATE+len(t)], 58, 448))
    pressure = level(band(RNG.normal(size=len(t)), 49, 148))
    x += .7*pressure + .16*level(band(motor[:len(t)], 210, 1280))
    return chamber(x*np.sin(np.pi*t/t[-1])**1.4, .84, 70, 740, .31)


def water(up):
    t = time(1.43)
    x = raw("step/puddle", 1 if up else 3, .69 if up else .58)
    x = np.pad(x[:len(t)], (0, max(0, len(t)-len(x))))
    wash = band(RNG.normal(size=len(t)), 84, 1440)
    x = level(band(x, 133, 4600)) + .63*level(wash*t*np.exp(-7*t))
    x += .47*level(band(x, 77, 417))
    x *= np.clip(t/.008, 0, 1)*np.clip((t[-1]-t)/.29, 0, 1)
    return chamber(x, 1.47, 112, 2480, .53, True)


def render():
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = ROOT / "production/manifests/audio_manifest.csv"
    with manifest.open(encoding="utf-8-sig", newline="") as stream:
        approved = {r["AssetID"]: ROOT / r["ExportPath"] for r in csv.DictReader(stream)
                    if r["ApprovalStatus"] == "Approved"}
    script = Path(__file__).resolve().relative_to(ROOT).as_posix()
    assets, licenses = [], []
    for key, make_sound, db in [("bell",bell,-19), ("rail",door,-30), ("cable",cable,-30),
                                ("rise",lambda: water(True),-25), ("fall",lambda: water(False),-23)]:
        credits.clear()
        asset = f"SFX-SHAFT-{key.upper()}-01"
        path = OUT / f"shaft_{key}.wav"
        assert asset not in approved and path not in approved.values()
        wave = make_sound()
        wave *= 10**(db/20)/rms(wave.mean(axis=1))
        wave *= np.clip(np.minimum(np.arange(len(wave)), np.arange(len(wave))[::-1])/370, 0, 1)[:,None]
        assert np.isfinite(wave).all() and abs(wave).max() < .89
        sf.write(path, wave, RATE, subtype="PCM_16")
        x = wave.mean(axis=1)
        print(key, "peak/rms100/late (dBFS)", np.round(20*np.log10(
              [abs(wave).max(), rms(x), rms(x[RATE:])]), 2), "L/R", round(np.corrcoef(wave.T)[0,1],2))
        if key=="bell":
            f, p = signal.welch(x, RATE, nperseg=8192)
            print("bell energy %",np.round([100*p[(f>=lo)&(f<hi)].sum()/p.sum()
                  for lo,hi in [(0,420),(420,2000),(2000,24000)]],2),
                  "dominant Hz",round(f[p.argmax()]))
        credit = list(credits.values())[0]
        licenses.append([asset,path.name,credit["page"],credit["author"],credit["licence"],
                         "Yes","No","Yes","2026-12-28",
                         f"Earshot {RENDERER[:7]} {'; '.join(credits)}; Turkon stereo impulse response"])
        assets.append([asset,"SFX",script,script,path.relative_to(ROOT).as_posix(),RATE,2,
                       "PCM16 WAV",round(len(wave)/RATE,5),asset,"TechnicalOnly","Preview",""])
    update_manifest(manifest, assets)
    update_manifest(Path(__file__).with_name("audio_license_manifest.csv"), licenses)


def preview(path):
    # Fixed-step capture runs faster than the sound card. Bounce the very same
    # cues, gain and tape speeds recorded by the game, including the quiet lead.
    film = json.loads(path.read_text(encoding="utf8"))
    mix = np.zeros((round(RATE*film["duration"]), 2))
    for start, file, speed, db in film["events"]:
        x, sr = sf.read(OUT.parent/file, always_2d=True)
        y = soxr.resample(x, sr*speed, RATE)
        i = round(RATE*(start+film["origin"]))
        n = min(len(y), len(mix)-i)
        mix[i:i+n] += y[:n]*10**(db/20)
    assert abs(mix).max() < .95
    print(path.name, "peak", round(20*np.log10(abs(mix).max()), 2), "dBFS")
    sf.write(path.with_suffix(".wav"), mix, RATE, subtype="PCM_16")


if __name__ == "__main__":
    if len(sys.argv)==1:
        render()
    else:
        for arg in sys.argv[1:]:
            preview(Path(arg))
