extends RefCounted
## 四只寿司的表演。模型在 ../../../enemies/sushi_four/，这里按规则走到哪一步摆姿势、换神情。
## 平时坐在海苔滑板上，神情认真；鳗鱼出手时翻身踩到头上那块鳗鱼板上。上下传送带都是高高跃起。
## 软：身子由 pose_flow.gd 的弹簧压扁、回弹，头上的料慢半拍跟着。餐罩、掉在地上的料和地面提示也在这里。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const Look = preload("../../../enemies/sushi_four/look.gd")
const Fire = preload("../../../enemies/sushi_four/fire.gd")
const Flow = preload("pose_flow.gd")
const Hops = preload("hops.gd")
const Marks = preload("sushi_marks.gd")

## 离地、高矮、前倾、侧倒、转身、抬手、伸手、翻到板上几成。
enum { UP, TALL, TILT, SWAY, SPIN, RAISE, REACH, FLIP, CHANNELS }
const COLORS := {&"mango_sushi": Color("ffb01f"), &"roe_sushi": Color("ff6a1f"), &"eel_sushi": Color("7a3a17"), &"avocado_sushi": Color("8cc63f")}
## 滑板面有多高，饭团坐在上面。
const SEAT := 0.20
## 传送带面有多高；跃上跃下时，最高处还要再高出多少。
const TABLE := 0.75
const LEAP := 2.7
## 餐罩掀开以后几步飞走。
const LIFT_OFF := 30
## 上场跃下来第几步落地。
const LANDED := 28
## 出手那一下手甩出去，几步收回来。
const SWING := 14.0
const DT := 1.0 / 60.0
const REST := [0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## 短绒撑出去多厚，描边要让到它外面。
const FUZZ := 0.034

## 排在传送带上的那一碟最后在哪里，上场时从那里跃下来。由 sushi_view.gd 写。
static var stands := {}
## 首领房开场：刚亮过相的那几只光着跃下来，落地那一刻餐罩才扣上。平时连着餐罩一起跃下。
static var bare_entry := false

var body := Node3D.new()
var marks := Marks.new()
var flow := Flow.new(PackedFloat32Array(REST))
var shown: PackedFloat32Array:
	get:
		return flow.shown

var _kind: StringName
## 影分身的假身：一样的身子，头上没有鱼籽。
var _fake := false
var _look: Node3D
var _torso: Node3D
var _seat: Node3D
var _topping: Node3D
var _scraps: Node3D
var _hands: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _tails: Array[Node3D] = []
var _tyres: Array[Node3D] = []
## 眼珠、会晃的鱼籽、会弹的鳗鱼、会烤焦的料、挨打会亮的全部。
var _gazers: Array[MeshInstance3D] = []
var _eggs: MeshInstance3D
var _boards: Array[MeshInstance3D] = []
var _toast: Array[MeshInstance3D] = []
var _lit: Array[MeshInstance3D] = []
var _stars := Node3D.new()
var _flakes: Node3D
var _coat: Node3D
## 糖壳裹到几成。
var _wrapped := 0.0
var _fire: Fire
var _mood := &""
var _burnt := -1.0
var _bright := -1.0
var _gaze := Vector2.ZERO
var _roll := 0.0

## 餐罩和掉在地上的料只有上了场的才有，见 ground。
var _dome: Node3D
## 掀开以后走了几步，-1 是还罩着或早就飞走了。
var _gone := -1
## 餐罩罩上多久了。
var _shut := 0
var _knock := 0.0
## 上一下打在罩面哪里（罩子自己的坐标），全 0 是没有受击点。
var _spot := Vector3.ZERO
var _loose: Node3D
## 料最低的一点，落在地上时垫平用。
var _low := 0.0
var _bare_age := -1

var _source: Array = []
var _curves := {}
var _swing := 0.0
var _side := 1.0
var _tick := -1
## 上场时从传送带上哪里跃下来；上一步是不是在空中；这一步离规则里的位置多远。
var _from := Vector3.INF
var _flying := false
## 在空中翻跟头翻到哪里。
var _over := 0.0
var _off := Vector3.ZERO
## 头上的料慢半拍：它现在在哪、多快，比身子落后多少。
var _crown := Vector3.INF
var _crown_speed := Vector3.ZERO
var _lag := Vector3.ZERO


func _init(kind: StringName, fake := false) -> void:
	_kind = kind
	_fake = fake


# --- 拼起来 -------------------------------------------------------------

func build() -> Node3D:
	_look = Look.figure(_kind)
	body.add_child(_look)
	_seat = _part("Seat")
	_torso = _part("Torso")
	_topping = _part("Topping")
	_scraps = _part("Scraps")
	for word: String in ["Hand_R", "Hand_L"]:
		_hands.append(_part(word))
	for word: String in ["Eye_L", "Eye_R"]:
		if _part(word) != null:
			_eyes.append(_part(word))
	for word: String in ["Tail_L", "Tail_R"]:
		if _part(word) != null:
			_tails.append(_part(word))
	for word: String in ["Tyre_LB", "Tyre_LF", "Tyre_RB", "Tyre_RF"]:
		_tyres.append(_part(word))
	if _fake:
		_scraps.hide()
	for i in 5:
		var star := Look.piece(&"DizzyStar")
		star.position = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0) * 0.66
		_stars.add_child(star)
	_torso.add_child(_stars)
	_stars.hide()
	if not _fake:
		_glaze()
		_fire = Fire.new()
		body.add_child(_fire)
	var box := AABB()
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		# 闪白用着色器自己的 flash，通用的那层盖不住绒毛。描边只给大块的轮廓。
		part.set_meta(&"skip_overlay", true)
		part.set_meta(&"skip_edge", not String(part.name) in ["Slices", "Eggs", "Slab", "Wall", "Board"])
		var paint := part.material_override as ShaderMaterial
		if paint == null:
			continue
		if _look.is_ancestor_of(part):
			_lit.append(part)
			if paint.shader == Look.EYE:
				_gazers.append(part)
		if _topping.is_ancestor_of(part):
			_toast.append(part)
			box = part.get_aabb() if box.size == Vector3.ZERO else box.merge(part.get_aabb())
			if part.mesh.get_blend_shape_count() == 3:
				_boards.append(part)
			if part.name == &"Eggs":
				_eggs = part
	# 眯起来的芝麻是普通材质，也要跟着鳗鱼弹。
	for part: MeshInstance3D in _topping.find_children("*", "MeshInstance3D", true, false):
		if part.mesh.get_blend_shape_count() == 3 and not part in _boards:
			_boards.append(part)
	_low = box.position.y
	if _kind != &"roe_sushi":
		_hull(_part("Body") as MeshInstance3D)
	_set_mood(&"Calm")
	return body


