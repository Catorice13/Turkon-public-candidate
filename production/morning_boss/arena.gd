extends "res://rooms/battle_room.gd"
## 首领房的战斗房。和普通房间不同的有三处：首领从固定的位置出场；走近它才锁门；开打前有一段苏醒演出，演的时候规则停着。
## 停住靠三件事：第一波还没放，所以没有东西能伤人；玩家的输入换成空的；首领落地后先歇到镜头回来才出招。
## 演到第几步只在这里记，画面、镜头和界面都照着它走，所以跳过、重打和联机时大家看到的是同一刻。

const InputFrame = preload("res://combat/input_frame.gd")
const Foe = preload("res://combat/foe.gd")
const Ward = preload("ward.gd")

enum Play { NONE, FULL, BRIEF }
## 每种演法的两个时刻，从锁门起算第几步：离开水面、跳到最高处。首领就在后一步上场，从天而降。
const MARKS := {Play.FULL: Vector2i(216, 238), Play.BRIEF: Vector2i(78, 100)}
## 上场后第几步砸到水面，和青团 ENTER 的姿势一致；镜头再过多少步回到玩家身上。
const LAND := 32
const RETURN := 60
## 上场后至少歇多少步才出第一招。前 40 步是落下和坐稳，不算在里面。
const REST := RETURN + LAND - 40 + 6
## 按住攻击多少步跳过；跳过时接到离开水面前几步，够它蹲一下再跳。
const HOLD := 30
## 走到离它这么近才锁门开战。镜头朝西北，从门口看它在右手边 10 米，一进门就开打的话它还在画面外面。
const WAKE := 6.2
const CROUCH := 12
## 打不动的时候罩着的护盾有多大：睡着时、换阶段时。换阶段时身子会鼓起来，罩得大一些。
const WARD_ASLEEP := 1.9
const WARD_CHANGE := 2.3
const WARD_HEART := 1.25
## 锁门以后护盾第几步开始散、第几步彻底撤掉。中间这段还挡着，免得锁门前打出去的弹飞进近景。
const WARD_FADES := 4
const WARD_ENDS := 50

## 这次启动里已经看过一遍了，之后只演短的。
static var seen := false

var seat := Vector3.ZERO
## 开打前有没有东西坐在 seat 上打盹。直接从二阶段打的时候没有，也就不演。
var sleeps := false
var play := Play.NONE
## 演到第几步，-1 是没在演。镜头回到玩家身上才算演完。
var clock := -1
## 攻击键按住了几成就能跳过，给提示用。
var pressed := 0.0
## 现在罩着的护盾：boss 是首领身上的，heart 是花生之心身上的。没有就不在里面。
var wards := {}

var _held := {}


func marks() -> Vector2i:
	return MARKS.get(play, Vector2i.ZERO)


## 砸到水面的那一步。
func landing() -> int:
	return marks().y + LAND


## 规则正停着：玩家不能动，还没有东西能伤人。
func holding() -> bool:
	return clock >= 0 and clock < landing()


## 开战前，走近了才算进房；开战以后照普通房间。
func contains(at: Vector3, depth := 0.0) -> bool:
	if phase == Phase.IDLE and depth > 0.0 and Vector2(at.x - seat.x, at.z - seat.z).length() > WAKE:
		return false
	return super(at, depth)


## 每步在规则之前调用：首领打不动的时候罩上护盾，能打了就撤掉。
## 打不动有两段：开打前睡着时；血条打空、换成二阶段、演完开场之前。二阶段的花生之心也各罩各的。
func guard(battle: Battle) -> void:
	# 谁身上的 → [在哪, 多大, 跟着谁走]
	var want := {}
	if sleeps and (phase == Phase.IDLE or (clock >= 0 and clock < WARD_ENDS)):
		want[&"boss"] = [seat, WARD_ASLEEP, null]
	for foe: Foe in battle.foes:
		if foe.state in [Foe.State.CHANGING, Foe.State.OPENING] and not foe.leaving:
			if foe.vitals.leads(foe):
				want[&"boss"] = [foe.global_position, WARD_CHANGE, foe]
			elif foe.global_position.distance_to(foe.vitals.bodies[0].global_position) > WARD_CHANGE:
				# 刚迸出来还在大罩子里的时候，不另罩一层。
				want[&"heart"] = [foe.global_position, WARD_HEART, foe]
	for whose: StringName in wards.keys():
		var old: Variant = wards[whose]
		var there: bool = is_instance_valid(old) and old in battle.foes
		if there and not want.has(whose):
			battle.foes.erase(old)
			old.queue_free()
		if not there or not want.has(whose):
			wards.erase(whose)
	for whose: StringName in want:
		if wards.has(whose):
			wards[whose].global_position = want[whose][0]
			wards[whose].reach = want[whose][1]
		else:
			wards[whose] = Ward.make(battle, want[whose][0], want[whose][1])
		wards[whose].host = want[whose][2]


## 锁门后护盾正在散。
func ward_fades() -> bool:
	return clock >= WARD_FADES and clock < WARD_ENDS


func open_fight(battle: Battle) -> void:
	super(battle)
	if not sleeps:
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
	if clock == marks().y:
		for foe: Node3D in battle.foes:
			foe.rest = maxi(foe.rest, REST)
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
	if clock >= marks().x - CROUCH:
		pressed = 0.0
	elif pressed >= 1.0:
		skip()
	return frames.map(func(_frame: Variant) -> InputFrame: return InputFrame.new())


## 直接接到一跃而起。已经起跳了就什么也不做。
func skip() -> void:
	if clock >= 0 and wave == 0:
		clock = maxi(clock, marks().x - CROUCH)


func _foe_spot(battle: Battle, body_radius: float) -> Vector3:
	# 有人抢先站到那里了，就照普通房间的规则另挑一处。
	if battle.living().all(func(f: Fighter) -> bool: return f.global_position.distance_to(seat) > FOE_CLEARANCE * 0.6):
		return seat
	return super._foe_spot(battle, body_radius)
