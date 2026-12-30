extends "leaper.gd"
## 青团碗，和花生之心共用一条血、一条韧性，两边怎么配合见 duo.gd。
## 撒芝麻——转向锁定以后，按打击里的 fan 一波波撒，空着的那一格每波往同一边挪；
## 打水漂——leaper.gd 的跳，贴着水面连跳三下，最后一下直接去离它最近的人那里。

const Duo = preload("duo.gd")

## 这次撒芝麻从哪一头数起，决定缺口往哪边挪。
var _side_first := 1.0


func joined(mate: Node3D) -> void:
	duo = Duo.new(self, mate)
	mate.duo = duo


## 倒下时，小青团已经撒出来的芝麻也一起收掉。
func _call_off() -> void:
	super()
	for shot: RefCounted in battle.shots:
		if is_instance_valid(shot.owner) and shot.owner.get("keeper") == self:
			shot.over = true


func _begin(action: AttackRun.ActionDef) -> void:
	super(action)
	_side_first = 1.0 if battle.rng.randf() < 0.5 else -1.0


func _attack() -> Vector3:
	run.advance(battle)
	var fresh := _fresh()
	var motion := _hop(fresh) if run.def.gesture == "slam" else _pour()
	if run.finished():
		recover()
	return motion


# --- 撒芝麻 -------------------------------------------------------------

func _pour() -> Vector3:
	if run.clock == 1:
		chase_next()
	# 画出范围以前就定住朝向，三波都不再转。
	if run.clock < run.def.commit_tick:
		track(9.0)
	for i in run.def.strikes.size():
		var strike := run.def.strikes[i]
		if run.clock == strike.open_tick:
			battle.fire_along(run, strike, strike.fan.ways(facing, gap_of(i)))
	return Vector3.ZERO


## 第 wave 波空着哪一格。
func gap_of(wave: int) -> int:
	return run.def.strikes[wave].fan.gap_at(wave, _side_first)


## 马上要撒第几波，也就是地上该画哪一波。没有就是 -1。
func pouring() -> int:
	if state != State.ATTACK or run.def.gesture == "slam":
		return -1
	for i in run.def.strikes.size():
		var left := run.def.strikes[i].open_tick - run.clock
		if left > 0 and left <= run.def.strikes[i].fan.warn_ticks:
			return i
	return -1


# --- 打水漂 -------------------------------------------------------------

## 最后一跳不换着追，谁离得最近就去谁那里。
func _mark_prey() -> void:
	if _lift(run.segment_index() + 4) > 0.0:
		super()
	else:
		target = battle.nearest_fighter(global_position)
