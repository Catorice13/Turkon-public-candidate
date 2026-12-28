"""A-Zhe, market fitting. Pattern dimensions in mm; Blender scene in metres."""
from math import cos, sin, pi, tau, radians
from pathlib import Path
from random import Random
import sys

import bpy
import bmesh
from mathutils import Vector as V, Euler

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT.parents[3]/".agents/skills/blender-image-to-3d/assets"))
import build_template as phase

phase.OWNER_TAG = "phase:04_market"
PIVOT = V((0, 0, 890))
TILT = Euler(tuple(map(radians, (-5, -10, 1))))
PALETTE = {
    "ink":"232531", "blue":"354154", "blue2":"404d5f", "welt":"566272",
    "ash":"292e38", "hemp":"a99479", "flax":"c7b092",
    "shade":"79634d", "ivory":"f1dabc", "neck":"ad8767",
    "bark":"4a372e", "hide":"483e39", "teak":"925f3e", "oak":"b17d51",
    "vine":"916442", "reed":"bc9261", "straw":"d3a76f", "sun":"e3bc84",
    "sedge":"666e63", "moss":"575f54", "grass":"82816c", "rain":"4d5857",
    "leaf":"777c6b", "rush":"928267", "lichen":"b6ac8e"
}
MATS = {}


def pigments():
    for key, h in PALETTE.items():
        color = tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1,)
        m = phase.material("Ferry."+key, color, .84)
        m.diffuse_color = color
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Specular IOR Level"].default_value = .10
        nodes,links = m.node_tree.nodes,m.node_tree.links
        for node in list(nodes):
            if node.name.startswith("Fibre."):
                nodes.remove(node)

        def make(kind,x,y):
            node = nodes.new("ShaderNode"+kind)
            node.name = "Fibre."+kind
            node.location = (x,y)
            return node

        coord = make("TexCoord",-1090,220)
        scale = make("VectorMath",-875,220)
        scale.operation = 'MULTIPLY'
        wood = key in ("teak","oak","bark")
        scale.inputs[1].default_value = (8,8,.6) if wood else (1,1,.73)
        links.new(coord.outputs["Object"],scale.inputs[0])
        fleck = make("TexNoise",-665,220)
        fleck.inputs["Scale"].default_value = 39 if wood else 31
        fleck.inputs["Detail"].default_value = 5
        fleck.inputs["Roughness"].default_value = .65
        links.new(scale.outputs[0],fleck.inputs[0])
        ramp = make("ValToRGB",-440,280)
        values = (.69,1.24) if key in ("blue","blue2","welt","ivory","teak") else (.52,1.31)
        for e,v,pos in zip(ramp.color_ramp.elements,values,(.27,.73)):
            e.position = pos
            e.color = tuple(x*v for x in color[:3])+(1,)
        links.new(fleck.outputs[0],ramp.inputs[0])
        links.new(ramp.outputs[0],bsdf.inputs["Base Color"])
        nap = make("TexNoise",-665,-180)
        nap.inputs["Scale"].default_value = 480
        nap.inputs["Detail"].default_value = 2
        links.new(scale.outputs[0],nap.inputs[0])
        bump = make("Bump",-382,-178)
        bump.inputs["Strength"].default_value = .16
        bump.inputs["Distance"].default_value = .00065
        links.new(nap.outputs[0],bump.inputs["Height"])
        links.new(bump.outputs[0],bsdf.inputs["Normal"])
        MATS[key] = m


def around(n):
    return [i*tau/n for i in range(n)]


