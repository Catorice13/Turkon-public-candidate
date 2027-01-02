extends CharacterBody3D
## 敌人共用的移动、时间线和受击处理。特殊行为由定义选取子类。

## BROKEN 是精英和首领被打空韧性，SPENT 是首领打完一轮自己累瘫，CHANGING 是首领血条打空后转换阶段，
## CRACKED 是屏障被打碎后瘫倒，OPENING 是首领上场后还没开打。
enum State { ENTER, ROAM, ATTACK, STAGGER, BROKEN, SPENT, CHANGING, CRACKED, OPENING }

const FoeDef = preload("data/foe_def.gd")
const Vitals = preload("vitals.gd")
const Statuses = preload("statuses.gd")
const AttackRun = preload("attack_run.gd")
const DT := 1.0 / 60.0
const ENTER_TICKS := 40
const PUSH_FADE := 18.0
const FEELER := 1.1

var team: StringName = &"foes"
var def: FoeDef
var battle: Node
var state := State.ENTER
var state_ticks := 0
## 血量和韧性。几个身体可以共用一份，下面这几个数都从里面读。
var vitals := Vitals.new()
var hp: float:
	get:
		return vitals.hp
	set(value):
		vitals.hp = value
var poise: float:
	get:
		return vitals.poise
	set(value):
		vitals.poise = value
## 破过几次韧；这一次一共倒多久、还剩多久。
var breaks: int:
	get:
		return vitals.breaks
	set(value):
		vitals.breaks = value
var broken_ticks: int:
	get:
		return vitals.broken_ticks
	set(value):
		vitals.broken_ticks = value
var broken_left: int:
	get:
		return vitals.broken_left
	set(value):
		vitals.broken_left = value
## 身上的状态。和血量一样，共用一条血的身体拿的是同一份。
var statuses: Statuses:
	get:
		return vitals.statuses
## 累瘫或破盾这一次一共躺多久。
var down_ticks := 0
## 谁把它叫出来的。那个倒下，它跟着散掉。
var keeper: Node3D
## 被别的形态换下去了，这一步结束就离场，不算倒下。
var leaving := false
## 普通敌人硬直过后，还有多少步不会再被打断。
var steady := 0
var facing := Vector3.FORWARD
var run: AttackRun
var target: Node3D
var push := Vector3.ZERO
## 被浪带着走的速度，由浪每步写入，用完清零。
var swept := Vector3.ZERO
var rest := 0
## 油渍等状态，见 triggers/tags.gd。
var marks := 0
var hold := 0
var flash := 0
var frozen := 0
## 冻住时比平常多冻几步，由 battle.gd 的 afflict 写进来。
var chill_more := 0
var last_motion := Vector3.ZERO
var _glide := Vector3.ZERO

var _attack_index := 0
var _retarget := 0
var _quiet := 0
var _side := 1.0


func setup(definition: FoeDef, rng: RandomNumberGenerator) -> void:
	def = definition
	vitals.bodies.append(self)
	hp = def.max_hp
	poise = def.poise
	var wait := def.first_rest_ticks if def.first_rest_ticks.x >= 0 else def.rest_ticks
	rest = rng.randi_range(wait.x, wait.y)
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	_attack_index = rng.randi_range(0, maxi(def.attacks.size() - 1, 0))
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = def.radius
	shape.height = maxf(1.0, def.radius * 2.0 + 0.05)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = shape.height * 0.5 + 0.02
	add_child(collider)


## 和 lead 共用一条血、一条韧性。自己原来那份不要了。
func join(lead: Node3D) -> void:
	vitals = lead.vitals
	vitals.bodies.append(self)
	lead.joined(self)


## 有另一个身体加进来共用这条血。
func joined(_mate: Node3D) -> void:
	pass


func radius() -> float:
	return def.radius


func alive() -> bool:
	return vitals.hp > 0.0


## 会不会和别人互相推开。飞着的小东西、潜在水下的不会。
func solid() -> bool:
	return true


## 现在武器碰到它也当没有，照样穿过去。飞着的小东西、潜在水下的用。
func untouchable() -> bool:
	return false


## 倒下算不算一次击杀。几只算一个首领的，只有最后倒下的那只算。
func counts_as_kill() -> bool:
	return true


## 没有倒下，但这一步结束就该离场。
func gone() -> bool:
	return leaving or (is_instance_valid(keeper) and not keeper.alive())


## 血条上画多少。平时就是血量。
func hp_shown() -> float:
	return hp


func vulnerable() -> bool:
	return alive() and state != State.ENTER


## 真的冻住。别处要冻它，走 battle.gd 的 afflict，冻伤、免疫和解冻后的保护都在那边管。
func freeze() -> void:
	if not vulnerable() or def.rank == FoeDef.Rank.BOSS:
		return
	frozen = Statuses.of(Statuses.FREEZE).ticks_on(def.rank == FoeDef.Rank.ELITE, false) + chill_more
	run = null
	hold = 0
	push = Vector3.ZERO
	swept = Vector3.ZERO
	last_motion = Vector3.ZERO
	_glide = Vector3.ZERO
	# 冻结只是把它冻住，破韧照样走完。
	if state == State.BROKEN:
		return
	if state == State.STAGGER:
		_brace()
	_enter(State.ROAM)


