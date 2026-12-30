extends RefCounted
## 脚下是不是一整片镜面水。白盒房里没有，下面几个函数什么也不做，各特效照旧。
## 首领房开场时把自己的水面放进 water，离开时清掉；特效只管说“这里有东西落水”，涟漪怎么荡由水面自己画。

static var water: Node = null


## 有东西落在 at。size 大约是它的半径，单位米；wait 是几秒以后才落到水面。
static func splash(at: Vector3, size: float, wait := 0.0) -> void:
	if is_instance_valid(water):
		water.splash(at, size, wait)


static func here() -> bool:
	return is_instance_valid(water)


## 换成能照出倒影的同一种材质。kind 是着色器的名字；没有镜面水就原样不动。
static func dress(paint: ShaderMaterial, kind: StringName) -> void:
	if is_instance_valid(water):
		water.dress(paint, kind)
