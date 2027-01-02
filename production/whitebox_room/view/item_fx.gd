extends Node3D
## 早市六件里看得见的几件：绕身一圈的春卷皮、锅盔护罩、茶叶蛋的提示和强化弹、双生花。只看规则里发生了什么，不改规则。
## 气、圈、汁冠和碎渣借 scraps.gd 的，不另开一套。全场的两道浪由 surf.gd 画。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Strokes = preload("strokes.gd")
const Scraps = preload("scraps.gd")
const WRAP = preload("wrap.gdshader")
const WASH = preload("../../enemies/morning_three_more/fx/wash.gdshader")
const DOME = preload("guard.gdshader")
const FOOT = preload("guard_foot.gdshader")
const EGG = preload("marbled.gdshader")
const BLOOM = preload("twin_bloom.gdshader")

const WHEELS := 4
const WHEEL_SECONDS := 0.34
## 一共转过多少、身后最多拖多长，弧度。
const WHEEL_TURN := 7.4
const WHEEL_TAIL := 4.3
const HIT_SECONDS := 0.30
const BREAK_SECONDS := 0.30
const RISE_SECONDS := 0.62
const DOME_RADIUS := 0.74
const DOME_TALL := 1.95
## 同时最多几颗弹裹成茶叶蛋。
const PELLETS := 64
const BLOOM_SECONDS := 0.75
const WILT_SECONDS := 0.70
const BLOOM_RADIUS := 1.9

const SKIN := Color("e3c088")
const CRUST := Color("8a5a35")
const CRUST_PALE := Color("e8cb95")
const TEA_PALE := Color("e0a860")
const STEAM := Color("eef0ea")

## 一名玩家身上的护罩。
class Dome:
	var node: MeshInstance3D
	var foot: MeshInstance3D
	var left := 0.0
	## 各自过了几秒，超过就是没在画。
	var hit := 9.0
	var broke := 9.0
	var rose := 9.0


class Bud:
	var node: MeshInstance3D
	var fighter: Fighter
	var age := 0.0
	## 站起来以后过了几秒，负的是还倒着。
	var wilt := -1.0


var scraps: Scraps
## 正在转的：[皮, 地上那一笔, 谁, 过了几秒, 从哪开始, 伸多远]。
var _wheels: Array[Array] = []
var _spare_wheels: Array[Array] = []
var _domes := {}
var _eggs := {}
var _buds: Array[Bud] = []
var _spare_buds: Array[MeshInstance3D] = []
var _threads := {}
var _pellets := MultiMesh.new()
var _seed := 0


func _init(shared: Scraps) -> void:
	scraps = shared
	for i in WHEELS:
		var skin := _sheet(Strokes.curtain_mesh(), WRAP, AABB(Vector3(-3, 0, -3), Vector3(6, 2, 6)))
		var wash := Ground.plane(WASH)
		wash.material_override.render_priority = -1
		wash.material_override.set_shader_parameter("open", Ground.all_open())
		add_child(wash)
		_spare_wheels.append([skin, wash])
	_pellets.transform_format = MultiMesh.TRANSFORM_3D
	_pellets.mesh = Models.ball(1.0)
	_pellets.instance_count = PELLETS
	_pellets.visible_instance_count = 0
	# 到处飞，不为裁剪反复重算范围。
	_pellets.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _pellets
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = EGG
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _sheet(mesh: Mesh, shader: Shader, box: AABB) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	var node := Models.part(mesh, paint)
	node.custom_aabb = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)
	return node


static func _tell(node: MeshInstance3D, values: Dictionary) -> void:
	for key: String in values:
		node.material_override.set_shader_parameter(key, values[key])


