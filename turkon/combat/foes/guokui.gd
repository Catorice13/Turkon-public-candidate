extends "../foe.gd"
## 硬核锅盔。正面 210 度的攻击全由饼盾承担：饼盾有自己的血量和自己的冰，打碎那一下多出来的伤害不转给本体。
## 顶盾冲锋一旦冲出去，只有死亡能停：被冻住也照样往前冲、照样伤人，撞上东西才停，冰没化就停在那里继续冻着。
## 举盾砸地以后盾嵌在地里，这段时间正面没有盾。盾碎以后换成近战形态：走得快、转得快，用铁锅撞人，伤害低。

const StrikeDef = preload("../data/strike_def.gd")
## 正对着墙到什么程度算撞上。蹭着墙边走不算。
const HEAD_ON := 0.35

## 饼盾还剩多少血。
var plate := 0.0
## 盾上的冰还剩几步；盾刚挨过打，给画面闪一下。
var plate_ice := 0
var plate_flash := 0
## 大于零就是盾还嵌在地里，再过这么多步才举回来。
var planted := 0
## 盾碎了，正要踉跄着换形态。冲锋里碎的，冲完才换。
var reeling := false
## 这次冲锋冲了几步，零是没在冲。画面也读它。
var rushed := 0
## 盾碎以后连着撞了几下；大于零就是正站着喘气，还要喘几步。
var butts := 0
var winded := 0

## 刚刚这一下是不是被盾挡下的。冰冻紧跟在命中后面，靠它认该冻盾还是冻本体。
var _stopped := false


func setup(definition: FoeDef, rng: RandomNumberGenerator) -> void:
	super(definition, rng)
	plate = def.plate_hp


## 还有盾，不管举着还是嵌在地里。
func has_plate() -> bool:
	return plate > 0.0


## 盾正举在身前，能挡。
func guarding() -> bool:
	return has_plate() and planted == 0


## 头顶第二条血条，给界面读。没有就返回负数。
func second_bar() -> float:
	return plate / def.plate_hp if has_plate() else -1.0


func charging() -> bool:
	return rushed > 0


## 冲锋撞停以后原地发晕。
func dazed() -> bool:
	return run != null and run.def.id == &"charge" and run.clock > run.def.last_close()


func armored() -> bool:
	return charging()


## 盾挡下的那一下不让本体跟着顿。
func jolts() -> bool:
	return super() and not _stopped


## 冲锋自己走，嵌着盾时扶着盾不动，都推不走。
func anchored() -> bool:
	return charging() or planted > 0 or super()


# --- 挨打 ---------------------------------------------------------------

func hurt(amount: float, away: Vector3, knockback: float, impact: float, info: Dictionary) -> bool:
	_stopped = false
	if not vulnerable():
		return false
	if not guarding() or not covers(_side_of(away, info)):
		return super(amount, away, knockback, impact, info)
	_stopped = true
	amount = minf(amount, plate)
	plate -= amount
	plate_flash = 6
	info["amount"] = amount
	# 画面和日志靠 plate 认出这一下打在盾上，值是盾还剩几成。
	info["plate"] = plate / def.plate_hp
	if plate <= 0.0:
		_shatter()
	return true


## 打过来的那一边，从本体指向外。近战看出手的人站在哪；飞行物看先碰到哪一点；
## 爆炸没有出手位置，看爆心；持续伤害（lasting）不分方向，返回零。
func _side_of(away: Vector3, info: Dictionary) -> Vector3:
	if info.get("lasting", false):
		return Vector3.ZERO
	var way := -away
	var who: Variant = info.get("owner")
	if info.has("contact"):
		way = info.contact - global_position
	elif info.get("strike", -1) >= 0 and is_instance_valid(who):
		way = who.global_position - global_position
	way.y = 0.0
	return way if way.length() > 0.001 else -away


## 这个方向归不归盾管。正好在边上的算盾的。
func covers(way: Vector3) -> bool:
	return way != Vector3.ZERO and absf(facing.angle_to(way.normalized())) <= deg_to_rad(def.plate_half_deg) + 0.0005


func _shatter() -> void:
	plate = 0.0
	plate_ice = 0
	planted = 0
	reeling = true
	battle.note(&"plate_broken", {"foe": self, "at": global_position + facing * def.plate_ahead})
	if not charging():
		_reel()


## 踉跄一下，站稳以后就是近战形态。
func _reel() -> void:
	run = null
	rest = 0
	_enter(State.STAGGER)


## 被打断、冻住，连撞从头数。
func _enter(next: State) -> void:
	super(next)
	if next == State.STAGGER:
		butts = 0
		winded = 0


func _brace() -> void:
	super()
	if reeling:
		reeling = false
		rest = 10


## 盾挡下的那一击带来的冰留在盾上，不影响行动。冻住本体时，冲到一半的照样往前冲。
func freeze() -> void:
	if not vulnerable():
		return
	if _stopped:
		plate_ice = def.plate_ice_ticks if has_plate() else 0
		return
	if not charging():
		butts = 0
		winded = 0
		super()
		return
	frozen = 240 + chill_more
	hold = 0


## 盾挡下的那一下，冰留在盾上，别的状态进不了身子。
func parried() -> bool:
	return _stopped


# --- 每一步 -------------------------------------------------------------

func idle() -> void:
	_stopped = false
	plate_flash = maxi(plate_flash - 1, 0)
	super()


