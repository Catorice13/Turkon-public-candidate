extends Node3D
## 敌人的占位表演：现成模型加挤压、蹦跳和地面预警。

const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const Models = preload("models.gd")
const Market = preload("foes/market.gd")
const Chocolate = preload("foes/chocolate.gd")
const Ice = preload("foes/ice.gd")
const Lasagna = preload("foes/lasagna.gd")
const Tea = preload("../../enemies/mall_four/tea/tea.gd")
const Qingtuan = preload("foes/qingtuan.gd")
const QingtuanBowl = preload("foes/qingtuan_bowl.gd")
const PeanutHeart = preload("foes/peanut_heart.gd")
const SmallQingtuan = preload("foes/small_qingtuan.gd")
const StandIn = preload("foes/stand_in.gd")
const Sushi = preload("foes/sushi.gd")
const Egg = preload("foes/egg.gd")
const Guokui = preload("foes/guokui.gd")
const Douhua = preload("foes/douhua.gd")
const Roujiamo = preload("foes/roujiamo.gd")
const Chunjuan = preload("foes/chunjuan.gd")
const Tangsanjiao = preload("foes/tangsanjiao.gd")
const Beam = preload("beam_view.gd")
const Edge = preload("foe_edge.gd")
const Marks = preload("status/marks.gd")
const Even = preload("status/even.gd")
const WARNING = preload("warning.gdshader")
## 现成模型对应的身体半径。数据里的半径更大时，模型跟着放大。
## 出手那一步起，预警在原地几步收完，把地面让给攻击特效。
const PUT_AWAY := 6
## 一招连着出手好几下时，隔够这么多步的，每一下前面各播一次；挨得更紧的算一口气，只在第一下前面播。
const AGAIN := 30
const MODEL_RADIUS := {&"bun": 0.5, &"jiao": 0.48}

var foe: Foe
var body: Node3D
var edge := Edge.new()
## 身上的霜、焦边、青绿晕，和火、雾这些长在哪里。
var marks := Marks.new()
## 冻伤放慢时把停下的那几步匀开。
var _even := Even.new()
var _clock := 0.0
var _hop := 0.0
var _flash := StandardMaterial3D.new()
var _frost := StandardMaterial3D.new()
var _iced := false
var _overlay: Material
var _overlay_dirty := true
var _meshes: Array[MeshInstance3D] = []
var _warn: MeshInstance3D
var _paint := ShaderMaterial.new()
## 预警还剩几成没收完，留在哪里。
var _warned := 0.0
var _warned_at := Transform3D.IDENTITY
var _actor: RefCounted
## 地上的提示由它自己画，不用这里的通用预警圈。
var _own_marks := false
var _beam: Beam
var _stride := 0.0


