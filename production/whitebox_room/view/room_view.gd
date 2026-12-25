extends Node3D
## 早市白板场地的外观：潮湿石板、矮墙、摊台、薄雾和清晨光线。

const Stage = preload("../stage.gd")
const Session = preload("res://rooms/floor_session.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const Models = preload("models.gd")
const Air = preload("air.gd")
const STONE = preload("wet_stone.gdshader")
const GATE = preload("gate_mist.gdshader")

var session: Session
var _curtains: Array[Array] = []


func setup(target: Session, stage: Stage) -> void:
	session = target
	add_child(Air.new())
	var ground := PlaneMesh.new()
	ground.size = Vector2(90, 90)
	var stone := ShaderMaterial.new()
	stone.shader = STONE
	add_child(Models.part(ground, stone))
	var wall := Models.paint(Color("c9d2d2"), 0.8)
	var cap := Models.paint(Color("8ea3a5"), 0.7)
	for item in stage.walls:
		var from: Vector3 = item[0]
		var to: Vector3 = item[1]
		var tall: float = 2.6 if item[2] else 0.42
		_block((from + to) * 0.5 + Vector3.UP * tall * 0.5, Vector3(from.distance_to(to), tall, Stage.THICK), from, to, wall)
		_block((from + to) * 0.5 + Vector3.UP * (tall + 0.04), Vector3(from.distance_to(to) + 0.08, 0.08, Stage.THICK + 0.1), from, to, cap)
	for stall in Stage.STALLS:
		_stall(stall)
	for room in session.rooms:
		for door in room.doors:
			_door(room, door)


func _block(at: Vector3, size: Vector3, from: Vector3, to: Vector3, paint: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := Models.part(mesh, paint, at)
	var along := from.direction_to(to)
	node.rotation.y = atan2(-along.z, along.x)
	add_child(node)


func _stall(stall: Array) -> void:
	var at: Vector3 = stall[0]
	var size: Vector3 = stall[1]
	var root := Node3D.new()
	root.position = at
	root.rotation.y = stall[2]
	add_child(root)
	var body := BoxMesh.new()
	body.size = size
	root.add_child(Models.part(body, Models.paint(Color("a98d6d"), 0.75), Vector3.UP * size.y * 0.5))
	var top := BoxMesh.new()
	top.size = Vector3(size.x + 0.16, 0.07, size.z + 0.16)
	root.add_child(Models.part(top, Models.paint(Color("e6dccb"), 0.35), Vector3.UP * size.y))
	# 几摞蒸笼，标出这是早市。
	var long_x := size.x > size.z
	for i in 3:
		var offset := (i - 1) * 0.95
		for level in 1 + i % 2:
			var steamer := CylinderMesh.new()
			steamer.top_radius = 0.30
			steamer.bottom_radius = 0.30
			steamer.height = 0.19
			root.add_child(Models.part(steamer, Models.paint(Color("d3b27c") if level == 0 else Color("c39f68"), 0.7),
				Vector3(offset if long_x else 0.0, size.y + 0.13 + 0.2 * level, 0.0 if long_x else offset)))


func _door(room: BattleRoom, door: BattleRoom.Door) -> void:
	var side := door.inward.cross(Vector3.UP)
	for s: float in [-1.0, 1.0]:
		var post := BoxMesh.new()
		post.size = Vector3(0.44, 1.25, Stage.THICK + 0.24)
		add_child(Models.part(post, Models.paint(Color("6f8b8c"), 0.6), door.at + side * s * (door.width * 0.5 + 0.20) + Vector3.UP * 0.62))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(door.width, 1.9)
	var paint := ShaderMaterial.new()
	paint.shader = GATE
	var curtain := Models.part(sheet, paint)
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curtain)
	curtain.transform = Transform3D(Basis.looking_at(door.inward), door.at + Vector3.UP * 0.95)
	_curtains.append([room, paint, 0.0, curtain])


func present(delta: float) -> void:
	for item in _curtains:
		item[2] = move_toward(item[2], 1.0 if item[0].locked() else 0.0, delta * 3.0)
		item[1].set_shader_parameter("amount", item[2])
		item[3].visible = item[2] > 0.01
