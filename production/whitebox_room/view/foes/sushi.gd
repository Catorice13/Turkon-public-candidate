extends RefCounted
## 四只寿司的占位表演，用简单几何拼出来，正式模型以后另做。靠头上的料和颜色分清是哪只：
## 芒果黄片长刘海，鱼籽黑筒顶一堆橙珠，鳗鱼褐色长板加眼罩，牛油果绿波浪头嵌一颗核。都有两只圆拳头。
## 平时坐在海苔滑板上。鳗鱼出手时翻身踩到头上那块鳗鱼板上。餐罩、掉在地上的料和地面提示也在这里。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const Models = preload("../models.gd")
const Flow = preload("pose_flow.gd")
const Hops = preload("hops.gd")
const Marks = preload("sushi_marks.gd")

## 离地、高矮、前倾、侧倒、转身、抬手、伸手、翻到板上几成。
enum { UP, TALL, TILT, SWAY, SPIN, RAISE, REACH, FLIP, CHANNELS }
const NORI := Color("18261f")
const RICE := Color("fbf6ea")
const INK := Color("1d1512")
const COLORS := {&"mango_sushi": Color("ffb01f"), &"roe_sushi": Color("ff6a1f"), &"eel_sushi": Color("7a3a17"), &"avocado_sushi": Color("8cc63f")}
## 滑板面有多高，饭团坐在上面。
const SEAT := 0.20
## 餐罩多大，掀开以后几步飞走。
const DOME := 1.18
const LIFT_OFF := 30
## 出手那一下手甩出去，几步收回来。
const SWING := 14.0

var body := Node3D.new()
var marks := Marks.new()
var flow := Flow.new(PackedFloat32Array([0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]))
var shown: PackedFloat32Array:
	get:
		return flow.shown

var _kind: StringName
## 影分身的假身：一样的身子，头上没有鱼籽。
var _fake := false
var _torso := Node3D.new()
var _seat := Node3D.new()
var _topping := Node3D.new()
var _hands: Array[MeshInstance3D] = []
var _eyes: Array[Node3D] = []
var _stars := Node3D.new()
var _flakes := Node3D.new()
var _coat: MeshInstance3D
var _tails: Array[Node3D] = []
var _hot: Array[StandardMaterial3D] = []

## 餐罩和掉在地上的料只有上了场的才有，见 ground。
var _dome: Node3D
var _dome_paint: Array[StandardMaterial3D] = []
## 掀开以后走了几步，-1 是还罩着或早就飞走了。
var _gone := -1
## 餐罩罩上多久了。
var _shut := 0
var _knock := 0.0
var _loose: Node3D
var _bare_age := -1

var _source: Array = []
var _curves := {}
var _swing := 0.0
var _side := 1.0
var _tick := -1


func _init(kind: StringName, fake := false) -> void:
	_kind = kind
	_fake = fake


# --- 拼出来 -------------------------------------------------------------

func build() -> Node3D:
	body.add_child(_seat)
	body.add_child(_torso)
	_board()
	_torso.add_child(_topping)
	match _kind:
		&"roe_sushi":
			_gunkan()
		_:
			_nigiri()
	_top(_topping, true)
	_face()
	for side: float in [-1.0, 1.0]:
		var hand := _small(Models.ball(0.155), Models.paint(RICE, 0.55))
		_torso.add_child(hand)
		_hands.append(hand)
	for i in 4:
		var star := _small(Models.ball(0.075), Models.paint(Color("ffd84d"), 0.4, 0.8))
		star.position = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0) * 0.55
		_stars.add_child(star)
	_torso.add_child(_stars)
	_stars.position = Vector3.UP * 1.35
	_stars.hide()
	body.add_child(_flakes)
	if not _fake:
		_glaze()
	return body


