"""Neutral evidence for the adjusted shared head and the detachable market costume."""
from pathlib import Path
import os
import sys
import tempfile

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
FITTING = "market_worn" if "--worn" in sys.argv else "market"
if "--mall" in sys.argv:
    FITTING = "mall"
OUT = ROOT / "review"/FITTING
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT.parents[3]/".agents/skills/blender-image-to-3d/scripts"))
import review_render as review

review.FIXED_VIEWS.update(bank=(-18,15,0),boat=(-18,8.6,0),overhead=(-18,32,0),
                          portrait=(9,5,90),back3=(141,12,0))


@bpy.app.handlers.persistent
def display(scene,*args):
    if scene.render.engine != "CYCLES":
        return
    scene.view_settings.exposure = .55
    scene.cycles.use_denoising = True
    if scene.get("azhe_revision") in ("04_market","05_wear","06_mall"):
        key = bpy.data.objects.get("_review_key")
        if key:
            key.data.angle = .23
            key.data.color = (1,.91,.80)
        fill = bpy.data.objects.get("_review_fill")
        if fill:
            fill.data.angle = .45
            fill.data.color = (.81,.93,1)
            fill.data.energy = 1.55
            fill.rotation_quaternion = (-review.view_direction(43,13)).to_track_quat("-Z","Y")
    if any(d.type == "OPTIX" and d.use for d in bpy.context.preferences.addons["cycles"].preferences.devices):
        scene.cycles.device = 'GPU'
        if FITTING=="mall":
            scene.cycles.denoising_use_gpu = True
            scene.render.use_persistent_data = True


def run(mode,views,size,folder,head=False,extra=()):
    asset = "shared" if head else FITTING
    groups = "LOW,Garments,Hat" if asset=="mall" else "LOW,Garments,Hat,Paddle"
    ref = ["-6","2.5","0"] if asset=="mall" else ["-7","1","0"]
    params = ["--blend",str(ROOT/f"CH_AZhe_{asset}.blend"),"--out",str(OUT/folder),
              "--collections","LOW" if head else groups,
              "--views",views,"--res",*map(str,size),"--mode",mode,
              "--ref-cam",*(["-12","1","112"] if head else ref),
              "--gameplay-px","44" if head else "238","--samples","24",*extra]
    review.main(review.parse(params))


def native():
    scene = bpy.context.scene
    cam = scene.camera
    scene.render.resolution_x,scene.render.resolution_y = 1480,1050
    d = review.view_direction(-5,4)
    cam.rotation_quaternion = (-d).to_track_quat("-Z","Y")
    cam.location = Vector((-.03,-.04,1.01))+d*36
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = .775
    review.render_to(scene,str(OUT/"tone"/"detail.png"))
    if FITTING=="market_worn":
        for name,az,pitch,center,span in [
            ("shoulder",26,10,(.18,-.12,.652),.432),
            ("pleats",-9,3,(.034,-.15,.526),.488),
            ("hem",9,6,(.044,-.111,.202),.35)]:
            d = review.view_direction(az,pitch)
            cam.rotation_quaternion = (-d).to_track_quat("-Z","Y")
            cam.location = Vector(center)+d*36
            cam.data.ortho_scale = span
            review.render_to(scene,str(OUT/"tone"/f"{name}.png"))
    scene.render.resolution_x,scene.render.resolution_y = 204,308
    for name,height in (("bank",5.47),("boat",7.74),("overhead",12.)):
        az,pitch,_ = review.FIXED_VIEWS[name]
        d = review.view_direction(az,pitch)
        cam.rotation_quaternion = (-d).to_track_quat("-Z","Y")
        cam.location = Vector((-.025,0,.636))+d*36
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = height*204/1080
        review.render_to(scene,str(OUT/"tone"/f"native_{name}.png"))


if __name__ == "__main__":
    os.environ.setdefault("OPTIX_CACHE_PATH",tempfile.gettempdir())
    pref = bpy.context.preferences.addons["cycles"].preferences
    pref.compute_device_type = "OPTIX"
    pref.refresh_devices()
    for device in pref.devices:
        device.use = device.type == "OPTIX"
    bpy.app.handlers.render_pre.append(display)
    if "--head" in sys.argv:
        run("material","front,side,threequarter",(1440,966),"head",True)
    elif "--quick" in sys.argv:
        run("material","portrait,overhead",(800,1050),"quick",extra=["--samples","8"])
    elif "--spin" in sys.argv:
        run("material","back3",(460,580),"spin",extra=["--samples","8","--turntable","12"])
    elif "--tone" in sys.argv:
        run("material","front,side,threequarter,portrait,back3,overhead,bank,boat",
            (1180,1620),"tone")
        native()
    else:
        views = "front,side,threequarter"
        run("silhouette",views,(860,1200),"silhouette")
        run("clay",views,(860,1200),"clay",extra=["--turntable","8"])