func _part(word: String) -> Node3D:
	return _look.find_child(word, true, false) as Node3D


## 描边挂在饭团上会被绒毛盖住。另放一个大一圈、自己不画的壳给它描。
func _hull(rice: MeshInstance3D) -> void:
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = rice.mesh
	hull.layers = 0
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.set_meta(&"skip_overlay", true)
	var box := rice.get_aabb()
	var grow := (box.size + Vector3.ONE * FUZZ * 2.0) / box.size
	hull.transform = Transform3D(Basis.from_scale(grow), box.get_center() - box.get_center() * grow)
	rice.add_child(hull)


## 护盾：芒果身边浮着一圈薄片，别的寿司身上裹一层糖壳。
func _glaze() -> void:
	if _kind == &"mango_sushi":
		_flakes = Node3D.new()
		body.add_child(_flakes)
		for i in 6:
			var turn := TAU * i / 6.0
			var flake := Look.piece(&"GuardFlake")
			flake.transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, 0.10), Vector3(sin(turn), 0, cos(turn)) * 1.16)
			_flakes.add_child(flake)
		_flakes.hide()
		return
	_coat = Look.piece(&"SugarCoat")
	_torso.add_child(_coat)
	_coat.hide()


func ground() -> Array:
	var out := []
	out.append_array(marks.build(_kind))
	_dome = Look.piece(&"ServingDome")
	_dome.hide()
	_loose = _topping.duplicate()
	_loose.hide()
	out.append_array([_dome, _loose])
	return out


func show_off() -> void:
	marks.show_off()
	_dome.show()
	_loose.show()
	_stars.show()
	_fire.show_off()
	if _coat != null:
		_coat.show()
	if _flakes != null:
		_flakes.show()


