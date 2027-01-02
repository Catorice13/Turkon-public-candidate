extends Node3D
## 整片水面的涟漪。脚步、闪避、落地、落水、爆开都往这里报一声，画成从正上方看的一张小图；
## 水面、漂着的叶子和各种特效都读这一张，所以谁荡起来的波，别的东西都跟着晃。
## 不会伤人的水只有起伏，没有白沫，也没有红色；会伤人的浪另由 surf.gd 画在上面。
## 每一圈只记从哪一刻起、多高、多长，之后怎么走由着色器按时刻算。规则停住时水也停住，重放时一模一样。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const Foe = preload("res://combat/foe.gd")
const RING = preload("ring_map.gdshader")
const WASH = preload("wash_map.gdshader")
const SPAN := 32.0
const MOST := 320
const WASHES := 12
const PIXELS := 1024
## 图盖住的范围，和 pond.gdshaderinc 的默认值一致。
const BOX := Rect2(-14, -12, 28, 28)
## 走多远踩出一圈，跑得越快越高。
const STRIDE := 0.62

var view := SubViewport.new()

var _rings := MultiMesh.new()
var _ring_paint := ShaderMaterial.new()
var _washes := MultiMesh.new()
var _next := 0
var _until := PackedFloat32Array()
var _now := 0.0
## 还没落到水面的：[几秒后, 位置, 多高, 波长]。
var _falling: Array[Array] = []
## 走动的人和敌人 → 上次踩出涟漪以后又走了多远。
var _walked := {}
## 冲击波编号 → {at, radius, band, tall, speed, fade}。规则结束以后余波还要荡一会儿。
## 画面自己加的用负的编号，从来不在规则里，所以一放上去就是余波：自己走、自己淡掉。
var _waves := {}
var _extra := 0
## 这一步有谁要哪里静下来：(x, z, 半径, 几成)。place.gd 取走以后清空。
var stillness: Array[Vector4] = []
var _boil := 0.0


func _init() -> void:
	name = "Pond"
	view.name = "Ripples"
	view.size = Vector2i.ONE * PIXELS
	view.disable_3d = true
	view.transparent_bg = true
	# 坡度有正有负，要存成浮点。
	view.use_hdr_2d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var sheet := Node2D.new()
	sheet.scale = Vector2.ONE * PIXELS / BOX.size
	sheet.position = -BOX.position * PIXELS / BOX.size
	view.add_child(sheet)
	_ring_paint.shader = RING
	_lay(sheet, _rings, MOST, _ring_paint)
	var wash := ShaderMaterial.new()
	wash.shader = WASH
	_lay(sheet, _washes, WASHES, wash)
	_until.resize(MOST)


func _lay(sheet: Node2D, many: MultiMesh, count: int, paint: ShaderMaterial) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	many.transform_format = MultiMesh.TRANSFORM_2D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = count
	many.custom_aabb = AABB(Vector3(-60, -60, -1), Vector3(120, 120, 2))
	for i in count:
		many.set_instance_transform_2d(i, Transform2D.IDENTITY)
		many.set_instance_custom_data(i, Color(0, 1, 0, 1))
	var node := MultiMeshInstance2D.new()
	node.multimesh = many
	node.material = paint
	sheet.add_child(node)


## 白盒的特效在这里换上这片水的颜色。kind：surf 浪身，spout 水柱。
func dress(paint: ShaderMaterial, kind: StringName) -> void:
	if kind in [&"surf", &"spout"]:
		paint.set_shader_parameter("deep", Color("27505c"))
		paint.set_shader_parameter("clear", Color("a9c6cb"))


## 让一种材质读得到涟漪图。
func bind(paint: ShaderMaterial) -> void:
	paint.set_shader_parameter("ripples", view.get_texture())
	paint.set_shader_parameter("ripple_box", Vector4(BOX.position.x, BOX.position.y, BOX.size.x, BOX.size.y))


# --- 起涟漪 -------------------------------------------------------------

