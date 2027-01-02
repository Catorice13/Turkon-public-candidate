extends Node3D
## “彼岸双生”：全员倒下到站起来的那一段演出。规则停着，步数直接读 battle.rising，所以和判定是同一份时间。
##   0–24 熄灭    颜色从他身上一圈圈褪走，脚下漫开一面静水，声音沉进水里
##  24–66 彼岸    倒影是站着的、有颜色的，低头看他，蹲下来用指尖碰水面
##  66–102 交换   两个人脚对脚，绕画面左右方向的那条水面线翻过去，像一扇横轴的门翻了半圈：
##                倒下的朝镜头外栽进水里，倒影从他身后的水下收着腿翻上来再展开，粉蓝光带跟着立起来
## 102–138 盛开   双色大花，他浮起一点、衣摆扬开，颜色从花心一圈圈还回来
## 138–150 轮转   落地，顿一下；第 150 步规则让他站起来，粉浪先走，蓝浪随后
## 没有镜面的房间，水镜由这里自己铺，倒影用自己的镜像镜头，所以哪间房都一样。
## 角色画面只通过 role.gd 碰，新角色要给什么写在那里。花、光带、光晕、水镜跟着角色的身高走。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const Models = preload("../models.gd")
const Strokes = preload("../strokes.gd")
const Pond = preload("../pond.gd")
const Tide = preload("tide.gd")
const Bits = preload("bits.gd")
const Petals = preload("petals.gd")
const Role = preload("role.gd")
const Stance = preload("stance.gd")
const Reflection = preload("reflection.gd")
const Muffle = preload("muffle.gd")
const FLOWER = preload("flower.gdshader")
const HELIX = preload("helix.gdshader")
const STILL = preload("still_water.gdshader")
const HALO = preload("halo.gdshader")
const PANE = preload("pane.gdshader")

## 整段多长，和 twin_bloom.tres 的 revive_ticks 是同一个数。等别人等得更久时，从后往前对齐。
const SPAN := 150
const TOUCH := 62
const TURN := Vector2(67, 103)
## 翻到一半，两个人都贴着水面：一个扎进去，一个破水出来。
const CROSS := 85
## 倒影和本人在这一步换成同一个人。
const SWAP := 105
const BLOOM := 102
const LAND := 139
## 站起来以后还有几步收尾：花散开、水收走、镜头回去。
const OVER := 212
const POOL := 3.5
const SIZE := 2.05

class Soul:
	var fighter: Fighter
	var at := Vector3.ZERO
	## 规则里他站在哪，台桌上的房间里和 at 差一个高度。
	var stood := Vector3.ZERO
	## 本人和水里的那一个。
	var man: Role
	var twin: Role
	## 脸朝镜头站着的那个坐标系。
	var frame := Transform3D.IDENTITY
	var pose := Stance.Pose.new()
	var fell := Stance.Pose.new()
	## 倒下时脸朝哪，翻的时候往哪边侧身（画面的右是 1），要转多少才侧过去。
	var facing := Vector3.FORWARD
	var side := 1.0
	var spin := 0.0
	## 花和水镜放大几倍。
	var size := 1.0
	## 指尖碰在水面的哪里，按 frame 算。
	var finger := Vector3(0.11, 0.0, -0.52)
	var set_of: Props


## 一个人用的一套道具。
class Props:
	var pool: MeshInstance3D
	var flower: MeshInstance3D
	var halo: MeshInstance3D
	## 翻转时掀起来的半面镜子。
	var pane: MeshInstance3D
	var ribbons: Array[MeshInstance3D] = []
	var lamp := OmniLight3D.new()

	func parts() -> Array:
		return [pool, flower, halo, pane, lamp] + ribbons


## 各人的画面，由 room.gd 给，下标是几号位。
var actors: Array = []
var tide: Tide
## 有声音要放时调用：(名字, 位置)。
var heard := Callable()
var muffle := Muffle.new()
var reflection := Reflection.new()
## 演到第几步。-1 是没在演。
var clock := -1
var souls: Array[Soul] = []
## 慢慢往上飘的碎瓣。
var drift := Bits.new(260, Tide.DYES, 0.35)

var _stock: Array[Props] = []
## 几号位 → [本人的画面, 本人, 倒影]，后两个是 Role。拿到双生花时就备好。
var _twins := {}
var _framed := false
var _count := 0


