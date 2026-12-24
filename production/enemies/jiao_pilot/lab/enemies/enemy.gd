extends "res://enemies/ground_enemy.gd"

const BAO_IMPACT_RADIUS := .86
const BAO_JUMP_RANGE := 3.15
const BAO_JUMP_FRAMES := 17
const FRY_CONTACT_RADIUS := .36
const FRY_MUZZLE := .49
const FRY_SIDE_LEAD := .17
const BAO = preload("res://enemies/bao.glb")
const FRIES = preload("res://enemies/fries.glb")
const WARNING = preload("res://enemies/warning.gd")
enum Mode { ROAM, APPROACH, WINDUP, AIR, RECOVERY, STAGGER, DEAD }

var is_bao := false
var hp := 0
var max_hp := 0
var state := Mode.ROAM
var elapsed := 0
var cooldown := 0
var wander_time := 0
var wander_to := Vector3.ZERO
var reaction := Vector3.ZERO
var spring := 0.
var step_phase := 0.
var walk_blend := 0.
var hop_index := 0
var attack_id := 0
var strike_id := 0
var source_point := Vector3.ZERO
var target_point := Vector3.ZERO
var locked_axis := Vector3.ZERO
var throw_flash_ticks := 0
var warning: Node3D
var torso: Node3D
var feet: Array[Node3D] = []
var crown: Node3D
var load_fry: MeshInstance3D
var fry_home := 0.
var interrupted_lift := 0.
var eyes: Array[Node3D] = []
var shadow: MeshInstance3D
var rng := RandomNumberGenerator.new()

func setup(arena: Node3D, bao: bool, seed_value: int) -> void:
	room = arena
	is_bao = bao
	rng.seed = seed_value
	max_hp = 275 if is_bao else 200
	hp = max_hp
	radius = .46 if is_bao else .355
	model = (BAO if is_bao else FRIES).instantiate()
	add_child(model)
	torso = model.find_child("Torso", true, false)
	crown = model.find_child("Crown", true, false)
	for key in ["LeftEye", "RightEye"]:
		eyes.append(model.find_child(key,true,false))
	if not is_bao:
		for key in ["FootL", "FootR"]:
			feet.append(model.find_child(key,true,false))
		load_fry = crown.find_child("Fry02", true, false)
		fry_home = load_fry.position.y
	for original in model.find_children("*", "MeshInstance3D", true, false):
		if original.name in ["Wrapper", "Carton"] or str(original.name).begins_with("Fry") or str(original.name).begins_with("Shoe"):
			use_pigment(original)
			register_surface(original, original.name in ["Wrapper", "Carton"])
	warning = WARNING.new()
	room.add_child(warning)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = 1.1 if is_bao else 1.2
	collider.shape = shape
	collider.position.y = shape.height * .5
	add_child(collider)
	collision_layer = 2
	collision_mask = 2
	# The pointer queries this base shape instead of following visual squash.
	var pick := StaticBody3D.new()
	pick.collision_layer = 4
	pick.collision_mask = 0
	pick.set_meta("target", self)
	var pick_shape := CollisionShape3D.new()
	var envelope := CapsuleShape3D.new()
	envelope.radius = .56 if is_bao else .41
	envelope.height = 1.14 if is_bao else 1.41
	pick_shape.shape = envelope
	pick_shape.position.y = envelope.height * .5
	pick.add_child(pick_shape)
	add_child(pick)
	shadow = MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(1.48, 1.13) if is_bao else Vector2(1.12, .68)
	shadow.mesh = ground
	var shadow_paint := ShaderMaterial.new()
	shadow_paint.shader = preload("res://shared/foot.gdshader")
	shadow.material_override = shadow_paint
	shadow.position.y = .016
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	facing = Vector3(.35 if is_bao else -.38,0.,.93).normalized()
	model.rotation.y = atan2(facing.x, facing.z)
	wander_to = position
	wander_time = rng.randi_range(26,65)

func windup() -> bool:
	return state == Mode.WINDUP or state == Mode.AIR

func stop_move() -> void:
	cancel_attack("room_ended")

func switch(next: Mode) -> void:
	if state != next:
		state = next
		elapsed = 0

