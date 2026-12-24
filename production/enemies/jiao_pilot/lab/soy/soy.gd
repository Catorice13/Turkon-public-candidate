extends "res://enemies/ground_enemy.gd"
const Visual = preload("res://soy/visual.gd")
const Flight = preload("res://soy/flight.gd")
static var recipe: Dictionary = preload("res://soy/enemy.soy_unsweetened.json").data

enum Mode { WALK, CHARGE, FOLLOW_THROUGH, HIT, DEAD }
var mode := Mode.WALK
var is_bao := false
var max_hp := int(recipe.hp)
var hp := max_hp
var rng := RandomNumberGenerator.new()
var age := 0.
var cooldown := 0.
var stroll := Vector3.ZERO
var stroll_left := 0.
var pace := Vector3.ZERO
var axis := Vector3.BACK
var origin := Vector3.ZERO
var reach := 0.
var action_id := 0
var skin_ready := true
var aim_locked := false
var warning := MeshInstance3D.new()
var warning_mesh := PlaneMesh.new()
var warning_paint := ShaderMaterial.new()

func setup(arena: Node3D, seed_value: int) -> void:
	room = arena
	rng.seed = seed_value
	radius = .42
	facing = Vector3.BACK
	model = Visual.new()
	add_child(model)
	register_surface(model.shell)
	for foot in model.feet: register_surface(foot,false)
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = .95
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = .48
	add_child(collider)
	collision_layer = 2
	collision_mask = 2
	var pick := StaticBody3D.new()
	pick.collision_layer = 4
	pick.collision_mask = 0
	pick.set_meta("target",self)
	pick.add_child(collider.duplicate())
	add_child(pick)
	warning.mesh = warning_mesh
	warning_paint.shader = preload("res://soy/warning.gdshader")
	warning_paint.render_priority = -9
	warning.material_override = warning_paint
	warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(warning)
	warning.top_level = true
	warning.hide()
	var shadow := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(1.52,1.33)
	shadow.mesh = ground
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shared/foot.gdshader")
	shadow.material_override = ink
	shadow.position.y = .018
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func windup() -> bool:
	return mode == Mode.CHARGE

func cancel_attack(reason: String) -> void:
	if not windup(): return
	mode = Mode.WALK
	warning.hide()
	set_edge(Edge.NONE)
	cooldown = .52
	room.enemy_fact("cancel",self,{"action":action_id,"reason":reason,"committed":false})

func stop_move() -> void:
	cancel_attack("room_ended")
	pace = Vector3.ZERO

func receive_damage(amount: int, incoming: Vector3, impact_level: int) -> bool:
	if mode == Mode.DEAD: return false
	hp = maxi(0,hp-amount)
	show_impact(incoming,.47)
	if hp == 0:
		cancel_attack("death")
		age = 0.
		pace = Vector3.ZERO
		mode = Mode.DEAD
		set_edge(Edge.NONE)
		collision_layer = 0
		collision_mask = 0
		for pick in find_children("*","StaticBody3D",true,false): pick.collision_layer = 0
		return true
	if queue_impact(incoming, impact_level):
		cancel_attack("hit")
		age = 0.
		pace = Vector3.ZERO
		mode = Mode.HIT
	return false

func update_attack_geometry() -> void:
	axis = facing
	origin = position + axis*.57
	reach = Flight.clear_travel(room,origin,axis,recipe.range_m,recipe.width_m)
	warning_mesh.size = Vector2(recipe.width_m,maxf(.001,reach))
	warning.global_position = origin + axis*reach*.5 + Vector3.UP*.035
	warning.rotation.y = model.rotation.y

func begin_attack(direction: Vector3) -> bool:
	turn(direction,PI)
	update_attack_geometry()
	if reach < .35: return false
	mode = Mode.CHARGE
	age = 0.
	pace = Vector3.ZERO
	action_id = room.next_id()
	aim_locked = false
	warning_paint.set_shader_parameter("readiness",0.)
	warning.show()
	room.enemy_fact("enemy_windup",self,{"action":action_id,"width_m":recipe.width_m,"reach_m":reach})
	room.sound("cast",-24.,.98)
	return true

