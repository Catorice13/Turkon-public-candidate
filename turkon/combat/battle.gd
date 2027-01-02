extends Node3D
## 战斗世界：固定顺序推进全部参与者，并结算命中、反弹与分离。
## 只通过 events 告诉画面发生了什么，画面不回写规则。

const InputFrame = preload("input_frame.gd")
const Fighter = preload("fighter.gd")
const Foe = preload("foe.gd")
const Shot = preload("shot.gd")
const Wave = preload("wave.gd")
const Goo = preload("goo.gd")
const Surge = preload("surge.gd")
const Pool = preload("pool.gd")
const AttackRun = preload("attack_run.gd")
const WeaponPath = preload("weapon_path.gd")
const PartyFrame = preload("party_frame.gd")
const ActionDef = preload("data/action_def.gd")
const StrikeDef = preload("data/strike_def.gd")
const ShotDef = preload("data/shot_def.gd")
const FoeDef = preload("data/foe_def.gd")
const ShockwaveDef = preload("data/shockwave_def.gd")
const Pantry = preload("pantry.gd")
const TriggerHub = preload("triggers/trigger_hub.gd")
const Reporter = preload("triggers/reporter.gd")
const Effects = preload("triggers/effects.gd")
const Firing = preload("triggers/firing.gd")
const Footing = preload("foes/footing.gd")
const Statuses = preload("statuses.gd")
const Terrain = preload("terrain.gd")
const Damage = preload("damage.gd")
const Edge = preload("edge.gd")
const Talents = preload("talents.gd")
const DT := 1.0 / 60.0
const WALL := 1
const CHEST := Vector3(0.0, 0.6, 0.0)
const RETURN_SPEED := 2.2
const RETURN_POWER := 2.0
const MAX_FIGHTERS := 4
## 同一个玩家的两处爆炸，隔不到这么多步、离不到这么远，后一处的画面和声音就收着。
const CROWD_TICKS := 10
const CROWD_REACH := 1.3
## 找目标用的格子边长。
const CELL := 2.0

var fighters: Array[Fighter] = []
var foes: Array[Foe] = []
var shots: Array[Shot] = []
## 正在往外走的冲击波，可以同时有好几圈。
var waves: Array[Wave] = []
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var ticks := 0
## 分屏时关闭，共用镜头时打开。
var shared_view := true
## 道具、调味料、天赋和武器的触发规则都登记在这里。
var triggers := TriggerHub.new()
## 换调味料和换武器都经过这里。
var pantry := Pantry.new(self)
## 全队共用的天赋。拿到和收回都经过这里。
var talents := Talents.new(self)
## 整局的钱包：有 credit、grant、pay、balance 四样就行，见 production/rewards/mint/piles.gd 的 Wallet。
## 空着就直接记在各人的 gold 上。
var purse: RefCounted
## 房间正锁着门打架，两波之间也算。由 floor_session.gd 每步写进来。
var engaged := false
## 脱离战斗了：门开着或人在走廊，也没有敌人要打。护盾这时才恢复。
var calm := true
## 还有几步就自己站起来。-1 是没人在等。
var rising := -1
## 这一次一共要等几步，画面据此算演到了哪里。
var rise_span := 0
## 正在等人自己站起来，这一步整场停住：敌人、弹、冲击波和一切计时都没走。站起来的那一步已经不算。
var held := false
## 这一步正在喷的光束，供画面读取：{run, strike, from, to, blocked}。
var beams: Array[Dictionary] = []

class Patch:
	var at: Vector3
	var radius: float
	var speed: float
	var expires: int

var patches: Array[Patch] = []
## 地上粘脚的东西。和打滑的 patches 分开记、分开算。
var goos: Array[Goo] = []
## 横贯全场、留着缺口的浪。
var surges: Array[Surge] = []
## 地上拖慢出手的果汁。
var pools: Array[Pool] = []
## 几只算一个首领的那种战斗，由它管谁上场、轮到谁出手。平时是空的。
var encounter: RefCounted

var _reporter := Reporter.new(self, triggers)
var _effects := Effects.new(self, triggers)
var _ray := PhysicsRayQueryParameters3D.new()
## 出现过的最大弹丸半径加一步飞行距离，分格时按它留余量。
var _shot_span := 0.0
## 本步内算过的爆炸范围。位置在结算期间不变，同一处连炸不用重算。
var _reached := {}
## 只用来掷暴击。和 rng 分开，有没有暴击率都不会改变敌人的行为。
var _luck: RandomNumberGenerator
## 状态用的两颗骰子，也各自分开：一颗管掷不掷中、暴不暴击，一颗管反胃时弹往哪边偏。
var _dice := {}
## 每名玩家最近几处完整放出来的爆炸：[在哪, 第几步]。只给画面和声音用。
var _loud: Array[Array] = [[], [], [], []]
## 两步之间发生的事，留到下一步开头再交给画面。
var _told: Array[Dictionary] = []


func _init() -> void:
	_ray.collision_mask = WALL
	triggers.seed_from = rng
	triggers.fired = func(firing: Firing) -> void:
		if firing.holder.slot < fighters.size():
			firing.edge = fighters[firing.holder.slot].boons.edge(fighters[firing.holder.slot])
		note(&"trigger", {"by": firing.holder.rule.id, "slot": firing.holder.slot, "at": firing.fact.at, "chains": firing.chains})


func add_fighter(fighter: Fighter, at: Vector3) -> void:
	assert(fighters.size() < MAX_FIGHTERS)
	fighter.battle = self
	fighters.append(fighter)
	add_child(fighter)
	fighter.global_position = at
	talents.join(fighter)


## lead 是和它共用一条血的领头身体，平时空着。定义里写了 bodies 的，其余身体跟着一起上场。
func add_foe(def: FoeDef, at: Vector3, lead: Foe = null) -> Foe:
	var foe: Foe = def.behavior.new() if def.behavior != null else Foe.new()
	foe.setup(def, rng)
	foe.battle = self
	foes.append(foe)
	add_child(foe)
	foe.global_position = at
	if lead != null:
		foe.join(lead)
	var player := nearest_fighter(at)
	if player != null and player.global_position.distance_to(at) > 0.1:
		foe.facing = at.direction_to(player.global_position)
	note(&"foe_enter", {"foe": foe})
	for other in def.bodies:
		add_foe(other, at, foe)
	return foe


## 开一场几只算一个首领的战斗。shape 是场地轮廓，spot 按身子多大给一个上场的位置。
func open_encounter(def: Resource, shape: PackedVector2Array, spot := Callable()) -> RefCounted:
	encounter = def.behavior.new(self, def, shape, spot)
	encounter.open()
	return encounter


## frames 按玩家槽位排列，缺席的槽位可以为 null。
func step(frames: Array) -> void:
	if rising >= 0:
		_wait()
		return
	ticks += 1
	events.clear()
	beams.clear()
	for i in range(patches.size() - 1, -1, -1):
		if ticks > patches[i].expires:
			patches.remove_at(i)
	if not goos.is_empty():
		for goo in goos:
			goo.step()
		goos = goos.filter(func(goo: Goo) -> bool: return not goo.over())
	if not pools.is_empty():
		for pool in pools:
			pool.age += 1
		pools = pools.filter(func(pool: Pool) -> bool: return not pool.over())
	triggers.begin(ticks)
	events.append_array(_told)
	_told.clear()
	calm = not engaged and enemies_left() == 0
	_step_statuses()
	for fighter in fighters:
		var frame: InputFrame = frames[fighter.slot] if fighter.slot < frames.size() else null
		fighter.step(frame if frame != null else InputFrame.new())
	_reached.clear()
	if encounter != null:
		encounter.step()
	for foe in foes:
		# 冻伤的敌人整只时钟变慢：有的步不走。它自己的脚本不用管这件事。
		if Statuses.beats(ticks, foe.clock_pace()):
			foe.step()
		else:
			foe.idle()
	_separate()
	_reached.clear()
	_step_shots()
	_step_waves()
	_step_surges()
	# 触发在清理死者之前结算完，道具打死的敌人当步就按死亡处理。
	_reporter.close_step()
	triggers.settle()
	var fell := false
	for foe: Foe in foes.duplicate():
		var down := not foe.alive()
		if not down and not foe.gone():
			continue
		fell = true
		foes.erase(foe)
		if down:
			foe.on_down()
		# 共用一条血的几个身体一起倒，只算倒下一个。换了形态的、跟着主人散掉的，只是离场。
		note(&"foe_down" if down and foe.vitals.leads(foe) and foe.counts_as_kill() else &"foe_left", {"foe": foe, "at": foe.global_position})
		foe.queue_free()
	# 清场以后，敌人还在路上的冲击波不再伤人。
	if fell and enemies_left() == 0:
		waves = waves.filter(func(wave: Wave) -> bool: return wave.team == &"crew")
		goos.clear()
		surges.clear()
		if encounter != null:
			encounter.close()
			note(&"encounter_won", {"encounter": encounter})
			encounter = null
	_second_wind()


