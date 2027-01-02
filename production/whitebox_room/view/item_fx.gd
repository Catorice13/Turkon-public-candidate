extends Node3D
## 早市六件里手绘的五件：绕身一圈的春卷皮、锅盔护罩、茶叶蛋的提示和强化弹、尖牙夹的咬合、红糖三角冠。
## 只看规则里发生了什么，不改规则。气、圈和碎渣借 scraps.gd 的，不另开一套。双生花单独归 twin/。
## 普通和珍贵档都压着画，别比传说的双生花还抢眼。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Strokes = preload("strokes.gd")
const Scraps = preload("scraps.gd")
const Toss = preload("toss.gd")
const Shapes = preload("early/shapes.gd")
const WRAP = preload("wrap.gdshader")
const WASH = preload("../../enemies/morning_three_more/fx/wash.gdshader")
const GUARD = preload("guard.gdshader")
const EGG = preload("marbled.gdshader")
const BITE = preload("early/bite.gdshader")
const CROWN = preload("early/crown.gdshader")

const WHEELS := 4
const WHEEL_SECONDS := 0.34
## 一共转过多少、身后最多拖多长，弧度。
const WHEEL_TURN := 7.4
const WHEEL_TAIL := 4.3
const HIT_SECONDS := 0.30
const BREAK_SECONDS := 0.62
const RISE_SECONDS := 0.92
## 同时最多几颗弹裹成茶叶蛋。
const PELLETS := 64
const BITES := 6
const BITE_SECONDS := 0.34
## 同一个目标身上隔几步才再咬一次，连着暴击时不糊成一团。
const BITE_GAP := 9

const SKIN := Color("e3c088")
const CRUST := Color("8a5a35")
const CRUST_PALE := Color("e8cb95")
const TEA := Color("6d4329")
const TEA_PALE := Color("e0a860")
const STEAM := Color("eef0ea")
## 天赋“杜”的护罩：和锅盔护罩同一套，换成青瓷。
const DU := &"talent/du"
const GLAZE := {"glaze": 1.0, "pale": Color("d3e2d4"), "baked": Color("7fa598"), "ink": Color("41605a"), "shine": Color("fbfdf4")}
const CELADON := Color("c3d8cb")

## 一名玩家身上的护罩。青瓷的和别的各是一个，各看各的护盾。
class Shell:
	var node: MeshInstance3D
	var left := 0.0
	## 各自过了几秒，超过就是没在画。
	var hit := 9.0
	var broke := 9.0
	var rose := 9.0


## 一名玩家头上的冠。
class Sugar:
	var node: MeshInstance3D
	var grown := 0.0
	var fury := 0.0
	var clock := 0.0


var scraps: Scraps
## 各人的画面，由 room.gd 给，冠要跟着头走。没给时按站着的高度摆。
var actors: Array = []
## 正在转的：[皮, 地上那一笔, 谁, 过了几秒, 从哪开始, 伸多远, 碎过没有]。
var _wheels: Array[Array] = []
var _spare_wheels: Array[Array] = []
var _shells := {}
var _glazed := {}
var _eggs := {}
var _crowns := {}
## 正在咬的：[节点, 过了几秒, 目标, 离地多高]。
var _bites: Array[Array] = []
var _spare_bites: Array[MeshInstance3D] = []
var _bitten := {}
var _threads := {}
## 弹的编号 → 磕过、穿过几次。
var _worn := {}
var _wrapped := {}
var _pellets := MultiMesh.new()
var _seed := 0
## 又薄又脆的酥片，落得慢；辣油点子；往下滴的糖浆。
var flakes := Toss.new(Scraps._lump(0.5, Vector3(1.25, 0.10, 0.9), 0.30), 90, {"pale": Color("f0d6a0"), "dark": Color("b98347"), "spin": 9.0, "bounce": 0.12, "roughness": 0.55, "gravity": 4.2})
var oil := Toss.new(Scraps._lump(0.5, Vector3.ONE, 0.0), 60, {"pale": Color("d0702a"), "dark": Color("8f3a14"), "stretch": 0.9, "roughness": 0.10})
## 青瓷的碎片。
var shards := Toss.new(Scraps._lump(0.5, Vector3(1.2, 0.22, 0.9), 0.25), 60, {"pale": Color("d6e5d8"), "dark": Color("86aa9c"), "spin": 10.0, "bounce": 0.25, "roughness": 0.16})
var syrup := Toss.new(Scraps._lump(0.5, Vector3.ONE, 0.0), 40, {"pale": Color("b8662a"), "dark": Color("6b2f10"), "stretch": 1.3, "roughness": 0.10, "gravity": 7.0})