## tall 是起来那一下多高，wave 是波长，单位都是米。
func ring(at: Vector3, tall: float, wave: float) -> void:
	var life := 0.7 + 2.6 * wave
	_rings.set_instance_transform_2d(_next, Transform2D(0.0, Vector2(at.x, at.z)))
	_rings.set_instance_custom_data(_next, Color(fposmod(_now, SPAN), life, tall, wave))
	_until[_next] = _now + life
	_next = (_next + 1) % MOST


## 有东西落水。size 大约是它的半径。
func splash(at: Vector3, size: float, wait := 0.0) -> void:
	var tall := clampf(size * 0.16, 0.004, 0.085)
	var wave := clampf(size * 1.1, 0.11, 0.85)
	if wait > 0.0:
		_falling.append([wait, at, tall, wave])
	else:
		ring(at, tall, wave)


## 让一圈水面静下来，每一步都要重说。
func hush(at: Vector3, radius: float, amount: float) -> void:
	stillness.append(Vector4(at.x, at.z, radius, amount))


## 水从 at 被顶开，往外荡一圈，漂着的叶子跟着走。不伤人。
func shake(at: Vector3, tall: float) -> void:
	_extra -= 1
	_waves[_extra] = {"at": at, "radius": 0.7, "band": 0.55, "tall": tall, "speed": 5.5, "fade": 1.0}


## 周围的水往 at 收拢，叶子也被吸过去。
func gather(at: Vector3, tall: float) -> void:
	_extra -= 1
	_waves[_extra] = {"at": at, "radius": 3.6, "band": 0.6, "tall": tall, "speed": -9.0, "fade": 0.7}


## 这一步规则里发生了什么，都换成水上的动静。
func present(battle: Battle, delta: float) -> void:
	_now += delta
	for i in range(_falling.size() - 1, -1, -1):
		_falling[i][0] -= delta
		if _falling[i][0] <= 0.0:
			ring(_falling[i][1], _falling[i][2], _falling[i][3])
			_falling.remove_at(i)
	_tread(battle, delta)
	_hear(battle)
	_wash(battle, delta)
	_bubble(battle, delta)
	for i in MOST:
		if _until[i] > 0.0 and _until[i] <= _now:
			_until[i] = 0.0
			_rings.set_instance_custom_data(i, Color(0, 1, 0, 1))
	_ring_paint.set_shader_parameter("now", fposmod(_now, SPAN))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE


## 脚步、闪避、敌人贴着水面挪动。
func _tread(battle: Battle, delta: float) -> void:
	var seen := {}
	for body: Node3D in battle.fighters + battle.foes:
		seen[body] = true
		var last: Array = _walked.get(body, [body.global_position, 0.0, 1.0, false])
		var moved: float = last[0].distance_to(body.global_position)
		last[0] = body.global_position
		var foe := body is Foe
		var dashing: bool = not foe and body.state == Fighter.State.DODGE
		if dashing and not last[3]:
			splash(body.global_position, 0.42)
		elif last[3] and not dashing:
			splash(body.global_position, 0.34)
		last[3] = dashing
		# 飘着的、跳在半空的不沾水。
		var dry: bool = foe and ((body.has_method("airborne") and body.airborne()) or ("nested" in body and not body.fallen))
		if moved < 2.0 and not dry:
			last[1] += moved
		var pace := moved / maxf(delta, 0.0001)
		var stride := 0.30 if dashing else (STRIDE if not foe else maxf(0.55, body.def.radius * 0.9))
		if last[1] >= stride:
			last[1] = 0.0
			last[2] = -last[2]
			if foe:
				ring(body.global_position, 0.012 * clampf(pace / 3.0, 0.4, 2.2) * minf(body.def.radius / 0.5, 1.6), clampf(body.def.radius * 0.55, 0.22, 0.5))
			else:
				var side: Vector3 = body.facing.cross(Vector3.UP) * 0.10 * last[2]
				ring(body.global_position + side, 0.020 if dashing else 0.007 + 0.0016 * minf(pace, 5.0), 0.34 if dashing else 0.24)
		_walked[body] = last
	for body: Variant in _walked.keys():
		if not seen.has(body):
			_walked.erase(body)