## 等人自己站起来的一步：只倒数，别的都停着。
func _wait() -> void:
	events.clear()
	for fighter in fighters:
		fighter.last_motion = Vector3.ZERO
	_second_wind()
	held = rising >= 0


## 全员倒下时，有复活次数的人停一停，各用一次站起来。和最后的敌人同归于尽也照样先复活。
## 几个人一起站起来，等最久的那一个。
func _second_wind() -> void:
	if rising < 0:
		if can_rise():
			var risers := fighters.filter(func(f: Fighter) -> bool: return f.revive_rule() != null)
			rise_span = risers.map(func(f: Fighter) -> int: return f.revive_rule().revive_ticks).max()
			rising = rise_span
			note(&"second_wind", {"fighters": risers, "ticks": rise_span})
		return
	rising -= 1
	# 停着的时候有人被别的办法扶起来了，就不用花这一次。
	if not living().is_empty():
		rising = -1
	if rising != 0:
		return
	rising = -1
	for fighter in fighters:
		var rule := fighter.revive_rule()
		if rule != null:
			fighter.spent[rule.id] = fighter.spent.get(rule.id, 0) + 1
			fighter.revive(rule.revive_hp, rule.revive_safe_ticks)
			note(&"revived", {"fighter": fighter, "by": rule.id})


## 全倒下了，但还有人能自己站起来，不算输。
func can_rise() -> bool:
	return not fighters.is_empty() and living().is_empty() and fighters.any(func(f: Fighter) -> bool: return f.revive_rule() != null)


## 一切事件的唯一出口：画面和触发系统看到的是同一件事。
func note(kind: StringName, data := {}) -> void:
	data["kind"] = kind
	events.append(data)
	_reporter.hear(kind, data)


## 暂停的时候做一件事，比如在面板上拿天赋。它报的事件留到下一步开头才交给画面，不然还没看到就被清掉了。
func between_steps(act: Callable) -> void:
	var from := events.size()
	act.call()
	while events.size() > from:
		_told.append(events.pop_at(from))


func clear_foes() -> void:
	for foe in foes:
		foe.queue_free()
	foes.clear()
	shots.clear()
	waves.clear()
	beams.clear()
	patches.clear()
	goos.clear()
	surges.clear()
	pools.clear()
	encounter = null


## 重新开局：清掉敌人和飞行物，触发规则的计数与连续记录回到起点。
func reset() -> void:
	clear_foes()
	for fighter in fighters:
		fighter.trail.clear()
		fighter.statuses.clear()
	triggers.restart()
	_reporter.restart()
	talents.clear()
	_told.clear()
	_luck = null
	_dice.clear()
	rising = -1
	held = false


## 还挡着清场的敌人。木桩不算。
func enemies_left() -> int:
	var count := 0
	for foe in foes:
		count += 0 if foe.def.practice else 1
	for shot in shots:
		if shot.def.charge_ticks > 0 and shot.team == &"foes":
			count += 1
	# 候补还没上场也算，中间场上空着时不会开门。
	return count + (encounter.waiting.size() if encounter != null else 0)


func stain(at: Vector3, radius: float, duration: int, speed: float) -> void:
	for patch in patches:
		if patch.radius == radius and patch.speed == speed and patch.at.distance_to(at) < radius * 0.45:
			patch.expires = maxi(patch.expires, ticks + duration)
			return
	var patch := Patch.new()
	patch.at = at
	patch.radius = radius
	patch.speed = speed
	patch.expires = ticks + duration
	patches.append(patch)


## 0 为干地；不同痕迹重叠时只取最高倍率。
func floor_speed(at: Vector3) -> float:
	var speed := 0.0
	for patch in patches:
		if patch.speed > speed and patch.at.distance_squared_to(at) <= patch.radius * patch.radius and clear_line(patch.at, at):
			speed = patch.speed
	return speed


## 站在 at 的人脚下粘着什么，没粘住是空的。叠在一起时按最粘的算。
## 粘住的时候不看冰面，两样不会互相抵消，见 fighter._travel。敌人不问这个，所以不受影响。
func goo_at(at: Vector3) -> Goo.GooDef:
	var worst: Goo.GooDef = null
	for goo in goos:
		if goo.sticks(at) and (worst == null or goo.def.heavy < worst.heavy):
			worst = goo.def
	return worst


## 站在这里出手有多快，1 是平常。叠在一起时只算最慢的那一滩。
func attack_pace(at: Vector3) -> float:
	var pace := 1.0
	for pool in pools:
		if pool.def.attack_pace < pace and pool.covers(at):
			pace = pool.def.attack_pace
	return pace


func spill(def: Pool.PoolDef, at: Vector3) -> void:
	var pool := Pool.new(def, Vector3(at.x, 0.0, at.z))
	pools.append(pool)
	note(&"pool", {"pool": pool})


func reach_to_wall(at: Vector3, way: Vector3, length: float) -> float:
	var wall := _wall_hit(at + CHEST, at + CHEST + way * length)
	return length if wall.is_empty() else at.distance_to(wall.position - CHEST)


# --- 查询 ---------------------------------------------------------------

## 他手上的武器连续打中了几次出手。
func layers(fighter: Fighter) -> int:
	return _reporter.hits_of(fighter.slot, fighter.weapon.id).layers(ticks)


func spend_layers(fighter: Fighter) -> void:
	_reporter.hits_of(fighter.slot, fighter.weapon.id).landed = 0


func living() -> Array[Fighter]:
	return fighters.filter(func(f: Fighter) -> bool: return f.alive())


func nearest_fighter(from: Vector3) -> Fighter:
	var best: Fighter
	for fighter in fighters:
		if fighter.alive() and (best == null or from.distance_squared_to(fighter.global_position) < from.distance_squared_to(best.global_position)):
			best = fighter
	return best


func nearest_downed(from: Fighter, reach: float) -> Fighter:
	var best: Fighter
	for fighter in fighters:
		var distance := from.global_position.distance_to(fighter.global_position)
		if fighter != from and not fighter.alive() and distance <= reach:
			best = fighter
			reach = distance
	return best


func may_attack(foe: Foe) -> bool:
	if foe.def.role != "brawler":
		return clear_line(foe.global_position, foe.target.global_position)
	# 首领有自己的节奏，不占小怪轮流上前的名额。
	var busy := 0
	for other in foes:
		if other.def.rank != FoeDef.Rank.BOSS and other.def.role == "brawler" and other.state == Foe.State.ATTACK:
			busy += 1
	return busy <= living().size()


func clear_line(from: Vector3, to: Vector3) -> bool:
	return _wall_hit(from + CHEST, to + CHEST).is_empty()


func open_path(from: Vector3, direction: Vector3, reach: float) -> bool:
	return _wall_hit(from + CHEST, from + CHEST + direction * reach).is_empty()


