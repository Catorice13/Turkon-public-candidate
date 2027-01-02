extends RefCounted
## 共用提示只读取战斗状态。白边看玩家的当前打击，红边看敌人尚未结束的危险。

const Fighter = preload("res://combat/fighter.gd")
const Foe = preload("res://combat/foe.gd")
const Strike = preload("res://combat/data/strike_def.gd")
const Path = preload("res://combat/weapon_path.gd")
const OUTLINE = preload("../../enemies/jiao_pilot/lab/shared/hint_outline.gdshader")
enum { NONE, FAR, NEAR, WARNING }
const COLORS := [Color.TRANSPARENT, Color("272c298a"), Color("fff7d5d6"), Color("c73529ee")]
const WIDTHS := [0., 1.2, 1.9, 2.5]

var current := NONE
var shells: Array[MeshInstance3D] = []
var _flex: Array[MeshInstance3D] = []


func register_surface(source: MeshInstance3D) -> void:
	if source.mesh == null or source.mesh is ImmediateMesh or source.get_meta(&"skip_edge", false):
		return
	if detail(source.name):
		return
	var shell := MeshInstance3D.new()
	shell.name = "HintEdge"
	shell.mesh = source.mesh
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = OUTLINE
	# 地面冰轨、融化和预警依次为 0、1、2。外缘仍受实体深度遮挡。
	paint.render_priority = 3
	paint.set_shader_parameter("depth_offset", .18)
	paint.set_shader_parameter("pivot_local", source.get_aabb().get_center())
	shell.material_override = paint
	shell.hide()
	source.add_child(shell)
	if source.skin != null:
		shell.skin = source.skin
		shell.skeleton = shell.get_path_to(source.get_node(source.skeleton))
	if source.get_blend_shape_count() > 0:
		_flex.append(shell)
	shells.append(shell)


## 五官、馅料、附着物与特效不算身子的外壳。未命名的新壳体默认算。
static func detail(part: String) -> bool:
	for word in ["Eye", "Iris", "Pupil", "Lid_", "Glint", "White_", "Brow", "Spark", "Filling",
			"Mince", "Kernels", "Ink_", "GlazeMarks", "Snowball", "Strand", "CheesePool"]:
		if word in part:
			return true
	return "Mouth" in part and not "Mouthpiece" in part


func present(foe: Foe) -> void:
	var next := NONE
	# 登场、转换和开场时打不动，也就不亮。影分身时三个身子要一个样，真身也不亮。
	if foe.vulnerable() and not (foe.has_method("split") and foe.split()):
		if dangerous(foe):
			next = WARNING
		else:
			for fighter: Fighter in foe.battle.fighters:
				next = maxi(next, _reach(fighter, foe))
				if next == NEAR:
					break
	set_edge(next)
	if current != NONE:
		for shell in _flex:
			var source := shell.get_parent() as MeshInstance3D
			for i in source.get_blend_shape_count():
				shell.set_blend_shape_value(i, source.get_blend_shape_value(i))


func set_edge(value: int) -> void:
	if current == value:
		return
	current = value
	for shell in shells:
		shell.visible = value != NONE
		if value != NONE:
			shell.material_override.set_shader_parameter("pigment", COLORS[value])
			shell.material_override.set_shader_parameter("line_px", WIDTHS[value])


static func dangerous(foe: Foe) -> bool:
	if not foe.alive() or foe.state != Foe.State.ATTACK or foe.run == null:
		return false
	for strike in foe.run.def.strikes:
		# 弹、冲击波和水镜花生放出去以后，危险在它们自己身上，不在敌人身上。叫小的出来不伤人。
		if strike.shape == Strike.Shape.SUMMON:
			continue
		if strike.shape in [Strike.Shape.WAVE, Strike.Shape.FAN, Strike.Shape.SEED, Strike.Shape.CAST] or (strike.shape == Strike.Shape.SHOT and strike.beam == null):
			if _pending_shot(strike, foe.run.clock):
				return true
		elif foe.run.clock <= strike.close_tick:
			return true
	return false


static func _pending_shot(s: Strike, clock: int) -> bool:
	if clock < s.open_tick:
		return true
	if s.every_ticks <= 0:
		return false
	var last := s.close_tick - (s.close_tick - s.open_tick) % s.every_ticks
	return clock < last


static func _reach(f: Fighter, foe: Foe) -> int:
	if not f.alive() or f.state == Fighter.State.DODGE or f.push.length() > .05:
		return NONE
	for e in f.battle.events:
		if e.kind == &"hit" and e.target == f and e.dealt:
			return NONE
	var run := f.run
	var action := f.weapon.recipe().charge if f.state == Fighter.State.CHARGE else null
	if run != null:
		action = run.def
	elif action == null or f.charge_ticks < f.weapon.recipe().charge_min_ticks:
		var index := f.weapon.combo_index
		var layers: int = f.battle.layers(f) if f.weapon.replaced(index) else 0
		action = f.weapon.step_action(index, layers)
	if run == null:
		action = f.grown(action)
	var clock := run.clock if run != null else 0
	var facing := f.aim if clock < action.first_open() else f.facing
	var state := NONE
	for i in action.strikes.size():
		var s := action.strikes[i]
		if clock >= s.close_tick or (run != null and run.struck[i].has(foe)):
			continue
		var hit := false
		if s.shape == Strike.Shape.SHOT and s.beam == null:
			if not _pending_shot(s, clock):
				continue
			hit = _in_lane(f, facing, s, foe)
		elif s.beam != null:
			var tip := f.global_position + facing * s.beam.length
			var point := Geometry3D.get_closest_point_to_segment(foe.global_position, f.global_position, tip)
			hit = point.distance_to(foe.global_position) <= s.beam.radius + foe.radius()
		else:
			hit = Path.touches(f.global_position, facing, s, Path.phase(s, clock), 1., foe.global_position, foe.radius())
		if hit and f.battle.clear_line(f.global_position, foe.global_position):
			return NEAR
		state = FAR
	return state


static func _in_lane(f: Fighter, facing: Vector3, s: Strike, foe: Foe) -> bool:
	var ring := s.spread_deg >= 360.
	var reach := s.shot.speed * s.shot.life_ticks / 60.
	for i in s.shot_count:
		var turn := float(i) / s.shot_count if ring else (float(i)/(s.shot_count-1)-.5 if s.shot_count > 1 else 0.)
		var way := facing.rotated(Vector3.UP, deg_to_rad(f.battle.spread(f, s.spread_deg))*turn)
		var from := f.global_position + (way if ring else facing)*s.reach
		var point := Geometry3D.get_closest_point_to_segment(foe.global_position, from, from + way*reach)
		if s.shot.span > 0.:
			var away := foe.global_position - from
			var along := away.dot(way)
			var margin := foe.radius() + s.shot.radius
			if along >= -margin and along <= reach + margin and absf(away.dot(way.cross(Vector3.UP))) <= s.shot.span*.5 + foe.radius():
				return true
		elif point.distance_to(foe.global_position) <= foe.radius() + s.shot.radius:
			return true
	return false
