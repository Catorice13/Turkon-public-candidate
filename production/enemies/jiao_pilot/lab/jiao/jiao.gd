extends "res://enemies/ground_enemy.gd"
const VISUAL = preload("res://jiao/jiao_visual.gd")
const PATTERN = preload("res://jiao/fan_pattern.gd")
enum Mode { ROAM, APPROACH, WINDUP, RECOVERY, STAGGER, DEAD }
var is_bao := false
var hp := 240
var max_hp := 240
var state := Mode.ROAM
var elapsed := 0
var cooldown := 0
var attack_id := 0
var strike_id := 0
var reaction := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var wander_time := 0.0
var wander_to := Vector3.ZERO
var locked_axis := Vector3.FORWARD
var source_point := Vector3.ZERO
var warning:=MeshInstance3D.new()
var warning_paint:=ShaderMaterial.new()
var attack_age := 0.0
var gait_distance := 0.0
static var attack: Dictionary = preload("res://jiao/enemy.jiao_pig_corn.json").data.attack
var shadow:=MeshInstance3D.new()
func setup(arena: Node3D, _bao: bool, seed_value: int) -> void:
	room=arena;radius=.46;rng.seed=seed_value
	model=VISUAL.new();add_child(model)
	for part in model.rig.find_children("*", "MeshInstance3D", true, false):
		if part.name.contains("Wrapper") or part.name.contains("Pleats") or part.name.contains("Ear") or part.name.contains("Snout"):
			register_surface(part)
	var shape:=CylinderShape3D.new();shape.radius=radius;shape.height=.63
	var collider:=CollisionShape3D.new();collider.shape=shape;collider.position.y=.32;add_child(collider)
	collision_layer=2;collision_mask=2
	var pick:=StaticBody3D.new();pick.collision_layer=4;pick.collision_mask=0;pick.set_meta("target",self)
	var envelope:=CollisionShape3D.new();var sphere:=SphereShape3D.new();sphere.radius=.58;envelope.shape=sphere;envelope.position.y=.45;pick.add_child(envelope);add_child(pick)
	var plane:=PlaneMesh.new();plane.size=Vector2.ONE*(2.*PATTERN.RANGE+.1);warning.mesh=plane;warning_paint.shader=preload("res://jiao/fan_warning.gdshader");warning.material_override=warning_paint;warning.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warning_paint.render_priority = -9
	warning_paint.set_shader_parameter("radius", PATTERN.RANGE)
	warning_paint.set_shader_parameter("half_angle", PATTERN.FAN_ANGLE * .5)
	warning_paint.set_shader_parameter("intervals", float(attack.projectile_count - 1))
	room.add_child(warning);warning.hide()
	var shadow_plane:=PlaneMesh.new();shadow_plane.size=Vector2(1.48,.99);shadow.mesh=shadow_plane
	var paint:=ShaderMaterial.new();paint.shader=preload("res://shared/foot.gdshader");shadow.material_override=paint;shadow.position.y=.027;shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(shadow)
	facing=Vector3(-.40,0,.91).normalized();model.rotation.y=atan2(facing.x,facing.z)
	wander_to=position;wander_time=rng.randf_range(.15,1.3)
func windup() -> bool:return state==Mode.WINDUP
func ray_contact_height() -> float:
	return .66

func stop_move() -> void:cancel_attack("room_ended")
func start_attack() -> void:
	if not room.enemy_can_see(position):return
	locked_axis=position.direction_to(room.hero.position).slide(Vector3.UP).normalized()
	if locked_axis.length_squared()<.1:locked_axis=facing
	# Aim is captured at the start of falling and remains fixed throughout charging.
	model.rotation.y=atan2(locked_axis.x,locked_axis.z);facing=locked_axis
	source_point=position+locked_axis*.44
	attack_id=room.next_id();strike_id=0;attack_age=0.;elapsed=0;state=Mode.WINDUP
	warning_paint.set_shader_parameter("readiness", 0.)
	warning.position=source_point+Vector3.UP*.033;warning.rotation.y=model.rotation.y;warning.show()
	room.enemy_fact("enemy_windup",self,{"action":attack_id,"attack":"corn_fan","range_m":PATTERN.RANGE,"angle_rad":PATTERN.FAN_ANGLE,"windup_seconds":attack.windup_seconds,"aim":[locked_axis.x,0.,locked_axis.z],"from":[source_point.x,0.,source_point.z]})
