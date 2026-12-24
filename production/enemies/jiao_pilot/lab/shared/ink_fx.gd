extends Node3D
## All positions are authoritative facts supplied by the trial. This painter only reads them.

const PIGMENT = preload("res://shared/ink/pigment.gdshader")
const DURATIONS = {"contact":0.16,"explosion":0.33,"cast":0.50,"dodge":0.22}
const DRY := Color("#30454a")
const RICE := Color("#f6e7c4")
const JADE := Color("#82b79e")
const RUBY := Color("#a04737")
const SAUCE := Color("#dd7951")
const YOLK := Color("#e7b561")
const CRUST := Color("#af762f")
const FLOUR := Color("#ffedbf")

var fields: Dictionary = {}
var flashes: Array[Dictionary] = []
var cache: Dictionary = {}
var local_frozen := false
var stroke:Dictionary={}
var calibrated := true
var stroke_origin := Vector3.ZERO
var recovery: Array[Dictionary]=[]
var presentation_events:Array[Dictionary]=[]

func _receipt(kind:String, fact:Dictionary) -> void:
	presentation_events.append({"kind":kind,"action":fact.action,"strike":fact.strike,"source":fact.get("source",fact.get("style","")),"fact":fact.id,"world":fact.world})
	if presentation_events.size()>256: presentation_events.pop_front()

func open_stroke(brush:String, fact:Dictionary, before:Transform3D, closing_tick:int) -> void:
	_lift_brush()
	var mark:=_make_mesh_painter("Bread_"+brush)
	var follow_through:=7 if brush=="heavy" else (4 if brush=="sweep" else 0)
	stroke={"node":mark,"brush":brush,"fact":fact,"closing":closing_tick,"end":closing_tick+follow_through,"samples":[before]}
	_receipt("stroke_open",fact)

func cancel_stroke(fact:Dictionary, tail_time := 0.) -> void:
	_lift_brush(tail_time)
	_receipt("stroke_cancel",fact)

func _lift_brush(tail_time := 0.) -> void:
	if stroke.is_empty(): return
	if tail_time <= 0. and str(stroke.brush).begins_with("thrust"):
		stroke.node.hide()
	var fade_time := .066 if str(stroke.brush).begins_with("thrust") else .115
	recovery.append({"node":stroke.node,"age":0.,"opacity":stroke.get("opacity",1.),"life":fade_time + tail_time})
	stroke={}

