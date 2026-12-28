"""R3: keep the approved paper cage, increase the two ink impressions in place."""
import sys
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT.parents[3]/".agents/skills/blender-image-to-3d/assets"))
import build_template as phase

SCALE = 1.15
# Iris centre (-1, 1.2) in the 100 x 80 mm painting window; the x origin is +7.
PUPIL = Vector((.5-8/100, .5-1.2/80))


def build():
    dst = ROOT / "CH_AZhe_shared.blend"
    scene = phase.open_master(dst if dst.exists() else ROOT / "CH_AZhe_forms.blend")
    paper = bpy.data.objects["CH_AZhe_Paper_LOD0"]
    old = paper.get("ink_scale",1.0)
    if old != SCALE:
        for side in ("Ink.L","Ink.R"):
            for entry in paper.data.uv_layers[side].data:
                entry.uv = PUPIL+(entry.uv-PUPIL)*(old/SCALE)
        paper["ink_scale"] = SCALE
    scene["azhe_revision"] = "04_shared"
    phase.save_master(dst)


if __name__ == "__main__":
    build()