func update_attack_aim() -> bool:
	var player: Vector3 = room.hero.position
	if not room.enemy_can_see(position):
		return false
	var motion: Vector3 = room.last_motion.limit_length(.054)
	var distance := position.distance_to(player)
	var lead_ticks := 7. if is_bao else maxf(0., (distance - FRY_MUZZLE) / room.FRY_SPEED - 1.)
	var lead := (motion * lead_ticks).limit_length(.36 if is_bao else .46)
	if not is_bao and distance > .001:
		var direct := position.direction_to(player)
		var lateral := lead.slide(direct)
		lead += lateral.limit_length(FRY_SIDE_LEAD) - lateral
	var aim: Vector3 = room.enemy_ground(player + lead, .29) if is_bao else room.project_ground(player + lead, .29)
	var axis := position.direction_to(aim)
	if axis == Vector3.ZERO:
		axis = facing
	if is_bao:
		if distance > BAO_JUMP_RANGE:
			return false
		source_point = position
		target_point = room.project_ground(position + (aim - position).limit_length(BAO_JUMP_RANGE), radius + .14)
		if not room.segment_wall(position, target_point).is_empty():
			return false
	else:
		source_point = position + axis * minf(FRY_MUZZLE, position.distance_to(aim) * .85)
		target_point = room.fry_endpoint(source_point,axis)
		if distance > room.FRY_RANGE + FRY_MUZZLE:
			return false
		if (target_point - source_point).dot(axis) < .20:
			return false
	locked_axis = axis
	warning.set_shape(target_point if is_bao else source_point,target_point,locked_axis,BAO_IMPACT_RADIUS if is_bao else FRY_CONTACT_RADIUS)
	return true

func start_attack() -> void:
	if not update_attack_aim():
		cooldown = 18
		return
	attack_id = room.next_id()
	strike_id = 0
	switch(Mode.WINDUP)
	warning.set_locked(false)
	warning.set_readiness(0.)
	warning.show()
	room.enemy_fact("enemy_windup",self,{"action":attack_id,"origin":str(source_point),"aim":str(target_point),"windup_frames":windup_frames()})
	room.sound("cast",-26.,.80 if is_bao else 1.34)

func windup_frames() -> int:
	return 45 if is_bao else 52

func commit_attack() -> void:
	var player: Vector3 = room.hero.position
	var center := target_point if is_bao else Geometry3D.get_closest_point_to_segment(player,source_point,target_point)
	warning.set_locked(true)
	room.enemy_fact("commit",self,{"action":attack_id,"style":"bao_jump" if is_bao else "fry_throw",
		"origin":str(source_point),"aim":str(target_point),"player":str(player),
		"center_error":player.distance_to(center),"radius":BAO_IMPACT_RADIUS if is_bao else FRY_CONTACT_RADIUS})
	if is_bao:
		switch(Mode.AIR)
	else:
		strike_id = int(room.enemy_fact("strike",self,{"action":attack_id,"strike":1}).id)
		room.throw_fry(self,source_point,target_point,locked_axis,attack_id,strike_id,FRY_CONTACT_RADIUS)
		throw_flash_ticks = 6
		switch(Mode.RECOVERY)
		cooldown = 83
		room.sound("thrust1",-17.,1.4)

func land(contact: KinematicCollision3D) -> void:
	warning.hide()
	switch(Mode.RECOVERY)
	# Physical contact can stop the body short while the player is still inside
	# the marked landing. A wall or another enemy cannot trigger that impact.
	var touched_player: bool = contact != null and contact.get_collider() == room.hero
	if not touched_player and position.distance_to(target_point) > .055:
		room.enemy_fact("enemy_landing_blocked",self,{"action":attack_id, "goal":str(target_point), "landed":str(position)})
	else:
		strike_id = int(room.enemy_fact("strike",self,{"action":attack_id,"strike":1,"landed":str(position)}).id)
		room.resolve_landing(self, target_point, BAO_IMPACT_RADIUS, locked_axis, attack_id, strike_id)
	room.land_puff(self,position,locked_axis)
	cooldown = 72