func _init() -> void:
	name = "Rebirth"
	add_child(reflection)
	add_child(drift)
	drift.layers = 1 | Reflection.KEPT | Reflection.ECHO
	_stock.append(_make())


func _exit_tree() -> void:
	muffle.release()


## 站起来时会放浪、又给足了时间的那种复活，才演这一段。
static func staged(fighter: Fighter) -> bool:
	var rule := fighter.revive_rule()
	return rule != null and rule.revive_ticks >= SPAN and rule.effect == &"waves" and rule.on == &"revived"


## 正在演的是不是有他。
func holds(fighter: Fighter) -> bool:
	return souls.any(func(soul: Soul) -> bool: return soul.fighter == fighter)


func _make() -> Props:
	var out := Props.new()
	out.pool = _part(_sheet(), STILL, 1, AABB(Vector3(-0.5, -0.1, -0.5), Vector3(1, 0.2, 1)))
	# 水镜在镜面上，只给主镜头看，免得自己照自己。
	out.pool.layers = Pond.Mirror.REAL
	out.pool.material_override.set_shader_parameter("across", Vector2(PartyFrame.right().x, PartyFrame.right().z))
	out.pool.material_override.set_shader_parameter("left_dye", Tide.PINK)
	out.pool.material_override.set_shader_parameter("right_dye", Tide.BLUE)
	out.flower = _part(Petals.blossom(), FLOWER, 4, AABB(Vector3(-6.5, -1, -6.5), Vector3(13, 7, 13)))
	out.flower.material_override.set_shader_parameter("left_dye", Tide.PINK)
	out.flower.material_override.set_shader_parameter("right_dye", Tide.BLUE)
	out.flower.material_override.set_shader_parameter("size", SIZE)
	var glow := QuadMesh.new()
	glow.size = Vector2.ONE
	out.halo = _part(glow, HALO, 3, AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8)))
	for i in 2:
		var ribbon := _part(Strokes.curtain_mesh(), HELIX, 5, AABB(Vector3(-2, -2, -2), Vector3(4, 6, 4)))
		ribbon.material_override.set_shader_parameter("dye", Tide.DYES[i])
		ribbon.material_override.set_shader_parameter("phase", PI * i)
		out.ribbons.append(ribbon)
	out.pane = _part(_sheet(), PANE, 5, AABB(Vector3(-0.5, -0.1, -0.5), Vector3(1, 0.2, 1)))
	_tell(out.pane, {"left_dye": Tide.PINK, "right_dye": Tide.BLUE})
	for node: MeshInstance3D in [out.flower, out.halo] + out.ribbons:
		node.layers = 1 | Reflection.KEPT | Reflection.ECHO
	# 镜子自己不照进水里，免得盖住沉下去的人。
	out.pane.layers = Pond.Mirror.REAL | Reflection.KEPT
	out.lamp.light_color = Color("ffe3d2")
	out.lamp.omni_range = 6.0
	out.lamp.omni_attenuation = 1.3
	out.lamp.shadow_enabled = false
	out.lamp.hide()
	add_child(out.lamp)
	return out


static func _sheet() -> PlaneMesh:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	return sheet


func _part(mesh: Mesh, shader: Shader, order: int, box: AABB) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.render_priority = order
	var node := Models.part(mesh, paint)
	node.custom_aabb = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)
	return node


static func _tell(node: MeshInstance3D, values: Dictionary) -> void:
	for key: String in values:
		node.material_override.set_shader_parameter(key, values[key])


# --- 备好倒影 -----------------------------------------------------------

## 谁拿着双生花，就先给他造好水里的那一个。换角色、换衣服以后重造。
func _ready_twin(fighter: Fighter) -> void:
	var actor: Node3D = actors[fighter.slot] if fighter.slot < actors.size() else null
	var kept: Array = _twins.get(fighter.slot, [])
	if not kept.is_empty() and is_instance_valid(kept[0]) and kept[0] == actor:
		return
	if actor == null or not staged(fighter):
		return
	if not kept.is_empty() and is_instance_valid(kept[2].view):
		kept[2].view.queue_free()
	var stood := _standing(fighter.global_position, fighter.facing)
	var man := Role.new(actor, stood)
	var twin: Role = man.twin(self, stood)
	twin.view.name = "TwinOf%d" % fighter.slot
	_twins[fighter.slot] = [actor, man, twin]


# --- 开始、收场 ---------------------------------------------------------

