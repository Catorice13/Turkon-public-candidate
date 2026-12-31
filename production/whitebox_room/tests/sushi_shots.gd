extends SceneTree
## 泗寿司的拼图：一个窗口里挑几个时刻各截一张，拼成一张大图，省得一张张看。
## 参数：out=路径  只要某几格时写格名，如 slices ring。要用 production/one_window.sh 开窗口。

const Host = preload("sushi_host.gd")
const Kit = preload("sushi_kit.gd")
const CELL := Vector2i(768, 432)

var kit := Kit.new(self)

## 格名 → [启动参数, 打法, 什么时候截]。
var wanted := {
	"slices": [["order=mango,eel,roe", "duo", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"slices", 34)],
	"charge": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"charge", 36)],
	"big_roe": [["order=roe,mango", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"big_roe", 88)],
	"bombs": [["order=avocado,roe", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"bombs", 90)],
	"ring": [["last=mango", "ult", "seed=2"], &"still", func(b: Node) -> bool: return _doing(b, &"encore", 100)],
	"shades": [["last=roe", "ult", "seed=2"], &"still", func(b: Node) -> bool: return _doing(b, &"shades", 72)],
	"surge": [["last=eel", "ult", "seed=2"], &"still", func(b: Node) -> bool: return b.surges.size() == 2 and b.surges[1].out() and b.surges[1].front > b.surges[1].stop - 14.0],
	"surge_warn": [["last=eel", "ult", "seed=2"], &"still", func(b: Node) -> bool: return b.surges.is_empty() and _doing(b, &"surge", 74)],
	"surge_near": [["last=eel", "ult", "seed=2"], &"still", func(b: Node) -> bool: return b.surges.any(func(s: RefCounted) -> bool: return s.out() and s.front > b.fighters[0].global_position.dot(s.way) - 2.6)],
	"duel": [["last=avocado", "ult", "seed=2"], &"still", func(b: Node) -> bool: return b.foes.any(func(f: Node3D) -> bool: return f.def.look == &"duel_pit" and f.state_ticks > 24)],
	# 传送带上的四样：两格预警，四格已经放出去。
	"ride_row_warn": [["order=mango,eel", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_slices", 38)],
	"ride_row": [["order=mango,eel", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_slices", 62)],
	"ride_waves_warn": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_waves", 24)],
	"ride_waves": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_waves", 53)],
	"ride_spray": [["order=roe,avocado", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_spray", 72)],
	"ride_pit": [["order=roe,avocado", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_pit", 46)],
	# 下面三格是摆拍：四只一起在场，各自停在要看的那一刻，平时不会这样同时出手。
	"cast": [[], &"still", func(b: Node) -> bool: return _pose_cast(b)],
	"pieces": [[], &"still", func(b: Node) -> bool: return _pose_pieces(b)],
	"dome": [[], &"still", func(b: Node) -> bool: return _pose_dome(b)],
	"down": [["order=mango,avocado,eel", "duo", "seed=3"], &"still", func(b: Node) -> bool: return _knock(b)],
}


func _initialize() -> void:
	var out := "sushi_shots.png"
	var names := []
	for option in OS.get_cmdline_user_args():
		if option.begins_with("out="):
			out = option.trim_prefix("out=")
		elif wanted.has(option):
			names.append(option)
	if names.is_empty():
		names = wanted.keys()
	var across := mini(names.size(), 3)
	var sheet := Image.create(CELL.x * across, CELL.y * ceili(names.size() / 3.0), false, Image.FORMAT_RGB8)
	await process_frame
	for i in names.size():
		var row: Array = wanted[names[i]]
		var host := Host.new()
		host.asked = PackedStringArray(["foe=sushi"] + row[0])
		host.kit = kit
		host.play = [row[1]]
		var staged: bool = names[i] in ["cast", "pieces", "dome"]
		host.crew = 3 if staged else 0
		root.add_child(host)
		host.set_physics_process(false)
		host.hud.help_shown = false
		await physics_frame
		await physics_frame
		host.enter()
		var battle: Node = host.session.battle
		for k in 60 * 60:
			host.advance()
			if staged:
				_still(host)
			if k > 60 and row[2].call(battle):
				break
		if DisplayServer.get_name() == "headless":
			# 没有画面时只核对这一格等不等得到。
			print(names[i], " 第 ", host.ticks, " 步")
			host.free()
			continue
		# 画出来的那几帧规则照样走，好让拖尾和水点有样子。
		for k in 3:
			await process_frame
			host.advance()
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % 3, i / 3) * CELL)
		# 截一格存一次，中途超时也不白画。
		sheet.save_png(out)
		print(names[i], " 截到，第 ", host.ticks, " 步，", Time.get_ticks_msec() / 1000, " 秒")
		host.free()
		await process_frame
	quit()


## 摆拍时调度先停着，镜头对着场地正中。
func _still(host: Host) -> void:
	host.camera.shot_at = Vector3(0, 0.6, -13.4)
	host.camera.shot_size = 9.4
	host.camera.shot_mix = 1.0
	if host.session.battle.encounter != null:
		host.session.battle.encounter.pause = 9999


var _from := -1
func _ready_at(b: Node) -> int:
	if b.encounter == null or b.encounter.stage.any(func(f: Node3D) -> bool: return f.state == f.State.ENTER or f.covered()):
		_from = -1
		return -1
	if _from < 0:
		_from = b.ticks
		var spots := {&"mango_sushi": Vector3(-4.6, 0, -13.0), &"roe_sushi": Vector3(-1.4, 0, -15.4), &"eel_sushi": Vector3(1.6, 0, -12.6), &"avocado_sushi": Vector3(4.6, 0, -15.0)}
		for f: Node3D in b.encounter.stage:
			f.global_position = spots[f.def.id]
		for i in b.fighters.size():
			b.fighters[i].global_position = Vector3(-3.0 + 3.6 * i, 0, -9.4)
	return b.ticks - _from


func _one(b: Node, id: StringName) -> Node3D:
	for f: Node3D in b.encounter.stage:
		if f.def.id == id:
			return f
	return null


## 芒果掉料，鱼籽在头上搓，鳗鱼踩板蓄力，牛油果举手。
func _pose_cast(b: Node) -> bool:
	var t := _ready_at(b)
	match t:
		1:
			_one(b, &"roe_sushi")._begin(_one(b, &"roe_sushi").def.attacks[1])
		40:
			_one(b, &"mango_sushi").crack(&"slices")
		52:
			_one(b, &"eel_sushi")._begin(_one(b, &"eel_sushi").def.attacks[0])
		64:
			_one(b, &"avocado_sushi")._begin(_one(b, &"avocado_sushi").def.attacks[1])
	return t >= 88


## 飞片往回飞，大小鱼籽一起飞，对攻的大果核，两滩果汁，怒涛的预警。
func _pose_pieces(b: Node) -> bool:
	var t := _ready_at(b)
	var roe := _one(b, &"roe_sushi") if t >= 0 else null
	match t:
		1:
			_one(b, &"avocado_sushi")._begin(_one(b, &"avocado_sushi").def.ultimate)
		20:
			b.spill(_one(b, &"avocado_sushi").def.juice, Vector3(-1.6, 0, -11.2))
			b.spill(_one(b, &"avocado_sushi").def.juice, Vector3(0.4, 0, -10.6))
			roe._begin(roe.def.attacks[0])
		34:
			_one(b, &"mango_sushi")._begin(_one(b, &"mango_sushi").def.attacks[0])
		64:
			_one(b, &"eel_sushi")._begin(_one(b, &"eel_sushi").def.ultimate)
		92:
			var big: Node3D = b.encounter.serve(roe.def.big, Vector3(-0.4, 0, -13.8), roe)
			big.send(b.fighters[2], Vector3(0.8, 0, 0.6))
			big.age = 360
	return t >= 100


## 餐罩、破韧、转晕、怒涛那样的浪。
func _pose_dome(b: Node) -> bool:
	var t := _ready_at(b)
	match t:
		1:
			_one(b, &"eel_sushi")._break()
			_one(b, &"avocado_sushi").dizzy()
		20:
			_one(b, &"mango_sushi").enrage(90)
	# 罩上以后 _ready_at 会当作还没准备好，这里自己数。
	if _from < 0 and b.encounter != null and b.encounter.stage.any(func(f: Node3D) -> bool: return f.enraged):
		_domed += 1
	return _domed > 34


var _domed := 0


static func _doing(battle: Node, id: StringName, clock: int) -> bool:
	return battle.foes.any(func(f: Node3D) -> bool: return f.run != null and f.run.def.id == id and f.run.clock >= clock)


## 三种倒法摆在一起：破韧、转晕、掉料。
var _hit_at := -1
func _knock(battle: Node) -> bool:
	var stage: Array = battle.encounter.stage
	if stage.any(func(f: Node3D) -> bool: return f.state == f.State.ENTER or f.covered()):
		return false
	if _hit_at < 0:
		_hit_at = battle.ticks
		stage[0].crack(&"slices")
		stage[1].dizzy()
		stage[2]._break()
	return battle.ticks > _hit_at + 40
