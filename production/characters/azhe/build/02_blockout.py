"""A portrait: horizontal rolled paper, folded corner and two independent ink eyes."""
import argparse
from math import cos, pi, sin
from pathlib import Path
import sys

import bpy


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[3] / ".agents/skills/blender-image-to-3d/assets"))
sys.dont_write_bytecode = True
import build_template as phase


# Inferred mm in a local face frame. All parts pivot at the neck, not their centres.
PIVOT = 0.89
CENTER = 115


def paint(name, rgb, roughness=.84):
    col = (*rgb, 1)
    mat = phase.material("AZ_" + name, col, roughness)
    mat.diffuse_color = col
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Specular IOR Level'].default_value = .09
    return mat


def mesh(part, vertices, faces, materials):
    name = f"CH_AZhe_{part}_LOD0"
    data = bpy.data.meshes.new(name)
    data.from_pydata([(x*.001, y*.001, (z+CENTER)*.001) for x,y,z in vertices], [], faces)
    data.update()
    obj = phase.own(bpy.data.objects.new(name, data))
    phase.col("LOW").objects.link(obj)
    obj.location.z = PIVOT
    for m in materials:
        data.materials.append(m)
    for face in data.polygons:
        face.use_smooth = True
    return obj


def cubic(a, b, c, d, t):
    s = 1-t
    return tuple(s**3*i + 3*s*s*t*j + 3*s*t*t*k + t**3*l for i,j,k,l in zip(a,b,c,d))


def surface(x, z):
    return -111 + .00166*x*x + .00235*z*z


def page(outer, inner, edge):
    # Each station is (half span, depth, height at the end, crown at the centre).
    # Follow the *same* sheet from the tucked upper lip, over the brow, into the lower spiral.
    spine = [(136,-60,-69,-4)]

    def bend(a, b, c, steps=5):
        start = spine[-1]
        spine.extend(cubic(start, a, b, c, i/steps) for i in range(1, steps+1))

    bend((148,-48,10,3), (197,98,5,0), (198,98,67,5))
    bend((198,98,93,11), (190,76,94,19), (179,32,94,19))
    bend((149,-39,94,19), (135,-62,78,12), (133,-73,58,7))
    for k in range(1, 11):
        z = 58 - 116*k/10
        w = 128 + .07*z + .0003*z*z
        spine.append((w, surface(w,z), z, z*7/58))
    bend((125,-75,-87,-10), (149,-41,-97,-16), (178,37,-97,-16))
    bend((201,83,-97,-16), (207,92,-87,-10), (207,92,-51,-3))
    bend((207,92,-10,2), (197,91,-2,3), (182,65,-4,2))
    bend((160,24,-6,3), (146,-4,-62,-4), (167,34,-74,-5))
    bend((178,61,-83,-5), (195,80,-52,-4), (180,58,-37,-2))
    bend((172,46,-29,-2), (165,33,-45,-2), (169,44,-56,-3))

    vertices, faces = [], []
    n = 18
    for i, (w, y, z, crown) in enumerate(spine):
        for j in range(n+1):
            u = j*2/n-1
            bulge = 1-u*u
            front = max(0, min(1, (-y-26)/45))
            arch = .52 if z > 0 else .37
            lift = z + crown*bulge - arch*crown*u*u*max(0,(abs(z)-58)/38)
            depth = y + front*(surface(w*u, lift)-surface(w,z))
            # A slight return along the opening catches the edge without a painted outline.
            if j in (1,n-1):
                depth += 1.5*front
                lift -= 1.2*z/94
            vertices.append((u*w,depth,lift))
            if i and j:
                p = i*(n+1)+j
                faces.append((p-n-2, p-1, p, p-n-1))
    ob = mesh("Paper", vertices, faces, [outer, inner, edge])
    phase.subsurf(ob, 1)
    wall = phase.solidify(ob, .0048, offset=0)
    wall.material_offset = 1
    wall.material_offset_rim = 2
    phase.bevel(ob, width=.00095, segments=1, angle_limit=42)


def fold(mat, edge):
    # Single lifted corner. The side facing the viewer is the warm backing of the fold.
    rows = [
        ((85,-49,95), (160,-42,102)),
        ((104,-77,84), (153,-56,88)),
        ((112,-84,78), (145,-70,72)),
        ((115,-87,62), (142,-78,55)),
        ((124,-88,56), (141,-80,47)),
        ((137,-82,42), (140,-81,41)),
    ]
    verts = [p for row in rows for p in row]
    ob = mesh("Fold", verts, [(i,i+2,i+3,i+1) for i in range(0,len(verts)-2,2)], [mat,edge])
    phase.subsurf(ob, 1)
    wall = phase.solidify(ob,.0025)
    wall.material_offset_rim = 1
    phase.bevel(ob,.0006,segments=2)


