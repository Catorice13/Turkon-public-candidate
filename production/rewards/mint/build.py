"""Blender background build. Design units: obverse radius = 1; +Z faces the die."""
from math import cos, sin, pi, tau
from pathlib import Path

import bpy
import bmesh

ROOT = Path(__file__).resolve().parent
EXPORT = ROOT / "exports"
EXPORT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
all_parts = []

# Linear tints survive glTF as one corner colour attribute, not a decal.
INK = (.144, .035, .005)
GROOVE = (.38, .121, .013)
FIELD = (.63, .29, .041)
GOLD = (.98, .487, .061)
CREST = (1., .668, .183)
SHINE = (1., .82, .39)


class Die:
    def __init__(self, name, scale, small=False):
        self.name, self.scale = name, scale
        self.small = small
        self.verts, self.faces, self.colours = [], [], []
        self.side, self.factor, self.z = 1, 1., 0.

    def loop(self, pts, z):
        start = len(self.verts)
        for x, y in pts:
            self.verts.append((x*self.scale, y*self.scale, z*self.scale))
        return list(range(start, len(self.verts)))

    def face(self, ids, colour):
        self.faces.append(ids)
        self.colours.append(colour)

    def skin(self, a, b, colour):
        for i in range(len(a)):
            self.face([a[i-1], a[i], b[i], b[i-1]], colour)

    def relief(self, path, height=.056, colour=CREST, hole=None):
        # Quadratic brush outlines; mirror across X on the reverse, never flip the text.
        pts = []
        for cmd in path:
            if len(cmd) == 2:
                pts.append(cmd)
                continue
            x, y = pts[-1]
            a, b, u, v = cmd
            steps = 2 if self.small else 5
            for j in range(1, steps+1):
                t = j/steps
                pts.append(((1-t)**2*x+2*t*(1-t)*a+t*t*u, (1-t)**2*y+2*t*(1-t)*b+t*t*v))
        def pair(outline):
            xy = [(x*self.factor*self.side, y*self.factor) for x, y in outline]
            low = self.loop(xy, self.side*(self.z - .003))
            high = self.loop(xy, self.side*(self.z + height*self.factor))
            self.skin(low, high, GROOVE)
            return low, high
        base, cap = pair(pts)
        if hole:
            a, b = pair(hole)
            self.skin(base, a, INK)
            self.skin(cap, b, colour)
        else:
            self.face(base, INK)
            self.face(cap, colour)

    def finish(self):
        mesh = bpy.data.meshes.new(self.name)
        z_mid = (max(v[2] for v in self.verts) + min(v[2] for v in self.verts))*.5
        mesh.from_pydata([(x,y,z-z_mid) for x,y,z in self.verts], [], self.faces)
        mesh.update()
        paint = mesh.color_attributes.new(name="Gilt", type="FLOAT_COLOR", domain="CORNER")
        for f, tint in zip(mesh.polygons, self.colours):
            for i in f.loop_indices:
                paint.data[i].color = (*tint, 1.)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        # Bevel only the die's upper edges. The rim and the bar already have turned profiles.
        cutting = [e for e in bm.edges if any(f.normal.z > .999 and
                   f.calc_center_median().z > (self.z+.012)*self.scale - z_mid for f in e.link_faces)
                   and e.calc_face_angle(0) > 1.4]
        if self.name == "Coin":
            cutting = [e for e in bm.edges if e.calc_face_angle(0) > 1.4 and
                       all(.087 < abs(v.co.z)/self.scale < .113 for v in e.verts)
                       and all(v.co.xy.length < .82*self.scale for v in e.verts)]
        if cutting and not self.small:
            bmesh.ops.bevel(bm, geom=cutting, offset=.006*self.scale, segments=1,
                            affect='EDGES', clamp_overlap=True, loop_slide=False)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bad = sum(not e.is_manifold for e in bm.edges)
        tiny = sum(f.calc_area() < 1.e-12 for f in bm.faces)
        print(f"{self.name}: triangles={len(bm.faces)} nonmanifold={bad} zero={tiny}", flush=True)
        assert not bad and not tiny
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        all_parts.append(obj)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.export_scene.gltf(filepath=str(EXPORT / (self.name+".glb")), export_format="GLB",
                                  use_selection=True, export_animations=False,
                                  export_vertex_color="ACTIVE", export_materials="NONE")
        obj.select_set(False)


