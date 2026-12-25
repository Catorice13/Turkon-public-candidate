extends RefCounted
## 一帧身体姿势，世界坐标，朝向以 -Z 为前。索引 0 是左侧，1 是右侧。
## 角色的“皮肤”（骨骼模型或占位木偶）只负责把它套上去。

var hips := Transform3D.IDENTITY
var chest := Transform3D.IDENTITY
var head := Basis.IDENTITY
var hip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var knee: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var sole: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var shoulder: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var elbow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var wrist: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


## 两段肢体求解：返回中间关节，并把够不着的末端收回来。
static func bend(from: Vector3, to: Vector3, upper: float, lower: float, hint: Vector3) -> PackedVector3Array:
	var away := to - from
	var reach := clampf(away.length(), absf(upper - lower) + 0.01, upper + lower - 0.004)
	var direction := away.normalized() if away.length() > 0.001 else Vector3.DOWN
	var along := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	var side := hint - direction * hint.dot(direction)
	side = side.normalized() if side.length() > 0.001 else direction.cross(Vector3.RIGHT).normalized()
	var middle := from + direction * along + side * sqrt(maxf(upper * upper - along * along, 0.0))
	return PackedVector3Array([middle, from + direction * reach])
