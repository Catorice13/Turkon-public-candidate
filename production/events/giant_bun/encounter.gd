extends "res://combat/battle.gd"
## Isolated event adapter. No single-use map gate, no second ticking battle.
const Draw = preload("draw.gd")
const BUN = preload("res://combat/content/bun.tres")
const JIAO = preload("res://combat/content/jiao.tres")
const ARENA := Vector3(32, 0, 0)
const RADIUS := 7.0
const ARRIVAL := 54
const PICKUP := 1.42
const POOL_RADIUS := 1.85

class Idol extends Foe:
	func step() -> void:
		pass

	func freeze() -> void:
		pass

	func hurt(_amount: float, _away: Vector3, _knockback: float, _impact: float, info: Dictionary) -> bool:
		battle.knock(info)
		# It isn't a hit for damage, trigger chains or rewards.
		return false

class Champion extends Foe:
	var landing := Vector3.ZERO
	var start := Vector3.ZERO
	var second := false

	func armored() -> bool:
		return state == State.ATTACK

	func contact_active() -> bool:
		return state == State.ATTACK

	func _roam() -> Vector3:
		var motion := super._roam()
		if state == State.ATTACK:
			start = global_position
			landing = start
			push = Vector3.ZERO
		return motion

	func _attack() -> Vector3:
		var open := run.def.first_open()
		var lift := open - 19
		if run.clock < lift - 8:
			track(10.0)
			if target != null:
				landing = battle.inside_arena(start + (target.global_position - start).limit_length(4.6), radius())
		run.advance(battle)
		var at := start.lerp(landing, smoothstep(lift, open - 1, run.clock))
		if run.finished():
			if second:
				second = false
				recover()
			else:
				second = true
				start = global_position
				landing = start
				run = AttackRun.new(def.attacks[0], self)
				run.kind = &"foe"
		return at - global_position

	func freeze() -> void:
		second = false
		super.freeze()

var draw: Draw
var idol: Idol
var half: float
var below := false
var drop := Vector3.ZERO
var last_down := ARENA
var review := ""
var _fresh := {}
var _held := [false, false, false, false]
var _intent := [false, false, false, false]


func setup(room_seed: int, route: String) -> void:
	rng.seed = room_seed
	draw = Draw.new(room_seed)
	half = draw.diameter * 0.5 + 1.9
	review = route
	var shell: FoeDef = BUN.duplicate(true)
	shell.behavior = Idol
	shell.practice = true
	shell.rooted = true
	shell.radius = draw.diameter * 0.47
	idol = add_foe(shell, Vector3.ZERO)
	idol.state = Foe.State.ROAM
	idol.facing = -PartyFrame.ahead()


func spawn(slot: int) -> Vector3:
	if below:
		return entry()
	var angle: float = [-0.92, 0.98, -1.62, 1.65][slot]
	return (-PartyFrame.ahead() * cos(angle) + PartyFrame.right() * sin(angle)) * (half - 0.89)


static func entry() -> Vector3:
	return ARENA - PartyFrame.ahead() * 3.95


func pool_center() -> Vector3:
	return ARENA if below else Vector3.ZERO


func ready_in_pool(f: Fighter) -> bool:
	return f.global_position.distance_squared_to(pool_center()) <= POOL_RADIUS * POOL_RADIUS \
		and f.standing() and f.state == Fighter.State.FREE and f.rescue_target == null


func note(kind: StringName, data := {}) -> void:
	if kind == &"commit" and draw != null and draw.phase == Draw.READY:
		var action: AttackRun = data.run
		if action.owner is Fighter and action.kind in [&"combo", &"charge"] and _intent[action.owner.slot]:
			if on_island(action.owner.global_position):
				_fresh[action.id] = action.deed
	super.note(kind, data)


func knock(info: Dictionary) -> void:
	if draw.phase != Draw.READY or info.get("by", &"") != &"":
		return
	var owner := info.get("owner") as Fighter
	if owner == null or not owner.alive() or not on_island(owner.global_position):
		return
	if info.get("deed") == null or _fresh.get(info.get("action")) != info.deed:
		return
	var ticket := -1
	match review:
		"elite": ticket = 99
		"battle": ticket = 95
		"gifts": ticket = 75 if draw.used == 1 else 0
	if draw.hit(ticket):
		_fresh.clear()
		var side := 1.0 if owner.global_position.dot(PartyFrame.right()) > 0.0 else -1.0
		drop = (-PartyFrame.ahead() * 0.92 + PartyFrame.right() * side * 0.39) * (half - 0.88)
		note(&"knock", {"at": owner.global_position})


func on_island(at: Vector3) -> bool:
	for i in 8:
		if at.dot(Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4.0)) > half:
			return false
	return true


func inside_arena(at: Vector3, radius: float) -> Vector3:
	return ARENA + (at - ARENA).limit_length(RADIUS - radius)


