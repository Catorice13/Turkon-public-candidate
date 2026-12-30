extends "boss.gd"
## 花生之心：飘在空中，和青团碗共用一条血、一条韧性，两边怎么配合见 duo.gd。
## 屏障只属于它：还在时不掉血也不削韧，武器每打中一次掉一层，掉光就两边一起瘫倒，醒来时整个长回来。
## 水镜花生——打击里的 seed，每名玩家脚下一颗；召唤小青团——打击里的 summon，从水里冒出几只小的。
## 离碗近了会自己挪开，近于 keep_range 的小数就算近；累倒时落回碗里。

const MirrorSeed = preload("../mirror_seed.gd")
## 飘的快慢：平时挪地方、从皮里迸出来、落回碗里。越大越急，都是先加速再慢慢停。
const WANDER := 2.4
const BURST := 4.2
const HOMING := 6.0
## 挑新位置时离玩家多远最好。
const LIKES := 6.0
## 离墙留多远。
const CLEAR := 0.9

## 还剩几层，一共几层。
var shield := 0
var full_shield := 0
## 正在跟着人、或停住等着爆的水镜花生。
var seeds: Array[MirrorSeed] = []
## 小青团要从哪几处冒出来。还没冒的时候才有。
var spots: Array[Vector3] = []
## 掉在地上了，或正待在碗里。
var fallen := false
var nested := false

var _goal := Vector3.ZERO
var _haste := WANDER
var _pace := Vector3.ZERO
## 每名玩家上一次打掉一层是第几步。
var _peeled := {}


func join(lead: Node3D) -> void:
	super(lead)
	full_shield = def.shield_layers + def.shield_each * maxi(battle.fighters.size() - 1, 0)
	shield = full_shield
	nested = true
	_goal = global_position


func contact_active() -> bool:
	# 飘着挪地方时从人头上过去，不把人推开。
	return not fallen and _pace.length() > 1.0


# --- 屏障 ---------------------------------------------------------------

func hurt(amount: float, away: Vector3, knockback: float, impact: float, info: Dictionary) -> bool:
	if shield <= 0:
		return super(amount, away, knockback, impact, info)
	if not vulnerable():
		return false
	info["amount"] = 0.0
	flash = 6
	# 道具和调味料触发的伤害也挡得住，只是不掉层；只有武器直接打中才算。
	var who: Node3D = info.get("owner")
	if info.by == &"" and who != null and who.team == &"crew" and battle.ticks - _peeled.get(who.slot, -1000) >= def.shield_gap_ticks:
		_peeled[who.slot] = battle.ticks
		shield -= 1
		if shield == 0:
			fallen = true
			duo.crack()
	info["shield"] = shield
	return true


# --- 飘 -----------------------------------------------------------------

func _drift() -> Vector3:
	if nested and state != State.ENTER:
		# 碗就在那里不动，一直贴着它落下去。
		_goal = duo.lead.global_position
	elif not fallen and _settled() and (state == State.ROAM or state == State.ATTACK) and global_position.distance_to(duo.lead.global_position) < def.keep_range.x:
		_fly_to(_perch(), WANDER)
	var before := global_position
	_pace += ((_goal - before) * _haste * _haste - _pace * 2.0 * _haste) * DT
	_pace.y = 0.0
	return _pace * DT


func _settled() -> bool:
	return global_position.distance_to(_goal) < 0.4


func _fly_to(goal: Vector3, haste: float) -> void:
	_goal = goal
	_haste = haste


## 从这里直着飘得到的地方里，挑一处离碗远、离人不远不近的。
func _perch() -> Vector3:
	var best := global_position
	var most := -INF
	var bowl: Vector3 = duo.lead.global_position
	var prey: Node3D = battle.nearest_fighter(global_position)
	for i in 16:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		var free: float = maxf(battle.reach_to_wall(global_position, way, 11.0) - CLEAR, 0.0)
		for far: float in [3.5, 6.5, 10.0]:
			var spot := global_position + way * minf(far, free)
			var score := minf(spot.distance_to(bowl), def.keep_range.y)
			if prey != null:
				score -= absf(spot.distance_to(prey.global_position) - LIKES) * 0.35
			if score > most:
				most = score
				best = spot
	return best


# --- 倒下与醒来 ---------------------------------------------------------

