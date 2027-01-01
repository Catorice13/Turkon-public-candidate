extends "../foe.gd"
## 咕噜茶叶蛋：对准人蓄一下，滚撞出去，碰到墙、栏杆、摊位、水道边都照镜面弹开，弹够次数急刹，原地转晕。
## 滚得很快，一步能走 0.4 米，所以路自己走：撞上就停在接触处，换方向把这一步剩下的路走完，每一小段都单独判定。

const StrikeDef = preload("../data/strike_def.gd")
## 一步里最多转几次向，卡在墙角时用。
const TURNS := 6
## 滚出去多远还没撞到东西，预警就画到这里。
const SIGHT := 40.0

## 滚的方向、现在多快（米/步）、已经弹了几次、滚过多远（画面按它转）。
var heading := Vector3.FORWARD
var pace := 0.0
var bounced := 0
var rolled := 0.0

var _from := Vector3.ZERO


func tumbling() -> bool:
	return state == State.ATTACK and run != null and pace > 0.0


## 急刹以后原地晕着。
func dizzy() -> bool:
	return state == State.ATTACK and run != null and run.clock > run.def.last_close()


## 滚着的时候打不断、推不动，也不会把人挤开。
func armored() -> bool:
	return tumbling()


func anchored() -> bool:
	return tumbling() or super()


func contact_active() -> bool:
	return tumbling()


## 晕着的时候随便打，但不会因为挨打提前醒。
func _wear(impact: float) -> void:
	if not dizzy():
		super(impact)


func freeze() -> void:
	super()
	if frozen > 0:
		pace = 0.0


func step() -> void:
	_from = global_position
	super()
	if alive() and frozen == 0:
		last_motion = global_position - _from


func _attack() -> Vector3:
	var before := run.clock
	var motion := super()
	if run == null:
		return motion
	if before < run.def.first_open() and run.clock >= run.def.first_open():
		heading = facing
		pace = def.roll_speed * DT
		bounced = 0
		battle.note(&"roll", {"foe": self, "at": global_position})
	elif pace > 0.0 and run.clock >= run.def.last_close():
		# 空地上一直没撞到东西。
		bounced = maxi(bounced, def.bounces)
	if pace > 0.0:
		_roll()
	return Vector3.ZERO


func _roll() -> void:
	if bounced >= def.bounces:
		pace *= def.brake
	# 还在滚就一直算在打击窗口里，红边和判定一起到停下为止。
	run.clock = mini(run.clock, run.def.last_close())
	var left := pace
	for i in TURNS:
		if left <= 0.0001:
			break
		var at := global_position
		var hit := move_and_collide(heading * left)
		global_position.y = 0.0
		var gone := at.distance_to(global_position)
		rolled += gone
		left -= gone
		battle.sweep(run, 0, at, global_position, Vector2.ONE * radius() * 2.0)
		if hit == null:
			break
		var wall := hit.get_normal()
		wall.y = 0.0
		wall = wall.normalized() if wall.length() > 0.01 else -heading
		if heading.dot(wall) >= 0.0:
			# 只是贴着，不是撞上。
			global_position += wall * 0.005
			continue
		heading = heading.bounce(wall).normalized()
		facing = heading
		if bounced < def.bounces:
			bounced += 1
			battle.note(&"bounce", {"foe": self, "at": global_position - wall * radius(), "way": wall, "nth": bounced})
			if bounced == def.bounces:
				left *= def.brake
	if bounced >= def.bounces and pace < def.calm_speed * DT:
		pace = 0.0
		run.clock = run.def.last_close()
		battle.note(&"roll_stop", {"foe": self, "at": global_position})


## 预警只画到第一次反弹以前。
func warned_area() -> Dictionary:
	var hit := KinematicCollision3D.new()
	var length := SIGHT
	if test_move(global_transform, facing * SIGHT, hit):
		length = hit.get_travel().length()
	return {"shape": &"lane", "from": 0.0, "length": length + radius(), "width": radius() * 2.0}