func setup(target: Foe) -> void:
	foe = target
	var key := foe.def.look
	if Market.FILES.has(key):
		_actor = Market.new(key)
	elif key == &"chocolate":
		_actor = Chocolate.new()
	elif key == &"ice" and FileAccess.file_exists((Models.production() + Models.ICE + "IceCream.glb").simplify_path()):
		_actor = Ice.new()
	elif key == &"lasagna" and Lasagna.available():
		_actor = Lasagna.new()
	elif key == &"tea":
		_actor = Tea.new()
	elif key == &"qingtuan":
		_actor = Qingtuan.new(foe.def)
	elif key == &"qingtuan_bowl":
		_actor = QingtuanBowl.new(foe.def)
	elif key == &"peanut_heart":
		_actor = PeanutHeart.new()
	elif key == &"xiao_qingtuan":
		_actor = SmallQingtuan.new(foe.def)
	elif key == &"egg":
		_actor = Egg.new()
	elif key == &"guokui":
		_actor = Guokui.new()
	elif key == &"sweet_douhua" or key == &"salty_douhua":
		_actor = Douhua.new(key)
	elif key == &"roujiamo":
		_actor = Roujiamo.new()
	elif key == &"chunjuan":
		_actor = Chunjuan.new()
	elif key == &"tangsanjiao":
		_actor = Tangsanjiao.new()
	elif Sushi.COLORS.has(key):
		_actor = Sushi.new(key)
	elif key in [&"lasagna", &"ice"]:
		push_warning("缺少 %s 模型，暂用动作替身。" % key)
		_actor = StandIn.new(key)
	if key == &"milk":
		_beam = Beam.new()
		add_child(_beam)
	if _actor != null:
		body = _actor.build()
		if body == null and key == &"tea":
			_actor = StandIn.new(key)
			body = _actor.build()
	elif key == &"dummy":
		body = Models.dummy(foe.def.radius)
	elif key == &"bun":
		body = Models.read(Models.BAO)
	if body == null:
		body = Node3D.new()
		body.add_child(Models.part(Models.ball(foe.def.radius), Models.paint(Color("f1e4cb") if foe.def.look == &"bun" else Color("dfe6cf")), Vector3.UP * foe.def.radius))
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * foe.def.radius / MODEL_RADIUS.get(foe.def.look, foe.def.radius)
	holder.add_child(body)
	add_child(holder)
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# 略高于 1，抵消色调映射的压暗；再高就会触发泛光，看不清轮廓。
	_flash.albedo_color = Color(1.35, 1.2, 1.0, 0.42)
	_frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_frost.roughness = 0.14
	_frost.emission_enabled = true
	_frost.emission = Color("3485bd")
	_frost.emission_energy_multiplier = 0.52
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		# 裁切液面等内部几何不能用未裁切的通用闪白和冰霜。
		if not mesh.get_meta(&"skip_overlay", false):
			_meshes.append(mesh)
		if key != &"dummy":
			edge.register_surface(mesh)
	marks.setup("%s %d" % [key, _meshes.size()], _meshes, func() -> Transform3D: return body.global_transform)
	_even.setup(body)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_paint.shader = WARNING
	_paint.render_priority = 2
	_warn = Models.part(plane, _paint)
	_warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_warn)
	if _actor != null and _actor.has_method("ground"):
		# 小青团只多画一把扇面，落点圈仍用这里的。
		_own_marks = _actor.get("own_warning") != false
		for mark in _actor.ground():
			add_child(mark)


## 预热用：受击闪白和预警圈同时亮出来。
func show_off(with_frost := false) -> void:
	_overlay_dirty = true # Warm-up can deliberately mix two overlays.
	edge.set_edge(Edge.WARNING)
	_warn.visible = true
	_warn.transform = Transform3D(Basis.from_scale(Vector3(2, 1, 2)), Vector3.UP * 0.03)
	if _actor != null and _actor.has_method("show_off"):
		_actor.show_off()
	# 状态那一层垫在闪白后面，和打起来时一样；挂在哪里也顺便量好。
	marks.measure()
	marks.paint.set_shader_parameter("frost", 1.0)
	_flash.next_pass = marks.paint
	for mesh in _meshes:
		mesh.material_overlay = _flash
	if with_frost and _meshes.size() > 1:
		_meshes[0].material_overlay = _frost