## 小件不参加描边，只让大块的轮廓亮。
static func _small(mesh: Mesh, paint: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := Models.part(mesh, paint, at)
	node.set_meta(&"skip_edge", true)
	return node


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _pill(radius: float, long: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = long
	mesh.radial_segments = 24
	mesh.rings = 6
	return mesh


static func _drum(radius: float, tall: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = 28
	return mesh


## 海苔滑板：一片黑海苔，两头翘起，四个小轮。
func _board() -> void:
	var nori := Models.paint(NORI, 0.42)
	_seat.add_child(Models.part(_box(Vector3(1.24, 0.07, 1.30)), nori, Vector3.UP * (SEAT - 0.03)))
	for end: float in [-1.0, 1.0]:
		var lip := _small(_box(Vector3(1.24, 0.06, 0.30)), nori, Vector3(0, SEAT + 0.03, end * 0.76))
		lip.rotation.x = -end * 0.42
		_seat.add_child(lip)
		for side: float in [-1.0, 1.0]:
			var wheel := _small(_drum(0.09, 0.10), Models.paint(Color("d8dde0"), 0.3), Vector3(side * 0.46, 0.09, end * 0.44))
			wheel.rotation.z = PI * 0.5
			_seat.add_child(wheel)


func _nigiri() -> void:
	var rice := Models.part(_pill(0.45, 1.52), Models.paint(RICE, 0.7), Vector3.UP * 0.42)
	rice.rotation.z = PI * 0.5
	_torso.add_child(rice)


## 军舰：海苔围一圈，前面留一道露出眼睛的缝。
func _gunkan() -> void:
	var wall := Models.part(_drum(0.68, 0.78), Models.paint(NORI, 0.42), Vector3.UP * 0.40)
	wall.scale.z = 0.80
	_torso.add_child(wall)
	var rim := _small(_drum(0.62, 0.04), Models.paint(RICE, 0.7), Vector3.UP * 0.79)
	rim.scale.z = 0.80
	_torso.add_child(rim)
	var slit := _small(_pill(0.12, 0.84), Models.paint(RICE, 0.7), Vector3(0, 0.50, 0.475))
	slit.rotation.z = PI * 0.5
	slit.scale = Vector3(1, 1, 0.9)
	_torso.add_child(slit)
	for side: float in [-1.0, 1.0]:
		var knot := Node3D.new()
		knot.position = Vector3(side * 0.10, 0.62, -0.54)
		knot.add_child(_small(_box(Vector3(0.10, 0.05, 0.62)), Models.paint(NORI, 0.42), Vector3(0, 0, -0.30)))
		_torso.add_child(knot)
		_tails.append(knot)


## 头上的料。掉在地上的那一份用同一套拼法。mine 表示戴在头上的，进了狂暴会发红。
func _top(on: Node3D, mine: bool) -> void:
	var tint: Color = COLORS[_kind]
	var paint := Models.paint(tint, 0.28, 0.12)
	if mine:
		_hot.append(paint)
	match _kind:
		&"mango_sushi":
			var slab := Models.part(_pill(0.50, 1.70), paint, Vector3.UP * 0.84)
			slab.rotation.z = PI * 0.5
			slab.scale = Vector3(0.52, 1, 1.02)
			on.add_child(slab)
			# 刘海一直盖到眼皮，两边鬓角更长。
			for i in 9:
				var across := (i - 4) / 4.0
				var long := 0.40 + 0.26 * absf(across) ** 3.0
				var lock := _small(_pill(0.105, long), paint, Vector3(across * 0.70, 0.86 - long * 0.5, 0.47 - 0.17 * absf(across) ** 3.0))
				lock.rotation.z = across * 0.16
				on.add_child(lock)
		&"roe_sushi":
			if _fake:
				return
			for i in 24:
				var ring := 0 if i < 13 else (1 if i < 21 else 2)
				var many: int = [13, 8, 3][ring]
				var turn: float = TAU * (i - [0, 13, 21][ring]) / many + ring * 0.4
				var wide: float = [0.52, 0.32, 0.11][ring]
				var roe := Models.part(Models.ball(0.155), paint, Vector3(cos(turn) * wide, 0.86 + 0.10 * ring, sin(turn) * wide * 0.8))
				# 只让外面一圈描边。
				roe.set_meta(&"skip_edge", ring > 0)
				on.add_child(roe)
		&"eel_sushi":
			var slab := Models.part(_pill(0.46, 2.0), paint, Vector3.UP * 0.86)
			slab.rotation.z = PI * 0.5
			slab.scale = Vector3(0.36, 1, 1.0)
			on.add_child(slab)
			var stripe := Models.paint(Color("3a1808"), 0.4)
			for i in 5:
				var band := _small(_pill(0.035, 0.74), stripe, Vector3((i - 2) * 0.33, 1.015, 0))
				band.rotation.x = PI * 0.5
				band.rotation.y = 0.35
				on.add_child(band)
		&"avocado_sushi":
			var slab := Models.part(_pill(0.49, 1.62), paint, Vector3.UP * 0.80)
			slab.rotation.z = PI * 0.5
			slab.scale = Vector3(0.50, 1, 1.0)
			on.add_child(slab)
			# 波浪头：从后脑卷上来，往前勾。
			var flesh := Models.paint(Color("d9e88a"), 0.35, 0.08)
			var curl := [[-0.32, 1.04, 0.32], [-0.14, 1.34, 0.35], [0.18, 1.54, 0.33], [0.52, 1.50, 0.27], [0.72, 1.28, 0.20]]
			for i in curl.size():
				var lump := Models.part(Models.ball(curl[i][2]), flesh if i >= 3 else paint, Vector3(0, curl[i][1], curl[i][0]))
				lump.scale.x = 1.7 - 0.12 * i
				on.add_child(lump)
			on.add_child(_small(Models.ball(0.24), Models.paint(Color("6a3b1c"), 0.25), Vector3(0, 1.12, 0.46)))


func _face() -> void:
	var black := Models.paint(INK, 0.15)
	var front := 0.585 if _kind == &"roe_sushi" else 0.44
	for side: float in [-1.0, 1.0]:
		if _kind == &"eel_sushi" and side > 0.0:
			continue
		var eye := Node3D.new()
		eye.position = Vector3(side * 0.24, 0.50 if _kind != &"mango_sushi" else 0.40, front)
		var ball := _small(Models.ball(0.085), black)
		ball.scale = Vector3(1, 1.25, 0.5) if _kind != &"roe_sushi" else Vector3(1.25, 0.85, 0.4)
		eye.add_child(ball)
		eye.add_child(_small(Models.ball(0.026), Models.paint(Color.WHITE, 0.3, 0.6), Vector3(-0.03, 0.04, 0.05)))
		_torso.add_child(eye)
		_eyes.append(eye)
	match _kind:
		&"mango_sushi":
			_torso.add_child(_small(_box(Vector3(0.22, 0.035, 0.05)), black, Vector3(0, 0.22, 0.42)))
		&"eel_sushi":
			var strap := _small(_box(Vector3(1.10, 0.12, 0.05)), Models.paint(NORI, 0.42), Vector3(0.10, 0.60, 0.455))
			strap.rotation.z = -0.32
			_torso.add_child(strap)
			var patch := _small(Models.ball(0.17), Models.paint(NORI, 0.42), Vector3(0.24, 0.50, 0.42))
			patch.scale.z = 0.5
			_torso.add_child(patch)
			_torso.add_child(_small(_box(Vector3(0.26, 0.05, 0.05)), black, Vector3(-0.06, 0.24, 0.42)))
		&"avocado_sushi":
			var grin := _small(_pill(0.085, 0.46), black, Vector3(0, 0.27, 0.42))
			grin.rotation.z = PI * 0.5
			grin.scale.z = 0.5
			_torso.add_child(grin)
			_torso.add_child(_small(_box(Vector3(0.36, 0.09, 0.04)), Models.paint(Color.WHITE, 0.4), Vector3(0, 0.275, 0.455)))


## 护盾：芒果身边浮着一圈薄片，别的寿司身上裹一层糖壳。
func _glaze() -> void:
	if _kind == &"mango_sushi":
		var paint := Models.paint(Color("ffc04d8c"), 0.1, 0.25)
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for i in 6:
			var turn := TAU * i / 6.0
			var flake := _small(_box(Vector3(0.44, 0.50, 0.05)), paint, Vector3(sin(turn), 0, cos(turn)) * 1.12)
			flake.rotation = Vector3(0.12, turn, 0.10)
			flake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flake.set_meta(&"skip_overlay", true)
			_flakes.add_child(flake)
		return
	var paint := Models.paint(Color("ffc04a14"), 0.16, 0.0)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.rim_enabled = true
	# 只留一圈边和一点高光，底下的颜色不能染花，不然认不出是哪只。
	paint.metallic_specular = 0.25
	_coat = _small(Models.ball(1.0), paint, Vector3.UP * 0.58)
	_coat.scale = Vector3(1.02, 0.80, 0.80)
	_coat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coat.set_meta(&"skip_overlay", true)
	_torso.add_child(_coat)


func ground() -> Array:
	var out := []
	out.append_array(marks.build(_kind))
	_dome = Node3D.new()
	_loose = Node3D.new()
	_dome_paint = dress_dome(_dome)
	_dome.hide()
	_top(_loose, false)
	_loose.hide()
	out.append_array([_dome, _loose])
	return out


## 餐罩：透明圆罩、镀铬圈口和顶钮、一线灯带。候补的在传送带上也罩着它。
static func dress_dome(on: Node3D) -> Array[StandardMaterial3D]:
	var glass := Models.paint(Color("dff2ff38"), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.rim_enabled = true
	glass.rim = 1.0
	glass.metallic_specular = 0.9
	var shell := SphereMesh.new()
	shell.radius = DOME
	shell.height = DOME * 1.62
	shell.is_hemisphere = true
	shell.radial_segments = 32
	shell.rings = 12
	var chrome := Models.paint(Color("eef3f6"), 0.12)
	chrome.metallic = 0.85
	var light := Models.paint(Color("bfeaff"), 0.3, 1.6)
	var brim := TorusMesh.new()
	brim.inner_radius = DOME - 0.03
	brim.outer_radius = DOME + 0.06
	var strip := TorusMesh.new()
	strip.inner_radius = DOME * 0.965
	strip.outer_radius = DOME * 1.0
	for part: MeshInstance3D in [Models.part(shell, glass), Models.part(brim, chrome, Vector3.UP * 0.04), Models.part(strip, light, Vector3.UP * 0.17), Models.part(Models.ball(0.11), chrome, Vector3.UP * (DOME * 1.62 + 0.06))]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(part)
	return [glass, light]


func show_off() -> void:
	marks.show_off()
	_dome.show()
	_loose.show()
	_stars.show()


# --- 每一步 -------------------------------------------------------------

func pose(foe: Foe, clock: float, gait: float) -> void:
	var hops: Array = _curve(foe)[0] if foe.state == Foe.State.ATTACK else []
	_move(foe, clock, gait, hops)
	marks.present(foe, hops)
	if foe.battle.ticks == _tick:
		return
	_tick = foe.battle.ticks
	_show_dome(foe)
	_show_loose(foe)


## 影分身的假身也走这里：真身是谁由它自己带着。
func _move(foe: Foe, clock: float, gait: float, hops: Array) -> void:
	var real: Foe = foe.boss if _fake else foe
	for e: Dictionary in foe.battle.events:
		if e.get("foe") == real and e.kind in [&"cast", &"parry"]:
			# 影分身时三个身子共用一个出手的记号，看是从谁那里甩出来的。
			var by_me: bool = e.get("move") != &"shades" or e.at.distance_to(foe.global_position) < 0.6
			if by_me:
				_swing = 1.0
				_side = -_side
				flow.kick(1.9)
	if not _fake and foe.bare and (_bare_age < 0 or _bare_age >= 10000):
		_bare_age = 0
		flow.kick(-4.0)
	var source := [foe.state, foe.run.id if foe.run != null else 0]
	var want := _wanted(foe, clock, gait, hops)
	if _source.is_empty():
		flow.snap(want)
	var changed := not _source.is_empty() and source != _source
	_source = source
	if foe.flash == 6:
		flow.kick(-1.7)
	flow.step(want, changed, {TALL: 0.35})
	_swing = maxf(_swing - 1.0 / SWING, 0.0)
	_set_down(foe, clock)


func _set_down(foe: Foe, clock: float) -> void:
	var facing := foe.facing
	var flip := clampf(shown[FLIP], 0.0, 1.0)
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]), Vector3.UP * shown[UP])
	var tall := maxf(shown[TALL] + flow.jelly, 0.35)
	var wide := 1.0 / sqrt(tall)
	# 平时坐着；翻过来以后滑板收掉，人站到鳗鱼板上，侧着身子。
	_torso.transform = Transform3D(Basis(Vector3.UP, shown[SPIN] + 0.7 * flip) * Basis.from_scale(Vector3(wide, tall, wide)), Vector3.UP * lerpf(SEAT, 0.42, flip))
	_seat.scale = Vector3.ONE * maxf(1.0 - flip * 1.4, 0.001)
	_seat.visible = flip < 0.7
	_topping.visible = _bare_age < 0
	if _kind == &"eel_sushi":
		# 头上的鳗鱼翻到脚下，长的那头朝前。抵消身子自己的压扁和转身。
		var arc := sin(flip * PI)
		var under := Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(1.12, 1.0, 1.0)), Vector3(0, 0.20 - 0.86, 0))
		var here := _torso.transform.affine_inverse() * under
		_topping.transform = Transform3D.IDENTITY.interpolate_with(here, flip) if flip > 0.001 else Transform3D.IDENTITY
		_topping.position += Vector3.UP * 0.7 * arc
	for i in _hands.size():
		var side := i * 2.0 - 1.0
		var up := clampf(shown[RAISE], 0.0, 1.0)
		var out := clampf(shown[REACH], 0.0, 1.0)
		var at := Vector3(side * 0.84, 0.36 + 0.03 * sin(clock * 3.0 + i), 0.24)
		at = at.lerp(Vector3(side * 0.50, 1.38, 0.18), up).lerp(Vector3(side * 0.36, 0.52, 0.92), out)
		if side == _side:
			at += Vector3(-side * 0.35, 0.10, 0.95) * _swing * _swing
		if foe.has_method("rubbing") and foe.rubbing() > 0.0:
			# 两只手在头顶来回搓。
			var rub := clock * 13.0 + i * PI
			at = Vector3(side * (0.34 + 0.22 * foe.rubbing()), 1.42 + 0.22 * foe.rubbing() + 0.10 * sin(rub), 0.22 * cos(rub))
		_hands[i].position = at
	var shut := 0.18 if foe.has_method("lying") and foe.lying() else 1.0
	for eye in _eyes:
		eye.scale.y = lerpf(eye.scale.y, shut if fposmod(clock, 3.1) > 0.12 else 0.15, 0.5)
	for i in _tails.size():
		_tails[i].rotation = Vector3(0.35 + 0.20 * sin(clock * 5.0 + i), 0.35 * (i * 2 - 1), 0)
	_stars.visible = foe.state == Foe.State.SPENT or foe.state == Foe.State.CRACKED
	_stars.rotation.y = clock * 5.0
	if _fake:
		return
	var guarded: bool = foe.counter != null and foe.counter.guard() > 0.0 and not foe.covered()
	if _coat != null:
		_coat.visible = guarded
	_flakes.visible = guarded and foe.guarding()
	_flakes.rotation.y = clock * 1.3
	_flakes.position.y = 0.72 + 0.06 * sin(clock * 2.0)
	# 狂暴以后头上的料烧红，一明一暗。
	var heat := (0.55 + 0.25 * sin(clock * 6.0)) if foe.enraged else 0.12
	for paint in _hot:
		paint.emission = COLORS[_kind].lerp(Color("ff3b12"), 0.5 if foe.enraged else 0.0)
		paint.emission_energy_multiplier = heat