## 开场从皮里迸出来，飞到远处。
func _enter(next: State) -> void:
	super(next)
	match next:
		State.OPENING:
			nested = false
			_fly_to(_perch(), BURST)
		State.CRACKED, State.BROKEN:
			_stay()


## 累倒：落回碗里一起歇，屏障还在。
func _lie_down(how: State, ticks: int) -> void:
	super(how, ticks)
	if how == State.SPENT:
		nested = true
		_haste = HOMING


## 就停在这附近。待在碗里、正往碗里落的不管。
func _stay() -> void:
	if not nested:
		_goal = global_position + _pace / (2.0 * _haste)


func let_go() -> void:
	super()
	seeds.clear()
	spots.clear()


func _call_off() -> void:
	super()
	seeds.clear()
	spots.clear()


func awake() -> void:
	if shield == 0:
		shield = full_shield
		battle.note(&"shield_back", {"foe": self})
	if fallen or nested:
		fallen = false
		nested = false
		_fly_to(_perch(), BURST)


# --- 出招 ---------------------------------------------------------------

func step() -> void:
	super()
	for seed: MirrorSeed in seeds.duplicate():
		if not seed.step():
			continue
		seeds.erase(seed)
		battle.note(&"seed_burst", {"foe": self, "seed": seed, "at": seed.at})
		battle.blast(team, seed.at, seed.def.radius, seed.def.damage, seed.def.knockback, 0.0, {
			"action": seed.action_id, "strike": seed.strike, "weapon": 0, "source": &"ranged",
			"owner": self, "deed": null, "safe_ticks": seed.def.safe_ticks})


## 场上已经挤满了，就不再叫。
func can_use(action: AttackRun.ActionDef) -> bool:
	return action.strikes.all(func(s: StrikeDef) -> bool: return s.shape != StrikeDef.Shape.SUMMON or _room_for(s.summon) > 0)


func _attack() -> Vector3:
	if run.clock == 0:
		chase_next()
	run.advance(battle)
	track(4.0)
	for i in run.def.strikes.size():
		var strike := run.def.strikes[i]
		if strike.shape == StrikeDef.Shape.SEED and run.clock == strike.open_tick:
			_plant(i)
		elif strike.shape == StrikeDef.Shape.SUMMON:
			if run.clock == strike.open_tick - strike.summon.warn_ticks:
				spots = _openings(strike.summon)
			elif run.clock == strike.open_tick:
				for spot in spots:
					battle.add_foe(strike.summon.foe, spot).keeper = duo.lead
				spots = []
	if run.finished():
		recover()
	return Vector3.ZERO


func _plant(index: int) -> void:
	for fighter: Node3D in battle.living():
		var seed := MirrorSeed.new(run.def.strikes[index].seed, fighter)
		seed.action_id = run.id
		seed.strike = index
		seeds.append(seed)
	battle.note(&"seeds", {"foe": self})


# --- 召唤 ---------------------------------------------------------------

func _room_for(summon: StrikeDef.SummonDef) -> int:
	var most := summon.limit + summon.limit_each * maxi(battle.fighters.size() - 1, 0)
	for foe: Node3D in battle.foes:
		most -= 1 if foe.def == summon.foe else 0
	return mini(most, summon.count)


## 从哪几处冒出来：轮着绕每名玩家挑，看得见他、不挤在一起，也不贴着墙。
func _openings(summon: StrikeDef.SummonDef) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var crew: Array = battle.living()
	if crew.is_empty():
		return out
	var body: float = summon.foe.radius
	for n in _room_for(summon):
		var prey: Vector3 = crew[n % crew.size()].global_position
		var start: float = battle.rng.randf() * TAU
		for i in 12:
			var way := Vector3.RIGHT.rotated(Vector3.UP, start + TAU * i / 12.0)
			var far: float = battle.rng.randf_range(summon.near.x, summon.near.y)
			var spot := prey + way * far
			if battle.reach_to_wall(prey, way, far + body + 0.3) < far + body + 0.29:
				continue
			if out.any(func(at: Vector3) -> bool: return at.distance_to(spot) < body * 3.0):
				continue
			if crew.any(func(f: Node3D) -> bool: return f.global_position.distance_to(spot) < summon.near.x * 0.8):
				continue
			out.append(spot)
			break
	return out