func cancel_attack(reason: String) -> void:
	if throw_flash_ticks > 0:
		throw_flash_ticks = 0
		warning.hide()
	if state not in [Mode.WINDUP,Mode.AIR]:
		return
	warning.hide()
	room.enemy_fact("cancel",self,{"action":attack_id,"reason":reason,"committed":state == Mode.AIR})
	cooldown = maxi(cooldown, 30)
	switch(Mode.RECOVERY)

func receive_damage(amount: int, incoming: Vector3, impact_level: int) -> bool:
	if state == Mode.DEAD:
		return false
	hp = maxi(0,hp-amount)
	show_impact(incoming)
	if hp == 0:
		cancel_attack("death")
		state = Mode.DEAD
		elapsed = 0
		collision_layer = 0
		collision_mask = 0
		for pick in find_children("*","StaticBody3D",true,false):
			pick.collision_layer = 0
		set_edge(Edge.NONE)
		return true
	if not queue_impact(incoming, impact_level):
		return false
	interrupted_lift = torso.position.y if is_bao else 0.
	cancel_attack("hit")
	reaction = knockback_remaining.normalized()
	spring = .31 if impact_level >= Impact.Level.HEAVY else .23
	switch(Mode.STAGGER)
	elapsed = 0
	return false

func advance_tick() -> void:
	advance_feedback()
	elapsed += 1
	cooldown = maxi(0,cooldown - 1)
	if throw_flash_ticks > 0:
		throw_flash_ticks -= 1
		if throw_flash_ticks == 0:
			warning.hide()
	var before := position
	var lift := 0.
	var squash := 0.
	var tilt := 0.
	if state == Mode.DEAD:
		var squeeze := smoothstep(5.,27.,float(elapsed))
		model.scale = Vector3(1. + .13*squeeze,maxf(.025,1. - squeeze),1. + .13*squeeze)
		if elapsed >= 27:
			hide()
		return
	if room.result not in ["approach","battle"]:
		return
	var displaced := advance_knockback()
	if state == Mode.AIR and displaced != Vector3.ZERO:
		# The autonomous jump path and its landing mark travel with the actual shove.
		source_point += displaced
		target_point = room.enemy_ground(target_point + displaced, radius + .14)
		warning.set_shape(target_point,target_point,locked_axis,BAO_IMPACT_RADIUS)
	var gap: Vector3 = room.hero.position - position
	var distance := gap.length()
	var axis := gap.normalized()
	match state:
		Mode.STAGGER:
			lift = interrupted_lift * (1. - smoothstep(0.,9.,float(elapsed)))
			if elapsed >= 17:
				switch(Mode.APPROACH)
		Mode.WINDUP:
			var t := float(elapsed) / windup_frames()
			if update_attack_aim():
				turn(locked_axis,.32)
				warning.set_readiness(t)
				squash = .30 * smoothstep(.0, .98, t) if is_bao else .12 * smoothstep(.0, .75, t)
				tilt = -.09 * t if is_bao else -.28 * smoothstep(.03, .84, t)
				if elapsed >= windup_frames():
					commit_attack()
			else:
				cancel_attack("aim_lost")
		Mode.AIR:
			var t := clampf(float(elapsed) / BAO_JUMP_FRAMES, 0., 1.)
			var desired := source_point.lerp(target_point,smoothstep(0.,1.,t))
			var obstruction := move_and_collide(desired - position)
			lift = sin(PI * t) * .88
			squash = -.12 * sin(PI * t)
			tilt = .20 * sin(PI * t)
			if elapsed >= BAO_JUMP_FRAMES:
				land(obstruction)
		Mode.RECOVERY:
			var t := float(elapsed) / (29. if is_bao else 35.)
			squash = (.32 if is_bao else .085) * exp(-4.4 * t) * cos(t * 10.)
			tilt = (.10 if is_bao else .32) * exp(-4. * t) * cos(t * 4.)
			if t >= 1.:
				switch(Mode.APPROACH)
		_:
			var aware: bool = room.result == "battle" and distance < (3.55 if is_bao else 4.75) and room.enemy_can_see(position)
			if aware:
				switch(Mode.APPROACH)
				if cooldown == 0 and distance <= (2.12 if is_bao else 3.88):
					start_attack()
				else:
					var travel := axis if is_bao or distance > 3.62 else (-axis if distance < 2.42 else Vector3.ZERO)
					turn(axis, .11)
					if is_bao:
						lift = hop(travel, true)
					else:
						move_at_speed(travel, 1.68)
			else:
				switch(Mode.ROAM)
				wander_time -= 1
				if wander_time <= 0:
					var a := rng.randf_range(-PI,PI)
					wander_to = room.enemy_ground(position + Vector3(cos(a),0.,sin(a))*rng.randf_range(.72,1.42),radius + .34)
					wander_time = rng.randi_range(95,150)
				var travel := position.direction_to(wander_to) if position.distance_to(wander_to) > .10 else Vector3.ZERO
				turn(travel,.074)
				if is_bao:
					lift = hop(travel, false)
				else:
					move_at_speed(travel, 1.02)
	var moved := before.distance_to(position)
	pose(lift, squash, tilt, moved)