def oval(cx, cy, rx, ry, count=24):
    return [(cx+rx*cos(i*tau/count), cy+ry*sin(i*tau/count)) for i in range(count)]


def stamp(d):
    # 金: two sweeping eaves, a central word, a pair of rice grains and a broad foot.
    d.relief([(-.695,.202),(-.29,.395,-.036,.743),(.052,.697),(.048,.666),
              (.279,.401,.706,.267),(.576,.178),(.29,.282,.003,.564),
              (-.32,.273,-.695,.179)])
    d.relief([(-.225,.25),(-.204,.318),(.102,.318),(.139,.342),(.215,.283),
              (.192,.25),(.049,.25),(.044,-.019),(.125,.045),(.096,.056),
              (.096,.076),(.222,.076),(.222,.055),(.183,.041),(.124,-.009),
              (.21,-.119),(.226,-.132),(.226,-.15),(.126,-.15),(.062,-.052),
              (.044,-.066),(.053,-.482),(.376,-.482),(.451,-.433),(.54,-.514),
              (.492,-.56),(-.509,-.56),(-.554,-.476),(-.047,-.482),
              (-.037,.142),(-.08,.17),(-.08,.186),(-.04,.193),(-.045,.259)], .063)
    for s in [-1, 1]:
        d.relief([(s*.43,-.211),(s*.266,-.224,s*.203,-.372),
                  (s*.202,-.459,s*.296,-.39),(s*.416,-.277)], .05)
    # Hand-lettered Turkon. The tall k links the centre strokes of the seal.
    d.relief([(-.74,.151),(-.472,.151),(-.466,.095),(-.488,.095),
              (-.506,.113,-.591,.109),(-.591,-.09),(-.586,-.126,-.537,-.131),
              (-.537,-.151),(-.737,-.151),(-.737,-.131),(-.684,-.124,-.682,-.09),
              (-.682,.109),(-.715,.114,-.73,.033),(-.751,.033)])
    d.relief([(-.516,.064),(-.403,.078),(-.403,-.065),(-.402,-.14,-.341,-.086),
              (-.341,.018),(-.373,.043),(-.373,.062),(-.265,.078),(-.265,-.102),
              (-.237,-.12),(-.237,-.14),(-.339,-.158),(-.34,-.12),
              (-.46,-.211,-.478,-.086),(-.478,.018),(-.516,.045)])
    d.relief([(-.218,.064),(-.132,.078),(-.132,.031),(-.088,.119,-.058,.064),
              (-.058,.003,-.088,.002),(-.12,.032,-.122,-.004),(-.122,-.11),
              (-.077,-.13),(-.077,-.15),(-.22,-.15),(-.22,-.13),
              (-.192,-.11),(-.192,.018),(-.218,.043)])
    n = 10 if d.small else 24
    d.relief(oval(.353,-.04,.121,.121,n), hole=oval(.353,-.04,.04,.09,n))
    d.relief([(.48,.059),(.582,.077),(.582,.042),(.705,.139,.724,.006),
              (.724,-.108),(.752,-.131),(.752,-.15),(.623,-.15),
              (.623,-.131),(.644,-.11),(.644,-.003),(.64,.055,.585,.006),
              (.585,-.109),(.605,-.131),(.605,-.15),(.482,-.15),
              (.482,-.131),(.507,-.109),(.507,.016),(.48,.04)])
    d.relief([(-.096,-.663),(0,-.616),(.096,-.663),(0,-.71)], .038, GOLD)


