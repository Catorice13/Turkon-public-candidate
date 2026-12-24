extends Node3D
## Presentation only. Positions are in the actor frame, +Z forward, -X anatomical right.
const LOW=[0.,-146.,.23,1.10,-34.,-27.,0.,-.095,.035]
# tick, blade yaw, grip depth/height, elevation, rib twist, weight travel, grip lateral, step spread.
const CURVES={
 "sauce1":[LOW,[4.,-93.,.15,.91,-14.,-32.,-.07,-.19,.10],[7.,-17.,.34,1.02,4.,0.,.07,-.05,.17],[11.,68.,.25,1.19,20.,34.,.095,.24,.18],[21.,49.,.20,1.13,12.,22.,.035,.17,.11]],
 "sauce2":[[0.,58.,.19,1.13,10.,25.,.035,.15,.12],[2.,72.,.15,1.18,12.,33.,-.02,.20,.12],[4.,18.,.32,1.10,0.,6.,.045,.03,.14],[7.,-57.,.22,.95,-12.,-29.,-.055,-.17,.12],[9.,-64.,.16,.92,-15.,-33.,-.07,-.18,.12],[10.,-13.,.30,1.00,0.,-7.,.06,-.05,.16],[14.,69.,.29,1.23,20.,36.,.11,.25,.19],[21.,38.,.22,1.15,10.,18.,.03,.14,.14]],
 "sauce3":[[0.,32.,.19,1.11,6.,16.,.03,.10,.14],[6.,-128.,.08,.86,-28.,-41.,-.10,-.23,.18],[9.,-135.,.10,.86,-25.,-44.,-.11,-.23,.20],[11.,-28.,.36,.99,-3.,-8.,.065,-.07,.22],[16.,76.,.29,1.35,28.,39.,.15,.34,.24],[21.,89.,.19,1.37,36.,43.,.13,.33,.23],[33.,52.,.16,1.12,16.,24.,.045,.20,.15]],
 "wave":[[0.,-112.,.12,.89,-22.,-37.,-.08,-.20,.17],[4.,-20.,.29,.96,-7.,-8.,.07,-.07,.21],[9.,60.,.31,1.24,26.,34.,.14,.27,.22],[22.,45.,.20,1.12,14.,21.,.04,.16,.13]],
 "sweep":[LOW,[4.,-135.,.065,.88,-35.,-30.,-.04,-.21,.06],[8.,-23.,.32,.98,1.,-4.,.045,-.06,.09],[12.,53.,.24,1.36,41.,26.,.085,.25,.13],[17.,72.,.17,1.43,48.,32.,.085,.31,.13],[23.,46.,.19,1.28,37.,21.,.045,.19,.10]],
 "thrust":[[0.,-15.,.13,1.12,10.,-7.,.01,-.055,.11],[3.,-4.,.09,.98,-6.,-20.,-.035,-.10,.12],[5.,0.,.32,.98,-6.,12.,.10,-.025,.19],[8.,2.,.32,.98,-6.,18.,.12,-.01,.19],[15.,-4.,.24,1.07,4.,-3.,.035,-.06,.16]],
 "double":[[0.,-6.,.16,1.07,3.,-14.,0.,-.08,.14],[3.,-15.,-.13,.99,-9.,-27.,-.05,-.12,.14],[4.,-12.,-.10,.97,-9.,-19.,-.045,-.10,.14],[5.,-1.,.36,.96,-5.,9.,.055,-.045,.15],[6.,0.,.36,.96,-6.,12.,.055,-.04,.15],[8.,-39.,.17,1.13,-8.,-24.,-.08,-.13,.14],[9.,-61.,.16,1.14,-8.,-34.,-.11,-.18,.14],[10.,-61.,.16,1.14,-8.,-34.,-.11,-.18,.14],[11.,-32.,.18,1.12,-8.,-22.,-.07,-.13,.16],[12.,1.,.45,.96,-5.,20.,.12,-.025,.22],[15.,3.,.51,.96,-5.,28.,.15,-.005,.23],[24.,-14.,.20,1.02,-7.,-5.,.025,-.09,.17]],
 "heavy":[[0.,-82.,.12,.94,-22.,-24.,-.03,-.14,.15],[5.,-143.,.055,.86,-34.,-42.,-.095,-.22,.17],[10.,-131.,.07,.87,-31.,-46.,-.10,-.22,.19],[13.,-34.,.34,1.00,-2.,-10.,.04,-.07,.22],[17.,54.,.27,1.37,39.,32.,.13,.29,.24],[21.,87.,.14,1.49,58.,42.,.14,.35,.24],[28.,96.,.13,1.43,52.,39.,.105,.34,.22],[36.,76.,.17,1.30,41.,30.,.07,.21,.17]]}