func _begin(battle: Battle, fighters: Array, low: Callable) -> void:
	cut()
	for fighter: Fighter in fighters:
		if not staged(fighter):
			continue
		_ready_twin(fighter)
		var soul := Soul.new()
		soul.fighter = fighter
		soul.at = low.call(fighter.global_position)
		soul.stood = fighter.global_position
		soul.frame = _standing(soul.at, -PartyFrame.ahead())
		soul.facing = fighter.facing
		# 他往离得近的那一边侧身，倒影侧另一边：翻到一半两个人都侧躺在水面上，水上水下看是同一个样子，换层不跳。
		soul.side = 1.0 if fighter.facing.dot(PartyFrame.right()) >= 0.0 else -1.0
		soul.spin = fighter.facing.signed_angle_to(PartyFrame.right() * soul.side, Vector3.UP)
		soul.set_of = _stock.pop_back() if not _stock.is_empty() else _make()
		souls.append(soul)
		if _twins.has(fighter.slot):
			soul.man = _twins[fighter.slot][1]
			soul.twin = _twins[fighter.slot][2]
			soul.size = soul.man.scale()
			soul.man.show_on(Pond.Mirror.REAL)
			soul.man.guide(_guide.bind(soul))
			soul.twin.show_on(Reflection.ECHO)
			soul.twin.settle()
			soul.finger = Stance.finger(soul.man.performer.build) if soul.man.performer != null else Vector3(0, 0, -0.36 * soul.size)
	if souls.is_empty():
		return
	clock = SPAN - battle.rise_span
	for soul in souls:
		var bed := Pond.sow(soul.at, 34.0, Tide.DYES, battle.ticks + soul.fighter.slot * 97, 1.0 / souls.size())
		tide.beds[soul.fighter] = bed
		var props := soul.set_of
		props.pool.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * POOL * 2.2 * soul.size), soul.at + Vector3.UP * 0.018)
		props.flower.global_transform = Transform3D(_upright().scaled(Vector3.ONE * soul.size), soul.at)
		props.lamp.omni_range = 6.0 * soul.size
		_lean(soul, 0.0)
		var glass := Pond.looking_glass()
		_tell(props.pool, {"room": glass.get_texture() if glass != null else null, "roomy": 1.0 if glass != null else 0.0, "echo": reflection.echo.get_texture(), "mirror_zoom": Pond.Mirror.ZOOM, "touched": -1.0, "half_size": POOL * 1.1 * soul.size})


## 半路停下也好、演完也好，都从这里复原：身体、图层、镜头、声音、颜色。
func cut() -> void:
	for soul in souls:
		_release(soul)
		for node: Node3D in soul.set_of.parts():
			node.hide()
		_stock.append(soul.set_of)
	souls.clear()
	clock = -1
	reflection.stop()
	muffle.release()
	tide.beds.clear()


func _release(soul: Soul) -> void:
	if soul.man != null:
		soul.man.let_go()
	if soul.twin != null:
		soul.twin.let_go()
		if is_instance_valid(soul.twin.view):
			soul.twin.view.hide()


func rest() -> void:
	cut()
	drift.rest()
	for props in _stock:
		for node: Node3D in props.parts():
			node.hide()


## 预热用：一朵开着的花、两条光带、一片静水都露一面。
func show_off(at: Vector3) -> void:
	var props := _stock[0]
	props.pool.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), at + Vector3.UP * 0.02)
	_tell(props.pool, {"spread": 0.9, "half_size": 1.0, "touched": 0.3, "taut": 0.5, "echo": reflection.echo.get_texture()})
	props.flower.global_position = at
	_tell(props.flower, {"open": 0.8, "gone": Vector2(0.1, 0.0)})
	props.halo.global_position = at + Vector3.UP * 0.4
	props.pane.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.5), at + Vector3.UP * 0.05)
	_tell(props.pane, {"turned": 0.5, "show": 0.5, "crack": 0.5})
	for ribbon in props.ribbons:
		ribbon.global_position = at
	for node: Node3D in props.parts():
		node.show()
	props.lamp.light_energy = 0.1
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		reflection.show_off(camera)
	drift.ring(at + Vector3.UP * 0.5, 0.4, 4, 0.1, 0.2, 0.12, 9.0)
	drift.present(1.0 / 60.0)


# --- 每步 ---------------------------------------------------------------

