extends Node3D
## 倒影照出真相：这里的东西全放在只给镜像镜头看的那一层，水面上看不见，倒影里才有。
##   水镜花生  从水底升上来，越近越清楚；水面也跟着静下来，好让人看清
##   肚子里的馅  一阶段青团的倒影里有一点花生酱色的光，血越少越亮
## 位置和时刻全部读规则，什么时候爆、伤到谁和白盒房一样。

const Battle = preload("res://combat/battle.gd")
const Mirror = preload("../../morning_room/view/mirror.gd")
const Models = preload("../../whitebox_room/view/models.gd")
const Peanut = preload("../../whitebox_room/view/foes/peanut.gd")
const SHADER = preload("truth.gdshader")
const SPOT = preload("../../whitebox_room/view/foes/water_spot.gdshader")
const VEIL = preload("veil.gdshader")
const FILLING = preload("filling_glow.gdshader")
## 花生从多深升上来，停住时、快爆时离水面多近（量到中心）。
const DEEP := 3.4
const HELD := 1.05
const BURST := 0.74
## 水面一次最多静下来几处，和 basin.gdshader 里 calm 的容量一致。
const CALMS := 8
const STILL := 1.9

## 水面哪里要静下来：x、z、半径、几成。
var calm: Array[Vector4] = []

var _nuts: Array[MeshInstance3D] = []
var _veils: Array[MeshInstance3D] = []
var _glow: MeshInstance3D
var _lit := 0.0
var _beat := 0.0


func _init() -> void:
	name = "Truth"
	calm.resize(CALMS)
	var paint := ShaderMaterial.new()
	paint.shader = FILLING
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	_glow = _keep(Models.part(sheet, paint), "Filling")
	_nut(0)


func _keep(node: MeshInstance3D, title: String) -> MeshInstance3D:
	node.name = title
	node.layers = Mirror.TWIN
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node, true)
	return node


func _nut(i: int) -> MeshInstance3D:
	while _nuts.size() <= i:
		var dim := ShaderMaterial.new()
		dim.shader = VEIL
		var sheet := QuadMesh.new()
		sheet.size = Vector2.ONE * 3.0
		_veils.append(_keep(Models.part(sheet, dim), "Veil"))
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		paint.render_priority = 1
		_nuts.append(_keep(Models.part(Peanut.mesh(), paint), "Nut"))
	return _nuts[i]


## views：敌人 → 它的画面，肚子里的光要跟着身子一起跳。
func present(battle: Battle, views: Dictionary, delta: float) -> void:
	_beat += delta
	calm.fill(Vector4.ZERO)
	var used := 0
	var lit := 0.0
	for foe: Node3D in battle.foes:
		if "spots" in foe and not foe.spots.is_empty() and views.has(foe):
			_bare(views[foe])
		if "seeds" in foe:
			for seed: RefCounted in foe.seeds:
				if seed.over():
					continue
				_rise(_nut(used), _veils[used], seed)
				if used < CALMS:
					calm[used] = Vector4(seed.at.x, seed.at.z, STILL, seed.ripe())
				used += 1
		if foe.def.id == &"qingtuan" and views.has(foe):
			var body: Node3D = views[foe].body
			var left: float = clampf(foe.hp / foe.def.max_hp, 0.0, 1.0)
			lit = lerpf(0.16, 1.0, pow(1.0 - left, 0.8))
			var big: float = foe.def.radius * lerpf(1.5, 2.1, 1.0 - left)
			_glow.transform = Transform3D(Basis.from_scale(Vector3.ONE * big), body.global_transform * (Vector3.UP * foe.def.radius * 0.78))
	for i in range(used, _nuts.size()):
		_nuts[i].hide()
		_veils[i].hide()
	_lit = move_toward(_lit, lit, delta * 1.2)
	_glow.visible = _lit > 0.01
	_glow.material_override.set_shader_parameter("amount", _lit)
	_glow.material_override.set_shader_parameter("beat", _beat * lerpf(2.2, 5.5, _lit))


## 召唤小青团时，白盒会在地上画一小片水。脚下已经是水，那片画的收掉，涟漪由 pond.gd 起。
func _bare(view: Node3D) -> void:
	for node: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
		if node.material_override is ShaderMaterial and node.material_override.shader == SPOT:
			node.material_override.set_shader_parameter("patch", 0.0)


func _rise(nut: MeshInstance3D, veil: MeshInstance3D, seed: RefCounted) -> void:
	var ripe: float = seed.ripe()
	var last := clampf(float(seed.age - seed.def.follow_ticks) / seed.def.hold_ticks, 0.0, 1.0)
	var under := lerpf(DEEP, HELD, 1.0 - pow(1.0 - ripe, 1.6))
	under = lerpf(under, BURST, last * last)
	nut.show()
	# 立着往上升，和爆开时蹿出来的那颗同一个朝向。
	nut.transform = Transform3D(Basis(Vector3.UP, 0.6 + (1.0 - ripe) * 1.8) * Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3.ONE * lerpf(0.72, 1.0, ripe)), seed.at + Vector3.UP * under)
	nut.material_override.set_shader_parameter("near", lerpf(0.10, 1.0, ripe))
	veil.show()
	veil.position = seed.at + Vector3.UP * under
	veil.material_override.set_shader_parameter("amount", 0.80 * smoothstep(0.0, 0.75, ripe))
