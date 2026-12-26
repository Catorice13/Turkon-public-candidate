extends SceneTree
## 墨披风的拖后按秒算，与帧率无关。同一段动作分别按 30、60、150、300 帧跑，比每一段墨在同一时刻的位置。
## godot --headless --path turkon --script <本文件>

const MuyeSkin = preload("res://players/look/muye_skin.gd")
const RATES := [60, 30, 150, 300]
const LENGTH := 6.0
var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	var runs := {}
	for rate: int in RATES:
		runs[rate] = _run(rate)
	var base: Dictionary = runs[60]
	print("站、跑、急停、冲刺、转身、再站定，共 %.0f 秒，每 0.1 秒比一次" % LENGTH)
	for rate: int in RATES:
		if rate == 60:
			continue
		var worst := 0.0
		var when := 0.0
		for i in base.shape.size():
			for row in 16:
				var gap: float = (runs[rate].shape[i][row] as Vector3).distance_to(base.shape[i][row])
				if gap > worst:
					worst = gap
					when = i * 0.1
		_expect(worst < 0.03, "%d 帧和 60 帧：墨的位置最多差 %.1f 厘米（第 %.2f 秒）" % [rate, worst * 100.0, when])
	for rate: int in RATES:
		_expect(absf(runs[rate].late - 0.5) < 0.01 + 1.0 / rate, "%d 帧：下摆比身体晚 %.2f 秒起步" % [rate, runs[rate].late])
		_expect(runs[rate].home > 0.4 and runs[rate].home < 1.1, "%d 帧：急停后 %.2f 秒下摆才落回" % [rate, runs[rate].home])
		_expect(absf(runs[rate].leaf - base.leaf) < 0.05 and runs[rate].leaf > 1.5, "%d 帧：最后停下后 %.2f 秒聚成叶子" % [rate, runs[rate].leaf])
	# 旧做法按“往前数 30 帧”取，拿来对照：帧率一高就缩短。
	print("对照：旧做法固定往前数 30 帧，60 帧时晚 %.2f 秒，300 帧时只晚 %.2f 秒" % [30.0 / 60.0, 30.0 / 300.0])
	print("墨披风：%d 项检查，%d 项失败" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	checks += 1
	failures += 0 if ok else 1
	print("  %s %s" % ["通过" if ok else "失败", what])


## 第 t 秒的位置和朝向。0.5 秒起跑，1.7 秒急停，2.6 秒冲刺 8/30 秒，之后转身，3.4 秒站定。
## 起止都落在各种帧率共有的时刻上，这样比的只是披风，不是输入差了半帧。
func _path(t: float) -> Array:
	var x := 4.2 * clampf(t - 0.5, 0.0, 1.2) + 11.0 * clampf(t - 2.6, 0.0, 8.0 / 30.0)
	return [Vector3(x, 0.0, 0.0), PI * 0.5 + 2.6 * smoothstep(3.0, 3.4, t)]


func _run(rate: int) -> Dictionary:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_file(ProjectSettings.globalize_path("res://").path_join("../production/characters/muye/muye.glb").simplify_path(), state)
	var skin := MuyeSkin.new()
	root.add_child(skin)
	skin.setup(document.generate_scene(state))
	var out := {"shape": [], "late": -1.0, "home": -1.0, "leaf": -1.0}
	var apart := roundi(rate * 0.1)
	for i in int(LENGTH * rate) + 1:
		var t := float(i) / rate
		var at := _path(t)
		skin.global_transform = Transform3D(Basis(Vector3.UP, at[1]), at[0])
		skin.skeleton.force_update_transform()
		if i == 0:
			skin.snap()
		skin.flow(1.0 / rate)
		var paint: ShaderMaterial = skin.mantle.material_override
		var lag: PackedVector3Array = paint.get_shader_parameter("lag")
		var gust: PackedVector3Array = paint.get_shader_parameter("gust")
		if i % apart == 0:
			var rows := []
			for row in 16:
				var v := row / 15.0
				rows.append(lag[row] * v + gust[row] * v * v * 0.67)
			out.shape.append(rows)
		# 下沿读到的那一刻身体开始动，就是它晚了多少。
		var hem: Dictionary = skin.mantle.trail.sample(skin.mantle.LATE)
		if out.late < 0.0 and hem.center.x > 0.02 + _start(skin):
			out.late = t - 0.5
		if out.home < 0.0 and t > 1.7 and t < 2.6 and (lag[15] + gust[15] * 0.67).length() < 0.10:
			out.home = t - 1.7
		if out.leaf < 0.0 and t > 3.4 and skin.mantle.gathered >= 1.0:
			out.leaf = t - 3.4
	skin.free()
	return out


func _start(skin: Node3D) -> float:
	if not skin.has_meta("start"):
		skin.set_meta("start", skin.mantle.trail.center.x)
	return skin.get_meta("start")
