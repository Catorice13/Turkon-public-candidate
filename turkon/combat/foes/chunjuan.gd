extends "../foe.gd"
## 旋风春卷：拧紧身子，甩出一截皮，原地自转两圈。伤人的是那条皮，不是整个圆。
## 皮每一步扫过的角度切成几小段判定，转得再快也不漏人；每转一圈，同一个人最多挨一下。

## 皮梢一小段最多走多远。
const STRIDE := 0.22

## 朝哪边转，每次随机。正数是逆时针（从上往下看）。
var spin := 1.0
## 从甩出来到现在转过多少弧度，皮现在从身子中心伸出去多长。画面和判定读同一份数。
var turned := 0.0
var peel := 0.0

var _outset := Vector3.FORWARD
## 打中过的人 → [当时转到哪里, 一共打中几下]。
var _lapped := {}


func whirling() -> bool:
	return state == State.ATTACK and run != null and run.clock >= run.def.first_open() and run.clock <= run.def.last_close()


## 皮软在地上、正在卷回来。返回卷回来几成，-1 是不在这一段。
func reeling() -> float:
	if state != State.ATTACK or run == null or run.clock <= run.def.last_close():
		return -1.0
	var from: int = run.def.last_close() + def.limp_ticks
	return clampf(float(run.clock - from) / (run.def.total_ticks - 12 - from), 0.0, 1.0)


## 皮现在从身子里朝哪边伸出去。
func peel_way() -> Vector3:
	return _outset.rotated(Vector3.UP, turned * spin)


func choose_attack(distance: float) -> AttackRun.ActionDef:
	spin = 1.0 if battle.rng.randf() < 0.5 else -1.0
	turned = 0.0
	peel = 0.0
	_lapped.clear()
	return super(distance)


func _attack() -> Vector3:
	var motion := super()
	if run == null:
		peel = 0.0
		return motion
	if run.clock == run.def.first_open():
		# 从背对人的那一侧甩出来。
		_outset = -facing
		battle.note(&"whirl", {"foe": self, "at": global_position, "side": spin})
	if whirling():
		_whirl()
	elif run.clock == run.def.last_close() + 1:
		battle.note(&"whirl_end", {"foe": self, "at": global_position, "way": peel_way()})
	return motion


func _enter(next: State) -> void:
	super(next)
	# 被打断、被冻住：皮立刻缩回去。
	if next != State.ATTACK:
		peel = 0.0


func _whirl() -> void:
	var s := run.def.strikes[0]
	var span := float(s.close_tick - s.open_tick + 1)
	var before := turned
	var after: float = TAU * def.turns * _progress((run.clock - s.open_tick + 1) / span)
	var pieces := maxi(ceili((after - before) * length_at(after) / STRIDE), 1)
	for i in range(1, pieces + 1):
		turned = lerpf(before, after, float(i) / pieces)
		var way := peel_way()
		# 摊位和栏杆挡得住皮。
		peel = battle.reach_to_wall(global_position, way, length_at(turned))
		for person: Node3D in _lapped.keys():
			if _lapped[person][1] < def.turns and turned - _lapped[person][0] >= TAU * def.lap:
				run.struck[0].erase(person)
		battle.sweep(run, 0, global_position + way * minf(radius() * 0.5, peel * 0.5), global_position + way * peel, Vector2.ONE * s.width)
		for person: Node3D in run.struck[0]:
			var before_it: Array = _lapped.get(person, [-INF, 0])
			if turned - before_it[0] >= TAU * def.lap:
				_lapped[person] = [turned, before_it[1] + 1]


## 转过这么多弧度时，皮该有多长。第一圈到一人多远，第二圈转开。
func length_at(angle: float) -> float:
	if angle <= TAU:
		return lerpf(def.peel_start, def.peel_first, sin(minf(angle / PI, 1.0) * PI * 0.5))
	return lerpf(def.peel_first, def.peel_full, smoothstep(0.0, PI * 0.8, angle - TAU))


## 时间走到几成时转过了几成：先加速，中间匀速，最后收住。
func _progress(t: float) -> float:
	var up: float = def.spin_up
	var down: float = def.spin_down
	var top := 1.0 / (1.0 - up * 0.5 - down * 0.5)
	if t < up:
		return top * t * t * 0.5 / up
	if t <= 1.0 - down:
		return top * (t - up * 0.5)
	return 1.0 - top * (1.0 - t) * (1.0 - t) * 0.5 / down
