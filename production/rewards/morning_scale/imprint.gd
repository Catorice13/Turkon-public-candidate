extends Node3D
## A visual tape only. Bind the original meshes to a separate pose, never a second Fighter.
const Room = preload("encounter.gd")
const Actor = preload("../../whitebox_room/view/actor_view.gd")
const Weather = preload("../../morning_room/view/weather.gd")
const WASH = preload("wash.gdshader")
var _paint := ShaderMaterial.new()
var _bones: Skeleton3D
var _rig: Skeleton3D
var _original: Array[MeshInstance3D] = []
var _copies: Array[MeshInstance3D] = []
var _frames: Array[Array] = []
var _appear := 0.0
var _slot := 0


func bind(actor: Actor) -> void:
	_slot = actor.fighter.slot
	_paint.shader = WASH
	_paint.set_shader_parameter("cloud",Weather.cloud())
	_paint.set_shader_parameter("pigment",Color(["09383d","36214c","173c56","572833"][_slot]))
	var skin := actor.performer.skin
	if skin is Actor.SkeletalSkin:
		_bones = skin.skeleton
		_rig = Skeleton3D.new()
		add_child(_rig)
		for i in _bones.get_bone_count():
			_rig.add_bone(_bones.get_bone_name(i))
			_rig.set_bone_parent(i,_bones.get_bone_parent(i))
			_rig.set_bone_rest(i,_bones.get_bone_rest(i))
	for m: MeshInstance3D in skin.meshes:
		if m.visible:
			_copy(m,true)
	for m: MeshInstance3D in actor.weapon.model.find_children("*","MeshInstance3D",true,false):
		_copy(m,false)
	_frames.resize(Room.DELAY)
	for i in Room.DELAY:
		var frame: Array[Transform3D] = []
		frame.resize(_copies.size()+(1+_rig.get_bone_count() if _rig else 0))
		_frames[i] = frame
	hide()


func _copy(source: MeshInstance3D, body: bool) -> void:
	var part := Actor.Models.part(source.mesh,_paint)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	if body and _rig:
		part.skin = source.skin
		part.skeleton = part.get_path_to(_rig)
	_original.append(source)
	_copies.append(part)


func present(w: Room) -> void:
	var frame: Array = _frames[w.ticks%Room.DELAY]
	var n := _copies.size()
	if w.past.has(_slot) and w.age <= 0:
		if _rig:
			_rig.global_transform = frame[n]
			for i in _rig.get_bone_count():
				_rig.set_bone_pose(i,frame[n+1+i])
		for i in n:
			_copies[i].global_transform = frame[i]
	if not w.solved():
		for i in n:
			frame[i] = _original[i].global_transform
		if _bones:
			frame[n] = _bones.global_transform
			for i in _bones.get_bone_count():
				frame[n+1+i] = _bones.get_bone_pose(i)
	_appear = move_toward(_appear,1.0 if w.past.has(_slot) and w.age <= 0 else 0.0,0.044)
	visible = _appear > 0.0 and w.past.has(_slot)
	if visible:
		var separation := 1.0
		for f in w.fighters:
			separation = minf(separation,smoothstep(0.13,0.72,f.global_position.distance_to(w.past[_slot])))
		_paint.set_shader_parameter("amount",_appear)
		_paint.set_shader_parameter("presence",0.10+0.90*separation)
