extends SceneTree
## 首领房出图，必须开窗口：sh /c/Turkon/production/one_window.sh 1152x648 --fixed-fps 60 --script <本文件> -- out=前缀 格名…
## 每一格：[启动参数, 打法, 从哪开始（walk 从店外走、in 直接在门里）, 什么时候截]。
## film=文件夹 frames=N every=2：等到时刻以后连拍，拿去接动图。

const Host = preload("boss_host.gd")
const Kit = preload("../../whitebox_room/tests/sushi_kit.gd")

var kit := Kit.new(self)
var wanted := {
	"street": [[], [], "walk", func(h: Node) -> bool: return h.ticks == 24],
	"tank": [[], [], "walk", func(h: Node) -> bool: return h.session.battle.fighters[0].global_position.x < 2.6],
	"door": [[], [], "walk", func(h: Node) -> bool: return h.session.battle.fighters[0].global_position.x < -2.0],
	"inside": [[], [], "walk", func(h: Node) -> bool: return h.session.battle.fighters[0].global_position.z < -5.2],
	"show": [["seed=3"], [&"still"], "in", func(h: Node) -> bool: return h.arena().clock == 1],
	"turntable": [["seed=3", "cut"], [&"hugger"], "in", func(h: Node) -> bool: return h.rider() != null],
	"lock": [[], [], "in", func(h: Node) -> bool: return h.arena().clock == 28],
	"slide": [[], [], "in", func(h: Node) -> bool: return h.arena().clock == 84],
	"lid": [[], [], "in", func(h: Node) -> bool: return h.arena().clock == 132],
	"photo": [[], [], "in", func(h: Node) -> bool: return h.arena().clock == 190],
	"leap": [[], [], "in", func(h: Node) -> bool: return h.arena().clock == 252],
	"fight": [["seed=3"], [&"still"], "in", func(h: Node) -> bool: return h.arena().clock < 0 and h.arena().wave > 0 and h.session.battle.encounter.stage.any(func(f: Node3D) -> bool: return f.state == f.State.ATTACK)],
	"ride": [["seed=3", "cut"], [&"still"], "in", func(h: Node) -> bool: return h.rider() != null and h.rider().run != null and h.rider().riding and h.rider().run.clock == 34],
	"rage": [["last=mango", "seed=2"], [&"still"], "in", func(h: Node) -> bool: return h.place.last != null and h.place.last.state == h.place.last.State.ROAM and h.place._rage >= 1.0],
	"ward": [["seed=3", "cut"], [&"hugger"], "in", func(h: Node) -> bool: return _ringing(h)],
	"north": [["seed=3", "cut"], [&"still"], "in", func(h: Node) -> bool: return _go(h, Vector3(-4.0, 0, -23.5), 200)],
	"west": [["seed=3", "cut"], [&"still"], "in", func(h: Node) -> bool: return _go(h, Vector3(-10.0, 0, -15.0), 200)],
	"south": [["seed=3", "cut"], [&"still"], "in", func(h: Node) -> bool: return _go(h, Vector3(-6.0, 0, -5.9), 200)],
	"won": [["cut", "seed=3"], [&"still"], "in", func(h: Node) -> bool: return _win(h)],
}
var _wait := 0


## 罩着时挨了一下，光纹正荡到一半。
func _ringing(h: Node) -> bool:
	for foe: Node3D in h.foe_views:
		var view: Variant = h.foe_views[foe]._actor
		if view == null or not "_spot" in view or h.session.battle.encounter == null or not foe.riding:
			continue
		# 上带坐稳以后替玩家敲它一下。
		if view._dome.visible and view._shut > 40 and view._spot == Vector3.ZERO:
			var me: Node3D = h.session.battle.fighters[0]
			me.global_position = h.session.battle.encounter.inside(foe.global_position, 0.6)
			view._knock = 1.0
			view._spot = view._struck_skin(me)
			_wait = 1
		if _wait > 0:
			_wait += 1
			return _wait > 2
	return false


func _go(h: Node, at: Vector3, steps: int) -> bool:
	h.session.battle.fighters[0].global_position = at
	_wait += 1
	return _wait > steps


## 直接把四只都打倒。
func _win(h: Node) -> bool:
	var battle: Node = h.session.battle
	if h.arena().phase == h.arena().Phase.CLEARED:
		h.session.battle.fighters[0].global_position = Vector3(-8.6, 0, -22.0)
		_wait += 1
		return _wait > 130
	if battle.encounter != null:
		for one: Node3D in battle.encounter.stage:
			if one.vulnerable():
				one.vitals.hp = 0.0
	return false


func _initialize() -> void:
	var out := ""
	var film := ""
	var frames := 40
	var every := 2
	var names := []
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
	await process_frame
	for name: String in names:
		var row: Array = wanted[name]
		_wait = 0
		Host.BossArena.seen = false
		var host := Host.new()
		host.asked = PackedStringArray(row[0] + ["demo"])
		host.crew = 1
		host.kit = kit
		host.play.assign(row[1])
		root.add_child(host)
		host.set_physics_process(false)
		await physics_frame
		await physics_frame
		if row[2] == "in":
			host.enter()
		for k in 60 * 90:
			host.advance()
			if row[3].call(host):
				break
		if DisplayServer.get_name() == "headless":
			print(name, " 第 ", host.ticks, " 步")
		elif film != "":
			for k in frames:
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [film, name, k], 0.93)
				for step in every:
					host.advance()
			print(name, " 连拍完，", Time.get_ticks_msec() / 1000, " 秒")
		else:
			for k in 8:
				await process_frame
				if k < 3 and row[2] == "walk":
					host.advance()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out + name + ".png")
			print(name, " 第 ", host.ticks, " 步，", Time.get_ticks_msec() / 1000, " 秒")
		host.free()
		await process_frame
	quit()