## 预热用：每样都露一次面。
func show_off(at: Vector3) -> void:
	var pair := _spare_wheels[0]
	pair[0].global_position = at
	_tell(pair[0], {"head": 0.0, "trail": 3.0, "reach": 1.2})
	pair[1].global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), at + Vector3.UP * 0.03)
	_tell(pair[1], {"half_size": 1.0, "swept": 3.0, "reach": 0.9, "strength": 1.0})
	pair[0].show()
	pair[1].show()
	var dome := _make_dome()
	dome.node.global_position = at
	_tell(dome.node, {"strength": 1.0, "hit": 1.0, "crack": 0.3})
	dome.foot.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), at + Vector3.UP * 0.03)
	dome.node.show()
	dome.foot.show()
	_domes[null] = dome
	_eggs[null] = [_make_egg(), 1.0]
	_eggs[null][0].global_position = at + Vector3.UP
	_eggs[null][0].show()
	var flower := _make_flower()
	flower.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), at + Vector3.UP * 0.035)
	_tell(flower, {"open": 1.0, "gone": 0.2})
	flower.show()
	_spare_buds.append(flower)
	_pellets.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), at + Vector3.UP * 0.6))
	_pellets.visible_instance_count = 1


func rest() -> void:
	for wheel in _wheels:
		_spare_wheels.append([wheel[0], wheel[1]])
	_wheels.clear()
	for pair in _spare_wheels:
		pair[0].hide()
		pair[1].hide()
	# 预热时造的第一份留着给 1P。
	for who: Variant in _domes:
		_domes[who].node.hide()
		_domes[who].foot.hide()
	for who: Variant in _eggs:
		_eggs[who][0].hide()
	for bud in _buds:
		_spare_buds.append(bud.node)
	_buds.clear()
	for node in _spare_buds:
		node.hide()
	_threads.clear()
	_pellets.visible_instance_count = 0


func present(battle: Battle, delta: float, low: Callable) -> void:
	for e: Dictionary in battle.events:
		_happen(battle, e, low)
	_spin(delta, low)
	for fighter in battle.fighters:
		_guard(fighter, delta, low)
		_ready_egg(fighter, delta, low)
	_bloom(delta, low)
	_tails(battle, low)


func _happen(battle: Battle, e: Dictionary, low: Callable) -> void:
	match e.kind:
		&"wheel":
			_start_wheel(battle, e, low)
		&"guard_hit":
			var dome := _dome(e.fighter)
			var at: Vector3 = low.call(e.fighter.global_position)
			var way: Vector3 = e.way.normalized()
			dome.hit = 0.0
			_tell(dome.node, {"way": Vector2(way.x, way.z)})
			if e.broken:
				dome.broke = 0.0
				# 整块饼崩开：大块往外飞，芝麻蹦得高，地上一圈面粉。
				scraps.crust.ring(at + Vector3.UP * 0.9, DOME_RADIUS * 0.8, 26, 2.4, 2.6, 0.17, 0.95, at.y)
				scraps.crust.ring(at + Vector3.UP * 1.5, DOME_RADIUS * 0.5, 12, 1.5, 2.8, 0.12, 0.95, at.y)
				scraps.sesame.ring(at + Vector3.UP * 1.1, DOME_RADIUS * 0.7, 18, 2.1, 3.0, 0.062, 0.9, at.y)
				scraps._ring(at, 1.35, CRUST, CRUST_PALE, 0.46, 0.13, 1.0)
				for i in 5:
					scraps._puff(at + Vector3.UP * 0.5, 0.85, Color(Scraps.FLOUR, 0.55), 0.6, Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0) * 1.3, 0.3)
			else:
				var side := at + way * DOME_RADIUS + Vector3.UP * 1.0
				scraps._spray(scraps.crust, side, 6, 1.7, 1.8, 0.085, 0.6, at.y, way)
				scraps._spray(scraps.sesame, side, 7, 1.9, 2.0, 0.052, 0.6, at.y, way)
		&"guard_full":
			_dome(e.fighter).rose = 0.0
		&"primed":
			var at: Vector3 = e.fighter.global_position
			scraps._puff(at + Vector3.UP * 1.9, 0.45, Color(STEAM, 0.7), 0.6, Vector3.ZERO, 0.7)
		&"wall_bounce":
			var at: Vector3 = e.wall + Vector3.UP * 0.72
			var ground: float = low.call(e.at).y
			scraps._spray(scraps.shell, at, 5, 1.8, 1.4, 0.07, 0.5, ground, e.normal)
			scraps._puff(at, 0.34, Color(TEA_PALE, 0.7), 0.26, e.normal * 0.8, 0.1)
		&"second_wind":
			for fighter: Fighter in e.fighters:
				if _blooms(battle, fighter):
					_start_bud(fighter)
		&"revived":
			_stand_up(e.fighter, low)