func paint_motion(transform_now:Transform3D, action_id:int, local_tick:int, world_tick:int) -> void:
	if stroke.is_empty(): return
	if stroke.fact.action!=action_id or local_tick>=int(stroke.end):
		_lift_brush()
		return
	var samples:Array=stroke.samples
	samples.append(transform_now)
	var sheet:=Sheet.new()
	var jab:=str(stroke.brush).begins_with("thrust")
	var wet:=str(stroke.brush).begins_with("sauce")
	if calibrated and not wet and not jab:
		# Keep the broad ribbon through contact. Let only the wash carry upward.
		var tail:=smoothstep(float(stroke.closing)-1.,float(stroke.end)-1.,float(local_tick))
		stroke.opacity=lerpf(1.,.18,tail)
	else:
		stroke.opacity=1.
	stroke.node.material_override.set_shader_parameter("opacity",stroke.opacity)
	var weight:=1.32 if str(stroke.brush).ends_with("heavy") else 1.
	# The bristles follow actual loaf sockets; each lane picks up its own load of paint.
	# Between physics samples interpolate rotation, so the outside of a sweep is curved.
	var lanes: Array = [[1.26,.057,DRY],[1.21,.105,RUBY if wet else CRUST],[1.17,.068,SAUCE if wet else YOLK],[1.13,.028,FLOUR],[1.03,.033,RUBY if wet else JADE],[.88,.016,SAUCE if wet else DRY]]
	if jab:
		# Split the nib before it reaches the crust tip. Independent lengths and
		# weights leave paper visible between the strands of dry pigment.
		if stroke.brush=="thrust2":
			lanes=[[1.07,.017,Color("#374a498f")],[.96,.024,Color("#c59a60ae")],[.89,.010,Color("#eee0b5aa")],[.72,.009,Color("#4d615ba3")]]
		else:
			lanes=[[1.11,.016,Color("#45585491")],[1.00,.020,Color("#d8b77baf")],[.78,.010,Color("#eee0b5af")]]
	if not wet:
		if jab:
			lanes=[[1.245,.018,Color("#beac80c9")],[1.19,.009,Color("#f0e4c8ca")]]
		else:
			var heavy:bool=stroke.brush=="heavy"
			if samples.size()>(8 if heavy else 6):samples.pop_front()
			paint_slash(sheet,samples,heavy)
			lanes=[]
	for n in lanes.size():
		var lane:Array=lanes[n]
		var path:=PackedVector3Array()
		var travel:=0.
		for i in range(1,samples.size()):
			var a:Transform3D=samples[i-1]
			var b:Transform3D=samples[i]
			var local:=Vector3(0,.045+(.07 if jab else .0),float(lane[0]))
			# Stagger the axial nibs vertically. The second thrust travels below the first.
			if jab: local.y+=float(n)*.026+.017
			for j in range(1 if i>1 else 0,7):
				var u:=j/6.
				var socket:=a.interpolate_with(b,u)*local
				if not path.is_empty(): travel+=path[-1].distance_to(socket)
				path.append(socket)
		if travel<.015: continue
		var pressure:=clampf(travel*2.5,.35,1.25)
		if wet:sheet.strip(path,float(lane[1])*weight*pressure,lane[2],0.,jab,.52)
		elif jab:
			var first:=path.size()-2
			while first>0 and path[first].distance_to(path[-1])<.11:first-=1
			sheet.strip(path.slice(first),float(lane[1]),lane[2],0.,true,.87)
		else:
			var split:=clampi(roundi(path.size()*(.56+.09*n)),2,path.size()-1)
			sheet.strip(path.slice(0,split),float(lane[1])*weight*pressure,lane[2],0.,false,.82)
			if split+3<path.size():sheet.strip(path.slice(split+2),float(lane[1])*.50,lane[2],0.,false,.98)
	if wet:
		# A translucent tomato wash covers the swept bread; the seeds below
		# hang from the outside of the moving brush at unequal intervals.
		if samples.size()>6:samples.pop_front()
		paint_slash(sheet,samples,stroke.brush=="sauce_heavy",true)
		# Wet glaze drags behind the outer third, stretches under gravity and
		# pinches off. The points of attachment travel with the real swept surface.
		var first:Transform3D=samples[0]
		var last:Transform3D=samples[-1]
		for n in 3:
			var attach:=Vector3(0,.0,.85+n*.14)
			var here:=last*attach
			var old:=first*attach
			var draw:=(here-old).limit_length(.52)
			if draw.length()<.07: continue
			var tip:=here-draw*(.40+.15*n)+Vector3.DOWN*(.10+.04*n)
			sheet.quill(here,tip,Vector3.DOWN*.045,.044-.006*n,RUBY,0.,true)
			sheet.bulb(tip+Vector3.DOWN*.019,Vector3(.028,.036,.028),SAUCE if n==1 else RUBY)
	if sheet.points.size()>0:
		stroke.node.mesh=sheet.bake()
		stroke.node.visible=true
		var sampled:Dictionary=stroke.fact.duplicate()
		sampled.world=world_tick
		_receipt("stroke_sample",sampled)

