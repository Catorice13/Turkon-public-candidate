extends Node3D
const Jet = preload("res://milk/jet_visual.gd")
const Item: Dictionary = preload("res://milk/food.milk_ray.json").data
const Impact = preload("res://impact.gd")
const HEIGHT := 1.08
const MAX_REACH := 26.
const TICK_SECONDS := 1./60.
const BURST_HOLD_S := .065
const BURST_SETTLE_S := .22
const SETTLED_WIDTH := .72
const END_WIDTH := .38
var room: Node3D
var rays: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var scuffs: Array[Dictionary] = []
var scuff_mesh := PlaneMesh.new()
var scuff_paint := preload("res://milk/scuff.gdshader")
var ready_tick := 0
var mixed_view := false

func on_dodge(axis: Vector3, dodge: Dictionary = {}) -> void:
	if not room.inventory.has(Item.id) or room.world_tick < ready_tick: return
	ready_tick = room.world_tick + roundi(float(Item.cooldown_s)/TICK_SECONDS)
	var context: Dictionary = dodge.snapshot if dodge.has("snapshot") else room.weapon_source(0,"dodge")
	var source := context.merged({"source":"milk_ray","rule":Item.id,"action":0,"strike":1,"faction":"player",
		"attack_source_key":"food_beam","impact_level":Impact.Level.LIGHT,"source_weapon_instance_id":context.weapon},true)
	if dodge.has("id"):
		source.merge({"root_event_id":dodge.id,"parent_event_id":dodge.id,"parent":dodge.id})
	var activation: Dictionary = room.log_event("rule",source)
	source.merge({"root_event_id":dodge.get("id",activation.id),"parent_event_id":activation.id,"parent":activation.id},true)
	arm_player(axis,source)

func arena_limit(origin: Vector3, axis: Vector3, width: float) -> Dictionary:
	var span := MAX_REACH
	var normal := -axis
	var across := Vector3.UP.cross(axis)
	for fraction in [0.,-.46,.46]:
		var foot := origin + across*width*float(fraction)
		foot.y = 0.
		var low := 0.
		var high := span
		for i in 13:
			var mid := (low+high)*.5
			var candidate := foot+axis*mid
			if candidate.distance_to(room.project_ground(candidate,0.)) <= .012: low = mid
			else: high = mid
		if span-low > .012:
			span = low
			var edge := foot+axis*span
			if room.has_method("ground_normal"):
				normal = room.ground_normal(edge)
			else:
				normal = -Vector3(edge.x/36.,0.,edge.z/17.64).normalized()
		var hit: Dictionary = room.segment_wall(foot,foot+axis*span,origin.y)
		if not hit.is_empty():
			span = clampf((hit.position-foot).dot(axis),0.,span)
			normal = hit.normal.slide(Vector3.UP).normalized()
	return {"along":span,"point":origin+axis*span,
		"normal":normal if normal != Vector3.ZERO else -axis,"wall":true,"key":"wall"}

func arm_player(axis: Vector3, fact: Dictionary) -> void:
	pending.append({"origin":Vector3.ZERO,"axis":axis,"fact":fact,
		"release_tick":room.world_tick+int(Item.delay_ticks),"follow_dodge":true})

func start(owner: Node3D, origin: Vector3, axis: Vector3, width: float, frames: int, friendly: bool, fact: Dictionary) -> Dictionary:
	var effect_id: int = room.next_id()
	var visual := Jet.new()
	add_child(visual)
	visual.configure(friendly,effect_id*417)
	var fields := fact.merged({"effect_id":effect_id,"direct_source":"milk_ray:%d"%effect_id,"created_by_effect_id":effect_id},true)
	var spawn: Dictionary = room.log_event("milk_ray_spawn",fields)
	fields.merge({"parent":spawn.id,"parent_event_id":spawn.id},true)
	var ray := {"owner":owner,"origin":origin,"nozzle":origin,"axis":axis,"initial_width":width,"width":width,"frames":frames,"friendly":friendly,"fact":fields,
		"visual":visual,"tick":0,"endpoint":origin,"exposure":{},"paid":{},"last_scuff":{},"struck":{}}
	rays.append(ray)
	room.sound("sauce",-22.,1.12 if friendly else .86)
	return ray

func first_contact(ray: Dictionary, wall: Dictionary, front: float) -> Dictionary:
	var best := front+.0001
	var found := {}
	var candidates: Array = room.targets if ray.friendly else [room.hero]
	var cross := Vector3.UP.cross(ray.axis)
	for actor: Node3D in candidates:
		if ray.friendly and not room.targetable(actor): continue
		var delta: Vector3 = actor.global_position-ray.origin
		var ahead: float = delta.dot(ray.axis)
		var lateral := absf(delta.dot(cross))
		var actor_radius: float = actor.radius if ray.friendly else .29
		if ahead < .02 or lateral > actor_radius+ray.width*.5: continue
		var offset := maxf(0.,lateral-float(ray.width)*.5)
		var along := maxf(.045,ahead-sqrt(maxf(0.,actor_radius*actor_radius-offset*offset)))
		if along >= best or along > float(wall.along)-.006: continue
		var at: Vector3 = ray.origin+ray.axis*along
		if ray.friendly:
			at.y = minf(at.y,actor.ray_contact_height() + actor.global_position.y)
		var normal := (at-actor.global_position).slide(Vector3.UP).normalized()
		if normal.dot(ray.axis) > -.15: normal = -ray.axis
		best = along
		found = {"actor":actor,"along":along,"point":at,"normal":normal,"wall":false,"key":str(actor.get_instance_id())}
	if found.is_empty() and front >= wall.along-.0001: return wall
	return found