func _init(shared: Scraps) -> void:
	scraps = shared
	for toss: Toss in _tosses():
		add_child(toss)
	for i in WHEELS:
		var skin := _sheet(Strokes.curtain_mesh(), WRAP, AABB(Vector3(-3, 0, -3), Vector3(6, 2, 6)))
		var wash := Ground.plane(WASH)
		wash.material_override.render_priority = -1
		wash.material_override.set_shader_parameter("open", Ground.all_open())
		add_child(wash)
		_spare_wheels.append([skin, wash])
	for i in BITES:
		_spare_bites.append(_sheet(Shapes.teeth(), BITE, AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))))
	_pellets.transform_format = MultiMesh.TRANSFORM_3D
	_pellets.use_custom_data = true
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


func _tosses() -> Array[Toss]:
	return [flakes, oil, syrup, shards]


static func _tell(node: MeshInstance3D, values: Dictionary) -> void:
	for key: String in values:
		node.material_override.set_shader_parameter(key, values[key])


## 预热用：每样都露一次面。
func show_off(at: Vector3) -> void:
	var pair := _spare_wheels[0]
	pair[0].global_position = at
	_tell(pair[0], {"head": 0.0, "trail": 3.0, "reach": 1.2, "gone": 0.2})
	pair[1].global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), at + Vector3.UP * 0.03)
	_tell(pair[1], {"half_size": 1.0, "swept": 3.0, "reach": 0.9, "strength": 1.0})
	pair[0].show()
	pair[1].show()
	var shell := _make_shell()
	shell.node.global_position = at
	_tell(shell.node, {"rise": 0.6, "hit": 0.5})
	shell.node.show()
	_shells[null] = shell
	var glazed := _make_shell(true)
	glazed.node.global_position = at
	_tell(glazed.node, {"rise": 0.6, "hit": 0.5})
	glazed.node.show()
	_glazed[null] = glazed
	_eggs[null] = [_make_egg(), 1.0]
	_eggs[null][0].global_position = at + Vector3.UP
	_eggs[null][0].show()
	var sugar := _make_crown()
	sugar.node.global_position = at + Vector3.UP * 1.5
	_tell(sugar.node, {"grown": 1.0, "fury": 1.0})
	sugar.node.show()
	_crowns[null] = sugar
	_spare_bites[0].global_position = at + Vector3.UP
	_tell(_spare_bites[0], {"age": 0.4})
	_spare_bites[0].show()
	for toss: Toss in _tosses():
		toss.ring(at + Vector3.UP * 0.4, 0.2, 3, 0.2, 0.4, 0.05, 9.0)
		toss.present(1.0 / 60.0)
	_pellets.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), at + Vector3.UP * 0.6))
	_pellets.set_instance_custom_data(0, Color(0.5, 0, 0))
	_pellets.visible_instance_count = 1


func rest() -> void:
	for wheel in _wheels:
		_spare_wheels.append([wheel[0], wheel[1]])
	_wheels.clear()
	for pair in _spare_wheels:
		pair[0].hide()
		pair[1].hide()
	for bite in _bites:
		_spare_bites.append(bite[0])
	_bites.clear()
	_bitten.clear()
	for node in _spare_bites:
		node.hide()
	# 预热时造的第一份留着给 1P。
	for shell: Shell in _shells.values() + _glazed.values():
		shell.node.hide()
		shell.hit = 9.0
		shell.broke = 9.0
		shell.rose = 9.0
	for who: Variant in _eggs:
		_eggs[who][0].hide()
	for who: Variant in _crowns:
		_crowns[who].node.hide()
		_crowns[who].grown = 0.0
	for toss: Toss in _tosses():
		toss.rest()
	_threads.clear()
	_worn.clear()
	_wrapped.clear()
	_pellets.visible_instance_count = 0


