extends RefCounted
## 灯箱海报：一块发光的底、斜切的色块、一件立体的招牌菜和一行字。每种只拼一次网格。
## 局部坐标：原点在海报下沿正中，+z 朝向看的人。

const Forge = preload("forge.gd")
const Coat = preload("coat.gd")
const Shops = preload("shops.gd")
## 竖版、横版的宽和高。
const TALL := Vector2(1.7, 2.3)
const LONG := Vector2(3.0, 1.15)
const LINES := ["现做现卖", "第二杯半价", "今日新品", "趁热吃", "买一送一"]

static var _made := {}


static func mesh(brand: int, upright: bool) -> ArrayMesh:
	var key := [brand, upright]
	if not _made.has(key):
		var forge := Forge.new()
		_build(forge, brand, TALL if upright else LONG, upright)
		_made[key] = forge.mesh()
	return _made[key]


static func forget() -> void:
	_made.clear()


static func _build(f: Forge, brand: int, size: Vector2, upright: bool) -> void:
	var neon: Color = Shops.BRANDS[brand][1]
	var deep: Color = Shops.BRANDS[brand][2]
	var flat := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	f.box(flat.call(0, 0, 0.05), Vector3(size.x, size.y, 0.10), Coat.steel, 0.02)
	var w := size.x - 0.10
	var h := size.y - 0.10
	# 发光板只做露在边框外的一层，埋在边框里的部分虚化时会透出来。
	f.box(flat.call(0, 0.05, 0.1075), Vector3(w, h, 0.015), Coat.lamp(neon.lerp(Color.WHITE, 0.30), 1.15))
	# 斜切的深色块，占下面一角。
	var z := 0.118
	var low := 0.05
	if upright:
		f.face([Vector3(-w * 0.5, low, z), Vector3(w * 0.5, low, z), Vector3(w * 0.5, low + h * 0.42, z), Vector3(-w * 0.5, low + h * 0.24, z)], Vector3.BACK, Coat.lamp(deep, 0.9))
		f.face([Vector3(-w * 0.5, low + h * 0.24, z), Vector3(w * 0.5, low + h * 0.42, z), Vector3(w * 0.5, low + h * 0.455, z), Vector3(-w * 0.5, low + h * 0.275, z)], Vector3.BACK, Coat.lamp(Color.WHITE, 1.8))
		_dish(f, brand, Vector3(0.0, low + h * 0.33, 0.13), h * 0.46)
		f.words(LINES[brand], 0.23, flat.call(0, low + h * 0.115, z + 0.01), Coat.lamp(Color.WHITE, 2.0), Coat.white, 0.02)
		f.words(Shops.BRANDS[brand][0], 0.34, flat.call(0, low + h * 0.90, z + 0.01), Coat.lamp(deep, 0.35), Coat.white, 0.02)
	else:
		f.face([Vector3(-w * 0.5, low, z), Vector3(w * 0.02, low, z), Vector3(w * 0.14, low + h, z), Vector3(-w * 0.5, low + h, z)], Vector3.BACK, Coat.lamp(deep, 0.9))
		f.words(LINES[brand], 0.27, flat.call(-w * 0.22, low + h * 0.62, z + 0.01), Coat.lamp(Color.WHITE, 2.0), Coat.white, 0.02)
		f.words(Shops.BRANDS[brand][0], 0.24, flat.call(-w * 0.22, low + h * 0.27, z + 0.01), Coat.lamp(neon.lerp(Color.WHITE, 0.4), 2.0), Coat.white, 0.02)
		_dish(f, brand, Vector3(w * 0.31, low + h * 0.12, 0.13), h * 0.76)


## 压扁贴在海报上的招牌菜。
static func _dish(f: Forge, brand: int, at: Vector3, tall: float) -> void:
	Shops._sample(f, brand, Transform3D(Basis.from_scale(Vector3(1, 1, 0.35)), at), tall)