func _wall_hit(from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	_ray.from = from
	_ray.to = to
	return get_world_3d().direct_space_state.intersect_ray(_ray)


## 手柄没有精确瞄准时，在出手方向附近轻轻吸附到最近的敌人。
func soft_aim(fighter: Fighter, wish: Vector3) -> Vector3:
	var reach := 9.0 if fighter.weapon.def.attack_source == "ranged" else 3.2
	var best := wish
	var best_score := INF
	for foe: Foe in _targets(fighter.team):
		var away := foe.global_position - fighter.global_position
		away.y = 0.0
		var angle := absf(wish.angle_to(away))
		if away.length() < reach and away.length() > 0.05 and angle < deg_to_rad(35.0):
			var score := away.length() * (1.0 + angle)
			if score < best_score:
				best_score = score
				best = away.normalized()
	return best


func aim_of(owner: Node3D) -> Vector3:
	return owner.aim if owner is Fighter else owner.facing


## 招式自己挑目标的固定规则：这一招穿过次数少的先挑；再比“距离 ×（1＋偏离瞄准的弧度）”，小的先；
## 还一样就按入场先后。隔着墙的、还没落地打不中的不挑。
func pick(owner: Node3D, wish: Vector3, reach: float, cone_deg: float, met := {}) -> Node3D:
	var best: Node3D
	var least := INF
	for target: Node3D in _targets(owner.team):
		var away := target.global_position - owner.global_position
		away.y = 0.0
		var distance := away.length()
		var angle := wish.angle_to(away) if distance > 0.05 else 0.0
		if distance > reach or angle > deg_to_rad(cone_deg) + 0.001 or not target.alive() or (target is Foe and target.state == Foe.State.ENTER):
			continue
		var score: float = met.get(target, 0) * 1000.0 + distance * (1.0 + angle)
		if score < least and clear_line(owner.global_position, target.global_position):
			least = score
			best = target
	return best


## 锁定瞄准处：瞄准方向上挑中的敌人脚下。没有就在身前 aim_empty 米，前面有墙就落在墙前。
func aim_spot(owner: Node3D, def: ActionDef) -> Vector3:
	var way := aim_of(owner)
	var target := pick(owner, way, def.aim_reach, def.aim_cone_deg)
	if target != null:
		return Vector3(target.global_position.x, 0.0, target.global_position.z)
	var open := reach_to_wall(owner.global_position, way, def.aim_empty)
	return owner.global_position + way * (open if open >= def.aim_empty else maxf(open - 0.3, 0.0))


# --- 位移 ---------------------------------------------------------------

func _others(body: Node3D) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for fighter in fighters:
		if fighter != body:
			points.append(fighter.global_position)
	return points


## 所有角色位移的唯一出口：先受出屏限制，再受墙体限制。
func travel(body: CharacterBody3D, motion: Vector3) -> void:
	if body is Foe and (body.frozen > 0 or body.anchored()):
		return
	var from := body.global_position
	var bound := shared_view and body is Fighter
	var friends: Array[Vector3] = []
	if bound:
		friends = _others(body)
		motion = PartyFrame.leash(from, motion, friends)
	motion.y = 0.0
	if motion.length_squared() < 1e-10:
		return
	body.velocity = motion / DT
	body.move_and_slide()
	body.global_position.y = 0.0
	if bound:
		# 贴着斜墙滑行会改变方向，再裁一次，避免沿墙滑出画面。
		var slid := body.global_position - from
		var kept := PartyFrame.leash(from, slid, friends)
		if not kept.is_equal_approx(slid):
			body.global_position = from


## 角色之间只做温和推开，不用硬碰撞，家人之间不会互相卡住。
func _separate() -> void:
	var bodies: Array[CharacterBody3D] = []
	for fighter in fighters:
		if fighter.alive() and fighter.state != Fighter.State.DODGE and not (fighter.run != null and fighter.run.passing()):
			bodies.append(fighter)
	for foe in foes:
		if foe.solid():
			bodies.append(foe)
	for i in bodies.size():
		for j in range(i + 1, bodies.size()):
			var a := bodies[i]
			var b := bodies[j]
			if a is Fighter and b is Fighter:
				continue
			# 玩家先入列。持续接触招式若仍自动推开双方，永远贴不满三步。
			if a is Fighter and b is Foe and b.contact_active():
				continue
			var away := b.global_position - a.global_position
			away.y = 0.0
			var overlap: float = a.radius() + b.radius() - away.length()
			if overlap <= 0.0:
				continue
			var direction := away.normalized() if away.length() > 0.001 else Vector3.RIGHT
			var share := direction * minf(overlap * 0.5, 0.06)
			travel(a, -share)
			travel(b, share)


# --- 命中 ---------------------------------------------------------------

func _targets(team: StringName) -> Array:
	if team != &"crew":
		return living()
	# 绝大多数时候没有谁碰不着，直接给原来那一份，不另造数组。
	for foe in foes:
		if foe.untouchable():
			return foes.filter(func(one: Foe) -> bool: return not one.untouchable())
	return foes


## 结算一次打击窗口的一步，返回顿帧。
func strike(run: AttackRun, index: int) -> int:
	var s := run.def.strikes[index]
	if s.shape in [StrikeDef.Shape.CONTACT, StrikeDef.Shape.SWEEP] or s.cast_by_owner():
		# 接触和身子扫过在移动到新位置之后算；带缺口的扇形之类由出招者自己放。
		return 0
	if s.shape == StrikeDef.Shape.WAVE:
		if run.clock == s.open_tick:
			launch_wave(s.wave, run.owner.team, run.owner.global_position, run)
		return 0
	if s.place != StrikeDef.Place.FRONT:
		return _strike_away(run, index)
	if s.beam != null:
		_beam(run, s, index)
		return 0
	if s.shape == StrikeDef.Shape.SHOT:
		if run.clock == s.open_tick or (s.every_ticks > 0 and (run.clock - s.open_tick) % s.every_ticks == 0):
			_fire(run, s)
		return 0
	var owner := run.owner
	var origin := owner.global_position
	var facing: Vector3 = owner.facing
	var t0 := WeaponPath.phase(s, run.clock - 1)
	var t1 := WeaponPath.phase(s, run.clock)
	var hold := 0
	for target: Node3D in _targets(owner.team):
		if run.struck[index].has(target):
			continue
		if not WeaponPath.touches(origin, facing, s, t0, t1, target.global_position, target.radius()):
			continue
		if not clear_line(origin, target.global_position):
			continue
		hold = maxi(hold, _connect(run, index, target, origin, facing))
	if s.shot != null:
		_fling(run, s, t0, t1)
	if owner.team == &"crew":
		# 近战武器碰到子弹需要格挡能力或天赋“返”，都没有时子弹照常飞过去。远程武器靠酱抡出来的横扫也挡不了。
		if run.source == &"melee" and (talents.now.returns or triggers.granted(owner.slot, "block")):
			hold = maxi(hold, _counter(run, s, origin, facing, t0, t1))
	elif _dodge_open():
		_graze(func(at: Vector3, radius: float) -> bool:
			return WeaponPath.touches(origin, facing, s, t0, t1, at, radius) and clear_line(origin, at))
	return hold


## 一次打击打到一个目标：记名、结算、顿帧、从背后喷出后续的弹。返回出手者该顿几步。
func _connect(run: AttackRun, index: int, target: Node3D, from: Vector3, facing: Vector3) -> int:
	var s := run.def.strikes[index]
	run.struck[index][target] = true
	if not deal(target, from, s.damage * run.power, s.knockback, s.poise, {
		"action": run.id, "strike": index, "weapon": run.weapon_id,
		"source": run.source, "owner": run.owner, "deed": run.deed, "edge": run.edge, "safe_ticks": s.safe_ticks, "afflicts": s.afflicts}):
		return 0
	if target is Foe and target.jolts():
		target.hold = s.hold_ticks
	if s.back_shot != null:
		var way := target.global_position - from
		way.y = 0.0
		way = way.normalized() if way.length() > 0.05 else facing
		for shot in spray(run.owner.team, target, target.global_position, way, s.back_shot, s.back_count, spread(run.owner, s.back_spread_deg), run.owner):
			_sign(shot, run)
	return s.hold_ticks


## 落在别处的打击：锁定的瞄准处，或这一招走过的路上。范围不跟着人动，也不跟着敌人动；
## 从那个地方到目标之间有墙就打不到。敌人被推向出手的方向。
func _strike_away(run: AttackRun, index: int) -> int:
	var s := run.def.strikes[index]
	if run.clock == s.open_tick:
		note(&"strike_away", {"run": run, "strike": index})
	var t0 := WeaponPath.phase(s, run.clock - 1)
	var t1 := WeaponPath.phase(s, run.clock)
	# 每一处：[中心或路的起点, 路的终点, 朝向]。
	var spots := []
	if s.place == StrikeDef.Place.AIM:
		spots.append([run.aimed, run.aimed, run.way])
	else:
		for leg in run.path:
			spots.append([leg[0], leg[1], leg[0].direction_to(leg[1]) if leg[0].distance_to(leg[1]) > 0.05 else run.way])
	var covers := func(at: Vector3, radius: float) -> Vector3:
		for spot: Array in spots:
			var from: Vector3 = spot[0]
			var hit := false
			if s.place == StrikeDef.Place.AIM:
				hit = WeaponPath.touches(from, spot[2], s, t0, t1, at, radius)
			else:
				from = Geometry3D.get_closest_point_to_segment(at, spot[0], spot[1])
				hit = from.distance_to(at) <= s.width * 0.5 + radius
			if hit and clear_line(from, at):
				return spot[2]
		return Vector3.ZERO
	var hold := 0
	for target: Node3D in _targets(run.owner.team):
		if run.struck[index].has(target):
			continue
		var push: Vector3 = covers.call(target.global_position, target.radius())
		if push != Vector3.ZERO:
			hold = maxi(hold, _connect(run, index, target, target.global_position - push, push))
	if run.owner.team == &"foes" and _dodge_open():
		_graze(func(at: Vector3, radius: float) -> bool: return covers.call(at, radius) != Vector3.ZERO)
	if run.owner.team == &"crew" and run.source == &"melee" and talents.now.returns:
		for shot in shots:
			if _returnable(shot):
				var way: Vector3 = covers.call(shot.at, shot.def.radius)
				if way != Vector3.ZERO:
					hold = maxi(hold, _send_back(run, shot, way))
	return hold


func contact(run: AttackRun, index: int) -> void:
	var s := run.def.strikes[index]
	var origin := run.owner.global_position
	for fighter in fighters:
		# 脱离/闪避清空连续时长，不清空这次攻击对该目标的下次可伤时间。
		var record: Vector2i = run.struck[index].get(fighter, Vector2i.ZERO)
		if not fighter.alive() or fighter.slipping() or origin.distance_to(fighter.global_position) > s.reach + fighter.radius() or not clear_line(origin, fighter.global_position):
			record.x = 0
		else:
			record.x += 1
			if record.x >= s.contact_ticks and ticks >= record.y:
				if deal(fighter, origin, s.damage, s.knockback, s.poise, {
					"action": run.id, "strike": index, "weapon": 0, "source": run.source,
					"owner": run.owner, "safe_ticks": s.safe_ticks, "afflicts": s.afflicts}):
					record.y = ticks + s.every_ticks
		run.struck[index][fighter] = record


## 身子这一步盖住从 from 到 to 的一段，两头是圆的，wide 是两头各有多宽。画面画的也是这一段。
## 一次打击对一个人最多打中一次；写了 again_ticks 的，隔够那么多步可以再打中。闪过去不算打中，还留在里面照样会挨。
func sweep(run: AttackRun, index: int, from: Vector3, to: Vector3, wide: Vector2) -> void:
	var s := run.def.strikes[index]
	var origin := run.owner.global_position
	var long := maxf(from.distance_to(to), 0.0001)
	var covers := func(at: Vector3, radius: float) -> bool:
		var near := Geometry3D.get_closest_point_to_segment(at, from, to)
		return near.distance_to(at) <= lerpf(wide.x, wide.y, from.distance_to(near) / long) * 0.5 + radius and clear_line(origin, at)
	for target: Node3D in _targets(run.owner.team).duplicate():
		if run.struck[index].has(target) and (s.again_ticks <= 0 or ticks - run.struck[index][target] < s.again_ticks):
			continue
		if not covers.call(target.global_position, target.radius()):
			continue
		if deal(target, Geometry3D.get_closest_point_to_segment(target.global_position, from, to), s.damage * run.power, s.knockback, s.poise, {
			"action": run.id, "strike": index, "weapon": run.weapon_id, "source": run.source,
			"owner": run.owner, "deed": run.deed, "edge": run.edge, "safe_ticks": s.safe_ticks, "afflicts": s.afflicts}):
			run.struck[index][target] = ticks
	if run.owner.team == &"foes" and _dodge_open():
		_graze(covers)


## 一切伤害的唯一出口。返回是否打中。
func deal(target: Node3D, from: Vector3, amount: float, knockback: float, poise: float, info: Dictionary) -> bool:
	var away := target.global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.001 else Vector3.FORWARD
	info["target"] = target
	info["at"] = target.global_position
	# 由哪条触发规则造成，空表示武器或敌人直接打的。
	if not info.has("by"):
		info["by"] = triggers.cause.holder.rule.id if triggers.cause != null else &""
	# 敌人打玩家的数字照旧，只有打敌人才走公式。
	info["amount"] = _price(target, amount, info) if target is Foe else amount
	info["dealt"] = target.hurt(info.amount, away, knockback, poise, info)
	note(&"hit", info)
	# 武器一下打中共用一条血的两个身体，只报一次。道具带出来的不算。
	if info.dealt and target is Foe and info.by == &"":
		var first: Node3D = target.vitals.paired(info.get("action", 0), info.get("strike", -1), target)
		if first != null:
			note(&"both_hit", {"owner": info.get("owner"), "action": info.get("action", 0), "first": first, "second": target})
	if info.dealt:
		_infect(target, info)
	if not info.dealt and target is Fighter and target.dodging():
		_perfect(target)
	return info.dealt


## 这一下该打多少。武器直接打的走整套公式，可以暴击；道具和酱带出来的只吃自己那几项；
## 场地机关谁的加成都不吃。暴击了就在 info 里记一笔。
func _price(foe: Foe, raw: float, info: Dictionary) -> float:
	var taken := foe._taken()
	# 千层千面转出去的是已经算好的伤害，原样搬过去。
	if info.get("transferred", false):
		return raw * taken
	var owner: Variant = info.get("owner")
	var cause := triggers.cause
	if info.by == &"" and is_instance_valid(owner) and owner is Fighter:
		var edge: Edge = info.get("edge")
		if edge == null:
			edge = owner.boons.edge(owner)
			info["edge"] = edge
		info["crit"] = _lucky(edge.crit_chance)
		return Damage.weapon(raw, edge, info.has("shot"), info.crit, taken)
	if cause != null and cause.edge != null and info.by == cause.holder.rule.id:
		info["edge"] = cause.edge
		info["crit"] = cause.holder.rule.can_crit and _lucky(cause.edge.crit_chance)
		return Damage.item(raw, cause.edge, info.crit, taken)
	return Damage.bare(raw, taken)


## 每段伤害对每个目标各掷一次。没有暴击率就不掷。
func _lucky(chance: float) -> bool:
	if chance <= 0.0:
		return false
	if _luck == null:
		_luck = RandomNumberGenerator.new()
		_luck.seed = hash("%d/crit" % rng.seed)
	return _luck.randf() < chance


# --- 状态 ---------------------------------------------------------------

## 给 target 挂上一种状态，全工程只有这一个入口。带出来的那几种（冻结带冻伤、反胃带中毒）一起挂，
## 免疫、首领不吃冻结、解冻后的保护也都在这里，调用的人不用管。返回这一种有没有挂上。
## from 是施加的玩家，伤害按他那一刻的加成定下来，edge 是已有的快照；敌人或场地施加的留空。
func afflict(target: Node3D, id: StringName, from: Node3D = null, edge: Edge = null) -> bool:
	if not target.alive():
		return false
	var def := Statuses.of(id)
	if target is Foe:
		if not target.vulnerable():
			return false
		if target.parried():
			if def.stops:
				target.freeze()
			return false
	var user: Fighter = from if is_instance_valid(from) and from is Fighter else null
	if user != null and edge == null:
		edge = triggers.cause.edge if triggers.cause != null and triggers.cause.edge != null else user.boons.edge(user)
	for other in def.brings:
		afflict(target, other, from, edge)
	if target.resists(id) or target.statuses.guarded(id):
		return false
	var crew := target is Fighter
	var long := def.ticks_on(not crew and target.def.rank == FoeDef.Rank.ELITE, crew)
	var more: int = user.boons.status_longer(id) if user != null and not crew else 0
	if def.stops and not crew:
		return _ice(target, more)
	var one := Statuses.Ailment.new()
	one.def = def
	one.bite = def.crew_bite
	if user != null and not crew:
		one.from = user
		one.weapon = user.weapon.id
		one.edge = edge
		one.bite = Damage.lasting(edge.might() * def.bite, edge, user.boons.status_times(id))
		one.crit = edge.crit_chance if user.boons.status_crits() else 0.0
	var fresh: bool = target.statuses.put(one, long + more)
	if def.stops:
		target.freeze()
	note(&"status_on", {"target": target, "status": id, "at": target.global_position, "fresh": fresh})
	return true


## 冻住一只敌人。怎么冻住由它自己的 freeze 定；一直重冻也有个头，见 statuses.gd。
func _ice(foe: Foe, more: int) -> bool:
	var was: int = foe.frozen
	foe.chill_more = more
	foe.freeze()
	if foe.frozen <= 0:
		return false
	foe.frozen = maxi(mini(foe.frozen, foe.statuses.freeze_cap(foe.frozen)), was)
	return true


## 打中以后该挂的：这一招、这颗弹自己带的；玩家的武器直接打中的，再按他的加成逐种掷一次。
func _infect(target: Node3D, info: Dictionary) -> void:
	var owner: Variant = info.get("owner")
	var from: Node3D = owner if is_instance_valid(owner) else null
	for id: StringName in info.get("afflicts", []):
		afflict(target, id, from, info.get("edge"))
	if target is Foe and info.by == &"" and from is Fighter:
		var chances: Dictionary = from.boons.status_chances()
		for id: StringName in chances:
			if _roll(&"status").randf() < chances[id]:
				afflict(target, id, from, info.get("edge"))


## 现在就收掉身上的一种状态。冻着的立刻能动。
func cure(body: Node3D, id: StringName) -> void:
	if body.statuses.drop(id):
		note(&"status_off", {"target": body, "status": id, "at": body.global_position})


## 每人、每条血每步一次。时间在哪里都照走；打不动、有屏障护着的时候，只是这一跳不扣血。
func _step_statuses() -> void:
	for fighter in fighters:
		if fighter.alive():
			_step_status(fighter)
	for foe in foes:
		if foe.vitals.leads(foe) and foe.alive():
			if foe.statuses.chill(foe.frozen > 0):
				note(&"status_on", {"target": foe, "status": Statuses.FREEZE, "at": foe.global_position, "fresh": true})
			_step_status(foe)


func _step_status(body: Node3D) -> void:
	var statuses: Statuses = body.statuses
	statuses.cool()
	if statuses.on.is_empty():
		return
	for one in statuses.step():
		_gnaw(body, one)
		one.nth += 1
		if not body.alive():
			return
	for id in statuses.settle():
		note(&"status_off", {"target": body, "status": id, "at": body.global_position})


## 持续伤害跳一下。不经过 deal，也不发 hit：不算命中，碰不到连击、击退、韧性、盾和屏障层数。
func _gnaw(body: Node3D, one: Statuses.Ailment) -> void:
	var taken := 1.0
	var crit := false
	if body is Foe:
		if not one.final():
			taken = body._taken() * (one.def.boss_bite if body.def.rank == FoeDef.Rank.BOSS else 1.0)
			crit = one.crit > 0.0 and _roll(&"status").randf() < one.crit
	var info := {"target": body, "at": body.global_position, "status": one.def.id, "crit": crit, "lasting": true,
		"owner": one.from if is_instance_valid(one.from) else null, "weapon": one.weapon, "edge": one.edge,
		"amount": Damage.lasting_bite(one.weight(), crit, taken)}
	if info.amount > 0.0 and (body.wither(info.amount) if body is Foe else body.wither(info.amount, info)):
		note(&"status_bite", info)


func _roll(what: StringName) -> RandomNumberGenerator:
	if not _dice.has(what):
		_dice[what] = RandomNumberGenerator.new()
		_dice[what].seed = hash("%d/%s" % [rng.seed, what])
	return _dice[what]


## 反胃的人射出去的弹偏多少弧度。敌人、玩家、道具甩出来的都从这里过。
func _stray(shooter: Node3D) -> float:
	if not is_instance_valid(shooter) or shooter.statuses.on.is_empty():
		return 0.0
	var most: float = shooter.statuses.stray(fighters.size() > 1)
	return deg_to_rad(_roll(&"stray").randf_range(-most, most)) if most > 0.0 else 0.0


## 他是不是正踩着会烧人的地。以后做火焰地块，要不要伤他一律问这个：天赋“夏”踩上去也不算。
func scorched(fighter: Fighter) -> bool:
	return in_fire(fighter.global_position) and not fighter.resists(Statuses.BURN)


## 这里是不是能走的浅水；是不是着着火的地。由各个场地登记，见 terrain.gd。
func in_shallows(at: Vector3) -> bool:
	return Terrain.inside(Terrain.SHALLOWS, at)


func in_fire(at: Vector3) -> bool:
	return Terrain.inside(Terrain.FIRE, at)


# --- 金币 ---------------------------------------------------------------

## 玩家得到金币只走这里：道具给的、赐福给的都算，还要给天赋“财”掷一遍。
## 地上捡的由钱包那边入账（production/journey/loot.gd），它自己来问 lucky。
func earn(fighter: Fighter, amount: int, at: Vector3) -> void:
	note(&"gold", {"fighter": fighter, "amount": _put_in(fighter, amount + lucky(fighter, amount), true), "at": at})


## 天赋“开”这样白给的一笔：不吃钱包的获得加成，也不给“财”掷。
func endow(fighter: Fighter, amount: int) -> void:
	note(&"gold", {"fighter": fighter, "amount": _put_in(fighter, amount, false), "at": fighter.global_position, "endowed": true})


## 天赋“财”：刚得到这么多枚，每枚掷一次，返回该多给几枚，由调用的人一起入账。多出来的不再掷。
func lucky(fighter: Fighter, coins: int) -> int:
	var chance := talents.now.coin_chance
	var more := 0
	if chance > 0.0:
		for i in coins:
			more += 1 if _roll(&"coin").randf() < chance else 0
	if more > 0:
		note(&"lucky_coin", {"fighter": fighter, "amount": more, "at": fighter.global_position})
	return more


## 从身上拿走，最多拿到 0。返回拿走了几枚。
func take_gold(fighter: Fighter, amount: int) -> int:
	if purse == null:
		var paid := clampi(amount, 0, fighter.gold)
		fighter.gold -= paid
		return paid
	var most: int = clampi(amount, 0, purse.balance(fighter.slot))
	if most > 0:
		purse.pay(fighter.slot, most)
	fighter.gold = purse.balance(fighter.slot)
	return most


## 入账，返回真的多了几枚。有钱包时以钱包的余额为准。
func _put_in(fighter: Fighter, amount: int, boosted: bool) -> int:
	if purse == null:
		fighter.gold += amount
		return amount
	var before: int = purse.balance(fighter.slot)
	if boosted:
		purse.credit(fighter.slot, amount)
	else:
		purse.grant(fighter.slot, amount)
	fighter.gold = purse.balance(fighter.slot)
	return fighter.gold - before


# --- 爆炸 ---------------------------------------------------------------

## 一处爆炸。隔墙炸不到，skip 是已经被直接打中的那个。
func blast(team: StringName, at: Vector3, radius: float, amount: float, knockback: float, poise: float, info: Dictionary, skip: Node3D = null) -> void:
	for target: Node3D in _within(team, at, radius):
		if target != skip and target.alive():
			deal(target, at, amount, knockback, poise, info.duplicate())
	if team == &"foes" and _dodge_open():
		_graze(func(point: Vector3, body: float) -> bool:
			return point.distance_to(at) <= radius + body and clear_line(at, point))


func _within(team: StringName, at: Vector3, radius: float) -> Array:
	var key := [team, at, radius]
	if _reached.has(key):
		return _reached[key]
	var found := []
	for target: Node3D in _targets(team):
		if target.global_position.distance_to(at) <= radius + target.radius() and clear_line(at, target.global_position):
			found.append(target)
	_reached[key] = found
	return found


## 敌人的哪些弹碰得到：还在原地预警的冲锋、高抛着的都不行。
static func _returnable(shot: Shot) -> bool:
	return shot.team != &"crew" and not shot.over and shot.def.charge_ticks <= 0 and shot.def.arc_height <= 0.0


## 近战反制弹幕。有格挡能力：扫到的小弹切碎；时机对的重击把大弹拍回。
## 有天赋“返”：扫到的不分大小都打回去，重击拍大弹的那个更宽的时机也照算。
func _counter(run: AttackRun, s: StrikeDef, origin: Vector3, facing: Vector3, t0: float, t1: float) -> int:
	var hold := 0
	for shot in shots:
		if not _returnable(shot):
			continue
		var away := shot.at - origin
		away.y = 0.0
		var timed := shot.def.big and s.reflect_window.x >= 0 and run.clock >= s.reflect_window.x and run.clock <= s.reflect_window.y \
			and away.length() <= s.reach + shot.def.radius + 0.25 and away.dot(facing) >= 0.0
		if not timed and (shot.def.big and not talents.now.returns or not WeaponPath.touches(origin, facing, s, t0, t1, shot.at, shot.def.radius)):
			continue
		if timed or talents.now.returns:
			# 转着圈打到身后的，朝它来的那边送，不从自己身上穿过去。
			hold = maxi(hold, _send_back(run, shot, facing if away.dot(facing) >= 0.0 else away.normalized()))
		elif s.cuts_shots:
			shot.over = true
			note(&"cut", {"shot": shot, "owner": run.owner, "at": shot.at, "deed": run.deed})
	return hold


## 把一颗敌弹打回去，从此算这次出手打出的。大的要多顿一下。
func _send_back(run: AttackRun, shot: Shot, way: Vector3) -> int:
	shot.team = &"crew"
	shot.owner = run.owner
	shot.action_id = run.id
	shot.weapon_id = run.weapon_id
	shot.source = run.source
	shot.deed = run.deed
	shot.edge = run.edge
	shot.flight = way * shot.def.speed * RETURN_SPEED
	shot.power *= RETURN_POWER
	shot.life = shot.def.life_ticks
	shot.returned = true
	_shot_span = maxf(_shot_span, shot.def.radius + shot.flight.length() * DT)
	note(&"reflect", {"shot": shot, "owner": run.owner, "at": shot.at, "deed": run.deed})
	return 5 if shot.def.big else 2


# --- 完美闪避 -----------------------------------------------------------

func _dodge_open(projectiles := false) -> bool:
	for fighter in fighters:
		if fighter.trail.open or (projectiles and fighter.trail.active() and triggers.granted(fighter.slot, "convert")):
			return true
	return false


## 敌人的攻击扫过时，看有没有落在谁刚离开的轨迹上。covers 判断一个位置会不会被打中。
func _graze(covers: Callable) -> void:
	for fighter in fighters:
		if not fighter.trail.open:
			continue
		for at in fighter.trail.left_behind(fighter.global_position, fighter.radius()):
			if covers.call(at, fighter.radius()):
				_perfect(fighter)
				break


func _perfect(fighter: Fighter) -> void:
	if not fighter.trail.open:
		return
	fighter.trail.open = false
	note(&"perfect_dodge", {"fighter": fighter, "at": fighter.global_position})


# --- 飞行物 -------------------------------------------------------------

func _fire(run: AttackRun, s: StrikeDef) -> void:
	var facing: Vector3 = run.owner.facing
	var fired := fan(run.owner, s.shot, s.reach, s.shot_count, spread(run.owner, s.spread_deg), facing)
	for shot in fired:
		_sign(shot, run)
		_empower(shot, run)
		if s.shot.arc_height > 0.0:
			shot.start = shot.at
			shot.landing = shot.at + (run.owner.landing - shot.at).rotated(Vector3.UP, shot.veer) if shot.veer != 0.0 else run.owner.landing
	_wrap(run, fired[fired.size() / 2])
	note(&"fire", {"owner": run.owner, "at": fired[0].at, "facing": facing, "shot": s.shot})


## 天赋“麻”：玩家武器打出的扇形收窄，一圈的不收。道具甩出来的不经过这里。
func spread(shooter: Node3D, spread_deg: float) -> float:
	return spread_deg * (1.0 - talents.now.focus) if shooter is Fighter and spread_deg < 360.0 else spread_deg


## 记下这枚飞行物是哪次出手打出来的。
func _sign(shot: Shot, run: AttackRun) -> void:
	shot.owner = run.owner
	shot.action_id = run.id
	shot.weapon_id = run.weapon_id
	shot.source = run.source
	shot.power = run.power
	shot.deed = run.deed
	shot.edge = run.edge


## 攒着的弹幕加成由这次出手领走，它打出的每一颗都有。高抛弹用不上，也不会领走；
## 从敌人背后喷出的、道具和酱另外甩出来的都不经过这里。
func _empower(shot: Shot, run: AttackRun) -> void:
	if not run.owner is Fighter or shot.def.arc_height > 0.0:
		return
	if not run.claimed:
		run.claimed = true
		run.gift = run.owner.take_primed()
	if run.gift != Vector2i.ZERO:
		shot.empower(run.gift)


## 早先触发的裹酱，裹在第一枚打出来的飞行物上。
func _wrap(run: AttackRun, shot: Shot) -> void:
	if run.deed != null and not run.deed.coats.is_empty():
		shot.coat = run.deed.coats.pop_front()


## 横扫时沿途一枚枚甩出去：武器扫到哪里，就从尖端朝哪里飞。
func _fling(run: AttackRun, s: StrikeDef, t0: float, t1: float) -> void:
	for i in s.shot_count:
		var t := (i + 0.5) / s.shot_count
		if t <= t0 or t > t1:
			continue
		var angle := WeaponPath.angle(s, t)
		var out: Vector3 = run.owner.facing.rotated(Vector3.UP, angle)
		# 甩出的方向可以比武器扫过的范围收得更拢。
		var way := out if s.spread_deg <= 0.0 else Vector3(run.owner.facing).rotated(Vector3.UP, deg_to_rad(spread(run.owner, s.spread_deg)) * (t - 0.5) * s.side)
		var shot := _launch(s.shot, run.owner.team, _muzzle(run.owner.global_position, out, s.reach * 0.75), way, run.owner)
		_sign(shot, run)
		_empower(shot, run)
		_wrap(run, shot)
		note(&"fire", {"owner": run.owner, "at": shot.at, "facing": way, "shot": s.shot})


## 从目标背后朝外喷一把，方向与 way 相同。目标已经不在时，就从 at 喷出。
func spray(team: StringName, target: Node3D, at: Vector3, way: Vector3, def: ShotDef, count: int, spread_deg: float, shooter: Node3D = null) -> Array[Shot]:
	var fired: Array[Shot] = []
	var body: float = target.radius() if target != null else 0.4
	var from := _muzzle(at, way, body + def.radius + 0.05)
	for i in count:
		var turn := deg_to_rad(spread_deg) * (float(i) / (count - 1) - 0.5) if count > 1 else 0.0
		var shot := _launch(def, team, from, way.rotated(Vector3.UP, turn), shooter)
		if target != null:
			shot.struck.append(target)
		fired.append(shot)
	note(&"spray", {"at": from, "way": way, "shot": def})
	return fired


## 光束每步重新量一次长度，碰到墙和障碍物就停在那里。
func _beam(run: AttackRun, s: StrikeDef, index: int) -> void:
	var owner := run.owner
	var def := s.beam
	var facing: Vector3 = owner.facing
	var from := owner.global_position
	var to := from + facing * def.length
	var wall := _wall_hit(from + CHEST, to + CHEST)
	if not wall.is_empty():
		to = Vector3(wall.position.x, 0.0, wall.position.z)
	beams.append({"run": run, "strike": s, "from": from + facing * minf(s.reach, from.distance_to(to)), "to": to, "blocked": not wall.is_empty()})
	var beat := (run.clock - s.open_tick) % def.every_ticks == 0
	var covers := func(at: Vector3, radius: float) -> bool:
		return Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) <= def.radius + radius and clear_line(from, at)
	if beat:
		for target: Node3D in _targets(owner.team).duplicate():
			if target.alive() and covers.call(target.global_position, target.radius()):
				deal(target, target.global_position - facing, def.damage * run.power, def.knockback, def.poise, {
					"action": run.id, "strike": index, "weapon": run.weapon_id,
					"source": run.source, "owner": owner, "deed": run.deed, "edge": run.edge, "safe_ticks": s.safe_ticks, "afflicts": s.afflicts,
					"contact": touch_point(from, to, target.global_position, def.radius + target.radius())})
	if owner.team == &"foes" and _dodge_open():
		_graze(covers)


