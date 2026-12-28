"""Develop A's parchment in a separate master. The neutral R1 cage is the source."""
from pathlib import Path
from math import exp, sin
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree


ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "CH_AZhe_master.blend"
MASTER = ROOT / "CH_AZhe_forms.blend"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT.parents[3] / ".agents/skills/blender-image-to-3d/assets"))
import build_template as phase

phase.OWNER_TAG = "phase:03_forms"
PIVOT = .89
COLS = 19
ROWS = 56


def material(name, rgb):
    mat = phase.material("AZ_" + name, (*rgb, 1), .84)
    mat.diffuse_color = (*rgb, 1)
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs["Specular IOR Level"].default_value = .075
    return mat


def pigment(mat, name, eyes=False):
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    for node in list(nodes):
        if node.name.startswith("Pigment:"):
            nodes.remove(node)
    bsdf = next(n for n in nodes if n.type == 'BSDF_PRINCIPLED')

    def make(kind, label, x, y):
        node = nodes.new("ShaderNode"+kind)
        node.location = (x,y)
        node.name = "Pigment:"+label
        node.label = label
        return node

    def plate(file, uv_name, row):
        src = ROOT / "paint" / (file+".png")
        tex = make("TexImage",file,-1230,row)
        tex.image = bpy.data.images.load(str(src),check_existing=True)
        tex.image.filepath = bpy.path.relpath(str(src))
        tex.image.reload()
        tex.extension = 'CLIP' if file.startswith("eye") else 'EXTEND'
        if mat.name == "AZ_Edge":
            mapping = make("TexCoord","Cut face",-1460,row)
            tex.projection = 'BOX'
            tex.projection_blend = .25
        else:
            mapping = make("UVMap",uv_name,-1460,row)
            mapping.uv_map = uv_name
        links.new(mapping.outputs[0],tex.inputs[0])
        return tex

    base = plate(name,"Scroll",320)
    color = base.outputs["Color"]
    if eyes:
        for i,side in enumerate(("L","R")):
            eye = plate("eye"+side,"Ink."+side,-20-340*i)
            mix = make("MixRGB","Ink."+side,-860+i*225,160-i*168)
            links.new(eye.outputs["Alpha"],mix.inputs[0])
            links.new(color,mix.inputs[1])
            links.new(eye.outputs["Color"],mix.inputs[2])
            color = mix.outputs[0]
    links.new(color,bsdf.inputs["Base Color"])
    rough = make("MapRange","Fibre roughness",-590,430)
    rough.inputs["To Min"].default_value = .90
    rough.inputs["To Max"].default_value = .73
    links.new(base.outputs["Color"],rough.inputs[0])
    links.new(rough.outputs[0],bsdf.inputs["Roughness"])
    for node in nodes:
        node.select = node == base
    nodes.active = base


def part(name, verts, faces, mats):
    label = f"CH_AZhe_{name}_LOD0"
    data = bpy.data.meshes.new(label)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = phase.own(bpy.data.objects.new(label, data))
    obj.location.z = PIVOT
    phase.col("LOW").objects.link(obj)
    for mat in mats:
        data.materials.append(mat)
    for face in data.polygons:
        face.use_smooth = True
    return obj


def uv(obj, name, coordinates):
    layer = obj.data.uv_layers.new(name=name)
    for loop in obj.data.loops:
        layer.data[loop.index].uv = coordinates[loop.vertex_index]


