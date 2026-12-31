extends SceneTree
## 样台出图，必须开窗口：sh /c/Turkon/production/one_window.sh 1152x648 --fixed-fps 60 --script <本文件> -- shots=名字,名字 out=前缀
## stand 占位寿司；fight 正式模型的战斗镜头；front、near、back、dark 近景；faces 表情；bits 飞行物；flex 鳗鱼弯曲。
## 加 veils=4 是海苔叠层做法。

const Shop = preload("../view/shop.gd")
const Look = preload("../../enemies/sushi_four/look.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const KINDS: Array[StringName] = [&"mango_sushi", &"roe_sushi", &"eel_sushi", &"avocado_sushi"]

var shop := Shop.new()
var camera := Camera3D.new()
var actors := Node3D.new()
var out := ""


func _initialize() -> void:
	var options := {}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	out = options.get("out", "shot_")
	Look.veils = int(options.get("veils", "0"))
	await process_frame
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(shop)
	shop.build()
	root.add_child(actors)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.cull_mask &= ~Shop.MIRROR_LAYER
	camera.far = 80.0
	root.add_child(camera)
	camera.make_current()
	for word: String in options.get("shots", "stand").split(","):
		for node in actors.get_children():
			node.free()
		shop.hide_ground(false)
		shop.belt.show()
		shop.get_node("Counter").show()
		call("_" + word)
		for i in 12:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + word + ".png")
		print(word)
	actors.free()
	shop.free()
	Look.forget()
	await process_frame
	quit()


## 战斗镜头：at 是画面中心对着的地面点。
func look(at := Vector3.ZERO, size := PartyFrame.SIZE_FIGHT, pitch := PartyFrame.PITCH_FIGHT, yaw := PartyFrame.YAW) -> void:
	camera.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	camera.position = at + camera.basis.z * 30.0
	camera.size = size


## 画面里往右 x 米、往里 y 米的地面点。
func spot(x: float, y: float) -> Vector3:
	return PartyFrame.right() * x + PartyFrame.ahead() * y


func _stand() -> void:
	var Placeholder: GDScript = load("res://../production/whitebox_room/view/foes/sushi.gd")
	look()
	for i in 4:
		var one: RefCounted = Placeholder.new(KINDS[i])
		actors.add_child(one.build())
		one.idle(0.0)
		one.body.position = spot(-4.2 + 2.8 * i, -0.6)
		one.body.rotation.y = PartyFrame.YAW + 0.25
	# 传送带上那只，看带面够不够宽。
	var rider: RefCounted = Placeholder.new(&"eel_sushi")
	actors.add_child(rider.build())
	rider.idle(0.0)
	rider.body.transform = shop.belt.at(8.6)
	rider.body.rotation.y = 0.0


func put(node: Node3D, at: Vector3, turn := 0.0, size := 1.0) -> Node3D:
	actors.add_child(node)
	node.transform = Transform3D(Basis(Vector3.UP, PartyFrame.YAW + turn) * Basis.from_scale(Vector3.ONE * size), at)
	return node


func _fight() -> void:
	look()
	for i in 4:
		put(Look.figure(KINDS[i]), spot(-4.2 + 2.8 * i, -0.4 if i % 2 == 0 else -1.7), [0.35, -0.1, 0.25, -0.35][i])
	var rider := put(Look.figure(&"eel_sushi"), Vector3.ZERO)
	rider.transform = shop.belt.at(8.4)
	rider.rotation.y = 0.3
	var waiting := put(Look.figure(&"mango_sushi"), Vector3.ZERO)
	waiting.transform = shop.belt.at(18.0)
	waiting.rotation.y = 1.2
	put(Look.piece(&"ServingDome"), waiting.position)


## 四只排成 2×2，正面略低的镜头，和合照的角度接近。
func _front(turn := 0.0, pitch := deg_to_rad(12.0), size := 3.7) -> void:
	look(Vector3.UP * 0.0, size, pitch)
	for i in 4:
		var one := put(Look.figure(KINDS[i]), Vector3.ZERO, turn)
		one.position = camera.basis.x * (-1.45 + 2.9 * (i % 2)) + camera.basis.y * (0.32 - 1.80 * (i / 2)) + Vector3.UP * 0.0
	shop.hide_ground(true)


func _near() -> void:
	_front(0.32, deg_to_rad(20.0))


func _back() -> void:
	_front(PI + 0.4, deg_to_rad(28.0))


## 表情和掉料：每只一行五格，平时、出手前、发懵、狂暴、掉料。
func _faces() -> void:
	look(Vector3.ZERO, 7.4, deg_to_rad(16.0))
	shop.hide_ground(true)
	for i in 4:
		for k in 5:
			var one := put(Look.figure(KINDS[i]), Vector3.ZERO, 0.0)
			one.position = camera.basis.x * (-5.2 + 2.6 * k) + camera.basis.y * (2.15 - 1.82 * i)
			if k == 4:
				Look.bare(one, true)
			else:
				Look.mood(one, Look.MOODS[k])
			if k == 3:
				Look.rage(one, 1.0)
	_white()