## 从一个角色身前发出一排飞行物。spread_deg 为 360 时均匀一圈。
func fan(owner: Node3D, def: ShotDef, reach: float, count: int, spread_deg: float, facing: Vector3) -> Array[Shot]:
	var fired: Array[Shot] = []
	var ring := spread_deg >= 360.0
	var muzzle := _muzzle(owner.global_position, facing, reach)
	for i in count:
		var turn := 0.0
		if ring:
			turn = float(i) / count
		elif count > 1:
			turn = float(i) / (count - 1) - 0.5
		var way := facing.rotated(Vector3.UP, deg_to_rad(spread_deg) * turn)
		var shot := _launch(def, owner.team, _muzzle(owner.global_position, way, reach) if ring else muzzle, way, owner)
		fired.append(shot)
	return fired


## 朝给定的每个方向各发一颗，都从身子中间往外算。自己排方向的招用它，比如带缺口的扇形。
func fire_along(run: AttackRun, s: StrikeDef, ways: Array[Vector3]) -> void:
	for way in ways:
		_sign(_launch(s.shot, run.owner.team, _muzzle(run.owner.global_position, way, s.reach), way, run.owner), run)
	note(&"fire", {"owner": run.owner, "at": run.owner.global_position, "facing": run.owner.facing, "shot": s.shot})


