"""Blender review cameras only. No review light or pose is saved into the master."""
from pathlib import Path
from math import radians
import sys
import bpy
from mathutils import Quaternion


ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT.parents[3] / ".agents/skills/blender-image-to-3d/scripts"))
import review_render as review


@bpy.app.handlers.persistent
def display(scene, *args):
    if scene.render.engine == "CYCLES":
        scene.view_settings.exposure = .55
        scene.cycles.use_denoising = True


def render(mode, folder, views, size, ref=True, extra=()):
    args = ["--blend", str(ROOT / "CH_AZhe_master.blend"), "--collections", "LOW",
            "--out", str(ROOT / "review" / folder), "--views", views,
            "--mode", mode, "--res", *map(str,size), "--samples", "64"]
    if ref:
        args += ["--ref-cam", "-12", "1", "112", "--gameplay-px", "44"]
    review.main(review.parse([*args,*extra]))


if __name__ == "__main__":
    review.FIXED_VIEWS.update(bank=(-18,15,0), boat=(-18,8.6,0), overhead=(-18,32,0),
                              greeting=(-25,7,75))
    if "--quick" in sys.argv:
        render("material","tone","front", (820,560), extra=["--samples","12"])
    else:
        for mode in ["clay","silhouette"]:
            render(mode,mode,"front,side,threequarter", (1100,740))
        render("clay","scale","front",(1100,540),False,["--show-ref"])
        bpy.app.handlers.render_pre.append(display)
        render("material","tone","front,side,left,threequarter,bank,boat,overhead,greeting",
               (1280,860))
        # Crop the exact 1080p pitch/scale of each orthographic lens around the head.
        scene = bpy.context.scene
        cam = scene.camera
        # Preview a listening tilt around the optical axis; the neutral master stays upright.
        scene.render.resolution_x, scene.render.resolution_y = 1440, 1120
        cam.rotation_quaternion @= Quaternion((0,0,1),radians(-21.5))
        review.render_to(scene,str(ROOT / "review/tone/material_listening.png"))
        scene.render.resolution_x, scene.render.resolution_y = 136, 92
        for name, height in (("bank",5.47),("boat",7.74),("overhead",12.0)):
            az, pitch, _ = review.FIXED_VIEWS[name]
            direction = review.view_direction(az,pitch)
            cam.rotation_quaternion = (-direction).to_track_quat("-Z","Y")
            cam.location = direction*36
            cam.location.z += 1.005
            cam.data.type = "ORTHO"
            cam.data.ortho_scale = height*136/1080
            review.render_to(scene,str(ROOT / "review/tone" / f"native_{name}.png"))
