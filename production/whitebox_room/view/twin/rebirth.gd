extends Node3D
## “彼岸双生”：全员倒下到站起来的那一段演出。规则停着，步数直接读 battle.rising，所以和判定是同一份时间。
##   0–24 熄灭    颜色从他身上一圈圈褪走，脚下漫开一面静水，声音沉进水里
##  24–66 彼岸    倒影是站着的、有颜色的，低头看他，蹲下来用指尖碰水面
##  66–102 交换   两个人脚对脚绕着水面翻过去：倒下的沉，站着的升，粉蓝光带盘上来
## 102–138 盛开   双色大花，他浮起一点、衣摆扬开，颜色从花心一圈圈还回来
## 138–150 轮转   落地，顿一下；第 150 步规则让他站起来，粉浪先走，蓝浪随后
## 没有镜面的房间，水镜由这里自己铺，倒影用自己的镜像镜头，所以哪间房都一样。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const ActorView = preload("../actor_view.gd")
const Models = preload("../models.gd")
const Strokes = preload("../strokes.gd")
const Pond = preload("../pond.gd")
const Tide = preload("tide.gd")
const Bits = preload("bits.gd")
const Petals = preload("petals.gd")
const Stance = preload("stance.gd")
const Reflection = preload("reflection.gd")
const Muffle = preload("muffle.gd")
const FLOWER = preload("flower.gdshader")
const HELIX = preload("helix.gdshader")
const STILL = preload("still_water.gdshader")
const HALO = preload("halo.gdshader")

## 整段多长，和 twin_bloom.tres 的 revive_ticks 是同一个数。等别人等得更久时，从后往前对齐。
const SPAN := 150
const TOUCH := 62
const TURN := Vector2(67, 103)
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
	var actor: ActorView
	var twin: ActorView
	## 脸朝镜头站着的那个坐标系。
	var frame := Transform3D.IDENTITY
	var pose := Stance.Pose.new()
	var fell := Stance.Pose.new()
	## 本人身上原来各在哪一层：[节点, 层]。
	var layers: Array[Array] = []
	var set_of: Props


## 一个人用的一套道具。
class Props:
	var pool: MeshInstance3D
	var flower: MeshInstance3D
	var halo: MeshInstance3D
	var ribbons: Array[MeshInstance3D] = []
	var lamp := OmniLight3D.new()

	func parts() -> Array:
		return [pool, flower, halo, lamp] + ribbons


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
## 几号位 → [本人的画面, 倒影的画面]。拿到双生花时就备好。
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
	out.flower = _part(Petals.blossom(), FLOWER, 4, AABB(Vector3(-4.5, -1, -4.5), Vector3(9, 5, 9)))
	out.flower.material_override.set_shader_parameter("left_dye", Tide.PINK)
	out.flower.material_override.set_shader_parameter("right_dye", Tide.BLUE)
	out.flower.material_override.set_shader_parameter("size", SIZE)
	var glow := QuadMesh.new()
	glow.size = Vector2.ONE
	out.halo = _part(glow, HALO, 3, AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8)))
	for i in 2:
		var ribbon := _part(Strokes.curtain_mesh(), HELIX, 5, AABB(Vector3(-2, -0.5, -2), Vector3(4, 4.5, 4)))
		ribbon.material_override.set_shader_parameter("dye", Tide.DYES[i])
		ribbon.material_override.set_shader_parameter("phase", PI * i)
		out.ribbons.append(ribbon)
	for node: MeshInstance3D in [out.flower, out.halo] + out.ribbons:
		node.layers = 1 | Reflection.KEPT | Reflection.ECHO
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
	var actor: ActorView = actors[fighter.slot] if fighter.slot < actors.size() else null
	var kept: Array = _twins.get(fighter.slot, [])
	if not kept.is_empty() and kept[0] == actor:
		return
	if actor == null or not staged(fighter):
		return
	if not kept.is_empty() and is_instance_valid(kept[1]):
		kept[1].queue_free()
	var twin := ActorView.new()
	twin.name = "TwinOf%d" % fighter.slot
	add_child(twin)
	twin.setup(fighter, actor.look)
	twin.bare()
	twin.hide()
	_twins[fighter.slot] = [actor, twin]