const EXIT={"sweep":[0.,-11.,.09,1.09,6.,-16.,-.02,-.10,.105],"thrust":[0.,-12.,.045,1.045,2.,-24.,-.045,-.12,.13],"double":[0.,-125.,.07,.90,-27.,-35.,-.06,-.19,.15],"heavy":[0.,19.,.18,1.12,20.,12.,.03,.04,.11]}
const TIP=Vector3(0,.035,1.3)
const REAR=Vector3(0,0,.065)
const FRONT=Vector3(0,0,.235)
var current_pose:=PackedFloat32Array(LOW)
var pose_velocity:=PackedFloat32Array([0,0,0,0,0,0,0,0,0])
var entry:=PackedFloat32Array(LOW)
var momentum:=pose_velocity.duplicate()
var blend_ticks:=4.
var slash_sample_tick:=0.0
var step_needed:=false
var knee_load:=0.
var calibrated := true
var contact_point:=Vector3.INF
var contact_strike:=0
var last_attack:="sweep"
var model:Node3D
var sk:Skeleton3D
var loaf:Node3D
var joints:Dictionary={}
var ids:Dictionary={}
var rest:Dictionary={}
var silhouette_subjects:Array[MeshInstance3D]=[]
var dark:=StandardMaterial3D.new()
var gait:Array=[]
var sole_samples:Dictionary={}
var walk_phase:=0.
var walk_mix:=0.
var last_pos:=Vector3.INF
var breath_time:=0.
var want_support:=true
var planted:=""
var footholds:Dictionary={}
var swing_leg:=""
var support_age:=0
var support_slip:=0.
var anchor:=Vector3.ZERO
var grip_centres:Dictionary={}
func setup(_costume:int):
 if sk: return
 model=preload('res://Muye.glb').instantiate()
 add_child(model)
 sk=model.find_children('*','Skeleton3D',true,false)[0]
 for i in sk.get_bone_count():
  var n:=str(sk.get_bone_name(i));ids[n]=i;rest[n]=sk.get_bone_global_rest(i)
 for n in ['Head','ShinL','ShinR']:
  var marker:=Node3D.new();add_child(marker);joints[n]=marker
 for part in model.find_children('*','MeshInstance3D',true,false):
  silhouette_subjects.append(part)
 loaf=preload('res://shared/baguette.glb').instantiate();add_child(loaf)
 sole_samples=JSON.parse_string(FileAccess.get_file_as_string("res://outsoles.json"))
 gait=JSON.parse_string(FileAccess.get_file_as_string('res://gait.json'))
 dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;dark.albedo_color=Color('#1d3130')
 pose(Vector3.BACK,0,0,'idle',0,-1,0,false)
func capture_entry(style:String,limit:float):
 entry=current_pose.duplicate();momentum=pose_velocity.duplicate()
 if CURVES.has(style):
  slash_sample_tick=0.0
  last_attack=style;blend_ticks=clampf(1.25+absf(entry[1]-float(CURVES[style][0][1]))*.028,1.5,maxf(1.5,limit))
 elif style=='return': blend_ticks=48. if last_attack=='heavy' else 38.
 else: blend_ticks=limit
func inter(a:PackedFloat32Array,b:PackedFloat32Array,t:float)->PackedFloat32Array:
 var v:=a.duplicate()
 for j in range(1,v.size()):v[j]=lerpf(a[j],b[j],t)
 return v
