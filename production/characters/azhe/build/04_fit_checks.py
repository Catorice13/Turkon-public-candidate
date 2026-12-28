"""Check the posed meshes, not their axis-aligned bounding boxes."""
from pathlib import Path
import json
import sys
import bpy
from mathutils import Vector, geometry
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT.parents[3]/".agents/skills/blender-image-to-3d/scripts"))
from review_render import view_direction


def ink_point(mesh, name, u, v):
    target = Vector((u,v,0))
    uv = mesh.uv_layers[name].data
    for tri in mesh.loop_triangles:
        if tri.material_index != 0:
            continue
        coords = [uv[i].uv.to_3d() for i in tri.loops]
        if geometry.intersect_point_tri_2d(target.xy,*(c.xy for c in coords)):
            return geometry.barycentric_transform(target,*coords,*(mesh.vertices[i].co for i in tri.vertices))
    raise ValueError("Lost ink window "+name)


def run():
    asset = "market_worn" if "--worn" in sys.argv else "market"
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f"CH_AZhe_{asset}.blend"))
    dg = bpy.context.evaluated_depsgraph_get()
    trees, ink, bounds = {}, {}, []
    for group in ("LOW","Garments","Hat","Paddle"):
        for ob in bpy.data.collections[group].objects:
            evaluated = ob.evaluated_get(dg)
            me = evaluated.to_mesh()
            me.transform(evaluated.matrix_world)
            name = ob.name.removeprefix("CH_AZhe_").removesuffix("_LOD0")
            trees[name] = BVHTree.FromPolygons([v.co for v in me.vertices],
                                                [p.vertices[:] for p in me.polygons])
            if name == "Paper":
                for side in ("Ink.L","Ink.R"):
                    ink[side] = [ink_point(me,side,u,v) for u,v in
                                 ((.42,.485),(.42,.71),(.42,.34),(.31,.5),(.55,.5))]
            bounds.extend([v.co.copy() for v in me.vertices])
            evaluated.to_mesh_clear()
    tests = {}
    for part in ("BambooCrown","Hoops","SplitBamboo","BrimStitches","Scull",
                 "ScullWrap","CrossedLapel","ShoulderTie","ShoulderStraw","OarHand"):
        for other in ("Paper","Fold","Scull"):
            if other==part or (part=="ScullWrap" and other=="Scull"):
                continue
            tests[part+"/"+other] = len(trees[part].overlap(trees[other]))
    eyes = {}
    for el in (1,8.6,15,32):
        d = view_direction(-7 if el==1 else -18,el)
        blocked = []
        for side,samples in ink.items():
            for i,p in enumerate(samples):
                for name,tree in trees.items():
                    if tree.ray_cast(p+d*.0001,d)[0] is not None:
                        blocked.append(f"{name}/{side}/{i}")
        eyes[str(el)] = blocked
    contact = {k:tests.pop(k) for k in ("OarHand/Scull",)}
    contact["HatRest/Paper"] = len(trees["HatRest"].overlap(trees["Paper"]))
    if asset=="market_worn":
        for name in ("LongRushes","RainMantle","ShoulderStraw","CapeLining"):
            tests["OarSleeve/"+name] = len(trees["OarSleeve"].overlap(trees[name]))
    report = {"min_max_m":[[round(op(v[i] for v in bounds),5) for i in range(3)] for op in (min,max)],
              "contacts":contact,"intersection_pairs":tests,"blocked_eye_samples":eyes}
    print(report)
    out = ROOT/"review"/asset
    out.mkdir(parents=True,exist_ok=True)
    (out/"fit.json").write_text(json.dumps(report,indent=2)+"\n")
    assert not any(tests.values()) and all(contact.values()) and not any(eyes.values())


if __name__ == "__main__":
    run()
