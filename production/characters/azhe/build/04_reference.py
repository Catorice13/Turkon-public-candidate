"""Extract the occupied pixels of A's market figure for silhouette checks only."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT.parents[3]/".agents/skills/blender-image-to-3d/scripts"))
import compose_review as measure


source = Image.open(ROOT/"concept/A_harbor.png").crop((12,10,574,982)).convert("RGBA")
mask = np.array(source.convert("L")) < 232
mask[-18:] &= np.array(source.convert("L"))[-18:] < 161
source.putalpha(Image.fromarray(mask.astype("uint8")*255))
source.save(ROOT/"ref/A_market_measure.png")
print(measure.profile(measure.ref_mask(source)))
