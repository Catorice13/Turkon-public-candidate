extends "../foe.gd"
## 潜水肉夹馍：跳起来扎进水镜，在水下追到人脚边，停住张嘴，再像大鱼一样冲出水面合上嘴。岸上只会连扑两口。
## 水下那段不占时间线：招式的钟停在没顶那一步，游到了、头顶又站得下，才接着往下走。

const Footing = preload("footing.gd")
## 身子四周多留一点，冒出来时不贴着摊位。
const MARGIN := 0.08
## 在水下碰到墙时，依次试着偏开多少弧度。
const SLIDES: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.4, -1.4]

## 正在水下。画面据此藏起身子、只画倒影。
var under := false
## 已经停在冒头的地方，不再动了。
var lurking := false
## 这一趟游了多少步，游的方向。
var swum := 0
var heading := Vector3.FORWARD

var _spot := Vector3.ZERO
var _shifting := false
## 一路上最后一个站得下的地方。
var _shore := Vector3.ZERO
## 潜过以后还没咬过人，岸上已经待了多久。
var _soaked := false
var _dry := 0
var _chilled := false
var _from := Vector3.ZERO


# --- 现在处在哪一段 -----------------------------------------------------

func leaping() -> bool:
	return state == State.ATTACK and run != null and run.def.id == &"leap"


## 从冲出水面那一步数。还没冲出来时是负数。
func air_clock() -> int:
	return run.clock - run.def.first_open() if leaping() else -1


func airborne() -> bool:
	return leaping() and not under and air_clock() >= 0 and air_clock() < def.land_tick


## 肚皮朝天在地上扑腾，包括翻过身来的那几步。
func stranded() -> bool:
	return leaping() and air_clock() >= def.land_tick


# --- 共用规则在水下、空中怎么算 -------------------------------------------

func vulnerable() -> bool:
	return super() and not under


func untouchable() -> bool:
	return under


func solid() -> bool:
	return not under


func contact_active() -> bool:
	return under or airborne()


func anchored() -> bool:
	return under or airborne() or super()


func armored() -> bool:
	return under or airborne()


## 在地上扑腾的时候随便打，不会因为挨打提前翻过身。
func _wear(impact: float) -> void:
	if not stranded():
		super(impact)


## 水里冻不着；在空中挨了冰，落地才冻住。
func freeze() -> void:
	if airborne():
		_chilled = true
		return
	super()


# --- 走位和选招 ---------------------------------------------------------

func step() -> void:
	_from = global_position
	super()
	if alive() and frozen == 0:
		last_motion = global_position - _from


func _roam() -> Vector3:
	_dry += 1
	if _soaked and _dry >= def.dry_ticks:
		_soaked = false
	# 身上还湿着就不能再潜，得走近了咬。
	if _soaked and target != null and _flat(target.global_position - global_position).length() > def.bite_range:
		rest = maxi(rest, 2)
	return super()


func choose_attack(distance: float) -> AttackRun.ActionDef:
	if _soaked or (distance <= def.bite_range and battle.rng.randf() < 0.5):
		return move(&"bite")
	return move(&"leap")


func move(id: StringName) -> AttackRun.ActionDef:
	for action: AttackRun.ActionDef in def.attacks:
		if action.id == id:
			return action
	return def.attacks[0]


func _attack() -> Vector3:
	return _leap() if leaping() else _bite()


# --- 连咬 ---------------------------------------------------------------

func _bite() -> Vector3:
	var first: AttackRun.StrikeDef = run.def.strikes[0]
	var second: AttackRun.StrikeDef = run.def.strikes[1]
	# 第一口咬完再对准一次，幅度不大。
	if run.clock > first.close_tick and run.clock < second.open_tick - 7:
		track(def.bite_turn)
	if run.clock == first.open_tick:
		_soaked = false
	return super._attack()


## 每一口扑出去多远，连嘴一起算。
func bite_reach() -> float:
	return run.def.segments[1].travel + run.def.strikes[0].reach


# --- 潜跃 ---------------------------------------------------------------

