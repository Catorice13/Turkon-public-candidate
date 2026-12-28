"""A-Zhe, department store lift attendant. The paper and fold remain R3."""
import importlib
from math import cos, exp, pi, radians, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Euler, Matrix, Vector as V

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT/"build"))
market = importlib.import_module("04_market")
phase, Part, ellipse, around = market.phase,market.Part,market.ellipse,market.around
phase.OWNER_TAG = "phase:06_mall"
market.PALETTE.update(wine="623235",light="854944",wine2="542d30",shadow="412226",
                      lining="382329",jet="282126",brim="34292a",sole="352825",
                      polish="493934",dull="865731",brass="d09957",edge="ebc88c",
                      braid="bb9162",chalk="efdbbe",taupe="b39a81",glove="fae8cd")


def fabrics():
    market.pigments()
    for key in ("wine","wine2","chalk","glove"):
        nodes = market.MATS[key].node_tree.nodes
        nodes["Fibre.TexNoise"].inputs["Scale"].default_value = 47
        for stop,k in zip(nodes["Fibre.ValToRGB"].color_ramp.elements,(.73,1.17)):
            stop.color = tuple(v*k for v in market.MATS[key].diffuse_color[:3])+(1,)
    for name,rough,metal in [("brass",.38,.65),("dull",.5,.51),("edge",.33,.53),
                             ("polish",.38,.05),("brim",.34,.03),("jet",.56,0)]:
        nodes = market.MATS[name].node_tree.nodes
        shader = next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
        for key,v in [("Roughness",rough),("Metallic",metal),("Specular IOR Level",.31)]:
            shader.inputs[key].default_value = v
        nodes["Fibre.Bump"].inputs["Strength"].default_value = .055


def coin(p,x,y,z,r,angle=0,emboss=False):
    def pos(u,v,h):
        return V((x+u*cos(angle)+h*sin(angle),y+u*sin(angle)-h*cos(angle),z+v))
    def ring(scale,h):
        return [pos(r*scale*sin(a),r*scale*cos(a),h*r) for a in around(40 if emboss else 20)]
    p.loft([ring(*q) for q in [(.85,-.18),(1,0),(1,.15),(.95,.22),(.76,.25),(.48,.29)]],
           lambda i,j:"dull" if i<2 else "brass")
    p.cord(ring(.89,.225),.045*r,"edge",6,True)
    if not emboss:
        p.cord(ring(.61,.28),.047*r,"dull",6,True)
        p.cord([pos(x*r,.01*r,h*r) for x,h in [(-.30,.28),(-.1,.37),(.1,.37),(.30,.28)]],
               r*.082,"edge",7)
        return
    # A ferry in relief: keel, deckhouse, stack and a single wave beneath it.
    for points in [[(-.65,-.09),(.66,-.09),(.45,-.36),(-.46,-.36)],
                   [(-.4,-.04),(-.35,.19),(.28,.19),(.42,-.04)],
                   [(-.14,.17),(-.14,.47),(0,.51),(.025,.17)]]:
        p.loft([[pos(u*r,v*r,h*r) for u,v in points] for h in (.23,.345)],"edge")
    p.cord([pos(u*r,r*(-.48+.026*sin(12*u)),.305*r) for u in
            [-.55,-.44,-.28,-.12,0,.14,.3,.44,.57]],1.12,"edge")
    for i in range(3):
        p.cord([pos((- .19+.16*i)*r,.066*r,h*r) for h in (.332,.36)],1.34,"dull")


