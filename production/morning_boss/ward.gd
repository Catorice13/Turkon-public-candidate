extends "res://combat/foe.gd"
## 首领打不动的时候罩在外面的透明护盾：睡着时、一阶段换二阶段时。
## 它在规则里是一个打不掉的身体，所以近战、弹丸、光束、爆炸和道具都照常打到它，由它挡下，不另写判定。
## 什么时候在、罩着谁由 arena.gd 说了算；挡下的每一下记在 blows 里给画面用。

const ShotDef = preload("res://combat/data/shot_def.gd")
const Shot = preload("res://combat/shot.gd")
const Fighter = preload("res://combat/fighter.gd")
## 球心离水面多高。
const MIDDLE := 0.75
## 挥过来的武器按这个高度算。
const HAND := 0.95

## 罩多大。画面画的就是这一个球。
var reach := 1.9
## 罩着谁，每步跟着他走。睡着时没有。
var host: Node3D
## 挡下的每一下：{at 打在盾面哪里（从球心往外的方向）, power 多重}。画面取走以后清空。
var blows: Array[Dictionary] = []

## 弹丸的定义 → 被吃掉以后的样子：不穿透，不爆开，也不从背后喷。
var _spent := {}


static func make(world: Node, at: Vector3, wide: float) -> Node3D:
	var out := new()
	out.reach = wide
	var body := FoeDef.new()
	body.id = &"ward"
	body.label = "护盾"
	body.look = &"ward"
	body.radius = wide
	body.max_hp = 1.0
	# 和木桩一样：不给好处，也不影响清场。
	body.practice = true
	body.rooted = true
	# 不碰战斗自己的随机数，招式顺序和没有护盾时一样。
	out.setup(body, RandomNumberGenerator.new())
	out.battle = world
	out.state = State.ROAM
	world.foes.append(out)
	world.add_child(out)
	out.global_position = at
	return out


func radius() -> float:
	return reach


func freeze() -> void:
	pass


func resists(_id: StringName) -> bool:
	return true


func jolts() -> bool:
	return false


func middle() -> Vector3:
	return global_position + Vector3.UP * MIDDLE


## 高抛的弹从上面落下来，碰到罩子顶就挡住，不等它落地。
func step() -> void:
	for shot: Shot in battle.shots:
		if shot.team == &"crew" and not shot.over and shot.def.arc_height > 0.0:
			var at := shot.at + Vector3.UP * shot.height()
			if at.distance_to(middle()) < reach + shot.def.radius:
				shot.over = true
				_take(at, shot.def.damage * shot.power)


func hurt(amount: float, away: Vector3, _knockback: float, _impact: float, info: Dictionary) -> bool:
	var at := global_position - away * reach + Vector3.UP * HAND
	var who: Variant = info.get("owner")
	if info.has("shot"):
		for shot: Shot in battle.shots:
			if shot.id == info.shot:
				at = shot.at + Vector3.UP * shot.height()
				_swallow(shot)
	elif info.get("strike", -1) >= 0 and is_instance_valid(who):
		# 从他手上顺着出手的方向量过去，碰到盾面的那一点。
		var from: Vector3 = who.global_position + Vector3.UP * HAND
		var hit := Geometry3D.segment_intersects_sphere(from, from + who.facing * 14.0, middle(), reach)
		if not hit.is_empty():
			at = hit[0]
	_take(at, amount)
	return false


## 每步规则走完以后调用。光束顶在盾面上，不会穿过去；贴着盾面出手、一出来就在里面的弹也马上吃掉。
func clear_out() -> void:
	if is_instance_valid(host):
		global_position = host.global_position
	for shot: Shot in battle.shots:
		if shot.team == &"crew" and not shot.over and shot.warning <= 0:
			var at := shot.at + Vector3.UP * shot.height()
			if at.distance_to(middle()) < reach - 0.2:
				_swallow(shot)
				_take(at, shot.def.damage * shot.power)
	for beam: Dictionary in battle.beams:
		if not beam.run.owner is Fighter:
			continue
		var up := Vector3.UP * HAND
		var hit := Geometry3D.segment_intersects_sphere(beam.from + up, beam.to + up, middle(), reach)
		if not hit.is_empty():
			beam.to = hit[0] - up
			beam.blocked = true
			_take(hit[0], beam.strike.beam.damage)


func _swallow(shot: Shot) -> void:
	if not _spent.has(shot.def):
		var plain: ShotDef = shot.def.duplicate()
		plain.pierce = 0
		plain.blast_radius = 0.0
		plain.burst_shot = null
		plain.back_shot = null
		plain.trail_ticks = 0
		_spent[shot.def] = plain
	shot.def = _spent[shot.def]
	shot.coat = null
	shot.over = true


func _take(at: Vector3, amount: float) -> void:
	var way := at - middle()
	# 贴着水面的那一圈也算，水下的没有。
	way.y = maxf(way.y, -MIDDLE * 0.8)
	blows.append({"at": way.normalized() if way.length() > 0.05 else Vector3.UP, "power": clampf(0.45 + amount / 30.0, 0.5, 1.3)})
