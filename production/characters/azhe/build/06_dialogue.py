"""Two non-destructive acting takes. No Python drivers needed for playback."""
import importlib
import json
from math import radians
import os
from pathlib import Path
import sys
import tempfile

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"review/dialogue"
DATA = json.loads((ROOT/"paint/dialogue.json").read_text(encoding="utf8"))
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT/"build"))
lights = importlib.import_module("04_review")
review = lights.review
ASSET = "mall" if "--mall" in sys.argv else "market"
SOURCE = "mall" if ASSET=="mall" else "market_worn"
TAKE = ROOT/f"CH_AZhe_{ASSET}_dialogue.blend"


def animate_ink(tree):
    nodes,links = tree.nodes,tree.links
    def node(kind,label,x,y):
        n = nodes.new("ShaderNode"+kind)
        n.name = n.label = label
        n.location = x,y
        return n

    control = node("Value","AZhe tile",-2450,-1150).outputs[0]
    keys = DATA["tile_by_frame_from_1"]
    for i,tile in enumerate(keys,1):
        if i==1 or keys[i-2]!=tile:
            control.default_value = tile
            control.keyframe_insert("default_value",frame=i)
    action = tree.animation_data.action
    action.name = "AZhe_Ink_Dialogue"
    for curve in action.layers[0].strips[0].channelbags[0].fcurves:
        for key in curve.keyframe_points:
            key.interpolation = "CONSTANT"
    cols,rows = DATA["grid"]

    def math(op,a,b,x,y):
        n = node("Math","Tile "+op,x,y)
        n.operation = op
        for i,value in enumerate((a,b)):
            if isinstance(value,(int,float)):
                n.inputs[i].default_value = value
            else:
                links.new(value,n.inputs[i])
        return n.outputs[0]

    col = math("MODULO",control,cols,-2240,-940)
    row = math("DIVIDE",control,cols,-2240,-1250)
    row = math("FLOOR",row,0,-2050,-1250)
    row = math("SUBTRACT",rows-1,row,-1860,-1250)
    shift = node("CombineXYZ","Cell offset",-1650,-950)
    links.new(col,shift.inputs[0])
    links.new(row,shift.inputs[1])
    for i,side in enumerate(("L","R")):
        tex = nodes["Pigment:eye"+side]
        src = ROOT/f"paint/dialogue{side}.png"
        tex.image = bpy.data.images.load(str(src))
        tex.image.filepath = bpy.path.relpath(str(src))
        tex.image.pack()
        uv = nodes["Pigment:Ink."+side]
        uv.location.x = -2350
        coords = uv.outputs[0]
        # The UV extends along the entire scroll. Clamp to transparent gutters
        # before translating, or adjacent impressions will appear on the coils.
        for j,(op,v) in enumerate([("MAXIMUM",(.035,.035,0)),("MINIMUM",(.965,.965,0)),
                                    ("ADD",None),("DIVIDE",(cols,rows,1))]):
            n = node("VectorMath",side+" "+op,-2130+j*214,uv.location.y)
            n.operation = op
            links.new(coords,n.inputs[0])
            if v is None:
                links.new(shift.outputs[0],n.inputs[1])
            else:
                n.inputs[1].default_value = v
            coords = n.outputs[0]
        links.new(coords,tex.inputs[0])


def stage():
    scene = bpy.context.scene
    cam = bpy.data.objects.new("Dialogue",bpy.data.cameras.new("Dialogue"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    direction = review.view_direction(-11,4)
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (-direction).to_track_quat("-Z","Y")
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = .595 if ASSET=="mall" else .556
    cam.location = Vector((-.016,-.04,1.069 if ASSET=="mall" else 1.006))+direction*4
    scene.render.engine = "CYCLES"
    scene.render.film_transparent = True
    scene.render.resolution_x,scene.render.resolution_y = 840,630
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.use_denoising = True
    scene.cycles.samples = 24
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = .55
    review.ensure_world(scene,.4,(.55,.55,.6))
    review.add_light_rig(scene,Vector((0,0,1)),1)
    lights.display(scene)
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            space = area.spaces.active
            space.region_3d.view_perspective = "CAMERA"
            space.overlay.show_overlays = False
            space.shading.type = "MATERIAL"


def build():
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f"CH_AZhe_{SOURCE}.blend"))
    scene = bpy.context.scene
    scene.render.fps = DATA["fps"]
    scene.frame_start,scene.frame_end = 1,len(DATA["tile_by_frame_from_1"])
    animate_ink(bpy.data.materials["AZ_Ivory"].node_tree)
    head = bpy.data.objects["HeadTilt"]
    if ASSET=="market":
        bpy.data.objects["CH_AZhe_ShoulderTie_LOD0"].location.z -= .005
    rest = head.rotation_euler.copy()
    for frame,*offsets in DATA["head_delta_degrees"]:
        head.rotation_euler = [base+radians(delta) for base,delta in zip(rest,offsets)]
        head.keyframe_insert("rotation_euler",frame=frame)
    head.animation_data.action.name = "AZhe_Greeting_"+ASSET
    for frame,label in DATA["markers"].items():
        scene.timeline_markers.new(label,frame=int(frame))
    scene.frame_set(1)
    scene["azhe_revision"] = "06_mall" if ASSET=="mall" else "05_wear"
    stage()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(TAKE))


def check_and_render():
    bpy.ops.wm.open_mainfile(filepath=str(TAKE))
    scene = bpy.context.scene
    tree = bpy.data.materials["AZ_Ivory"].node_tree
    head = bpy.data.objects["HeadTilt"]
    rest = head.matrix_world.copy()
    for i,tile in enumerate(DATA["tile_by_frame_from_1"],1):
        scene.frame_set(i)
        assert tree.nodes["AZhe tile"].outputs[0].default_value == tile, i
    assert head.matrix_world == rest
    assert all(tree.nodes["Pigment:eye"+s].image.packed_file for s in ("L","R"))
    folder = OUT/ASSET
    folder.mkdir(exist_ok=True)
    print("Checked",ASSET,scene.frame_end,"frames and loop.")
    if "--check" in sys.argv:
        return
    os.environ.setdefault("OPTIX_CACHE_PATH",tempfile.gettempdir())
    pref = bpy.context.preferences.addons["cycles"].preferences
    pref.compute_device_type = "OPTIX"
    pref.refresh_devices()
    for d in pref.devices:
        d.use = d.type=="OPTIX"
    lights.display(scene)
    scene.render.use_persistent_data = True
    scene.cycles.denoising_use_gpu = scene.cycles.device=="GPU"
    for frame in map(int,DATA["markers"]):
        scene.frame_set(frame)
        review.render_to(scene,str(folder/f"still_{frame:03}.png"))
    if "--film" in sys.argv:
        scene.cycles.samples = 8
        scene.render.resolution_x,scene.render.resolution_y = 640,480
        for frame in range(1,scene.frame_end+1):
            scene.frame_set(frame)
            review.render_to(scene,str(folder/f"shot_{frame:03}.png"))


if __name__=="__main__":
    if "--build" in sys.argv:
        build()
    check_and_render()