def cap(head):
    p = Part()
    p.loft([ellipse(0,0,z,w,d,56) for z,w,d in
            [(1101,74,51),(1118,84,60),(1133,101,75)]],"jet")
    p.mesh("HatRest","Hat").parent = head
    p = Part()
    def ring(z,w,d,t=0):
        return [((w+t*cos(a*8))*sin(a),-(d+t*sin(6*a))*cos(a)-6,
                 z+cos(a)*5+t*cos(7*a+.6)) for a in around(80)]
    p.loft([ring(*q) for q in [(1120,102,78),(1121,118,87),(1127,121,90),
                                 (1161,123,93),(1173,122,93),(1175,117,90)]],"jet")
    p.loft([ring(*q) for q in [(1159,116,88),(1166,123,94,1.3),(1175,137,109,2.8),
                                (1194,150,119,2),(1211,150,120,1),(1219,147,118,.5),
                                (1226,135,108),(1233,95,78),(1237,51,43),(1239,16,12)]],
           lambda i,j:"taupe" if i<2 else "chalk")
    p.mesh("ServiceCap","Hat",sub=1).parent = head
    p = Part()
    p.cord(ring(1165,125,95),2.6,"dull",8,True)
    p.cord(ring(1215,148.7,119.4,.8),1.7,"chalk",8,True)
    p.cord(ring(1127,121,89),2.4,"brim",8,True)
    def peak(t,h):
        return [(117*sin(a)*(1+.08*t),-6-cos(a)*(84+t*75),
                 1125+18*cos(a)-t*7+h) for a in [pi*(i/48-.5) for i in range(49)]]
    p.loft([peak(*q) for q in [(0,-3),(.93,-3),(1,-1),(1,2),(.94,4),(.45,5),(0,4)]],
           "brim",False,False,True)
    p.cord(peak(.96,3),1.4,"hide")
    p.cord([(121*sin(a),-6-96*cos(a),1135+15*cos(a)) for a in
            [1.44*(i/20-1) for i in range(41)]],3.2,"braid",10)
    for s in [-1,1]:
        coin(p,s*121,-24,1135,10,s*1.39)
    p.cord([(0,-88,1183),(0,-113,1183),(0,-123,1183)],25,"dull",32)
    coin(p,0,-123,1183,36,emboss=True)
    p.mesh("FerryInsignia","Hat").parent = head


def trousers():
    for s in [-1,1]:
        p = Part()
        def leg(a,z,w,d,f):
            lower = max(0,(465-z)/380)
            x = s*(55+lower*6)+30*lower
            y = 8-s*11
            k = f*(2*sin(5*a+.6*s+z*.003)+1.5*sin(8*a+1.3)+2*cos(3*a-z*.009))
            k += (4+lower*3)*exp(-((a-.17*s+pi)%tau-pi)**2/.022)
            knee = (z-260+18*s+32*sin(a+.5*s))
            k += (3.6*exp(-((knee-16)/16)**2)-3.1*exp(-(knee/11)**2))*(1-.5*cos(a))
            k += 3.8*sin(8*a+.006*z)*exp(-((z-428)/110)**2)
            k += 2.6*cos(z*.103+3*a)*exp(-((z-123)/42)**2)
            return V((x+(w+k)*sin(a),y-(d+k)*cos(a),z+lower*(5*sin(a*s+.4)+3*cos(3*a))))
        rows = [(94,51,64,.6),(89,60,75,.9),(91,64,78,1),(102,64,78,1),
                (121,65,79,1.15),(139,65,79,1.3),(188,64,76,1),
                *[(z,65,78,.86) for z in range(204,328,10)],(357,68,80,1),
                (415,68,83,.9),(451,68,83,.9),(542,63,78,.6)]
        p.loft([[leg(a,*q) for a in around(48)] for q in rows],
               lambda i,j:"shadow" if i<2 else "wine2")
        p.mesh("Trouser"+("L" if s>0 else "R"),sub=1)
        p = Part()
        p.cord([leg(pi*s/2,*q) for q in rows[2:]],1.6,"shadow")
        p.cord([leg(a,*rows[3]) for a in around(48)],.8,"light",5,True)
        p.mesh("Crease"+("L" if s>0 else "R"))
        p = Part()
        angle = (.10 if s>0 else -1.01)
        def shoe(x,y,z):
            return V((s*61+30+x*cos(angle)-y*sin(angle),-s*11+8+y*cos(angle)+x*sin(angle),z))
        def row(z,w,d,y):
            return [shoe(w*sin(a)*(1+.09*cos(a)),y-d*cos(a),z) for a in around(36)]
        for specs,c in [
            ([(0,44,83,-22),(2,49,88,-22),(11,49,88,-22),(14,47,86,-22)],"sole"),
            ([(11,45,85,-22),(17,47,85,-22),(34,45,84,-22),(44,40,77,-18),
              (47,39,70,-13),(52,38,47,0),(78,36,41,5),(132,33,39,5)],"polish")]:
            p.loft([row(*q) for q in specs],c)
        p.cord(row(13,48,86,-22),1.55,"hide",6,True)
        for z,y in [(50,-69),(56,-52),(65,-42)]:
            p.cord([shoe(dx,y+dx*dx*.017,z+2-abs(dx)*.26) for dx in range(-30,31,10)],3.3,"shade")
        p.cord([shoe(dx,-79+dx*dx*.009,44-dx*dx*.010) for dx in range(-36,37,4)],1.1,"sole")
        p.mesh("Oxford"+("L" if s>0 else "R"),sub=1)


