extends "sushi.gd"
## 鱼籽寿司。string 一小串追踪的小鱼籽；big_roe 先往后跳开，在头上搓一颗大的再扔出来；
## shades 海苔影分身：三个围住人轮流甩手里剑，假的头上没有鱼籽。

const RoeDef = preload("../data/roe_def.gd")
const BigRoe = preload("big_roe.gd")
const Shade = preload("roe_shade.gd")

## 正轮到哪个身子甩，还有几步出手。画面照着抬手、画预警。
var thrower: Node3D
var throw_left := 0
## 第一次打错以后，真身要对准谁放那一把大的，还有几步。
var grudge: Node3D
var grudge_left := 0
## 这一次分身打错过几次。
var wrong := 0

var _big: BigRoe
var _shades: Array[Shade] = []
var _volley := 0
var _next_throw := 0
var _fooled: Array[Node3D] = []


func let_go() -> void:
	if is_instance_valid(_big) and _big.on_head():
		_big.leaving = true
	_drop_shades()
	super()


func _drop_shades() -> void:
	for shade in _shades:
		if is_instance_valid(shade):
			shade.leaving = true
	_shades.clear()
	_fooled.clear()
	thrower = null
	grudge = null


## 分身已经围上来了，打中哪个算哪个。
func split() -> bool:
	return acting(&"shades") and run.clock >= def.smoke_ticks


func hurt(amount: float, away: Vector3, knockback: float, impact: float, info: Dictionary) -> bool:
	if not super(amount, away, knockback, impact, info):
		return false
	if split() and alive() and by_hand(info):
		crack(&"shades")
	return true


static func by_hand(info: Dictionary) -> bool:
	return Shade.by_hand(info)


func _act() -> void:
	match run.def.id:
		&"string":
			_string()
		&"big_roe":
			_big_one()
		&"shades":
			_shadow()


# --- 小鱼籽 -------------------------------------------------------------

func _string() -> void:
	if run.clock == 1:
		chase_next()
	track(7.0)
	var since := run.clock - run.def.first_open()
	if since < 0 or since % def.small_every != 0 or since / def.small_every >= def.small_count or target == null:
		return
	var way := facing.rotated(Vector3.UP, (0.55 if (since / def.small_every) % 2 == 0 else -0.55))
	var roe: Node3D = counter.serve(def.small, global_position + way * 1.0, self)
	roe.send(target, way)
	battle.note(&"cast", {"foe": self, "move": &"string", "at": roe.global_position})


func _last_release() -> int:
	return run.def.first_open() + def.small_every * (def.small_count - 1) if run.def.id == &"string" else super()


# --- 坐在传送带上：一把一把地撒 -----------------------------------------

## 撒的时候朝哪边，第一把出手时定死，后面几把的空当才跟得住。
var spray_way := Vector3.ZERO


func _ride_act() -> void:
	if _ride_release(0.0):
		spray_way = facing
	var since := run.clock - run.def.first_open()
	if since < 0 or since % def.spray_every != 0 or since / def.spray_every >= def.spray_volleys:
		return
	# 一把多一把少，后一把从前一把的空当里过。
	var fewer: int = (since / def.spray_every) % 2
	var step: float = def.spray_spread / (def.spray_count - 1)
	for shot in battle.fan(self, def.spray, 0.9, def.spray_count - fewer, def.spray_spread - step * fewer, spray_way):
		shot.owner = self
		shot.action_id = run.id


# --- 大鱼籽 -------------------------------------------------------------

func _hop_goal() -> Vector3:
	return counter.far_spot(global_position, run.def.aim_reach)


func _big_one() -> void:
	_to = global_position + _hop(_fresh())
	if airborne() or run.clock < 2:
		return
	track(7.0)
	var up := run.def.segments[-1].from_tick
	if run.clock == up:
		_big = counter.serve(def.big, _to, self)
		counter.big_roe = _big
	if run.clock == run.def.first_open() and is_instance_valid(_big) and _big.alive():
		if target == null or not target.alive():
			target = next_prey()
		_big.send(target, facing)
		battle.note(&"cast", {"foe": self, "move": &"big_roe", "at": global_position})


