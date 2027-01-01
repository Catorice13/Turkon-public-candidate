extends RefCounted
## 早市第二批三只占位模型共用的脸：大圆眼、一点高光、小嘴。正式模型做好以后这里就用不上了。

const M = preload("../models.gd")


## 脸朝 +Z。z 是脸面离中线多远，apart 是眼睛离中线多远，size 是眼白半径。
static func put(on: Node3D, y: float, z: float, apart: float, size: float, sleepy := false) -> void:
	for side: float in [-1.0, 1.0]:
		var turn := side * 0.28
		for layer: Array in [["White_", 1.0, 0.0, Color("fbf7ee"), 0.4], ["Iris", 0.74, 0.42, Color("3a221a"), 0.15], ["Glint", 0.22, 0.86, Color.WHITE, 0.2]]:
			var ball := M.part(M.ball(size * layer[1]), M.paint(layer[3], layer[4]))
			ball.name = layer[0]
			ball.scale = Vector3(0.92, 1.0, 0.5)
			ball.position = Vector3(side * apart, y, z) + Vector3(sin(turn), 0, cos(turn)) * size * layer[2] + (Vector3(-0.3, 0.36, 0) * size if layer[0] == "Glint" else Vector3.ZERO)
			on.add_child(ball)
		if sleepy:
			var lid := M.part(M.ball(size * 1.1), M.paint(Color("f4f3ea"), 0.4), Vector3(side * apart, y + size * 0.62, z + size * 0.06))
			lid.name = "Lid_"
			lid.scale = Vector3(1.0, 0.62, 0.62)
			on.add_child(lid)
	var mouth := M.part(M.ball(size * 0.34), M.paint(Color("442721")), Vector3(0, y - size * 1.15, z + size * 0.35))
	mouth.name = "Mouth"
	mouth.scale = Vector3(1.3, 0.35, 0.4)
	on.add_child(mouth)


## 小零件不描边，免得外缘提示糊成一团。
static func bit(on: Node3D, mesh: Mesh, color: Color, at: Vector3, size := Vector3.ONE, turn := Vector3.ZERO, rough := 0.5) -> MeshInstance3D:
	var node := M.part(mesh, M.paint(color, rough), at)
	node.scale = size
	node.rotation = turn
	node.set_meta(&"skip_edge", true)
	on.add_child(node)
	return node


static func tube(top: float, bottom: float, high: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = high
	mesh.radial_segments = 28
	return mesh


static func hoop(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 28
	mesh.ring_segments = 10
	return mesh


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