# --- 春卷 ---------------------------------------------------------------

func _start_wheel(battle: Battle, e: Dictionary, low: Callable) -> void:
	var pair: Array = _spare_wheels.pop_back() if not _spare_wheels.is_empty() else []
	if pair.is_empty():
		pair = [_wheels[0][0], _wheels[0][1]]
		_wheels.remove_at(0)
	_seed += 1
	_wheels.append([pair[0], pair[1], e.fighter, 0.0, atan2(e.way.z, e.way.x) + 0.9, e.radius])
	_tell(pair[0], {"seed": float(_seed % 17)})
	_tell(pair[1], {"seed": float(_seed % 17), "open": Ground.open_ways(battle, e.at, e.radius + 0.3)})
	var at: Vector3 = low.call(e.at)
	scraps._ring(at, e.radius * 1.02, CRUST, SKIN, 0.40, 0.10)


func _spin(delta: float, low: Callable) -> void:
	for i in range(_wheels.size() - 1, -1, -1):
		var wheel := _wheels[i]
		var gone: bool = wheel[3] >= WHEEL_SECONDS or not is_instance_valid(wheel[2])
		wheel[0].visible = not gone
		wheel[1].visible = not gone
		if gone:
			_spare_wheels.append([wheel[0], wheel[1]])
			_wheels.remove_at(i)
			continue
		wheel[3] += delta
		var t := minf(wheel[3] / WHEEL_SECONDS, 1.0)
		var turned := WHEEL_TURN * (1.0 - pow(1.0 - t, 1.8))
		var head: float = wheel[4] - turned
		var far: float = wheel[5] * lerpf(0.62, 1.0, smoothstep(0.0, 0.30, t))
		var at: Vector3 = low.call(wheel[2].global_position)
		wheel[0].global_position = at
		_tell(wheel[0], {"head": head, "trail": minf(turned + 0.25, WHEEL_TAIL), "reach": far, "gone": smoothstep(0.62, 1.0, t)})
		var half: float = wheel[5] + 0.2
		wheel[1].global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), at + Vector3.UP * 0.03)
		_tell(wheel[1], {"half_size": half, "now": head, "spin": 1.0, "swept": turned, "reach": far, "strength": 1.0 - smoothstep(0.6, 1.0, t)})
		# 皮梢一路甩渣。
		if t < 0.85:
			var tip := Vector3(cos(head), 0, sin(head))
			scraps._spray(scraps.crust, at + tip * far * 0.95 + Vector3.UP * 0.8, 2, 2.0, 1.5, 0.075, 0.6, at.y, tip)


# --- 锅盔护罩 -----------------------------------------------------------

func _make_dome() -> Dome:
	var dome := Dome.new()
	dome.node = _sheet(Strokes.curtain_mesh(), DOME, AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2)))
	dome.node.material_override.render_priority = 2
	_tell(dome.node, {"radius": DOME_RADIUS, "tall": DOME_TALL})
	dome.foot = Ground.plane(FOOT)
	dome.foot.material_override.render_priority = -1
	add_child(dome.foot)
	return dome


func _dome(fighter: Fighter) -> Dome:
	if not _domes.has(fighter):
		_domes[fighter] = _domes[null] if _domes.has(null) else _make_dome()
		_domes.erase(null)
		_tell(_domes[fighter].node, {"crack": 0.0, "hit": 0.0, "seed": float(fighter.slot)})
	return _domes[fighter]


## 绕竖轴转到正对镜头。
func _to_lens() -> Basis:
	var camera := get_viewport().get_camera_3d()
	return Basis(Vector3.UP, atan2(camera.global_basis.z.x, camera.global_basis.z.z)) if camera != null else Basis.IDENTITY