class Part:
    """Batch connected pattern pieces by garment, preserving material boundaries."""
    def __init__(self):
        self.vertices, self.faces, self.colors = [], [], []

    def add(self, indices, color):
        self.faces.append(indices)
        self.colors.append(color)

    def loft(self, rings, color, cap=True, close=True, loop=False):
        n = len(rings[0])
        a = len(self.vertices)
        for ring in rings:
            assert len(ring) == n
            self.vertices.extend([V(p)*.001 for p in ring])
        for i in range(len(rings)-int(not loop)):
            b, c = a+i*n, a+((i+1)%len(rings))*n
            for j in range(n-int(not close)):
                k = (j+1)%n
                self.add((b+j,b+k,c+k,c+j), color(i,j) if callable(color) else color)
        if cap and not loop:
            z = a+(len(rings)-1)*n
            self.add(tuple(reversed(range(a,a+n))),color(0,0) if callable(color) else color)
            self.add(tuple(range(z,z+n)),color(len(rings)-2,0) if callable(color) else color)

    def cord(self, points, radii, color, n=8, loop=False):
        axis = None
        rings = []
        for i,p in enumerate(points):
            t = (V(points[(i+1)%len(points) if loop else min(i+1,len(points)-1)]) -
                 V(points[i-1 if i or loop else 0])).normalized()
            if axis is None:
                axis = t.orthogonal().normalized()
            side = t.cross(axis).normalized()
            axis = side.cross(t)
            r = radii[i] if isinstance(radii,(list,tuple)) else radii
            rings.append([V(p)+r*(axis*cos(a)+side*sin(a)) for a in around(n)])
        self.loft(rings,color,loop=loop)

    def mesh(self, name, group="Garments", smooth=48, sub=0):
        name = "CH_AZhe_"+name+"_LOD0"
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.vertices, [], self.faces)
        slots = list(dict.fromkeys(self.colors))
        for key in slots:
            me.materials.append(MATS[key])
        for face,c in zip(me.polygons,self.colors):
            face.material_index = slots.index(c)
        bm = bmesh.new()
        bm.from_mesh(me)
        if name == "CH_AZhe_CapeLining_LOD0":
            bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0001)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(me)
        bm.free()
        ob = phase.own(bpy.data.objects.new(name,me))
        phase.col(group).objects.link(ob)
        if smooth:
            phase.shade_smooth(ob,radians(smooth))
        if sub:
            phase.subsurf(ob,sub)
        return ob


def ellipse(x,y,z,w,d,n=24,angle=0):
    return [(x+w*sin(a)*cos(angle)+d*cos(a)*sin(angle),
             y+w*sin(a)*sin(angle)-d*cos(a)*cos(angle),z) for a in around(n)]


def foundation():
    p = Part()
    for s in [-1,1]:
        def shoe(z,w,d,y):
            return ellipse(99*s,y,z,.95*w,d,20,.36*s)
        p.loft([shoe(*q) for q in [(0,58,91,-11),(3,62,95,-11),(12,62,95,-11),
                                     (16,58,91,-11),(17,57,90,-11)]],"hemp")
        p.loft([shoe(*q) for q in [(13,58,91,-11),(19,60,92,-11),(38,58,90,-12),
                                    (49,52,79,-9),(53,46,56,4),(67,38,44,10),
                                    (89,38,44,10),(136,36,44,10)]],"hide")
        for z in [73,84]:
            p.cord(shoe(z,39,45,10),3,"bark",6,True)
        p.cord(shoe(18,60,93,-11),2.2,"bark",6,True)
        for z,y in [(43,-48),(50,-34)]:
            p.cord([(100*s+dx-y*.28*s,y+.25*s*dx,z+14*cos(dx/34))
                    for dx in (-48,-35,-18,0,18,35,48)],3.5,"shade",6)
        def leg(z,w,d):
            inset = max(0,min(1,(z-120)/40))
            return [(s*(87-inset*13)+(w-9*inset)*sin(a)+5*sin(7*a),
                     -(d-13*inset)*cos(a)+5*cos(8*a),z+4*cos(5*a+s)) for a in around(32)]
        p.loft([leg(*q) for q in [(93,75,89),(98,87,99),(112,86,99),(128,90,100),
                                   (165,85,95),(236,81,83)]],lambda i,j:"ink" if i==0 else "ash")
    p.mesh("ShoesAndCulottes")