def coat():
    p = Part()
    p.loft([ellipse(0,2,z,w,d) for z,w,d in [(793,46,41),(839,37,36),(939,37,35)]],"neck")
    p.loft([ellipse(0,0,z,w,d,40) for z,w,d in [(796,56,54),(855,53,47),(872,48,43)]],"jet")
    p.mesh("Neck")
    p = Part()
    for s in (-1,1):
        def collar(z,r,gap):
            gap = max(.004,gap)
            return [V((s*r*sin(a),-r*.89*cos(a),z+3*(1-cos(a)))) for a in
                    [gap+(pi+.025-gap)*i/32 for i in range(33)]]
        rows = [collar(*q) for q in [(821,48,0),(819,58,0),(822,60,0),(830,60,.032),
                                      (849,59,.06),(857,57,.098),(858,53,.105),(855,50,.105),(830,50,0)]]
        p.loft(rows,lambda i,j:"shadow" if i<2 or i>5 else "wine2",False,False,True)
        p.cord([r[0] for r in rows[2:5]]+rows[5],2.15,"braid")
    p.mesh("MandarinCollar",sub=1)

    # Paired front patterns are open below the last button. The lining returns
    # around the split and the bottom hem, instead of filling the opening.
    specs = [(476,140,113,1),(482,140,113,1),(506,136,112,.9),(564,124,101,.66),
             (582,121,100,.6),(598,119,99,.6),(607,118,98,.8),(616,118,98,.92),
             (630,116,97,.7),(642,115,96,.6),(664,116,98,.65),(683,118,99,.47),
             (696,119,99,.42),(723,125,101,.46),(746,129,102,.53),
             (759,131,102,.59),(791,132,95,.68),(805,110,83,.55),(829,58,51,.15),
             (830,49,43,.1)]
    for s in (-1,1):
        def front(z,w,d,f,u,b=0):
            gap = .202*max(0,(625-z)/149)+.004
            a = gap+(pi+.004-gap)*u
            pull = 3*cos(9*a+z*.014+s)+2.2*sin(6*a+z*.023)+1.4*cos(14*a-z*.006)
            pull += 7*exp(-((a-.7+(z-600)*.003)/.115)**2)
            pull *= f*min(1,a*3)
            pull += 5.5*exp(-((z-610)/51)**2)*sin(a*6+z*.096)*min(1,a*3)
            armhole = a-1.04+(790-z)*.003
            pull -= 6.7*exp(-(armhole/.12)**2-((z-753)/58)**2)
            x = (w+pull+b)*sin(a)*s
            x -= 10*max(0,1-a*1.33)
            return V((x,-(d+b+pull)*cos(a),z+f*(5*sin(a*2)+2*cos(a*4+.5))))
        def row(i,b):
            return [front(*specs[i],j/48,b) for j in range(49)]
        rings = [row(i,0) for i in range(len(specs))]
        p = Part()
        inside = [row(i,-6) for i in reversed(range(len(specs)))]
        p.loft(rings+inside,lambda i,j:"lining" if i>=len(rings)-1 else
               "braid" if i==0 else "wine",False,False,True)
        p.mesh("Coat"+("L" if s>0 else "R"),sub=1)
        p = Part()
        edge = [r[0] for r in rings]
        p.cord(edge,3.4,"shadow")
        p.cord([v+V((1.3*s,-1.7,0)) for v in edge[:8]],3.2,"braid")
        p.cord([v+V((1.5*s,-2.5,0)) for v in edge[7:]],1.3,"light")
        for j in range(51):
            v = (j+.35)/52
            p.cord([front(486,139.3,113,1,v+t,1.1) for t in (0,.009)],.69,"light",5)
        p.cord(rings[0],1.6,"shadow")
        # Pocket welts follow the cut of the waist instead of a flat decal.
        def pocket(profile,left,right,width):
            strip = [front(*profile,left+(right-left)*i/12,2) for i in range(13)]
            market.band(p,strip,width,"wine2",3.6)
            p.cord([v+V((0,-2,width*.77)) for v in strip],1.35,"light")
            p.cord([v+V((0,-2,-width*.86)) for v in strip],1.5,"shadow")
        pocket((589,121,99,.7),.198,.363,12)
        if s>0:
            pocket((742,128,102,.52),.104,.26,8)
            plate = [front(751,130,102,.56,.105+i*.0125,7) for i in range(13)]
            market.band(p,plate,4.5,"brass",1.9)
            p.cord([v+V((0,-1.5,3)) for v in plate],.8,"edge")
            for z in (668,735,801):
                y = -(102 if z==668 else 105 if z==735 else 93)
                p.cord([(3,y+18,z),(3,y,z)],7,"dull",16)
                coin(p,3,y,z,11.5)
        p.cord([r[33] for r in rings],1.4,"wine2")
        p.mesh("Piping"+("L" if s>0 else "R"))


