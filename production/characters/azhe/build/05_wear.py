"""A-Zhe R4. Refine the R3 patterns on a separate, repeatable fitting master."""
from pathlib import Path
from math import cos, sin, pi, tau
from random import Random
import importlib
import sys

import bpy
import bmesh
from mathutils import Vector as V

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT/"build"))
market = importlib.import_module("04_market")
folds = importlib.import_module("05_folds")
phase = market.phase
phase.OWNER_TAG = "phase:05_wear"
OUT = ROOT/"CH_AZhe_market_worn.blend"


def pattern(name):
    """Preserve the untouched local R3 pattern, including its exact vertex order."""
    ob = bpy.data.objects["CH_AZhe_"+name+"_LOD0"]
    base = "Pattern."+name
    if base not in bpy.data.meshes:
        ob.data.name = base
        ob.data.use_fake_user = True
    else:
        prior = ob.data
        ob.data = bpy.data.meshes[base]
        if not prior.users:
            bpy.data.meshes.remove(prior)
    return ob


def apply_pattern(ob, points, faces, slots, coords, wrap=False):
    me = bpy.data.meshes.new(ob.name)
    me.from_pydata(points,[],faces)
    for mat in ob.data.materials:
        me.materials.append(mat)
    for poly,index in zip(me.polygons,slots):
        poly.material_index = index
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    ob.data = me
    phase.shade_smooth(ob, 1.65 if wrap else .37)
    uv = me.uv_layers.new(name="Wear")
    for poly in me.polygons:
        seam = wrap and max(coords[i][0] for i in poly.vertices)-min(coords[i][0] for i in poly.vertices)>.5
        for li,vi in zip(poly.loop_indices,poly.vertices):
            u,v = coords[vi]
            uv.data[li].uv = (u+int(seam and u<.5),v)


def garment(name):
    ob = pattern(name)
    skirt = name=="IndigoRobe"
    raised = name=="OarSleeve"
    n,count = (80,17) if skirt else (40,12)
    # Row IDs correspond to the R3 hems, cuff turnbacks and underarm seams.
    base = [v.co.copy() for v in ob.data.vertices]
    assert len(base)==n*count+(128 if raised else 0)
    rows = [base[i*n:(i+1)*n] for i in range(count)]
    heights = ([-.045,-.024,0,.016,.115,.457,.779,.917,.983,1.025,1.115,
                1.149,1.244,1.4,1.46,1.50,1.51] if skirt else
               [1,.83,.665,.5,.30,.035,0,-.018,-.034,-.055,-.1,-.18])
    divisions = ([1,1,1,1,3,4,3,2,1,1,1,1,1,1,1,1] if skirt else
                 [1,2,3,4,6,1,1,1,1,1,1])
    points,faces,slots,coords = [],[],[],[]
    for i,steps in enumerate(divisions+[1]):
        for k in range(steps):
            t = k/steps
            after = min(i+1,count-1)
            h = heights[i]*(1-t)+heights[after]*t
            for j,p in enumerate(rows[i]):
                a = (j*tau/n+pi)%tau-pi
                q = p.lerp(rows[after][j],t)
                if skirt:
                    f = folds.robe(a,max(h,0))*min(1,max(0,(1.029-h)*23))
                    q += V((sin(a)*f,-cos(a)*f,
                            (3.3*sin(17*a)+1.9*cos(25*a))*folds.bell(h/.13)))*.001
                    v = (.05+h)/1.57
                else:
                    f = folds.sleeve(a,max(h,0),raised)*min(1,max(0,(.96-h)*6))
                    rim = folds.bell(h/.105)*(5*sin(4*a+.4)+2.4*cos(7*a))
                    q += V((sin(a)*f,-rim,-cos(a)*f) if raised else
                           (sin(a)*f,-cos(a)*f,rim-.31*sin(a)*f))*.001
                    if raised:
                        # Tuck only the hidden sleeve head under the shoulder cape.
                        tuck = min(1,max(0,(h-.42)*3.6))*min(1,max(0,(q.z-.605)*8))
                        q.x += .047*tuck
                        q.z -= .055*tuck
                        q.y -= .029*tuck
                        q.z -= .011*min(1,max(0,(q.z-.75)*20))
                    v = (.19+h)/1.20
                coords.append((.5+a/tau,v))
                points.append(q)
                if after!=i:
                    b = len(points)-1
                    c = b+1 if j+1<n else b-n+1
                    faces.append([b,c,c+n,b+n])
                    slots.append(ob.data.polygons[i*n+j].material_index)
    # Preserve the R3 wrist and the two hidden cap faces.
    offset = len(points)-n*count
    points.extend(base[n*count:])
    coords.extend([(.02,.95)]*(len(base)-n*count))
    for face in list(ob.data.polygons)[(count-1)*n:]:
        faces.append([i if i<n else i+offset for i in face.vertices])
        slots.append(face.material_index)
    apply_pattern(ob,points,faces,slots,coords,True)