# --- 神情和料的状态 -----------------------------------------------------

func _set_mood(word: StringName) -> void:
	if _mood != word:
		_mood = word
		Look.mood(_look, word)
		for eye in _eyes:
			eye.rotation.z = 0.0


## 平时认真，出手时绷紧，狂暴时瞪着，倒了转圈，掉了料发懵。
func _feel(foe: Foe) -> void:
	if foe.state == Foe.State.CRACKED or foe.bare:
		_set_mood(&"Blank")
	elif foe.state == Foe.State.SPENT or foe.state == Foe.State.BROKEN:
		_set_mood(&"Dizzy")
	elif foe.enraged:
		_set_mood(&"Rage")
	elif foe.state == Foe.State.ATTACK or foe.riding:
		_set_mood(&"Ready")
	else:
		_set_mood(&"Calm")


func _tell(parts: Array[MeshInstance3D], word: String, value: Variant) -> void:
	for part in parts:
		part.set_instance_shader_parameter(word, value)


## 场地外面、柜台上面：0 是在场里，1 是完全在台面上方。飞过去的东西照它抬高。
static func over(counter: RefCounted, at: Vector3) -> float:
	var line: PackedVector2Array = counter.shape
	var p := Vector2(at.x, at.z)
	var away := INF
	for i in line.size():
		away = minf(away, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[(i + 1) % line.size()])))
	away = sqrt(away) * (-1.0 if Geometry2D.is_point_in_polygon(p, line) else 1.0)
	return smoothstep(-0.75, 0.10, away)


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
		flow.kick(-1.9)
	# 高高落下来那一下，压得比平时狠。
	var flying: bool = not _fake and _airborne(foe)
	if _flying and not flying:
		flow.kick(-5.2)
	_flying = flying
	if foe.state != Foe.State.ENTER:
		_off = Vector3.ZERO
	flow.step(want, changed, {TALL: 0.35})
	_swing = maxf(_swing - 1.0 / SWING, 0.0)
	_feel(real)
	_set_down(foe, clock)
	_show_heat(real, foe)


## 正从传送带上跃下来、跃上去，或刚上场还没落地。
func _airborne(foe: Foe) -> bool:
	return foe.leaping() < 1.0 or (foe.riding and foe.counter.ride_hop(foe) < 1.0) or (foe.state == Foe.State.ENTER and foe.state_ticks < 28)


## 料慢半拍：一根弹簧追着头顶走，追不上的那一截就是它往后拖、往上抛的量。
func _drag(top: Vector3) -> void:
	if not _crown.is_finite() or _crown.distance_to(top) > 2.0:
		_crown = top
		_crown_speed = Vector3.ZERO
	_crown_speed += ((top - _crown) * 330.0 - _crown_speed * 15.0) * DT
	_crown += _crown_speed * DT
	var gap := _crown - top
	if gap.length() > 0.24:
		gap = gap.normalized() * 0.24
		_crown = top + gap
	_lag = gap