func present(delta: float) -> void:
	var ticks: int = foe.battle.ticks
	var pace: float = foe.clock_pace()
	_even.follow(ticks, pace, foe.global_position, foe.last_motion)
	marks.follow(foe.statuses, foe.frozen > 0)
	delta *= pace
	if foe.frozen > 0:
		delta = 0.0
		_frost.albedo_color = Color(0.28, 0.8, 1.0, 0.56 * smoothstep(0, 14, foe.frozen))
	_clock += delta
	global_position = _even.at
	var moving := _even.moved.length() > 0.004 * pace
	_stride += _even.moved.length() * TAU / 0.84
	var rooted := foe.def.rooted
	_hop = fmod(_hop + delta * 2.4, 1.0) if moving else move_toward(_hop, 0.0, delta * 4.0)
	var up := absf(sin(_hop * PI)) * 0.16
	var tall := 1.0 if rooted else 1.0 + 0.05 * sin(_clock * 3.0) + up * 0.35
	var tilt := -0.03 * foe.flash if rooted else 0.0
	var side := 0.0
	var on := foe.state == Foe.State.ATTACK and _show_warning()
	match foe.state:
		Foe.State.ENTER:
			var t := clampf(foe.state_ticks / float(Foe.ENTER_TICKS), 0.0, 1.0)
			up = (1.0 - ease(t, 2.6)) * 3.2
			tall = 1.0 + 0.25 * sin(clampf((t - 0.85) / 0.15, 0.0, 1.0) * PI) * -1.0
		Foe.State.ATTACK:
			var run := foe.run
			var open := run.def.first_open()
			var t := clampf(float(run.clock) / open, 0.0, 1.0)
			var after := clampf(float(run.clock - open) / 14.0, 0.0, 1.0)
			if _actor != null:
				up = 0.0
				tall = 1.0
				match foe.def.look:
					&"jiao":
						tilt = 0.34 * sin(PI * t) - 0.14 * sin(PI * after)
						tall = 1.0 + 0.09 * sin(PI * t)
					&"stick":
						tall = 1.0 - 0.16 * t + 0.16 * after + 0.22 * sin(PI * after)
						up = 0.09 * absf(sin(_stride)) * (1.0 - t)
					&"soy", &"lasagna":
						if not _actor is Lasagna:
							tilt = -0.14 * sin(PI * t) + 0.29 * sin(PI * after)
							up = 0.44 * absf(sin(tilt))
			elif run.gesture() == "slam":
				# 先压扁蓄力，再起跳砸下。
				up = sin(clampf((t - 0.62) / 0.38, 0.0, 1.0) * PI) * 1.25
				tall = 1.0 - 0.30 * sin(minf(t / 0.62, 1.0) * PI * 0.5) if t < 0.62 else (1.12 if t < 1.0 else lerpf(0.55, 1.0, after))
			else:
				tall = lerpf(1.0, 1.22, t) if t < 1.0 else lerpf(0.72, 1.0, after)
				tilt = -0.22 * t if t < 1.0 else 0.35 * (1.0 - after)
		Foe.State.STAGGER:
			side = sin(foe.state_ticks * 0.9) * 0.22 * (1.0 - foe.state_ticks / float(foe.def.stagger_ticks))
			tall = 0.86
	# 反胃：身子慢慢左右晃，脚不动。首领晃得少些。
	var queasy: float = marks.shown[&"nausea"] * (0.5 if foe.def.rank == foe.def.Rank.BOSS else 1.0)
	if queasy > 0.0:
		side += queasy * (0.13 * sin(_clock * 2.7) + 0.04 * sin(_clock * 4.3))
		tilt += queasy * 0.06 * sin(_clock * 1.9 + 1.0)
	_put_away(on)
	if _actor != null and foe.state == Foe.State.ROAM:
		up = 0.0
		tall = 1.0 + 0.012 * sin(_clock * 3.4)
		if foe.def.look == &"stick":
			up = 0.17 * absf(sin(_stride)) if moving else 0.0
	var wide := 1.0 / sqrt(maxf(tall, 0.2))
	var facing := foe.facing
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, side) * Basis.from_scale(Vector3(wide, tall, wide)),
		Vector3.UP * up)
	if _actor != null and (not _iced or foe.frozen == 0):
		_actor.pose(foe, _clock, sin(_stride) if moving else 0.0)
	elif _actor != null and _actor.has_method("still"):
		# 整只冻着，只更新不归冰管的部分，比如锅盔的盾。
		_actor.still(foe)
	_iced = foe.frozen > 0
	_even.settle(ticks)
	edge.present(foe)
	if _beam != null:
		for beam in foe.battle.beams:
			if beam.run.owner == foe:
				var height := Vector3.UP * 1.35
				_beam.aim(beam.from + height, beam.to + height, beam.strike.beam.radius, beam.strike.beam.look)
		_beam.present(delta)
	# The frost material fades in place; only a state change needs rebinding.
	var overlay: Material = _flash if foe.flash > 0 else (_frost if _iced else null)
	var under: Material = marks.paint if marks.coated() else null
	if _flash.next_pass != under:
		_flash.next_pass = under
		_frost.next_pass = under
	if overlay == null:
		overlay = under
	if _overlay_dirty or overlay != _overlay:
		_overlay = overlay
		_overlay_dirty = false
		for mesh in _meshes:
			mesh.material_overlay = overlay


## 这一下的预警填到几成了；不在出手前就是 -1。红色预警只在出手前播，一出手就没有。
static func warning_of(strike: StrikeDef, clock: int) -> float:
	if clock < strike.open_tick:
		return float(clock) / strike.open_tick
	if strike.every_ticks < AGAIN:
		return -1.0
	var left := strike.every_ticks - (clock - strike.open_tick) % strike.every_ticks
	var long := strike.every_ticks - PUT_AWAY - 2
	return 1.0 - float(left) / long if clock + left <= strike.close_tick and left <= long else -1.0