static func _bodies(view: Node) -> Array[Node]:
	return view.find_children("*", "VisualInstance3D", true, false)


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
		# 脸朝镜头，翻转时两个人在画面里像指针一样转，看得清谁沉谁升。
		soul.frame = Transform3D(Basis(-PartyFrame.right(), Vector3.UP, PartyFrame.ahead()), soul.at)
		soul.set_of = _stock.pop_back() if not _stock.is_empty() else _make()
		souls.append(soul)
		if _twins.has(fighter.slot):
			soul.actor = _twins[fighter.slot][0]
			soul.twin = _twins[fighter.slot][1]
			for node: VisualInstance3D in _bodies(soul.actor):
				soul.layers.append([node, node.layers])
				node.layers = Pond.Mirror.REAL
			soul.actor.performer.guide = _guide.bind(soul)
			for node: VisualInstance3D in _bodies(soul.twin):
				node.layers = Reflection.ECHO
			# 占位角色没有飘带，也就没有归位这一说。
			if soul.twin.performer.skin.has_method(&"snap"):
				soul.twin.performer.skin.snap()
	if souls.is_empty():
		return
	clock = SPAN - battle.rise_span
	for soul in souls:
		var bed := Pond.sow(soul.at, 34.0, Tide.DYES, battle.ticks + soul.fighter.slot * 97, 1.0 / souls.size())
		tide.beds[soul.fighter] = bed
		var props := soul.set_of
		props.pool.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * POOL * 2.2), soul.at + Vector3.UP * 0.018)
		for node: Node3D in [props.flower, props.ribbons[0], props.ribbons[1]]:
			node.global_transform = Transform3D(Basis(PartyFrame.right(), Vector3.UP, -PartyFrame.ahead()), soul.at)
		props.halo.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 4.4), soul.at + Vector3.UP * 0.42)
		props.lamp.global_position = soul.at + Vector3.UP * 0.7
		var glass := Pond.looking_glass()
		_tell(props.pool, {"room": glass.get_texture() if glass != null else null, "roomy": 1.0 if glass != null else 0.0, "echo": reflection.echo.get_texture(), "mirror_zoom": Pond.Mirror.ZOOM, "touched": -1.0, "half_size": POOL * 1.1})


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
	if is_instance_valid(soul.actor):
		soul.actor.performer.guide = Callable()
		soul.actor.weapon.show()
		soul.actor._link.show()
		if soul.actor.performer.skin is ActorView.Wear.MuyeSkin and soul.actor.performer.skin.mantle != null:
			soul.actor.performer.skin.mantle.breeze = Vector3.ZERO
	_restore_layers(soul)
	if is_instance_valid(soul.twin):
		soul.twin.hide()


static func _restore_layers(soul: Soul) -> void:
	for pair in soul.layers:
		if is_instance_valid(pair[0]):
			pair[0].layers = pair[1]
	soul.layers.clear()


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
	if souls.any(func(soul: Soul) -> bool: return soul.actor != null and (not is_instance_valid(soul.actor) or actors[soul.fighter.slot] != soul.actor)):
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
			drift.throw(at + out * (0.7 + 0.7 * drift.odd(_count)) + Vector3.UP * (0.1 + 0.7 * drift.odd(_count + 2)), out.cross(Vector3.UP) * -0.8 + out * 0.15 + Vector3.UP * (0.85 + 0.6 * drift.odd(_count + 4)), 0.07 + 0.11 * drift.odd(_count + 6), 1.5 + 0.8 * drift.odd(_count + 8), side, at.y)


static func t_turn(step: int) -> float:
	return step * 0.19


func _say(key: StringName, at: Vector3) -> void:
	if heard.is_valid():
		heard.call(key, at)