func _show_dome(foe: Foe) -> void:
	var on: bool = foe.state == Foe.State.ENTER or foe.covered()
	if on:
		_gone = 0
		_shut += 1
		_dome.show()
		var at := Vector3.UP * maxf(shown[UP], 0.0)
		if foe.state != Foe.State.ENTER and (foe.enraged or foe.riding) and _shut < 12:
			# 半路罩下来的，从头顶落下。
			at.y += 3.2 * (1.0 - ease(_shut / 12.0, 0.4))
		for e: Dictionary in foe.battle.events:
			if e.kind == &"hit" and e.target == foe:
				_knock = 1.0
		_knock = maxf(_knock - 1.0 / 14.0, 0.0)
		var ripple := 1.0 + 0.05 * _knock * sin(_knock * 22.0)
		_dome.transform = Transform3D(Basis.from_scale(Vector3(ripple, 2.0 - ripple, ripple)), at)
		_dome_paint[0].albedo_color.a = 0.22 + 0.35 * _knock
		_dome_paint[1].emission_energy_multiplier = 1.6 + 2.0 * _knock
	elif _gone >= 0:
		# 掀开，飞回最近的传送带。
		_gone += 1
		_shut = 0
		var t := float(_gone) / LIFT_OFF
		if t >= 1.0:
			_gone = -1
			_dome.hide()
			return
		var home: Vector3 = foe.counter.belt_at(foe.counter.belt_near(foe.global_position)) - foe.global_position
		_dome.transform = Transform3D(Basis(Vector3.RIGHT, 0.7 * sin(t * PI)) * Basis.from_scale(Vector3.ONE * lerpf(1.0, 0.45, t)), home * t * t + Vector3.UP * 2.6 * sin(t * PI))
		_dome_paint[0].albedo_color.a = 0.22 * (1.0 - t * t)


