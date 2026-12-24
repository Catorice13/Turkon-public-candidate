extends Node3D
## Both skins sweep the same ground corridor. Persistent stains share the deposit geometry.
const ASSET = preload("res://soy/Soy.glb")
const Trail = preload("res://soy/wake.gdshader")
const WAIST_HEIGHT_M := 1.00
var room: Node3D
var mesh: Mesh
var plane := PlaneMesh.new()
var drops := SphereMesh.new()
var flights: Array[Dictionary] = []
var stains: Array[Dictionary] = []

func _ready() -> void:
	var source := ASSET.instantiate()
	for part: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		if part.name.contains("BeanSkin"): mesh = part.mesh
	source.free()
	plane.size = Vector2.ONE
	drops.radius = 1.
	drops.height = 2.
	drops.radial_segments = 9
	drops.rings = 4

static func clear_travel(arena: Node3D, origin: Vector3, axis: Vector3, reach: float, width: float) -> float:
	var cross_axis := Vector3.UP.cross(axis)
	for offset in [-width*.46, 0., width*.46]:
		var start: Vector3 = origin + cross_axis*float(offset)
		if start.distance_to(arena.project_ground(start,0.)) > .013: return 0.
		var end := start + axis*reach
		if end.distance_to(arena.project_ground(end,0.)) > .013:
			var low := 0.
			var high := reach
			for i in 12:
				var mid := (low+high)*.5
				var at := start + axis*mid
				if at.distance_to(arena.project_ground(at,0.)) <= .013: low = mid
				else: high = mid
			reach = low
		var obstruction: Dictionary = arena.segment_wall(start,start+axis*reach)
		if not obstruction.is_empty(): reach = clampf((obstruction.position-start).dot(axis)-.018,0.,reach)
	return reach

func trail_card(friendly: bool, airborne: bool) -> MeshInstance3D:
	var effect := MeshInstance3D.new()
	effect.mesh = plane
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = Trail
	material.render_priority = -6 if airborne else -8
	material.set_shader_parameter("friendly",friendly)
	material.set_shader_parameter("airborne",airborne)
	effect.material_override = material
	return effect

func launch(owner: Node3D, origin: Vector3, axis: Vector3, reach: float, height: float, recipe: Dictionary, friendly: bool, context: Dictionary) -> void:
	if reach < .05: return
	var id: int = room.next_id()
	var model := Node3D.new()
	add_child(model)
	model.rotation.y = atan2(axis.x,axis.z)
	var sheet := MeshInstance3D.new()
	sheet.mesh = mesh
	var bounds := mesh.get_aabb()
	sheet.scale = Vector3(recipe.width_m/bounds.size.x,.91,.69/bounds.size.z)
	sheet.position = -bounds.get_center()*sheet.scale
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://soy/sheet.gdshader")
	paint.set_shader_parameter("friendly",friendly)
	sheet.material_override = paint
	model.add_child(sheet)
	var wake := trail_card(friendly,true)
	wake.position.y = -.028
	model.add_child(wake)
	var particles := MultiMeshInstance3D.new()
	particles.multimesh = MultiMesh.new()
	particles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	particles.multimesh.mesh = drops
	particles.multimesh.instance_count = 22
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cream := StandardMaterial3D.new()
	cream.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cream.albedo_color = Color("e1efce") if friendly else Color("ffe2a0")
	particles.material_override = cream
	add_child(particles)
	particles.global_position = origin
	particles.rotation.y = model.rotation.y
	particles.custom_aabb = AABB(Vector3(-.7,0.,-.52),Vector3(1.4,1.4,reach+1.))
	var trace := trail_card(friendly,false)
	add_child(trace)
	trace.rotation.y = model.rotation.y
	trace.hide()
	var stain := {"node":trace,"origin":origin,"axis":axis,"width":recipe.puddle_width_m,"length":0.,"friendly":friendly,"life":recipe.puddle_s,"remaining":recipe.puddle_s,"growing":true}
	stains.append(stain)
	var fields := context.merged({"effect_id":id,"direct_source":"soy_skin:%s"%id,"range_m":reach,"width_m":recipe.width_m},true)
	var spawn: Dictionary = room.log_event("soy_skin_spawn",fields)
	fields.merge({"parent_event_id":spawn.id,"parent":spawn.id,"created_by_effect_id":id},true)
	flights.append({"owner":owner,"origin":origin,"axis":axis,"reach":reach,"recipe":recipe,"friendly":friendly,
		"height":height,"context":fields,"age":0.,"distance":0.,"node":model,"paint":paint,"wake":wake,"particles":particles,"stain":stain})
	model.global_position = origin + Vector3.UP*height
	room.sound("sauce",-19.,1.30 if friendly else .96)

func on_stain(where: Vector3, friendly: bool) -> bool:
	for stain in stains:
		if stain.friendly != friendly or stain.length < .07: continue
		var delta: Vector3 = where-stain.origin
		var along: float = delta.dot(stain.axis)
		var lateral: float = delta.dot(Vector3.UP.cross(stain.axis))
		if along >= 0. and along <= stain.length and absf(lateral) <= stain.width*.45: return true
	return false