# --- 状态 ---------------------------------------------------------------

## 不会挂上哪种状态。
func resists(id: StringName) -> bool:
	return id in def.immune or (def.rank == FoeDef.Rank.BOSS and Statuses.of(id).spares_boss)


## 刚刚那一下被盾挡住了，状态也进不了身子。
func parried() -> bool:
	return false


## 现在时钟会不会被状态拖慢。上场、开场、换阶段、破韧、累瘫、破盾照平常的快慢走；冻住时冻结自己数时间。
func drags() -> bool:
	return frozen <= 0 and (state == State.ROAM or state == State.ATTACK or state == State.STAGGER)


## 时钟走多快，1 是平常。走位、转身、抬手、预警、收招全跟着它；预警走完那一格仍正好出手。
func clock_pace() -> float:
	return statuses.pace(Statuses.BOSS if def.rank == FoeDef.Rank.BOSS else Statuses.FOE) if drags() else 1.0


## 时钟慢下来时，没走到的那一步。已经放出去、却由自己一步步带着的东西在这里照常走。
func idle() -> void:
	flash = maxi(flash - 1, 0)
	last_motion = Vector3.ZERO
	if swept != Vector3.ZERO:
		var before := global_position
		battle.travel(self, swept * DT)
		swept = Vector3.ZERO
		last_motion = global_position - before


## 持续伤害扣血。不算挨打：不闪、不退、不削韧，盾和屏障也不管它。打不动的时候不扣，返回假。
func wither(amount: float) -> bool:
	if not vulnerable() or (run != null and run.safe()):
		return false
	hp = maxf(hp - amount, last_hp())
	return true


func step() -> void:
	if not alive():
		return
	flash = maxi(flash - 1, 0)
	# 破韧自己走表：顿帧和冻结都不会让它停住或提前结束。
	if state == State.BROKEN and vitals.leads(self):
		_mend()
	if frozen > 0:
		frozen -= 1
		swept = Vector3.ZERO
		return
	state_ticks += 1
	push = push.move_toward(Vector3.ZERO, PUSH_FADE * DT)
	_quiet += 1
	if _quiet > 90 and not tough():
		poise = def.poise
	var motion := Vector3.ZERO
	if hold > 0:
		hold -= 1
	else:
		# 顿帧时出招停着，稳住的时间也停着。
		steady = maxi(steady - 1, 0)
		match state:
			State.ENTER:
				if state_ticks >= ENTER_TICKS:
					_arrive()
			State.ROAM:
				motion = _roam()
			State.ATTACK:
				motion = _attack()
			State.STAGGER:
				if state_ticks >= def.stagger_ticks:
					_brace()
					_enter(State.ROAM)
			State.SPENT, State.CRACKED:
				if state_ticks >= down_ticks:
					_wake()
	var before := global_position
	var slide: float = battle.floor_speed(before)
	if state == State.ROAM and slide > 0.0:
		_glide = _glide.move_toward(motion * slide, (5.0 if motion.is_zero_approx() else 12.0) * DT * DT)
		motion = _glide
	else:
		_glide = motion if state == State.ROAM else Vector3.ZERO
	battle.travel(self, motion + _drift() + (push + swept) * DT)
	swept = Vector3.ZERO
	last_motion = global_position - before


func _enter(next: State) -> void:
	state = next
	state_ticks = 0


## 落地了，可以开打。
func _arrive() -> void:
	_enter(State.ROAM)


## 躺够了，站起来。
func _wake() -> void:
	_enter(State.ROAM)


## 不管在做什么都会有的自己的移动，比如飘着的。
func _drift() -> Vector3:
	return Vector3.ZERO


## 累瘫或破盾，躺 ticks 步。
func _lie_down(how: State, ticks: int) -> void:
	run = null
	down_ticks = ticks
	_enter(how)


func _roam() -> Vector3:
	if def.attacks.is_empty():
		return Vector3.ZERO
	_retarget -= 1
	if _retarget <= 0 or target == null or not target.alive():
		target = battle.nearest_fighter(global_position)
		_retarget = 30
	if target == null:
		return Vector3.ZERO
	rest -= 1
	var away := target.global_position - global_position
	away.y = 0.0
	var distance := away.length()
	var toward := away / maxf(distance, 0.001)
	_face(toward, 7.0)
	if rest <= 0 and distance <= def.attack_range and battle.may_attack(self):
		run = AttackRun.new(choose_attack(distance), self)
		run.kind = &"foe"
		run.source = &"melee" if def.role == "brawler" else &"ranged"
		_attack_index += 1
		_enter(State.ATTACK)
		return Vector3.ZERO
	var want := Vector3.ZERO
	if distance > def.keep_range.y:
		want = toward
	elif distance < def.keep_range.x:
		want = -toward
	elif def.role == "shooter":
		want = toward.cross(Vector3.UP) * _side * 0.6
	if want == Vector3.ZERO:
		return want
	return _steer(want) * def.speed * DT


