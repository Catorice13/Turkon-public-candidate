"""Temporary Godot close-up meshes. Never save over the two acting masters."""
from pathlib import Path
import json
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"exports/shore"
OUT.mkdir(exist_ok=True,parents=True)


def surface(name,texture=None):
    m = bpy.data.materials.new(name)
    bsdf = next(n for n in m.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (1,1,1,1)
    bsdf.inputs["Roughness"].default_value = .84
    bsdf.inputs["Specular IOR Level"].default_value = .1
    if texture:
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(ROOT/"paint"/(texture+".png")),check_existing=True)
        m.node_tree.links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
    return m


def export(shore):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/f"CH_AZhe_{shore}_dialogue.blend"))
    scene = bpy.context.scene
    scene.frame_set(1)
    head = bpy.data.objects["HeadTilt"]
    head.animation_data_clear()
    cloth = surface("Cloth")
    paper = {k:surface(k,t) for k,t in [("Ivory","ivory"),("Reverse","indigo"),
                                       ("Turn","crease"),("Edge","crease")]}
    groups = ["LOW","Garments","Hat"]+(["Paddle"] if shore=="market" else [])
    chosen = [o for group in groups for o in bpy.data.collections[group].objects]
    dg = bpy.context.evaluated_depsgraph_get()
    bpy.ops.object.select_all(action="DESELECT")
    points,triangles = [],0
    for ob in chosen:
        # Keep the face's evaluated surface and the wearable's construction folds.
        ev = ob.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=dg)
        ob.modifiers.clear()
        ob.data = me
        me.name = "Shore_"+ob.name
        points.extend(ob.matrix_world @ v.co for v in me.vertices)
        triangles += sum(len(p.vertices)-2 for p in me.polygons)
        ob.select_set(True)
        if "Scroll" in me.uv_layers:
            for i,m in enumerate(me.materials):
                me.materials[i] = paper[m.name.removeprefix("AZ_")]
            if "Ink.R" in me.uv_layers:
                # Both eyes share v; the shader recovers right u from their constant sum.
                left,right = (me.uv_layers[k].data for k in ("Ink.L","Ink.R"))
                for a,b in zip(left,right):
                    assert abs(a.uv.y-b.uv.y)<.0001 and abs(a.uv.x+b.uv.x+.099130435)<.0002
                me.uv_layers.remove(me.uv_layers["Ink.R"])
            me.uv_layers.active_index = 0
        else:
            colors = me.color_attributes.new(name="Wash",type="FLOAT_COLOR",domain="CORNER")
            palette = [m.diffuse_color[:] for m in me.materials]
            for face in me.polygons:
                col = palette[face.material_index]
                for j in face.loop_indices:
                    colors.data[j].color = col
            me.materials.clear()
            me.materials.append(cloth)
    head.select_set(True)
    path = OUT/f"CH_AZhe_{shore}.glb"
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,
                              export_animations=False,export_vertex_color="ACTIVE",
                              export_yup=True,export_cameras=False,export_lights=False)
    lo,hi = [Vector([op(p[i] for p in points) for i in range(3)]) for op in (min,max)]
    print(path.name,triangles,lo,hi)
    assert abs(lo.z)<.005
    return {"file":path.name,"triangles":triangles,"source_bounds_m":[list(lo),list(hi)],
            "head_blender_m":list(head.location),"head_rest_xyz":list(head.rotation_euler)}


report = {"status":"isolated preview only","axes":"Blender -Y to Godot +Z, metres, feet origin",
          "eyes":"../../paint/dialogue{L,R}.png, sRGB, ../../paint/dialogue.json",
          "inferred":"costume backs, sleeve depth, hat rests, gloved hands",
          "outfits":[export(k) for k in ("market","mall")]}
(OUT/"asset-manifest.json").write_text(json.dumps(report,indent=2)+"\n")
