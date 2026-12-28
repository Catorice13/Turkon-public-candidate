"""Measure A's right-hand figure without punching holes in the light gloves."""
from pathlib import Path
import sys

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT.parents[3]/".agents/skills/blender-image-to-3d/scripts"))
import compose_review as measure

source = Image.open(ROOT/"concept/A_harbor.png").crop((574,12,1010,985)).convert("RGBA")
gray = np.array(source.convert("L"))
mask = (gray < 224).astype("uint8")
mask[-26:] &= gray[-26:] < 155
cv2.floodFill(mask, None, (0,0), 2)
source.putalpha(Image.fromarray((mask != 2).astype("uint8")*255))
source.save(ROOT/"ref/A_mall_measure.png")
print(measure.profile(measure.ref_mask(source)))