func step() -> void:
	_stopped = false
	plate_ice = maxi(plate_ice - 1, 0)
	plate_flash = maxi(plate_flash - 1, 0)
	var before := global_position
	var statue := frozen > 0 and charging() and alive()
	super()
	if not alive():
		return
	if statue:
		# 冻着的时候 super 什么都不做，冲锋由这里接着推。
		_rush()
	if charging() or statue:
		last_motion = global_position - before
	elif run != null and frozen == 0 and run.def.id == &"butt":
		var s := run.def.strikes[0]
		if run.clock >= s.open_tick and run.clock <= s.close_tick:
			battle.sweep(run, 0, before, global_position, Vector2.ONE * s.width)
		elif run.clock == s.close_tick + 1:
			battle.note(&"pot_clang", {"foe": self, "at": global_position + facing * radius()})


func _roam() -> Vector3:
	if planted > 0:
		_lift()
		return Vector3.ZERO
	if has_plate():
		return super()
	if winded > 0:
		winded -= 1
		return Vector3.ZERO
	# 头槌够不着就先追上去。
	var prey: Node3D = battle.nearest_fighter(global_position)
	if prey == null or global_position.distance_to(prey.global_position) > def.bare_reach:
		rest = maxi(rest, 2)
	return super() * def.bare_speed / def.speed


## 把盾从地里拔出来重新举好。
func _lift() -> void:
	planted -= 1
	if planted == 0:
		_rest_up()
		battle.note(&"plate_up", {"foe": self, "at": global_position})


func _face(direction: Vector3, rate: float) -> void:
	super(direction, minf(rate, def.plate_turn) if has_plate() else rate)


func _rest_up() -> void:
	super()
	if not has_plate():
		rest = battle.rng.randi_range(def.bare_rest.x, def.bare_rest.y)


## 撞完一下。连撞够数就站着喘，喘完马上能接着追。
func recover() -> void:
	var butted := run != null and run.def.id == &"butt"
	super()
	if not butted:
		return
	butts += 1
	if butts >= def.bare_streak:
		butts = 0
		winded = def.winded_ticks
		rest = 2
		battle.note(&"winded", {"foe": self, "at": global_position})


# --- 出招 ---------------------------------------------------------------

func move(id: StringName) -> AttackRun.ActionDef:
	for action in def.attacks:
		if action.id == id:
			return action
	return def.attacks[0]


## 人在身前够近就砸，别的时候冲。有人一直贴在背后时它转不过来，就朝前冲出去拉开。
func choose_attack(distance: float) -> AttackRun.ActionDef:
	if not has_plate():
		return move(&"butt")
	var smash := move(&"smash")
	var s := smash.strikes[0]
	var toward := global_position.direction_to(target.global_position)
	var near := distance < s.forward_offset + s.reach - 0.3 and facing.angle_to(toward) < deg_to_rad(55.0)
	return smash if near or not _room_ahead() else move(&"charge")


func _room_ahead() -> bool:
	return not test_move(global_transform, facing * def.charge_room)


func _attack() -> Vector3:
	if charging():
		_rush()
		return Vector3.ZERO
	var motion := super()
	if run == null:
		return motion
	var open := run.def.first_open()
	if run.clock == open:
		match run.def.id:
			&"charge":
				rushed = 1
				battle.note(&"charge", {"foe": self, "at": global_position})
			&"smash":
				if has_plate():
					planted = def.planted_ticks
				battle.note(&"slam", {"foe": self, "at": smash_at(), "strike": run.def.strikes[0]})
	elif planted > 0:
		_lift()
	return motion


## 砸在身前哪里。
func smash_at() -> Vector3:
	return global_position + facing * move(&"smash").strikes[0].forward_offset


## 冲锋走一步。方向早就锁死，只有撞上东西或冲够了才停。
func _rush() -> void:
	rushed += 1
	var hit := move_and_collide(facing * def.charge_speed * DT)
	global_position.y = 0.0
	var stop: bool = rushed > def.charge_ticks
	if hit != null:
		var wall := hit.get_normal()
		wall.y = 0.0
		if facing.dot(wall.normalized()) < -HEAD_ON:
			stop = true
		else:
			# 蹭着墙边，贴着滑过去。
			move_and_collide(hit.get_remainder().slide(wall.normalized()))
			global_position.y = 0.0
	# 有盾时伤人的是整面盾，盾在冲锋里碎了就只剩身子。
	var s := run.def.strikes[0]
	var mid := global_position
	var half := 0.0
	var thick := radius() * 2.0
	if has_plate():
		mid += facing * def.plate_ahead
		half = (s.width - def.plate_thick) * 0.5
		thick = def.plate_thick
	var side := facing.cross(Vector3.UP) * half
	battle.sweep(run, 0, mid - side, mid + side, Vector2.ONE * thick)
	if stop:
		_halt(hit != null)


func _halt(crashed: bool) -> void:
	rushed = 0
	battle.note(&"charge_stop", {"foe": self, "at": global_position + facing * def.plate_ahead, "crashed": crashed})
	if reeling:
		_reel()
	elif frozen > 0:
		recover()
	else:
		# 跳到收势，站着喘口气。
		run.clock = run.def.last_close() + 1


## 出手前地上画多大一块。
func warned_area() -> Dictionary:
	var s := run.def.strikes[0]
	match run.def.id:
		&"charge":
			var hit := KinematicCollision3D.new()
			var most: float = def.charge_speed * def.charge_ticks * DT
			var length := hit.get_travel().length() if test_move(global_transform, facing * most, hit) else most
			return {"shape": &"lane", "from": 0.0, "length": length + def.plate_ahead + def.plate_thick * 0.5, "width": s.width}
		&"smash":
			return {"shape": &"ring", "from": s.forward_offset, "length": s.reach}
	return {"shape": &"lane", "from": 0.0, "length": run.def.lunge + s.width * 0.5, "width": s.width}