func paint_slash(sheet:Sheet,samples:Array,heavy:bool,glazed:=false)->void:
	# Paint the surface swept by the outer length of the loaf. Its width
	# follows the weapon axis even where the rising cut goes nearly vertical.
	var frames:Array[Transform3D]=[]
	var length_along:=PackedFloat32Array()
	var distance:=0.
	var last_tip:Vector3=samples[0]*Vector3(0,.04,1.27)
	for i in range(1,samples.size()):
		var previous:Transform3D=samples[i-1]
		for j in range(0 if i==1 else 1,7):
			var pose:=previous.interpolate_with(samples[i],j/6.)
			var tip:=pose*Vector3(0,.04,1.27)
			var step:=tip.distance_to(last_tip)
			if frames.size()>0 and step<.001:continue
			distance+=step
			frames.append(pose)
			length_along.append(distance)
			last_tip=tip
	if distance<.025:return
	var width:float=(.46 if heavy else .30)*smoothstep(0.,.58,distance)
	# A translucent wash from just beyond the forward hand up to the bright tip ribbon.
	var previous_base:=-1
	for i in frames.size():
		var u:=length_along[i]/distance
		var load:=sin(PI*u)*smoothstep(.02,.42,distance)
		var base:=sheet.points.size()
		for station in 4:
			var axial:float=[.32,.54,.87,1.25][station]
			var tone:=Color("#cbb78f")
			tone.a=load*float([.012,.16,.32,.21][station])*(1.12 if heavy else 1.)
			sheet.vertex(frames[i]*Vector3(0,.039,axial),tone,Vector2(u,station/3.),4.)
			if previous_base>=0 and station>0:
				var left:=previous_base+station-1
				var right:=base+station-1
				sheet.index.append_array(PackedInt32Array([left,left+1,right,right,left+1,right+1]))
		previous_base=base
	for lane in 3:
		var prev:=-1
		for i in frames.size():
			var u:=length_along[i]/distance
			var end_break:=u>.73 and u<.80
			if (lane==2 and (end_break or u<.16)) or (heavy and lane==1 and u>.82 and u<.90):
				prev=-1
				continue
			var pressure:=pow(maxf(.002,sin(PI*u)),.67)
			var broad:=width*pressure*(.96+.055*sin(19.*u))
			var outer:=1.272-.018*sin(u*9.)
			var inner:=outer-broad
			var color:=Color("#c1a475dc")
			if lane==1:
				outer-=broad*.16
				inner=outer-broad*.36
				color=Color("#d6bd89e0")
			elif lane==2:
				inner=outer-broad*.088
				color=Color("#f5e8c9ee")
			if glazed:color=[Color("#ad634fb3"),Color("#d78c5fb8"),Color("#f7d79ecb")][lane]
			var at:=sheet.points.size()
			var medium:=4.0 if lane==0 else 0.0
			for edge in 2:
				var p:=frames[i]*Vector3(0,.046+.002*lane,inner if edge==0 else outer)
				if calibrated:
					var offset:=Vector2(p.x-stroke_origin.x,p.z-stroke_origin.z).limit_length(MuyeReach.visible_reach(false,heavy))
					p.x=stroke_origin.x+offset.x
					p.z=stroke_origin.z+offset.y
				sheet.vertex(p,color,Vector2(u,float(edge)),medium)
			if prev>=0:sheet.index.append_array(PackedInt32Array([prev,prev+1,at,at,prev+1,at+1]))
			prev=at

func paint_contact(fact:Dictionary, style:String, origin:Vector3, dir:Vector3, amplitude:float) -> void:
	var source:String=fact.source
	var key:=source
	if source=="melee":
		key=style+("_two" if fact.strike==2 else "")
	var cache_key:="impact_"+key
	if not cache.has(cache_key):
		var s:=Sheet.new()
		_contact_seal(s,key)
		cache[cache_key]=s.bake()
	var stamp:=_make_mesh_painter(cache_key)
	stamp.set_meta("contact_fact",fact.id)
	stamp.mesh=cache[cache_key]
	_place(stamp,origin,dir)
	flashes.append({"node":stamp,"kind":"contact","age":0.,"life":.105 if key=="double" else DURATIONS.contact,"amplitude":.85+.4*amplitude})
	_burst_pose(flashes.back(),0.)
	_receipt("contact",fact)

