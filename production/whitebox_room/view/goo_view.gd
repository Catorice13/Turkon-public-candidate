extends Node3D
## 粘脚的地毯。飞的时候地上先画范围、糯米团沿着弧线落下来，落地后铺开成一摊；位置、粗细和时刻全部读规则。
## 范围用糯米的绿色，不用红色：红色只留给会受伤的地方。规则里已经收掉的，画面自己淡完，不突然消失。

const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Flow = preload("foes/pose_flow.gd")
const Dough = preload("foes/dough.gd")
const SPAN = preload("span.gdshader")
const SHEET = preload("goo.gdshader")
const JADE = preload("foes/jade.gdshader")

const FADE := 0.16
const LIFT := 2.2
## 飞在半空时地上那圈范围的颜色：青团皮照到光的那一面，亮一点才看得清。
const TINT := Color("5c9a1c")
## 落地那一下先摊过头，再弹回来晃一晃：从落地起第几步、有多大。以后要更 Q 弹就改这里。
const SPLAT := [[0, 0.55], [5, 1.06], [10, 0.97], [15, 1.01], [20, 1.0]]
## 铺平以后多厚，单位米；落地那几步堆得多高，是它的几倍；弹回来时边上拉出丝，到第几步断。
const THICK := 0.075
const HEAPED := [[0, 1.9], [5, 0.70], [10, 1.25], [16, 0.94], [22, 1.0]]
const THREADS := [[3, 0.0], [9, 1.0], [14, 0.75], [28, 0.0]]
## 面片比糯米宽出多少：糯米有厚度，斜着看，远处那条边会高出地面一截。
const MARGIN := 0.25

## 编号 → {goo, range, sheet, lump, left}。left 是规则里没了以后还剩多久。
var _shown := {}
var _spare: Array[Array] = []


func present(goos: Array, delta: float) -> void:
	var live := {}
	for goo: RefCounted in goos:
		live[goo.id] = true
		if not _shown.has(goo.id):
			_shown[goo.id] = {"goo": goo, "parts": _take(), "left": FADE, "wide": 0.0}
		_draw(_shown[goo.id], 1.0)
	for id: int in _shown.keys():
		if live.has(id):
			continue
		var gone: Dictionary = _shown[id]
		gone.left -= delta
		if gone.left > 0.0 and gone.goo.melting < gone.goo.def.melt_ticks:
			_draw(gone, gone.left / FADE)
			continue
		for node: Node3D in gone.parts:
			node.hide()
		_spare.append(gone.parts)
		_shown.erase(id)


func rest() -> void:
	for id: int in _shown.keys():
		for node: Node3D in _shown[id].parts:
			node.hide()
		_spare.append(_shown[id].parts)
	_shown.clear()


## 预热用：三样东西各亮一次。
func show_off(at: Vector3) -> void:
	var parts := _take()
	for node: Node3D in parts:
		node.show()
		node.global_position = at + Vector3.UP * 0.04
	_shown[-1] = {"goo": null, "parts": parts, "left": 0.0}


func _take() -> Array:
	if not _spare.is_empty():
		return _spare.pop_back()
	var range := Ground.plane(SPAN)
	var sheet := Ground.plane(SHEET)
	# 颜色照抄青团的皮，那边调了这里自动跟着变。没有画面时拿不到，就用各自文件里写的。
	for key: StringName in [&"shade", &"body", &"bright", &"gleam"]:
		var color: Variant = RenderingServer.shader_get_parameter_default(JADE.get_rid(), key)
		if color != null:
			sheet.material_override.set_shader_parameter(key, color)
	range.material_override.set_shader_parameter("tint", TINT)
	# 比红圈先画，地上的红圈再盖上来。
	sheet.material_override.render_priority = 0
	var lump := Models.part(Models.ball(0.36), Dough.skin(0.8))
	lump.hide()
	for node: Node3D in [range, sheet, lump]:
		add_child(node)
	return [range, sheet, lump]


func _draw(entry: Dictionary, presence: float) -> void:
	var goo: RefCounted = entry.goo
	var flying: bool = not goo.landed()
	var range: MeshInstance3D = entry.parts[0]
	var sheet: MeshInstance3D = entry.parts[1]
	var lump: MeshInstance3D = entry.parts[2]
	range.visible = flying
	lump.visible = flying
	sheet.visible = not flying
	if not flying:
		var since: int = goo.age - goo.def.flight_ticks
		# 化掉时跟着判定往里收，边上重新拉出丝；规则里突然没了的，也是很快缩掉，不淡出。
		var melted: float = float(maxi(goo.melting, 0)) / goo.def.melt_ticks
		var wide: float = goo.reach() * Flow.along(SPLAT, since) * presence
		_lay(sheet, goo, wide, MARGIN)
		var paint: ShaderMaterial = sheet.material_override
		paint.set_shader_parameter("half_width", wide)
		paint.set_shader_parameter("tall", THICK * Flow.along(HEAPED, since) * (1.0 - 0.35 * melted) * lerpf(0.3, 1.0, presence))
		paint.set_shader_parameter("pull", maxf(Flow.along(THREADS, since), smoothstep(0.0, 0.35, melted)) * minf(1.0, wide / 0.5))
		return
	var t := clampf(float(goo.age) / goo.def.flight_ticks, 0.0, 1.0)
	_lay(range, goo, goo.radius)
	range.material_override.set_shader_parameter("half_widths", Vector2.ONE * goo.radius)
	range.material_override.set_shader_parameter("progress", t)
	range.material_override.set_shader_parameter("presence", presence * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.0, 1.0, float(maxi(goo.melting, 0)) / goo.def.melt_ticks)))
	var middle: Vector3 = (goo.from + goo.to) * 0.5
	# 往上飞时拉长，快落地时压扁，体积看着不变。
	var tall := 1.0 + 0.35 * cos(t * PI)
	lump.transform = Transform3D(Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall)) * presence),
		goo.start.lerp(middle, t) + Vector3.UP * (0.5 * (1.0 - t) + 4.0 * LIFT * t * (1.0 - t) + 0.1))


func _lay(node: MeshInstance3D, goo: RefCounted, wide: float, margin := 0.05) -> void:
	var center: Vector3 = (goo.from + goo.to) * 0.5
	var half: Vector3 = (goo.to - goo.from).abs() * 0.5 + Vector3.ONE * (wide + margin)
	node.transform = Transform3D(Basis.from_scale(Vector3(half.x * 2.0, 1, half.z * 2.0)), center + Vector3.UP * 0.026)
	var paint: ShaderMaterial = node.material_override
	paint.set_shader_parameter("half_size", Vector2(half.x, half.z))
	paint.set_shader_parameter("from", Vector2(goo.from.x - center.x, goo.from.z - center.z))
	paint.set_shader_parameter("to", Vector2(goo.to.x - center.x, goo.to.z - center.z))