def robe():
    p = Part()
    def drape(z,w,d,amp,phase):
        row = []
        for a in around(80):
            b = a+phase+.04*sin(4*a)
            fold = amp*(.65*sin(9*b)+.4*sin(13*b+.9)+.27*cos(19*b)+.17*cos(22*b+z*.025))
            hem = max(0,(410-z)/250)
            row.append(((w+fold)*sin(a)+hem*9,(d+fold)*-cos(a)+hem*9,
                        z+hem*(8*sin(3*a)+4*cos(7*a)+5*sin(a))))
        return row
    rows = [drape(*q) for q in [
        (166,181,136,9,.08),(155,186,142,10,.08),(155,191,153,11,.08),
        (163,191,153,11,.08),(209,185,149,12,.074),(370,159,132,12,.04),
        (522,135,114,11,-.03),(586,122,104,14,-.07),(617,132,105,12,-.035),
        (637,117,96,4,.015),(681,117,96,3,.04),(697,131,106,7,.06),
        (742,143,109,5,.033),(814,163,98,4,.009),(844,129,86,4,.01),
        (863,84,67,2,0),(864,55,46,0,0)]]
    p.loft(rows,lambda i,j:"ink" if i<2 else "blue2" if j==76 and i<9 else "blue")
    p.mesh("IndigoRobe",sub=1)
    p = Part()
    p.loft([ellipse(0,2,z,w,d) for z,w,d in [(800,53,48),(860,38,38),(924,40,39)]],"neck")
    p.loft([ellipse(0,0,z,w,d) for z,w,d in [(795,93,75),(850,82,63),(870,63,55)]],"shade")
    p.mesh("Neck")


def band(p, path, widths, color, thickness=5, axis=(0,1,0)):
    rows = []
    for i,pt in enumerate(path):
        along = (V(path[min(i+1,len(path)-1)])-V(path[max(i-1,0)])).normalized()
        u = along.cross(V(axis)).normalized()
        v = u.cross(along)
        r = widths[i] if isinstance(widths,list) else widths
        rows.append([V(pt)+u*(x*r)+v*(y*thickness) for x,y in
                    [(-1,0),(-.92,-.8),(0,-1.25),(.92,-.8),(1,0),(.92,.65),(-.92,.65)]])
    p.loft(rows,color)


def lapels():
    p = Part()
    for s in (-1,1):
        band(p,[(s*48,-7,889),(s*44,-53,876),(s*21,-91,850),(-s*15,-118,812)],
             13,"flax",6)
    band(p,[(-68,0,863),(-72,-54,844),(-36,-97,804),(45,-112,705),(54,-91,684)],25,"ink",7)
    band(p,[(64,6,879),(73,-45,866),(56,-93,835),(14,-116,771),
            (-48,-119,689),(-50,-97,669)],25,"blue2",8)
    p.cord([(53,-24,862),(49,-71,842),(1,-114,788),(-61,-114,697)],[2,4,4,2],"welt")
    p.mesh("CrossedLapel",sub=1)
    p = Part()
    for i,(z,k,c) in enumerate([(642,12,"shade"),(675,-12,"hemp"),(651,-16,"flax"),(666,17,"hemp")]):
        def tie(a,h,dr):
            return ((126+i*2+dr)*sin(a),-(108+i*2+dr)*cos(a),z+h+k*sin(a+.1)+3*sin(5*a+i))
        p.loft([[tie(a,h,d) for a in around(48)] for h,d in [(-16,-6),(-16,1),(-11,4),(9,5),(16,1),(16,-6)]],c)
    band(p,[(-36,-118,641),(-44,-137,593),(-75,-144,514),(-92,-151,424)],19,"shade",5)
    band(p,[(-43,-126,639),(-39,-147,602),(-51,-158,524),(-65,-170,407),(-63,-171,392)],21,"hemp",6)
    band(p,[(-31,-134,632),(-28,-152,588),(-39,-163,523),(-51,-174,401)],6,"flax",2)
    for i in range(7):
        x = -78+5*i
        p.cord([(x,-170,407),(x-1,-170,393),(x+2*sin(i),-169,384+5*cos(i*4))],
               [2,2,1],"flax" if i%3==0 else "hemp",5)
    p.cord([(-72,-108,643),(-59,-135,642),(-35,-147,630),(-17,-132,645),(-11,-113,658)],
           [10,17,18,16,9],"hemp",10)
    band(p,[(-49,-127,658),(-49,-157,644),(-36,-164,627),(-26,-131,616)],12,"flax",6)
    p.mesh("KnottedSash",sub=1)