func _set_down(foe: Foe, clock: float) -> void:
	var facing := foe.facing
	var flip := clampf(shown[FLIP], 0.0, 1.0)
	var turn := Basis(-facing.cross(Vector3.UP), Vector3.UP, facing)
	var up := shown[UP]
	if not _fake and foe.counter != null and foe.perched():
		# 踩着浪冲到柜台上时，至少和台面一样高。
		up = maxf(up, TABLE * over(foe.counter, foe.global_position))
	var tumble := Transform3D(Basis(Vector3.RIGHT, _over), Vector3.ZERO).translated_local(Vector3.DOWN * 0.75).translated(Vector3.UP * 0.75)
	body.transform = Transform3D(turn, _off + Vector3.UP * up) * tumble * Transform3D(Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]), Vector3.ZERO)
	var tall := maxf(shown[TALL] + flow.jelly, 0.35)
	var wide := 1.0 / sqrt(tall)
	# 平时坐着；翻过来以后滑板收掉，人站到鳗鱼板上，侧着身子。
	_torso.transform = Transform3D(Basis(Vector3.UP, shown[SPIN] + 0.7 * flip) * Basis.from_scale(Vector3(wide, tall, wide)), Vector3.UP * lerpf(SEAT, 0.42, flip))
	_seat.scale = Vector3.ONE * maxf(1.0 - flip * 1.4, 0.001)
	_seat.visible = flip < 0.7
	_drag(foe.global_position + _off + Vector3.UP * (up + SEAT + 0.85 * tall))
	var lag := (turn * Basis(Vector3.UP, shown[SPIN] + 0.7 * flip)).inverse() * _lag * (1.0 - flip)
	_crown_sits(foe, flip, lag, clock)
	_roll += foe.last_motion.dot(facing) / 0.09
	for tyre in _tyres:
		tyre.rotation.x = _roll
	for i in _hands.size():
		var side := i * 2.0 - 1.0
		var raised := clampf(shown[RAISE], 0.0, 1.0)
		var out := clampf(shown[REACH], 0.0, 1.0)
		var at := Vector3(side * 0.84, 0.36 + 0.03 * sin(clock * 3.0 + i), 0.24)
		at = at.lerp(Vector3(side * 0.62, 1.36, 0.22), raised).lerp(Vector3(side * 0.40, 0.50, 0.98), out)
		if side == _side:
			at += Vector3(-side * 0.35, 0.10, 0.95) * _swing * _swing
		if foe.has_method("rubbing") and foe.rubbing() > 0.0:
			# 两只手在头顶来回搓。
			var rub := clock * 13.0 + i * PI
			at = Vector3(side * (0.34 + 0.22 * foe.rubbing()), 1.42 + 0.22 * foe.rubbing() + 0.10 * sin(rub), 0.22 * cos(rub))
		# 拳头也慢一点点，身子压扁时它自己不变形。
		_hands[i].transform = Transform3D(Basis.from_scale(Vector3(1.0 / wide, 1.0 / tall, 1.0 / wide)), at + lag * Vector3(0.5, 0.35, 0.5))
	_look_around(foe, turn, clock)
	for i in _tails.size():
		_tails[i].rotation = Vector3(0.30 + 0.16 * sin(clock * 5.0 + i) - lag.z * 3.0 + lag.y * 2.0, 0.35 * (1 - i * 2) - lag.x * 2.0, 0)
	_spin_stars(foe.state == Foe.State.SPENT or foe.state == Foe.State.CRACKED or foe.state == Foe.State.BROKEN, clock)
	var bright := clampf(foe.flash / 6.0, 0.0, 1.0)
	if bright != _bright:
		_bright = bright
		_tell(_lit, "flash", bright)
	if _fake:
		return
	var guarded: bool = foe.counter != null and foe.counter.guard() > 0.0 and not foe.covered()
	if _coat != null:
		_wrapped = move_toward(_wrapped, 1.0 if guarded else 0.0, 1.0 / 26.0 if guarded else 0.1)
		_coat.visible = _wrapped > 0.0
		for part: MeshInstance3D in _coat.find_children("*", "MeshInstance3D", true, false):
			part.set_instance_shader_parameter("wrap", _wrapped)
	if _flakes != null:
		_flakes.visible = guarded and foe.guarding()
		_flakes.rotation.y = clock * 1.3
		_flakes.position.y = 0.72 + 0.06 * sin(clock * 2.0)


## 头上的料：慢半拍地歪、抛、落。鱼籽一颗颗晃，鳗鱼两头往上弹。
func _crown_sits(foe: Foe, flip: float, lag: Vector3, clock: float) -> void:
	_topping.visible = _bare_age < 0 and not _fake
	# 料掉了，头顶还粘着一点。
	_scraps.visible = _bare_age >= 0 and not _fake
	if not _topping.visible:
		return
	var sits := Transform3D(Basis(Vector3.RIGHT, lag.z * 0.75) * Basis(Vector3.BACK, -lag.x * 0.75), Vector3(lag.x * 0.30, maxf(lag.y, -0.02) * 0.65, lag.z * 0.30))
	if not _boards.is_empty():
		# 鳗鱼翻到脚下，长的那头朝前。抵消身子自己的压扁和转身。
		var under := Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(1.12, 1.0, 1.0)), Vector3(0, 0.16 - 0.733, 0))
		if flip > 0.001:
			sits = sits.interpolate_with(_torso.transform.affine_inverse() * under, flip)
			sits.origin.y += 0.7 * sin(flip * PI)
		var beat := 0.05 * sin(clock * 3.2)
		var left := clampf(beat + lag.y * 5.0 + lag.x * 2.5, -0.6, 1.0) * (1.0 - flip)
		var right := clampf(beat + lag.y * 5.0 - lag.x * 2.5, -0.6, 1.0) * (1.0 - flip)
		for board in _boards:
			board.set_blend_shape_value(0, flip)
			board.set_blend_shape_value(1, left)
			board.set_blend_shape_value(2, right)
	if _eggs != null:
		_eggs.set_instance_shader_parameter("sway", Vector3(lag.x, lag.y * 0.4, lag.z) * 0.55 + Vector3(sin(clock * 2.1), 0, cos(clock * 1.7)) * 0.006)
	_topping.transform = sits


