extends "res://enemies/ground_enemy.gd"
const Visual = preload("res://milk/visual.gd")
const Rays = preload("res://milk/rays.gd")
const RECIPE: Dictionary = preload("res://milk/enemy.milk.json").data
enum Mode { WALK, AIM, PRIME, SPRAY, REST, HIT, DEAD }
var mode := Mode.WALK
var is_bao := false
var hp := int(RECIPE.hp)
var cooldown := .70
var age := 0
var action_id := 0
var pace := Vector3.ZERO
var stroll := Vector3.ZERO
var idle_left := 0.
var rng := RandomNumberGenerator.new()
var warning := MeshInstance3D.new()
var warning_mesh := PlaneMesh.new()
var warning_paint := ShaderMaterial.new()
var locked_heading := Vector3.BACK

func setup(arena: Node3D, seed_value: int) -> void:
	room = arena
	rng.seed = seed_value
	radius = .34
	facing = Vector3.BACK
	model = Visual.new()
	add_child(model)
	register_surface(model.shell)
	register_surface(model.seal)
	for foot in model.feet: register_surface(foot,false)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.42
	shape.radius = radius
	collider.shape = shape
	collider.position.y = shape.height*.5
	add_child(collider)
	collision_layer = 2
	collision_mask = 2
	var pick := StaticBody3D.new()
	pick.collision_layer = 4
	pick.collision_mask = 0
	pick.set_meta("target",self)
	pick.add_child(collider.duplicate())
	add_child(pick)
	var shadow := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(1.12,1.0)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shared/foot.gdshader")
	shadow.mesh = ground
	shadow.material_override = ink
	shadow.position.y = .023
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	warning.mesh = warning_mesh
	warning_paint.shader = preload("res://soy/warning.gdshader")
	warning_paint.render_priority = -9
	warning.material_override = warning_paint
	warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(warning)
	warning.top_level = true
	warning.hide()

func windup() -> bool:
	return mode in [Mode.AIM,Mode.PRIME,Mode.SPRAY]

func spraying() -> bool:
	return mode == Mode.SPRAY

func jet_origin() -> Vector3:
	var muzzle: Vector3 = model.muzzle()
	return Vector3(muzzle.x,position.y+Rays.HEIGHT,muzzle.z)

func stop_move() -> void:
	cancel_attack("room_ended")
	pace = Vector3.ZERO

func cancel_attack(reason: String) -> void:
	if not windup(): return
	var committed := spraying()
	mode = Mode.REST
	age = 0
	cooldown = RECIPE.cooldown_s if committed else .73
	warning.hide()
	set_edge(Edge.NONE)
	room.enemy_fact("cancel",self,{"action":action_id,"reason":reason,"committed":committed})

func receive_damage(amount: int, incoming: Vector3, impact_level: int) -> bool:
	if mode == Mode.DEAD or amount <= 0: return false
	hp = maxi(0,hp-amount)
	show_impact(incoming,.78)
	if hp == 0:
		cancel_attack("death")
		mode = Mode.DEAD
		age = 0
		set_edge(Edge.NONE)
		collision_layer = 0
		collision_mask = 0
		for pick in find_children("*","StaticBody3D",true,false): pick.collision_layer = 0
		return true
	if queue_impact(incoming,impact_level):
		cancel_attack("hit")
		mode = Mode.HIT
		age = 0
		pace = Vector3.ZERO
	return false

func begin_attack() -> void:
	mode = Mode.AIM
	age = 0
	pace = Vector3.ZERO
	action_id = room.next_id()
	warning.show()
	room.enemy_fact("enemy_windup",self,{"action":action_id,"attack":"milk_ray","width_m":RECIPE.width_m})
	room.sound("cast",-27.,1.28)

func forecast(lead: float) -> Vector3:
	var motion: Vector3 = room.last_motion
	return (room.hero.position+(motion*lead).limit_length(.34)-position).slide(Vector3.UP).normalized()