## 贴墙开火时从墙前发出，不会把弹丸生成在墙后。
func _muzzle(start: Vector3, way: Vector3, reach: float) -> Vector3:
	var out := start + way * reach
	return out if _wall_hit(start + CHEST, out + CHEST).is_empty() else start


func _launch(def: ShotDef, team: StringName, at: Vector3, direction: Vector3, shooter: Node3D = null) -> Shot:
	if shooter is Fighter and triggers.cause == null:
		def = triggers.rewrite(&"launch", shooter.slot, shooter.weapon.id, def)
	var shot := Shot.new(def)
	shot.owner = shooter
	shot.team = team
	shot.at = at
	shot.veer = _stray(shooter)
	shot.flight = (direction.rotated(Vector3.UP, shot.veer) if shot.veer != 0.0 else direction) * def.speed
	shot.cause = triggers.cause
	shots.append(shot)
	_shot_span = maxf(_shot_span, maxf(def.radius, def.span * 0.5) + def.speed * DT)
	return shot


## 在 at 放出一圈冲击波。中心就此固定，放出者可以马上接下一招。
func launch_wave(def: ShockwaveDef, team: StringName, at: Vector3, run: AttackRun = null) -> Wave:
	var wave := Wave.new(def)
	wave.team = team
	wave.at = Vector3(at.x, 0.0, at.z)
	if run != null:
		wave.owner = run.owner
		wave.action_id = run.id
		wave.source = run.source
		wave.way = run.owner.facing
	waves.append(wave)
	note(&"wave", {"wave": wave, "at": wave.at})
	return wave


