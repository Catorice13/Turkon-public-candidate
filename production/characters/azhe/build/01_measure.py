"""Measure the large A portrait, excluding the collar. Do not rescale its axes independently."""
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]


def portrait():
    source = Image.open(ROOT / "concept/A_harbor.png").convert("RGBA")
    box = (32, 983, 580, 1384)
    patch = source.crop(box)
    # Sampling along the existing chin line separates the paper from the dark tunic.
    x, y = np.meshgrid(np.arange(box[0], box[2]), np.arange(box[1], box[3]))
    lower = np.interp(x, [245, 260, 310, 360, 400, 450, 480, 495],
                      [1355, 1350, 1335, 1318, 1301, 1277, 1261, 1252])
    keep = ((x < 215) | (x > 495) | (y < lower)) & (np.asarray(patch.convert("L")) < 242)
    keep &= (x < 495) | (y < 1254)
    patch.putalpha(Image.fromarray(keep.astype("uint8") * 255))
    # Remove the pose roll for the review camera, retaining all original foreshortening.
    level = patch.rotate(-21.5, expand=True, resample=Image.Resampling.BICUBIC)
    left, top, right, bottom = level.getchannel("A").point(lambda p: 255 if p > 16 else 0).getbbox()
    level = level.crop((left-10, top-10, right+10, bottom+10))
    ref = ROOT / "ref"
    ref.mkdir(exist_ok=True)
    level.save(ref / "A_portrait_measure.png")
    print("calibration matte bounds", level.getbbox())


if __name__ == "__main__":
    portrait()
