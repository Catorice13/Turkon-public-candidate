extends RefCounted
## 地面的登记处：哪里是能走的浅水，哪里着着火。场地把自己的登记进来，规则来问。
## 画面的 pond.gd 拿的是同一块 Zone 的 covers，范围只写一遍。主人离开场景树，它名下的自动注销。
## 人和敌人走不走得过去不归这里管：水道照旧由碰撞和 foes/footing.gd 定。

const SHALLOWS := &"shallows"
## 先留着登记的口子，还没有哪个场地会着火。
const FIRE := &"fire"

class Zone:
	## 这块地属于谁。
	var owner: Node
	var kind: StringName
	## 给世界坐标，返回离边多少米，正的在里面。只分得清是不是，就返回 1 和 -1。
	var covers: Callable

	func alive() -> bool:
		return is_instance_valid(owner) and owner.is_inside_tree()

static var _zones: Array[Zone] = []


static func lay(owner: Node, kind: StringName, covers: Callable) -> Zone:
	var zone := Zone.new()
	zone.owner = owner
	zone.kind = kind
	zone.covers = covers
	_zones.append(zone)
	var bye := _left.bind(owner)
	if not owner.tree_exiting.is_connected(bye):
		owner.tree_exiting.connect(bye, CONNECT_ONE_SHOT)
	return zone


static func drop(zone: Zone) -> void:
	_zones.erase(zone)


static func inside(kind: StringName, at: Vector3) -> bool:
	for zone in _zones:
		if zone.kind == kind and zone.alive() and zone.covers.call(at) > 0.0:
			return true
	return false


## 现在登记着哪几块。
static func zones(kind: StringName) -> Array[Zone]:
	return _zones.filter(func(zone: Zone) -> bool: return zone.kind == kind and zone.alive())


static func _left(owner: Node) -> void:
	_zones = _zones.filter(func(zone: Zone) -> bool: return zone.owner != owner)