def sleeves():
    for hold in [False,True]:
        p = Part()
        if hold:
            specs = [(-112,6,765,58,85),(-149,9,724,80,111),(-180,-28,655,89,144),
                     (-190,-88,625,95,180),(-203,-144,627,84,189),
                     (-211,-173,632,73,182),(-211,-179,633,72,181)]
        else:
            specs = [(98,8,768,65,72),(129,6,731,84,83),(169,1,648,93,93),
                     (185,-18,573,110,106),(203,-69,485,124,104),
                     (204,-106,431,132,103),(204,-110,424,132,103)]
        rings = []
        for i,(x,y,z,w,d) in enumerate(specs):
            t = i/(len(specs)-1)
            row = []
            for a in around(40):
                f = (4+4*sin(t*pi))*(cos(6*a+1.7*t)+.43*sin(9*a+2*t))
                u,v = (w+f)*sin(a),-(d+f)*cos(a)
                if hold:
                    row.append(V((x+u,y+cos(a)*28*t,z+v+u*.1-21*t*max(0,-cos(a)))))
                else:
                    row.append(V((x+u*(1-.12*t),y+v*(1-.17*t),z+(-.57*u-.38*v)*t)))
            rings.append(row)
        tip = V(specs[-1][:3])
        deep = V((0,1,0) if hold else (-.12,.72,.96))
        for k,h in [(.95,-2),(.91,1),(.88,8),(.64,39),(.40,86)]:
            rings.append([tip+(v-tip)*k+deep*h for v in rings[6]])
        p.loft(rings,lambda i,j:"ink" if i>=8 else "welt" if i>=5 else "blue")
        if hold:
            p.cord([(-190,-94,671),(-204,-155,733),(-210,-188,764),(-220,-218,795)],
                   [39,37,35,32],"ash",16)
            p.cord([(-209,-192,762),(-213,-199,773),(-220,-215,787),(-221,-220,794)],
                   [36,38,36,33],"hemp",16)
        p.mesh("OarSleeve" if hold else "BellSleeve",sub=1)


def shaft(z):
    return V((-102-.185*z, -259+.008*z, z))


def paddle():
    p = Part()
    rows = []
    for z,w,d in [(1,38,8),(5,45,10),(16,48,11),(95,48,12),(192,45,13),(247,41,14),
                  (288,32,15),(319,20,16),(348,16,16),(410,15,15),(815,14,14),
                  (1107,15,15),(1262,17,17),(1272,16,16),(1276,11,11)]:
        rows.append([shaft(z)+V((w*sin(a),-d*cos(a),0)) for a in around(20)])
    p.loft(rows,lambda i,j:"oak" if j in (1,2,12,13) else "bark" if i==0 else "teak")
    p.mesh("Scull","Paddle")
    p = Part()
    for z in (892,482):
        for k in range(5):
            p.cord([shaft(z+4*k+2*a/tau)+V((15*sin(a),-15*cos(a),0))
                    for a in around(18)],2.25,"hemp" if k in (1,3) else "shade",6,True)
    p.cord([shaft(z)+V((0,y,0)) for z,y in [(13,-11),(80,-11),(223,-12),(303,-15),(365,-15)]],
           [1,3,6,5,1],"oak")
    p.mesh("ScullWrap","Paddle")
    p = Part()
    palm = shaft(826)
    def line(points,radii):
        p.cord([palm+V(v) for v in points],radii,"ivory",12)
    line([(36,46,-44),(18,29,-27),(0,27,-2),(-6,22,17),(-14,19,37)], [24,36,38,38,24])
    for i in range(4):
        z = 34-21*i
        end = 19-i*2
        line([(-10,20,z),(-24,4,z-5),(-29,-14,z-6),(-16,-27,z+4),
              (2,-28,z+6),(end,-19,z-3),(end,-10,z-6)],[12,15,15,14,13,11,6])
    line([(25,27,-6),(31,9,12),(28,-3,25),(21,-7,40),(16,-7,47)],[18,18,14,12,6])
    p.mesh("OarHand",sub=1)


def brim(a,r,h=0):
    t = r/343
    uneven = (4*sin(5*a)+2*sin(11*a+.3)+3*cos(3*a))*t*t
    front = max(0,cos(a))
    return V((r*sin(a),-r*(.88-.10*front)*cos(a)+8,
              1223-.372*r-.00050*r*r+(31*cos(a)+38*front)*t+uneven+h))


