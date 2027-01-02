extends Node3D
## 天赋里需要让人看出“它生效了”的几样：春的花瓣、休的热气、财多跳出来的那一枚、开洒下来的一把。
## 杜的青瓷护罩和锅盔护罩是同一套做法，在 item_fx.gd；别的天赋只亮印章，见 talent_seals.gd。
## 只看规则里发生了什么，不改规则。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const Models = preload("models.gd")
const Scraps = preload("scraps.gd")
const Toss = preload("toss.gd")
const Shapes = preload("early/shapes.gd")
const PETALS = preload("petals.gdshader")
const STEAM = preload("steam.gdshader")

const BLOOMS := 4
const BLOOM_SECONDS := 1.3
const BLUSH := Color("d98f9c")
const PALE := Color("f8ece6")
## 热气冒出来、自己收掉、被打断散开各要几秒。
const STEAM_IN := 0.8
const STEAM_OUT := 0.6
const SCATTER := 0.45
## “开”那一把洒多少枚，一步一枚。
const SHOWER := 34

## 一名玩家身边的热气。
class Warmth:
	var node: MeshInstance3D
	var strength := 0.0
	var clock := 0.0
	## 被打断后过了几秒，超过 SCATTER 就是没在散。
	var scattered := 9.0


var scraps: Scraps
## 正开着的：[节点, 过了几秒]。
var _blooms: Array[Array] = []
var _spare: Array[MeshInstance3D] = []
## 谁头上还要洒几枚。
var _showers := {}
var _warm := {}
var coins := Toss.new(_disc(), 150, {"pale": Color("e6bf5e"), "dark": Color("a8742a"), "spin": 11.0, "bounce": 0.42, "roughness": 0.34, "glow": 0.10})


func _init(shared: Scraps) -> void:
	scraps = shared
	add_child(coins)
	for i in BLOOMS:
		var paint := ShaderMaterial.new()
		paint.shader = PETALS
		paint.set_shader_parameter("life", BLOOM_SECONDS)
		paint.render_priority = 2
		var node := Models.part(Shapes.petals(), paint)
		node.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		_spare.append(node)


static func _disc() -> Mesh:
	var out := CylinderMesh.new()
	out.top_radius = 0.47
	out.bottom_radius = 0.5
	out.height = 0.13
	out.radial_segments = 16
	out.rings = 1
	return out


## 预热用：每样都露一次面。
func show_off(at: Vector3) -> void:
	_spare[0].global_position = at
	_spare[0].material_override.set_shader_parameter("age", 0.3)
	_spare[0].show()
	var warmth := _make_warmth()
	warmth.node.global_position = at
	warmth.node.material_override.set_shader_parameter("strength", 1.0)
	warmth.node.show()
	_warm[null] = warmth
	coins.ring(at + Vector3.UP * 0.4, 0.2, 3, 0.2, 0.4, 0.2, 9.0)
	coins.present(1.0 / 60.0)


func rest() -> void:
	for bloom in _blooms:
		_spare.append(bloom[0])
	_blooms.clear()
	for node in _spare:
		node.hide()
	_showers.clear()
	for warmth: Warmth in _warm.values():
		warmth.node.hide()
		warmth.strength = 0.0
		warmth.scattered = 9.0
	coins.rest()


func present(battle: Battle, delta: float, low: Callable) -> void:
	for e: Dictionary in battle.events:
		_happen(e, low)
	for bloom: Array in _blooms.duplicate():
		bloom[1] += delta
		bloom[0].material_override.set_shader_parameter("age", bloom[1])
		if bloom[1] >= BLOOM_SECONDS:
			bloom[0].hide()
			_blooms.erase(bloom)
			_spare.append(bloom[0])
	for fighter in battle.fighters:
		_breathe(fighter, delta, low)
	_shower(low)
	coins.present(delta)


