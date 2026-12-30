extends RefCounted
## 算粘脚地毯铺在哪里：横在人正要逃的方向上，再往一侧伸出去，把那一侧封住，另一侧留空。
## 只量空地，不碰战斗状态。铺完必须还有一条够宽的路，否则缩小；还不行就不铺。

const Goo = preload("../goo.gd")
const GooDef = preload("../data/goo_def.gd")

## 他前面就是墙的时候，依次改挡这些方向。
const TURNS: Array[float] = [0.0, 0.8, -0.8, 1.5, -1.5]
const SIZES := 3
## 找出路时每隔多少度看一次，最多偏离“正对着首领逃开”多少度。
const LOOK := 15.0
const WIDEST := 90.0
## 走路时身子贴墙要占多宽。
const BODY := 0.35


## way 是他正往哪边逃，front 是地毯落地时他会走到哪里，lean 是两侧一样空的时候先封哪边。铺不下就返回空。
static func plan(battle: Node, thrower: Vector3, prey: Vector3, way: Vector3, front: Vector3, lean: float, def: GooDef) -> Goo:
	var away := _flat(prey - thrower)
	away = away.normalized() if away.length() > 0.05 else way
	for turn in TURNS:
		var toward := way.rotated(Vector3.UP, turn)
		if turn != 0.0 and toward.dot(away) < -0.2:
			continue
		for i in SIZES:
			var size := lerpf(1.0, def.least_size, float(i) / (SIZES - 1))
			var gap := maxf(_flat(front - prey).dot(toward), 0.0) + def.margin
			var wide := def.radius * size
			# 前面放不下一整块，就换个方向挡。
			if battle.reach_to_wall(prey, toward, gap + wide * 2.0) < gap + wide * 2.0 - 0.01:
				continue
			var middle := prey + toward * (gap + wide)
			for side in _sides(battle, prey, toward, away, lean):
				var closed := toward.rotated(Vector3.UP, PI * 0.5 * side)
				var goo := Goo.new(def)
				goo.start = thrower
				goo.radius = wide
				goo.from = middle - closed * _room(battle, middle, -closed, def.lap * size, wide)
				goo.to = middle + closed * _room(battle, middle, closed, def.length * size, wide)
				if leaves_way(battle, prey, away, goo):
					return goo
	return null


## 先封哪一侧：空地小的那一侧；一样大时，封他本来就偏过去的那一侧。
static func _sides(battle: Node, prey: Vector3, toward: Vector3, away: Vector3, lean: float) -> Array[float]:
	var left: float = battle.reach_to_wall(prey, toward.rotated(Vector3.UP, PI * 0.35), 9.0)
	var right: float = battle.reach_to_wall(prey, toward.rotated(Vector3.UP, -PI * 0.35), 9.0)
	var first := signf(lean) if lean != 0.0 else 1.0
	if absf(left - right) > 0.5:
		first = 1.0 if left < right else -1.0
	elif absf(away.signed_angle_to(toward, Vector3.UP)) > 0.1:
		first = signf(away.signed_angle_to(toward, Vector3.UP))
	return [first, -first]


## 往 way 那边最多伸 length，圆头不伸进墙里。
static func _room(battle: Node, at: Vector3, way: Vector3, length: float, wide: float) -> float:
	return clampf(battle.reach_to_wall(at, way, length + wide) - wide, 0.0, length)


## 铺了这一块以后，从 prey 出发还有没有一条直路：不踩地毯、不碰墙、不往首领那边去。
static func leaves_way(battle: Node, prey: Vector3, away: Vector3, goo: Goo) -> bool:
	for k in range(0, int(WIDEST / LOOK) + 1):
		for sign: float in ([1.0] if k == 0 else [1.0, -1.0]):
			if _lane_open(battle, prey, away.rotated(Vector3.UP, deg_to_rad(k * LOOK) * sign), goo):
				return true
	return false


## 路可以正对着他，也可以偏在他左边或右边，贴墙时才不会误判。
static func _lane_open(battle: Node, prey: Vector3, way: Vector3, goo: Goo) -> bool:
	var width := goo.def.path_width
	var long := goo.def.path_length
	var across := way.cross(Vector3.UP)
	for shift: float in [0.0, width * 0.5 - BODY, BODY - width * 0.5]:
		var middle := prey + across * shift
		# 路从他脚下往外算，不算他身后那半圈。
		var near := Geometry3D.get_closest_points_between_segments(middle + way * width * 0.5, middle + way * long, goo.from, goo.to)
		if near[0].distance_to(near[1]) < width * 0.5 + goo.radius:
			continue
		var clear := true
		for off: float in [-0.5, 0.0, 0.5]:
			var edge := shift + width * off
			var side := across * signf(edge)
			clear = clear and battle.reach_to_wall(prey, side, absf(edge)) >= absf(edge) - 0.01 \
				and battle.reach_to_wall(prey + across * edge, way, long) >= long - 0.01
		if clear:
			return true
	return false


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