## 环扫到谁就结算谁，一圈对一个人只结算一次：打中，或被他用无敌时间穿过去。
## 完美闪避只看人有没有真的碰到环，不看他刚离开的位置，否则一路往外逃也会算。
func _step_waves() -> void:
	for wave in waves:
		if wave.wait > 0:
			wave.wait -= 1
			continue
		triggers.cause = wave.cause
		var before := wave.grow()
		for target: Node3D in _targets(wave.team).duplicate():
			if wave.passed.has(target) or not wave.sweeps(before, target.global_position, target.radius()) or not (wave.def.through or clear_line(wave.at, target.global_position)):
				continue
			wave.passed[target] = true
			deal(target, wave.at, wave.damage, wave.def.knockback, 0.0, {
				"action": wave.action_id, "strike": -1, "weapon": wave.weapon_id, "source": wave.source,
				"owner": wave.owner, "wave": wave.id, "safe_ticks": wave.def.safe_ticks, "afflicts": wave.def.afflicts})
	triggers.cause = null
	waves = waves.filter(func(wave: Wave) -> bool: return not wave.over)


## 浪横着推过来。身子还在浪里时一直算，冲刺的无敌一过还没出去就会挨；打中过的不再打第二次。
func _step_surges() -> void:
	for surge in surges:
		var before := surge.advance()
		for target: Node3D in living():
			if surge.struck.has(target) or not surge.sweeps(before, target.global_position, target.radius()):
				continue
			if deal(target, target.global_position - surge.way, surge.def.damage, surge.def.knockback, 0.0, {
				"action": surge.action_id, "strike": -1, "weapon": 0, "source": &"ranged",
				"owner": surge.owner, "surge": surge.id, "safe_ticks": surge.def.safe_ticks}):
				surge.struck[target] = true
	surges = surges.filter(func(surge: Surge) -> bool: return not surge.over())


