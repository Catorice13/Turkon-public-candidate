extends SceneTree
## 转台和小菜的近景，必须开窗口：sh /c/Turkon/production/one_window.sh 1152x648 --fixed-fps 60 --script <本文件> -- out=前缀 near menu …
## 都在整间首领房里拍，光和倒影同实战。near 吧台一侧近景，low 更近、更低，edge 台沿断面，gate 活板门，bend 转角，menu、menu2 全部小菜。
## film=文件夹 frames=N every=2：带子走动的连拍，用排在最前面的那个画面。

const Host = preload("boss_host.gd")
const Belt = preload("../view/belt.gd")
const PartyFrame = preload("res://combat/party_frame.gd")

var camera := Camera3D.new()
var host: Host
var table: Belt
## 画面 → [看哪个地面点, 画面高多少米, 俯角]
var views := {
	"near": [Vector3(-3.2, 0.7, -25.2), 2.9, 32.0], "low": [Vector3(-1.0, 0.8, -25.2), 1.7, 24.0], "edge": [Vector3(2.2, 0.55, -24.6), 1.5, 20.0],
	"bend": [Vector3(-11.4, 0.7, -24.0), 5.2, 32.0], "gate": [Vector3(0.0, 0.5, -5.0), 5.2, 32.0],
	"menu": [Vector3(0, 0.08, -15.0), 3.25, 34.0], "menu2": [Vector3(0, 0.08, -15.0), 3.25, 34.0],
}


func _initialize() -> void:
	var out := ""
	var film := ""
	var frames := 60
	var every := 2
	var names := []
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		match pair[0]:
			"out": out = pair[1]
			"film": film = pair[1]
			"frames": frames = pair[1].to_int()
			"every": every = pair[1].to_int()
			_: names.append(option)
	await process_frame
	Host.BossArena.seen = false
	host = Host.new()
	host.asked = PackedStringArray(["seed=3", "cut", "demo"])
	host.crew = 1
	host.play.assign([&"still"])
	host.kit = Host.Kit.new(self)
	root.add_child(host)
	host.set_physics_process(false)
	await physics_frame
	host.enter()
	for k in 150:
		host.advance()
	print("进店完，", Time.get_ticks_msec() / 1000, " 秒")
	table = host.place.table
	for view: Node3D in host.foe_views.values():
		view.hide()
	for layer: CanvasLayer in host.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.cull_mask &= ~(1 << 10)
	camera.far = 80.0
	for name: String in names:
		var row: Array = views[name]
		var at: Vector3 = row[0]
		if not name.begins_with("menu"):
			var here := table.at(table.near(at)).origin
			at = Vector3(here.x, at.y, here.z)
		else:
			_menu(at, name == "menu2")
		var pitch := deg_to_rad(row[2])
		camera.basis = Basis(Vector3.UP, PartyFrame.YAW) * Basis(Vector3.RIGHT, -pitch)
		camera.position = at + camera.basis.z * 30.0
		camera.size = row[1]
		camera.make_current()
		var many := 1 if film == "" else frames
		for k in many:
			for i in (8 if k == 0 else 1):
				await process_frame
			await RenderingServer.frame_post_draw
			if film == "":
				root.get_texture().get_image().save_png(out + name + ".png")
			else:
				root.get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [film, name, k], 0.94)
				table.roll(table._gone + 0.02 * every, [] as Array[float])
		print(name, " ", Time.get_ticks_msec() / 1000, " 秒")
	host.free()
	await process_frame
	quit()


## 全部小菜排在场地正中的地上，釉色取各自的第一种；menu2 换第二种、转半圈。
func _menu(at: Vector3, other: bool) -> void:
	var i := 0
	for kind: StringName in Belt.MENU:
		var row := MultiMesh.new()
		row.transform_format = MultiMesh.TRANSFORM_3D
		row.use_custom_data = true
		row.mesh = Belt.food(kind)
		row.instance_count = 1
		var tints: Array = Belt.MENU[kind][0]
		var tint: Color = tints[(1 if other else 0) % tints.size()]
		var spot := Vector2((i % 6) - 2.5 + (0.5 if i / 6 == 2 else 0.0), 1 - i / 6) * Vector2(0.94, 1.45)
		row.set_instance_transform(0, Transform3D(Basis(Vector3.UP, PartyFrame.YAW + (PI if other else 0.0)), PartyFrame.right() * spot.x + PartyFrame.ahead() * spot.y + at - Vector3.UP * 0.08))
		row.set_instance_custom_data(0, Color(tint.r, tint.g, tint.b, 0.4))
		var node := MultiMeshInstance3D.new()
		node.multimesh = row
		node.material_override = table.plate
		host.add_child(node)
		i += 1