## 指尖碰到水面的那一点。
static func _finger(soul: Soul) -> Vector3:
	return soul.frame * Vector3(0.11, 0.0, -0.52)


# --- 两个人 -------------------------------------------------------------

## 翻过去几成，0 是原样，1 是已经换过来。
static func _turned(t: float) -> float:
	var k := clampf((t - TURN.x) / (TURN.y - TURN.x), 0.0, 1.0)
	return k * k * k * (k * (k * 6.0 - 15.0) + 10.0)


func _move(soul: Soul, t: float, delta: float) -> void:
	if soul.twin == null or not is_instance_valid(soul.actor):
		return
	var turned := _turned(t)
	# 绕脚下那条朝着镜头的水平线转。倒影里和水面上差一个上下，所以转过九十度以后换一层看，角度再走回来。
	var tip := turned * PI if turned < 0.5 else (1.0 - turned) * PI
	var hinge := PartyFrame.ahead()
	var build: Stance.Build = soul.actor.performer.build
	var upper: Stance.Pose = soul.twin.performer.pose
	Stance.shape(upper, build, Stance.RISER, t, soul.frame, sin(t * 0.07) * 0.02 * smoothstep(108.0, 118.0, t) * (1.0 - smoothstep(126.0, 134.0, t)))
	if turned > 0.0 and turned < 1.0:
		Stance.carry(upper, _about(soul.at, hinge, -tip))
	var breeze := Vector3.UP * 0.42 * smoothstep(BLOOM - 4.0, BLOOM + 12.0, t) * (1.0 - smoothstep(126.0, 142.0, t))
	if t < SWAP:
		soul.twin.show()
		if turned >= 0.5 and soul.twin.performer.skin.visible:
			# 翻上来的人水里没有影子，这时候水里是沉下去的那个。
			for node: VisualInstance3D in _bodies(soul.twin):
				node.layers = Pond.Mirror.REAL | Reflection.KEPT
		_wear(soul.twin, upper, breeze, delta)
	if t < SWAP:
		# 倒下的人：先让他自己塌下去，翻的时候松开手脚。
		if t >= 58.0:
			var limp := Stance.Pose.new()
			Stance.shape(limp, build, Stance.FALLEN, t - 58.0, _facing(soul))
			Stance.copy(soul.fell, soul.pose)
			Stance.blend(soul.pose, limp, smoothstep(58.0, 76.0, t))
			if turned > 0.0:
				Stance.carry(soul.pose, _about(soul.at, hinge, tip))
			if turned >= 0.5:
				for pair in soul.layers:
					if is_instance_valid(pair[0]):
						pair[0].layers = Reflection.ECHO
		if t >= 78.0:
			soul.actor.weapon.hide()
			soul.actor._link.hide()
	elif t < 168.0:
		# 这一下花开得最亮，水面上的人就是他自己了。
		Stance.copy(upper, soul.pose)
		if t == SWAP or soul.twin.visible:
			soul.twin.hide()
			# 站上来的人有颜色，也照得出倒影，直到演完才换回原来的层。
			for pair in soul.layers:
				if is_instance_valid(pair[0]):
					pair[0].layers = pair[1] | Reflection.KEPT | Reflection.ECHO
			soul.actor.performer.skin.apply(soul.pose)
			if soul.actor.performer.skin.has_method(&"snap"):
				soul.actor.performer.skin.snap()
				soul.actor.performer.skin.flow(0.0)
		if soul.actor.performer.skin.get("mantle") != null:
			soul.actor.performer.skin.mantle.breeze = breeze
		if t == SPAN:
			soul.actor.performer.stand(soul.frame.basis * Vector3.FORWARD)
			soul.actor.weapon.show()
			soul.actor._link.show()


static func _wear(view: ActorView, pose: Stance.Pose, breeze: Vector3, delta: float) -> void:
	var skin: Node3D = view.performer.skin
	skin.apply(pose)
	if skin.get("mantle") != null:
		skin.mantle.breeze = breeze
	if skin.has_method(&"flow"):
		skin.flow(delta)