func release() -> void:
	mode = Mode.FOLLOW_THROUGH
	age = 0.
	cooldown = recipe.cooldown_s
	skin_ready = false
	model.sheet.hide()
	warning.hide()
	var commit: Dictionary = room.enemy_fact("commit",self,{"action":action_id,"style":"soy_sheet"})
	var strike: Dictionary = room.enemy_fact("strike",self,{"action":action_id,"strike":1,"parent":commit.id})
	room.soy_fx.launch(self,origin,axis,reach,model.launch_height(),recipe,false,{
		"action":action_id,"strike":1,"faction":"enemy","source":"soy_sheet","weapon":"",
		"original_source":str(name),"parent_event_id":strike.id,"root_event_id":commit.id,"amount":recipe.damage})

func advance_tick() -> void:
	if not visible: return
	advance_feedback()
	var dt := TICK_SECONDS
	age += dt
	cooldown = maxf(0.,cooldown-dt)
	var before := global_position
	var displaced := advance_knockback() if mode != Mode.DEAD and room.result == "battle" else Vector3.ZERO
	var pitch := 0.
	var hurt := 0.
	var dead := 0.
	var throw_progress := 0.
	if windup() and room.result != "battle": cancel_attack("room_ended")
	match mode:
		Mode.CHARGE:
			if not aim_locked:
				var target_axis: Vector3 = (room.hero.position - position).slide(Vector3.UP).normalized()
				turn(target_axis,12. * dt)
				aim_locked = age + .000001 >= recipe.windup_s - recipe.aim_lock_lead_s
				update_attack_geometry()
			elif displaced != Vector3.ZERO:
				# A shove moves the origin while the locked heading stays fixed.
				update_attack_geometry()
			warning.visible = reach >= .05
			if aim_locked and not warning.visible:
				cancel_attack("blocked")
				return
			var t := minf(1.,(age+.000001)/recipe.windup_s)
			pitch = -.20*smoothstep(0.,.30,t) + .68*smoothstep(.68,1.,t)
			warning_paint.set_shader_parameter("readiness",t)
			throw_progress = smoothstep(.65,1.,t)
			if t >= 1.:
				model.pose(dt,Vector3.ZERO,pitch,0.,0.,true,throw_progress)
				release()
				return
		Mode.FOLLOW_THROUGH:
			pitch = .48*(1.-smoothstep(.055,.44,age)) - .065*sin(PI*smoothstep(.19,.49,age))
			if age >= recipe.recovery_s:
				mode = Mode.WALK
				skin_ready = true
		Mode.HIT:
			hurt = exp(-age*13.)
			if age > .23:
				mode = Mode.WALK
				skin_ready = true
		Mode.DEAD:
			dead = smoothstep(.03,.40,age)
			pitch = -.35*dead
			if age > .43: hide()
		Mode.WALK:
			var delta: Vector3 = room.hero.position - position
			var aware: bool = room.result == "battle" and delta.length() < recipe.notice_m and room.enemy_can_see(position)
			if aware and cooldown <= 0. and delta.length() <= recipe.trigger_m and begin_attack(delta.normalized() if delta.length()>.01 else facing):
				model.pose(dt,Vector3.ZERO,0.,0.,0.,skin_ready)
				return
			var desired := Vector3.ZERO
			if aware:
				desired = delta.normalized() * (1.43 if delta.length()>2.16 else (-.73 if delta.length()<1.42 else .0))
				turn(delta.normalized(),.13)
			elif room.result in ["battle","approach"]:
				stroll_left -= dt
				if stroll_left <= 0.:
					stroll_left = rng.randf_range(.80,1.70)
					stroll = facing.rotated(Vector3.UP,rng.randf_range(-1.60,1.60)) if rng.randf()>.23 else Vector3.ZERO
				turn(stroll,.095)
				desired = stroll*.74
			pace = pace.move_toward(desired,dt*(6.4 if desired.length()>pace.length() else 8.5))
			move_at_speed(pace.normalized(),pace.length(),dt)
	model.pose(dt,global_position-before,pitch,hurt,dead,skin_ready,throw_progress)