func hop(axis: Vector3, chase: bool) -> float:
	var cycle := 42 if chase else 67
	if axis == Vector3.ZERO and hop_index == 0:
		return 0.
	hop_index = (hop_index + 1) % cycle
	var t := clampf((hop_index - 6.) / 25.,0.,1.)
	if t > 0. and t < 1.:
		move_on_floor(axis * (.057 if chase else .034))
	return sin(PI*t) * (.32 if chase else .23)

func pose(lift: float, squash: float, tilt: float, moved: float) -> void:
	if is_bao and state in [Mode.ROAM,Mode.APPROACH]:
		var prepare := sin(PI * clampf(hop_index/7.,0.,1.)) * .12
		var settle := sin(PI * clampf((hop_index-29.)/8.,0.,1.)) * .14
		squash += prepare + settle - lift*.25
	var ripple := spring * exp(-elapsed*.105) * cos(elapsed*.57) if state == Mode.STAGGER else 0.
	var breath := .012 * sin(room.world_tick * .103 + rng.seed % 7)
	if is_bao:
		torso.position.y = lift
	else:
		walk_blend = move_toward(walk_blend,clampf(moved/.016,0.,1.),.13)
		step_phase += moved / .18 * PI
		for i in feet.size():
			var cycle := step_phase + i * PI
			feet[i].position.y = .12 * maxf(0.,sin(cycle)) * walk_blend
			feet[i].position.z = .07 - .083 * cos(cycle) * walk_blend
			feet[i].rotation.x = -.15 * maxf(0.,sin(cycle)) * walk_blend
		torso.position.y = .033 * absf(sin(step_phase)) * walk_blend
		torso.rotation.z = .09 * sin(step_phase) * walk_blend
		crown.rotation.z = -.065 * sin(step_phase - .38) * walk_blend + .24 * tilt
		crown.rotation.x = -.36 * tilt + .025 * sin(room.world_tick*.18)
		load_fry.position.y = fry_home + .14 * smoothstep(.05,.85,float(elapsed)/windup_frames()) if state == Mode.WINDUP else fry_home
		load_fry.visible = state != Mode.RECOVERY or elapsed >= 15
	var vertical_pivot := .13 if not is_bao else 0.
	var dir := model.global_basis.inverse() * reaction
	var lateral := .49 * squash
	var base := Basis.from_euler(Vector3(tilt,0.,torso.rotation.z))
	var deformation := Basis.from_scale(Vector3(1. + lateral + .45*ripple,1. - squash + .34*ripple + breath,1. + lateral + .45*ripple))
	if absf(ripple) > .001:
		deformation.x -= dir * dir.x * ripple * 1.45
		deformation.z -= dir * dir.z * ripple * 1.45
	torso.basis = base * deformation
	torso.position.y += squash * vertical_pivot
	shadow.scale = Vector3(1. + lift*.32,1.,1. + lift*.32)
	var blink := .20 if (room.world_tick + rng.seed % 101) % 194 < 5 else 1.
	for eye in eyes:
		eye.scale.y = minf(blink, .73 if windup() else 1.)

func use_pigment(original: MeshInstance3D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://enemies/paper_food.gdshader")
	paint.set_shader_parameter("wash_strength", .63 if is_bao else 1.)
	original.material_override = paint


