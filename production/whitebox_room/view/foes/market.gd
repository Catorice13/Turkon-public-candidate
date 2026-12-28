extends RefCounted

const Models = preload("../models.gd")
const FILES := {
	&"milk": "milk/Milk.glb", &"soy": "soy/Soy.glb", &"stick": "stick/Stick.glb", &"jiao": "jiao/Jiao.glb"
}
var kind: StringName
var rig: Skeleton3D
var feet: Array[Node3D]
var straw: Node3D
var sheet: Node3D


func _init(key: StringName) -> void:
	kind = key


func build() -> Node3D:
	var body := Models.read(Models.MARKET + FILES[kind])
	for skeleton in body.find_children("*", "Skeleton3D", true, false):
		rig = skeleton
	if kind == &"milk":
		straw = Node3D.new()
		body.add_child(straw)
		straw.position.y = 1.215
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if "Foot" in mesh.name:
			feet.append(mesh)
		if "BeanSkin" in mesh.name:
			sheet = mesh
		if kind == &"milk" and ("Straw" in mesh.name or "Mouthpiece" in mesh.name):
			mesh.reparent(straw, false)
			mesh.position -= straw.position
	return body


func _bone(key: String, rot: Vector3, offset := Vector3.ZERO) -> void:
	var id := rig.find_bone(key)
	var rest := rig.get_bone_rest(id)
	rig.set_bone_pose_rotation(id, (Basis.from_euler(rot) * rest.basis.orthonormalized()).get_rotation_quaternion())
	rig.set_bone_pose_position(id, rest.origin + offset)


func pose(foe, time: float, gait: float) -> void:
	var charge := 0.0
	var release := 0.0
	if foe.run != null:
		var t: int = foe.run.clock
		var s = foe.run.def.strikes[0]
		charge = smoothstep(0, s.open_tick, t) * (1.0 - smoothstep(s.close_tick, s.close_tick + 19, t))
		release = sin(PI * clampf((t - s.open_tick) / 16.0, 0, 1))
	for i in feet.size():
		feet[i].position.y = 0.085 * maxf(0.0, gait * (-1 if i == 0 else 1))
	match kind:
		&"milk":
			straw.rotation.x = charge * (1.14 + sin(time * 35.0) * 0.022)
		&"soy":
			if sheet != null:
				sheet.visible = foe.run == null or foe.run.clock < foe.run.def.first_open()
		&"jiao":
			_bone("Body", Vector3(0, 0, 0.08 * gait))
			for side in [-1.0, 1.0]:
				var step := maxf(0, gait * side)
				var fold: float = side * (step * 0.46 + 0.21 * charge - 0.11 * release)
				_bone("PleatL" if side < 0 else "PleatR", Vector3(0, 0, fold), Vector3.UP * 0.08 * step)
		&"stick":
			_bone("Bend", Vector3(0.15 * gait - 0.20 * charge + 0.35 * release, 0, 0))
			for side in [-1.0, 1.0]:
				var gap: float = side * (0.12 * charge + 0.04 * sin(time * 30) * charge)
				_bone("TipL" if side < 0 else "TipR", Vector3(0.15 * release, 0, gap))