## 与合照同角度：略微俯视、身子朝画面右边偏一点。
func _match() -> void:
	shop.hide_ground(true)
	_front(0.30, deg_to_rad(10.0), 3.75)
	_white()


func _white() -> void:
	var wall := MeshInstance3D.new()
	wall.mesh = QuadMesh.new()
	wall.mesh.size = Vector2(40, 40)
	wall.material_override = StandardMaterial3D.new()
	wall.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall.material_override.albedo_color = Color(0.86, 0.86, 0.87)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.layers = 1
	actors.add_child(wall)
	wall.basis = camera.basis
	wall.position = camera.basis.z * 4.0 * -1.0 + camera.position - camera.basis.z * 30.0
	shop.belt.hide()
	shop.hide_ground(true)
	shop.get_node("Counter").hide()


## 纯黑剪影，战斗镜头。
func _dark() -> void:
	look(Vector3.ZERO, 4.6)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	for i in 4:
		var one := put(Look.figure(KINDS[i]), spot(-3.0 + 2.0 * i, 0.0), 0.25)
		for part: MeshInstance3D in one.find_children("*", "MeshInstance3D", true, false):
			part.material_override = black
	_white()


## 鳗鱼：平时、两端上弹、一头上一头下、压平当冲浪板，加一块看底面。
func _flex() -> void:
	look(Vector3.ZERO, 3.0, deg_to_rad(18.0))
	shop.hide_ground(true)
	var poses := [[0.0, 0.0, 0.0], [1.0, 1.0, 0.0], [-0.35, 1.0, 0.25], [0.45, 0.45, 1.0]]
	for i in 4:
		var one := put(Look.figure(&"eel_sushi"), Vector3.ZERO, 0.22)
		one.position = camera.basis.x * (-1.32 + 2.64 * (i % 2)) + camera.basis.y * (0.05 - 1.42 * (i / 2))
		Look.bend(one, poses[i][0], poses[i][1], poses[i][2])
		if i == 3:
			for word: String in ["Seat", "Body", "Face", "Eyepatch", "Hand_L", "Hand_R"]:
				one.find_child(word, true, false).hide()
			one.find_child("Topping", true, false).transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-100.0)), Vector3(0, 0.35, 0.75))


## 全部飞行物。
func _bits() -> void:
	look(Vector3(0, 0.45, 0), 5.3)
	var rows := [[&"MangoSlice", -3.9, 1.7, 0.45, 1.0], [&"GuardFlake", -2.4, 1.7, 0.6, 1.4], [&"GuardTile", -1.05, 1.7, 0.6, 1.0], [&"NoriStar", 0.3, 1.7, 0.5, 1.4], [&"JuiceBomb", 1.45, 1.7, 0.4, 1.0], [&"DizzyStar", 2.45, 1.7, 0.7, 1.8],
		[&"BigRoe", -3.6, -1.1, 0.6, 1.0], [&"Pit", 1.7, -1.2, 0.72, 0.62], [&"Pit", 0.35, -1.0, 0.52, 0.45]]
	for row: Array in rows:
		var bit := put(Look.piece(row[0]), spot(row[1], row[2]) + Vector3.UP * row[3], 0.0, row[4])
		if row[0] == &"NoriStar" or row[0] == &"MangoSlice":
			bit.rotate_object_local(Vector3.RIGHT, 0.5)
	for i in 6:
		put(Look.piece(&"SmallRoe"), spot(-2.45 + 0.36 * i, -1.5 + 0.22 * sin(i * 1.1)) + Vector3.UP * 0.55, 0.0, 1.15 - 0.11 * i)
	var friend := put(Look.figure(&"roe_sushi"), spot(3.55, -1.6), 0.0)
	var coat := Look.piece(&"SugarCoat")
	friend.add_child(coat)
	coat.position.y = 0.2


## 海苔做法对比：同一个镜头，分别用 veils=0 和 veils=4 各拍一次。
## 脸和掉料的近景：平时、出手前两只一排，下面是掉料。
func _close() -> void:
	look(Vector3.ZERO, 3.9, deg_to_rad(24.0))
	shop.hide_ground(true)
	for i in 8:
		var one := put(Look.figure(KINDS[i % 4]), Vector3.ZERO, 0.18)
		one.position = camera.basis.x * (-2.55 + 1.7 * (i % 4)) * 1.02 + camera.basis.y * (0.25 - 1.75 * (i / 4))
		if i > 3:
			Look.bare(one, true)


func _nori() -> void:
	look(Vector3(0, 0.66, 0), 2.1, deg_to_rad(20.0))
	put(Look.figure(&"roe_sushi"), spot(-0.72, 0.0), 0.25)
	put(Look.figure(&"eel_sushi"), spot(1.05, 0.0), -0.2)