def mantle():
    rng = Random(531)
    for name in ("LongRushes","RainMantle","ShoulderStraw"):
        ob = pattern(name)
        verts = [v.co.copy() for v in ob.data.vertices]
        coords = []
        assert len(verts)%24==0
        for start in range(0,len(verts),24):
            strip = verts[start:start+24]
            # Preserve the roots. Crease each blade around its own midrib,
            # with only a few lifting off the next layer.
            axis = (strip[17]-strip[1]).normalized()
            across = (strip[15]-strip[12]).normalized()
            normal = across.cross(axis).normalized()
            if normal.dot(strip[14]-V((0,0,.60)))<0:
                normal.negate()
            bow = rng.uniform(-.004,.008)
            curl = rng.uniform(-.008,.015)
            drift = rng.uniform(-.011,.011)
            flutter = rng.uniform(-.008,.008)
            lane = rng.randrange(12)
            direction = rng.choice([-1,1])
            for i,t in enumerate((0,.28,.62,.86,.94,1.)):
                for j,w in enumerate((-.5,-.125,.075,.5)):
                    p = strip[4*i+j]
                    end = max(0,(t-.69)/.31)
                    p += normal*(bow*sin(pi*t)+end*end*(curl+w*flutter))
                    p += across*(drift*t*t-.38*w*end*(strip[11]-strip[8]).length)
                    p += axis*(.007*direction*w*end)
                    if i==5:
                        stem = (strip[16+j]-strip[8+j]).normalized()
                        length = (p-strip[16+j]).dot(stem)
                        p += stem*max(0,.004-length)
                    coords.append(((lane+.50+.88*w)/12,.98-.96*t))
        apply_pattern(ob,verts,[p.vertices[:] for p in ob.data.polygons],
                      [p.material_index for p in ob.data.polygons],coords)


def sash():
    ob = pattern("KnottedSash")
    me = ob.data
    points = [v.co.copy() for v in me.vertices]
    coords = [(.02,.95)]*len(points)
    for i in range(4*48*6):
        band,row = divmod(i//48,6)
        a = i%48*tau/48
        p = points[i]
        p.z += .003*sin(11*a+band+.22*row)+.0014*cos(19*a+2*band)
        p.y += .002*cos(9*a+band)*sin(pi*row/5)
        coords[i] = ((.5+a/tau)%1,(band+.08+row*.166)/5)
    start = 4*48*6
    for lane,n in enumerate((4,5,4)):
        for k in range(n):
            t = k/(n-1)
            for j,width in enumerate((-1,-.92,0,.92,1,.92,-.92)):
                p = points[start+7*k+j]
                p.y += (.012*sin(5*t+lane*.25)*width-.004*sin(7*t))*t
                p.x += .008*sin(4*t)*t
                coords[start+7*k+j] = (.04+.29*lane+.13*(1+width),.99-.18*t)
        start += 7*n
    apply_pattern(ob,points,[p.vertices[:] for p in me.polygons],
                  [p.material_index for p in me.polygons],coords,True)


def dress(name,plate):
    ob = bpy.data.objects["CH_AZhe_"+name+"_LOD0"]
    img = bpy.data.images.load(str(ROOT/"paint"/f"market_{plate}.png"),check_existing=True)
    img.filepath = bpy.path.relpath(img.filepath)
    img.reload()
    for idx,src in enumerate(ob.data.materials):
        if src.name=="Ferry.ink" or name=="OarSleeve" and src.name!="Ferry.blue" and src.name!="Ferry.welt":
            continue
        key = f"{src.name}.{plate}"
        mat = bpy.data.materials.get(key)
        if not mat:
            mat = src.copy()
            mat.name = key
            nodes,links = mat.node_tree.nodes,mat.node_tree.links
            bsdf = next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
            uv = nodes.new("ShaderNodeUVMap")
            uv.uv_map = "Wear"
            uv.location = (-1090,620)
            tex = nodes.new("ShaderNodeTexImage")
            tex.location = (-885,620)
            tex.image = img
            tex.extension = 'EXTEND'
            wash = nodes.new("ShaderNodeMixRGB")
            wash.location = (-182,520)
            links.new(uv.outputs[0],tex.inputs[0])
            links.new(tex.outputs["Alpha"],wash.inputs[0])
            links.new(bsdf.inputs["Base Color"].links[0].from_socket,wash.inputs[1])
            links.new(tex.outputs["Color"],wash.inputs[2])
            links.new(wash.outputs[0],bsdf.inputs["Base Color"])
            lift = nodes.new("ShaderNodeMapRange")
            lift.location = (-445,680)
            lift.inputs["To Min"].default_value = .91
            lift.inputs["To Max"].default_value = .74
            links.new(tex.outputs["Alpha"],lift.inputs[0])
            links.new(lift.outputs[0],bsdf.inputs["Roughness"])
            nodes.active = tex
        else:
            next(n for n in mat.node_tree.nodes if n.type=="TEX_IMAGE").image = img
        ob.data.materials[idx] = mat


def build():
    scene = phase.open_master(OUT if OUT.exists() else ROOT/"CH_AZhe_market.blend")
    phase.clear_owned()
    for name in ("IndigoRobe","BellSleeve","OarSleeve"):
        garment(name)
    mantle()
    sash()
    if "--pigment" in sys.argv:
        for name,plate in (("IndigoRobe","indigo"),("BellSleeve","bell"),("OarSleeve","oar"),
                           ("KnottedSash","sash"),("LongRushes","sedge"),("RainMantle","sedge"),
                           ("ShoulderStraw","sedge")):
            dress(name,plate)
    scene["azhe_revision"] = "05_wear"
    bpy.context.view_layer.update()
    phase.save_master(OUT)


if __name__=="__main__":
    build()
