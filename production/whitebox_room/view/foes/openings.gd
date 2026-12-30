extends Node3D
## 召唤小青团的占位画面：结晶碎从花生之心撒进水里，那几处冒涟漪，小青团就从那里出来。从哪几处冒读规则里的 spots。

const Models = preload("../models.gd")
const Ground = preload("../ground.gd")
const Crystal = preload("crystal.gd")
const SPOT = preload("water_spot.gdshader")

const DT := 1.0 / 60.0
const HALF := 1.0
const WIDE := 0.7
const FADE := 12
## 结晶碎飞多久、一处撒几粒、多大。
const TOSS := 22
const CRUMBS := 4
const CRUMB := 0.11

var _pools: Array[MeshInstance3D] = []
var _crumbs: Array[MeshInstance3D] = []
var _spots: Array[Vector3] = []
var _from := Vector3.ZERO
var _age := 0
var _left := 0
var _beat := 0.0


func _init() -> void:
	top_level = true


## from 是花生之心现在在哪，场地坐标。
func present(spots: Array[Vector3], from: Vector3) -> void:
	if spots.is_empty() and _left == 0:
		return
	_beat += DT
	if not spots.is_empty():
		if _spots != spots:
			_spots = spots.duplicate()
			_from = from
			_age = 0
		_left = FADE
	else:
		_left -= 1
	_age += 1
	_stock(_spots.size())
	for i in _pools.size():
		var on := i < _spots.size() and _left > 0
		_pools[i].visible = on
		if on:
			_pools[i].global_transform = Transform3D(Basis.from_scale(Vector3(HALF * 2.0, 1, HALF * 2.0)), _spots[i] + Vector3.UP * 0.03)
			for pair: Array in [["radius", WIDE], ["half_size", HALF], ["nut", 0.0], ["ring", 0.0], ["ripe", 0.0], ["beat", _beat], ["strength", smoothstep(0.0, 1.0, _age / 10.0) * _left / FADE]]:
				_pools[i].material_override.set_shader_parameter(pair[0], pair[1])
	for i in _crumbs.size():
		var t := float(_age - (i % CRUMBS) * 2) / TOSS
		_crumbs[i].visible = i / CRUMBS < _spots.size() and t > 0.0 and t < 1.0
		if _crumbs[i].visible:
			var land := _spots[i / CRUMBS] + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.3
			_crumbs[i].global_transform = Transform3D(Basis(Vector3(1, 0.5, 0.2).normalized(), _age * 0.4 + i) * Basis.from_scale(Vector3.ONE * CRUMB / Crystal.WIDE), _from.lerp(land, t) + Vector3.UP * 5.0 * t * (1.0 - t))


func show_off() -> void:
	_stock(1)
	for node: MeshInstance3D in _pools + _crumbs:
		node.show()


func _stock(count: int) -> void:
	while _pools.size() < count:
		var pool := Ground.plane(SPOT)
		add_child(pool)
		_pools.append(pool)
		for i in CRUMBS:
			var crumb := Models.part(Crystal.mesh(), Crystal.skin())
			crumb.hide()
			add_child(crumb)
			_crumbs.append(crumb)
