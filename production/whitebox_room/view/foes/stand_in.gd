extends RefCounted
## 单敌测试的临时替身；待审的 Blender 资产不进运行目录。

const M = preload("../models.gd")
var kind: StringName
var body := Node3D.new()
var sheets: Array[Node3D]
var straw: Node3D


func _init(key: StringName) -> void:
	kind = key


func build() -> Node3D:
	match kind:
		&"lasagna":
			for i in 5:
				_slab(0.18 + i * 0.18, 0.12, "89401d")
				_slab(0.27 + i * 0.18, 0.075, "f9c160")
			_slab(0.81, 0.25, "fde6b1")
			for i in 5:
				sheets.append(_slab(1.065 + 0.11 * i, 0.075, "f4ae43"))
				sheets[i].rotation.y = 0.09 * sin(i * 4.1)
			for side in [-1,1]:
				body.add_child(M.part(M.ball(0.14), M.paint(Color("f7c56e")), Vector3(0.32 * side,0.1,0.17)))
		&"tea":
			var cup := CylinderMesh.new()
			cup.top_radius = 0.4
			cup.bottom_radius = 0.26
			cup.height = 0.88
			body.add_child(M.part(cup, M.paint(Color("fbb971"), 0.3), Vector3.UP * 0.61))
			var lid := M.part(M.ball(0.44), M.paint(Color("ffdbc5"), 0.2), Vector3.UP * 1.04)
			lid.scale.y = 0.65
			body.add_child(lid)
			var tube := CylinderMesh.new()
			tube.height = 0.65
			tube.top_radius = 0.075
			tube.bottom_radius = 0.075
			straw = M.part(tube, M.paint(Color("f65c80"), 0.25), Vector3.UP * 1.32)
			body.add_child(straw)
			for i in 16:
				var ring := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
				var pos := ring * 0.255 + Vector3.UP * (0.31 + 0.045 * sin(4.3 * i))
				if i >= 12:
					pos = Vector3.BACK.rotated(Vector3.UP, PI * (i + 0.5) * 0.5) * 0.21 + Vector3.UP * 0.1
				body.add_child(M.part(M.ball(0.06 if i < 12 else 0.1), M.paint(Color("281914"),0.14), pos))
		&"ice":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.36
			cone.bottom_radius = 0.07
			cone.height = 0.64
			body.add_child(M.part(cone, M.paint(Color("e7943b")), Vector3.UP * 0.32))
			for i in 3:
				body.add_child(M.part(M.ball(0.45 - 0.085 * i), M.paint(Color("fe9ea8" if i == 1 else "fbd2c6")), Vector3.UP * (0.8 + i * 0.22)))
	var depth := 0.46 if kind == &"lasagna" else (0.31 if kind == &"tea" else 0.40)
	for i in [-1,1]:
		body.add_child(M.part(M.ball(0.092), M.paint(Color("201611"), 0.1), Vector3(i * 0.17, 0.76, depth)))
		body.add_child(M.part(M.ball(0.019), M.paint(Color.WHITE), Vector3(i * 0.17 - 0.023, 0.795, depth + 0.081)))
	var mouth := M.part(M.ball(0.045), M.paint(Color("442721")), Vector3(0,0.7,depth+0.04))
	mouth.scale.y = 0.42
	body.add_child(mouth)
	return body


func _slab(y: float, height: float, colour: String) -> MeshInstance3D:
	var slab := BoxMesh.new()
	slab.size = Vector3(1.20, height, 0.90)
	var part := M.part(slab, M.paint(Color(colour), 0.34), Vector3.UP * y)
	body.add_child(part)
	return part


func pose(foe, _time: float, _gait: float) -> void:
	if kind == &"lasagna":
		for i in sheets.size():
			sheets[i].visible = i < foe.sheets
		if foe.sheets == 0:
			body.scale *= Vector3(1.1, 0.76, 1.15)
			var left: int = foe.refill_at - foe.battle.ticks
			if left > 0 and left < 36:
				sheets[0].visible = true
				sheets[0].scale.y = smoothstep(36, 0, left)
	elif kind == &"tea" and foe.run != null:
		var t: int = foe.run.clock
		var s = foe.run.def.strikes[0]
		var bow := smoothstep(0, s.open_tick - 4, t) * (1.0 - smoothstep(s.close_tick + 3, foe.run.def.total_ticks, t))
		body.rotate_object_local(Vector3.RIGHT, 1.08 * bow)
		body.position.y += bow * 0.24
		straw.rotation.x = 0.46 * bow
		straw.position.y = 1.32 - (0.09 * exp(-float((t - s.open_tick) % s.every_ticks) * 0.27) if t >= s.open_tick else 0.0)