def eye(sign, mats):
    # In this 2D frame x runs from the inner canthus outwards, z runs upwards.
    verts, faces, zones = [], [], []

    def vertex(p, depth):
        x = sign*(56+p[0]*.97)
        z = p[1]-19
        verts.append((x, surface(x,z)-2.7-depth*.17, z))
        return len(verts)-1

    def patch(points, mat):
        faces.append(points if sign == 1 else points[::-1])
        zones.append(mat)

    def oval(x, z, rx, rz, depth, mat):
        hub = vertex((x,z),depth)
        rings, count = (1,16) if rx < 2 else (4,32)
        for k in range(1,rings+1):
            for j in range(count):
                a = j*2*pi/count
                p = vertex((x + rx*cos(a)*k/rings, z + rz*sin(a)*k/rings),depth)
                q = p+1 if j < count-1 else p-count+1
                patch((hub,p,q) if k == 1 else (p-count,p,q,q-count),mat)

    def brush(top, bottom, depth, mat):
        for i in range(25):
            t = i/24
            p = vertex(cubic(*bottom,t),depth)
            vertex(cubic(*top,t),depth)
            if i:
                patch((p-2,p,p+1,p-1),mat)

    # Broad ink, a small amber pool below the pupil and a pinprick of reserved paper.
    oval(-1,-2,15.2,18.8,3.0,1)
    oval(-1,-3,13.8,16.4,3.8,2)
    oval(-1,-1,14.5,14.6,4.5,0)
    brush([(-10,-14),(-6,-12),(1,-17),(8,-12)],
          [(-10,-15),(-3,-21),(3,-19),(8,-14)],5.1,3)
    brush([(-21,-13),(-13,45),(17,23),(40,-12)],
          [(-20,-14),(-12,22),(11,3),(39,-13)],5.8,0)
    brush([(6,9),(23,12),(29,-8),(48,-12)],
          [(7,5),(18,0),(25,-13),(47,-13)],6.3,1)
    brush([(-12,20),(-3,32),(10,22),(21,13)],
          [(-11,20),(-1,27),(8,22),(20,13)],6.7,1)
    brush([(3,13),(18,15),(29,-9),(43,-14)],
          [(4,7),(19,4),(29,-12),(42,-15)],7,0)
    brush([(10,15),(19,16),(24,5),(36,3)],
          [(11,14),(18,12),(26,4),(35,3)],7.1,1)
    brush([(15,4),(25,3),(31,-11),(40,-17)],
          [(16,3),(24,-2),(31,-14),(39,-17)],7.3,1)
    oval(-4,-2,1.7,1.6,7.6,4)
    oval(-6,7,.82,.82,7.8,3)
    ob = mesh("EyeL" if sign > 0 else "EyeR",verts,faces,mats)
    ob.visible_shadow = False
    for poly, index in zip(ob.data.polygons, zones):
        poly.material_index = index


def build(scene):
    paper = paint("Ivory",(.95,.745,.49))
    rim = paint("Edge",(.56,.365,.215))
    page(paper, paint("Reverse",(.024,.072,.084)), rim)
    fold(paint("Turn",(.84,.555,.30)),rim)
    inks = [paint("Ink",(.012,.007,.006),.69), paint("Dry",(.055,.030,.018)),
            paint("Amber",(.45,.205,.058)), paint("Ochre",(.74,.39,.11)), paper]
    for sign in (-1,1):
        eye(sign,inks)
    scene.camera.data.type = "ORTHO"
    scene.camera.data.ortho_scale = 5.47*16/9
    ref = bpy.data.objects['REF_img_extra_0']
    ref.empty_display_size = .23*505/287
    ref.location = (.65,.1,.88)
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view = area.spaces.active
            view.shading.color_type = 'MATERIAL'
            view.overlay.show_overlays = False
            view.region_3d.view_location = (0,0,1)
            view.region_3d.view_distance = .80
            view.region_3d.view_rotation = scene.camera.rotation_quaternion
            view.region_3d.view_perspective = 'ORTHO'


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--master", default=str(ROOT / "CH_AZhe_master.blend"))
    path = parser.parse_args(phase.argv_after_dashes()).master
    sc = phase.open_master(path)
    phase.clear_owned()
    build(sc)
    phase.save_master(path)
