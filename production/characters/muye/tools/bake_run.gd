extends SceneTree
## 从 Quaternius 通用动画库（CC0）取出慢跑和冲刺各一圈，换算成木叶的腿长，存成 run_cycle.res。
## 动画库不进仓库，要重新取时把路径传进来：
## godot --headless --path turkon --script <本文件> -- <UAL1_Standard.glb 的路径>

const RunCycle = preload("res://players/look/run_cycle.gd")
const Build = preload("res://players/look/build.gd")
const CLIPS := ["Jog_Fwd_Loop", "Sprint_Loop"]
const FINE := 480
const FLIP := Basis(Vector3.UP, PI)
## 动画里脚掌着地时，前掌骨离地不超过这么高。
const CONTACT := 0.036
var player: AnimationPlayer
var bones: Skeleton3D


func _initialize() -> void:
	await process_frame
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	document.append_from_file(OS.get_cmdline_user_args()[0], state)
	var library := document.generate_scene(state)
	root.add_child(library)
	player = library.find_children("*", "AnimationPlayer", true, false)[0]
	bones = library.find_children("*", "Skeleton3D", true, false)[0]
	var build := Build.new()
	var out := RunCycle.new()
	for clip: String in CLIPS:
		player.play(clip)
		var length := player.get_animation(clip).length
		var ratio := (build.thigh + build.shin) / (_rest("thigh_l").distance_to(_rest("calf_l")) + _rest("calf_l").distance_to(_rest("foot_l")))
		var spans := []
		for side: String in ["_l", "_r"]:
			var down := []
			for i in FINE:
				player.seek(length * i / FINE, true)
				down.append(_at("ball" + side).y < CONTACT)
			var on := 0
			while not (down[on] and not down[on - 1]):
				on += 1
			var off := on
			while down[off % FINE]:
				off += 1
			spans.append([float(on) / FINE, float(off) / FINE])
		var marks := [spans[0][0], spans[0][1], spans[1][0], spans[1][1]]
		while marks[2] < marks[1]:
			marks[2] += 1.0
			marks[3] += 1.0
		while marks[2] > marks[1] + 1.0:
			marks[2] -= 1.0
			marks[3] -= 1.0
		out.marks.append_array(PackedFloat32Array(marks))
		var middle := 0.0
		for i in RunCycle.SAMPLES:
			player.seek(length * i / RunCycle.SAMPLES, true)
			middle += _at("pelvis").y / RunCycle.SAMPLES
		for i in RunCycle.SAMPLES:
			player.seek(length * i / RunCycle.SAMPLES, true)
			out.bob.append((_at("pelvis").y - middle) * ratio)
			for name: String in ["pelvis", "spine_03", "Head"]:
				var turn := (FLIP * bones.get_bone_global_pose(bones.find_bone(name)).basis * bones.get_bone_global_rest(bones.find_bone(name)).basis.inverse() * FLIP.inverse()).get_rotation_quaternion()
				out.turns.append_array(PackedFloat32Array([turn.x, turn.y, turn.z, turn.w]))
			for side: String in ["_l", "_r"]:
				out.arms.append(FLIP * (_at("lowerarm" + side) - _at("upperarm" + side)).normalized())
				out.arms.append(FLIP * (_at("hand" + side) - _at("lowerarm" + side)).normalized())
			for side: String in ["_l", "_r"]:
				var ankle := _at("foot" + side)
				var slope := _slope(_at("ball" + side) - ankle)
				var flat := _slope(_rest("ball" + side) - _rest("foot" + side))
				# 骨盆在动画里略微靠后，脚的前后以髋为准。
				out.feet.append(Vector3((ankle.z - _at("pelvis").z) * ratio, maxf(ankle.y - _rest("foot" + side).y, -0.02) * ratio, flat - slope))
		print("%s 一圈 %.2f 秒，触地 %.2f–%.2f，%.2f–%.2f，缩放 %.2f" % [clip, length, marks[0], marks[1], marks[2], marks[3], ratio])
	print("存 ", ResourceSaver.save(out, "res://players/look/run_cycle.res", ResourceSaver.FLAG_COMPRESS))
	quit()


func _at(bone: String) -> Vector3:
	return bones.get_bone_global_pose(bones.find_bone(bone)).origin


func _rest(bone: String) -> Vector3:
	return bones.get_bone_global_rest(bones.find_bone(bone)).origin


static func _slope(along: Vector3) -> float:
	return atan2(along.y, Vector2(along.x, along.z).length() * signf(along.z))