## 眼睛：平时盯着它要打的人，隔一会儿眨一下；晕了就两只反着转。
func _look_around(foe: Foe, turn: Basis, clock: float) -> void:
	if _mood == &"Dizzy":
		for i in _eyes.size():
			_eyes[i].scale.y = 1.0
			_eyes[i].rotation.z = clock * 6.5 * (1.0 if i == 0 else -1.0)
		return
	var shut := 0.12 if fposmod(clock, 3.7) < 0.10 and _mood != &"Rage" else 1.0
	for eye in _eyes:
		eye.scale.y = lerpf(eye.scale.y, shut, 0.5)
	var want := Vector2.ZERO
	var who: Node3D = foe.get("target")
	if _mood == &"Blank":
		want = Vector2(0.5 * sin(clock * 0.9), 0.35)
	elif is_instance_valid(who):
		var way := turn.inverse() * (who.global_position - foe.global_position).normalized()
		want = Vector2(clampf(way.x * 1.2, -1.0, 1.0), -0.15)
	_gaze = _gaze.lerp(want, 0.18)
	_tell(_gazers, "gaze", _gaze)


## 晕了：一圈小星星歪着绕头转，一颗高一颗低。
func _spin_stars(on: bool, clock: float) -> void:
	_stars.visible = on
	if not on:
		return
	_stars.transform = Transform3D(Basis(Vector3.RIGHT, 0.20) * Basis(Vector3.BACK, 0.14 * sin(clock * 2.0)), Vector3.UP * (1.52 if _topping.visible else 1.28))
	for i in _stars.get_child_count():
		var turn := clock * 4.2 + TAU * i / _stars.get_child_count()
		var star: Node3D = _stars.get_child(i)
		star.position = Vector3(cos(turn) * 0.70, 0.06 * sin(turn * 2.0 + i), sin(turn) * 0.58)
		star.rotation = Vector3(0, -turn + PI * 0.5 + 1.2 * sin(clock * 5.0 + i), clock * 3.0 + i)


## 狂暴：料的边缘烤焦，黄色的火从脚下裹着身子往上烧。影分身时火收起来，不露馅。
func _show_heat(real: Foe, foe: Foe) -> void:
	var burnt := move_toward(maxf(_burnt, 0.0), 1.0 if real.enraged else 0.0, 1.0 / 40.0)
	if burnt != _burnt:
		_burnt = burnt
		_tell(_toast, "rage", burnt)
	if _fire == null:
		return
	var want := 0.0
	if foe.enraged:
		want = 1.0
		if foe.state == Foe.State.OPENING:
			# 罩子里先憋着，越憋越旺。
			want = 0.25 + 0.30 * clampf(float(foe.state_ticks) / maxf(foe.warm, 1.0), 0.0, 1.0)
			if foe.warm - foe.state_ticks == 6:
				_fire.burst()
		elif foe.lying():
			want = 0.22
		elif foe.has_method("split") and foe.split():
			want = 0.0
	_fire.present(want, _lag * 3.2, DT)