func _guard(fighter: Fighter, delta: float, low: Callable) -> void:
	var now := fighter.shield
	if now <= 0.0 and not _domes.has(fighter):
		return
	var dome := _dome(fighter)
	# 刚拿到手、重开补满，也从地上升起来一次。
	if now - dome.left > 4.0:
		dome.rose = 0.0
	dome.left = now
	var at: Vector3 = low.call(fighter.global_position)
	var full := fighter.shields.most()
	var on := fighter.alive() and now > 0.0
	dome.foot.visible = on
	if on:
		dome.foot.global_transform = Transform3D(_to_lens().scaled(Vector3.ONE * DOME_RADIUS * 2.3), at + Vector3.UP * 0.026)
		_tell(dome.foot, {"left": 1.02 if now >= full - 0.01 else now / maxf(full, 0.01), "strength": 0.55 + 0.40 * maxf(1.0 - dome.hit / HIT_SECONDS, 0.0)})
	var hit := maxf(1.0 - dome.hit / HIT_SECONDS, 0.0)
	var strength := sqrt(hit)
	var rise := 1.0
	var crack := 0.0
	if dome.broke < BREAK_SECONDS:
		crack = dome.broke / BREAK_SECONDS
		strength = 1.0 - crack * 0.4
	elif dome.rose < RISE_SECONDS:
		var t := dome.rose / RISE_SECONDS
		rise = 1.0 - pow(1.0 - minf(t / 0.62, 1.0), 2.0)
		strength = maxf(strength, 0.85 * (1.0 - smoothstep(0.60, 1.0, t)))
	dome.node.visible = strength > 0.01 and fighter.alive()
	if dome.node.visible:
		dome.node.global_position = at
		_tell(dome.node, {"strength": strength, "hit": hit, "rise": rise, "crack": crack})
	dome.hit += delta
	dome.broke += delta
	dome.rose += delta


# --- 茶叶蛋 -------------------------------------------------------------

func _make_egg() -> MeshInstance3D:
	var egg := _sheet(Models.ball(1.0), EGG, AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0))
	return egg


## 攒好了：一颗小茶叶蛋悬在头边，弹打出去就没了。
func _ready_egg(fighter: Fighter, delta: float, low: Callable) -> void:
	var on := not fighter.primed.is_empty() and fighter.alive()
	if not on and not _eggs.has(fighter):
		return
	if not _eggs.has(fighter):
		_eggs[fighter] = _eggs[null] if _eggs.has(null) else [_make_egg(), 0.0]
		_eggs[fighter][1] = 0.0
		_eggs.erase(null)
	var egg: Array = _eggs[fighter]
	var before: float = egg[1]
	egg[1] = move_toward(before, 1.0 if on else 0.0, delta * (5.0 if on else 9.0))
	egg[0].visible = egg[1] > 0.0
	if not egg[0].visible:
		return
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera != null else Vector3.RIGHT
	var time: float = fighter.battle.ticks / 60.0
	var pop: float = egg[1] * (1.0 + 0.5 * sin(egg[1] * PI))
	var at: Vector3 = low.call(fighter.global_position) + right * 0.50 + Vector3.UP * (1.85 + 0.05 * sin(time * 4.0))
	egg[0].global_transform = Transform3D(Basis(Vector3.UP, time * 2.4) * Basis(Vector3.RIGHT, 0.35) * Basis.from_scale(Vector3(0.115, 0.15, 0.115) * maxf(pop, 0.01)), at)


## 强化过的弹裹成一颗颗滚着飞的小茶叶蛋，后面拖一道茶汤。自爆弹自己用不上加成，只拖痕，炸出来的小粒才裹。
func _tails(battle: Battle, low: Callable) -> void:
	var before := _threads
	_threads = {}
	var count := 0
	for shot in battle.shots:
		if shot.gift == Vector2i.ZERO or shot.team != &"crew":
			continue
		var key := [&"tea", shot.id]
		if before.has(key):
			scraps._was[key] = before[key]
		var at: Vector3 = low.call(shot.at) + Vector3.UP * shot.height()
		scraps._trail(key, at, Color(TEA_PALE, 0.95), maxf(shot.def.radius * 2.0, 0.22), 0.26, 0.30, 0.9)
		_threads[key] = scraps._was[key]
		if count < PELLETS and not shot.def.self_destructs():
			var way: Vector3 = shot.flight.normalized()
			var spin := Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, (battle.ticks + shot.id * 7) * 0.38)
			_pellets.set_instance_transform(count, Transform3D(spin * Basis.from_scale(Vector3(1.12, 1.38, 1.12) * shot.def.radius), at))
			count += 1
	_pellets.visible_instance_count = count