func _contact_seal(s:Sheet,key:String) -> void:
	# The readable blank in the center leaves a piece of crust visible at contact.
	var jab:=key.begins_with("thrust") or key.begins_with("double")
	if jab or key=="heavy":
		var force:=1.25 if key=="heavy" else (1.05 if key.ends_with("two") else .80)
		for j in (6 if key=="heavy" else 4):
			var side:= -1. if j%2==0 else 1.
			var ray:=Vector3(side*(.14+.051*j),.14+.20*absf(sin(j*1.8+.6)),-.12-.062*(j%3))*force
			s.quill(ray*.14,ray,Vector3(side*.032,.047,0),.026 if j%2 else .042,[Color("#424d4be6"),Color("#74807aaf"),Color("#beaa79cf")][j%3],0.,true)
			if not key.ends_with("two") or j<2:
				s.bulb(ray*1.19,Vector3(.018,.029,.015)*force,[DRY,Color("#bfb390")][j%2])
		if key.ends_with("two"):
			# Draw both pigments on the same taper, giving the liquid an ink lip.
			var stem:=Vector3(.035,.06,-.07)
			var end:=Vector3(.13,.39,-.42)
			s.quill(stem,end,Vector3(.036,.075,0),.058,DRY,0.,true)
			s.quill(stem+Vector3.UP*.009,end,Vector3(.036,.075,0),.034,Color("#f3e4c6e8"),0.,true)
			s.bulb(end*1.10,Vector3(.043,.059,.041),DRY)
			s.bulb(end*1.10+Vector3.UP*.019+Vector3(.014,0,-.012),Vector3(.032,.039,.029),RICE)
		else:s.arc(.25*force,2.03,3.68,.055,.024,Color("#a29e88a8"),.061)
		s.arc(.27*force,3.87,4.53,.060,.012,Color("#ded1add1"),.047)
		return
	if key in ["egg","hot_egg"]:
		for j in range(3):
			var a:=TAU*j/3.
			s.arc(.29,a,a+.91,.07,.039,DRY,.14)
			s.arc(.28,a+.04,a+.87,.083,.03,FLOUR,.14)
		return
	if key=="tomato" or key.begins_with("sauce") or key=="wave":
		for j in range(5):
			var a:=(j-2)*.57
			var end:=Vector3(sin(a)*.49,.1+.16*cos(j),cos(a)*.41)
			s.quill(end*.14,end,Vector3(.02,.12,0),.044,RUBY if j%2 else SAUCE,0.,true)
			s.bulb(end+Vector3.UP*.015,Vector3(.036,.043,.031),RUBY)
		return
	if key=="wind":
		s.arc(.38,-1.9,1.35,.09,.047,DRY,.19)
		s.arc(.35,-1.65,1.28,.12,.026,JADE,.22)
		return
	var heavy:=key=="heavy"
	for j in range(8 if heavy else 4):
		var a:=-1.35+j*(2.65/(7. if heavy else 3.))
		var axis:=Vector3(sin(a),.30+.42*absf(sin(j*2.3)),cos(a))
		s.quill(axis*.09,axis*(.57 if heavy else .35),Vector3(.02,.05,0),.052 if heavy else .037,[DRY,FLOUR,CRUST][j%3],0.,true)


