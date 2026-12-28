extends CharacterBody3D
## 敌人共用的移动、时间线和受击处理。特殊行为由定义选取子类。

enum State { ENTER, ROAM, ATTACK, STAGGER }

const FoeDef = preload("data/foe_def.gd")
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
var hp := 0.0
var poise := 0.0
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
var last_motion := Vector3.ZERO
var _glide := Vector3.ZERO

var _attack_index := 0
var _retarget := 0
var _quiet := 0
var _side := 1.0


func setup(definition: FoeDef, rng: RandomNumberGenerator) -> void:
	def = definition
	hp = def.max_hp
	poise = def.poise
	rest = rng.randi_range(def.rest_ticks.x, def.rest_ticks.y)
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


func radius() -> float:
	return def.radius


func alive() -> bool:
	return hp > 0.0


func vulnerable() -> bool:
	return alive() and state != State.ENTER


func freeze() -> void:
	if not vulnerable() or def.rank == FoeDef.Rank.BOSS:
		return
	frozen = 120 if def.rank == FoeDef.Rank.ELITE else 240
	run = null
	hold = 0
	push = Vector3.ZERO
	swept = Vector3.ZERO
	last_motion = Vector3.ZERO
	_glide = Vector3.ZERO
	_enter(State.ROAM)


func step() -> void:
	if not alive():
		return
	flash = maxi(flash - 1, 0)
	if frozen > 0:
		frozen -= 1
		swept = Vector3.ZERO
		return
	state_ticks += 1
	push = push.move_toward(Vector3.ZERO, PUSH_FADE * DT)
	_quiet += 1
	if _quiet > 90:
		poise = def.poise
	var motion := Vector3.ZERO
	if hold > 0:
		hold -= 1
	else:
		match state:
			State.ENTER:
				if state_ticks >= ENTER_TICKS:
					_enter(State.ROAM)
			State.ROAM:
				motion = _roam()
			State.ATTACK:
				motion = _attack()
			State.STAGGER:
				if state_ticks >= def.stagger_ticks:
					poise = def.poise
					_enter(State.ROAM)
	var before := global_position
	var slide: float = battle.floor_speed(before)
	if state == State.ROAM and slide > 0.0:
		_glide = _glide.move_toward(motion * slide, (5.0 if motion.is_zero_approx() else 12.0) * DT * DT)
		motion = _glide
	else:
		_glide = motion if state == State.ROAM else Vector3.ZERO
	battle.travel(self, motion + (push + swept) * DT)
	swept = Vector3.ZERO
	last_motion = global_position - before


func _enter(next: State) -> void:
	state = next
	state_ticks = 0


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


func contact_active() -> bool:
	return false


func anchored() -> bool:
	return def.rooted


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
	rest = battle.rng.randi_range(def.rest_ticks.x, def.rest_ticks.y)
	_enter(State.ROAM)


func _face(direction: Vector3, rate: float) -> void:
	var angle := facing.signed_angle_to(direction, Vector3.UP)
	facing = facing.rotated(Vector3.UP, clampf(angle, -rate * DT, rate * DT)).normalized()


func hurt(amount: float, away: Vector3, knockback: float, impact: float, _info: Dictionary) -> bool:
	if not vulnerable() or (run != null and run.safe()):
		return false
	hp = maxf(hp - amount, 0.0)
	flash = 6
	if armored() or frozen > 0:
		return true
	_quiet = 0
	poise -= impact
	push += away * sqrt(2.0 * PUSH_FADE * knockback / def.weight)
	if hp > 0.0 and poise <= 0.0 and state != State.STAGGER:
		run = null
		rest = maxi(rest, 20)
		_enter(State.STAGGER)
	return true