func _happen(e: Dictionary, low: Callable) -> void:
	match e.kind:
		&"guard_hit":
			if e.bloom:
				_open(low.call(e.fighter.global_position), e.way)
		&"rest_broken":
			if _warm.has(e.fighter):
				_warm[e.fighter].scattered = 0.0
		&"lucky_coin":
			var at: Vector3 = low.call(e.at)
			for i in mini(e.amount, 6):
				var way := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i + 1.3 * coins.odd(i))
				coins.throw(at + Vector3.UP * 1.5, way * (0.9 + 0.5 * coins.odd(i + 3)) + Vector3.UP * (4.0 + 0.5 * i), 0.24, 1.35, 0.1, at.y)
			scraps._puff(at + Vector3.UP * 1.6, 0.30, Color("f3dfa0", 0.55), 0.24, Vector3.ZERO, 0.3)
		&"gold":
			if e.get("endowed", false):
				_showers[e.fighter] = SHOWER


func _open(at: Vector3, way: Vector3) -> void:
	# 都在用就拿最早开的那朵。
	if _spare.is_empty():
		_spare.append(_blooms.pop_front()[0])
	var node: MeshInstance3D = _spare.pop_back()
	node.global_transform = Transform3D(Basis.IDENTITY, at)
	var from := way.normalized()
	node.material_override.set_shader_parameter("way", Vector2(from.x, from.z))
	node.material_override.set_shader_parameter("age", 0.0)
	node.show()
	_blooms.append([node, 0.0])
	scraps._ring(at, 1.45, BLUSH, PALE, 0.5, 0.15, 0.0)
	for i in 3:
		scraps._puff(at + Vector3.UP * (0.5 + 0.4 * i), 0.62, Color(PALE, 0.45), 0.45, (-from).rotated(Vector3.UP, 0.8 * (i - 1)) * 1.4, 0.3)


func _make_warmth() -> Warmth:
	var warmth := Warmth.new()
	var paint := ShaderMaterial.new()
	paint.shader = STEAM
	paint.render_priority = 3
	warmth.node = Models.part(QuadMesh.new(), paint)
	warmth.node.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	warmth.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warmth.node.hide()
	add_child(warmth.node)
	return warmth


## 正在回血时身边的热气。回够了慢慢收，被打断当场散开。
func _breathe(fighter: Fighter, delta: float, low: Callable) -> void:
	if not fighter.recovering and not _warm.has(fighter):
		return
	if not _warm.has(fighter):
		_warm[fighter] = _warm[null] if _warm.has(null) else _make_warmth()
		_warm.erase(null)
		_warm[fighter].node.material_override.set_shader_parameter("seed", float(fighter.slot))
	var warmth: Warmth = _warm[fighter]
	if warmth.scattered < SCATTER:
		warmth.scattered += delta
		if warmth.scattered >= SCATTER:
			warmth.strength = 0.0
	else:
		warmth.strength = move_toward(warmth.strength, 1.0 if fighter.recovering else 0.0, delta / (STEAM_IN if fighter.recovering else STEAM_OUT))
	warmth.clock += delta
	warmth.node.visible = warmth.strength > 0.0
	if not warmth.node.visible:
		return
	warmth.node.global_position = low.call(fighter.global_position)
	var paint: ShaderMaterial = warmth.node.material_override
	paint.set_shader_parameter("time", warmth.clock)
	paint.set_shader_parameter("strength", warmth.strength)
	paint.set_shader_parameter("scattered", smoothstep(0.0, 1.0, warmth.scattered / SCATTER) if warmth.scattered < SCATTER else 0.0)


func _shower(low: Callable) -> void:
	for fighter: Fighter in _showers.keys():
		if not is_instance_valid(fighter):
			_showers.erase(fighter)
			continue
		var at: Vector3 = low.call(fighter.global_position)
		var k: int = _showers[fighter]
		var side := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * k)
		coins.throw(at + side * (0.15 + 0.75 * coins.odd(k)) + Vector3.UP * (2.9 + 0.5 * coins.odd(k + 3)), side * 0.55 - Vector3.UP * 0.6, 0.15 + 0.04 * coins.odd(k + 5), 1.6, coins.odd(k + 7), at.y)
		_showers[fighter] -= 1
		if _showers[fighter] <= 0:
			_showers.erase(fighter)