func advance() -> void:
	if room.result != "battle":
		pending.clear()
		for ray in rays: ray.visual.queue_free()
		rays.clear()
		return
	for i in range(pending.size()-1,-1,-1):
		var cast := pending[i]
		if cast.follow_dodge:
			var foot: Vector3 = room.project_ground(room.hero.position+cast.axis*.23,.04)
			cast.origin = foot+Vector3.UP*HEIGHT
			cast.follow_dodge = room.dash_ticks > 0
		if room.world_tick < cast.release_tick: continue
		start(room.hero,cast.origin,cast.axis,Item.width_m,Item.duration_ticks,true,cast.fact)
		pending.remove_at(i)
	for i in range(rays.size()-1,-1,-1):
		var ray := rays[i]
		if ray.tick >= ray.frames:
			ray.visual.queue_free()
			rays.remove_at(i)
			continue
		if not ray.friendly and (not is_instance_valid(ray.owner) or not ray.owner.spraying()):
			ray.visual.queue_free()
			rays.remove_at(i)
			continue
		if not ray.friendly:
			ray.axis = ray.owner.facing
			ray.nozzle = ray.owner.model.muzzle()
			ray.origin = ray.owner.jet_origin()
		var age_s := float(ray.tick)*TICK_SECONDS
		var finish_s := float(ray.frames-1)*TICK_SECONDS
		var opening := smoothstep(BURST_HOLD_S,BURST_SETTLE_S,age_s)
		var tail := clampf(inverse_lerp(BURST_SETTLE_S,finish_s,age_s),0.,1.)
		# The stream, contact crown and hit corridor all use this same diameter.
		var width_ratio := lerpf(1.,SETTLED_WIDTH,opening) - (SETTLED_WIDTH-END_WIDTH)*tail
		ray.width = float(ray.initial_width)*width_ratio
		var wall := arena_limit(ray.origin,ray.axis,ray.width)
		var front := minf((ray.tick+1.)*(.53 if ray.friendly else .72),wall.along)
		var contact := first_contact(ray,wall,front)
		var length: float = contact.get("along",front)
		ray.endpoint = contact.get("point",ray.origin+ray.axis*length)
		ray.visual.mixed_view = mixed_view
		ray.visual.paint(TICK_SECONDS,ray.origin,ray.nozzle,ray.axis,length,ray.width,contact)
		if contact.has("actor"):
			if ray.friendly:
				apply_player_ray(ray,contact.actor)
			else:
				var last: int = ray.struck.get("Traveler",-99)
				if ray.tick-last >= 28:
					ray.struck.Traveler = ray.tick
					room.damage_player(ray.owner,ray.axis,ray.fact.amount,ray.fact.action,ray.fact.parent,"milk_ray",ray.fact)
					if room.result != "battle": break
		ray.tick += 1
	for i in range(scuffs.size()-1,-1,-1):
		var scuff := scuffs[i]
		scuff.left -= 1./60.
		if scuff.left <= 0.:
			scuff.node.queue_free()
			scuffs.remove_at(i)
		else: scuff.node.material_override.set_shader_parameter("strength",smoothstep(0.,.68,scuff.left))

func apply_player_ray(ray: Dictionary, target: Node3D) -> void:
	target.add_flow_pressure(ray.axis,(1.08+.43*smoothstep(0.,18.,float(ray.tick)))/60.)
	var key := target.get_instance_id()
	var current: Vector3 = target.global_position
	if not target.super_armor and ray.last_scuff.get(key,Vector3.INF).distance_to(current) > .14:
		ray.last_scuff[key] = current
		add_scuff(current,ray.axis,target.radius)
	for actor: Node3D in room.targets:
		if not room.targetable(actor): continue
		if actor != target:
			var delta := (actor.global_position-current).slide(Vector3.UP)
			if delta.length() > target.radius+actor.radius+float(Item.splash_radius_m): continue
			if not room.segment_wall(current,actor.global_position).is_empty(): continue
		var id := actor.get_instance_id()
		var exposure := int(ray.exposure.get(id,0))+1
		ray.exposure[id] = exposure
		var paid := int(ray.paid.get(id,0))
		var total := floori(float(ray.fact.base)*float(Item.damage_per_s)*exposure/60.+.000001)
		if total <= paid: continue
		ray.paid[id] = total
		var fields: Dictionary = ray.fact.merged({"target":actor.name,"source":"milk_ray","impact_level":Impact.Level.LIGHT,
			"flow_damage":true,"incoming":[ray.axis.x,0.,ray.axis.z]},true)
		var hit: Dictionary = room.log_event("hit",fields)
		room.log_event("damage",fields.merged({"parent":hit.id,"parent_event_id":hit.id,"amount":total-paid},true))
		room.figures.accumulate("milk:%d:%d"%[ray.fact.effect_id,id],actor.position+Vector3.UP*1.13,total)

func add_scuff(at: Vector3, axis: Vector3, radius: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = scuff_mesh
	var paint := ShaderMaterial.new()
	paint.shader = scuff_paint
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = at + Vector3.UP*.027-axis*.10
	node.rotation.y = atan2(axis.x,axis.z)
	node.scale = Vector3(radius*1.42,1.,.19)
	scuffs.append({"node":node,"left":1.20})