## 出手后留在原地淡掉，不跟着敌人走；被打断就直接撤掉。
func _put_away(on: bool) -> void:
	if on:
		_warned = 1.0
		# 危险在规则的位置上，不跟着匀过的身子晚半拍。
		_warned_at = Transform3D(Basis.IDENTITY, foe.global_position) * _warn.transform
	elif foe.state != Foe.State.ATTACK:
		_warned = 0.0
	elif foe.frozen == 0:
		_warned = maxf(_warned - 1.0 / PUT_AWAY, 0.0)
	_warn.visible = _warned > 0.0
	_warn.global_transform = _warned_at
	_paint.set_shader_parameter("presence", _warned)


## 摆好预警圈。返回这一步该不该亮着。
func _show_warning() -> bool:
	# 一招好几跳，地上的提示由它自己画。
	var strike := foe.run.def.strikes[0]
	var t := warning_of(strike, foe.run.clock)
	if t < 0.0 or _own_marks or strike.shape == StrikeDef.Shape.FAN:
		return false
	var facing := foe.facing
	var turn := Basis(facing.cross(Vector3.UP), Vector3.UP, -facing)
	_paint.set_shader_parameter("lane", false)
	_paint.set_shader_parameter("progress", t)
	_paint.set_shader_parameter("half_angle", 3.2)
	_paint.set_shader_parameter("far", 0.0)
	if foe.has_method("warned_area"):
		# 画多大一块由它自己的规则说，和判定读同一份数。
		var area: Dictionary = foe.warned_area()
		if area.shape == &"lane":
			_warn.transform = Transform3D(turn.scaled_local(Vector3(area.width, 1, area.length)), facing * (area.from + area.length * 0.5) + Vector3.UP * 0.035)
			_paint.set_shader_parameter("lane", true)
		else:
			_warn.transform = Transform3D(turn * Basis.from_scale(Vector3(area.length, 1, area.length) * 2.0), facing * area.get("from", 0.0) + Vector3.UP * 0.035)
			_paint.set_shader_parameter("half_angle", area.get("half", 3.2))
			_paint.set_shader_parameter("far", area.length if area.shape == &"fan" else 0.0)
		return true
	if strike.shape == StrikeDef.Shape.CONTACT:
		_warn.transform = Transform3D(Basis.from_scale(Vector3.ONE * strike.reach * 2.0), Vector3.UP * 0.035)
		return true
	if strike.shot != null and strike.shot.arc_height > 0:
		_warn.transform = Transform3D(Basis.from_scale(Vector3.ONE * strike.shot.blast_radius * 2.0), foe.landing - foe.global_position + Vector3.UP * 0.03)
		return true
	if strike.shape == StrikeDef.Shape.BOX or strike.beam != null or (strike.shot != null and (strike.shot.span > 0 or strike.every_ticks > 0 or strike.shot.look == &"pasta")):
		var length := strike.reach
		var width := strike.width
		if strike.beam != null:
			length = strike.beam.length
			width = strike.beam.radius * 2.0
			if foe.run.clock >= strike.open_tick - foe.LOCK:
				return false
		elif strike.shot != null:
			length += strike.shot.speed * strike.shot.life_ticks / 60.0
			width = maxf(strike.shot.span, strike.shot.radius * 2.0)
		length = maxf(0.001, foe.battle.reach_to_wall(foe.global_position, facing, length))
		_warn.transform = Transform3D(turn.scaled_local(Vector3(width,1,length)), facing * length * 0.5 + Vector3.UP * 0.035)
		_paint.set_shader_parameter("lane", true)
		return true
	if strike.shape == StrikeDef.Shape.SHOT:
		var reach := 2.4
		_warn.transform = Transform3D(turn * Basis.from_scale(Vector3(reach, 1, reach) * 2.0), Vector3.UP * 0.03)
		_paint.set_shader_parameter("half_angle", maxf(deg_to_rad(strike.spread_deg * 0.5) + 0.08, 0.20))
	else:
		# 落点固定在前冲结束的位置，跳起来以后预警不再移动。
		var left := foe.run.def.lunge
		for k in range(1, foe.run.clock + 1):
			left -= _lunge_at(k)
		_warn.transform = Transform3D(turn * Basis.from_scale(Vector3(strike.reach, 1, strike.reach) * 2.0), facing * maxf(left, 0.0) + Vector3.UP * 0.03)
		_paint.set_shader_parameter("half_angle", 3.2)
	return true


func _lunge_at(k: int) -> float:
	var def := foe.run.def
	var a := clampf(float(k - 1 - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	var b := clampf(float(k - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	return def.lunge * ((1.0 - pow(1.0 - b, 2.0)) - (1.0 - pow(1.0 - a, 2.0)))
