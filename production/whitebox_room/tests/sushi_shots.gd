extends SceneTree
## 泗寿司的拼图：一个窗口里挑几个时刻各截一张，拼成一张大图，省得一张张看。
## 参数：out=路径  只要某几格时写格名，如 slices ring。要用 production/one_window.sh 开窗口。
## film=文件夹 frames=40 every=2：不拼图，每一格等到时刻以后接着连拍，每隔 every 步存一张，拿去接成动图。early=20 是提早几步开拍。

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
	# 看特效用，配 film= 连拍：冲锋、撞台桌、借浪跳劈、滚核、对攻打回去、打爆大鱼籽、掉料、护驾。
	"rush": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return b.foes.any(func(f: Node3D) -> bool: return f.has_method("rushing") and f.rushing())],
	"crash": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return b.foes.any(func(f: Node3D) -> bool: return f.has_method("rushing") and f.rushing() and f._edge < f._left and f._edge < 2.5)],
	"crescent": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return b.foes.any(func(f: Node3D) -> bool: return f.has_method("rushing") and f.acting(&"slam") and f.run.clock >= f.run.def.first_open() - 10)],
	"bowl": [["order=avocado,roe", "seed=3"], &"still", func(b: Node) -> bool: return b.events.any(func(e: Dictionary) -> bool: return e.kind == &"cast" and e.move == &"bowl")],
	"rally": [["last=avocado", "ult", "seed=2"], &"reader", func(b: Node) -> bool: return b.foes.any(func(f: Node3D) -> bool: return f.def.look == &"duel_pit" and not f.homeward and f.global_position.distance_to(f.prey.global_position) < 3.2)],
	"burst": [["order=roe,mango", "seed=3"], &"still", func(b: Node) -> bool: return _pop(b)],
	"topping": [["order=mango,eel", "seed=3"], &"still", func(b: Node) -> bool: return _shed(b)],
	"guard": [["order=mango,eel", "seed=3"], &"hugger", func(b: Node) -> bool: return b.foes.any(func(f: Node3D) -> bool: return f.run != null and f.run.def.id == &"guard" and f.run.clock >= f.run.def.first_open() - 4)],
	"off_belt": [["order=roe,avocado", "seed=3"], &"still", func(b: Node) -> bool: return b.shots.any(func(s: RefCounted) -> bool: return s.def.id == &"roe_spray")],
	# 传送带上的四样：两格预警，四格已经放出去。
	"ride_row_warn": [["order=mango,eel", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_slices", 38)],
	"ride_row": [["order=mango,eel", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_slices", 62)],
	"ride_waves_warn": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_waves", 24)],
	"ride_waves": [["order=eel,mango", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_waves", 53)],
	"ride_spray": [["order=roe,avocado", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_spray", 72)],
	"ride_pit": [["order=roe,avocado", "seed=3"], &"still", func(b: Node) -> bool: return _doing(b, &"ride_pit", 46)],
	# 上场跃下、跃上带子、坐稳、跃下来；爆火、平时的火、打飞。
	"arrive": [["order=mango,eel", "seed=3"], &"still", func(b: Node) -> bool: return b.encounter != null and not b.encounter.stage.is_empty() and b.encounter.stage[0].state_ticks >= 14],
	"leap_up": [["order=mango,eel", "duo", "seed=3"], &"still", func(b: Node) -> bool: return b.encounter != null and b.encounter.stage.any(func(f: Node3D) -> bool: return f.riding and f.counter.ride_hop(f) > 0.35)],
	"leap_down": [["order=mango,eel", "duo", "seed=3"], &"still", func(b: Node) -> bool: return b.encounter != null and b.encounter.stage.any(func(f: Node3D) -> bool: return f.leaping() < 1.0 and f.leaping() > 0.55)],
	"blaze": [["last=roe", "seed=2"], &"still", func(b: Node) -> bool: return b.encounter != null and b.encounter.stage.any(func(f: Node3D) -> bool: return f.state == f.State.OPENING and f.warm - f.state_ticks <= 1)],
	"ignite": [["last=mango", "seed=2"], &"still", func(b: Node) -> bool: return b.encounter != null and b.encounter.stage.any(func(f: Node3D) -> bool: return f.state == f.State.OPENING and f.warm - f.state_ticks <= 14)],
	"rage": [["last=mango", "seed=2"], &"still", func(b: Node) -> bool: return b.encounter != null and b.encounter.stage.any(func(f: Node3D) -> bool: return f.state == f.State.ROAM and f.enraged and f.state_ticks > 12)],
	"thrown": [["order=roe,mango", "duo", "seed=3"], &"still", func(b: Node) -> bool: return _swat(b)],
	# 下面三格是摆拍：四只一起在场，各自停在要看的那一刻，平时不会这样同时出手。
	"cast": [[], &"still", func(b: Node) -> bool: return _pose_cast(b)],
	"pieces": [[], &"still", func(b: Node) -> bool: return _pose_pieces(b)],
	"dome": [[], &"still", func(b: Node) -> bool: return _pose_dome(b)],
	"fury": [[], &"still", func(b: Node) -> bool: return _pose_fury(b)],
	"down": [["order=mango,avocado,eel", "duo", "seed=3"], &"still", func(b: Node) -> bool: return _knock(b)],
}


func _initialize() -> void:
	var out := "sushi_shots.png"
	var names := []
	var film := ""
	var frames := 40
	var every := 2
	for option in OS.get_cmdline_user_args():
		if option.begins_with("out="):
			out = option.trim_prefix("out=")
		elif option.begins_with("film="):
			film = option.trim_prefix("film=")
		elif option.begins_with("frames="):
			frames = option.to_int()
		elif option.begins_with("every="):
			every = option.to_int()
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
		var staged: bool = names[i] in ["cast", "pieces", "dome", "fury"]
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
		if film != "":
			for k in frames:
				for step in every:
					host.advance()
					if staged:
						_still(host)
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [film, names[i], k], 0.93)
			print(names[i], " 连拍完，", Time.get_ticks_msec() / 1000, " 秒")
			host.free()
			await process_frame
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
	host.camera.shot_at = Vector3(0, 0.6, -15.6)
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
		var spots := {&"mango_sushi": Vector3(-4.6, 0, -15.2), &"roe_sushi": Vector3(-1.4, 0, -17.6), &"eel_sushi": Vector3(1.6, 0, -14.8), &"avocado_sushi": Vector3(4.6, 0, -17.2)}
		for f: Node3D in b.encounter.stage:
			f.global_position = spots[f.def.id]
		for i in b.fighters.size():
			b.fighters[i].global_position = Vector3(-3.0 + 3.6 * i, 0, -11.6)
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
			b.spill(_one(b, &"avocado_sushi").def.juice, Vector3(-1.6, 0, -13.4))
			b.spill(_one(b, &"avocado_sushi").def.juice, Vector3(0.4, 0, -12.8))
			roe._begin(roe.def.attacks[0])
		34:
			_one(b, &"mango_sushi")._begin(_one(b, &"mango_sushi").def.attacks[0])
		64:
			_one(b, &"eel_sushi")._begin(_one(b, &"eel_sushi").def.ultimate)
		92:
			var big: Node3D = b.encounter.serve(roe.def.big, Vector3(-0.4, 0, -16.0), roe)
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


## 四只一起狂暴，脸朝着镜头。
func _pose_fury(b: Node) -> bool:
	var t := _ready_at(b)
	if t == 1:
		for f: Node3D in b.encounter.stage:
			f.enraged = true
	return t >= 56


static func _doing(battle: Node, id: StringName, clock: int) -> bool:
	return battle.foes.any(func(f: Node3D) -> bool: return f.run != null and f.run.def.id == id and f.run.clock >= clock)


## 大鱼籽飞到半路一下打爆。
func _pop(battle: Node) -> bool:
	for f in battle.foes:
		if f.def.look == &"big_roe" and not f.on_head() and f.age > 20:
			f.hurt(99999.0, Vector3.FORWARD, 0.0, 0.0, {"owner": battle.fighters[0]})
			return true
	return false


## 站稳了的那只掉料。
func _shed(battle: Node) -> bool:
	var stage: Array = battle.encounter.stage if battle.encounter != null else []
	if stage.is_empty() or stage[0].state != stage[0].State.ROAM or stage[0].state_ticks < 6:
		return false
	stage[0].crack(&"slices")
	# 在规则这一步外面掉的料，通知等不到下一步，直接递给画面。
	for host in root.get_children():
		if host is Host:
			host.sushi._happen(battle.events.back())
	return true


## 三种倒法摆在一起：破韧、转晕、掉料。
var _hit_at := -1
func _knock(battle: Node) -> bool:
	var stage: Array = battle.encounter.stage if battle.encounter != null else []
	if stage.size() < 3 or stage.any(func(f: Node3D) -> bool: return f.state == f.State.ENTER or f.covered()):
		return false
	if _hit_at < 0:
		_hit_at = battle.ticks
		stage[0].crack(&"slices")
		stage[1].dizzy()
		stage[2]._break()
	return battle.ticks > _hit_at + 40


## 最后一击打在鱼籽上，看它往哪边飞。
var _swatted := -1
func _swat(battle: Node) -> bool:
	var stage: Array = battle.encounter.stage if battle.encounter != null else []
	if _swatted < 0:
		if stage.is_empty() or stage.any(func(f: Node3D) -> bool: return f.state == f.State.ENTER or f.covered()):
			return false
		_swatted = battle.ticks
		stage[0].global_position = battle.fighters[0].global_position + Vector3(2.2, 0, 0.2)
		stage[0].hurt(99999.0, battle.fighters[0].global_position.direction_to(stage[0].global_position), 0.0, 0.0, {"owner": battle.fighters[0]})
	return battle.ticks >= _swatted + 11
