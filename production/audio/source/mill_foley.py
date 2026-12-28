"""Render the overshot wheel's one seamless environmental voice, offline."""
import csv
import json
import tempfile
from pathlib import Path

import earshot
import numpy as np
import soundfile as sf
from earshot.make import make
from scipy import signal

from room_foley import RATE, RENDERER, ROOT, update_manifest

ASSET = "AMB-MILL-RACE-01"
SEED = 27439
SECONDS = 24
DEST = ROOT / "production/audio/exports/ambience/mill_race.wav"


def render():
    manifest = ROOT / "production/manifests/audio_manifest.csv"
    with manifest.open(encoding="utf-8-sig", newline="") as fp:
        for row in csv.DictReader(fp):
            if row["ApprovalStatus"] == "Approved" and (
                    row["AssetID"] == ASSET or ROOT / row["ExportPath"] == DEST):
                raise ValueError("Do not overwrite approved ambience")
    catalog = Path(earshot.__file__).parent / "data/textures/index.json"
    source = json.loads(catalog.read_text(encoding="utf-8"))["textures"]["brook"]
    assert source["licence"].startswith("CC0") and "stream/brook" in source["ids"]
    with tempfile.TemporaryDirectory() as tmp:
        take = Path(tmp) / "race.wav"
        meta = make(sound="stream/brook", out=str(take), seed=SEED, dur=SECONDS,
                    loop=True, mono=True, sr=RATE, bits=24)
        x, sr = sf.read(take)
        assert meta["sound"] == "stream/brook" and sr == RATE and x.shape == (SECONDS*RATE,)
    # Filter across the loop boundary. All the turbulence, including the low
    # sound in the timber chute, follows the same continuous source.
    extended = np.pad(x, RATE, mode="wrap")

    def band(lo, hi):
        filt = signal.butter(2, [lo, hi], fs=RATE, btype="bandpass", output="sos")
        return signal.sosfiltfilt(filt, extended)[RATE:-RATE]

    body = band(137, 639)
    flow = band(85, 7600)
    y = flow + .44 * body * (flow.std() / body.std())
    y *= 10**(-20/20) / y.std()
    y = .86 * np.tanh(y/.86)
    DEST.parent.mkdir(parents=True, exist_ok=True)
    sf.write(DEST, y, RATE, subtype="PCM_16")
    check, sr = sf.read(DEST)
    step = abs(check[-1] - check[0])
    assert step < np.percentile(abs(np.diff(check)), 99.9)
    assert sr == RATE and np.max(abs(check)) < .87 and check.std() > .08
    print(f"{ASSET} {len(check)/sr}s peak {20*np.log10(np.max(abs(check))):.2f} dBFS, "
          f"RMS {20*np.log10(check.std()):.2f} dBFS, join delta {step:.5f}")
    project = Path(__file__).resolve().relative_to(ROOT).as_posix()
    update_manifest(manifest, [[ASSET, "Ambience", project, project, DEST.relative_to(ROOT).as_posix(),
                                RATE, 1, "PCM16 WAV", SECONDS, ASSET, "TechnicalOnly", "Preview", ""]])
    update_manifest(Path(__file__).with_name("audio_license_manifest.csv"), [
        [ASSET, DEST.name, source["page"], source["author"], source["licence"], "Yes", "No", "Yes",
         "2026-12-26", f"Earshot {RENDERER[:7]} stream/brook seed={SEED} brook-0/1.npz; Turkon loop EQ"]])


if __name__ == "__main__":
    render()