func release_attack() -> void:
	warning.hide();state=Mode.RECOVERY
	var commit: Dictionary=room.enemy_fact("commit",self,{"action":attack_id,"style":"jiao_corn","aim":[locked_axis.x,0.,locked_axis.z]})
	var strike: Dictionary=room.enemy_fact("strike",self,{"action":attack_id,"strike":1,"parent":commit.id})
	strike_id=strike.id
	room.corn.launch(self,source_point,locked_axis,int(attack.projectile_count),false,{"faction":"enemy","weapon":"","source_weapon_instance_id":"","action":attack_id,"strike":1,"source":"corn","original_source":str(name),"parent_event_id":strike.id,"root_event_id":commit.id,"base":11.,"speed_mps":attack.projectile_speed_mps})
	room.sound("thrust1",-21.,1.48)
func cancel_attack(reason: String) -> void:
	if state==Mode.WINDUP:
		room.enemy_fact("cancel",self,{"action":attack_id,"reason":reason,"committed":false})
	warning.hide()
	if state in [Mode.WINDUP,Mode.RECOVERY]:state=Mode.STAGGER;elapsed=0;cooldown=maxi(30,cooldown)
func receive_damage(amount: int, incoming: Vector3, impact_level: int) -> bool:
	if state == Mode.DEAD: return false
	hp = maxi(0,hp-amount)
	show_impact(incoming, .43)
	if hp == 0:
		cancel_attack("death")
		elapsed = 0
		set_edge(Edge.NONE)
		state=Mode.DEAD;collision_layer=0;collision_mask=0
		for node in find_children("*","StaticBody3D",true,false):node.collision_layer=0
		return true
	if queue_impact(incoming, impact_level):
		cancel_attack("hit")
		state = Mode.STAGGER
		elapsed = 0
	return false
func advance_tick() -> void:
	elapsed+=1;cooldown=maxi(0,cooldown-1)
	advance_feedback()
	var dt:=TICK_SECONDS
	var before:=position
	if state==Mode.DEAD:
		model.animate(dt,0.,false,0.,smoothstep(4.,29.,elapsed))
		shadow.scale=Vector3.ONE*(1.-smoothstep(8.,29.,elapsed))
		if elapsed>=30:hide()
		return
	if room.result not in ["approach","battle"]:
		model.animate(dt,0.,false,0.);return
	var displaced := advance_knockback()
	if state == Mode.WINDUP and displaced != Vector3.ZERO:
		source_point += displaced
		warning.global_position = source_point + Vector3.UP*.033
	match state:
		Mode.STAGGER:
			if elapsed>=15:state=Mode.APPROACH;elapsed=0
		Mode.WINDUP,Mode.RECOVERY:
			attack_age = elapsed * dt
			if state == Mode.WINDUP:
				var progress := clampf(attack_age / float(attack.windup_seconds), 0., 1.)
				warning_paint.set_shader_parameter("readiness", progress)
				if progress >= 1.: release_attack()
			elif attack_age >= attack.windup_seconds + attack.endlag_seconds:
				state=Mode.APPROACH;elapsed=0;cooldown=rng.randi_range(110,155)
		_:
			var gap: Vector3=room.hero.position-position
			var aware: bool=room.result=="battle" and gap.length()<4.8 and room.enemy_can_see(position)
			if aware:
				state=Mode.APPROACH
				if cooldown==0 and gap.length()<3.18:start_attack()
				else:
					turn(gap.normalized(),.075)
					walk_at_speed(gap.normalized(),.85 if gap.length()>1.6 else .38)
			else:
				state=Mode.ROAM;wander_time-=dt
				if wander_time<=0.:
					var angle:=rng.randf_range(-PI,PI)
					wander_to=room.enemy_ground(position+Vector3(cos(angle),0,sin(angle))*rng.randf_range(.45,1.25),radius+.14)
					wander_time=rng.randf_range(1.8,3.6)
				var gap_wander:=wander_to-position
				if gap_wander.length()>.09:
					turn(gap_wander.normalized(),.045);walk_at_speed(gap_wander.normalized(),.48)
	var moved:=before.distance_to(position)
	gait_distance+=moved
	model.animate(dt,moved,state in [Mode.WINDUP,Mode.RECOVERY],attack_age,0.,attack.windup_seconds,flow_brace,flow_axis)

func walk_at_speed(axis: Vector3, speed: float) -> void:
	# Pleats recover slowly, then push the same collision body through the shared metre API.
	var push:=.28+.90*pow(absf(sin(model.phase+.12)),.8)
	move_at_speed(axis,speed*push)