func present(battle: Battle, delta: float, low: Callable) -> void:
	for e: Dictionary in battle.events:
		_happen(battle, e, low)
	_spin(delta, low)
	for fighter in battle.fighters:
		_guard(fighter, false, delta, low)
		_guard(fighter, true, delta, low)
		_ready_egg(fighter, delta, low)
		_sugar(battle, fighter, delta, low)
	_chew(delta, low)
	_tails(battle, low)
	for toss: Toss in _tosses():
		toss.present(delta)


func _happen(battle: Battle, e: Dictionary, low: Callable) -> void:
	match e.kind:
		&"wheel":
			_start_wheel(battle, e, low)
		&"hit":
			if e.dealt and e.get("crit", false) and e.target is Node3D and not e.target is Fighter and e.get("owner") is Fighter and battle.triggers.held(e.owner.slot, &"jaws") != null:
				_bite(battle, e, low)
			if e.dealt and e.has("shot") and battle.shots.any(func(shot: RefCounted) -> bool: return shot.id == e.shot and shot.gift != Vector2i.ZERO):
				# 穿过一个敌人，蛋壳裂一道。
				_worn[e.shot] = _worn.get(e.shot, 0) + 1
				var at: Vector3 = e.at + Vector3.UP * 0.75
				scraps._spray(scraps.shell, at, 2, 1.5, 1.4, 0.055, 0.45, low.call(e.at).y)
				scraps._puff(at, 0.26, Color(TEA_PALE, 0.55), 0.22, Vector3.ZERO, 0.05)
		&"guard_hit":
			_struck(e.fighter, e, low)
		&"status_bite":
			# 护盾被持续伤害磨光，罩子照样碎一次。天赋“春”接住的那一跳已经另外报过了。
			if e.target is Fighter and e.soaked > 0.0 and e.target.shield <= 0.0 and not e.get("bloom", false):
				_struck(e.target, {"source": e.target.shields.struck.source, "way": e.target.facing, "bloom": false, "gone": true, "broken": true}, low)
		&"guard_full":
			_shell(e.fighter, e.source == DU).rose = 0.0
		&"primed":
			var at: Vector3 = e.fighter.global_position
			scraps._puff(at + Vector3.UP * 1.9, 0.42, Color(STEAM, 0.7), 0.6, Vector3.ZERO, 0.7)
			scraps._spray(scraps.shell, at + _across() * 0.5 + Vector3.UP * 1.8, 4, 0.9, 1.5, 0.045, 0.6, low.call(at).y)
		&"wall_bounce":
			if e.shot.gift != Vector2i.ZERO:
				_worn[e.shot.id] = _worn.get(e.shot.id, 0) + 2
			var at: Vector3 = e.wall + Vector3.UP * 0.72
			var ground: float = low.call(e.at).y
			# 磕下一大片蛋壳、几片小的，再加一摊茶渍。
			scraps.shell.throw(at, e.normal * 1.5 + Vector3.UP * 1.7, 0.13, 0.9, 0.35, ground)
			scraps._spray(scraps.shell, at, 4, 1.8, 1.4, 0.06, 0.55, ground, e.normal)
			scraps._puff(at, 0.34, Color(TEA_PALE, 0.7), 0.26, e.normal * 0.8, 0.1)
			scraps._puff(at - e.normal * 0.02, 0.24, Color(TEA, 0.65), 0.50, Vector3.ZERO, -0.12)


# --- 春卷 ---------------------------------------------------------------