func _step_shots() -> void:
	# 这一步里新爆开的子弹丸下一步才飞。
	var count := shots.size()
	if count == 0:
		return
	var near_foes := _grid(_targets(&"crew"))
	var near_crew := _grid(living())
	var grazing := _dodge_open(true)
	for i in count:
		var shot := shots[i]
		if shot.over:
			continue
		if shot.warning > 0:
			shot.warning -= 1
			continue
		triggers.cause = shot.cause
		if shot.def.arc_height > 0.0:
			shot.life -= 1
			if is_instance_valid(shot.locked) and shot.locked.alive():
				shot.landing = shot.locked.global_position
			shot.at = shot.start.lerp(shot.landing, 1.0 - float(shot.life) / shot.def.life_ticks)
			if shot.life == 0:
				var victim: Node3D
				if is_instance_valid(shot.locked) and shot.locked.vulnerable():
					victim = shot.locked
					_land(shot, victim, shot.start)
				if shot.def.trail_ticks > 0:
					stain(shot.at, shot.def.blast_radius, shot.def.trail_ticks, shot.def.slide_speed)
				_finish(shot, victim)
			continue
		var from := shot.at
		var heading := shot.flight.normalized()
		var to := from + shot.flight * DT
		var wall := _wall_hit(from + CHEST, to + heading * shot.def.radius + CHEST)
		if shot.def.over_water and Footing.is_channel(wall):
			# 水道从上面飞过去，再看它后面有没有别的挡着。
			wall = _wall_hit(wall.position + heading * 0.02, to + heading * shot.def.radius + CHEST)
		if not wall.is_empty():
			to = wall.position - CHEST - heading * shot.def.radius
		var crew := shot.team == &"crew"
		if grazing and not crew:
			_graze_shot(shot, from, to)
			if shot.over:
				continue
		var near: Variant = (near_foes if crew else near_crew).get(Vector2i(floori(from.x / CELL), floori(from.z / CELL)))
		shot.at = to
		shot.life -= 1
		if shot.def.trail_radius > 0.0:
			stain(to, shot.def.trail_radius, shot.def.trail_ticks, shot.def.slide_speed)
		if near != null and (shot.pierce != 0 or shot.def.span > 0.0):
			_plough(shot, from, to, near)
			if shot.over:
				continue
			near = null
		var victim: Node3D = _first_touched(shot, from, to, near) if near != null else null
		if victim != null:
			_land(shot, victim, from)
			_finish(shot, victim)
		elif shot.life <= 0 or (not wall.is_empty() and not _rebound(shot, wall, from)):
			_finish(shot, null)
	triggers.cause = null
	var kept := 0
	for shot in shots:
		if not shot.over:
			shots[kept] = shot
			kept += 1
	shots.resize(kept)


## 撞墙折回来：只在水平面里算，入射角等于反射角，每步最多折一次，不多给飞行时间。
## 水道只有一米高，不算墙，照旧停在那里。折不了的返回假。
func _rebound(shot: Shot, wall: Dictionary, from: Vector3) -> bool:
	var face := Vector3(wall.normal.x, 0.0, wall.normal.z)
	var heading := shot.flight.normalized()
	if shot.bounce <= 0 or face.length() < 0.1 or heading.dot(face) >= 0.0 or Footing.is_channel(wall):
		return false
	# 贴着墙角时，按弹的大小往回让会让到身后那堵墙里去，那就留在原地转向。
	if (shot.at - from).dot(heading) < 0.0:
		shot.at = from
	shot.bounce -= 1
	shot.flight = shot.flight.bounce(face.normalized())
	# 换一本新的已中名单。不能清空原来那本，几颗弹可能共用它。
	var none: Array[Node3D] = []
	shot.struck = none
	note(&"wall_bounce", {"shot": shot, "at": shot.at, "wall": wall.position - CHEST, "way": heading, "normal": face.normalized()})
	return true