func present(battle: Battle, delta: float, low: Callable) -> void:
	for fighter in battle.fighters:
		if staged(fighter) or _twins.has(fighter.slot):
			_ready_twin(fighter)
	var stood := false
	for e: Dictionary in battle.events:
		match e.kind:
			&"second_wind":
				_begin(battle, e.fighters, low)
			&"revived":
				stood = true
			&"restarted":
				cut()
	drift.present(delta)
	if souls.is_empty():
		return
	# 演到一半换了角色或武器，旧的那个人已经不在了。
	if souls.any(func(soul: Soul) -> bool: return soul.man != null and (not is_instance_valid(soul.man.view) or actors[soul.fighter.slot] != soul.man.view)):
		cut()
		return
	if battle.held:
		clock = SPAN - battle.rising
	elif stood:
		clock = SPAN
	elif clock >= SPAN:
		clock += 1
	elif battle.rising < 0:
		# 还没演完就有人被扶起来，或者重开了。
		cut()
		return
	if clock >= OVER:
		cut()
		return
	_play(delta)
	develop(get_viewport().get_camera_3d())


func _play(delta: float) -> void:
	var t := float(clock)
	_cues()
	for soul in souls:
		_move(soul, t, delta)
		_dress(soul, t)
		Pond.hush(soul.at, 8.0, smoothstep(2.0, 20.0, t) * (1.0 - smoothstep(98.0, 110.0, t)))
	muffle.press(smoothstep(0.0, 18.0, t) * (1.0 - smoothstep(104.0, 146.0, t)))


## 到了点的那几下：声音、涟漪、碎瓣。
func _cues() -> void:
	for soul in souls:
		var at := soul.at
		match clock:
			2:
				_say(&"rise_drop", at)
				Pond.splash(at, 0.30)
			26:
				_say(&"rise_under", at)
			TOUCH:
				_say(&"rise_touch", at)
				Pond.splash(_finger(soul), 0.45)
			CROSS:
				# 他在近处扎进去，倒影在远处破水出来。
				Pond.splash(at - PartyFrame.ahead() * 0.55 * soul.size, 0.6)
				Pond.splash(at + PartyFrame.ahead() * 0.45 * soul.size, 0.4)
			BLOOM:
				_say(&"rise_bloom", at)
				Pond.splash(at, 1.2)
				for side in 2:
					var way := PartyFrame.right() * (1.0 if side == 1 else -1.0)
					for i in 22:
						_count += 1
						var out := way.rotated(Vector3.UP, (tide.bits.odd(_count) - 0.5) * PI)
						tide.bits.throw(at + out * 0.5 + Vector3.UP * 0.4, out * (1.2 + 2.6 * tide.bits.odd(_count + 3)) + Vector3.UP * (2.4 + 2.6 * tide.bits.odd(_count + 5)), 0.13 + 0.17 * tide.bits.odd(_count + 7), 1.5 + 0.6 * tide.bits.odd(_count + 9), side, at.y)
			LAND:
				_say(&"rise_land", at)
				Pond.splash(at, 0.55)
		if clock == int(TURN.x):
			_say(&"rise_turn", at)
		# 光带旁边一路有碎瓣往上飘，越到后面越密。
		if clock > 68 and clock < 128 and clock % (2 if clock > 84 else 3) == 0:
			_count += 1
			var side := _count % 2
			var turn := t_turn(clock) + PI * side
			var out := Vector3(cos(turn), 0, sin(turn))
			# 和光带一起立起来：先从远处的水面卷过来，再绕着他往上盘。
			var way := Basis(PartyFrame.right(), _swing(clock))
			var spot := way * (out * (0.7 + 0.7 * drift.odd(_count)) + Vector3.UP * (0.1 + 0.7 * drift.odd(_count + 2))) * soul.size
			var push := way * (out.cross(Vector3.UP) * -0.8 + out * 0.15 + Vector3.UP * (0.85 + 0.6 * drift.odd(_count + 4)))
			spot.y = maxf(spot.y, 0.05)
			push.y = maxf(push.y, 0.45)
			drift.throw(at + spot, push, 0.07 + 0.11 * drift.odd(_count + 6), 1.5 + 0.8 * drift.odd(_count + 8), side, at.y)


static func t_turn(step: int) -> float:
	return step * 0.19


func _say(key: StringName, at: Vector3) -> void:
	if heard.is_valid():
		heard.call(key, at)