## 飞出去的料：翻着跟头落到身后，坐着的时候一直在那，站起来时跳回头上。
func _show_loose(foe: Foe) -> void:
	if _bare_age < 0:
		return
	_bare_age += 1
	var side := foe.facing.cross(Vector3.UP)
	var rest := side * 1.5 - foe.facing * 0.7
	var t := clampf(_bare_age / 26.0, 0.0, 1.0)
	var at := rest * t + Vector3.UP * (2.2 * sin(t * PI) - 0.62 * t)
	var spin := Basis(side, -TAU * t)
	if not foe.bare:
		if _bare_age < 10000:
			_bare_age = 10000
		var back := (_bare_age - 10000) / 14.0
		if back >= 1.0:
			_bare_age = -1
			_loose.hide()
			flow.kick(-2.0)
			return
		at = rest * (1.0 - back) + Vector3.UP * (1.4 * sin(back * PI) - 0.62 * (1.0 - back))
		spin = Basis(side, TAU * back)
	_loose.show()
	_loose.transform = Transform3D(spin * Basis(-foe.facing.cross(Vector3.UP), Vector3.UP, foe.facing), at)


# --- 姿势 ---------------------------------------------------------------

## 每一招的跳和三条曲线，第一次用到时算好。
func _curve(foe: Foe) -> Array:
	var def: ActionDef = foe.run.def
	if not _curves.has(def):
		var hops := Hops.read(def)
		_curves[def] = [hops, Hops.curves(hops)]
	return _curves[def]