func _start_wheel(battle: Battle, e: Dictionary, low: Callable) -> void:
	var pair: Array = _spare_wheels.pop_back() if not _spare_wheels.is_empty() else []
	if pair.is_empty():
		pair = [_wheels[0][0], _wheels[0][1]]
		_wheels.remove_at(0)
	_seed += 1
	_wheels.append([pair[0], pair[1], e.fighter, 0.0, atan2(e.way.z, e.way.x) + 0.9, e.radius, false])
	_tell(pair[0], {"seed": float(_seed % 17)})
	_tell(pair[1], {"seed": float(_seed % 17), "open": Ground.open_ways(battle, e.at, e.radius + 0.3)})
	scraps._ring(low.call(e.at), e.radius * 1.02, CRUST, SKIN, 0.40, 0.08)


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
		var tail := minf(turned + 0.25, WHEEL_TAIL)
		wheel[0].global_position = at
		_tell(wheel[0], {"head": head, "trail": tail, "reach": far, "gone": smoothstep(0.62, 1.0, t)})
		var half: float = wheel[5] + 0.2
		wheel[1].global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), at + Vector3.UP * 0.03)
		_tell(wheel[1], {"half_size": half, "now": head, "spin": 1.0, "swept": turned, "reach": far, "strength": 0.85 - 0.85 * smoothstep(0.6, 1.0, t)})
		if t < 0.62:
			# 皮梢一路掉酥。
			var tip := Vector3(cos(head), 0, sin(head))
			scraps._spray(flakes, at + tip * far * 0.95 + Vector3.UP * 0.8, 1, 1.7, 1.4, 0.085, 0.7, at.y, tip)
		elif not wheel[6]:
			# 转完了，整张皮顺着这一圈碎开。
			wheel[6] = true
			for k in 16:
				var u := (k + 0.5) / 16.0
				var way := Vector3(cos(head + u * tail), 0, sin(head + u * tail))
				scraps._spray(flakes, at + way * far * lerpf(1.0, 0.72, u) + Vector3.UP * 0.75, 1, 1.5, 1.2, lerpf(0.14, 0.07, u), 0.8, at.y, way)


# --- 锅盔护罩 -----------------------------------------------------------

func _make_shell(glazed := false) -> Shell:
	var shell := Shell.new()
	shell.node = _sheet(Shapes.plates(), GUARD, AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6)))
	shell.node.material_override.render_priority = 2
	if glazed:
		_tell(shell.node, GLAZE)
	return shell


func _shell(fighter: Fighter, glazed := false) -> Shell:
	var all := _glazed if glazed else _shells
	if not all.has(fighter):
		all[fighter] = all[null] if all.has(null) else _make_shell(glazed)
		all.erase(null)
		_tell(all[fighter].node, {"crack": 0.0, "hit": 0.0, "rise": 0.0})
	return all[fighter]


## 归这个罩子管的护盾还剩多少。
static func _behind(fighter: Fighter, glazed: bool) -> float:
	var layer: RefCounted = fighter.shields.of(DU)
	var du: float = layer.left if layer != null else 0.0
	return du if glazed else maxf(fighter.shield - du, 0.0)


## 护盾挨了一下：挨的那个罩子亮几片，空了就碎；另一个罩子跟着空了也碎。e 是 guard_hit 里的那几项。
## bloom 是花瓣接住了，罩子由 talent_fx.gd 换成花瓣。空没空只信规则报的：没有敌人时护盾当步就开始回，这里再去量已经不是 0。
func _struck(fighter: Fighter, e: Dictionary, low: Callable) -> void:
	var way: Vector3 = e.way.normalized()
	for glazed: bool in [false, true]:
		var mine: bool = (e.source == DU) == glazed
		var gone: bool = e.broken or (mine and glazed and e.gone) or _behind(fighter, glazed) <= 0.0
		if not mine and (not gone or not (_glazed if glazed else _shells).has(fighter) or _shell(fighter, glazed).left <= 0.0):
			continue
		var shell := _shell(fighter, glazed)
		shell.rose = 9.0 if gone else shell.rose
		if gone and e.bloom:
			shell.hit = 9.0
		elif gone and shell.broke > 0.0:
			_shatter(fighter, shell, glazed, way, low)
		elif not gone:
			_chip(fighter, shell, glazed, way, low)