func curve(keys:Array,t:float)->PackedFloat32Array:
 for i in range(1,keys.size()):
  var a:PackedFloat32Array=keys[i-1];var b:PackedFloat32Array=keys[i]
  if t<=b[0]:return inter(a,b,smoothstep(a[0],b[0],t))
 return PackedFloat32Array(keys.back())
func bridge(target:PackedFloat32Array,t:float,length:float)->PackedFloat32Array:
 var u:=clampf(t/maxf(1.,length),0,1);var p:=inter(entry,target,u*u*(3.-2.*u))
 for i in range(1,p.size()):p[i]+=momentum[i]*minf(length,5.)*u*(1.-u)*(1.-u)
 return p
func frame(n:String)->Transform3D:return sk.get_bone_global_pose(ids[n])
func orient(n:String,b:Basis):
 var id:int=ids[n];var parent:=sk.get_bone_parent(id);var pb:=Basis.IDENTITY if parent<0 else sk.get_bone_global_pose(parent).basis
 sk.set_bone_pose_rotation(id,(pb.inverse()*b).orthonormalized().get_rotation_quaternion())
func turn(n:String,angles:Vector3): orient(n,Basis.from_euler(angles)*(rest[n] as Transform3D).basis)
func aim(n:String,child:String,dir:Vector3):
 var ref:Vector3=(rest[child].origin-rest[n].origin).normalized();orient(n,Basis(Quaternion(ref,dir.normalized()))*(rest[n] as Transform3D).basis)
func solve(a:String,b:String,c:String,end:Vector3,pole:Vector3):
 var start:=frame(a).origin;var ray:=start.direction_to(end);var la:float=rest[a].origin.distance_to(rest[b].origin);var lb:float=rest[b].origin.distance_to(rest[c].origin)
 var d:=clampf(start.distance_to(end),absf(la-lb)+.0001,la+lb-.0001);var along:=(la*la-lb*lb+d*d)/(2*d)
 var pivot:=start+ray*along+(pole-ray*ray.dot(pole)).normalized()*sqrt(maxf(0,la*la-along*along));aim(a,b,pivot-start);aim(b,c,end-frame(b).origin)
func sample_gait(tag:String)->Vector3:
 var t:=fposmod(walk_phase,1.)*60.;var i:=int(t);var key:='foot_'+tag.to_lower();var a:Array=gait[i][key];var b:Array=gait[i+1][key]
 return Vector3(a[0],a[2],-a[1]).lerp(Vector3(b[0],b[2],-b[1]),t-i)