func travel(body: CharacterBody3D, motion: Vector3) -> void:
	super.travel(body, motion)
	if body == idol:
		return
	var radius: float = body.radius()
	if below:
		body.global_position = inside_arena(body.global_position, radius)
		return
	var p := body.global_position
	# Short exit pier for testing the lock. Also pull in anyone already on it.
	if not draw.locked() and p.x < -half + radius and absf(p.z) < 1.15 - radius:
		p.x = maxf(p.x, -half - 2.6 + radius)
	else:
		for i in 8:
			var n := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4.0)
			p -= n * maxf(0.0, n.dot(p) - half + radius)
	if is_instance_valid(idol) and p.length() < idol.radius() + radius:
		p = p.normalized() * (idol.radius() + radius)
	body.global_position = p


func advance(frames: Array) -> void:
	events.clear()
	if draw.phase in [Draw.DIVE, Draw.RETURN]:
		return
	draw.step()
	if draw.waiting() and draw.age == 0:
		_retire()
	if draw.phase == Draw.CAMEO:
		# The insert follows the five playable seconds; no combat input carries through.
		if draw.age == 0:
			shots.clear()
			beams.clear()
		super.step(fighters.map(func(_f): return InputFrame.new()))
		return
	if draw.phase == Draw.FIGHT and draw.age == ARRIVAL:
		_spawn_wave()
	if draw.phase == Draw.PRIZE and draw.used == 3 and is_instance_valid(idol):
		_retire()
	for f in fighters:
		if frames[f.slot].attack:
			_intent[f.slot] = draw.phase == Draw.READY and on_island(f.global_position)
	super.step(frames)
	# Keep only active actions and travelling projectiles. Misses must not retain
	# attack records for the lifetime of an unplayed island.
	if not _fresh.is_empty():
		var active := {}
		for f in fighters:
			if f.run != null:
				active[f.run.id] = true
		for shot in shots:
			active[shot.action_id] = true
		for key in _fresh.keys():
			if not active.has(key):
				_fresh.erase(key)
	var interacted := false
	for f in fighters:
		var pressed: bool = f.input.interact_held and not _held[f.slot]
		_held[f.slot] = f.input.interact_held
		if draw.locked() and not below:
			travel(f, Vector3.ZERO)
		if not interacted and pressed and f.alive() and draw.phase == Draw.PRIZE and draw.age >= 24 and f.global_position.distance_to(drop) <= PICKUP:
			interacted = true
			if draw.take():
				_intent.fill(false)
				note(&"claimed", {"at": drop})
			else:
				note(&"opened", {"at": drop})
	if draw.waiting():
		# Re-evaluate after movement and rescues. A downed fighter travels, but cannot vote.
		var party := living()
		draw.gather(not party.is_empty() and party.all(ready_in_pool))
		if not draw.waiting():
			_retire()
		return
	if draw.phase == Draw.FIGHT and draw.age >= ARRIVAL and enemies_left() == 0 and not living().is_empty():
		for shot in shots:
			if shot.team == &"foes":
				return
		for e in events:
			if e.kind == &"foe_down":
				last_down = e.at
		draw.clear()


func _retire() -> void:
	if is_instance_valid(idol):
		foes.erase(idol)
		idol.queue_free()
		idol = null
	shots.clear()
	beams.clear()
	patches.clear()


func arrive(spots: Array[Vector3]) -> void:
	below = draw.phase == Draw.DIVE
	for i in fighters.size():
		fighters[i].relocate(spots[i], 60)
	if not below:
		drop = PartyFrame.right() * 1.15
	draw.arrive()


func _spawn_wave() -> void:
	if draw.outcome == Draw.MOB:
		for i in 3:
			var enemy: FoeDef = (JIAO if i == 1 else BUN).duplicate(true)
			enemy.max_hp = 20.0 + 5.0 * fighters.size()
			add_foe(enemy, ARENA + PartyFrame.right() * (i - 1) * 3.8 + PartyFrame.ahead() * (2.0 if i == 1 else 0.15))
		return
	var def: FoeDef = BUN.duplicate(true)
	def.label = "大白胖肉包"
	def.id = &"giant_bun"
	def.behavior = Champion
	def.rank = FoeDef.Rank.ELITE
	def.radius = draw.diameter * 0.42
	def.weight = 5.0
	def.max_hp = 96.0 + 36.0 * (fighters.size() - 1)
	def.attack_range = 6.5
	def.keep_range = Vector2(1.85, 2.5)
	def.rest_ticks = Vector2i(46, 60)
	var slam := def.attacks[0]
	slam.total_ticks = 64
	slam.lunge = 0.0
	slam.commit_tick = 52
	slam.strikes[0].open_tick = 52
	slam.strikes[0].close_tick = 54
	slam.strikes[0].reach = def.radius + 0.62
	var champion := add_foe(def, ARENA)
	champion.state = Foe.State.ROAM
	champion.rest = 35