func _chip(fighter: Fighter, shell: Shell, glazed: bool, way: Vector3, low: Callable) -> void:
	var at: Vector3 = low.call(fighter.global_position)
	var side := at + way * 0.78 + Vector3.UP * 0.95
	_aim(shell, way)
	shell.hit = 0.0
	if glazed:
		scraps._spray(shards, side, 6, 1.7, 1.9, 0.062, 0.6, at.y, way)
		return
	scraps._spray(scraps.crust, side, 5, 1.6, 1.7, 0.070, 0.6, at.y, way)
	scraps._spray(scraps.sesame, side, 7, 1.9, 2.0, 0.050, 0.6, at.y, way)


## 大块由罩子自己飞，这里只补碎渣：都朝挨打的反方向去，地上一圈面粉或瓷粉。
func _shatter(fighter: Fighter, shell: Shell, glazed: bool, way: Vector3, low: Callable) -> void:
	var at: Vector3 = low.call(fighter.global_position)
	var side := at + way * 0.78 + Vector3.UP * 0.95
	var away := -way
	_aim(shell, way)
	shell.hit = 0.0
	shell.broke = 0.0
	if glazed:
		scraps._spray(shards, at + Vector3.UP * 1.0, 22, 3.4, 2.7, 0.105, 0.95, at.y, away)
		scraps._spray(shards, side, 6, 1.6, 1.8, 0.07, 0.7, at.y, way)
	else:
		scraps._spray(scraps.crust, at + Vector3.UP * 1.0, 20, 3.4, 2.6, 0.12, 0.95, at.y, away)
		scraps._spray(scraps.sesame, at + Vector3.UP * 1.2, 20, 3.0, 3.0, 0.058, 0.9, at.y, away)
		scraps._spray(scraps.crust, side, 6, 1.6, 1.8, 0.07, 0.7, at.y, way)
	for i in 4:
		scraps._puff(at + Vector3.UP * (0.4 + 0.3 * i), 0.80, Color(CELADON if glazed else Scraps.FLOUR, 0.50), 0.55, away.rotated(Vector3.UP, 0.7 * (i - 1.5)) * 1.7, 0.25)


func _aim(shell: Shell, way: Vector3) -> void:
	var local := _to_lens().inverse() * way
	_tell(shell.node, {"way": Vector2(local.x, local.z)})


## 绕竖轴转到正对镜头。
func _to_lens() -> Basis:
	var camera := get_viewport().get_camera_3d()
	return Basis(Vector3.UP, atan2(camera.global_basis.z.x, camera.global_basis.z.z)) if camera != null else Basis.IDENTITY


func _across() -> Vector3:
	return _to_lens().x


## 平时完全看不见：只有挨打、碎掉、攒满的那一会儿画。还剩多少看血条上的护盾。
func _guard(fighter: Fighter, glazed: bool, delta: float, low: Callable) -> void:
	var now := _behind(fighter, glazed)
	if now <= 0.0 and not (_glazed if glazed else _shells).has(fighter):
		return
	var shell := _shell(fighter, glazed)
	# 刚拿到手、重开补满，也拼一次。
	if now - shell.left > 4.0:
		shell.rose = 0.0
	shell.left = now
	var hit := maxf(1.0 - shell.hit / HIT_SECONDS, 0.0)
	var crack := shell.broke / BREAK_SECONDS if shell.broke < BREAK_SECONDS else 0.0
	var rise := shell.rose / RISE_SECONDS if shell.rose < RISE_SECONDS and crack == 0.0 else 0.0
	shell.node.visible = (hit > 0.0 or crack > 0.0 or rise > 0.0) and (fighter.alive() or crack > 0.0)
	if shell.node.visible:
		shell.node.global_transform = Transform3D(_to_lens(), low.call(fighter.global_position))
		_tell(shell.node, {"hit": hit if crack == 0.0 else 0.0, "rise": rise, "crack": crack})
	shell.hit += delta
	shell.broke += delta
	shell.rose += delta