func _show_dome(foe: Foe) -> void:
	# 自己跃上传送带，坐稳了餐罩才从上面扣下来。
	var hopping: bool = foe.riding and foe.counter.ride_hop(foe) < 1.0
	var on: bool = foe.state == Foe.State.ENTER or (foe.covered() and not hopping)
	if bare_entry and foe.state == Foe.State.ENTER and foe.state_ticks < LANDED:
		_dome.hide()
		_shut = 0
		return
	if on:
		_gone = 0
		_shut += 1
		_dome.show()
		var at := _off + Vector3.UP * maxf(shown[UP], 0.0)
		if ((foe.state != Foe.State.ENTER and (foe.enraged or foe.riding)) or bare_entry) and _shut < 12:
			# 半路罩下来的，从头顶落下。
			at.y += 3.2 * (1.0 - ease(_shut / 12.0, 0.4))
			if _shut == 11:
				flow.kick(-1.6)
				_knock = 0.7
				_spot = Vector3.ZERO
		for e: Dictionary in foe.battle.events:
			if e.kind == &"hit" and e.target == foe:
				_knock = 1.0
				_spot = _struck_skin(e.get("owner"))
		_knock = maxf(_knock - (1.0 / 26.0 if _spot != Vector3.ZERO else 1.0 / 14.0), 0.0)
		var ripple := 1.0 + 0.05 * _knock * sin(_knock * 22.0)
		_dome.transform = Transform3D(Basis.from_scale(Vector3(ripple, 2.0 - ripple, ripple)), at)
		_ring_dome(_dome, _knock, _spot)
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
		_dome.transform = Transform3D(Basis(Vector3.RIGHT, 0.7 * sin(t * PI)) * Basis.from_scale(Vector3.ONE * lerpf(1.0, 0.45, t)), home * t * t + Vector3.UP * (2.6 * sin(t * PI) + TABLE * t))
		_ring_dome(_dome, 0.25 * (1.0 - t))


static func _ring_dome(dome: Node3D, knock: float, spot := Vector3.ZERO) -> void:
	for word: String in ["ShellIn", "ShellOut"]:
		var shell := dome.find_child(word, true, false) as MeshInstance3D
		shell.set_instance_shader_parameter("knock", knock)
		shell.set_instance_shader_parameter("spot", spot)


## 打过来的那个人正对着罩面的哪一点。
func _struck_skin(by: Variant) -> Vector3:
	if not is_instance_valid(by) or not by is Node3D:
		return Vector3.ZERO
	var way: Vector3 = _dome.global_basis.orthonormalized().inverse() * (by.global_position - _dome.global_position)
	way.y = 0.0
	return way.normalized() * 0.95 + Vector3.UP * 1.15 if way.length() > 0.05 else Vector3.ZERO


## 飞出去的料：翻着跟头落到身后，坐着的时候一直在那，站起来时跳回头上。
func _show_loose(foe: Foe) -> void:
	if _bare_age < 0:
		return
	_bare_age += 1
	var side := foe.facing.cross(Vector3.UP)
	var rest := side * 1.6 - foe.facing * 0.8
	if foe.counter != null:
		rest = foe.counter.inside(foe.global_position + rest, 1.0) - foe.global_position
	var low := 0.03 - _low
	var t := clampf(_bare_age / 26.0, 0.0, 1.0)
	var at := rest * t + Vector3.UP * (2.4 * sin(t * PI) + lerpf(SEAT, low, t))
	var spin := Basis(side, -TAU * t)
	var since := _bare_age - 26
	# 落地颤几下。
	if since >= 0 and since < 32:
		# 弹两下，一下比一下矮。
		at.y += 0.55 * sin(PI * since / 19.0) if since < 19 else 0.20 * sin(PI * (since - 19) / 13.0)
	var bounce := 1.0 - 0.30 * exp(-since * 0.10) * cos(since * 0.55) if since >= 0 else 1.0
	if not foe.bare:
		if _bare_age < 10000:
			_bare_age = 10000
		var back := (_bare_age - 10000) / 14.0
		if back >= 1.0:
			_bare_age = -1
			_loose.hide()
			flow.kick(-2.0)
			return
		at = rest * (1.0 - back) + Vector3.UP * (1.4 * sin(back * PI) + lerpf(low, SEAT, back))
		spin = Basis(side, TAU * back)
		bounce = 1.0
	_loose.show()
	var squash := Transform3D(Basis.from_scale(Vector3(1.0 / sqrt(bounce), bounce, 1.0 / sqrt(bounce))), Vector3.UP * _low * (1.0 - bounce))
	_loose.transform = Transform3D(spin * Basis(-foe.facing.cross(Vector3.UP), Vector3.UP, foe.facing), at) * squash