func update_warning(progress: float) -> void:
	var origin := jet_origin()
	var line: Dictionary = room.milk_rays.arena_limit(origin,facing,RECIPE.width_m)
	var length := maxf(.015,float(line.along)*lerpf(.13,1.,smoothstep(.0,1.,progress)))
	warning_mesh.size = Vector2(RECIPE.width_m,length)
	warning.global_position = Vector3(origin.x,position.y+.038,origin.z)+facing*length*.5
	warning.rotation.y = atan2(facing.x,facing.z)
	warning_paint.set_shader_parameter("readiness",progress)

func advance_tick() -> void:
	if not visible: return
	advance_feedback()
	age += 1
	cooldown = maxf(0.,cooldown-TICK_SECONDS)
	var before := position
	if mode != Mode.DEAD and room.result == "battle": advance_knockback()
	if windup() and room.result != "battle": cancel_attack("room_ended")
	var ready := 0.
	var fill := 0.
	var death := 0.
	match mode:
		Mode.WALK:
			var gap: Vector3 = room.hero.position-position
			var aware: bool = room.result == "battle" and gap.length() <= RECIPE.notice_m and room.enemy_can_see(position)
			if aware and gap.length() <= RECIPE.trigger_m and cooldown <= 0.:
				begin_attack()
			else:
				var desired := Vector3.ZERO
				if aware:
					turn(gap.normalized(),.128)
					desired = gap.normalized()*(1.24 if gap.length() > 2.6 else 0.)
				else:
					idle_left -= TICK_SECONDS
					if idle_left <= 0.:
						idle_left = rng.randf_range(.55,1.65)
						stroll = facing.rotated(Vector3.UP,rng.randf_range(-1.8,1.8)) if rng.randf()>.28 else Vector3.ZERO
					turn(stroll,.078)
					desired = stroll*.62
				pace = pace.move_toward(desired,.083)
				move_at_speed(pace.normalized(),pace.length())
		Mode.AIM:
			var progress := minf(1.,float(age)/float(RECIPE.windup_ticks))
			ready = smoothstep(0.,.87,progress)
			turn(forecast(6.2),.109)
			if age >= int(RECIPE.windup_ticks):
				mode = Mode.PRIME
				locked_heading = facing
				age = 0
				warning.hide()
				room.enemy_fact("milk_prime",self,{"action":action_id,"prime_ticks":RECIPE.prime_ticks})
		Mode.PRIME:
			ready = 1.
			fill = smoothstep(0.,float(RECIPE.prime_ticks),float(age))
			if age >= int(RECIPE.prime_ticks):
				mode = Mode.SPRAY
				age = 0
				model.pose(TICK_SECONDS,position-before,ready,1.,true,0.)
				var commit: Dictionary = room.enemy_fact("commit",self,{"action":action_id,"style":"milk_ray"})
				var strike: Dictionary = room.enemy_fact("strike",self,{"action":action_id,"strike":1,"parent":commit.id})
				room.milk_rays.start(self,jet_origin(),locked_heading,RECIPE.width_m,RECIPE.stream_ticks,false,
					{"faction":"enemy","action":action_id,"strike":1,"source":"milk_ray","weapon":"","original_source":str(name),
					"parent_event_id":strike.id,"root_event_id":commit.id,"amount":int(RECIPE.damage)})
				return
		Mode.SPRAY:
			ready = 1.
			fill = 1.
			turn(forecast(2.5),.023*smoothstep(0.,18.,float(age)))
			if age >= int(RECIPE.stream_ticks):
				mode = Mode.REST
				age = 0
				cooldown = RECIPE.cooldown_s
		Mode.REST:
			ready = 1.-smoothstep(0.,23.,float(age))
			if age >= 25: mode = Mode.WALK
		Mode.HIT:
			if age >= 14: mode = Mode.WALK
		Mode.DEAD:
			death = smoothstep(0.,27.,float(age))
			if age >= 27: hide()
	model.pose(TICK_SECONDS,position-before,ready,fill,spraying(),death)
	if mode == Mode.AIM:
		update_warning(float(age)/float(RECIPE.windup_ticks))