func _wanted(foe: Foe, clock: float, gait: float, hops: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	if _fake:
		_shade(out, foe.boss, foe, clock)
		return out
	var t := foe.state_ticks
	match foe.state:
		Foe.State.ENTER:
			out[UP] = Flow.along([[0, 4.2], [26, 0.0], [31, 0.14], [36, 0.0]], t)
			out[TALL] = Flow.along([[0, 1.1], [24, 1.08], [28, 0.66], [34, 1.06], [Foe.ENTER_TICKS, 1.0]], t)
		Foe.State.OPENING:
			# 罩子里：舒展一下；进狂暴的那次一直憋着劲抖，最后猛地撑开。
			var left: int = foe.warm - t
			out[TALL] = 1.0 + 0.04 * sin(clock * 5.0)
			if foe.enraged:
				out[TALL] = 0.80 + 0.03 * sin(clock * 38.0)
				out[RAISE] = 0.0
			if left < 16:
				out[TALL] = Flow.along([[0, 1.0], [5, 1.24], [11, 0.74], [16, 0.80]], left)
				out[RAISE] = smoothstep(14.0, 3.0, left)
		Foe.State.ATTACK:
			_attack(out, foe, clock, hops)
		Foe.State.BROKEN:
			# 整个翻倒在一边。
			out[SWAY] = Flow.along([[0, 0.0], [8, 1.55], [14, 1.18], [20, 1.36], [26, 1.28]], t)
			out[UP] = Flow.along([[0, 0.0], [5, 0.5], [12, 0.42], [16, 0.52], [22, 0.45]], t)
			out[TALL] = Flow.along([[0, 1.0], [6, 0.8], [13, 1.12], [22, 0.96], [30, 1.0]], t) + 0.02 * sin(clock * 4.0)
			out[SPIN] = 0.0
		Foe.State.SPENT, Foe.State.CRACKED:
			var bare := foe.state == Foe.State.CRACKED
			out[TALL] = Flow.along([[0, 1.0], [6, 0.52], [14, 1.0], [22, 0.72], [30, 0.80]], t) + 0.02 * sin(clock * 3.0)
			out[SWAY] = (0.08 if bare else 0.26) * sin(clock * 3.4)
			out[TILT] = (0.12 if bare else 0.16 * cos(clock * 3.4))
			out[SPIN] = 0.0 if bare else 0.5 * sin(clock * 1.7)
		_:
			var fast: float = foe.last_motion.length() * 60.0
			out[TALL] = 1.0 + 0.025 * sin(clock * 3.2)
			out[SWAY] = 0.05 * sin(clock * 2.1)
			out[TILT] = 0.05 * minf(fast, 2.0) + 0.03 * gait
			if foe.riding:
				var on: float = foe.counter.ride_hop(foe)
				out[UP] = 1.1 * sin(on * PI)
				out[TALL] = 1.0 + 0.12 * sin(on * PI) - 0.10 * (1.0 if on >= 1.0 else 0.0)
				out[RAISE] = sin(on * PI)
	return out


func _attack(out: PackedFloat32Array, foe: Foe, clock: float, hops: Array) -> void:
	var def: ActionDef = foe.run.def
	var at: int = foe.run.clock
	var open := def.first_open()
	if not hops.is_empty():
		out[TALL] = Flow.along(_curves[def][1][0], at)
		out[TILT] = Flow.along(_curves[def][1][1], at)
		for hop: RefCounted in hops:
			if at >= hop.takeoff and at < hop.land:
				out[UP] = hop.lift * Hops.arc(float(at - hop.takeoff + 1) / (hop.land - hop.takeoff))
				out[RAISE] = 0.7
	match def.id:
		&"slices":
			# 拧身蓄力，把头甩一整圈，再张着手等飞片回来，接住时一顿。
			var home: int = open + foe.def.slice_out_ticks + foe.def.slice_back_ticks
			out[SPIN] = Flow.along([[0, 0.0], [open * 0.8, -1.7], [open - 4, -1.8], [open + 6, 1.5], [open + 16, -0.3], [open + 26, 0.0]], at)
			out[TALL] = Flow.along([[0, 1.0], [open * 0.7, 0.72], [open - 4, 0.68], [open + 2, 1.22], [open + 12, 0.90], [open + 22, 1.0], [home - 8, 1.06], [home, 0.80], [home + 8, 1.05], [home + 14, 1.0]], at)
			out[RAISE] = smoothstep(open + 20, open + 40, at) * smoothstep(home + 8, home - 2, at) * 0.8
		&"guard":
			out[REACH] = Flow.along([[open - 2, 0.0], [open + 3, 1.0], [open + 16, 0.8], [open + 28, 0.0]], at)
		&"encore":
			if at < open:
				out[TALL] = Flow.along([[0, 1.0], [open * 0.4, 0.72], [open * 0.7, 1.16], [open, 0.80]], at)
				out[RAISE] = Flow.along([[open * 0.3, 0.0], [open * 0.7, 1.0], [open, 0.9]], at)
			elif foe.ringing():
				# 圈往外它就蹿高，往回它就压低，头跟着左右甩。
				var far: float = clampf((foe.ring_radius - foe.def.ring.x) / maxf(foe.ring_far - foe.def.ring.x, 0.1), 0.0, 1.0)
				out[TALL] = 0.80 + 0.36 * far
				out[UP] = 0.22 * far
				out[SPIN] = (1.0 if foe.beat % 2 == 0 else -1.0) * 0.9 * sin(far * PI)
				out[RAISE] = far
				out[REACH] = 0.6 * (1.0 - far)
		&"string":
			var beat := fposmod(at - open, foe.def.small_every) / float(foe.def.small_every)
			var on: bool = at >= open and at < open + foe.def.small_every * foe.def.small_count
			out[TILT] = Flow.along([[0, 0.0], [open - 5, -0.30], [open + 2, 0.18], [open + 50, 0.12], [open + 64, 0.0]], at)
			out[TALL] = 0.86 + 0.22 * (1.0 - beat) if on else Flow.along([[0, 1.0], [open - 6, 0.76], [open, 0.90], [open + 50, 0.90], [open + 62, 1.0]], at)
			out[REACH] = 0.55 if on else 0.0
		&"big_roe":
			if at > open - 14:
				out[TILT] = Flow.along([[open - 14, 0.0], [open - 4, -0.38], [open + 3, 0.42], [open + 14, 0.10], [open + 24, 0.0]], at)
				out[TALL] = Flow.along([[open - 14, 0.92], [open - 4, 0.70], [open + 3, 1.20], [open + 12, 0.90], [open + 22, 1.0]], at)
				out[REACH] = Flow.along([[open - 1, 0.0], [open + 2, 1.0], [open + 16, 0.0]], at)
			elif foe.rubbing() > 0.0:
				# 球越搓越大，身子被压得越低，还一颤一颤。
				out[TALL] = 1.0 - 0.16 * foe.rubbing() + 0.03 * sin(clock * 26.0)
		&"shades":
			if at < open:
				out[TALL] = Flow.along([[0, 1.0], [open * 0.6, 0.66], [open * 0.85, 0.70], [open, 1.0]], at)
				out[RAISE] = smoothstep(open * 0.2, open * 0.6, at)
			else:
				_shade(out, foe, foe, clock)
		&"charge", &"charge_again":
			_rush(out, foe, at, open, def)
		&"slam":
			var parts := def.segments
			out[FLIP] = smoothstep(4.0, 20.0, at) * smoothstep(def.total_ticks - 8.0, def.total_ticks - 30.0, at)
			if foe.run.segment_index() == 0:
				out[UP] = 0.9 * sin(clampf(float(at) / parts[1].from_tick, 0.0, 1.0) * PI)
				out[RAISE] = 0.7
			elif foe.run.segment_index() == 1:
				out[TALL] = 0.82
				out[SWAY] = 0.16 * sin(clock * 9.0)
				out[TILT] = 0.18
				out[REACH] = 0.3
		&"surge":
			out[FLIP] = smoothstep(4.0, 20.0, at)
			var warned: int = _raised(foe)
			if foe.cresting():
				out[UP] = 0.62
				out[TALL] = 0.88 + 0.05 * sin(clock * 11.0)
				out[SWAY] = 0.14 * sin(clock * 7.0)
				out[RAISE] = 0.5
			elif warned > 0:
				# 压低身子，两手从下往上一捞，浪跟着起来。
				var w: int = foe.def.surge.warn_ticks
				out[TALL] = Flow.along([[0, 0.95], [w * 0.7, 0.66], [w, 1.2]], warned)
				out[RAISE] = smoothstep(w * 0.72, w, warned)
			else:
				out[TALL] = 0.95 + 0.04 * sin(clock * 6.0)
				out[RAISE] = 0.35
		&"dive":
			out[FLIP] = smoothstep(def.total_ticks - 6.0, def.total_ticks - 26.0, at)
			if not hops.is_empty():
				out[UP] = maxf(out[UP], 0.62 * smoothstep(hops[0].land, hops[0].takeoff, at))
			out[RAISE] = 0.8 if at < open else 0.0
		&"bombs", &"bowl":
			_lob(out, def, at)
			if def.id == &"bowl":
				out[TALL] = lerpf(out[TALL], 0.86, 0.5)
		&"duel":
			var last := def.segments[-1].from_tick
			if at > last:
				var wind: float = 1.0 - clampf(foe.wind / float(foe.def.duel_wind_ticks), 0.0, 1.0)
				var busy: bool = is_instance_valid(foe.pit) and not foe.pit.leaving
				out[RAISE] = 0.35 if busy else wind
				out[TALL] = 0.94 + 0.03 * sin(clock * 7.0) if busy else 1.0 - 0.24 * wind
				out[TILT] = 0.10 if busy else -0.24 * wind
		&"ride_slices":
			# 拧身蓄力，场边一整排飞出来那一下猛地一甩，再张手等它们回来。
			out[SPIN] = Flow.along([[0, 0.0], [open * 0.8, -1.7], [open - 4, -1.8], [open + 6, 1.5], [open + 16, -0.3], [open + 26, 0.0]], at)
			out[TALL] = Flow.along([[0, 1.0], [open * 0.7, 0.72], [open - 4, 0.68], [open + 2, 1.22], [open + 12, 0.90], [open + 22, 1.0]], at)
			out[RAISE] = smoothstep(open + 4, open + 20, at)
		&"ride_waves":
			# 压低，两手从下往上一捞，浪推出去。
			out[TALL] = Flow.along([[0, 0.95], [open * 0.7, 0.66], [open, 1.24], [open + 12, 0.90], [def.total_ticks, 0.95]], at)
			out[RAISE] = Flow.along([[open * 0.6, 0.0], [open, 1.0], [open + 14, 0.0]], at)
			out[TILT] = Flow.along([[0, 0.0], [open * 0.7, 0.18], [open + 2, -0.24], [open + 16, 0.0]], at)
		&"ride_spray":
			# 每撒一把往前一送。
			var every: int = foe.def.spray_every
			var on: bool = at >= open and at < open + every * foe.def.spray_volleys
			var beat := fposmod(at - open, every) / float(every)
			out[TALL] = 0.80 + 0.38 * (1.0 - beat) * (1.0 - beat) if on else Flow.along([[0, 0.95], [open - 4, 0.70], [open, 1.0]], at)
			out[TILT] = 0.26 * (1.0 - beat) if on else Flow.along([[0, 0.0], [open - 4, -0.28], [open, 0.1]], at)
			out[REACH] = 0.8 * (1.0 - beat) if on else 0.0
		&"ride_pit":
			out[TALL] = Flow.along([[0, 0.92], [open - 6, 0.68], [open + 2, 1.20], [open + 12, 0.88], [def.total_ticks, 0.95]], at)
			out[RAISE] = Flow.along([[0, 0.0], [open - 6, 1.0], [open, 0.9], [open + 4, 0.0]], at)
			out[TILT] = Flow.along([[0, 0.0], [open - 6, -0.26], [open + 4, 0.30], [open + 16, 0.0]], at)


## 一颗接一颗往外扔：每一下前面压低、往后仰，出手时弹起来。
func _lob(out: PackedFloat32Array, def: ActionDef, at: int) -> void:
	if not _curves[def].size() > 2:
		var tall := [[0, 1.0]]
		var tilt := [[0, 0.0]]
		var from := 0
		for strike in def.strikes:
			var gap := strike.open_tick - from
			tall += [[from + gap * 0.65, 0.72], [strike.open_tick - 2, 0.70], [strike.open_tick + 3, 1.20]]
			tilt += [[from + gap * 0.65, -0.26], [strike.open_tick - 2, -0.28], [strike.open_tick + 3, 0.30]]
			from = strike.open_tick + 3
		tall += [[from + 10, 0.88], [from + 20, 1.0]]
		tilt += [[from + 14, 0.0], [from + 20, 0.0]]
		_curves[def].append_array([tall, tilt])
	out[TALL] = Flow.along(_curves[def][2], at)
	out[TILT] = Flow.along(_curves[def][3], at)
	out[RAISE] = clampf(-out[TILT] * 3.4, 0.0, 1.0)


## 冲锋：跳起来翻身踩板，压低蓄力，冲出去时整个人往前扑、拉长；刹住时往后仰。
func _rush(out: PackedFloat32Array, foe: Foe, at: int, open: int, def: ActionDef) -> void:
	var again := def.id == &"charge_again"
	var close: int = def.strikes[0].close_tick
	out[FLIP] = 1.0 if again else smoothstep(4.0, 20.0, at)
	if not again:
		out[UP] = 0.7 * sin(clampf(at / 22.0, 0.0, 1.0) * PI)
	out[TALL] = Flow.along([[0, 0.9 if again else 1.0], [open * 0.5, 0.92], [open - 4, 0.62], [open + 3, 1.16], [open + 14, 0.94], [close, 0.94], [close + 5, 0.70], [close + 14, 1.06], [close + 22, 1.0]], at)
	out[TILT] = Flow.along([[0, 0.0], [open - 4, -0.22], [open + 4, 0.34], [close, 0.30], [close + 6, -0.34], [close + 18, 0.0]], at)
	out[SWAY] = 0.10 * sin(at * 0.5) * (1.0 if foe.rushing() else 0.0)
	out[REACH] = 0.35 if foe.rushing() else 0.0
	out[RAISE] = 0.4 if foe.rushing() else 0.0
	if at > close + 10 and not again:
		return
	out[FLIP] *= smoothstep(def.total_ticks, close + 12.0, at) if again else 1.0


## 三个身子一个样：平时抱手蹲着，轮到谁甩谁抬手；真身要放大的那一把时两手都举起来。
func _shade(out: PackedFloat32Array, real: Foe, who: Foe, clock: float) -> void:
	out[TALL] = 0.90 + 0.02 * sin(clock * 4.0)
	out[REACH] = 0.45
	if real.grudge != null and who == real:
		var t: float = 1.0 - float(real.grudge_left) / real.def.rage_warn
		out[TALL] = lerpf(0.90, 1.22, t)
		out[RAISE] = t
		out[REACH] = 0.0
	elif real.thrower == who:
		var t: float = clampf(1.0 - float(real.throw_left) / real.def.star_warn, 0.0, 1.0)
		out[TALL] = lerpf(0.90, 0.70, smoothstep(0.0, 0.8, t))
		out[TILT] = -0.22 * t
		out[RAISE] = t
		out[REACH] = 0.0


## 怒涛这一次的预警走了几步，没在预警是 0。
static func _raised(foe: Foe) -> int:
	if foe.planned.is_empty():
		return 0
	var own: Resource = foe.def.surge
	return (foe.run.clock - own.first_tick) % own.every_ticks


## 影分身的假身，由 sushi_view.gd 摆。
func pose_shade(piece: Foe, clock: float) -> void:
	_move(piece, clock, 0.0, [])
	body.global_position = piece.global_position + Vector3.UP * shown[UP]


## 罩在餐罩里、排在传送带上等着的那一只，只要样子。
func idle(clock: float) -> void:
	_torso.position.y = SEAT
	_torso.scale = Vector3(1, 1.0 + 0.02 * sin(clock * 3.0), 1)
	for i in _hands.size():
		_hands[i].position = Vector3((i * 2.0 - 1.0) * 0.84, 0.36, 0.24)
	_stars.hide()
	if _coat != null:
		_coat.hide()
	_flakes.hide()
