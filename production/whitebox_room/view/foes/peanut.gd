extends RefCounted
## 一颗两头鼓、中间细的花生，花生之心、水镜花生和召唤时撒的碎都用它。长轴朝左右，中心在原点，全长约 1.36 米。

const Models = preload("../models.gd")
const Dough = preload("dough.gd")
const LONG := 0.68
const FAT := 0.37
const SHELL := Color("c98d4a")
const CREASE := Color("9c6530")

static var _mesh: ArrayMesh


static func mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = Dough.mesh(_shape, [], [], _tint)
	return _mesh


static func skin() -> StandardMaterial3D:
	var paint := Models.paint(Color.WHITE, 0.5)
	paint.vertex_color_use_as_albedo = true
	paint.rim_enabled = true
	paint.rim = 0.3
	return paint


static func _shape(way: Vector3, _key: StringName) -> Vector3:
	var along := clampf(way.x, -1.0, 1.0)
	var thick := FAT * pow(1.0 - pow(absf(along), 2.6), 1.0 / 2.6) * (1.0 - 0.27 * exp(-pow(along / 0.30, 2.0))) * (1.0 + 0.07 * along)
	var around := Vector2(way.y, way.z)
	around = around.normalized() * thick if around.length() > 0.0001 else Vector2.ZERO
	return Vector3(along * LONG, around.x, around.y)


## 壳上一道道细纹。
static func _tint(i: int, j: int) -> Color:
	var down := PI * i / Dough.RINGS
	var turn := TAU * j / Dough.AROUND
	var way := Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn))
	return SHELL.lerp(CREASE, 0.55 * smoothstep(0.55, 1.0, sin(atan2(way.z, way.y) * 9.0)) + 0.35 * smoothstep(0.85, 1.0, sin(way.x * 16.0)))