## 指尖碰到水面的那一点。
static func _finger(soul: Soul) -> Vector3:
	return soul.frame * soul.finger


# --- 两个人 -------------------------------------------------------------

## 翻过去几成，0 是原样，1 是已经换过来。
static func _turned(t: float) -> float:
	return smoothstep(TURN.x, TURN.y, t)


## 画面的右、上、朝镜头外，三根轴。
static func _upright() -> Basis:
	return Basis(PartyFrame.right(), Vector3.UP, -PartyFrame.ahead())


## 站在 at、脸朝 ahead。
static func _standing(at: Vector3, ahead: Vector3) -> Transform3D:
	return Transform3D(Basis(ahead.cross(Vector3.UP), Vector3.UP, -ahead), at)


## 光带、碎瓣、光晕那根轴倒下去多少：先朝远处躺在水面上，跟着翻上来的人一起立直。
static func _swing(t: float) -> float:
	return -PI * 0.5 * 0.85 * (1.0 - smoothstep(0.25, 1.0, _turned(t)))


func _move(soul: Soul, t: float, delta: float) -> void:
	if soul.man == null or not is_instance_valid(soul.man.view):
		return
	var turned := _turned(t)
	# 绕脚下那条画面左右方向的水平线转。倒影里和水面上差一个上下，所以转过九十度以后换一层看，角度再走回来。
	var tip := (turned if turned < 0.5 else 1.0 - turned) * PI
	var hinge := PartyFrame.right()
	var fall := _about(soul.at, hinge, tip) * _about(soul.at, Vector3.UP, soul.spin * smoothstep(60.0, float(CROSS - 1), t))
	var rise := _about(soul.at, hinge, -tip) * _about(soul.at, Vector3.UP, -soul.side * PI * 0.5 * smoothstep(0.0, 0.92, 1.0 - absf(turned * 2.0 - 1.0)))
	var sway := sin(t * 0.07) * 0.02 * smoothstep(108.0, 118.0, t) * (1.0 - smoothstep(126.0, 134.0, t))
	var breeze := Vector3.UP * 0.42 * smoothstep(BLOOM - 4.0, BLOOM + 12.0, t) * (1.0 - smoothstep(126.0, 142.0, t))
	if t < SWAP:
		# 倒影刚破水那两步，半个身子还在水里：水上一半、水下一半都露出来，合起来才是整个人。
		var flat := tip > PI * 0.5 - 0.3
		var above := Pond.Mirror.REAL | Reflection.KEPT
		soul.twin.show_on(Reflection.ECHO if turned < 0.5 else (above | Reflection.ECHO if flat else above))
		soul.man.show_on(Reflection.ECHO if turned >= 0.5 else Pond.Mirror.REAL)
		soul.twin.view.show()
		if soul.twin.performer != null:
			var upper := Stance.Pose.new()
			Stance.shape(upper, soul.twin.performer.build, Stance.RISER, t, soul.frame, sway)
			Stance.carry(upper, rise)
			soul.twin.flutter(breeze)
			soul.twin.wear(upper, delta)
		else:
			soul.twin.stand_at(rise * soul.frame * Stance.whole(Stance.RISER, t, soul.size, sway))
		# 倒下的人：先让他自己塌下去，翻的时候松开手脚。
		if t >= 58.0:
			if soul.man.performer != null:
				var limp := Stance.Pose.new()
				Stance.shape(limp, soul.man.performer.build, Stance.FALLEN, t - 58.0, _standing(soul.at, soul.facing))
				Stance.copy(soul.fell, soul.pose)
				Stance.blend(soul.pose, limp, smoothstep(58.0, 76.0, t))
				Stance.carry(soul.pose, fall)
			else:
				soul.man.carry(fall)
		if t >= 78.0:
			soul.man.put_away(true)
	elif t < 168.0:
		# 这一下花开得最亮，水面上的人就是他自己了。
		if t == SWAP or soul.twin.view.visible:
			soul.twin.view.hide()
			# 站上来的人有颜色，也照得出倒影，直到演完才换回原来的层。
			soul.man.show_on(Reflection.KEPT | Reflection.ECHO, true)
			soul.man.settle()
		soul.man.flutter(breeze)
		if soul.man.performer != null:
			Stance.shape(soul.pose, soul.man.performer.build, Stance.RISER, t, soul.frame, sway)
			if t == SWAP:
				soul.man.wear(soul.pose, 0.0)
			if t == SPAN:
				soul.man.performer.stand(soul.frame.basis * Vector3.FORWARD)
		else:
			_carry_back(soul, t, sway)
		if t == SPAN:
			soul.man.put_away(false)