# --- 茶叶蛋 -------------------------------------------------------------

func _make_egg() -> MeshInstance3D:
	return _sheet(Models.ball(1.0), EGG, AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0))


## 攒好了：一颗小茶叶蛋悬在头边，弹打出去就没了。
func _ready_egg(fighter: Fighter, delta: float, low: Callable) -> void:
	var on := not fighter.primed.is_empty() and fighter.alive()
	if not on and not _eggs.has(fighter):
		return
	if not _eggs.has(fighter):
		_eggs[fighter] = _eggs[null] if _eggs.has(null) else [_make_egg(), 0.0]
		_eggs[fighter][1] = 0.0
		_eggs.erase(null)
		_tell(_eggs[fighter][0], {"worn": 0.28})
	var egg: Array = _eggs[fighter]
	var before: float = egg[1]
	egg[1] = move_toward(before, 1.0 if on else 0.0, delta * (5.0 if on else 9.0))
	egg[0].visible = egg[1] > 0.0
	if not egg[0].visible:
		return
	var time: float = fighter.battle.ticks / 60.0
	var pop: float = egg[1] * (1.0 + 0.5 * sin(egg[1] * PI))
	var at: Vector3 = low.call(fighter.global_position) + _across() * 0.50 + Vector3.UP * (1.85 + 0.05 * sin(time * 4.0))
	egg[0].global_transform = Transform3D(Basis(Vector3.UP, time * 2.4) * Basis(Vector3.RIGHT, 0.35) * Basis.from_scale(Vector3(0.115, 0.15, 0.115) * maxf(pop, 0.01)), at)


## 这颗弹这会儿是不是裹在蛋里。裹着的时候原来的样子不画，免得从壳里戳出来。
func wraps(shot: RefCounted) -> bool:
	return shot.gift != Vector2i.ZERO and shot.team == &"crew" and not shot.def.self_destructs() and (_wrapped.has(shot.id) or _wrapped.size() < PELLETS)


## 强化过的弹裹成一颗颗滚着飞的小茶叶蛋，后面拖一道茶汤；穿过敌人、磕过墙的，壳上的纹越来越多。
## 自爆弹自己用不上加成，只拖痕，炸出来的小粒才裹。
func _tails(battle: Battle, low: Callable) -> void:
	var before := _threads
	_threads = {}
	_wrapped.clear()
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
			_pellets.set_instance_custom_data(count, Color(minf(0.22 + 0.20 * _worn.get(shot.id, 0), 1.0), 0.0, 0.0))
			_wrapped[shot.id] = true
			count += 1
	_pellets.visible_instance_count = count
	for id: int in _worn.keys():
		if not _threads.has([&"tea", id]):
			_worn.erase(id)


# --- 尖牙夹 -------------------------------------------------------------

func _bite(battle: Battle, e: Dictionary, low: Callable) -> void:
	if battle.ticks - _bitten.get(e.target.get_instance_id(), -100) < BITE_GAP:
		return
	_bitten[e.target.get_instance_id()] = battle.ticks
	var node: MeshInstance3D = _spare_bites.pop_back() if not _spare_bites.is_empty() else null
	if node == null:
		node = _bites[0][0]
		_bites.remove_at(0)
	_seed += 1
	var size := clampf(e.target.radius() * 1.75, 0.72, 1.6)
	var high := clampf(0.55 + e.target.radius() * 0.35, 0.6, 1.1)
	_tell(node, {"seed": float(_seed % 11)})
	_bites.append([node, 0.0, e.target, high, size, low.call(e.at), false])


