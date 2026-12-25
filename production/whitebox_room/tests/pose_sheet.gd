extends SceneTree
## 动作对照表：两位角色用同一把武器做同一套输入，逐格截图。
## godot --path turkon --script …/pose_sheet.gd -- 输出.png [corn] [动作名...]

const Kit = preload("kit.gd")
const ActorView = preload("../view/actor_view.gd")
const RoomView = preload("../view/room_view.gd")
const Models = preload("../view/models.gd")
const CELL := Vector2i(400, 250)
const PITCH := deg_to_rad(32.0)
const DT := 1.0 / 60.0
const COLUMNS := 6

var kit: Kit
var camera := Camera3D.new()
var battle: Node3D
var views: Array[ActorView] = []
var clock := 0


func _initialize() -> void:
	await process_frame
	kit = Kit.new(self)
	var args := OS.get_cmdline_user_args()
	var weapon: Resource = Kit.CORN if "corn" in args else Kit.BAGUETTE
	root.size = CELL
	root.content_scale_size = CELL
	root.msaa_3d = Viewport.MSAA_4X
	var stage := RoomView.new()
	root.add_child(stage)
	stage._light()
	var ground := PlaneMesh.new()
	ground.size = Vector2(90, 90)
	stage.add_child(Models.part(ground, Models.paint(Color("7d8a8e"), 0.8)))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.9
	root.add_child(camera)
	camera.make_current()
	# 动作名 → [输入, 截图步]。输入：a 点按，h 按住，s 技能，d 闪避，m 移动。
	var cases := {
		"combo": [func(f: Kit.InputFrame, t: int) -> void: f.attack = t % 9 == 0 and t < 90, range(4, 164, 5)],
		"charge": [func(f: Kit.InputFrame, t: int) -> void: f.attack = t == 0; f.attack_held = t < 50, [6, 20, 40, 50, 54, 57, 60, 64, 68, 74, 80, 88]],
		"skill": [func(f: Kit.InputFrame, t: int) -> void: f.skill = t == 0, range(2, 58, 4)],
		"run": [func(f: Kit.InputFrame, t: int) -> void: f.move = Vector3(1, 0, 0.4).normalized(), range(200, 224, 3)],
		"walk": [func(f: Kit.InputFrame, t: int) -> void: f.move = Vector3(1, 0, 0.4).normalized(), range(40, 72, 4)],
		"dodge": [func(f: Kit.InputFrame, t: int) -> void: f.dodge = t == 0; f.move = Vector3.RIGHT if t < 2 else Vector3.ZERO, range(1, 25, 3)],
	}
	var chosen := cases.keys().filter(func(k: String) -> bool: return k in args)
	if chosen.is_empty():
		chosen = cases.keys()
	var cells: Array[Image] = []
	for id: String in chosen:
		var s := await _open(weapon)
		var last: int = cases[id][1][-1]
		for t in last + 1:
			var frames := []
			for i in 2:
				var f := kit.frame(Vector3.ZERO, Vector3(0.8, 0, 0.6))
				cases[id][0].call(f, t)
				frames.append(f)
			s.battle.step(frames)
			for view in views:
				view.present(DT, camera.global_basis.z)
			if t in cases[id][1]:
				cells.append(await _shoot())
				# 回到物理步，移动才按 1/60 秒计算。
				await physics_frame
		while cells.size() % COLUMNS != 0:
			cells.append(Image.create(CELL.x, CELL.y, false, Image.FORMAT_RGB8))
		for view in views:
			view.queue_free()
		views.clear()
		s.queue_free()
		await process_frame
	var sheet := Image.create(CELL.x * COLUMNS, CELL.y * cells.size() / COLUMNS, false, Image.FORMAT_RGB8)
	for i in cells.size():
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % COLUMNS, i / COLUMNS) * CELL)
	sheet.save_png(args[0])
	quit()


func _open(weapon: Resource) -> Kit.Session:
	var s := Kit.Session.new()
	root.add_child(s)
	for i in 2:
		var fighter := Kit.Fighter.new()
		fighter.setup(i, Kit.BODY, Kit.WeaponInstance.new(weapon))
		s.battle.add_fighter(fighter, Kit.PartyFrame.right() * (i * 2.6 - 1.3))
		var view := ActorView.new()
		root.add_child(view)
		view.setup(fighter, i as ActorView.Look)
		views.append(view)
	battle = s.battle
	await physics_frame
	return s


func _shoot() -> Image:
	var middle: Vector3 = (battle.fighters[0].global_position + battle.fighters[1].global_position) * 0.5 + Vector3.UP * 0.8
	var up := Vector3.UP * cos(PITCH) + Kit.PartyFrame.ahead() * sin(PITCH)
	var back := Vector3.UP * sin(PITCH) - Kit.PartyFrame.ahead() * cos(PITCH)
	camera.global_transform = Transform3D(Basis(Kit.PartyFrame.right(), up, back), middle + back * 20.0)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.get_size() != CELL:
		image.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return image