## 没有人形骨架的：整个模型站上来，落稳以后十来步里还给它自己。
func _carry_back(soul: Soul, t: float, sway: float) -> void:
	var here := soul.fighter.global_position
	var by := Transform3D(soul.frame.basis, here + soul.at - soul.stood) * Stance.whole(Stance.RISER, t, soul.size, sway) * _standing(here, soul.facing).affine_inverse()
	var k := smoothstep(SPAN, SPAN + 12.0, t + 1.0)
	var turn := by.basis.orthonormalized().slerp(Basis.IDENTITY, k)
	soul.man.carry(Transform3D(turn, here + (by * here - here) * (1.0 - k) - turn * here))


static func _about(at: Vector3, axis: Vector3, angle: float) -> Transform3D:
	var turn := Basis(axis.normalized(), angle)
	return Transform3D(turn, at - turn * at)


## 本人每步算好姿势以后来问一次：照演出的摆，还是还给他自己。
func _guide(pose: Stance.Pose, soul: Soul) -> void:
	var t := float(clock)
	if clock < 0:
		return
	if t < 58.0:
		Stance.copy(pose, soul.fell)
	elif t <= SPAN:
		Stance.copy(soul.pose, pose)
	else:
		# 落稳以后十来步里慢慢还给他自己，按键马上就管用。
		var k := smoothstep(SPAN, SPAN + 12.0, t + 1.0)
		if k < 1.0:
			var mine := Stance.Pose.new()
			Stance.copy(soul.pose, mine)
			# 人已经可以走了，演出的那份跟着他走。
			Stance.carry(mine, Transform3D(Basis.IDENTITY, soul.fighter.global_position - soul.stood))
			Stance.blend(mine, pose, k)
			Stance.copy(mine, pose)


# --- 花、水、光 ---------------------------------------------------------

func _dress(soul: Soul, t: float) -> void:
	var props := soul.set_of
	var turned := _turned(t)
	var spread := POOL * soul.size * (1.0 - pow(1.0 - clampf((t - 3.0) / 26.0, 0.0, 1.0), 2.4))
	var fade := 1.0 - smoothstep(156.0, 196.0, t)
	var flash := exp(-absf(t - BLOOM - 3.0) * (0.5 if t < BLOOM + 3.0 else 0.10)) if t > BLOOM - 8.0 else 0.0
	var echo := smoothstep(14.0, 34.0, t) * (1.0 - smoothstep(92.0, 103.0, t)) + smoothstep(SWAP, SWAP + 6.0, t)
	props.pool.visible = spread > 0.05 and fade > 0.0
	_tell(props.pool, {"spread": spread, "fade": fade, "clock": t / 60.0, "echo_show": echo, "lit": 1.0 - smoothstep(66.0, 84.0, t), "touch": Vector2(_finger(soul).x - soul.at.x, _finger(soul).z - soul.at.z),
		"touched": (t - TOUCH) / 60.0 if t >= TOUCH else -1.0, "taut": smoothstep(64.0, 100.0, t) * (1.0 - smoothstep(BLOOM, BLOOM + 14.0, t)), "flip": turned, "glow": flash + 0.35 * smoothstep(BLOOM, BLOOM + 10.0, t) * (1.0 - smoothstep(150.0, 176.0, t))})
	# 粉的那半跟着粉浪散，蓝的那半等蓝浪。
	var gone := Vector2(clampf((t - 151.0) / 24.0, 0.0, 1.0), clampf((t - 171.0) / 24.0, 0.0, 1.0))
	props.flower.visible = t >= BLOOM - 7.0 and gone.y < 1.0
	_tell(props.flower, {"open": clampf((t - BLOOM + 7.0) / 34.0, 0.0, 1.0), "gone": gone, "clock": t / 60.0, "flash": flash})
	props.halo.visible = t > 70.0 and t < 176.0
	_lean(soul, t)
	props.pane.visible = t > TURN.x and t < BLOOM + 2.0
	_tell(props.pane, {"turned": turned, "show": smoothstep(TURN.x, TURN.x + 9.0, t) * (1.0 - smoothstep(BLOOM - 3.0, BLOOM + 2.0, t)), "crack": 1.2 * smoothstep(78.0, 100.0, t)})
	_tell(props.halo, {"strength": 0.30 * smoothstep(90.0, 106.0, t) * (1.0 - smoothstep(140.0, 176.0, t)) + 0.9 * flash, "clock": t / 60.0})
	props.lamp.visible = props.halo.visible
	props.lamp.light_energy = 1.1 * smoothstep(74.0, 100.0, t) * (1.0 - smoothstep(140.0, 172.0, t)) + 3.2 * flash
	var head := smoothstep(66.0, 112.0, t)
	var tail := smoothstep(90.0, 134.0, t)
	for ribbon in props.ribbons:
		ribbon.visible = head > 0.0 and tail < 0.97
		_tell(ribbon, {"head": head, "tail": tail * 0.98, "clock": t / 60.0})


