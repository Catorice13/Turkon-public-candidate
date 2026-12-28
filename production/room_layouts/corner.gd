extends CanvasLayer
## Same world, same actors, same camera. Only the architecture and sky differ.
## Render the second view only while the camera passes the corner.
const Frame = preload("res://combat/party_frame.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const Mirror = preload("../morning_room/view/mirror.gd")
const See = preload("../mall_room/see_through/see_through.gd")
const Riser = preload("../mall_room/rules/riser.gd")
const Shape = preload("../morning_room/view/shape.gd")
const PLACE := 1<<9
const SHOPS := 1<<13
const QUAY := 1<<14
const WATER := 1<<15
const HALL := SHOPS|PLACE|See.MIRROR_LAYER
const DAWN := QUAY|WATER|Mirror.TWIN
const PANE_RADIUS := .46*Frame.SIZE_CALM
const MIN_TRAVEL := 6.3 # Metres of camera travel, including both glass wings.
var progress := 0.
var window:=SubViewport.new()
var eye:=Camera3D.new()
var pane:=TextureRect.new()
var paint:=ShaderMaterial.new()
var stone:=Node3D.new()
var _stairs:Riser
var _corner:Vector3
var _direction:float
var _axis:Vector3
var _travel:float
var _edge:float
var _view_size:Vector2
var _sun:Array[DirectionalLight3D]=[]
var _energy:Array[float]=[]
var _pitch:=0.


func setup(market:Node3D,mall:Node3D,stairs:Riser,sky:Environment) -> void:
	_stairs=stairs
	layer=-1
	add_child(window)
	window.render_target_update_mode=SubViewport.UPDATE_DISABLED
	window.add_child(eye)
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.environment=sky
	add_child(pane)
	pane.texture=window.get_texture()
	pane.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pane.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pane.hide()
	paint.shader=preload("corner.gdshader")
	_axis=Vector3(stairs.way.x,0,stairs.way.y)
	_direction=signf(_axis.dot(Frame.right()))
	# On the shortest flights the first pane extends over the lower apron.
	# Leave room for the follow camera to catch up before the top landing.
	_travel=maxf(MIN_TRAVEL,stairs.length*.82)
	var mid:=stairs.place(minf(stairs.length*.5,stairs.length-Riser.RUNOUT-_travel*.5),0.)
	_corner=Vector3(mid.x,stairs.b_height*.5+1.65,mid.y)
	# Place the bay once, allowing for the off-centre exploration framing.
	_corner+=Frame.right()*PartyCamera.CALM_OFFSET.x+Frame.ahead()*sin(Frame.PITCH_CALM)*PartyCamera.CALM_OFFSET.y
	paint.set_shader_parameter("direction",_direction)
	pane.material=paint
	market.add_child(stone)
	# The market root already rides at top_height - elevation.
	stone.position.y=-stairs.b_height
	_build_steps(market,mall._risers[0])
	_layers(market,true)
	_layers(mall,false)
	for probe:ReflectionProbe in mall._probes:
		probe.reflection_mask|=SHOPS
	market.weather.mirror.eye.cull_mask|=QUAY


func _layers(root:Node3D,dawn:bool) -> void:
	for mesh:GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		if mesh.layers & (Mirror.TWIN|See.MIRROR_LAYER):
			continue
		if dawn:
			mesh.layers=QUAY if mesh.layers&1 else WATER
		else:
			mesh.layers=(mesh.layers&PLACE)|SHOPS
	for light:Light3D in root.find_children("*","Light3D",true,false):
		var other:=HALL if dawn else DAWN
		light.light_cull_mask &= ~other
		if "shadow_caster_mask" in light:
			light.shadow_caster_mask &= ~other
		if light is DirectionalLight3D:
			# Only the shared cast needs a gradual key change.
			var key:=light.duplicate() as DirectionalLight3D
			key.shadow_enabled=false
			key.light_volumetric_fog_energy=0.
			key.light_cull_mask=1|Mirror.REAL
			key.hide()
			light.add_child(key)
			key.basis=Basis.IDENTITY
			_sun.append(key)
			_energy.append(key.light_energy*(1. if dawn else -1.))


func _build_steps(market:Node3D,view:Node3D) -> void:
	var s:=Riser.PITCH
	var half:=_stairs.link.width*.5
	var step:=Shape.new()
	var width:=2.*(half-Riser.RAIL)+.055
	for i in 3:
		var at:=Transform3D(Basis.IDENTITY,Vector3(width*(i-1)/3.,-.36,0))
		step.block(at,Vector3(width/3.-.004,.36,s-.005),.013,market.RIM.darkened(.05*(i%2)))
	var tread:=MultiMeshInstance3D.new()
	tread.multimesh=MultiMesh.new()
	tread.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	tread.multimesh.mesh=step.mesh()
	tread.material_override=market._solid
	tread.multimesh.instance_count=ceili(_stairs.length/s)+1
	tread.multimesh.custom_aabb=view._treads[1.].custom_aabb
	stone.add_child(tread)
	var base:=Shape.new()
	var yaw:=atan2(_stairs.way.x,_stairs.way.y)
	var frame:=Basis(Vector3.UP,yaw)
	var start:float=-_stairs.from
	var end:float=_stairs.link.length()+start
	for side:float in [-1.,1.]:
		var n:=ceili((end-start)/1.61)
		for i in n+1:
			var z:=lerpf(start,end,float(i)/n)
			var p:Vector3=view.at(z,side*(half-.09),view.floor_at(z))
			market._good(stone,&"post_low",Transform3D(frame,p))
			if i<n:
				var to:=z+(end-start)/n
				var q:Vector3=view.at(to,side*(half-.09),view.floor_at(to))
				base.stick(p+Vector3.UP*.34,q+Vector3.UP*.34,.066,market.RIM,8)
				base.stick(p+Vector3.UP*.16,q+Vector3.UP*.16,.044,market.GRANITE,8)
				if side*view.near<0. and i%3==1:
					market.Goods._lantern(base,Transform3D(frame,p+Vector3.UP*.57),.2,"ffb560")
					market._glow(stone,p+Vector3.UP*.66,.76)
	for i in ceili((end-start)/s):
		var a:=start+i*s
		var b:=minf(a+s,end)
		var mid:float=(a+b)*.5
		var h:float=view.floor_at(mid)
		var lip:=.0 if b<=0. or a>=_stairs.length else -.224
		base.block(Transform3D(frame,view.at(mid,0,h-1.26)),Vector3(2.*half-.31,1.26+lip,b-a-.003),.018,market.GRANITE)
		for side:float in [-1.,1.]:
			base.block(Transform3D(frame,view.at(mid,side*(half-.095),h-1.39)),Vector3(.21,1.49,b-a),.014,market.RIM)
	market._put(stone,base,market._solid,true,true)


func frame(camera:PartyCamera,delta:float,hero:Vector3,on_link:bool) -> void:
	# A flight running toward the camera outclimbs the calm 13-degree sight
	# line. Rise around the party without rotating the input axes.
	var local:=_stairs.local(Vector2(hero.x,hero.z))
	var near_end:=minf(local.x,_stairs.length-local.x)
	var weight:=smoothstep(-1.8,1.35,near_end) if on_link else 0.
	var approaching:float=-_stairs.way.dot(Vector2(Frame.ahead().x,Frame.ahead().z))
	var high:=deg_to_rad(36. if approaching>0. else 24.)
	var aim:=weight*maxf(0.,high-camera.pitch())
	_pitch=move_toward(_pitch,aim,delta*.89)
	if _pitch<=0.:
		return
	var focus:=camera.global_position-camera.global_basis.z*camera.DISTANCE
	camera.rotate_object_local(Vector3.RIGHT,-_pitch)
	camera.global_position=focus+camera.global_basis.z*camera.DISTANCE


func track(camera:Camera3D,near_flight:bool,in_mall:bool) -> void:
	if near_flight:
		var view:=camera.get_camera_transform()
		var focus:=view.origin-view.basis.z*PartyCamera.DISTANCE
		var offset:=_corner-focus
		var aspect:=camera.get_viewport().get_visible_rect().size.aspect()
		var height:=camera.size if camera.keep_aspect==Camera3D.KEEP_HEIGHT else camera.size/aspect
		_view_size=Vector2(aspect,1.)*height
		# A foreground lens along the flight, fitted to the calm frame (not
		# party zoom). Lateral camera motion stays 1:1 with the railing.
		var span:=Frame.SIZE_CALM*maxf(aspect,Frame.ASPECT)+2.*PANE_RADIUS
		var along:=offset.dot(_axis)
		_edge=(offset-_axis*along).dot(view.basis.x)+_direction*along*span/_travel
		progress=clampf(.5-_direction*_edge/(_view_size.x+2.*PANE_RADIUS),0.,1.)
	else:
		progress=0. if in_mall else 1.
	for i in _sun.size():
		var key:=_sun[i]
		var source:=key.get_parent() as DirectionalLight3D
		var overlap:=progress>0. and progress<1.
		key.visible=overlap
		if not overlap:
			source.light_cull_mask|=1|Mirror.REAL
			continue
		source.light_cull_mask &= ~(1|Mirror.REAL)
		var mix_amount:=smoothstep(.38,.62,progress)
		key.light_energy=absf(_energy[i])*(mix_amount if _energy[i]>0. else 1.-mix_amount)


func compose(camera:Camera3D,weather:Node3D,clock:float,visible_steps:bool) -> void:
	var active:=progress>0. and progress<1.
	pane.visible=active
	stone.visible=progress>0. and visible_steps
	if stone.visible:
		var many:MultiMesh=stone.get_child(0).multimesh
		var spots:=_stairs.treads(1.,clock)
		var basis:=Basis(Vector3.UP,atan2(_stairs.way.x,_stairs.way.y))
		for i in spots.size():
			many.set_instance_transform(i,Transform3D(basis,spots[i]))
		many.visible_instance_count=spots.size()
	var common:=camera.cull_mask&~(HALL|DAWN)
	camera.cull_mask=common|(QUAY|WATER if progress==1. else SHOPS|PLACE)
	if not active:
		window.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	# The floor moves vertically under the actors. Project the sill after
	# the final pitch adjustment so the glass and joints stay on that floor.
	var view:=camera.get_camera_transform()
	var sill:=(_corner+Vector3.UP*stone.global_position.y-view.origin).dot(view.basis.y)
	paint.set_shader_parameter("corner",Vector2(_edge,-sill)/Frame.SIZE_CALM)
	paint.set_shader_parameter("extent",_view_size/Frame.SIZE_CALM)
	window.size=Vector2i(camera.get_viewport().get_visible_rect().size)
	window.msaa_3d=camera.get_viewport().msaa_3d
	eye.cull_mask=common|QUAY|WATER
	eye.keep_aspect=camera.keep_aspect
	eye.size=camera.size
	eye.near=camera.near
	eye.far=camera.far
	eye.global_transform=view
	weather.follow(camera,camera.mix)
	window.render_target_update_mode=SubViewport.UPDATE_ALWAYS
