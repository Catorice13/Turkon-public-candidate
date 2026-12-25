extends Node3D
## 敌人的占位表演：现成模型加挤压、蹦跳和地面预警。

const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const Models = preload("models.gd")
const WARNING = preload("warning.gdshader")
## 现成模型对应的身体半径。数据里的半径更大时，模型跟着放大。
const MODEL_RADIUS := {&"bun": 0.5, &"jiao": 0.48}

var foe: Foe
var body: Node3D
var _clock := 0.0
var _hop := 0.0
var _flash := StandardMaterial3D.new()
var _meshes: Array[MeshInstance3D] = []
var _warn: MeshInstance3D
var _paint := ShaderMaterial.new()


func setup(target: Foe) -> void:
	foe = target
	if foe.def.look == &"dummy":
		body = Models.dummy(foe.def.radius)
	else:
		body = Models.read(Models.BAO if foe.def.look == &"bun" else Models.JIAO)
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
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mesh)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_paint.shader = WARNING
	_warn = Models.part(plane, _paint)
	_warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_warn)


## 预热用：受击闪白和预警圈同时亮出来。
func show_off() -> void:
	_warn.visible = true
	_warn.transform = Transform3D(Basis.from_scale(Vector3(2, 1, 2)), Vector3.UP * 0.03)
	for mesh in _meshes:
		mesh.material_overlay = _flash


func present(delta: float) -> void:
	_clock += delta
	global_position = foe.global_position
	var moving := foe.last_motion.length() > 0.004
	var rooted := foe.def.rooted
	_hop = fmod(_hop + delta * 2.4, 1.0) if moving else move_toward(_hop, 0.0, delta * 4.0)
	var up := absf(sin(_hop * PI)) * 0.16
	var tall := 1.0 if rooted else 1.0 + 0.05 * sin(_clock * 3.0) + up * 0.35
	var tilt := -0.03 * foe.flash if rooted else 0.0
	var side := 0.0
	_warn.visible = false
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
			_show_warning(t, run.clock <= open)
			if run.def.gesture == "slam":
				# 先压扁蓄力，再起跳砸下。
				up = sin(clampf((t - 0.62) / 0.38, 0.0, 1.0) * PI) * 1.25
				tall = 1.0 - 0.30 * sin(minf(t / 0.62, 1.0) * PI * 0.5) if t < 0.62 else (1.12 if t < 1.0 else lerpf(0.55, 1.0, after))
			else:
				tall = lerpf(1.0, 1.22, t) if t < 1.0 else lerpf(0.72, 1.0, after)
				tilt = -0.22 * t if t < 1.0 else 0.35 * (1.0 - after)
		Foe.State.STAGGER:
			side = sin(foe.state_ticks * 0.9) * 0.22 * (1.0 - foe.state_ticks / float(foe.def.stagger_ticks))
			tall = 0.86
	var wide := 1.0 / sqrt(maxf(tall, 0.2))
	var facing := foe.facing
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, side) * Basis.from_scale(Vector3(wide, tall, wide)),
		Vector3.UP * up)
	var lit := foe.flash > 0
	for mesh in _meshes:
		mesh.material_overlay = _flash if lit else null


func _show_warning(t: float, on: bool) -> void:
	_warn.visible = on
	var strike := foe.run.def.strikes[0]
	var facing := foe.facing
	var turn := Basis(facing.cross(Vector3.UP), Vector3.UP, -facing)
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
	_paint.set_shader_parameter("progress", t)


func _lunge_at(k: int) -> float:
	var def := foe.run.def
	var a := clampf(float(k - 1 - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	var b := clampf(float(k - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	return def.lunge * ((1.0 - pow(1.0 - b, 2.0)) - (1.0 - pow(1.0 - a, 2.0)))
