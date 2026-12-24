extends "res://enemies/ground_enemy.gd"
## A hop and an attack have independent clocks. The warning stays on the collision floor.
const Visual = preload("res://stick/stick_visual.gd")
const Warning = preload("res://enemies/warning.gd")
static var recipe: Dictionary = preload("res://stick/enemy.stick_explosive.json").data
enum Mode { ROAM, APPROACH, WINDUP, RECOVERY, STAGGER, DEAD }
var state := Mode.ROAM
var is_bao := false
var max_hp := int(recipe.hp)
var hp := max_hp
var rng := RandomNumberGenerator.new()
var warning := Warning.new()
var shadow := MeshInstance3D.new()
var wait := 0.
var elapsed := 0.
var cooldown := 0.
var attack_id := 0
var scorch := 0.
var phase := 1.
var stride := 0.
var hop_time := .8
var hop_height := 0.
var heading := Vector3.BACK
var last_burst := Vector3.ZERO

func setup(arena: Node3D, _bao: bool, seed_value: int) -> void:
	room = arena
	rng.seed = seed_value
	radius = .33
	model = Visual.new()
	add_child(model)
	for mesh in model.parts: register_surface(mesh)
	collision_layer = 2
	collision_mask = 2
	var shape := CapsuleShape3D.new()
	shape.height = 1.49
	shape.radius = radius
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = shape.height*.5
	add_child(collider)
	var pick := StaticBody3D.new()
	pick.collision_layer = 4
	pick.collision_mask = 0
	pick.set_meta("target",self)
	pick.add_child(collider.duplicate())
	add_child(pick)
	var paper := PlaneMesh.new()
	paper.size = Vector2(1.12,.82)
	shadow.mesh = paper
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shared/foot.gdshader")
	shadow.material_override = ink
	shadow.position.y = .024
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	add_child(warning)
	warning.set_shape(Vector3.ZERO,Vector3.ZERO,Vector3.BACK,recipe.radius_m)
	facing = Vector3.BACK
	wait = rng.randf_range(.3,1.)

func windup() -> bool:
	return state == Mode.WINDUP

func stop_move() -> void:
	cancel_attack("room_ended")

func start_attack() -> void:
	if state != Mode.APPROACH or cooldown > 0. or not room.enemy_can_see(position): return
	state = Mode.WINDUP
	elapsed = 0.
	attack_id = room.next_id()
	warning.set_readiness(0.)
	warning.show()
	room.enemy_fact("enemy_windup",self,{"action":attack_id,"attack":"oil","radius_m":recipe.radius_m,"windup_seconds":recipe.windup_seconds})
	room.sound("cast",-23.,1.26)

func burst() -> void:
	state = Mode.RECOVERY
	elapsed = 0.
	warning.hide()
	last_burst = position
	scorch = recipe.char_seconds
	cooldown = recipe.cooldown_seconds
	var commit: Dictionary = room.enemy_fact("commit",self,{"action":attack_id,"style":"stick_oil"})
	var strike: Dictionary = room.enemy_fact("strike",self,{"action":attack_id,"strike":1,"parent":commit.id})
	room.oil.launch(self,last_burst,recipe,false,{"action":attack_id,"strike":1,"faction":"enemy","source":"oil","original_source":str(name),"weapon":"","root_event_id":commit.id,"parent_event_id":strike.id,"amount":recipe.damage})

func cancel_attack(reason: String) -> void:
	if not windup(): return
	room.enemy_fact("cancel",self,{"action":attack_id,"reason":reason,"committed":false})
	warning.hide()
	set_edge(Edge.NONE)
	cooldown = maxf(cooldown,.55)
	state = Mode.APPROACH
	elapsed = 0.

func receive_damage(amount: int, incoming: Vector3, impact_level: int) -> bool:
	if state == Mode.DEAD: return false
	hp = maxi(0,hp-amount)
	show_impact(incoming, .74+model.lift)
	if hp == 0:
		cancel_attack("death")
		elapsed = 0.
		state = Mode.DEAD
		set_edge(Edge.NONE)
		collision_layer = 0
		collision_mask = 0
		for pick in find_children("*","StaticBody3D",true,false): pick.collision_layer = 0
		return true
	if queue_impact(incoming, impact_level):
		cancel_attack("hit")
		state = Mode.STAGGER
		elapsed = 0.
	return false

func begin_hop(delta: Vector3, chase: bool) -> void:
	phase = 0.
	heading = delta.normalized()
	hop_time = .73 if chase else .91
	stride = minf(recipe.hop_m if chase else .58, maxf(0.,delta.length()-(.76 if chase else .03)))
	hop_height = recipe.hop_height_m * (.62+.38*stride/recipe.hop_m) if chase else .22

func advance_tick() -> void:
	if not visible: return
	advance_feedback()
	var dt := TICK_SECONDS
	elapsed += dt
	cooldown = maxf(0.,cooldown-dt)
	scorch = maxf(0.,scorch-dt)
	if state != Mode.DEAD and room.result == "battle":
		advance_knockback()
	var delta: Vector3 = room.hero.position-position
	if windup() and room.result != "battle": cancel_attack("room_ended")
	var active: bool = room.result == "battle" and delta.length() < recipe.notice_m and room.enemy_can_see(position)
	var pressure := 0.
	var pain := 0.
	var death := 0.
	if state == Mode.DEAD:
		death = smoothstep(.055,.42,elapsed)
		if elapsed >= .44: hide()
	elif state == Mode.STAGGER:
		pain = 1.-smoothstep(.01,.24,elapsed)
		if elapsed >= .25: state = Mode.ROAM
	elif state == Mode.RECOVERY:
		pain = exp(-elapsed*7.) * cos(26.*elapsed)
		if elapsed >= recipe.recovery_seconds: state = Mode.ROAM
	else:
		if not windup():
			state = Mode.APPROACH if active else Mode.ROAM
			if active and delta.length() <= recipe.trigger_m: start_attack()
		if phase >= 1.:
			wait -= dt
			if active:
				turn(delta, .20)
				if delta.length()>.84 or windup(): begin_hop(delta, true)
			elif wait<=0. and room.result in ["approach","battle"]:
				var axis := facing.rotated(Vector3.UP,rng.randf_range(-1.6,1.6))
				var wander_to: Vector3 = room.enemy_ground(position+axis*.62,radius+.14)
				wait = rng.randf_range(.55,1.55)
				begin_hop(wander_to-position,false)
	if phase < 1.:
		var previous := phase
		phase = minf(1.,phase+dt/hop_time)
		if state in [Mode.DEAD, Mode.STAGGER]:
			stride = 0.
			hop_height = move_toward(hop_height,0.,dt*2.5)
		elif phase < .27:
			if active:
				heading = delta.normalized()
				stride = minf(recipe.hop_m,maxf(0.,delta.length()-.76))
			turn(heading,.24)
		elif stride>0.:
			var travel := smoothstep(.27,.67,phase)-smoothstep(.27,.67,previous)
			if travel>0. and move_on_floor(heading*stride*travel): stride = 0.
	if windup():
		pressure = minf(1.,elapsed/recipe.windup_seconds)
		warning.set_readiness(pressure)
		if elapsed+.000001 >= recipe.windup_seconds: burst()
	var burn := smoothstep(0.,.88,scorch/recipe.char_seconds)
	model.pose(dt,phase,hop_height,pressure,burn,pain,death)
	shadow.scale = Vector3.ONE*(1.+model.lift*.6)*(1.-death)
