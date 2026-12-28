"""Fixed-camera stereo score for the preview. No music, chimes or UI layer."""
import csv
import json
import tempfile
from pathlib import Path

import earshot
import numpy as np
import soundfile as sf
from earshot.make import make
from scipy import signal
from room_foley import RATE, RENDERER, ROOT, band, rms, update_manifest

OUT = ROOT / "production/audio/exports/ambience"
ID = "AMB-FOG-FERRY-01"
SEED = 27368
N = 18 * RATE
rng = np.random.default_rng(SEED)


def db(x):
    return 10 ** (x / 20)


def take(key, seed):
    item = catalog[key]
    assert item["licence"].startswith("CC0")
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        path = Path(tmp) / "take.wav"
        make(sound=item["ids"][0], seed=seed, out=str(path), sr=RATE, dur=26, bits=24, mono=False)
        a, rate = sf.read(path, always_2d=True)
        assert rate == RATE and len(a) > N and a.shape[1] == 2
        return a.T


def place(mix, voice, start, pan, level):
    i = round(start * RATE)
    balance = np.sqrt([1 - pan, 1 + pan])
    mix[:, i:i+len(voice)] += balance[:, None] * voice * db(level) / rms(voice)


def contact():
    # Hemp rub, then a damped stone impulse; the ring stays pinned against the post.
    t = np.arange(round(.52 * RATE)) / RATE
    raw = rng.normal(size=t.size)
    friction = band(raw, 190, 1800) * np.sin(np.pi * np.minimum(t/.31, 1))**2
    friction *= .65 + .35*np.sin(2*np.pi*(37*t + 105*t*t))
    u = np.maximum(0, t - .232)
    knock = band(raw, 120, 1900) * np.exp(-u*100)
    for hz, loss, strength in [(215, 57, .38), (469, 70, .17), (1234, 42, .07), (2051, 63, .034)]:
        knock += np.sin(2*np.pi*hz*u) * strength * np.exp(-loss*u)
    return friction*.14 + knock * (1-np.exp(-u*2050))


def mix():
    wave, brook = take("froth", SEED), take("brook", SEED+1)
    t = np.arange(N)/RATE
    speed = np.clip(1-((t-11)/5)**2, 0, 1)
    arch = np.exp(-((t-11)/1.43)**4)
    water = np.zeros((2, N))
    for c in range(2):
        low = band(wave[c], 68, 2350)[:N]
        near = band(brook[c], 145, 5100)[:N]
        water[c] = low / low.std() * (.43+.22*speed)
        water[c] += near / near.std() * (.21+.37*speed)
    for i, start in enumerate([1.2, 2.77, 3.61, 6.23, 7.97, 9.57, 11.24, 12.86, 14.72, 15.86]):
        # A moving patch of water along the gunwale rather than a repeated paddle sample.
        p = int((2.1*i+.36)*RATE)
        lap = band(wave[i%2, p:p+RATE], 103, 3400)
        u = np.arange(len(lap))/RATE
        place(water, lap*u**1.4*np.exp(-6*u), start, .53*np.cos(2.63*i), -4 if i<3 else -1)
    water *= db(-30) / water.std()
    dry = np.zeros_like(water)
    place(dry, contact(), .39, .47, -42)
    wood, sr = sf.read(ROOT / "production/audio/exports/room_props/board_2.wav")
    assert sr == RATE
    for when, pan, gain, speed_pct in [(3.78, .23, -36, 76), (4.34, .11, -39, 88),
                                        (15.98, .15, -36, 81), (16.33, .10, -39, 84)]:
        place(dry, signal.resample_poly(wood, 100, speed_pct), when, pan, gain)
    # The arch hears the same stream. Echoes have no isolated high, ringing tails.
    for c in range(2):
        u = np.arange(int(.68*RATE))/RATE
        ir = band(rng.normal(size=len(u)), 110, 2600)*np.exp(-8.2*u)*(u>.026)
        ir /= np.linalg.norm(ir)
        for delay, vol in [(.031, .36), (.061, .28), (.093, .14)]:
            ir[round((delay+.004*c)*RATE)] += vol
        source = water[c]*arch
        wet = signal.fftconvolve(source, ir)[:N]
        water[c] = water[c]*(1-.17*arch) + wet*(.56*source.std()/wet.std())
    audio = (water + dry) * np.clip(np.minimum(t, 18-t)/.48, 0, 1)
    assert np.max(abs(audio)) < .9
    print("18s stereo RMS %.2f peak %.2f dBFS, copper contact vs local water %.2f dB (100ms)" %
          (20*np.log10(audio.std()), 20*np.log10(abs(audio).max()),
           20*np.log10(rms(dry[1,:RATE])/rms(water[1,:RATE]))))
    return audio.T


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT/"fog_ferry.wav"
    manifest = ROOT/"production/manifests/audio_manifest.csv"
    with manifest.open(encoding="utf-8-sig", newline="") as fp:
        assert not any(row["ApprovalStatus"] == "Approved" and
                       (row["AssetID"] == ID or ROOT/row["ExportPath"] == path) for row in csv.DictReader(fp))
    catalog = json.loads((Path(earshot.__file__).parent/"data/textures/index.json").read_text(encoding="utf8"))["textures"]
    sf.write(path, mix(), RATE, subtype="PCM_16")
    project = Path(__file__).resolve().relative_to(ROOT).as_posix()
    update_manifest(manifest, [[ID, "Ambience", project, project, path.relative_to(ROOT).as_posix(),
                                RATE, 2, "PCM16 WAV", 18, ID, "TechnicalOnly", "Preview", ""]])
    update_manifest(Path(__file__).with_name("audio_license_manifest.csv"), [
        [ID, path.name, " | ".join(catalog[k]["page"] for k in ("froth", "brook")),
         catalog["froth"]["author"], catalog["froth"]["licence"], "Yes", "No", "Yes", "2026-12-27",
         f"Earshot {RENDERER[:7]} waves/sand {SEED}; stream/brook {SEED+1}; Turkon board_2.wav and original damped rope/stone"]])