def sleeve(s):
    invite = s<0
    # Cuff frame: upper edge hugs the wrist, fabric hanging free beneath it.
    end = V((-203,-148,675) if invite else (117,-169,615))
    tilt = 1.04 if invite else 1.16
    across = V((cos(tilt),-sin(tilt),0))
    if not invite:
        across.z = .54
        across.normalize()
    down = across.cross(V((sin(tilt),cos(tilt),0))).normalized()
    outward = V((-sin(tilt),-cos(tilt),0))
    start = V((s*95,0,791))
    elbow = V((s*(166 if invite else 165),-27,689 if invite else 651))
    specs = [(0,29,42),(.06,41,56),(.19,51,67),(.31,52,68),(.38,55,66),
             (.41,57,70),(.44,53,68),(.47,60,69),(.55,58,70),
             (.66,61,77),(.81,62,82),(.96,59,88),(1,58,88)]
    rings = []
    for t,w,d in specs:
        k = max(0,(t-.46)/.54)
        u = min(1,t/.46)
        center = start.lerp(elbow,u).lerp(end,k)
        center.y += 10*sin(u*pi)
        q = max(0,min(1,(t-.18)/.55))
        axis = V((1,0,.46*s)).normalized().lerp(across,q).normalized()
        # Map the front of the shoulder to the upper lip at the wrist.
        up = V((0,-1,0)).lerp(down,q)
        up = (up-axis*up.dot(axis)).normalized()
        row = []
        for a in around(48):
            crease = (2.4*sin(5*a+3*t)+1.6*cos(7*a-t*4)+1.1*sin(9*a+5*t))
            crease += 6*exp(-((t-.52)/.15)**2)*sin(3*a-t*19)
            pt = center+axis*((w+crease)*sin(a))+up*((d+crease)*cos(a))
            pt.z += 6*sin(2*a+t*2)*sin(t*pi)
            row.append(pt)
        rings.append(row)
    lip = rings[-1]
    for f,b in [(.976,2),(.92,1),(.90,-3)]:
        rings.append([end+(v-end)*f+outward*b for v in lip])
    for index,f in [(11,.86),(10,.70),(9,.47)]:
        ctr = sum(rings[index],V())/len(lip)
        rings.append([ctr+(v-ctr)*f for v in rings[index]])
    p = Part()
    p.loft(rings,lambda i,j:"lining" if i>=14 else "braid" if i>=11 else "wine")
    p.mesh("InviteSleeve" if invite else "RestSleeve",sub=1)
    p = Part()
    p.cord(lip,1.85,"edge",7,True)
    p.cord(rings[11],1.8,"wine2",7,True)
    for j,v in enumerate(lip):
        a = rings[11][j].lerp(v,.47)
        b = rings[11][(j+1)%48].lerp(lip[(j+1)%48],.47)
        p.cord([a,a.lerp(b,.57)],.73,"chalk",5)
    p.cord([r[24] for r in rings[:12]],1.4,"wine2")
    wrist = V((-235,-175,737) if invite else (76,-187,632))
    p.cord([elbow,elbow.lerp(wrist,.56),wrist-outward*14,wrist+outward*8],
           [34,35,34,29],"wine2",24)
    p.cord([wrist-outward*34,wrist-outward*29,wrist-outward*19,wrist-outward*14,wrist,wrist+outward*4],
           [33,36,34,36,34,30],"chalk",24)
    p.mesh("InviteCuff" if invite else "RestCuff",sub=1)