# --- 姿势 ---------------------------------------------------------------

## 每一招的跳和三条曲线，第一次用到时算好。
func _curve(foe: Foe) -> Array:
	var def: ActionDef = foe.run.def
	if not _curves.has(def):
		var hops := Hops.read(def)
		_curves[def] = [hops, Hops.curves(hops)]
	return _curves[def]


func _wanted(foe: Foe, clock: float, gait: float, hops: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array(REST)
	_over = 0.0
	if _fake:
		_shade(out, foe.boss, foe, clock)
		return out
	var t := foe.state_ticks
	match foe.state:
		Foe.State.ENTER:
			# 连着餐罩从传送带上高高跃下来。
			var on := clampf(t / 28.0, 0.0, 1.0)
			_come_from(foe, on)
			out[UP] = TABLE * (1.0 - on) + (LEAP + 0.5) * sin(on * PI)
			out[TALL] = 1.0 + 0.14 * sin(on * PI)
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
		if on < 1.0:
			# 高高跃上去：先蹿高、拉长，空中翻一个跟头，落在带子上压扁一下。
			out[UP] = TABLE * on + LEAP * sin(on * PI)
			out[TALL] = 1.0 + 0.16 * sin(on * PI)
			out[RAISE] = sin(on * PI)
			_over = TAU * smoothstep(0.12, 0.88, on)
		else:
			out[UP] = TABLE
	elif foe.leaping() < 1.0:
		# 晕乎乎地跃下来，手脚乱挥。
		var off: float = foe.leaping()
		out[UP] = TABLE * (1.0 - off) + LEAP * 0.85 * sin(off * PI)
		out[TALL] = 1.0 + 0.14 * sin(off * PI)
		out[RAISE] = 0.5 + 0.5 * sin(clock * 30.0)
		_over = TAU * smoothstep(0.10, 0.95, off)
		out[SWAY] = 0.0
		out[TILT] = 0.0
	return out


## 上场那一下从传送带上哪里来：排在带上的那一碟原来在哪，就从哪里跃下。
func _come_from(foe: Foe, on: float) -> void:
	if not _from.is_finite():
		_from = stands.get(foe.def.id, Vector3.INF)
		if not _from.is_finite():
			_from = foe.counter.belt_at(foe.counter.belt_near(foe.global_position)) if foe.counter != null else foe.global_position
	_off = (_from - foe.global_position) * Vector3(1, 0, 1) * (1.0 - on)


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
	_set_mood(&"Calm")
	_torso.transform = Transform3D(Basis.from_scale(Vector3(1, 1.0 + 0.02 * sin(clock * 3.0), 1)), Vector3.UP * SEAT)
	_stars.hide()


## 开场合照：神情、身子和两只手都由演出给。hands 依次是右手、左手。
func posing(word: StringName, tall: float, lean: Vector3, hands: Array) -> void:
	_set_mood(word)
	_stars.hide()
	_torso.transform = Transform3D(Basis.from_euler(lean) * Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))), Vector3.UP * SEAT)
	for i in _hands.size():
		_hands[i].position = hands[i]


## 被打飞：两手乱挥，晕着眼，头上冒星星。料已经掉了的就只剩那点碎料。
func tossed(clock: float, bare: bool, tall: float) -> void:
	_set_mood(&"Blank" if bare else &"Dizzy")
	_topping.visible = not bare
	_scraps.visible = bare
	_torso.transform = Transform3D(Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))), Vector3.UP * SEAT)
	for i in _hands.size():
		var side := i * 2.0 - 1.0
		_hands[i].position = Vector3(side * (0.80 + 0.10 * sin(clock * 21.0 + i)), 0.85 + 0.42 * sin(clock * 27.0 + i * 2.0), 0.24)
	if not bare:
		for i in _eyes.size():
			_eyes[i].rotation.z = clock * 9.0 * (1.0 if i == 0 else -1.0)
	_spin_stars(true, clock * 1.8)


## 打飞收场以后，给下一场用。
func settle() -> void:
	_topping.show()
	_scraps.hide()
	_stars.hide()
	for i in _hands.size():
		_hands[i].position = Vector3((i * 2.0 - 1.0) * 0.84, 0.36, 0.24)
	_set_mood(&"Calm")