def sheet(cage, materials):
    # Row 15..25 is the writing field of the approved blockout. Keep the other
    # end of the sheet out of the eye UVs, even where it folds behind this one.
    assert len(cage) == ROWS*COLS
    verts, faces, thickness = [], [], []
    field, left, right = [], [], []
    for index, (x,y,z) in enumerate(cage):
        i, j = divmod(index, COLS)
        u = j/(COLS-1)
        margin = abs(2*u-1)
        # Inferred: the lower spiral must have clearance for the heavier return.
        if i < 5:
            y += .010*(1-i/5)**2
            z += .005*(1-i/5)**2
        if i >= 40:
            x *= 1-.045*exp(-((i-45)/3)**2)
            z += .004*exp(-((i-45)/3)**2)
        # Retain the low crown and round shoulders. Small adjustments affect
        # the 5%, 35% and 85% silhouette samples on the levelled portrait.
        x *= 1-.031*exp(-((i-4)/.80)**2)-.022*exp(-((i-32)/2)**2)
        x *= 1+.023*exp(-((i-2.55)/.84)**2)
        z -= .00245*margin**2*exp(-((i-10)/5)**2)
        z += .0012*margin**2*exp(-((i-30)/4)**2)
        z += .0014*exp(-((i-10)/5)**2)
        y += .00085*sin(i*.61+u*4)*margin**5
        verts.append((x,y,z))
        # Two broad turned edges taper towards the tightest part of the small coil.
        roll = min(1., max(0., (49-i)/10))
        wall = (.63+.37*margin**4)*(.55+.45*roll)
        thickness.append(wall)
        field.append((u, 1-i/(ROWS-1)))
        for sign, coords in ((1,left),(-1,right)):
            coords.append((.5+(sign*x-.062)/.10, .5+((20-i)*.0128+.020)/.080))
        if i and j:
            faces.append((index-COLS-1,index-1,index,index-COLS))
    ob = part("Paper", verts, faces, materials)
    uv(ob,"Scroll",field)
    uv(ob,"Ink.L",left)
    uv(ob,"Ink.R",right)
    group = ob.vertex_groups.new(name="Rolled edge")
    for index, weight in enumerate(thickness):
        group.add([index],weight,'REPLACE')
    phase.subsurf(ob,1)
    wall = phase.solidify(ob,.012,offset=-.58)
    wall.vertex_group = group.name
    wall.material_offset = 1
    wall.material_offset_rim = 2
    phase.bevel(ob,.00145,segments=2,angle_limit=42)
    return ob


def corner(materials):
    # A short creased return, thicker at the attached end. Inferred mm.
    rows = [
        ((86,-49,95), (158,-34,99)),
        ((103,-69,85), (151,-52,88)),
        ((111,-74,80), (145,-64,73)),
        ((115,-83,64), (142,-72,56)),
        ((124,-82,57), (141,-74,49)),
        ((137,-76,43), (140,-75,42)),
    ]
    points, faces, coords = [], [], []
    for i, (a,b) in enumerate(rows):
        for j in range(5):
            u = j/4
            p = Vector(a).lerp(Vector(b),u)
            p.y -= 2.4*sin(u*3.14159)
            points.append((p.x*.001,p.y*.001,.115+p.z*.001))
            coords.append((u,1-i/5))
            if i and j:
                k = 5*i+j
                faces.append((k-6,k-1,k,k-5))
    ob = part("Fold",points,faces,materials)
    uv(ob,"Scroll",coords)
    phase.subsurf(ob, 2)
    wall = phase.solidify(ob,.0048,offset=-.65)
    wall.material_offset_rim = 1
    phase.bevel(ob,.0009,segments=2)
    return ob


def check_sheet(obj):
    bpy.context.view_layer.update()
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    points = [v.co.copy() for v in mesh.vertices]
    polys = [tuple(p.vertices) for p in mesh.polygons]
    tree = BVHTree.FromPolygons(points,polys)
    hits = [(a,b) for a,b in tree.overlap(tree) if a < b and set(polys[a]).isdisjoint(polys[b])]
    print("Disjoint paper face overlaps:",len(hits))
    if hits:
        print("First overlaps (mm)",[[tuple(round(c*1000,1) for c in points[polys[i][0]]) for i in pair]
                                     for pair in hits[:8]])


def build():
    first = not MASTER.exists()
    scene = phase.open_master(BASE if first else MASTER)
    if first:
        cage = [v.co.copy() for v in bpy.data.meshes["CH_AZhe_Paper_LOD0"].vertices]
        phase.clear_owned("phase:02_blockout")
    else:
        phase.clear_owned()
        with bpy.data.libraries.load(str(BASE)) as (source, target):
            target.meshes = ["CH_AZhe_Paper_LOD0"]
        raw = target.meshes[0]
        cage = [v.co.copy() for v in raw.vertices]
        bpy.data.meshes.remove(raw)
    ivory = material("Ivory",(.95,.745,.49))
    reverse = material("Reverse",(.024,.072,.084))
    edge = material("Edge",(.64,.396,.208))
    turn = material("Turn",(.84,.555,.30))
    if (ROOT / "paint/ivory.png").exists():
        pigment(ivory,"ivory",eyes=True)
        pigment(reverse,"indigo")
        pigment(turn,"crease")
        pigment(edge,"crease")
        for area in bpy.context.screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.shading.type = "MATERIAL"
    ob = sheet(cage,[ivory,reverse,edge])
    corner([turn,edge])
    check_sheet(ob)
    scene["azhe_revision"] = "03_forms"
    phase.save_master(MASTER)


if __name__ == "__main__":
    build()
