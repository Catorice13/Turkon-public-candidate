"""Pose-level sight lines and collar clearance, measured on evaluated Blender meshes."""
import importlib
import json
from pathlib import Path
import sys

import bpy
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT/"build"))
checks = importlib.import_module("04_fit_checks")
DATA = json.loads((ROOT/"paint/dialogue.json").read_text(encoding="utf8"))


def snapshot():
    dg = bpy.context.evaluated_depsgraph_get()
    trees,ink = {},[]
    for ob in bpy.context.scene.objects:
        if ob.type!="MESH" or ob.hide_render:
            continue
        ev = ob.evaluated_get(dg)
        me = ev.to_mesh()
        me.transform(ev.matrix_world)
        part = ob.name.removeprefix("CH_AZhe_").removesuffix("_LOD0")
        trees[part] = BVHTree.FromPolygons([v.co for v in me.vertices],[p.vertices[:] for p in me.polygons])
        if part=="Paper":
            for side in ("Ink.L","Ink.R"):
                for u,v in ((.42,.485),(.42,.76),(.42,.31),(.27,.5),(.59,.5)):
                    ink.append(checks.ink_point(me,side,u,v))
        ev.to_mesh_clear()
    assert len(ink)==10
    return trees,ink


def check(asset,source):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f"CH_AZhe_{source}.blend"))
    scene = bpy.context.scene
    animated = source.endswith("dialogue")
    paper = bpy.data.objects["CH_AZhe_Paper_LOD0"]
    assert paper["ink_scale"]==1.15
    for ob in bpy.data.collections["LOW"].objects:
        other = original[ob.name]
        assert [v.co[:] for v in ob.data.vertices]==other[0]
        assert [[v.uv[:] for v in layer.data] for layer in ob.data.uv_layers]==other[1]
    parts = (["MandarinCollar","ServiceCap","FerryInsignia","CoatL","CoatR","OpenGlove"] if asset=="mall"
             else ["CrossedLapel","BambooCrown","SplitBamboo","Hoops","Scull","ShoulderTie"])
    poses = sorted(set(int(f) for f in DATA["markers"])|{k[0] for k in DATA["head_delta_degrees"]}) if animated else [1]
    views = [(-11,4)] if animated else [(-6,2.5),(-18,8.6),(-18,15),(-18,32)]
    result = {"poses":poses,"views":views,"sight_lines":len(poses)*len(views)*10,
              "parts_against_paper_fold":parts,"blocked":[],"intersections":[],"touch":{}}
    for f in poses:
        scene.frame_set(f)
        trees,ink = snapshot()
        for a in parts:
            for b in ("Paper","Fold"):
                if trees[a].overlap(trees[b]):
                    result["intersections"].append([f,a,b])
        if f==1:
            contacts = [("HatRest","Paper")]
            if asset=="mall":
                contacts.extend([("OpenGlove","InviteCuff"),("FoldedGlove","RestCuff"),
                                 ("ServiceCap","FerryInsignia")])
            result["touch"] = {a+"/"+b:len(trees[a].overlap(trees[b])) for a,b in contacts}
        for az,el in views:
            direction = checks.view_direction(az,el)
            for j,p in enumerate(ink):
                for name,tree in trees.items():
                    if tree.ray_cast(p+direction*.0001,direction)[0] is not None:
                        result["blocked"].append([f,az,el,j,name])
    print(source,result)
    out = ROOT/"review"/("dialogue" if animated else asset)
    (out/(asset+"_fit.json" if animated else "fit.json")).write_text(json.dumps(result,indent=2)+"\n")
    assert not result["intersections"] and not result["blocked"] and all(result["touch"].values())


bpy.ops.wm.open_mainfile(filepath=str(ROOT/"CH_AZhe_shared.blend"))
original = {o.name:([v.co[:] for v in o.data.vertices],[[v.uv[:] for v in l.data] for l in o.data.uv_layers])
            for o in bpy.data.collections["LOW"].objects}
check("mall","mall")
if "--all" in sys.argv:
    for name in ("mall","market"):
        check(name,name+"_dialogue")
