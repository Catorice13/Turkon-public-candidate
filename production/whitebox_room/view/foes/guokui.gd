extends RefCounted
## 硬核锅盔。盾是单独一块：完好、裂两道、裂四道、没了，冰和闪白也只在盾上。碎开的八块由 scraps.gd 抛出去。
## 姿势：举盾、刨地冲锋、撞停发晕、高举砸地、拔盾、碎盾踉跄、头槌、连撞后喘气。

const Morning = preload("morning.gd")
const Foe = preload("res://combat/foe.gd")
## 举在身前、冲锋顶住、举过头顶、嵌在地里：[位置, 绕 X 转多少]。负的是上沿往后仰。
const GUARD := [Vector3(0, 0.575, 0.76), -0.34]
const PUSH := [Vector3(0, 0.66, 0.80), -0.06]
const RAISED := [Vector3(0, 2.10, 0.16), -2.05]
const PLANTED := [Vector3(0, 0.13, 1.42), -PI * 0.5 + 0.20]
const PLATE := 0.56
const GLINT := preload("../../../enemies/morning_three/fx/glint.gdshader")

var _rig: Morning
var _lean: Node3D
var _plate: Node3D
var _seeds: Node3D
var _skins: Array[MeshInstance3D] = []
var _ice := StandardMaterial3D.new()
var _flash := StandardMaterial3D.new()
## 盾慢半拍跟着身子；挨打往后顶一下。
var _jolt := 0.0
var _glint: MeshInstance3D
var _clock := 0.0


func build() -> Node3D:
	_rig = Morning.new("Guokui.glb")
	if _rig.body == null:
		return null
	_lean = _rig.part["Lean"]
	_plate = _rig.part["Shield"]
	_seeds = Morning.halo(_rig.part["Sesame"], 0, 0.5, 1.0)
	var seed := SphereMesh.new()
	seed.radius = 0.05
	seed.height = 0.1
	seed.radial_segments = 12
	seed.rings = 6
	for i in 5:
		var grain := Morning.M.part(seed, Morning.M.paint(Color("efe3c4"), 0.6), Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0) * 0.56)
		grain.scale = Vector3(1.0, 0.7, 1.7)
		grain.set_meta(&"skip_edge", true)
		_seeds.add_child(grain)
	_rig.body.add_child(_seeds)
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 0.9
	var shine := ShaderMaterial.new()
	shine.shader = GLINT
	_glint = Morning.M.part(card, shine, Vector3(0.20, 0.20, 0.44))
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.set_meta(&"skip_edge", true)
	_glint.set_meta(&"skip_overlay", true)
	_glint.hide()
	_rig.part["Pot"].add_child(_glint)
	_rig.dizzy(false)
	for i in 8:
		_rig.show("Shard_%d" % i, false)
	for node: MeshInstance3D in _plate.find_children("*", "MeshInstance3D", true, false):
		node.set_meta(&"skip_overlay", true)
	_skins = [_rig.part["Plate"]]
	for pair: Array in [[_ice, Color(0.45, 0.82, 1.0, 0.55)], [_flash, Color(1.3, 1.2, 1.0, 0.45)]]:
		pair[0].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pair[0].albedo_color = pair[1]
	_ice.roughness = 0.14
	_ice.emission_enabled = true
	_ice.emission = Color("3485bd")
	_ice.emission_energy_multiplier = 0.4
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _rig.body


## 预热用：裂纹、冰、晕眼都亮一下。
func show_off() -> void:
	for i in 4:
		_rig.show("Crack_%d" % i, true)
	_skins[0].material_overlay = _ice
	_seeds.show()
	_glint.show()
	_glint.material_override.set_shader_parameter("age", 0.5)


## 整只冻住时身子不动，盾照样会挨打、会碎。
func still(foe: Foe) -> void:
	_plate.visible = foe.has_plate()
	var left: float = maxf(foe.second_bar(), 0.0)
	for i in 4:
		_rig.show("Crack_%d" % i, left < (0.67 if i < 2 else 0.34))
	var over: Material = _flash if foe.plate_flash > 0 else (_ice if foe.plate_ice > 0 or foe.frozen > 0 else null)
	for skin in _skins:
		if skin.material_overlay != over:
			skin.material_overlay = over