func _leap() -> Vector3:
	var open := run.def.first_open()
	if under and not lurking:
		_swim()
		return Vector3.ZERO
	if run.clock < def.hop_ticks - 12:
		track(5.0)
	run.advance(battle)
	if run.clock == def.hop_ticks:
		_submerge()
	elif run.clock == open:
		under = false
		lurking = false
		battle.note(&"breach", {"foe": self, "at": global_position})
	elif run.clock == open + def.snap_tick:
		battle.note(&"snap", {"foe": self, "at": global_position})
	elif run.clock == open + def.land_tick:
		battle.note(&"beach", {"foe": self, "at": global_position})
		if _chilled:
			_chilled = false
			freeze()
			return Vector3.ZERO
	if run.finished():
		recover()
		return Vector3.ZERO
	return run.motion() if run.clock < def.hop_ticks else Vector3.ZERO


func _submerge() -> void:
	under = true
	lurking = false
	swum = 0
	push = Vector3.ZERO
	heading = facing
	_shore = global_position
	_shifting = false
	_soaked = true
	_dry = 0
	battle.note(&"dive", {"foe": self, "at": global_position})


## 在水下游一步。可以从摊位和水道底下过去，过不了墙和栏杆。
func _swim() -> void:
	swum += 1
	if _shifting:
		_shift()
		return
	# 认准了一个人就一直追他，他倒下才换。
	if target == null or not target.alive():
		target = battle.nearest_fighter(global_position)
	var limit: int = def.alone_ticks if battle.enemies_left() <= 1 else def.swim_ticks
	if target == null:
		_rise(global_position)
		return
	var away := _flat(target.global_position - global_position)
	if (away.length() <= def.arrive and swum >= def.least_ticks) or swum >= limit:
		_rise(target.global_position if away.length() <= def.arrive else global_position)
		return
	# 追到了但还没游够：绕着人转圈，像鲨鱼一样先围着。
	var early: bool = swum < def.least_ticks
	if early and away.length() < def.circle * 1.6:
		away = _around(away)
	if away.length() > 0.05:
		var turn := heading.signed_angle_to(away.normalized(), Vector3.UP)
		heading = heading.rotated(Vector3.UP, clampf(turn, -def.swim_turn * DT, def.swim_turn * DT)).normalized()
		# 对不准就慢下来转，免得绕着人打圈。刚入水时慢慢加速。
		var pace: float = def.swim_speed * DT * clampf(heading.dot(away.normalized()), 0.25, 1.0) * clampf(0.45 + swum / 30.0, 0.0, 1.0)
		if not _slip(heading * minf(pace, away.length())) and not early and away.length() < radius() * 2.0:
			# 人贴着墙角，再近就钻到墙里去了。
			_rise(target.global_position)
			return
	facing = heading
	if swum % 4 == 0 and Footing.stands(battle, global_position, radius() + MARGIN):
		_shore = global_position


## 绕着人转时下一步该朝哪儿游：人身边那一圈上，往前领先一小段。顺着现在的朝向转，不急掉头。
func _around(away: Vector3) -> Vector3:
	var out := -away.normalized() if away.length() > 0.05 else -heading
	var side := signf(out.cross(heading).y)
	return away + out.rotated(Vector3.UP, (side if side != 0.0 else 1.0) * 0.7) * def.circle


## 不越过墙和栏杆；前面挤不下就往两边偏着走。走不了返回 false。
func _slip(way: Vector3) -> bool:
	for angle: float in SLIDES:
		var at := global_position + way.rotated(Vector3.UP, angle) * cos(angle)
		if Footing.inside(battle, at, radius()):
			global_position = at
			return true
	return false


## 定下冒头的地方。站不下就挪到最近的空地，到了才停。
func _rise(wish: Vector3) -> void:
	_spot = Footing.nearest(battle, Vector3(wish.x, 0.0, wish.z), radius() + MARGIN, def.shift_far, _shore)
	_shifting = true
	_shift()


func _shift() -> void:
	var left := _flat(_spot - global_position)
	var pace: float = def.shift_speed * DT
	if left.length() > pace:
		heading = left.normalized()
		global_position += heading * pace
		return
	global_position = _spot
	_shifting = false
	lurking = true
	battle.note(&"lurk", {"foe": self, "at": global_position})


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