# Each burst is one batched mesh. The second UV distinguishes flat paper,
# painted food volume and two independently turning layers of wind.
class Sheet:
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var layer := PackedVector2Array()
	var color := PackedColorArray()
	var index := PackedInt32Array()

	func vertex(p:Vector3, c:Color, tex:Vector2, tag:float) -> void:
		points.append(p)
		color.append(c)
		uv.append(tex)
		layer.append(Vector2(tag,0))

	func strip(path:PackedVector3Array, width:float, c:Color, tag:=0.0, upright:=false, tip:=0.66) -> void:
		var base := points.size()
		for i in range(path.size()):
			var u := float(i)/(path.size()-1)
			var tangent := (path[mini(i+1,path.size()-1)] - path[maxi(i-1,0)]).normalized()
			var normal := Vector3.UP if upright else Vector3.UP.cross(tangent).normalized()
			if normal.length_squared()<.1: normal=Vector3.RIGHT
			var pressure := pow(maxf(.002,sin(PI*u)),tip) * (0.92+.13*sin(7*u+.5))
			vertex(path[i]-normal*width*pressure,c,Vector2(u,0),tag)
			vertex(path[i]+normal*width*pressure,c,Vector2(u,1),tag)
			if i>0:
				var k:=base+2*i
				index.append_array(PackedInt32Array([k-2,k-1,k,k,k-1,k+1]))

	func arc(radius:float, start:float, finish:float, y:float, width:float, c:Color,
			lift:=0.0, tag:=0.0, offset:=Vector3.ZERO, lobes:=0.0) -> void:
		var line := PackedVector3Array()
		for i in range(29):
			var f := i/28.0
			var a := lerpf(start,finish,f)
			var r := radius*(1.0+.024*sin(3*a+.6)+lobes*cos(a*9+.27))
			line.append(offset+Vector3(sin(a)*r, y+lift*sin(f*PI), cos(a)*r))
		strip(line,width,c,tag)

	func quill(from:Vector3, to:Vector3, bend:Vector3, w:float,c:Color, tag:=0.0, upright:=false) -> void:
		var line:=PackedVector3Array()
		for i in range(13):
			var f:=i/12.0
			line.append(from.lerp(to,f)+bend*sin(f*PI))
		strip(line,w,c,tag,upright)

	func bulb(p:Vector3,r:Vector3,c:Color,egg:=false) -> void:
		var base:=points.size()
		for j in range(13):
			var b := -.5*PI + PI*j/12.
			var taper := 1.0-.23*sin(b) if egg else 1.0
			for i in range(21):
				var a:=TAU*i/20.
				var rr:=1.+(.012 if egg else .045)*cos(5*a)*cos(b)
				var n:=Vector3(cos(b)*sin(a),sin(b),cos(b)*cos(a))
				var shade:=.76+.23*maxf(0,n.dot(Vector3(-.4,.77,.5)))+.055*sin(3*a+b)
				var tone:=Color(c.r*shade,c.g*shade,c.b*shade,c.a)
				vertex(p+Vector3(n.x*r.x*taper*rr,n.y*r.y,n.z*r.z*taper*rr),tone,Vector2(i/20.,j/12.),1.)
				if i>0 and j>0:
					var k:=base+j*21+i
					index.append_array(PackedInt32Array([k-22,k-1,k,k-22,k,k-21]))

	func bake() -> ArrayMesh:
		var mesh:=ArrayMesh.new()
		if points.is_empty(): return mesh
		var arrays: Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=points
		arrays[Mesh.ARRAY_COLOR]=color
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_TEX_UV2]=layer
		arrays[Mesh.ARRAY_INDEX]=index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return mesh


func set_local_frozen(value:bool) -> void:
	local_frozen=value


func burst(kind:String, origin:Vector3, direction:Vector3, power:float=1.0) -> void:
	if not DURATIONS.has(kind): return
	var stamp:=_new_stamp(kind)
	_place(stamp,origin,direction)
	var amplitude:=clampf(power,.35,1.6) if kind=="contact" else 1.0
	flashes.append({"node":stamp,"kind":kind,"age":0.0,"amplitude":amplitude})
	_burst_pose(flashes.back(),0.)


func field(kind:String, id:int, pos:Vector3, direction:Vector3, progress:float, strength:float, sauced:=false) -> void:
	if not fields.has(id):
		fields[id]=_new_stamp(kind)
	var stamp:MeshInstance3D=fields[id]
	_place(stamp,pos,direction)
	var f:=clampf(progress,0.,1.)
	var weight:=clampf(strength,0.,1.)
	var mat:=stamp.material_override as ShaderMaterial
	mat.set_shader_parameter("lifetime",f)
	mat.set_shader_parameter("opacity",1.)
	match kind:
		"wave":
			# Model's outer edge is at local +/-1.0. Match the proposed half-width.
			stamp.scale=Vector3((.45+.4*weight)*1.70,1.+.3*weight,.75+.4*weight)
			stamp.scale.y*= (.65+.70*weight)*(.44+.56*smoothstep(0.,.23,f))*(1.-.40*smoothstep(.70,1.,f))
			mat.set_shader_parameter("opacity",1.-.73*smoothstep(.78,1.,f))
		"charge":
			stamp.scale=Vector3.ONE*(.33+.12*(1.-weight))
			stamp.rotate_y(f*1.45)
			mat.set_shader_parameter("opacity",.40+.54*weight)
		"tornado":
			var fade:=minf(1.,minf(.25+f*48.,.45+(1.-f)*40.))
			mat.set_shader_parameter("opacity",fade)
		"tomato","egg","hot_egg":
			stamp.rotate_z(.16*sin(f*TAU+id*.77))
			var food:=stamp.get_node("Ingredient") as Node3D
			var appear:=smoothstep(0.,.18,f)
			food.global_basis=(Basis(Vector3.UP, .36*sin(f*TAU*.75+id*.39))*Basis(Vector3.BACK,.26*sin(f*PI+id*.31))).scaled(Vector3.ONE*strength*lerpf(.12,1.,appear))
			mat.set_shader_parameter("opacity",appear*.65)
			_flight_brush(stamp,kind,pos,strength,appear,sauced)