def hat(pivot):
    p = Part()
    angles = around(80)
    profile = [(8,0),(40,0),(100,0),(180,0),(257,0),(318,0),(342,0),
               (342,-7),(312,-7),(246,-7),(171,-7),(93,-7),(34,-7),(8,-7)]
    p.loft([[brim(a,r,h) for a in angles] for r,h in profile],
           lambda i,j:"reed" if i<6 else "vine")
    p.loft([ellipse(0,8,z,w,w*.96) for z,w in [(1202,45),(1214,42),(1226,25),(1228,15)]],"straw")
    p.mesh("BambooCrown","Hat").parent = pivot
    p = Part()
    p.loft([ellipse(0,6,z,w,d) for z,w,d in [(1112,94,64),(1141,98,69),(1185,95,63)]],"bark")
    p.mesh("HatRest","Hat").parent = pivot
    p = Part()
    for r in [52,141,237,336]:
        p.cord([brim(a,r,6) for a in angles],4 if r>330 else 2,"vine",6,True)
    for a in around(20):
        p.cord([brim(a,r,-8) for r in (98,154,209,278,332)],3,"reed",6)
    p.mesh("Hoops","Hat").parent = pivot
    rng = Random(518)
    plaits, thread = Part(), Part()
    for zone,(r0,r1,n) in enumerate([(219,344,56),(122,231,40),(38,133,26)]):
        for i,a in enumerate(around(n)):
            a += .04*zone
            color = rng.choice(("reed","reed","sun","straw","straw"))
            drift = rng.uniform(-.1,.1)
            end = r1+rng.uniform(-3,3)
            rows = []
            for v in (0,.38,.7,.99):
                r = r0+(end-r0)*v
                ring = []
                for j in (-.51,-.16,.19,.51):
                    angle = a+tau/n*(j+v*drift)
                    height = 2+v*4+j*2+(1-abs(2*j))*1.6
                    ring.append(brim(angle,r,height))
                rows.append(ring)
            plaits.loft(rows,lambda q,j: "reed" if j==0 else color,False,False)
            thread.cord([brim(a+.023,r0+14,6),brim(a+.016,r0+19,9),brim(a+.008,r0+26,4)],
                        1.35,"vine",5)
            if not zone:
                thread.cord([brim(a-.01,328,-6),brim(a,345,-4),brim(a+.005,345,6),
                             brim(a+.012,335,11),brim(a+.019,324,5)],2,"shade",6)
    ob = plaits.mesh("SplitBamboo","Hat",smooth=14)
    phase.solidify(ob,.0023,0)
    ob.parent = pivot
    thread.mesh("BrimStitches","Hat").parent = pivot


def linear(points, t):
    for (ta,a),(tb,b) in zip(points, points[1:]):
        if t<=tb:
            return V(a).lerp(V(b),max(0,(t-ta)/(tb-ta)))
    return V(points[-1][1])


def cape_point(s,u,t,puff):
    # From the clasp around each shoulder to the centre of the back.
    a = u*pi
    neck = V((85*sin(a),-112*cos(a)-13,833+21*(1-cos(a))))
    shoulder = linear([(0,(62,-145,773)),(.19,(152,-134,781)),(.42,(214,-62,760)),
                       (.56,(231,18,736)),(.78,(162,110,759)),(1,(0,137,766))],u)
    tail = linear([(0,(137,-202,614)),(.12,(235,-219,565)),(.26,(313,-162,538)),
                   (.41,(346,-48,525)),(.54,(280,91,409)),(.74,(246,167,263)),(1,(0,217,304))],u)
    if s<0:
        reach = max(0,min(1,(.5-u)*4))
        shoulder += V((1,-7,17))*reach
        tail += V((10,11,144))*reach
        tail.z -= 35*max(0,1-abs(u-.49)*9)
    v = 1-t
    q = neck*v*v+shoulder*(2*t*v)+tail*t*t
    normal = V((sin(a),-cos(a),.69*v)).normalized()
    q += normal*(puff+sin(pi*t)*22)
    q.x -= min(32,max(0,(410-q.z)*.3))*min(1,q.x/175)
    if s<0:
        # Gather the short front tier behind the raised wrist, over the sleeve head.
        reach = min(1,max(0,(.38-u)/.13))*min(1,max(0,(q.x-97)/62))
        q.y += max(0,-142-q.y)*reach*.84
        q.z += max(0,826-q.z)*reach*.77
    q.x *= s
    return q