static func _about(at: Vector3, axis: Vector3, angle: float) -> Transform3D:
	var turn := Basis(axis.normalized(), angle)
	return Transform3D(turn, at - turn * at)


## 倒下的人仍朝着他原来朝的方向。
static func _facing(soul: Soul) -> Transform3D:
	var ahead := soul.fighter.facing
	return Transform3D(Basis(ahead.cross(Vector3.UP), Vector3.UP, -ahead), soul.at)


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
	var spread := POOL * (1.0 - pow(1.0 - clampf((t - 3.0) / 26.0, 0.0, 1.0), 2.4))
	var fade := 1.0 - smoothstep(156.0, 196.0, t)
	var flash := exp(-absf(t - BLOOM - 3.0) * (0.5 if t < BLOOM + 3.0 else 0.10)) if t > BLOOM - 8.0 else 0.0
	var echo := smoothstep(14.0, 34.0, t) * (1.0 - smoothstep(92.0, 103.0, t)) + smoothstep(SWAP, SWAP + 6.0, t)
	props.pool.visible = spread > 0.05 and fade > 0.0
	_tell(props.pool, {"spread": spread, "fade": fade, "clock": t / 60.0, "echo_show": echo, "lit": 1.0 - smoothstep(66.0, 84.0, t), "touch": Vector2(_finger(soul).x - soul.at.x, _finger(soul).z - soul.at.z),
		"touched": (t - TOUCH) / 60.0 if t >= TOUCH else -1.0, "taut": smoothstep(64.0, 100.0, t) * (1.0 - smoothstep(BLOOM, BLOOM + 14.0, t)), "glow": flash + 0.35 * smoothstep(BLOOM, BLOOM + 10.0, t) * (1.0 - smoothstep(150.0, 176.0, t))})
	# 粉的那半跟着粉浪散，蓝的那半等蓝浪。
	var gone := Vector2(clampf((t - 151.0) / 24.0, 0.0, 1.0), clampf((t - 171.0) / 24.0, 0.0, 1.0))
	props.flower.visible = t >= BLOOM - 7.0 and gone.y < 1.0
	_tell(props.flower, {"open": clampf((t - BLOOM + 7.0) / 34.0, 0.0, 1.0), "gone": gone, "clock": t / 60.0, "flash": flash})
	props.halo.visible = t > 70.0 and t < 176.0
	_tell(props.halo, {"strength": 0.30 * smoothstep(70.0, 100.0, t) * (1.0 - smoothstep(140.0, 176.0, t)) + 0.9 * flash, "clock": t / 60.0})
	props.lamp.visible = props.halo.visible
	props.lamp.light_energy = 1.1 * smoothstep(74.0, 100.0, t) * (1.0 - smoothstep(140.0, 172.0, t)) + 3.2 * flash
	var head := smoothstep(66.0, 112.0, t)
	var tail := smoothstep(90.0, 134.0, t)
	for ribbon in props.ribbons:
		ribbon.visible = head > 0.0 and tail < 0.97
		_tell(ribbon, {"head": head, "tail": tail * 0.98, "clock": t / 60.0})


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
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for soul in souls:
		middle += soul.at / souls.size()
		var q := Vector2(soul.at.dot(PartyFrame.right()), soul.at.dot(PartyFrame.ahead()))
		low = low.min(q)
		high = high.max(q)
	var open := smoothstep(84.0, 116.0, t)
	# 先慢慢推近，看得见水里的人；花开时退一点，整朵花都在画面里。
	var close := lerpf(5.0, 3.7, smoothstep(14.0, 70.0, t))
	close = lerpf(close, 5.5, open)
	var apart := high - low
	close = maxf(close, maxf(apart.x / PartyFrame.ASPECT + 3.9, apart.y * sin(camera.pitch()) + 4.2))
	camera.shot_at = middle + Vector3.UP * lerpf(-0.36, 0.52, open)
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
	reflection.follow(camera, souls[0].at.y, spots, POOL, maxf(echo, smoothstep(SWAP, SWAP + 6.0, t)))
