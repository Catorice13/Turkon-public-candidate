"""Read an R09 master, produce a sandbox-only, vertex-colour skinned GLB.

blender -b CH_Muye_R09.blend --python-exit-code 1 -P export_preview.py
No save operation: the opened Blender document is the source of record.
"""
import hashlib
import json
from pathlib import Path

import bpy
import numpy as np

OUT = Path(__file__).resolve().parent
source = Path(bpy.data.filepath)
assert source.name == "CH_Muye_R09.blend"
rig = bpy.data.objects["CH_Muye"]
rig.animation_data_clear()
rig.data.pose_position = "REST"
bpy.context.view_layer.update()


def v3(v):
    # Blender Z up → Godot Y up, same conversion as the glTF exporter.
    return [round(v.x, 8), round(v.z, 8), round(-v.y, 8)]


sockets = {obj.name: {"bone": obj.parent_bone, "p": v3(obj.matrix_world.translation)}
           for obj in bpy.data.collections["SOCKETS"].objects}
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"
          and any(c.name[:2] in {f"{n:02d}" for n in range(1, 11)} for c in o.users_collection)]
assert 670 <= len(meshes) <= 690
src_tris = sum(sum(max(0, len(p.vertices)-2) for p in obj.data.polygons) for obj in meshes)

mat = bpy.data.materials.new("Muye R09 | vertex paint preview")
mat.use_nodes = True
mat.node_tree.nodes.clear()
shader = mat.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
out = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
mat.node_tree.links.new(shader.outputs[0], out.inputs["Surface"])
shader.inputs["Roughness"].default_value = 0.92
shader.inputs["Specular IOR Level"].default_value = 0.2
color_node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
color_node.layer_name = "R09_Paint"
mat.node_tree.links.new(color_node.outputs["Color"], shader.inputs["Base Color"])

for o in meshes:
    bpy.context.view_layer.objects.active = o
    if o.data.users > 1:
        o.data = o.data.copy()
    for mod in list(o.modifiers):
        if mod.type != "ARMATURE":
            o.modifiers.remove(mod)
    me = o.data
    # Preserve painted colour (including the cloak emblem). The Cycles
    # lighting/outline graph stays in the master, never in the game asset.
    values = np.zeros((len(me.vertices), 4), dtype=np.float32)
    wash = me.color_attributes.get("Wash")
    if wash and wash.domain == "POINT":
        wash.data.foreach_get("color", values.ravel())
    else:
        values[:] = tuple(o.material_slots[0].material.diffuse_color) if o.material_slots else (0.2, 0.2, 0.2, 1)
    values[:, 3] = 1
    for layer in list(me.color_attributes):
        me.color_attributes.remove(layer)
    me.color_attributes.new(name="R09_Paint", type="BYTE_COLOR", domain="POINT").data.foreach_set("color", values.ravel())
    me.materials.clear()
    me.materials.append(mat)
    if len(me.polygons) > 175:
        decimate = o.modifiers.new("Preview triangle budget", "DECIMATE")
        decimate.ratio = 0.20 if o.name.startswith(("Face |", "Hand", "Cloak | leaf")) else 0.065
        bpy.ops.object.modifier_move_up(modifier=decimate.name)
        bpy.ops.object.modifier_apply(modifier=decimate.name)

bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
hero = meshes[0]
bpy.context.view_layer.objects.active = hero
bpy.ops.object.join()
hero.name = "Muye_R09_Preview"
hero.data.name = hero.name
hero.data.calc_loop_triangles()
assert hero.parent == rig and hero.find_armature() == rig

bone_names = {b.name for b in rig.data.bones if b.use_deform}
valid_groups = {g.index for g in hero.vertex_groups if g.name in bone_names}
weights = [[(g.group, g.weight) for g in v.groups if g.group in valid_groups and g.weight > 0.0]
           for v in hero.data.vertices]
assert all(1 <= len(row) <= 4 for row in weights)
assert max(abs(sum(w for _, w in row)-1) for row in weights) < 0.001
rig.select_set(True)
rig.data.pose_position = "POSE"
bpy.context.view_layer.update()
bpy.ops.export_scene.gltf(
    filepath=str(OUT / "muye_r09.glb"), export_format="GLB", use_selection=True,
    export_animations=False, export_yup=True, export_skins=True, export_normals=True,
    export_texcoords=False, export_vertex_color="NAME", export_vertex_color_name="R09_Paint",
    export_all_vertex_colors=False, export_def_bones=False,
)
(OUT / "asset.json").write_text(json.dumps({
    "source": source.name, "sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
    "source_triangles": src_tris, "preview_triangles": len(hero.data.loop_triangles),
    "preview_vertices": len(hero.data.vertices), "bone_count": len(rig.data.bones),
    "source_meshes": len(meshes), "source_facing": "+Z after glTF",
    "sockets": sockets, "preview_only": True,
}, indent=2), encoding="utf-8")