## 头上那颗搓到几成。没在搓是 0。
func rubbing() -> float:
	return _big.grown() if is_instance_valid(_big) and _big.on_head() else 0.0


## 还没扔出来就被打爆了。
func big_popped() -> void:
	crack(&"big_roe")


# --- 海苔影分身 ---------------------------------------------------------

func _shadow() -> void:
	if run.clock == 1:
		chase_next()
		wrong = 0
		_volley = 0
		_next_throw = def.star_every
		battle.note(&"smoke", {"foe": self, "at": global_position})
	if target == null or not target.alive():
		target = next_prey()
		if target == null:
			return
	if run.clock < def.smoke_ticks:
		return
	if run.clock == def.smoke_ticks:
		for i in 2:
			_shades.append(counter.serve(def.shade, global_position, self))
		_surround()
	track(9.0)
	_answer()
	if run == null:
		return
	if grudge != null:
		_settle_grudge()
		return
	var around := bodies()
	_next_throw -= 1
	if _next_throw == def.star_warn:
		thrower = around[_volley % around.size()]
	throw_left = maxi(_next_throw, 0)
	if _next_throw > 0:
		return
	if not is_instance_valid(thrower) or not thrower.alive():
		thrower = self
	_stars(thrower, target, def.star_count, def.star_spread)
	thrower = null
	_volley += 1
	_next_throw = def.star_every
	if _volley >= def.star_volleys:
		run.clock = run.def.total_ticks
	elif _volley % def.star_regroup == 0:
		_surround()


## 真身和还没散的假身，围着站的次序。
func bodies() -> Array[Node3D]:
	var out: Array[Node3D] = [self]
	for shade in _shades:
		if is_instance_valid(shade) and shade.alive() and not shade.leaving:
			out.append(shade)
	return out


## 散一阵烟，真身和还在的假身重新站到人四周，谁站哪随机。
func _surround() -> void:
	var middle: Vector3 = counter.inside(target.global_position, def.shade_far + 0.6)
	var turn: float = battle.rng.randf() * TAU
	var around := bodies()
	for i in around.size():
		var at: Vector3 = middle + Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / around.size()) * def.shade_far
		battle.note(&"smoke", {"foe": self, "at": around[i].global_position})
		around[i].global_position = at
		battle.note(&"smoke", {"foe": self, "at": at})
	_to = global_position
	facing = _toward(target.global_position)


func _toward(at: Vector3) -> Vector3:
	var away := at - global_position
	away.y = 0.0
	return away.normalized() if away.length() > 0.05 else facing


func _stars(from: Node3D, prey: Node3D, count: int, spread: float) -> void:
	var far := from.global_position.distance_to(prey.global_position)
	var way := ahead_of(prey, far / def.star.speed * 60.0 * run.def.lead) - from.global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else facing
	for shot in battle.fan(from, def.star, 0.9, count, spread, way):
		shot.owner = self
		shot.action_id = run.id
	battle.note(&"cast", {"foe": self, "move": &"shades", "at": from.global_position})


## 有人打散了一个假的。真身同一步也被打中时，那一下已经破招，轮不到这里。
func fooled(who: Node3D) -> void:
	_fooled.append(who)


func _answer() -> void:
	if _fooled.is_empty():
		return
	var who: Node3D = _fooled[0]
	_fooled.clear()
	wrong += 1
	battle.note(&"fooled", {"foe": self, "nth": wrong, "who": who, "at": global_position})
	if wrong == 1:
		grudge = who
		grudge_left = def.rage_warn
		thrower = null
		return
	# 第二次：分身不要了，不累趴，直接快着手开始新的一轮。
	_drop_shades()
	run = null
	_enter(State.ROAM)
	tempo = def.fury
	_turns = 0


func _settle_grudge() -> void:
	if not grudge.alive():
		grudge = target
	_face(_toward(grudge.global_position), 20.0)
	grudge_left -= 1
	if grudge_left > 0:
		return
	_stars(self, grudge, def.rage_count, def.rage_spread)
	grudge = null
	_next_throw = def.star_every + 10