func _flight_brush(stamp:MeshInstance3D, kind:String, pos:Vector3, size:float, appear:float, sauced:bool) -> void:
	var wake:MeshInstance3D=stamp.get_node_or_null("FlightHistory")
	if not wake:
		wake=_make_mesh_painter("FlightHistory")
		wake.reparent(stamp)
		wake.top_level=true
		wake.global_transform=Transform3D.IDENTITY
		wake.set_meta("samples",PackedVector3Array())
	var path:PackedVector3Array=wake.get_meta("samples")
	path.append(pos)
	if path.size()>13: path.remove_at(0)
	wake.set_meta("samples",path)
	if path.size()<3: return
	var s:=Sheet.new()
	var shades:Array=[Color("#804e42bb"),Color("#c96b50cd"),Color("#f2be89b8")] if kind=="tomato" else [Color("#5167629a"),Color("#e3d9bcca"),Color("#fff0c8bd")]
	if kind=="hot_egg":shades=[Color("#75423ab8"),Color("#cc7546cf"),Color("#efbc70bf")]
	if sauced:shades[0]=Color("#814b42be")
	var view:=get_viewport().get_camera_3d().global_basis.z
	for lane in 3:
		var base:=s.points.size()
		for i in path.size():
			var u:=float(i)/(path.size()-1)
			var tangent:=path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]
			var normal:=view.cross(tangent).normalized()
			var width:=float([.085,.048,.013][lane])*size*(.045+sin(u*PI*.76))*appear
			var center:=path[i]+normal*float([0.,.016,.047][lane])*size
			var tone:Color=shades[lane]
			tone.a*=smoothstep(0.,.32,u)
			for edge in 2:s.vertex(center+normal*width*(2.*edge-1.),tone,Vector2(u,edge),4.)
			if i>0:
				var n:=base+2*i
				s.index.append_array(PackedInt32Array([n-2,n-1,n,n,n-1,n+1]))
	wake.mesh=s.bake()


func end_field(id:int) -> void:
	if fields.has(id):
		var stamp:MeshInstance3D=fields[id]
		var wake:=stamp.get_node_or_null("FlightHistory") as MeshInstance3D
		if wake:
			wake.reparent(self)
			recovery.append({"node":wake,"age":0.,"life":.105,"opacity":.80})
		stamp.visible=false
		stamp.queue_free()
		fields.erase(id)


func _new_stamp(kind:String) -> MeshInstance3D:
	if not cache.has(kind): cache[kind]=_draw(kind)
	var stamp:=_make_mesh_painter("Ink_"+kind)
	stamp.mesh=cache[kind]
	if kind in ["tomato","egg","hot_egg"]:
		var food:Node3D=load("res://shared/ingredients/"+kind+".glb").instantiate()
		food.name="Ingredient"
		stamp.add_child(food)
	return stamp

func _make_mesh_painter(label:String) -> MeshInstance3D:
	var stamp:=MeshInstance3D.new()
	stamp.name=label
	stamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=PIGMENT
	stamp.material_override=mat
	add_child(stamp)
	return stamp


func _place(stamp:MeshInstance3D, p:Vector3, d:Vector3) -> void:
	stamp.global_position=p
	stamp.rotation=Vector3(0,atan2(d.x,d.z),0)