func pose(foe: Foe, clock: float, gait: float) -> void:
	still(foe)
	var body := _rig.body
	var past := clampf(clock - _clock, 0.0, 0.1)
	_clock = clock
	_jolt = move_toward(_jolt, 1.0 if foe.plate_flash > 3 else 0.0, past * (30.0 if foe.plate_flash > 3 else 6.0))
	var armed: bool = foe.has_plate()
	var at := GUARD
	var to := GUARD
	var mix := 0.0
	# 身子：前倾、左右歪、上下压、往前挪；锅歪多少、跳多高；手往哪伸。
	var lean := 0.04 * sin(clock * 2.1)
	var side := 0.06 * gait
	var tall := 1.0
	var shift := 0.0
	var tip := 0.03 * sin(clock * 2.1 + 0.8)
	var hop := 0.03 * absf(gait)
	var step := gait
	var high := 0.09
	var hands := [Vector3(-0.62, 0.62, 0.38), Vector3(0.62, 0.62, 0.38)]
	var dazed := false
	_glint.hide()
	_seeds.hide()
	if foe.planted > 0:
		at = PLANTED
		# 先扶着盾缓一口气，再使劲拔两下，最后举回身前。
		mix = smoothstep(18.0, 0.0, foe.planted)
		var tug := smoothstep(50.0, 40.0, foe.planted) * (1.0 - mix)
		lean = lerpf(0.42, -0.10, mix) - tug * (0.34 + 0.22 * sin(foe.planted * 0.42))
		shift = 0.12 * (1.0 - mix) - 0.10 * tug
		tall = 1.0 - 0.06 * (1.0 - mix) + 0.05 * tug
		tip = 0.16 * (1.0 - mix) - 0.10 * tug
		side = 0.0
	if foe.run != null:
		var run: RefCounted = foe.run
		var open: int = run.def.first_open()
		var t := clampf(float(run.clock) / open, 0.0, 1.0)
		side = 0.0
		match run.def.id:
			&"charge":
				if run.clock < open:
					# 往后坐，一只脚刨地，盾放低顶稳。
					at = GUARD
					to = PUSH
					mix = smoothstep(0.15, 0.8, t)
					lean = -0.24 * sin(PI * minf(t * 1.1, 1.0)) + 0.16 * smoothstep(0.8, 1.0, t)
					shift = -0.16 * sin(PI * 0.5 * t) * (1.0 - smoothstep(0.9, 1.0, t))
					tall = 1.0 - 0.09 * sin(PI * t)
					step = -0.9 * maxf(0.0, sin(run.clock * 0.55))
				elif foe.charging():
					at = PUSH
					to = PUSH
					var stride := sin(foe.rushed * 0.62)
					lean = 0.30
					side = 0.10 * stride
					step = stride
					high = 0.14
					hop = 0.06 * absf(stride)
					tip = -0.10 + 0.05 * stride
				else:
					# 撞停：往回弹坐，晕乎乎晃，快醒时甩甩头。
					dazed = true
					var after: float = run.clock - run.def.last_close()
					var left: float = run.def.total_ticks - run.clock
					var hit := exp(-after * 0.09)
					var sway := smoothstep(6.0, 20.0, after) * smoothstep(0.0, 16.0, left)
					lean = -0.42 * hit + 0.10 * sin(after * 0.13 + 1.0) * sway
					side = 0.20 * sin(after * 0.13) * sway + 0.16 * sin(after * 1.1) * smoothstep(18.0, 8.0, left) * smoothstep(0.0, 6.0, left)
					shift = -0.22 * hit
					tall = 1.0 - 0.16 * hit
					tip = 0.34 * smoothstep(0.0, 8.0, after) * smoothstep(0.0, 14.0, left)
					at = PUSH
					to = [GUARD[0] + Vector3(0, -0.02, 0.02), GUARD[1] - 0.16 * sway]
					mix = smoothstep(0.0, 14.0, after)
					step = 0.0
					Morning.spin(_seeds, after * 0.10, 1.84)
			&"smash":
				if run.clock < open:
					# 高高举起，最后几步砸下来。
					var fall := smoothstep(open - 6.0, open, run.clock)
					at = GUARD if fall == 0.0 else RAISED
					to = RAISED if fall == 0.0 else PLANTED
					mix = smoothstep(0.06, 0.60, t) if fall == 0.0 else fall
					lean = -0.26 * smoothstep(0.1, 0.6, t) * (1.0 - fall) + 0.42 * fall
					tall = 1.0 + 0.10 * smoothstep(0.1, 0.6, t) * (1.0 - fall) - 0.08 * fall
					hop = 0.10 * smoothstep(0.55, 0.85, t) * (1.0 - fall)
			&"butt":
				var s: Resource = run.def.strikes[0]
				var nod := smoothstep(0.35, 0.95, t) * (1.0 - smoothstep(s.close_tick, s.close_tick + 16.0, run.clock))
				var wind := sin(PI * minf(t * 1.25, 1.0)) * (1.0 - nod)
				var shine: float = (run.clock - open + 12) / 14.0
				_glint.visible = shine > 0.0 and shine < 1.0
				_glint.material_override.set_shader_parameter("age", shine)
				lean = -0.34 * wind + 0.78 * nod
				shift = -0.12 * wind + 0.06 * nod
				tall = 1.0 - 0.10 * wind + 0.05 * nod
				tip = 0.22 * nod
				step = sin(run.clock * 0.8) * nod
				# 两手往后甩。
				hands = [Vector3(-0.70, 0.62 + 0.10 * nod, 0.28 - 0.42 * nod), Vector3(0.70, 0.62 + 0.10 * nod, 0.28 - 0.42 * nod)]
	elif foe.state == Foe.State.STAGGER and foe.reeling:
		# 盾碎了：往后仰，两手乱抓，锅弹起来再扣回去。
		var t := clampf(float(foe.state_ticks) / foe.def.stagger_ticks, 0.0, 1.0)
		var fade := 1.0 - t
		lean = -0.44 * sin(PI * minf(t * 1.6, 1.0)) * fade - 0.06
		shift = -0.20 * sin(PI * 0.5 * minf(t * 2.0, 1.0)) * fade
		tip = 0.5 * sin(t * 14.0) * fade
		hop = 0.0
		step = sin(t * 18.0) * fade
		for i in 2:
			var way := i * 2.0 - 1.0
			hands[i] = Vector3(way * (0.66 + 0.12 * fade), 0.72 + 0.34 * fade * absf(sin(t * 16.0 + i)), 0.30)
	elif foe.winded > 0:
		# 两手撑着膝盖大口喘，肩一起一伏，锅滑到前面。
		var on: float = smoothstep(0.0, 8.0, foe.winded) * smoothstep(0.0, 8.0, foe.def.winded_ticks - foe.winded)
		var puff := sin(clock * 11.0)
		lean = (0.24 + 0.06 * puff) * on
		tall = 1.0 + (-0.07 + 0.065 * puff) * on
		tip = 0.20 * on
		side = 0.0
		step = 0.0
		for i in 2:
			hands[i] = Vector3((i * 2.0 - 1.0) * 0.54, 0.40, 0.44).lerp(hands[i], 1.0 - on)
	elif not armed:
		# 没盾以后一直微微低着头，两拳收在身前。
		lean += 0.13
		hop = 0.07 * absf(gait)
		for i in 2:
			var way := i * 2.0 - 1.0
			hands[i] = Vector3(way * 0.60, 0.66 + 0.03 * sin(clock * 5.0 + i), 0.44 + 0.10 * gait * way)
	_rig.dizzy(dazed)
	# 举起和砸下都从身前绕一个弧，不穿过铁锅。
	var bow := sin(PI * mix) if at == RAISED or to == RAISED else 0.0
	_plate.position = at[0].lerp(to[0], mix) + Vector3(0, hop * 0.6 + 0.12 * bow, shift * (0.0 if foe.planted > 0 else 1.0) - 0.10 * _jolt + 0.42 * bow)
	_plate.rotation = Vector3(lerpf(at[1], to[1], mix) - 0.16 * _jolt, 0, side * 0.5 if foe.planted == 0 else 0.0)
	_lean.transform = Transform3D(Basis.from_euler(Vector3(lean - 0.05 * _jolt, 0, side)) * Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))), _rig.rest["Lean"] + Vector3(0, hop, shift - 0.05 * _jolt))
	var pot: Node3D = _rig.part["Pot"]
	pot.position = _rig.rest["Pot"] + Vector3(0, 0.012 * sin(clock * 3.4) + 0.16 * absf(tip) * float(foe.reeling), 0)
	pot.rotation = Vector3(tip if not dazed else 0.10, 0, tip * 0.8 if dazed else 0.0)
	var back := _lean.transform.affine_inverse()
	for i in 2:
		var way := i * 2.0 - 1.0
		var hand: Node3D = _rig.part["HandL" if way > 0.0 else "HandR"]
		# 有盾的时候手扣在盾边上，盾在地里也扶着。
		hand.position = back * (_plate.transform * Vector3(way * PLATE, 0.0 if foe.planted == 0 else -0.30, -0.06)) if armed else hands[i] - _rig.rest["Lean"]
	_rig.walk(step, high, 0.10)
	for key: String in ["FootL", "FootR"]:
		_rig.part[key].position.z += shift * 0.4