func _chew(delta: float, low: Callable) -> void:
	for i in range(_bites.size() - 1, -1, -1):
		var bite := _bites[i]
		if bite[1] >= BITE_SECONDS:
			bite[0].hide()
			_spare_bites.append(bite[0])
			_bites.remove_at(i)
			continue
		if is_instance_valid(bite[2]):
			bite[5] = low.call(bite[2].global_position)
		var lens := _to_lens()
		var at: Vector3 = bite[5] + Vector3.UP * bite[3] + lens.z * 0.35
		# 顺着镜头的俯角微微仰起来，两排牙都看得见。
		bite[0].global_transform = Transform3D(lens * Basis(Vector3.RIGHT, -0.22) * Basis.from_scale(Vector3.ONE * bite[4]), at)
		bite[0].show()
		_tell(bite[0], {"age": bite[1] / BITE_SECONDS})
		if not bite[6] and bite[1] >= BITE_SECONDS * 0.27:
			# 合上的那一下崩出辣油和馍渣。
			bite[6] = true
			scraps._spray(oil, at, 9, 2.2, 2.0, 0.050 * bite[4], 0.6, bite[5].y)
			scraps._spray(scraps.crumb, at, 7, 1.8, 2.1, 0.075 * bite[4], 0.7, bite[5].y)
		bite[1] += delta


# --- 三角冠 -------------------------------------------------------------

func _make_crown() -> Sugar:
	var sugar := Sugar.new()
	sugar.node = _sheet(Shapes.crown(), CROWN, AABB(Vector3(-0.4, -0.4, -0.4), Vector3(0.8, 0.8, 0.8)))
	return sugar


## 血量低到哪一档，头顶就凝出多大的冠。数照道具自己写的那两条线。
func _sugar(battle: Battle, fighter: Fighter, delta: float, low: Callable) -> void:
	var held: RefCounted = battle.triggers.held(fighter.slot, &"crown")
	var level := 0
	if held != null and fighter.alive():
		var part := fighter.hp / fighter.max_hp
		for line: float in held.rule.hp_below:
			level += 1 if part < line else 0
	if level == 0 and not _crowns.has(fighter):
		return
	if not _crowns.has(fighter):
		_crowns[fighter] = _crowns[null] if _crowns.has(null) else _make_crown()
		_crowns.erase(null)
	var sugar: Sugar = _crowns[fighter]
	var before := sugar.grown
	sugar.grown = move_toward(sugar.grown, 1.0 if level > 0 else 0.0, delta * (3.2 if level > 0 else 1.9))
	sugar.fury = move_toward(sugar.fury, 1.0 if level > 1 else 0.0, delta * 2.6)
	sugar.clock += delta
	sugar.node.visible = sugar.grown > 0.0 and fighter.alive()
	if not sugar.node.visible:
		return
	var ground: Vector3 = low.call(fighter.global_position)
	var at := ground + Vector3.UP * 1.76
	var tilt := Basis.IDENTITY
	if fighter.slot < actors.size() and is_instance_valid(actors[fighter.slot]):
		var pose: RefCounted = actors[fighter.slot].performer.pose
		at = pose.chest.origin + pose.chest.basis.y * 0.20 + pose.head.y * 0.46
		tilt = Basis(Quaternion(Vector3.UP, pose.head.y.normalized()))
	sugar.node.global_transform = Transform3D(tilt * Basis(Vector3.UP, sugar.clock * 0.35), at + Vector3.UP * 0.012 * sin(sugar.clock * 2.6))
	_tell(sugar.node, {"grown": 1.0 - pow(1.0 - sugar.grown, 2.0) * cos(sugar.grown * 5.0) if level > 0 else sugar.grown, "fury": sugar.fury, "clock": sugar.clock})
	_seed += 1
	if level > 1 and _seed % 34 == 0 or level == 0 and before > 0.0 and _seed % 5 == 0:
		# 血更少时糖浆往下滴；回血以后整圈化掉。
		var way := Vector3.RIGHT.rotated(Vector3.UP, _seed * 2.4)
		syrup.throw(at + way * 0.17, way * 0.12, 0.042, 0.9, 0.3, ground.y)
