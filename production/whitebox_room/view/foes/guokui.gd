extends RefCounted
## 硬核锅盔的占位模型。盾是单独一块：完好、裂两道、裂四道、没了。盾上的冰和闪白也只在盾上。

const M = preload("../models.gd")
const Face = preload("face.gd")
const Foe = preload("res://combat/foe.gd")
const PLATE := 0.80
## 举在身前、举过头顶、嵌在地里：[位置, 绕 X 转多少]。盾面本来是平放的。
const GUARD := [Vector3(0, 0.74, 0.70), PI * 0.5 - 0.26]
const RAISED := [Vector3(0, 1.95, 0.30), -0.35]
const PLANTED := [Vector3(0, 0.16, 1.55), 0.12]

var body := Node3D.new()
var _plate := Node3D.new()
var _cracks: Array[Node3D] = []
var _skins: Array[MeshInstance3D] = []
var _pot := Node3D.new()
var _hands: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _ice := StandardMaterial3D.new()
var _flash := StandardMaterial3D.new()


func build() -> Node3D:
	var crust := M.part(M.ball(0.6), M.paint(Color("d9a860"), 0.7), Vector3.UP * 0.72)
	crust.scale = Vector3(0.98, 1.0, 0.92)
	body.add_child(crust)
	# 背后雪白的软芯，比饼壳鼓出来一点，俯视也看得见。
	var crumb := M.part(M.ball(0.54), M.paint(Color("fffdf6"), 0.95), Vector3(0, 0.74, -0.17))
	crumb.scale = Vector3(0.92, 0.98, 0.94)
	body.add_child(crumb)
	Face.put(body, 0.92, 0.45, 0.21, 0.13)
	var iron := M.paint(Color("3a3f42"), 0.45)
	_pot.position = Vector3(0, 1.10, 0.06)
	body.add_child(_pot)
	var dome := M.ball(0.5)
	dome.is_hemisphere = true
	dome.height = 0.42
	_pot.add_child(M.part(dome, iron))
	_pot.add_child(M.part(Face.hoop(0.47, 0.55), iron))
	for side: float in [-1.0, 1.0]:
		Face.bit(_pot, Face.hoop(0.07, 0.12), Color("3a3f42"), Vector3(side * 0.58, 0.08, 0), Vector3.ONE, Vector3(PI * 0.5, 0, 0))
		_hands.append(Face.bit(body, M.ball(0.13), Color("ead9b6"), Vector3(side * 0.6, 0.66, 0.2)))
		_feet.append(Face.bit(body, M.ball(0.17), Color("ead9b6"), Vector3(side * 0.28, 0.1, 0.05), Vector3(1, 0.62, 1.2)))
	body.add_child(_plate)
	var disc := M.part(Face.tube(PLATE, PLATE, 0.13), M.paint(Color("c4924a"), 0.7))
	_plate.add_child(disc)
	var rim := M.part(Face.hoop(PLATE - 0.09, PLATE + 0.02), M.paint(Color("dcb06a"), 0.7))
	_plate.add_child(rim)
	_skins = [disc, rim]
	for i in 8:
		var turn := TAU * i / 8.0
		var way := Vector3(sin(turn), 0, cos(turn))
		Face.bit(_plate, M.ball(0.15), Color("a4662c"), way.rotated(Vector3.UP, 0.39) * 0.46 + Vector3.UP * 0.055, Vector3(1, 0.16, 1))
		Face.bit(_plate, Face.box(Vector3(0.035, 0.02, 0.36)), Color("8d5f2c"), way * 0.42 + Vector3.UP * 0.068, Vector3.ONE, Vector3(0, turn, 0))
		Face.bit(_plate, M.ball(0.028), Color("f6ecd2"), way.rotated(Vector3.UP, 0.25) * (0.24 + 0.055 * (i * 3 % 8)) + Vector3.UP * 0.072, Vector3(1, 0.6, 1.6), Vector3(0, i * 1.7, 0))
	# 每道裂纹从中心裂到边，两道一组。
	for i in 4:
		var crack := Node3D.new()
		crack.rotation.y = [0.39, 2.75, 1.2, 4.3][i]
		for k in 4:
			Face.bit(crack, Face.box(Vector3(0.05, 0.03, 0.24)), Color("3b2210"), Vector3(0.05 * (k % 2 * 2 - 1), 0.072, 0.1 + 0.2 * k), Vector3.ONE, Vector3(0, 0.45 * (k % 2 * 2 - 1), 0))
		_plate.add_child(crack)
		_cracks.append(crack)
	for node: MeshInstance3D in _plate.find_children("*", "MeshInstance3D", true, false):
		node.set_meta(&"skip_overlay", true)
	for pair: Array in [[_ice, Color(0.45, 0.82, 1.0, 0.55)], [_flash, Color(1.3, 1.2, 1.0, 0.45)]]:
		pair[0].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pair[0].albedo_color = pair[1]
	_ice.roughness = 0.14
	_ice.emission_enabled = true
	_ice.emission = Color("3485bd")
	_ice.emission_energy_multiplier = 0.4
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return body


