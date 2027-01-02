extends RefCounted
## 甜咸豆花。整碗豆花一起斜着晃，越高晃得越多，停下来还要颤两下；铜勺像投石机，先压后弹，勺里那团泼出去就空了。

const Morning = preload("morning.gd")
const Foe = preload("res://combat/foe.gd")
const REST := -0.42

var _rig: Morning
var _sweet := true
## 会晃的几块：名字。
var _soft: Array[String] = []
## 从多高开始晃，到顶有多高。
var _base := 0.42
var _top := 1.0
## 左右前后晃了多少，上下压了多少，和它们的快慢。
var _sway := Vector3.ZERO
var _rush := Vector3.ZERO
var _tick := -1
var _last := Vector3.ZERO


func _init(look: StringName) -> void:
	_sweet = look == &"sweet_douhua"


func build() -> Node3D:
	_rig = Morning.new("SweetDouhua.glb" if _sweet else "SaltyDouhua.glb")
	if _rig.body == null:
		return null
	for key: String in _rig.part:
		if key.begins_with("Sheet_") and key.ends_with("P"):
			_soft.append(key)
	_soft.append_array(["Top", "Ladle"])
	_base = 0.42 if _sweet else 0.62
	_top = 0.95 if _sweet else 1.25
	_rig.show("Load", false)
	return _rig.body


func show_off() -> void:
	_rig.show("Load", true)


func pose(foe: Foe, clock: float, gait: float) -> void:
	var body := _rig.body
	var swing := REST + 0.05 * sin(clock * 2.3)
	var tilt := 0.0
	var load := 0.0
	if foe.run != null:
		var s: Resource = foe.run.def.strikes[0]
		var at: int = foe.run.clock
		var quarrel: bool = foe.run.def.id == &"quarrel"
		# 每一下之前往后压，泼出去那一步弹到前面。窄弹道连着泼，勺子一下一下地抖。
		var next: int = s.open_tick
		if quarrel and at > s.open_tick + 12 and at <= s.close_tick:
			next = s.close_tick
		if at < next:
			var back := smoothstep(next - 32.0, next - 7.0, at)
			swing = lerpf(REST, -1.30, back) - 0.03 * sin(at * 1.3) * back if at < next - 4 else lerpf(-1.30, 0.70, (at - next + 4) / 4.0)
			tilt = -0.17 * back
			load = smoothstep(next - 30.0, next - 16.0, at)
		else:
			var after: int = at - (next if quarrel else s.close_tick)
			swing = REST + (0.70 - REST) * exp(-maxf(after, 0.0) * 0.10) * cos(maxf(after, 0.0) * 0.20)
			tilt = 0.22 * exp(-maxf(after, 0.0) * 0.09)
			if not quarrel and at <= s.close_tick:
				var beat: float = float((at - s.open_tick) % s.every_ticks) / s.every_ticks
				swing = lerpf(0.70, 0.15, sin(PI * beat))
				load = 1.0 if beat > 0.35 else 0.0
	var ladle: Node3D = _rig.part["Ladle"]
	var spoon: Node3D = _rig.part["Load"]
	spoon.visible = load > 0.02
	spoon.scale = Vector3.ONE * maxf(load, 0.02)
	_shake(foe, tilt)
	if tilt != 0.0:
		body.rotate_object_local(Vector3.RIGHT, tilt)
	body.rotate_object_local(Vector3.BACK, 0.05 * gait)
	body.position.y += 0.035 * absf(gait)
	# 斜切：高一分就多偏一分，几片和上面的汁才不会互相穿过去。
	var tall := 1.0 + _sway.y
	var wide := 1.0 / sqrt(tall)
	var shear := Basis(Vector3(wide, 0, 0), Vector3(_sway.x / (_top - _base), tall, _sway.z / (_top - _base)), Vector3(0, 0, wide))
	for key in _soft:
		var home: Vector3 = _rig.rest[key]
		_rig.part[key].transform = Transform3D(shear, Vector3(0, _base, 0) + shear * (home - Vector3(0, _base, 0)))
	ladle.basis = shear * Basis.from_euler(Vector3(swing, 0, -0.20 if _sweet else -0.14))
	var scared := 1.0 if foe.shocked > 0 else 0.0
	for key: String in ["Scallion", "Shrimp", "Pickle", "Osmanthus", "Jujube"]:
		if _rig.part.has(key):
			# 另一只倒下：浇头全竖起来发抖。
			var bit: Node3D = _rig.part[key]
			bit.position.y = scared * (0.07 + 0.015 * sin(clock * 46.0 + key.length()))
			bit.scale.y = 1.0 + 0.55 * scared
	if not _sweet:
		# 半垂的眼皮一吓就没了。
		_rig.show("EyeArch", scared == 0.0)
	_rig.walk(gait, 0.07, 0.07)


## 走、停、泼的时候上面慢半拍，停下来还颤两下。
func _shake(foe: Foe, tilt: float) -> void:
	if foe.battle.ticks == _tick or foe.hold > 0:
		return
	_tick = foe.battle.ticks
	var speed := foe.last_motion
	var jerk := speed - _last
	_last = speed
	_rush.x -= jerk.dot(Vector3.UP.cross(foe.facing)) * 0.9
	_rush.z -= jerk.dot(foe.facing) * 0.9 - tilt * 0.010
	_rush.y -= absf(jerk.length()) * 0.25
	if foe.flash == 6:
		_rush += Vector3(0.030, -0.030, 0)
	if foe.shocked > 0 and foe.shocked == foe.def.shock_ticks - 1:
		_rush.y += 0.06
	_rush = (_rush - _sway * Vector3(0.13, 0.20, 0.13)) * 0.91
	_sway += _rush
	_sway = Vector3(clampf(_sway.x, -0.15, 0.15), clampf(_sway.y, -0.14, 0.14), clampf(_sway.z, -0.15, 0.15))