def cape():
    rng = Random(913)
    wisps = Part()
    fibres = Random(351)
    lining = Part()
    for s in (-1,1):
        lining.loft([[cape_point(s,i/48,t,-9) for i in range(49)]
                       for t in (0,.18,.38,.6,.79,.91)],"rain",False,False)
    phase.solidify(lining.mesh("CapeLining"),.003,0)
    for layer,(n,x0,x1) in enumerate([(44,.22,1.0),(33,.11,.77),(23,0,.48)]):
        p = Part()
        for s in [-1,1]:
            for i in range(n):
                u0 = (i+rng.uniform(.4,.6))/n
                w = rng.uniform(.76,.99)/n
                length = x1+rng.uniform(-.087,.083)
                lean = rng.uniform(-.028,.029)
                amount = rng.uniform(2,4)
                c = rng.choice(["sedge","leaf","moss","grass","sedge","rain","leaf","grass","rush"])
                alt = rng.choice(["grass","leaf","sedge","moss"])
                rows = []
                fringe = [rng.uniform(0,.058) for _ in range(4)]
                for t,k in [(0,.71),(.28,1),(.62,1),(.86,.94),(.94,.87),(1,.68)]:
                    row = []
                    for col,j in enumerate((-1,-.25,.15,1)):
                        u = u0+lean*t+w*j*k
                        progress = x0+t*(length-x0)-(fringe[col]*(length-x0)*1.8 if t==1 else 0)
                        h = 10*layer+amount*(1-abs(j))+.9*sin(progress*pi)+j*3
                        row.append(cape_point(s,u,progress,h))
                    rows.append(row)
                p.loft(rows,lambda r,j:alt if j==0 else c,False,False)
                if fibres.random()<.52:
                    offset = fibres.uniform(-.4,.4)*w
                    start = fibres.uniform(.26,.58)
                    tip = fibres.uniform(.97,1.06)
                    line = [cape_point(s,u0+lean*t+offset,x0+t*(length-x0),
                                       10*layer+amount+1.2) for t in (start,.63,.81,.91,tip)]
                    wisps.cord(line,[.56,1.34,1.31,1.1,.34],fibres.choice(("moss","rush","lichen")),4)
        ob = p.mesh(("LongRushes","RainMantle","ShoulderStraw")[layer],smooth=16)
        phase.solidify(ob,.002,0)
    wisps.mesh("FineStraw")
    p = Part()
    for s in (-1,1):
        band(p,[(s*68,41,875),(s*88,-22,874),(s*64,-96,852),(s*27,-128,829),
                (0,-143,824)],17,"rain",6)
        p.cord([(s*95,-129,817),(s*66,-147,827),(s*36,-149,830),(s*9,-156,823),
                (s*1,-159,806),(s*10,-165,807),(s*15,-168,818),(s*6,-168,825)],6,"hemp")
        p.cord([(s*8,-157,810),(s*16,-158,795),(s*31,-160,777-s*9)],[5,4,2],"shade")
    p.cord([(-12,-158,826),(-6,-171,824),(3,-171,816),(8,-164,808)],[6,8,8,6],"flax")
    p.mesh("ShoulderTie",sub=1)


def build():
    dst = ROOT/"CH_AZhe_market.blend"
    shared = ROOT/"CH_AZhe_shared.blend"
    scene = phase.open_master(dst if dst.exists() else shared)
    phase.clear_owned()
    pigments()
    pivot = phase.socket("HeadTilt",(PIVOT+V((14,0,6)))*.001,rotation=TILT,size=.05)
    for ob in phase.col("LOW").objects:
        ob.parent = pivot
        ob.location = (0,0,0)
    foundation()
    robe()
    lapels()
    sleeves()
    paddle()
    cape()
    hat(pivot)
    for ob in phase.col("Hat").objects:
        ob.location = -PIVOT*.001
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            r = space.region_3d
            r.view_location = (0,0,.63)
            r.view_distance = 2.14
            r.view_rotation = Euler((radians(84),0,radians(-12))).to_quaternion()
            space.shading.color_type = "MATERIAL"
            space.overlay.show_overlays = False
    scene["azhe_revision"] = "04_market"
    scene["neutral_head_source"] = shared.name
    bpy.context.view_layer.update()
    phase.save_master(dst)


if __name__ == "__main__":
    build()