def coin(small=False):
    d = Die("CoinPlay" if small else "Coin", .183, small)
    ring = None
    front = [(.997,.072,FIELD),(.989,.093,GOLD),(.957,.121,SHINE),(.903,.121,GOLD),
             (.874,.094,FIELD),(.867,.065,GROOVE),(.848,.065,INK),(.84,.077,GOLD),
             (.822,.077,CREST),(.812,.051,GROOVE),(.785,.051,INK)]
    if small:
        front = [(1.00945,.072,FIELD),(.958,.13,SHINE),(.884,.13,GOLD),(.811,.051,GROOVE)]
    profile = [(r,-z,k) for r,z,k in reversed(front)] + ([] if small else [(1,0,GOLD)]) + front
    for r,z,k in profile:
        new = d.loop(oval(0,0,r,r,64 if small else 96), z)
        if ring:
            d.skin(ring, new, k)
        else:
            d.face(new, FIELD)
        ring = new
    d.face(ring, FIELD)
    for i in range(0 if small else 48):
        a = tau*i/48
        xy = [(r*cos(a+b),r*sin(a+b)) for r,b in [(.992,-.046),(1.01,-.033),(1.01,.033),(.992,.046)]]
        lo, hi = d.loop(xy, -.065), d.loop(xy, .065)
        d.face(lo, FIELD)
        d.skin(lo, hi, GOLD)
        d.face(hi, CREST)
    for side in [1, -1]:
        d.side = side
        d.z = .051
        stamp(d)
        d.z = .121
        for i in range(0 if small else 40):
            a = tau*i/40
            length = .042 if i%5 == 0 else .016
            d.relief([(r*cos(a+b),r*sin(a+b)) for r,b in [(.91,0),(.93,length),(.951,0),(.93,-length)]],
                     .009, SHINE)
    d.z = .051
    d.finish()


def bar(small=False):
    d = Die("IngotPlay" if small else "Ingot", .172, small)
    previous = None
    for w,h,z,k in [(1.805,.86,-.40,FIELD),(1.88,.935,-.34,GOLD),(1.89,.94,-.285,CREST),
                    (1.699,.811,.317,FIELD),(1.663,.775,.37,SHINE),(1.61,.722,.40,CREST),
                    (1.515,.627,.40,GOLD),(1.493,.605,.382,GROOVE),(1.462,.574,.382,FIELD),
                    (1.436,.548,.398,CREST)]:
        pts = []
        for i,(x,y) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for j in range(0,7,3 if small else 1):
                a = (i + j/6)*pi/2
                pts.append((x*(w-.14)+.14*cos(a),y*(h-.14)+.14*sin(a)))
        ring = d.loop(pts,z)
        if previous:
            d.skin(previous, ring, k)
        else:
            d.face(ring,GOLD)
        previous = ring
    d.face(previous, FIELD)
    d.z = .398
    d.factor = .688
    stamp(d)
    d.factor = 1
    for s in [-1,1]:
        d.relief([(s*.98,-.43),(s*1.015,-.18,s*.993,.155),(s*.978,.152),
                  (s*.985,-.125,s*.95,-.42)], .032, GOLD)
        for j in range(3):
            y = -.31+j*.17
            for direction in [-1,1]:
                x0 = s*(.98+direction*.038)
                dx = s*direction
                d.relief([(x0,y),(x0+.158*dx,y+.01,x0+.23*dx,y+.166),
                          (x0+.064*dx,y+.147,x0,y+.035)], .038)
        d.relief([(s*.99,.13),(s*1.08,.28,s*.99,.447),(s*.889,.28,s*.99,.153)], .04)
    d.finish()


coin()
bar()
coin(True)
bar(True)
all_parts[1].location.x = .64
all_parts[2].location.y = -.55
all_parts[3].location.xy = .64, -.55
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"Mint.blend"))