func sample_height(flight: Dictionary, distance: float) -> float:
	var rise := smoothstep(0.,minf(.70,flight.reach),distance)
	var flutter := sin(clampf(distance/flight.reach,0.,1.)*PI)*.035
	return lerpf(flight.height,WAIST_HEIGHT_M+flutter,rise)

func advance(dt: float) -> void:
	# Snapshot the count. A successful dodge can append a player shot during the sweep.
	for index in range(flights.size()-1,-1,-1):
		var shot := flights[index]
		var start: float = shot.distance
		shot.age += dt
		var end := minf(shot.reach,start+shot.recipe.flight_mps*dt)
		var target := first_contact(shot,start,end) if room.result == "battle" else {}
		shot.distance = end if target.is_empty() else target.along
		var contact: Vector3 = shot.origin + shot.axis*shot.distance
		if not target.is_empty(): hit(shot,target.actor,contact)
		paint_flight(shot,contact)
		if not target.is_empty() or shot.distance >= shot.reach or room.result != "battle":
			shot.node.queue_free()
			shot.particles.queue_free()
			shot.stain.growing = false
			flights.remove_at(index)
	for i in range(stains.size()-1,-1,-1):
		var stain := stains[i]
		if not stain.growing: stain.remaining -= dt
		if stain.remaining <= 0.:
			stain.node.queue_free()
			stains.remove_at(i)
		else: stain.node.material_override.set_shader_parameter("opacity",smoothstep(.0,.60,stain.remaining)*( .56 if stain.friendly else .91))

func first_contact(shot: Dictionary, start: float, end: float) -> Dictionary:
	var hit_record := {}
	var best := INF
	var targets: Array = room.targets if shot.friendly else [room.hero]
	for actor: Node3D in targets:
		if shot.friendly and not room.targetable(actor): continue
		var delta: Vector3 = actor.global_position-shot.origin
		var along: float = delta.dot(shot.axis)
		var lateral: float = delta.dot(Vector3.UP.cross(shot.axis))
		# A short body follows the front, clipped at both ends of the warning.
		if along < maxf(0.,start-.28) or along > end or absf(lateral) > shot.recipe.width_m*.5 or along >= best: continue
		if not room.segment_wall(shot.origin+shot.axis*start,actor.global_position).is_empty(): continue
		best = along
		hit_record = {"actor":actor,"along":maxf(start,along)}
	return hit_record

func hit(shot: Dictionary, target: Node3D, point: Vector3) -> void:
	var fields: Dictionary = shot.context
	if shot.friendly:
		for foe: Node3D in room.targets:
			if not room.targetable(foe): continue
			if foe != target and (foe.global_position.distance_to(target.global_position) > shot.recipe.splash_radius_m or not room.segment_wall(point,foe.global_position).is_empty()): continue
			var fact: Dictionary = room.log_event("hit",fields.merged({"target":foe.name,"incoming":[shot.axis.x,0.,shot.axis.z]},true))
			room.log_event("damage",fields.merged({"target":foe.name,"parent":fact.id,"parent_event_id":fact.id},true))
	else:
		room.damage_player(shot.owner,shot.axis,int(fields.amount),fields.action,fields.parent_event_id,"soy_sheet",{
			"direct_source":fields.direct_source,"created_by_effect_id":fields.created_by_effect_id,
			"root_event_id":fields.root_event_id,"parent_event_id":fields.parent_event_id})

func paint_flight(shot: Dictionary, contact: Vector3) -> void:
	var travelled: float = shot.distance
	shot.paint.set_shader_parameter("age",shot.age)
	shot.node.global_position = contact + Vector3.UP*sample_height(shot,travelled)
	shot.node.rotation.x = -.13+.22*sin(travelled*2.0)-.24*(1.-smoothstep(0.,.70,travelled))
	shot.node.rotation.z = .14*sin(travelled*3.)
	var tail := minf(1.22,travelled+.20)
	shot.wake.scale = Vector3(.69,1.,tail)
	shot.wake.position.z = -tail*.5
	shot.wake.material_override.set_shader_parameter("age",shot.age)
	var stain: Dictionary = shot.stain
	stain.length = travelled
	stain.node.visible = travelled > .07
	stain.node.scale = Vector3(stain.width,1.,maxf(.01,travelled))
	stain.node.global_position = shot.origin + shot.axis*(travelled*.5) + Vector3.UP*(.030 if shot.friendly else .027)
	var particles: MultiMesh = shot.particles.multimesh
	for i in particles.instance_count:
		var progress := fposmod(shot.age*(3.1 + float(i%4)*.44) + float(i)*.618,1.)
		var distance := travelled-(.10+progress*.93)
		var height := maxf(.035,sample_height(shot, distance)*(1.-progress*progress*1.4))
		var size := (.026 + .019 * absf(sin(i*37.1))) * (1.-progress*.65) if distance >= 0. else 0.
		var side := sin(i*2.399)*(.20+.16*progress)
		particles.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(size,size*.69,size*1.68)),Vector3(side,height,distance)))