func pose(direction:Vector3,_stride:float,_phase:float,style:String,t:float,dodge:float,_charge:float,_sauce:bool):
 if not sk:return
 # A local contact hold skips calls to pose(). Traverse the missing follow-through samples
 # over several frames so the lifted hand does not jump from impact to the left shoulder.
 if style in ['sweep','heavy']:
  slash_sample_tick=minf(t,slash_sample_tick+1.3)
  t=slash_sample_tick
 var desired_yaw:=atan2(direction.x,direction.z)
 var turn_limit:=.26
 if CURVES.has(style):
  var contact_tick:float={"sweep":8.,"thrust":4.,"double":5.,"heavy":13.,"sauce1":7.,"sauce2":4.,"sauce3":11.,"wave":4.}[style]
  turn_limit=maxf(turn_limit,absf(angle_difference(rotation.y,desired_yaw))/maxf(1.,contact_tick-t))
 rotation.y=rotate_toward(rotation.y,desired_yaw,turn_limit)
 var pos:=global_position;var ds:=0. if last_pos==Vector3.INF else minf(last_pos.distance_to(pos),.14);last_pos=pos
 # Accumulate real travel. A short pursuit yields transfer through the ankle, not a new five-frame step.
 var finish_swing:=.014*walk_mix if ds<.0001 and walk_mix>.05 else 0.
 walk_phase=fposmod(walk_phase+ds/1.22+finish_swing,1.)
 walk_mix=move_toward(walk_mix,clampf(ds/.048,0,1),.095 if ds>.001 else .046)
 var p:=PackedFloat32Array(LOW)
 if CURVES.has(style):
  p=curve(CURVES[style],t)
  if t<blend_ticks:p=bridge(p,t,blend_ticks)
 elif style=='return':
  var pre:PackedFloat32Array=EXIT.get(last_attack,CURVES["sauce2"][0] if last_attack=="sauce1" else CURVES["sauce3"][3] if last_attack=="sauce2" else EXIT.heavy);var pivot:=blend_ticks*(.28 if last_attack!='heavy' else .38)
  p=bridge(pre,t,pivot) if t<pivot else inter(pre,PackedFloat32Array(LOW),smoothstep(pivot,blend_ticks,t))
 elif style in ['hurt','dodge']:
  p=bridge(PackedFloat32Array(LOW),t,8.);p[3]-=.05*sin(PI*clampf(t/13.,0,1))
 elif style=="charge":
  var windup:=PackedFloat32Array(CURVES.wave[0])
  windup[1]-=20.*_charge
  windup[3]+=.18*_charge
  windup[4]+=30.*_charge
  windup[5]-=11.*_charge
  windup[7]-=.035*_charge
  windup[8]+=.055*_charge
  p=bridge(windup,t,22.)
 if style=="idle":
  breath_time+=1./60.
  p=bridge(p,t,8.) if t<8. else p
  p[3]+=.0035*sin(breath_time*2.15);p[4]+=.45*sin(breath_time*2.15-.30)
 var duck:=sin(PI*clampf(dodge,0,1)) if dodge>=0 else 0.;var shift:=p[6];var twist:=deg_to_rad(p[5]);var cycle:=TAU*walk_phase
 for j in range(1,p.size()):pose_velocity[j]=p[j]-current_pose[j]
 current_pose=p
 var pelvis:Transform3D=rest.Pelvis
 var reload_amt:=0.
 var push_amt:=0.
 var brake:=0.
 if style=="double":
  reload_amt=smoothstep(7.,9.,t)*(1.-smoothstep(10.,12.,t))
  push_amt=smoothstep(10.,12.,t)*(1.-smoothstep(16.,24.,t))
 if style=="heavy":brake=smoothstep(13.,20.,t)*(1.-smoothstep(22.,36.,t))
 if style=="sauce3":brake=smoothstep(11.,18.,t)*(1.-smoothstep(21.,33.,t))
 var load_goal:=0.
 if style=="charge":load_goal=(.16+.84*_charge)*smoothstep(0.,18.,t)
 elif style=="wave":load_goal=.68*smoothstep(5.,10.,t)*(1.-smoothstep(13.,22.,t))
 knee_load=move_toward(knee_load,load_goal,.14 if style=="wave" else .085)
 var dip:=.065*push_amt+.105*brake+.021+absf(shift)*.27+duck*.13+walk_mix*(.018+.015*cos(2*cycle))
 dip+=.205*knee_load
 sk.set_bone_pose_position(ids.Pelvis,pelvis.origin+Vector3(walk_mix*.014*sin(cycle)-shift*.12-.045*knee_load,-dip,shift*.50+.105*push_amt-.062*reload_amt+.038*brake-.085*knee_load))
 turn('Pelvis',Vector3(0,twist*.28+walk_mix*.065*cos(cycle),walk_mix*.035*sin(cycle)))
 turn('Spine',Vector3(shift*.50+duck*.20,twist*.65,0));turn('Chest',Vector3(shift*1.72+duck*.34+.17*push_amt-.105*reload_amt+.10*brake,twist,shift*.16));turn('Head',Vector3(-.02,twist*.31,0))
 for tag in ['L','R']:
  var s:=1. if tag=='L' else -1.;var foot:=sample_gait(tag);var ankle:Vector3=rest['Foot'+tag].origin
  ankle.x=lerpf(s*.13,s*.102,walk_mix);ankle.z+=s*p[8]+walk_mix*(foot.z*.78-s*p[8]);if tag=="L":ankle.z+=.052*push_amt
  if tag=="L" and step_needed and style=="thrust":
   var foot_lead:=smoothstep(0.,3.,t)*(1.-smoothstep(7.,15.,t))
   ankle.z+=.17*foot_lead
   ankle.y+=.055*sin(PI*smoothstep(0.,4.,t))
   if calibrated:
    var lift_early:=smoothstep(0.,1.,t)*(1.-smoothstep(2.,4.,t))
    ankle.z+=.065*lift_early
    ankle.y+=.055*lift_early
  ankle.y+=walk_mix*maxf(0.,foot.y-.101)*.77
  solve('Thigh'+tag,'Shin'+tag,'Foot'+tag,ankle,Vector3(.10*s,0,1));var heel:=walk_mix*clampf((.08-foot.z)*2.1,0,.59)+maxf(0,shift)*(.95 if tag=='R' else 0.)
  if tag=="R":heel+=.12*push_amt
  turn('Foot'+tag,Vector3(heel,0,0));turn('Toe'+tag,Vector3(heel*.32,0,0))
  # Correct only the measured outsole's vertical intersection. Horizontal freedom and step phase are preserved.
  var lift:=clampf(.001-floor_clearance(tag),0.,.032)
  if lift>.0001:
   solve('Thigh'+tag,'Shin'+tag,'Foot'+tag,ankle+Vector3.UP*lift,Vector3(.10*s,0,1))
   turn('Foot'+tag,Vector3(heel,0,0));turn('Toe'+tag,Vector3(heel*.32,0,0))
 var prev_support:=planted
 planted=('L' if sample_gait('L').y<sample_gait('R').y else 'R') if walk_mix>.12 else ('L' if p[6]>=0 else 'R')
 var sole:=to_global(frame('Toe'+planted).origin)
 support_slip=sole.distance_to(anchor) if planted==prev_support else 0.;anchor=sole;support_age=support_age+1 if planted==prev_support else 1
 var yaw:=deg_to_rad(p[1]);var el:=deg_to_rad(p[4]);var axis:=Vector3(sin(yaw)*cos(el),sin(el),cos(yaw)*cos(el));var right:=Vector3.UP.cross(axis).normalized();var axes:=Basis(right,axis.cross(right),axis)
 var middle:=Vector3(p[7],p[3]-.07*duck+.012*walk_mix*sin(cycle*2.),p[2]+shift*.58);var org:=middle-axes*((REAR+FRONT)*.5)
 if calibrated and style in ["thrust","double"] and contact_point==Vector3.INF:
  var weight:=smoothstep(2.,5.,t)*(1.-smoothstep(7.,12.,t)) if style=="thrust" else smoothstep(3.,5.,t)*(1.-smoothstep(6.,8.,t))+smoothstep(10.,12.,t)*(1.-smoothstep(15.,21.,t))
  # A missed thrust teaches the same axial endpoint as a grazing one.
  org.z=lerpf(org.z,MuyeReach.visible_reach(true,false)-(axes*TIP).z,weight)
 # Bring the nib onto the already resolved contact for the delivery frames only.
 var contact_mix:=0.0
 if contact_point!=Vector3.INF and style in ["thrust","double"]:
  var weight:=0.
  if style=="thrust":weight=1.-smoothstep(7.,13.,t)
  elif contact_strike==1:weight=1.-smoothstep(6.,8.,t)
  else:weight=1.-smoothstep(15.,22.,t)
  contact_mix=weight
  org=org.lerp(to_local(contact_point)-axes*TIP,weight)
 # Keep the two wrists in front of the rotated jacket while the free tip trails the hip.
 var chest_yaw:=Basis(Vector3.UP,twist)
 var forward:=chest_yaw.z
 var chest_origin:=frame('Chest').origin
 for tag in ['R','L']:
  var s:=1. if tag=='L' else -1.
  turn('Clav'+tag,Vector3(0,twist-.10*s,0))
 # Pitch the stroke from the feasible grip towards the visible crust. At close range
 # contact is along the loaf rather than pulling both hands through the jacket.
 if contact_mix>0.:
  var reachable:=middle
  reachable+=forward*maxf(0.,.23-(reachable-chest_origin).dot(forward))
  reachable.y=maxf(reachable.y,chest_origin.y-.14)
  var to_crust:=reachable.direction_to(to_local(contact_point))
  if axis.dot(to_crust)>.78:
   axis=axis.slerp(to_crust,contact_mix).normalized()
   right=Vector3.UP.cross(axis).normalized()
   axes=Basis(right,axis.cross(right),axis)
   org=org.lerp(to_local(contact_point)-axes*TIP,contact_mix)
 for iteration in 10:
  for tag in ['R','L']:
   var s:=1. if tag=='L' else -1.
   var grip:=org+axes*grip_socket(tag)
   var shoulder:=frame('Upper'+tag).origin
   var wrist:=grip-palm_rotation(axis,axes,grip,shoulder,chest_yaw,s)*cup_offset(s)
   var front_gap:=maxf(0.,.155-(wrist-chest_origin).dot(forward))
   org+=forward*front_gap
   var ray:=wrist+forward*front_gap-shoulder
   var reach:float=rest['Upper'+tag].origin.distance_to(rest['Fore'+tag].origin)+rest['Fore'+tag].origin.distance_to(rest['Palm'+tag].origin)-.002
   if ray.length()>reach:org-=ray.normalized()*(ray.length()-reach)
 loaf.transform=Transform3D(axes,org)
 for tag in ['R','L']:
  var s:=1. if tag=='L' else -1.
  var grip:=org+axes*grip_socket(tag)
  var hand_basis:=palm_rotation(axis,axes,grip,frame('Upper'+tag).origin,chest_yaw,s)
  var wrist:=grip-hand_basis*cup_offset(s)
  var pole:=chest_yaw*Vector3(s*.85,-.85,.40)
  solve('Upper'+tag,'Fore'+tag,'Palm'+tag,wrist,pole)
  # Forearm roll follows the hand up to the wrist seam. All five digits are rigid.
  var fore_ref:Vector3=rest['Fore'+tag].origin.direction_to(rest['Palm'+tag].origin)
  var fore_now:=frame('Fore'+tag).origin.direction_to(frame('Palm'+tag).origin)
  var sleeve_twist:=Basis(Quaternion(hand_basis*fore_ref,fore_now))*hand_basis
  orient('Fore'+tag,sleeve_twist*(rest['Fore'+tag] as Transform3D).basis)
  orient('Palm'+tag,hand_basis*(rest['Palm'+tag] as Transform3D).basis)
  grip_centres[tag]=frame('Palm'+tag).origin+hand_basis*cup_offset(s)
 for n in joints:joints[n].transform=frame(n)
