extends "../../rewards/morning_scale/imprint.gd"
const CUTOUT = preload("cutout.gdshader")


func bind(actor: Actor) -> void:
	super(actor)
	_paint.shader = CUTOUT
	_paint.set_shader_parameter("cloud",Weather.cloud())


## Retarget only the current world pose; no second player, physics or audio.
func follow(actor: Actor, target: Vector3) -> void:
	var f := actor.fighter
	var along := Room.flat(f.facing)
	var forward := Room.point(Vector2(along.x,-along.y))
	var yaw := f.facing.signed_angle_to(forward,Vector3.UP)
	var basis := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*0.91)
	var pose := Transform3D(basis,target-basis*f.global_position)
	if _rig:
		_rig.global_transform = pose*_bones.global_transform
		for i in _bones.get_bone_count():
			_rig.set_bone_pose(i,_bones.get_bone_pose(i))
	for i in _copies.size():
		_copies[i].global_transform = pose*_original[i].global_transform
	_paint.set_shader_parameter("foot",target)
	show()
