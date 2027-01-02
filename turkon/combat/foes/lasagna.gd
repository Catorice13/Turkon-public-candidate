extends "../foe.gd"

const REFILL := 180
const SHEETS := 5
const COST := 0.10
const LOCK_TICKS := 8
var sheets := SHEETS
var refill_at := 0


func anchored() -> bool:
	return sheets == 0


## 面片什么时候长回来是按场上的步数记的，自己慢下来时跟着往后推。
func idle() -> void:
	super()
	refill_at += 1


func _roam() -> Vector3:
	if sheets > 0:
		return super()
	track(4.0)
	if target != null and battle.ticks >= refill_at - def.attacks[0].first_open():
		run = AttackRun.new(def.attacks[0], self)
		run.kind = &"foe"
		run.source = &"ranged"
		_enter(State.ATTACK)
	return Vector3.ZERO


func _attack() -> Vector3:
	var left := run.def.first_open() - run.clock
	if left > LOCK_TICKS:
		track(6.0)
	run.advance(battle)
	var motion := facing * run.lunge_step()
	if left == 1:
		sheets = maxi(0, sheets - 1)
		refill_at = battle.ticks + REFILL
		var cost := def.max_hp * COST
		if hp > cost:
			hp -= cost
		battle.note(&"shed", {"foe": self, "hp": hp, "sheets": sheets})
	if run.finished():
		recover()
	return motion