# --- 双生花 -------------------------------------------------------------

func _make_flower() -> MeshInstance3D:
	var node := Ground.plane(BLOOM)
	node.material_override.render_priority = 0
	add_child(node)
	return node


## 站起来时会放浪的人，身下才开花。
static func _blooms(battle: Battle, fighter: Fighter) -> bool:
	return battle.triggers.holdings(fighter.slot).any(func(held: RefCounted) -> bool: return held.rule.effect == &"waves" and held.rule.on == &"revived")


func _start_bud(fighter: Fighter) -> void:
	var bud := Bud.new()
	bud.node = _spare_buds.pop_back() if not _spare_buds.is_empty() else _make_flower()
	bud.fighter = fighter
	_seed += 1
	_tell(bud.node, {"seed": float(_seed % 13)})
	_buds.append(bud)


func _bloom(delta: float, low: Callable) -> void:
	for i in range(_buds.size() - 1, -1, -1):
		var bud := _buds[i]
		if not is_instance_valid(bud.fighter) or bud.wilt >= WILT_SECONDS or bud.age > 3.0:
			bud.node.hide()
			_spare_buds.append(bud.node)
			_buds.remove_at(i)
			continue
		bud.age += delta
		if bud.wilt >= 0.0:
			bud.wilt += delta
		var at: Vector3 = low.call(bud.fighter.global_position)
		var open := minf(bud.age / BLOOM_SECONDS, 1.0) * 0.72
		if bud.wilt >= 0.0:
			open = lerpf(0.72, 1.0, smoothstep(0.0, 0.10, bud.wilt))
		else:
			_gather(at, bud.age)
			bud.node.global_transform = Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3.ONE * BLOOM_RADIUS * 2.0), at + Vector3.UP * 0.034)
		bud.node.show()
		_tell(bud.node, {"open": open, "gone": smoothstep(0.22, 1.0, bud.wilt / WILT_SECONDS)})


## 停着的那一会儿，一甜一咸两股汁水贴着地往花心里聚，越聚越急。
func _gather(at: Vector3, age: float) -> void:
	for side in 2:
		_seed += 1
		var far := lerpf(2.6, 1.2, minf(age / BLOOM_SECONDS, 1.0))
		var way := Vector3.RIGHT.rotated(Vector3.UP, age * 7.0 + PI * side + 0.35 * sin(_seed * 1.7))
		var what := scraps.curd if _seed % 3 == 0 else (scraps.garnish if side == 0 else scraps.crust)
		what.throw(at + way * far + Vector3.UP * 0.15, -way * far * 2.1 + Vector3.UP * 2.0, 0.075, 0.42, 0.2 * side, at.y)


func _stand_up(fighter: Fighter, low: Callable) -> void:
	var at: Vector3 = low.call(fighter.global_position)
	var flower := false
	for bud in _buds:
		if bud.fighter == fighter and bud.wilt < 0.0:
			bud.wilt = 0.0
			flower = true
	if not flower:
		scraps._ring(at, 1.5, CRUST, CRUST_PALE, 0.55, 0.12, 1.0)
		return
	scraps._crown(at, 2.3, 0.80, &"salty")
	scraps._crown(at, 1.5, 1.35, &"sweet")
	scraps._ring(at, 3.4, Scraps.SYRUP, Color("faf1da"), 0.60, 0.11, 1.0)
	scraps._ring(at, 2.5, Scraps.SOY, Color("efe2cf"), 0.75, 0.13)
	scraps.curd.ring(at + Vector3.UP * 0.4, 0.5, 34, 3.0, 4.4, 0.17, 1.10, at.y)
	scraps.garnish.ring(at + Vector3.UP * 0.6, 0.3, 24, 2.4, 5.2, 0.085, 1.2, at.y)
	for i in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0 + 0.3)
		scraps._puff(at + way * 0.6 + Vector3.UP * 0.5, 1.15, Color(STEAM, 0.55), 0.85, way * 1.8, 0.7)