func _physics_process(delta:float) -> void:
	if not local_frozen:
		for i in range(recovery.size()-1,-1,-1):
			var drying:Dictionary=recovery[i]
			drying.age+=delta
			var f:=float(drying.age)/float(drying.life)
			if f>=1.:
				drying.node.hide()
				drying.node.queue_free()
				recovery.remove_at(i)
			else:
				drying.node.material_override.set_shader_parameter("opacity",drying.opacity*pow(1.-f,1.5))
	for i in range(flashes.size()-1,-1,-1):
		var mark:Dictionary=flashes[i]
		mark.age+=delta
		var f:=float(mark.age)/float(mark.get("life",DURATIONS[mark.kind]))
		if f>=1.:
			mark.node.visible=false
			mark.node.queue_free()
			flashes.remove_at(i)
		else:
			_burst_pose(mark,f)


func _burst_pose(mark:Dictionary,f:float) -> void:
	var node:MeshInstance3D=mark.node
	var scale_factor:float=1.
	if mark.kind in ["cast","contact","explosion","dodge"]:
		scale_factor=lerpf(.43 if mark.kind=="contact" else .48,1.15,1.-pow(1.-f,2.))
	else:
		scale_factor=lerpf(.95,1.04,f)
	node.scale=Vector3.ONE*scale_factor*float(mark.amplitude)
	var mat:=node.material_override as ShaderMaterial
	mat.set_shader_parameter("opacity",1.-smoothstep(.30,1.,f))
	mat.set_shader_parameter("lifetime",f)


func _draw(kind:String) -> ArrayMesh:
	var s:=Sheet.new()
	match kind:
		"explosion": _explosion(s)
		"cast","dodge","charge": _gesture(s,kind)
		"wave": _wave(s)
		"tornado": _wind(s)
		"tomato","egg","hot_egg": _food(s,kind)
	return s.bake()


func _explosion(s:Sheet) -> void:
	for k in 4:
		var a:=TAU*k/4.+.11
		s.arc(1.14,a,a+1.21,.095,.075,DRY,.034,0.,Vector3.ZERO,.042)
		s.arc(1.11,a+.06,a+1.21,.111,.035,SAUCE,.032,0.,Vector3.ZERO,.045)
	for i in 10:
		var a:=TAU*i/10. + .17*sin(2.7*i)
		var radius:=.63+.31*absf(sin(i*2.))
		var axis:=Vector3(sin(a),.35+.41*absf(cos(1.9*i)),cos(a))
		var center:=Vector3.UP*.29
		s.quill(center+axis*.09,center+axis*radius,Vector3(.021,.035,0),.057,[YOLK,SAUCE,RUBY,RICE][i%4],0.,true)


func _gesture(s:Sheet,kind:String) -> void:
	if kind=="dodge":
		for i in range(4):
			var x:=(i-1.5)*.10
			s.quill(Vector3(x,.05,-.07),Vector3(x*1.45,.026,-.83+.07*(i%2)),Vector3(.03,.05,0),
				.023,[JADE,RICE,DRY,RICE][i])
		return
	var charging:=kind=="charge"
	for j in range(3):
		var a:=TAU*j/3.
		s.arc(.72 if charging else 1.05,a,a+1.63,.075,.041,RUBY if charging else DRY,.035)
		s.arc(.70 if charging else 1.03,a+.1,a+1.58,.091,.017,YOLK if charging else JADE,.035)
		if not charging: s.arc(.76,a+.31,a+1.43,.16,.021,RICE,.11)


