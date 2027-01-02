extends RefCounted
## 站位和路线的几个几何问题：这里站不站得下、中间有没有高墙、挡路的是不是水道。
## 墙和栏杆的碰撞盒都有 3 米高；摊位、石磨、缆石不到 1 米；水道正好 1 米。

const WALL := 1
## 从这个高度看过去，只有墙和栏杆挡得住，摊位和水道都在下面。
const OVER := Vector3(0.0, 1.5, 0.0)
const WATER_TOP := Vector2(0.96, 1.04)


## 从 from 到 to 之间碰到的墙或栏杆。没有就是空的。
static func fence(battle: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var ray := PhysicsRayQueryParameters3D.create(from + OVER, to + OVER, WALL)
	return battle.get_world_3d().direct_space_state.intersect_ray(ray)


## 这一处碰到的是不是水道。hit 是射线查询的结果。
static func is_channel(hit: Dictionary) -> bool:
	var body := hit.get("collider") as CollisionObject3D
	if body == null:
		return false
	var holder := body.shape_find_owner(hit.shape)
	var box := body.shape_owner_get_shape(holder, 0) as BoxShape3D
	if box == null:
		return false
	var top: float = body.global_position.y + body.shape_owner_get_transform(holder).origin.y + box.size.y * 0.5
	return top >= WATER_TOP.x and top <= WATER_TOP.y


## 半径 radius 的身子站在 at，会不会卡进墙、栏杆、摊位或水道里。
static func stands(battle: Node3D, at: Vector3, radius: float) -> bool:
	return _empty(battle, at, radius, 0.45)


## 只看墙和栏杆：从摊位、水道底下过的时候，这里挤不挤得下。
static func inside(battle: Node3D, at: Vector3, radius: float) -> bool:
	return _empty(battle, at, radius, OVER.y + 0.25)


static func _empty(battle: Node3D, at: Vector3, radius: float, height: float) -> bool:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 0.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = WALL
	query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, height, at.z))
	return battle.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## 离 wish 最近、站得下、中间又没隔着墙或栏杆的地方。far 米以内都找不到就返回 spare。
static func nearest(battle: Node3D, wish: Vector3, radius: float, far: float, spare: Vector3) -> Vector3:
	if stands(battle, wish, radius):
		return wish
	var reach := 0.25
	while reach <= far:
		var turns := maxi(ceili(TAU * reach / 0.45), 8)
		for i in turns:
			var at := wish + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / turns) * reach
			if stands(battle, at, radius) and fence(battle, wish, at).is_empty():
				return at
		reach += 0.25
	return spare
