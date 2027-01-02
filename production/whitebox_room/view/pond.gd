extends RefCounted
## 所有水面的登记处。场地把自己的水登记进来，特效只管说“这里有东西落水”“这里开一丛花”，
## 是哪片水、怎么荡、多高，都由登记的那片水自己答。一片也没有时，下面的函数什么也不做，各特效照旧。
## 新主题怎么登记，见 README 的“新主题怎么登记水体”。

const Body = preload("water_body.gd")
## 平面反射和它用的两个专用层，全项目是同一份。
const Mirror = preload("../../morning_room/view/mirror.gd")

static var _bodies: Array[Body] = []
## 开花的画法，全场一份，由 effects_view.gd 带进来。
static var garden: Node3D

## 整片场地都是镜面的那一处。写进来就按老规矩登记，写 null 就注销。
static var water: Node:
	get:
		var body := _whole()
		return body.owner if body != null else null
	set(node):
		for body in _bodies.duplicate():
			if body.whole:
				drop(body)
		if node != null:
			var body := Body.new(node)
			body.whole = true
			body.covers = func(_at: Vector3) -> float: return 1.0
			for word: String in ["ripple", "hush", "dress"]:
				var own := "splash" if word == "ripple" else word
				if node.has_method(own):
					body.set(word, Callable(node, own))
			add(body)


# --- 登记 ---------------------------------------------------------------

static func add(body: Body) -> Body:
	_bodies.append(body)
	if not body.owner.tree_exiting.is_connected(_left.bind(body.owner)):
		body.owner.tree_exiting.connect(_left.bind(body.owner), CONNECT_ONE_SHOT)
	return body


static func drop(body: Body) -> void:
	_bodies.erase(body)
	if is_instance_valid(garden):
		garden.uproot(body)


## 换房、换层、离开场景：主人走了，它名下的水一起注销。
static func _left(owner: Node) -> void:
	for body in _bodies.duplicate():
		if body.owner == owner:
			drop(body)


## 现在登记着哪几片。
static func bodies() -> Array[Body]:
	return _bodies.filter(func(body: Body) -> bool: return body.alive())


# --- 问 -----------------------------------------------------------------

## at 这一点的水，没有就是 null。叠在一起时取先登记的。
static func at(spot: Vector3) -> Body:
	for body in _bodies:
		if body.alive() and body.depth_at(spot) > 0.0:
			return body
	return null


static func _whole() -> Body:
	for body in _bodies:
		if body.whole and body.alive():
			return body
	return null


## 脚下是不是一整片镜面水。只有薄薄一层积水的地面不算。
static func here() -> bool:
	return _whole() != null


## 这间房自己的镜像镜头，没有就是 null。
static func looking_glass() -> SubViewport:
	for body in _bodies:
		if body.alive() and is_instance_valid(body.mirror):
			return body.mirror
	return null


# --- 做 -----------------------------------------------------------------

## 有东西落在 spot。size 大约是它的半径，单位米；wait 是几秒以后才落到水面。
static func splash(spot: Vector3, size: float, wait := 0.0) -> void:
	var body := _whole()
	if body == null:
		body = at(spot)
	if body != null and body.ripple.is_valid():
		body.ripple.call(spot, size, wait)


## 让 spot 周围静下来。要一直静，就每一步都说。
static func hush(spot: Vector3, radius: float, amount := 1.0) -> void:
	for body in _bodies:
		if body.alive() and body.hush.is_valid() and body.depth_at(spot) > 0.0:
			body.hush.call(spot, radius, amount)


## 换成能照出倒影的同一种材质。kind 是着色器的名字；没有镜面水就原样不动。
static func dress(paint: ShaderMaterial, kind: StringName) -> void:
	var body := _whole()
	if body != null and body.dress.is_valid():
		body.dress.call(paint, kind)


## 在 spot 周围 reach 米内的水面上备好一片并蒂花，先不长出来。dyes 是同一枝上两朵各自的颜色。
## share 是最多占全场几成位子，几片同时要开时各分一份。返回这一片的编号，交给 sweep；附近没有水就返回 0。
static func sow(spot: Vector3, reach: float, dyes: Array[Color], seed_value: int, share := 1.0) -> int:
	return garden.sow(spot, reach, dyes, seed_value, share) if is_instance_valid(garden) and not _bodies.is_empty() else 0


## 一圈东西从 sow 的正中往外扫到了 radius：扫过的地方，每枝上的第 side 朵开出来。
static func sweep(bed: int, side: int, radius: float) -> void:
	if bed > 0 and is_instance_valid(garden):
		garden.sweep(bed, side, radius)


## 就在 spot 开一枝。那里不是水就什么也不做，返回有没有开成。
static func bloom(spot: Vector3, dyes: Array[Color], size := 1.0) -> bool:
	return garden.bloom(spot, dyes, size) if is_instance_valid(garden) else false
