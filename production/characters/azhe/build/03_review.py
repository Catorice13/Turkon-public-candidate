"""Use the R1 cameras unchanged, adding a profile inspection and an eight-view clay pass."""
from pathlib import Path
import sys
from math import radians

import bpy
from mathutils import Quaternion

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT.parents[3] / ".agents/skills/blender-image-to-3d/scripts"))
import review_render as review

OUT = ROOT / "review/forms"
review.FIXED_VIEWS.update(bank=(-18,15,0),boat=(-18,8.6,0),overhead=(-18,32,0),
                          curl=(-64,9,85), greeting=(-25,7,75))


def render(mode, views, size, *extra):
    args = ["--blend", str(ROOT / "CH_AZhe_forms.blend"), "--collections","LOW",
            "--out",str(OUT/mode),"--views",views,"--mode",mode,
            "--res",*map(str,size),"--ref-cam","-12","1","112","--gameplay-px","44",*extra]
    review.main(review.parse(args))


@bpy.app.handlers.persistent
def display(scene, *args):
    scene.view_settings.exposure = .55
    scene.cycles.use_denoising = True


def color(quick=False):
    bpy.app.handlers.render_pre.append(display)
    mode = "material"
    render(mode,"front,curl" if quick else "front,side,threequarter,bank,boat,overhead,curl,greeting",
           (970,655) if quick else (1440,966),"--samples","6" if quick else "24")
    scene = bpy.context.scene
    cam = scene.camera
    scene.render.resolution_x,scene.render.resolution_y = 1584,1232
    cam.rotation_quaternion @= Quaternion((0,0,1),radians(-21.5))
    review.render_to(scene,str(OUT/mode/"material_listening.png"))
    scene.render.resolution_x,scene.render.resolution_y = 136,92
    for name, height in (("bank",5.47),("boat",7.74),("overhead",12.)):
        az, pitch, _ = review.FIXED_VIEWS[name]
        direction = review.view_direction(az,pitch)
        cam.rotation_quaternion = (-direction).to_track_quat("-Z","Y")
        cam.location = direction*36
        cam.location.z += 1.005
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = height*136/1080
        review.render_to(scene,str(OUT/mode/f"native_{name}.png"))


if __name__ == "__main__":
    if "--tone" in sys.argv:
        color("--quick" in sys.argv)
    else:
        render("silhouette","front,side,threequarter",(1100,740))
        if "--quick" not in sys.argv:
            render("clay","front,side,threequarter",(1100,740),"--turntable","8")