def hands():
    p = Part()
    def finger(coords,rad):
        q = [V(v) for v in coords]
        axis = (q[-1]-q[-2]).normalized()
        p.cord(q+[q[-1]+axis*rad*.68,q[-1]+axis*rad*.91],
               [rad*1.17,rad*1.11,rad,rad*.97,rad*.74,rad*.35],"glove",12)
    p.loft([[(x,y-d*cos(a),z+w*sin(a)) for a in around(24)] for x,y,z,w,d in
            [(-223,-171,734,23,21),(-245,-189,741,31,25),(-266,-201,749,41,25),
             (-285,-210,753,43,19),(-298,-214,756,34,15)]],"glove")
    for i,(dx,dy,dz) in enumerate([(-32,0,9),(-39,-5,6),(-32,-10,4),(-17,-11,3)]):
        z = 781-18*i
        finger([(-276,-208,z-8),(-295,-217,z),(-306+dx*.44,-221+dy,z+dz*.6),
                (-302+dx,-231+dy,z+dz)],11.4-i*.62)
    finger([(-248,-205,752),(-253,-216,775),(-267,-222,792),(-281,-226,806)],14.1)
    p.mesh("OpenGlove",sub=2)
    p = Part()
    p.cord([(97,-178,650),(83,-194,645),(60,-207,637),(38,-211,633),(25,-209,627)],
           [25,32,40,40,26],"glove",18)
    for i in range(4):
        z = 661-17*i
        x = -1+abs(i-1)*9
        finger([(53,-224,z),(24,-233,z-7),(x,-226,z-13),(x-3,-210,z-14)],11.7-i*.5)
    finger([(68,-192,656),(50,-199,668),(32,-202,672),(17,-205,664)],12)
    p.mesh("FoldedGlove",sub=2)


def build():
    shared = ROOT/"CH_AZhe_shared.blend"
    dst = ROOT/"CH_AZhe_mall.blend"
    scene = phase.open_master(dst if dst.exists() else shared)
    phase.clear_owned()
    fabrics()
    head = phase.socket("HeadTilt",(.014,0,.896),
                        rotation=Euler(tuple(map(radians,(-4,-13.2,9)))),size=.05)
    for ob in phase.col("LOW").objects:
        ob.parent = head
        ob.location = (0,0,0)
    cap(head)
    for ob in phase.col("Hat").objects:
        ob.location = -market.PIVOT*.001
        if "HatRest" not in ob.name:
            ob.location.z += .006
    trousers()
    coat()
    for s in (-1,1):
        sleeve(s)
    hands()
    for ob in phase.col("Garments").objects:
        if ob.name.startswith(("CH_AZhe_Oxford","CH_AZhe_Trouser","CH_AZhe_Crease")):
            continue
        ob.location.z = .017
        if ob.name.startswith(("CH_AZhe_MandarinCollar","CH_AZhe_Neck")):
            ob.location.z = .009
        if ob.name.startswith(("CH_AZhe_Invite","CH_AZhe_OpenGlove")):
            ob.location.x = .025
            ob.location.z += .006
        if ob.name.startswith("CH_AZhe_OpenGlove"):
            ob.location.x += .008
        if ob.name.startswith("CH_AZhe_FoldedGlove"):
            ob.location.z -= .016
            ob.location.x -= .011
        ob.data.transform(Matrix.Rotation(radians(-6),4,"Z"))
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            space = area.spaces.active
            r = space.region_3d
            r.view_location = (0,0,.62)
            r.view_distance = 2.03
            r.view_rotation = Euler((radians(86),0,radians(-12))).to_quaternion()
            space.shading.color_type = "MATERIAL"
            space.overlay.show_overlays = False
    scene["azhe_revision"] = "06_mall"
    scene["neutral_head_source"] = shared.name
    bpy.context.view_layer.update()
    phase.save_master(dst)


if __name__=="__main__":
    build()