func _hear(battle: Battle) -> void:
	for e: Dictionary in battle.events:
		match e.kind:
			&"slam":
				splash(e.at, 0.62)
				ring(e.at, 0.030, 0.42)
			&"splat":
				splash(e.at, 0.62)
			&"goo":
				# 糯米团飞完才落水。
				splash((e.goo.from + e.goo.to) * 0.5, 0.60, e.goo.def.flight_ticks / 60.0)
			&"seed_burst":
				splash(e.at, 0.70)
				ring(e.at, 0.040, 0.36)
			&"hit":
				# 打掉一层屏障：崩出去的结晶在半空碎成几粒，落在挨打那一侧。
				if e.get("chipped", false) and e.dealt:
					var who: Variant = e.get("owner")
					var out: Vector3 = e.target.global_position.direction_to(who.global_position) if is_instance_valid(who) else Vector3.BACK
					for k in 4:
						splash(e.target.global_position + out.rotated(Vector3.UP, (k - 1.5) * 0.35) * (1.5 + 0.28 * (k % 2)), 0.10, 0.62 + 0.07 * k)
			&"foe_enter":
				# 从天而降的还在半空，落地那一下由演出自己溅。
				if e.foe.def.id != &"qingtuan":
					splash(e.foe.global_position, 0.30)
			&"foe_down", &"cracked", &"broken":
				splash(e.at if e.has("at") else e.foe.global_position, 0.55)
			&"down":
				splash(e.fighter.global_position, 0.5)
			&"restarted":
				rest()


## 冲击波走到哪里，底下的水就被推到哪里。
func _wash(battle: Battle, delta: float) -> void:
	var live := {}
	for wave in battle.waves:
		if wave.wait > 0:
			continue
		live[wave.id] = true
		_waves[wave.id] = {"at": wave.at, "radius": wave.radius, "band": wave.def.band, "tall": 0.05 + 0.007 * wave.def.reach, "speed": wave.def.speed, "fade": 1.0}
	var i := 0
	for id: int in _waves.keys():
		var item: Dictionary = _waves[id]
		if not live.has(id):
			item.fade -= delta / 1.1
			item.radius += item.speed * 0.6 * delta
			if item.fade <= 0.0 or item.radius <= 0.0:
				_waves.erase(id)
				continue
		if i < WASHES:
			_washes.set_instance_transform_2d(i, Transform2D(0.0, Vector2(item.at.x, item.at.z)))
			_washes.set_instance_custom_data(i, Color(item.radius, item.band, item.tall * item.fade * smoothstep(0.0, 0.8, item.radius), 1.5))
			i += 1
	while i < WASHES:
		_washes.set_instance_custom_data(i, Color(0, 1, 0, 1))
		i += 1


## 小青团要从哪几处冒出来，那几处先一圈一圈往外鼓。位置读规则，和白盒画水洼的地方相同。
func _bubble(battle: Battle, delta: float) -> void:
	_boil -= delta
	if _boil > 0.0:
		return
	_boil = 0.16
	for foe: Node3D in battle.foes:
		if "spots" in foe:
			for spot: Vector3 in foe.spots:
				ring(spot, 0.022, 0.26)


func rest() -> void:
	_falling.clear()
	_waves.clear()
	stillness.clear()
	_walked.clear()
	for i in MOST:
		_until[i] = 0.0
		_rings.set_instance_custom_data(i, Color(0, 1, 0, 1))


## 画面以外也要用：那里的水面现在被推向哪边、高出多少。只算冲击波，供大箬叶漂动。
func shove(at: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for item: Dictionary in _waves.values():
		var way := Vector3(at.x - item.at.x, 0, at.z - item.at.z)
		var near: float = (way.length() - item.radius) / 0.55
		if absf(near) < 2.0 and way.length() > 0.05:
			out += way.normalized() * exp(-near * near) * item.fade * item.speed
	return out
