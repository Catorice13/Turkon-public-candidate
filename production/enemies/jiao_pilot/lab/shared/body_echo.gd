extends Node3D
## Freeze selected painted masses on the rig at their actual world positions.
const Ink = preload('res://shared/body_echo.gdshader')
const CAPACITY := 3
const WALK_FIRST := 1.12
const WALK_INTERVAL := 2.55
const DASH_INTERVAL := .36
var slots: Array[Dictionary] = []
var next_slot := 0
var walking_metres := 0.0
var dash_metres := 0.0
var was_dashing := false
var stamps_walk := 0
var stamps_dash := 0
var enabled := true
var dash_life_ticks := 15

func setup(actor):
	var live: Skeleton3D = actor.sk
	for index in CAPACITY:
		var frozen := Skeleton3D.new()
		add_child(frozen)
		for i in live.get_bone_count():
			frozen.add_bone(live.get_bone_name(i))
			frozen.set_bone_parent(i, live.get_bone_parent(i))
			frozen.set_bone_rest(i, live.get_bone_rest(i))
		var ink := ShaderMaterial.new()
		ink.shader = Ink
		for original: MeshInstance3D in actor.silhouette_subjects:
			var label := str(original.name).to_lower().replace("_", " ")
			if not (label.begins_with('cross wrap') or label.begins_with('trousers') or label.begins_with('ink hair') or label.begins_with('brush ponytail') or label.begins_with('overlapping rear') or label.begins_with('leather boot') or label.begins_with('visible skin') or label.begins_with('wrapl') or label.begins_with('wrapr')):continue
			var copy := MeshInstance3D.new()
			copy.mesh = original.mesh
			copy.skin = original.skin
			copy.material_override = ink
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			frozen.add_child(copy)
			copy.skeleton = NodePath('..')
			copy.transform = live.global_transform.affine_inverse()*original.global_transform
		frozen.hide()
		slots.append({'skeleton':frozen, 'ink':ink, 'elapsed':0, 'life':0})

func stamp(live:Skeleton3D, dash:bool):
	var record:Dictionary = slots[next_slot]
	next_slot = (next_slot+1)%CAPACITY
	var frozen:Skeleton3D = record.skeleton
	frozen.global_transform = live.global_transform
	for i in live.get_bone_count():
		frozen.set_bone_pose_position(i,live.get_bone_pose_position(i))
		frozen.set_bone_pose_rotation(i,live.get_bone_pose_rotation(i))
		frozen.set_bone_pose_scale(i,live.get_bone_pose_scale(i))
	record.elapsed=0
	record.life=dash_life_ticks if dash else 12
	record.ink.set_shader_parameter('density', .52 if dash else .21)
	record.ink.set_shader_parameter('age',0.)
	record.ink.set_shader_parameter('seed',float((stamps_walk+stamps_dash)%13))
	frozen.show()
	if dash:stamps_dash+=1
	else:stamps_walk+=1

func advance(actor,travel:float,dash:bool,walk:bool):
	for record in slots:
		if record.elapsed>=record.life:continue
		record.elapsed+=1
		if record.elapsed>=record.life or not enabled:record.skeleton.hide()
		else:record.ink.set_shader_parameter('age',float(record.elapsed)/record.life)
	if enabled and travel>.005:
		if dash:
			walking_metres=0.
			if not was_dashing:dash_metres=DASH_INTERVAL
			dash_metres+=travel
			if dash_metres>=DASH_INTERVAL:
				stamp(actor.sk,true)
				dash_metres=fmod(dash_metres,DASH_INTERVAL)
		elif walk:
			walking_metres+=travel
			if walking_metres>=WALK_FIRST:
				stamp(actor.sk,false)
				walking_metres-=WALK_INTERVAL
	was_dashing=dash

