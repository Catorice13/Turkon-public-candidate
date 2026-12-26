extends SceneTree
## 跑、冲刺和衔接：新旧两套动作挂在同一个人身上走同一条路线。
## 攻击从出手到收手必须和旧版一样；触地的脚不滑；跑步有腾空；换动作时没有哪里突然跳。
## godot --headless --path turkon --script <本文件>

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const WeaponInstance = preload("res://combat/weapon_instance.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const WeaponView = preload("res://players/look/weapon_view.gd")
const OldMoves = preload("res://players/look/muye.gd")
const NewMoves = preload("res://players/look/muye_moves.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const WEAPONS := {"法棍": preload("res://combat/content/baguette.tres"), "玉米": preload("res://combat/content/corn.tres")}
const DT := 1.0 / 60.0
const EAST := Vector3.RIGHT

class Blank:
	extends Node3D
	func apply(_pose: RefCounted) -> void:
		pass

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	var walk := await _play(WEAPONS["法棍"], [[0, Vector3.ZERO, ""], [40, EAST, ""], [270, -EAST, ""], [350, Vector3.ZERO, ""], [400, EAST, ""], [450, EAST, "dodge"], [520, Vector3.BACK, ""], [580, Vector3.ZERO, ""]], 620)
	_gait("小跑", walk, 100, 180, 0.25, 0.45)
	_gait("大步跑", walk, 212, 268, 0.30, 0.50)
	_smooth("站、跑、急转、急停、冲刺", walk)
	var most := {}
	for label: String in WEAPONS:
		for kind: String in ["attack", "skill", "charge"]:
			for lead: Vector3 in [Vector3.ZERO, EAST]:
				var hit := 150 if kind == "attack" else 45
				var rows := await _play(WEAPONS[label], [[0, lead, ""], [60, lead, kind], [60 + hit, lead, ""], [250, lead, "dodge"]], 320)
				_compare(rows, most)
				_smooth("%s %s，%s，再接冲刺" % [label, {"attack": "连招", "skill": "技能", "charge": "蓄力"}[kind], "跑着出手" if lead != Vector3.ZERO else "站着出手"], rows)
	for gesture: String in most:
		_expect(most[gesture][0] < 0.0001 and most[gesture][1] < 0.002, "%s 从出手到收手 %d 步，手和胸最多差 %.4f 毫米" % [gesture, most[gesture][2], most[gesture][0] * 1000.0])
	print("跑、冲刺和衔接：%d 项检查，%d 项失败" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	checks += 1
	failures += 0 if ok else 1
	print("  %s %s" % ["通过" if ok else "失败", what])


## 每行：从第几步开始、往哪走、做什么。
func _play(weapon: Resource, act: Array, length: int) -> Array:
	var battle := Battle.new()
	battle.shared_view = false
	root.add_child(battle)
	var fighter := Fighter.new()
	fighter.setup(0, BODY, WeaponInstance.new(weapon))
	battle.add_fighter(fighter, Vector3.ZERO)
	await physics_frame
	var view := WeaponView.new()
	root.add_child(view)
	view.setup(fighter, Node3D.new())
	var pair := []
	for kind: Script in [OldMoves, NewMoves]:
		var actor: Node3D = kind.new()
		root.add_child(actor)
		actor.setup(fighter, view, Blank.new())
		pair.append(actor)
	var rows := []
	var step := 0
	for t in length:
		while step + 1 < act.size() and t >= act[step + 1][0]:
			step += 1
		var frame := InputFrame.new()
		frame.move = act[step][1]
		frame.aim = frame.move if frame.move != Vector3.ZERO else fighter.facing
		var since: int = t - act[step][0]
		frame.dodge = act[step][2] == "dodge" and since == 0
		frame.skill = act[step][2] == "skill" and since == 0
		frame.attack = act[step][2] == "attack" and since % 6 == 0 or act[step][2] == "charge" and since == 0
		frame.attack_held = act[step][2] == "charge"
		battle.step([frame])
		view.present(DT)
		var row := {"at": fighter.global_position, "state": fighter.state, "gesture": ""}
		if fighter.run != null and fighter.run.clock >= fighter.run.def.first_open() and fighter.run.clock <= fighter.run.def.last_close():
			row.gesture = fighter.run.def.gesture
		var shots := []
		for actor in pair:
			actor.present(DT)
			var p: RefCounted = actor.pose
			shots.append({"髋": p.hips.origin, "胸": p.chest.origin, "左手": p.wrist[0], "右手": p.wrist[1], "左膝": p.knee[0], "右膝": p.knee[1], "chest": p.chest.basis, "head": p.head})
		row["old"] = shots[0]
		row["new"] = shots[1]
		row["down"] = [pair[1]._soles[0].planted, pair[1]._soles[1].planted]
		row["lock"] = []
		for i in 2:
			# 贴地滚动时，前掌和脚跟总有一点留在原处。
			var sole: RefCounted = pair[1]._soles[i]
			var turn := Basis(Vector3.UP, sole.yaw) * Basis(Vector3.RIGHT, -sole.pitch)
			row.lock.append([sole.ankle + turn * Vector3(0.0, -0.138, -0.125), sole.ankle + turn * Vector3(0.0, -0.138, 0.04)])
		rows.append(row)
		if t % 4 == 0:
			await physics_frame
	for node: Node in pair + [view, battle]:
		node.queue_free()
	await process_frame
	return rows


func _gait(title: String, rows: Array, from: int, to: int, least: float, most: float) -> void:
	var flying := 0
	var slide := 0.0
	for t in range(from, to):
		flying += int(not rows[t].down[0] and not rows[t].down[1])
		for i in 2:
			if rows[t].down[i] and rows[t - 1].down[i]:
				var toe: Vector3 = (rows[t].lock[i][0] - rows[t - 1].lock[i][0]) * Vector3(1, 0, 1)
				var heel: Vector3 = (rows[t].lock[i][1] - rows[t - 1].lock[i][1]) * Vector3(1, 0, 1)
				slide = maxf(slide, minf(toe.length(), heel.length()))
	var share := float(flying) / (to - from)
	_expect(share >= least and share <= most, "%s：双脚腾空 %.0f%%" % [title, share * 100.0])
	_expect(slide < 0.01, "%s：触地的脚一步里最多滑 %.1f 厘米" % [title, slide * 100.0])


## 一步里速度变化的上限（米/秒）。招式自己的内部不算，那是原样保留的。
func _smooth(title: String, rows: Array) -> void:
	var worst := 0.0
	var where := ""
	for t in range(2, rows.size()):
		if rows[t].state in [Fighter.State.ATTACK, Fighter.State.CHARGE] and rows[t].state == rows[t - 1].state and rows[t].state == rows[t - 2].state:
			continue
		for part: String in ["髋", "胸", "左手", "右手"]:
			var now: Vector3 = (rows[t].new[part] - rows[t].at - rows[t - 1].new[part] + rows[t - 1].at) / DT
			var last: Vector3 = (rows[t - 1].new[part] - rows[t - 1].at - rows[t - 2].new[part] + rows[t - 2].at) / DT
			if (now - last).length() > worst:
				worst = (now - last).length()
				where = "%s，第 %d 步" % [part, t]
	_expect(worst < 13.0, "%s：身体和手的速度一步最多变 %.1f 米/秒（%s）" % [title, worst, where])


func _compare(rows: Array, most: Dictionary) -> void:
	for row: Dictionary in rows:
		if row.gesture == "":
			continue
		var best: Array = most.get(row.gesture, [0.0, 0.0, 0])
		for part: String in ["胸", "左手", "右手"]:
			best[0] = maxf(best[0], (row.old[part] - row.new[part]).length())
		for part: String in ["chest", "head"]:
			best[1] = maxf(best[1], (row.old[part] as Basis).get_rotation_quaternion().angle_to((row.new[part] as Basis).get_rotation_quaternion()))
		best[2] += 1
		most[row.gesture] = best