func choose_attack(_distance: float) -> AttackRun.ActionDef:
	return def.attacks[_attack_index % def.attacks.size()]


func armored() -> bool:
	return false


## 有韧性条的敌人：零碎攻击打不断，打空才破韧。
func tough() -> bool:
	return def.rank != FoeDef.Rank.NORMAL


## 挨打时要不要跟着顿帧。首领不顿，否则人一多，它的出招节奏就被打乱了。
func jolts() -> bool:
	return not armored() and def.rank != FoeDef.Rank.BOSS


func contact_active() -> bool:
	return false


func anchored() -> bool:
	return def.rooted


## 挨打最低掉到几滴血。还有下一阶段的首领锁在 1。
func last_hp() -> float:
	return 0.0


func on_down() -> void:
	pass


## 前方有墙就换到旁边能走的方向；单一主意，不做寻路。
func _steer(want: Vector3) -> Vector3:
	var direction := want.normalized()
	for angle: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var option := direction.rotated(Vector3.UP, angle * _side)
		if battle.open_path(global_position, option, def.radius + FEELER):
			if absf(angle) > 1.0:
				_side = -_side if def.role == "shooter" else _side
			return option * want.length()
	return Vector3.ZERO


func _attack() -> Vector3:
	# 前摇前六成跟随目标，之后锁定，让玩家有明确的躲避时机。
	if target != null and run.clock < run.def.first_open() * 0.6:
		track(6.0)
	run.advance(battle)
	var motion := run.motion()
	if run.finished():
		recover()
	return motion


func track(rate: float) -> void:
	if target == null or not target.alive():
		target = battle.nearest_fighter(global_position)
	if target != null:
		var away := target.global_position - global_position
		away.y = 0.0
		if away.length() > 0.05:
			_face(away.normalized(), rate)


func recover() -> void:
	run = null
	_rest_up()
	_enter(State.ROAM)


func _rest_up() -> void:
	rest = battle.rng.randi_range(def.rest_ticks.x, def.rest_ticks.y)


func _face(direction: Vector3, rate: float) -> void:
	var angle := facing.signed_angle_to(direction, Vector3.UP)
	facing = facing.rotated(Vector3.UP, clampf(angle, -rate * DT, rate * DT)).normalized()


func hurt(amount: float, away: Vector3, knockback: float, impact: float, info: Dictionary) -> bool:
	if not vulnerable() or (run != null and run.safe()):
		return false
	info["amount"] = amount
	hp = maxf(hp - amount, last_hp())
	flash = 6
	if armored() or frozen > 0:
		return true
	push += away * sqrt(2.0 * PUSH_FADE * knockback / def.weight)
	_wear(impact)
	return true


## 最终受到几成伤害。增伤和减伤都在这一个乘区里相加，不影响削韧。由 battle.gd 算伤害时一起乘，见 damage.gd。
func _taken() -> float:
	return def.break_damage if state == State.BROKEN else 1.0


# --- 韧性 ---------------------------------------------------------------

## 削韧。韧性已经归零（被打断、破韧）或还在稳住的时候不累计。累瘫不在此列，照样能削。
func _wear(impact: float) -> void:
	_quiet = 0
	if state == State.STAGGER or state == State.BROKEN or steady > 0:
		return
	poise = maxf(poise - impact, 0.0)
	if hp <= last_hp() or poise > 0.0:
		return
	if tough():
		_break()
		return
	run = null
	# 被打断不算歇过，站稳以后照常歇完再出手。
	_rest_up()
	_enter(State.STAGGER)


## 从硬直里站稳：韧性回满，一段时间内不再被打断。
func _brace() -> void:
	poise = def.poise
	steady = def.steady_for()


## 破韧。原来就倒着的话，直接从倒地接进来，那次倒地算已经用掉。
func _break() -> void:
	breaks += 1
	broken_ticks = _break_length()
	broken_left = broken_ticks
	poise = 0.0
	run = null
	_enter(State.BROKEN)
	battle.note(&"broken", {"foe": self, "nth": breaks, "ticks": broken_ticks})


## 这次破韧一共倒多久。几个倒地窗口怎么叠加只写在这里：别的窗口剩多久，就加多久。
func _break_length() -> int:
	return def.break_for(breaks) + _down_left()


## 不算破韧，本来还要在地上躺多久。累瘫和破盾都在这里算；它们都不妨碍削韧。
func _down_left() -> int:
	return maxi(down_ticks - state_ticks, 0) if state == State.SPENT or state == State.CRACKED else 0


## 韧性条从空慢慢长满，长满就醒。
func _mend() -> void:
	broken_left -= 1
	poise = def.poise * (1.0 - float(broken_left) / broken_ticks)
	if broken_left <= 0:
		_wake()
