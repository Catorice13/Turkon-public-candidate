extends Node3D
const PATTERN = preload("res://jiao/fan_pattern.gd")
const KERNEL_SHADER = preload("res://jiao/kernel.gdshader")
var room: Node3D
var flying: Array[Dictionary] = []
var fades: Array[Dictionary] = []
var launches: Array[Dictionary] = []
var kernel_mesh: ArrayMesh
var trail_mesh := PlaneMesh.new()
func setup(arena: Node3D) -> void:
	room=arena
	kernel_mesh=make_kernel()
	trail_mesh.size = Vector2.ONE
func make_kernel() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Vector2]=[Vector2(-.135,.05),Vector2(-.104,.57),Vector2(-.048,.90),Vector2(.026,1.),Vector2(.094,.74),Vector2(.132,.27),Vector2(.139,.025)]
	var segments:=20
	for j in range(rings.size()-1):
		for i in range(segments):
			var angle:=TAU*i/segments
			var next:=TAU*(i+1)/segments
			var p0:=Vector3(cos(angle)*.108*rings[j].y,sin(angle)*.070*rings[j].y,rings[j].x)
			var p1:=Vector3(cos(next)*.108*rings[j].y,sin(next)*.070*rings[j].y,rings[j].x)
			var p2:=Vector3(cos(next)*.108*rings[j+1].y,sin(next)*.070*rings[j+1].y,rings[j+1].x)
			var p3:=Vector3(cos(angle)*.108*rings[j+1].y,sin(angle)*.070*rings[j+1].y,rings[j+1].x)
			for point in [p0,p2,p1,p0,p3,p2]:st.add_vertex(point)
	st.generate_normals()
	return st.commit()
func launch(owner: Node3D, origin: Vector3, forward: Vector3, count: int, friendly: bool, snapshot: Dictionary) -> void:
	var effect_id: int=room.next_id()
	var fields:=snapshot.duplicate(true)
	fields.merge({"effect_id":effect_id,"count":count,"range_m":PATTERN.RANGE,"angle_rad":PATTERN.FAN_ANGLE,"from":[origin.x,origin.y,origin.z],"axis":[forward.x,forward.y,forward.z]},true)
	var event: Dictionary=room.log_event("corn_fan_spawn",fields)
	launches.append(event)
	for axis in PATTERN.axes(forward,count):
		var id: int=room.next_id()
		var root:=Node3D.new()
		add_child(root)
		var mesh:=MeshInstance3D.new()
		mesh.mesh=kernel_mesh
		var material:=ShaderMaterial.new()
		material.shader=KERNEL_SHADER
		material.set_shader_parameter("friendly",friendly)
		material.render_priority = 1
		var edge := ShaderMaterial.new()
		edge.shader = preload("res://shared/hint_outline.gdshader")
		edge.set_shader_parameter("line_px", 1.30)
		edge.set_shader_parameter("depth_offset", .04)
		var ink := Color("196c62") if friendly else Color("883712")
		edge.set_shader_parameter("pigment", ink)
		material.next_pass = edge
		mesh.material_override=material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)
		var ribbon := MeshInstance3D.new()
		ribbon.mesh = trail_mesh
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://jiao/corn_trail.gdshader")
		paint.render_priority = -1
		paint.set_shader_parameter("friendly", friendly)
		ribbon.material_override = paint
		ribbon.hide()
		root.add_child(ribbon)
		var provenance:=snapshot.duplicate(true)
		provenance.merge({"direct_source":id,"created_by_effect_id":effect_id,"parent_effect_id":effect_id,"parent_event_id":event.id,"root_event_id":snapshot.get("root_event_id",event.id)},true)
		var item:={"id":id,"node":root,"mesh":mesh,"material":material,"trail":ribbon,"edge":edge,"ink":ink,"owner":owner,"origin":origin,"axis":axis,"distance":0.,"age":0.,"friendly":friendly,"speed":float(snapshot.speed_mps),"context":provenance}
		root.position=origin+Vector3.UP*.40
		root.rotation.y=atan2(axis.x,axis.z)
		flying.append(item)
func advance(dt: float) -> void:
	for i in range(flying.size()-1,-1,-1):
		var p:=flying[i]
		var old: Vector3=p.origin+p.axis*p.distance
		p.age+=dt
		p.distance=minf(PATTERN.RANGE,p.distance+p.speed*dt)
		if PATTERN.RANGE - p.distance < .00001: p.distance = PATTERN.RANGE
		var point: Vector3=p.origin+p.axis*p.distance
		var blocked: bool=not room.segment_wall(old,point).is_empty() or point.distance_to(room.project_ground(point,.06))>.02
		var victim: Node3D=null
		if not blocked:
			if p.friendly:
				var near:=INF
				for target in room.targets:
					if not room.targetable(target):continue
					var closest:=Geometry3D.get_closest_point_to_segment(target.position,old,point)
					if closest.distance_to(target.position)<=target.radius+.105:
						var along: float=old.distance_to(closest)
						if along<near:near=along;victim=target
			else:
				var closest:=Geometry3D.get_closest_point_to_segment(room.hero.position,old,point)
				if closest.distance_to(room.hero.position)<=.29+.105:victim=room.hero
		p.node.position=point+Vector3.UP*(.40+.045*sin(PI*p.distance/PATTERN.RANGE))
		p.mesh.rotation=Vector3(.11*sin(p.age*13.),0.,p.age*6.)
		update_trail(p)
		if victim:
			if p.friendly:
				var fields: Dictionary=p.context.duplicate(true)
				fields.merge({"target":victim.name,"source":"corn","attack_source_key":"food_projectile","source_key":"dodge","parent":p.context.parent_event_id,"incoming":[p.axis.x,0.,p.axis.z]},true)
				var hit: Dictionary=room.log_event("hit",fields)
				fields.merge({"parent":hit.id,"parent_event_id":hit.id,"amount":p.context.base*.60},true)
				room.log_event("damage",fields)
				room.ink.paint_contact(hit,"thrust",victim.position+Vector3.UP*.45,p.axis,.47)
			else:
				room.damage_player(p.owner,p.axis,11,int(p.context.action),int(p.context.parent_event_id),"corn")
		if blocked or victim or p.distance>=PATTERN.RANGE:
			room.log_event("corn_projectile_end",p.context.merged({"entity":p.id,"travel_m":p.distance,"blocked":blocked,"hit":victim!=null,"position":[point.x,point.y,point.z]}))
			p["fade_age"]=0.
			fades.append(p)
			flying.remove_at(i)
	for i in range(fades.size()-1,-1,-1):
		var p:=fades[i]
		p.fade_age+=dt
		var t: float=clampf(p.fade_age/.16,0.,1.)
		p.material.set_shader_parameter("dissolve",t)
		p.mesh.scale=Vector3.ONE*(1.+t*.22)
		p.edge.set_shader_parameter("pigment", Color(p.ink, 1.-t))
		update_trail(p, 1.-t)
		if t>=1.:
			p.node.queue_free()
			fades.remove_at(i)

func update_trail(p: Dictionary, opacity: float=1.) -> void:
	# One shared quad. Limit the stroke to the distance travelled and retract at contact.
	var length := minf(p.distance, p.speed * .085) * opacity
	p.trail.visible = length > .09
	if not p.trail.visible: return
	p.trail.scale = Vector3(.18, 1., length)
	p.trail.position.z = -.5 * length
	p.trail.material_override.set_shader_parameter("opacity", opacity)

func clear() -> void:
	for p in flying+fades:p.node.queue_free()
	flying.clear();fades.clear()