func _wave(s:Sheet) -> void:
	# Rising, turning crest. The dark underside folds under the flour-lit lip.
	var previous:=-1
	for i in 41:
		var x:=(i-20)/20.
		var envelope:=pow(maxf(0.,1.-x*x),.65)
		var h:=envelope*(.61+.17*sin(5.*x+.8))+.035
		var nose:=.42*envelope
		var base:=s.points.size()
		for j in 6:
			var v:=j/5.
			var p:=Vector3(x,h*sin(v*1.94)+.04,nose-.43+v*.48+.12*sin(PI*v))
			var tone:Color=[Color("#683d3980"),Color("#934b3aba"),Color("#b9553acb"),Color("#cf7444d0"),Color("#e4ab68e6"),Color("#fff0c8ed")][j]
			s.vertex(p,tone,Vector2(i/40.,v),4.)
			if previous>=0 and j>0:
				var n:=base+j
				var m:=previous+j
				s.index.append_array(PackedInt32Array([m-1,m,n-1,n-1,m,n]))
		previous=base
	for j in 5:
		var x:=(j-2)*.35
		var end:=Vector3(x*1.14,.48+.22*cos(2.4*j),.34-.22*x*x)
		s.quill(end-Vector3(.11,.30,.28),end,Vector3(.08,.06,-.10),.035,YOLK)
		s.bulb(end+Vector3(.045,.08,.07),Vector3(.030,.047,.027),SAUCE)
	# The bow has a dark wet rim, a scalloped meniscus and three backward-running streaks.
	for j in range(3):
		var path:=PackedVector3Array()
		for i in range(31):
			var u:=(i-15)/15.
			path.append(Vector3(u*(1.-j*.065),.09+.07*(1.-u*u)+.022*j,
				.49*(1.-u*u)-.18*j+.036*sin(10*u+.4*j)))
		s.strip(path,[.125,.076,.025][j],[RUBY,SAUCE,YOLK][j])
	for i in range(5):
		var x:=(i-2)*.35
		s.quill(Vector3(x,.12,.27-.2*x*x),Vector3(x*1.16,.04,-.23-.13*(i%2)),
			Vector3(.047,.07,0),.045,RUBY if i%2 else SAUCE)


func _wind(s:Sheet) -> void:
	var radius:=2.21
	for j in range(4):
		var a:=TAU*j/4.
		s.arc(radius*.99,a+.12,a+1.31,.057,.031,Color("#829e8dc4"))
		s.arc(radius*.985,a+.16,a+.77,.071,.013,RICE)
	# Directional nose at ground level remains fixed while inner vortex lines orbit.
	s.quill(Vector3(-.18,.075,1.96),Vector3(0,.075,2.17),Vector3(.02,0,0),.035,JADE)
	s.quill(Vector3(.18,.075,1.96),Vector3(0,.075,2.17),Vector3(-.02,0,0),.035,JADE)
	for j in range(5):
		var line:=PackedVector3Array()
		for k in range(32):
			var u:=k/31.
			var a:=j*1.83+u*3.35
			var r:=.34+u*(.66+.12*(j%3))
			line.append(Vector3(r*sin(a),.12+j*.16+u*.90,r*cos(a)))
		s.strip(line,.041 if j%2 else .079,[Color("#3e6b669f"),Color("#d3dfc2c9"),Color("#90b7a8ba")][j%3],2.,true)
		# A husk of dry lines follows one edge, leaving the center open.
		for k in line.size(): line[k]+=Vector3.UP*(.049+.018*sin(k*.22))
		s.strip(line,.012 if j%2 else .019,[DRY,RICE,JADE][j%3],2.,true)
	for j in range(9):
		var a:=j*2.399
		var r:=.54+.61*fmod(j*.73,1.)
		var p:=Vector3(sin(a)*r,.24+fmod(j*.63,1.05),cos(a)*r)
		var tip:=p+Vector3(cos(a)*.21,.09,-sin(a)*.21)
		s.quill(p,tip,Vector3(.012,.032,0),.041,[JADE,YOLK,Color("#587b5c")][j%3],3.)
		s.quill(p+Vector3.UP*.004,tip+Vector3.UP*.004,Vector3(.009,.026,0),.008,DRY,3.)


func _food(s:Sheet,kind:String) -> void:
	var tomato:=kind=="tomato"
	var hot:=kind=="hot_egg"
	if hot:
		s.quill(Vector3(-.011,.09,-.041),Vector3(.02,.16,-.21),Vector3(-.038,.043,0),
			.043,SAUCE,0.,true)
	var tail_color:=RUBY if tomato or hot else JADE
	s.quill(Vector3(.018,-.018,-.055),Vector3(.015,-.04,-.41),Vector3(-.032,.017,0),.027,tail_color)
	s.quill(Vector3(.043,-.014,-.085),Vector3(.033,-.012,-.30),Vector3(.027,.01,0),.009,RICE)