## 光带、光晕、灯和那半面镜子跟着翻上来的人一起立起来。
func _lean(soul: Soul, t: float) -> void:
	var props := soul.set_of
	var way := Basis(PartyFrame.right(), _swing(t))
	for ribbon in props.ribbons:
		ribbon.global_transform = Transform3D((way * _upright()).scaled(Vector3.ONE * soul.size), soul.at)
	var up := (way * Vector3.UP * soul.size).max(Vector3(-INF, 0.25, -INF))
	props.halo.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 4.4 * soul.size), soul.at + up * 0.42)
	# 翻的时候灯在镜头这一侧，照得到他的脸；站直了才回到身上。
	props.lamp.global_position = soul.at + up * 0.7 - PartyFrame.ahead() * 1.1 * soul.size * (1.0 - smoothstep(96.0, 108.0, t))
	props.pane.global_transform = Transform3D((Basis(PartyFrame.right(), _turned(t) * PI) * _upright()).scaled(Vector3.ONE * 2.4 * soul.size), soul.at + Vector3.UP * 0.03)


# --- 镜头和颜色 ---------------------------------------------------------

## 房间摆好镜头以后、镜头走这一步以前调用：推近、框住每个人，演完平顺地还回去。
func direct(camera: PartyCamera) -> void:
	if souls.is_empty():
		if _framed:
			_framed = false
			camera.shot_mix = 0.0
		return
	var t := float(clock)
	var middle := Vector3.ZERO
	var tall := 1.0
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for soul in souls:
		middle += soul.at / souls.size()
		tall = maxf(tall, soul.size)
		var q := Vector2(soul.at.dot(PartyFrame.right()), soul.at.dot(PartyFrame.ahead()))
		low = low.min(q)
		high = high.max(q)
	var open := smoothstep(84.0, 116.0, t)
	# 先慢慢推近，看得见水里的人；花开时退一点，整朵花都在画面里。
	var close := lerpf(5.0, 3.7, smoothstep(14.0, 70.0, t))
	close = lerpf(close, 5.5, open) * tall
	var apart := high - low
	close = maxf(close, maxf(apart.x / PartyFrame.ASPECT + 3.9, apart.y * sin(camera.pitch()) + 4.2))
	camera.shot_at = middle + Vector3.UP * lerpf(-0.36, 0.52, open) * tall
	camera.shot_size = close
	camera.shot_mix = smoothstep(8.0, 44.0, t) * (1.0 - smoothstep(143.0, 190.0, t))
	_framed = true


## 镜头走完这一步以后调用：镜像、褪色都要跟上这一步的镜头。
func develop(camera: Camera3D) -> void:
	if camera == null:
		return
	var t := float(clock)
	var spots := PackedVector4Array()
	var grey := 24.0 * pow(clampf((t - 1.0) / 30.0, 0.0, 1.0), 1.7)
	var back := 26.0 * pow(clampf((t - BLOOM - 2.0) / 36.0, 0.0, 1.0), 1.6)
	if t < BLOOM + 39.0:
		for soul in souls:
			spots.append(Vector4(soul.at.x, soul.at.z, grey, back))
	var echo := smoothstep(14.0, 34.0, t) * (1.0 - smoothstep(0.45, 0.5, _turned(t)))
	var wide := 0.0
	for soul in souls:
		wide = maxf(wide, soul.size)
	reflection.follow(camera, souls[0].at.y, spots, POOL * wide, maxf(echo, smoothstep(SWAP, SWAP + 6.0, t)))
