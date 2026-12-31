extends "arena.gd"
## 首领房的战斗房：和白盒那间同一圈台桌，多一段开场演出。演的时候规则停着，做法和早市首领房一样：
## 第一波还没放，所以没有东西能伤人；玩家的输入换成空的；演完那一步才开场，上场的从合照的位置跃下来。
## 演到第几步只在这里记，画面、镜头、灯光、声音和界面都照着它走，所以跳过、重打和联机时大家看到的是同一刻。

const InputFrame = preload("res://combat/input_frame.gd")

enum Play { NONE, FULL, BRIEF }
## 每种演法的两个时刻，从锁门起算第几步：一起蹲下、先上场的跃下来。规则在后一步开场。
const MARKS := {Play.FULL: Vector2i(224, 238), Play.BRIEF: Vector2i(76, 90)}
## 跃下来以后第几步落地，和寿司 ENTER 的姿势一致；落地后玩家就能动，镜头再过多少步回到玩家身上。
const LAND := 28
const RETURN := 46
## 按住攻击多少步跳过。跳过时接到蹲下前几步，合照还能看清一眼。
const HOLD := 30
const GLANCE := 10
## 开场跃下来落在离玩家多远的地方，几只之间左右错开多少。
const NEAR := 7.0
const APART := [-2.1, 2.1, 0.0, 4.2]

## 这次启动里已经看过一遍了，之后只演短的。
static var seen := false

## 要不要演。只练最后一只时没有合照。
var shows := true
## 合照的地方。
var photo := Vector3.ZERO
var play := Play.NONE
## 演到第几步，-1 是没在演。镜头回到玩家身上才算演完。
var clock := -1
## 攻击键按住了几成就能跳过，给提示用。
var pressed := 0.0

var _held := {}
var _called := 0


func marks() -> Vector2i:
	return MARKS.get(play, Vector2i.ZERO)


## 落地的那一步。
func landing() -> int:
	return marks().y + LAND


## 规则正停着：玩家不能动，还没有东西能伤人。
func holding() -> bool:
	return clock >= 0 and clock < landing()


func open_fight(battle: Battle) -> void:
	super(battle)
	_called = 0
	if not shows:
		return
	play = Play.BRIEF if seen else Play.FULL
	seen = true
	clock = 0
	_held.clear()


func step(battle: Battle) -> void:
	if clock >= 0:
		clock += 1
		if wave == 0:
			_gap = marks().y - clock + 1
	super(battle)
	if clock >= landing() + RETURN:
		clock = -1


func restore() -> void:
	super()
	play = Play.NONE
	clock = -1
	pressed = 0.0


## 每步把全队的输入从这里过一遍。演出时换成空的，只看有没有人一直按着攻击。
func still(frames: Array) -> Array:
	pressed = 0.0
	if not holding():
		return frames
	for i in frames.size():
		var down: bool = frames[i] != null and frames[i].attack_held
		if not down:
			_held[i] = 0
		elif _held.get(i, -1) >= 0:
			# 进门时就按着的不算，松开再按才算。
			_held[i] += 1
			pressed = maxf(pressed, float(_held[i]) / HOLD)
	if clock >= marks().x - GLANCE:
		pressed = 0.0
	elif pressed >= 1.0:
		skip()
	return frames.map(func(_frame: Variant) -> InputFrame: return InputFrame.new())


## 直接接到四只都亮了相、马上要蹲下的那一刻。已经过了就什么也不做。
func skip() -> void:
	if clock >= 0 and wave == 0:
		clock = maxi(clock, marks().x - GLANCE)


## 开场那几只从合照的角落朝玩家这边跃下来，落在玩家前面；补位的照旧。谁先上仍由规则随机挑。
func _foe_spot(battle: Battle, body_radius: float) -> Vector3:
	if clock < 0 or wave > 0 or battle.living().is_empty():
		return super(battle, body_radius)
	var middle := Vector3.ZERO
	for fighter in battle.living():
		middle += fighter.global_position / battle.living().size()
	var way := middle.direction_to(photo)
	var at := middle + way * NEAR + way.cross(Vector3.UP) * float(APART[_called % APART.size()])
	_called += 1
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var spot := middle + (at - middle).rotated(Vector3.UP, turn)
		if contains(spot) and Geometry2D.is_point_in_polygon(Vector2(spot.x, spot.z), _free) and battle.living().all(func(f: Fighter) -> bool: return f.global_position.distance_to(spot) > FOE_CLEARANCE - 1.0):
			return spot
	return super(battle, body_radius)