## 能穿透的弹和一道浪：一路上碰到的都打，每个只打一次。
func _plough(shot: Shot, from: Vector3, to: Vector3, near: Array) -> void:
	var def := shot.def
	var heading := shot.flight.normalized()
	if shot.pierce > 0 and near.size() > 1:
		near = near.duplicate()
		near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return a.global_position.dot(heading) < b.global_position.dot(heading))
	for target: Node3D in near:
		if not target.alive() or (target is Fighter and target.slipping()) or not _in_way(shot, from, to, target.global_position, target.radius()):
			continue
		if def.span > 0.0 and not clear_line(to, target.global_position):
			continue
		if def.carry > 0.0 and target is Foe:
			target.swept = shot.flight * minf(def.carry / target.def.weight, 1.0)
		if target in shot.struck:
			continue
		shot.struck.append(target)
		_land(shot, target, target.global_position - heading if def.span > 0.0 else from)
		shot.passed += 1
		if shot.pierce == 0:
			_finish(shot, target)
			return
		shot.pierce = maxi(shot.pierce - 1, -1)


## 一颗弹在这一步扫过的范围。有宽度的按横着的一道算。
static func _in_way(shot: Shot, from: Vector3, to: Vector3, at: Vector3, body: float) -> bool:
	var reach := shot.def.radius + body
	if shot.def.span <= 0.0:
		return Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) <= reach
	var heading := shot.flight.normalized()
	var away := at - from
	var along := away.dot(heading)
	return along >= -reach and along <= from.distance_to(to) + reach and absf(away.dot(heading.cross(Vector3.UP))) <= shot.def.span * 0.5 + body


## 沿 from → to 过来的东西，最先碰到 at 处目标的是哪一点。命中信息里的 contact 就是它，正面免伤的敌人靠它认方向。
static func touch_point(from: Vector3, to: Vector3, at: Vector3, reach: float) -> Vector3:
	var way := from.direction_to(to)
	var along := (at - from).dot(way)
	var aside := (from + way * along).distance_squared_to(at)
	return from + way * clampf(along - sqrt(maxf(reach * reach - aside, 0.0)), 0.0, from.distance_to(to))


## 直接打中一个目标：结算伤害，再从他背后喷出后续的弹。
func _land(shot: Shot, victim: Node3D, from: Vector3) -> void:
	var info := _shot_info(shot)
	info["contact"] = from if shot.def.arc_height > 0.0 or shot.def.span > 0.0 else touch_point(from, shot.at, victim.global_position, shot.def.radius + victim.radius())
	deal(victim, from, shot.def.damage * shot.power, shot.def.knockback, shot.def.poise * (3.0 if shot.returned else 1.0), info)
	if shot.def.back_shot != null:
		for child in spray(shot.team, victim, victim.global_position, shot.flight.normalized(), shot.def.back_shot, shot.def.back_count, spread(shot.owner, shot.def.back_spread_deg) if shot.cause == null else shot.def.back_spread_deg, shot.owner):
			_inherit(child, shot)
	if shot.def.bursts() == ShotDef.Blast.ON_HIT:
		note(&"blast", {"at": info.contact, "radius": shot.def.blast_radius, "by": &"", "shot": shot, "faint": crowded(shot.owner, info.contact)})
		_explode(shot, info.contact, victim)
	if shot.coat != null:
		_pop_coat(shot, victim.global_position)


## 裹着的酱在落点炸开，算在那次触发名下。
func _pop_coat(shot: Shot, at: Vector3) -> void:
	var was := triggers.cause
	triggers.cause = shot.coat
	shot.coat = null
	var rule := triggers.cause.holder.rule
	note(&"blast", {"at": at, "radius": rule.radius, "by": rule.id, "faint": crowded(shot.owner, at)})
	blast(shot.team, at, rule.radius, rule.value, rule.knockback, 0.0, {"action": 0, "strike": -1, "weapon": shot.weapon_id, "source": &"food", "owner": shot.owner})
	triggers.cause = was


func _inherit(child: Shot, shot: Shot) -> void:
	child.owner = shot.owner
	child.action_id = shot.action_id
	child.weapon_id = shot.weapon_id
	child.source = shot.source
	child.power = shot.power
	child.deed = shot.deed
	child.edge = shot.edge


## 每个目标登记到它可能被碰到的全部格子里，弹丸只查自己所在的一格，不必逐个比对。
func _grid(bodies: Array) -> Dictionary:
	var cells := {}
	for body: Node3D in bodies:
		var at := body.global_position
		var reach: float = body.radius() + _shot_span + 0.01
		for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
			for z in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
				var cell := Vector2i(x, z)
				if cells.has(cell):
					cells[cell].append(body)
				else:
					cells[cell] = [body]
	return cells


## 普通完闪只报一次；有转换能力的轨迹可继续拦下后续飞行物。
func _graze_shot(shot: Shot, from: Vector3, to: Vector3) -> void:
	for fighter in fighters:
		var convertible := shot.def.charge_ticks == 0 and fighter.trail.active() and fighter.alive() and triggers.granted(fighter.slot, "convert")
		if not fighter.trail.open and not convertible:
			continue
		var spots := fighter.trail.projectile_path(fighter.global_position, fighter.radius()) if convertible else fighter.trail.left_behind(fighter.global_position, fighter.radius())
		if fighter.dodging():
			spots.append(fighter.global_position)
		for at in spots:
			if _in_way(shot, from, to, at, fighter.radius()):
				_perfect(fighter)
				if convertible and _effects.convert(fighter, Geometry3D.get_closest_point_to_segment(at, from, to)):
					shot.over = true
					return
				break


func _shot_info(shot: Shot) -> Dictionary:
	return {"action": shot.action_id, "strike": -1, "shot": shot.id, "weapon": shot.weapon_id,
		"source": shot.source, "owner": shot.owner, "deed": shot.deed, "edge": shot.edge, "safe_ticks": shot.def.safe_ticks, "afflicts": shot.def.afflicts}


func _first_touched(shot: Shot, from: Vector3, to: Vector3, near: Array) -> Node3D:
	var best: Node3D
	var nearest := INF
	for target: Node3D in near:
		if target is Fighter and (target.slipping() or not target.alive()):
			continue
		if not shot.struck.is_empty() and target in shot.struck:
			continue
		var at := target.global_position
		var point := Geometry3D.get_closest_point_to_segment(at, from, to)
		if point.distance_to(at) <= shot.def.radius + target.radius():
			var along := from.distance_squared_to(point)
			if along < nearest:
				nearest = along
				best = target
	return best


## 一颗弹到头了。会不会炸看它是哪一种，见 shot_def.gd。
func _finish(shot: Shot, victim: Node3D) -> void:
	shot.over = true
	var kind := shot.def.bursts()
	var bang := kind == ShotDef.Blast.ON_END or (kind == ShotDef.Blast.ON_FOE and victim != null)
	note(&"shot_end", {"shot": shot, "at": shot.at, "hit": victim != null, "bang": bang, "faint": bang and crowded(shot.owner, shot.at)})
	if shot.coat != null:
		_pop_coat(shot, shot.at)
	if bang:
		_explode(shot, shot.at, victim)


## 在 at 炸开，victim 已经吃过直击，不再吃这一次爆炸。自爆弹自己用不上的加成传给炸出来的小弹。
func _explode(shot: Shot, at: Vector3, victim: Node3D) -> void:
	if shot.def.blast_radius > 0.0:
		blast(shot.team, at, shot.def.blast_radius, shot.def.blast_damage * shot.power, shot.def.knockback, shot.def.blast_poise, _shot_info(shot), victim)
	if shot.def.burst_shot == null:
		return
	var turn := shot.flight.normalized()
	for i in shot.def.burst_count:
		var child := _launch(shot.def.burst_shot, shot.team, at, turn.rotated(Vector3.UP, TAU * (i + 0.5) / shot.def.burst_count), shot.owner)
		_inherit(child, shot)
		if shot.def.self_destructs() and shot.gift != Vector2i.ZERO:
			child.empower(shot.gift)


## 爆炸特效避让，一切爆炸共用：同一个玩家刚在旁边炸过，这一处的画面和声音就收着点。
## 只告诉画面和声音，判定和伤害从不问它。敌人的、别的玩家的、隔得远的都照常。
func crowded(owner: Variant, at: Vector3) -> bool:
	if not is_instance_valid(owner) or not owner is Fighter:
		return false
	var past: Array = _loud[owner.slot].filter(func(one: Array) -> bool: return ticks - one[1] <= CROWD_TICKS)
	_loud[owner.slot] = past
	if past.any(func(one: Array) -> bool: return one[0].distance_to(at) < CROWD_REACH):
		return true
	past.append([at, ticks])
	return false