## 整只冻住时身子不动，盾照样会挨打、会碎。
func still(foe: Foe) -> void:
	_plate.visible = foe.has_plate()
	var left: float = maxf(foe.second_bar(), 0.0)
	for i in 4:
		_cracks[i].visible = left < (0.67 if i < 2 else 0.34)
	var over: Material = _flash if foe.plate_flash > 0 else (_ice if foe.plate_ice > 0 or foe.frozen > 0 else null)
	for skin in _skins:
		if skin.material_overlay != over:
			skin.material_overlay = over


func pose(foe: Foe, clock: float, gait: float) -> void:
	still(foe)
	var at := GUARD
	var to := GUARD
	var mix := 0.0
	var lean := 0.0
	var nod := 0.0
	if foe.planted > 0:
		at = PLANTED
		mix = smoothstep(26.0, 0.0, foe.planted)
		lean = 0.18 * (1.0 - mix)
	if foe.run != null:
		var run: RefCounted = foe.run
		var open: int = run.def.first_open()
		var t := clampf(float(run.clock) / open, 0.0, 1.0)
		match run.def.id:
			&"charge":
				if run.clock < open:
					lean = -0.12 * sin(PI * t)
				elif foe.charging():
					lean = 0.22
			&"smash":
				if run.clock < open:
					# 高高举起，最后几步砸下来。
					var fall := smoothstep(open - 6.0, open, run.clock)
					at = GUARD if fall == 0.0 else RAISED
					to = RAISED if fall == 0.0 else PLANTED
					mix = smoothstep(0.08, 0.62, t) if fall == 0.0 else fall
					lean = -0.20 * smoothstep(0.1, 0.6, t) * (1.0 - fall) + 0.3 * fall
			&"butt":
				var s: Resource = run.def.strikes[0]
				nod = smoothstep(0.1, 0.8, t) * (1.0 - smoothstep(s.close_tick, s.close_tick + 18.0, run.clock))
				lean = -0.1 * sin(PI * t) + 0.55 * nod
	elif not foe.has_plate():
		# 没盾以后一直微微低着头。
		lean = 0.14
	_plate.position = at[0].lerp(to[0], mix)
	_plate.rotation.x = lerpf(at[1], to[1], mix)
	if lean != 0.0:
		body.rotate_object_local(Vector3.RIGHT, lean)
		# 盾在地里时不跟着身子倒。
		if foe.planted > 0:
			_plate.transform = Transform3D(Basis(Vector3.RIGHT, -lean), Vector3.ZERO) * _plate.transform
	_pot.rotation.x = 0.25 * nod + (0.0 if foe.has_plate() else 0.1)
	_pot.position.y = 1.10 + 0.012 * sin(clock * 3.4)
	for i in 2:
		var side := i * 2.0 - 1.0
		var hold := _plate.position + Vector3(side * 0.62, 0, -0.12) if foe.has_plate() and foe.planted == 0 else Vector3(side * 0.60, 0.66, 0.24)
		_hands[i].position = hold
		_feet[i].position = Vector3(side * 0.28, 0.1 + 0.09 * maxf(0.0, gait * side), 0.05 + 0.1 * gait * side)