func grip_socket(tag:String)->Vector3:
 return FRONT if tag=="R" else REAR
func cup_offset(side:float)->Vector3:
 return Vector3(-side*.038,-.052,.047 if side<0. else .043)
func palm_rotation(axis:Vector3,axes:Basis,grip:Vector3,shoulder:Vector3,chest:Basis,side:float)->Basis:
 var approach:=grip-(shoulder+chest*Vector3(side*.15,-.22,.055))
 var radial:=(approach.slide(axis)+axes.y*.035).normalized()
 if radial.length_squared()<.9:radial=axes.y
 var distal:=radial.rotated(axis,-side*atan2(cup_offset(side).z,.052))
 var width:Vector3=-side*axis
 var thickness:=width.cross(-distal)
 return Basis(width,-distal,thickness).orthonormalized()
func floor_clearance(tag:String)->float:
 var deform:Dictionary={}
 var low:=INF
 for data in sole_samples[tag]:
  var v:Array=data[0];var q:=Vector3(v[0],v[1],v[2]);var height:=0.
  for n in data[1]:
   if not deform.has(n):deform[n]=frame(n)*(rest[n] as Transform3D).affine_inverse()
   height+=(deform[n]*q).y*float(data[1][n])
  low=minf(low,height)
 return low
func keep_planted_during_hold():pass
func launch_point()->Vector3:
 return to_global(frame("Chest").origin+Vector3(.23,.67,-.43))
func weapon_tip()->Vector3:return loaf.to_global(TIP)
func grip_errors()->Array:return [grip_centres.R.distance_to(loaf.transform*grip_socket("R")),grip_centres.L.distance_to(loaf.transform*grip_socket("L"))]
func foot_point(side:String)->Vector3:return to_global(frame('Toe'+side).origin)
func set_silhouette(on:bool):
 for m in silhouette_subjects:m.material_override=dark if on else null
 loaf.visible=not on
