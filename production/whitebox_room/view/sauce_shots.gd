extends RefCounted
## 各种酱打出来的飞行物长什么样。模型都以 -Z 朝前，原点在规则里的位置，离地 0.72 米。

const Models = preload("models.gd")
const ShotDef = preload("res://combat/data/shot_def.gd")
const TOMATO = preload("res://combat/content/sauces/tomato.tres")
const SESAME = preload("res://combat/content/sauces/sesame.tres")
const COLA = preload("res://combat/content/sauces/cola.tres")
const SHACHA = preload("res://combat/content/sauces/shacha.tres")
const BODY = preload("sauce_body.gdshader")
const BRUSH = preload("brush.gdshader")
const FLOOR := -0.72
const KERNEL := Color("5b2a6e")


## 笔画和地上的酱渍把颜色写在顶点上，引擎不会替顶点颜色做换算，直接写会发白，先在这里换好。
## 酱的本色按受光的样子调，笔画不受光，所以再提亮一些。
static func ink(color: Color) -> Color:
	var deep := color.srgb_to_linear()
	return Color(minf(deep.r * 1.5, 1.0), minf(deep.g * 1.5, 1.0), minf(deep.b * 1.5, 1.0)).lerp(color, 0.15)


## 不认识的外观返回空，由调用方用别的办法画。
static func make(def: ShotDef) -> Node3D:
	match def.look:
		&"tomato_blade":
			return _blade(def.span)
		&"tomato_pop":
			return _pop(def.radius)
		&"sesame_wave":
			return _wave(def.span)
		&"sesame_arrow":
			return _arrow(def.radius)
		&"cola_drop":
			return drop(def.radius, COLA, 0.55)
		&"shacha_drop":
			return drop(def.radius, SHACHA, 0.0)
		&"shacha_grain":
			return _grain(def.radius)
	return null


static func body(sauce: Resource, grains := 34.0) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = BODY
	paint.set_shader_parameter("tint", sauce.color)
	paint.set_shader_parameter("speck", sauce.speck)
	paint.set_shader_parameter("grains", grains)
	return paint


static func _egg(radius: float, long: float, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := Models.part(Models.ball(radius), material, at)
	node.scale = Vector3(1, 1, long)
	return node


## 一滴往前飞的酱，foam 大于 0 时尾巴上带泡沫。
static func drop(radius: float, sauce: Resource, foam: float) -> Node3D:
	var root := Node3D.new()
	var paint := body(sauce, 30.0)
	root.add_child(_egg(radius, 1.35, paint))
	root.add_child(_egg(radius * 0.55, 1.6, paint, Vector3(0, 0, radius * 1.7)))
	if foam > 0.0:
		var froth := Models.paint(sauce.speck, 0.7, 0.15)
		for i in 3:
			var turn := TAU * i / 3.0
			root.add_child(Models.part(Models.ball(radius * foam * 0.62), froth, Vector3(cos(turn) * radius * 0.5, sin(turn) * radius * 0.5 + radius * 0.3, radius * 0.75)))
	return root


## 爆开的玉米粒，沾满番茄酱，露出一点白。
static func _pop(radius: float) -> Node3D:
	var root := Node3D.new()
	var paint := body(TOMATO, 24.0)
	root.add_child(Models.part(Models.ball(radius * 0.8), paint))
	for i in 4:
		var turn := TAU * i / 4.0
		root.add_child(Models.part(Models.ball(radius * 0.5), paint if i % 2 == 0 else Models.paint(Color("fbf3dc"), 0.7), Vector3(cos(turn), 0.35, sin(turn)) * radius * 0.65))
	return root


static func _grain(radius: float) -> Node3D:
	var root := Node3D.new()
	root.add_child(_egg(radius * 0.85, 1.45, Models.paint(KERNEL, 0.28, 0.2)))
	root.add_child(_egg(radius * 0.92, 1.0, body(SHACHA, 22.0), Vector3(0, radius * 0.10, -radius * 0.55)))
	return root


## 一串玉米粒裹着麻酱，前面是锐角的箭头。
static func _arrow(radius: float) -> Node3D:
	var root := Node3D.new()
	var paint := body(SESAME, 40.0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0, -0.62)
	var rear := Vector3(0, 0, 0.02)
	var ring: Array[Vector3] = [Vector3(-radius * 1.35, 0, 0.16), Vector3(0, radius * 0.55, 0), Vector3(radius * 1.35, 0, 0.16), Vector3(0, -radius * 0.55, 0)]
	for i in 4:
		for corner: Vector3 in [tip, ring[(i + 1) % 4], ring[i], rear, ring[i], ring[(i + 1) % 4]]:
			tool.set_smooth_group(-1)
			tool.add_vertex(corner)
	tool.generate_normals()
	root.add_child(Models.part(tool.commit(), paint))
	var kernel := Models.paint(KERNEL, 0.3, 0.2)
	for i in 6:
		root.add_child(_egg(radius * (0.42 - 0.03 * i), 1.5, paint if i % 2 == 0 else kernel, Vector3(0, 0, 0.16 + 0.155 * i)))
	return root


## 番茄剑气：一弯有厚度的月牙，后面拖着一笔干掉的酱。
static func _blade(span: float) -> Node3D:
	var root := Node3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tail := SurfaceTool.new()
	tail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 18
	var bend := 1.2
	var big := span * 0.5 / sin(bend)
	var rows := []
	for i in steps + 1:
		var t := float(i) / steps * 2.0 - 1.0
		var front := Vector3(sin(t * bend) * big, 0, (cos(bend) - cos(t * bend)) * big)
		var thick := 0.30 * span * pow(maxf(1.0 - t * t, 0.0), 0.8)
		var lift := 0.09 * sqrt(maxf(1.0 - t * t, 0.0))
		rows.append([front, front + Vector3(0, lift, thick * 0.45), front + Vector3(0, 0, thick), front + Vector3(0, -lift, thick * 0.45), t])
	for i in steps:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for k in 4:
			var n := (k + 1) % 4
			for corner: Vector3 in [a[k], b[k], b[n], a[k], b[n], a[n]]:
				tool.add_vertex(corner)
		var long_a := 0.75 * (1.0 - absf(a[4]) * 0.6)
		var long_b := 0.75 * (1.0 - absf(b[4]) * 0.6)
		var quad := [[a[2], 1.0, a[4], 0.10], [b[2], 1.0, b[4], 0.10], [b[2] + Vector3(0, 0, long_b), 0.0, b[4], 0.75],
			[a[2], 1.0, a[4], 0.10], [b[2] + Vector3(0, 0, long_b), 0.0, b[4], 0.75], [a[2] + Vector3(0, 0, long_a), 0.0, a[4], 0.75]]
		for corner: Array in quad:
			tail.set_color(ink(TOMATO.color))
			# 笔毛顺着飞行方向，所以沿长度的那一维放在 x。
			tail.set_uv(Vector2(corner[1] * 0.9, 0.45 + corner[2] * 0.4))
			tail.set_uv2(Vector2(1.0, corner[3]))
			tail.add_vertex(corner[0])
	tool.index()
	tool.generate_normals()
	root.add_child(Models.part(tool.commit(), body(TOMATO, 16.0)))
	var brush := ShaderMaterial.new()
	brush.shader = BRUSH
	var streak := Models.part(tail.commit(), brush)
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(streak)
	return root


## 贴着地推过去的一道麻酱浪，顶上往前卷。
static func _wave(span: float) -> Node3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := 0.30 + 0.12 * span
	# 从后脚到前脚的一圈，x 是前后（负为前），y 是高。
	var shape: Array[Vector2] = [Vector2(0.85, 0.0), Vector2(0.45, 0.34), Vector2(0.14, 0.82), Vector2(-0.14, 1.0), Vector2(-0.40, 0.90), Vector2(-0.46, 0.70), Vector2(-0.24, 0.62), Vector2(-0.12, 0.30), Vector2(-0.22, 0.0)]
	var steps := 20
	var rows := []
	for i in steps + 1:
		var t := float(i) / steps * 2.0 - 1.0
		var size := pow(maxf(1.0 - t * t, 0.0), 0.45) * (1.0 + 0.10 * sin(t * 9.0)) * tall
		var row := []
		for p in shape:
			row.append(Vector3(t * span * 0.5, FLOOR + 0.02 + p.y * size, p.x * maxf(size, 0.05) + 0.22 * span * t * t))
		rows.append(row)
	for i in steps:
		for k in shape.size() - 1:
			for corner: Vector3 in [rows[i][k], rows[i + 1][k + 1], rows[i + 1][k], rows[i][k], rows[i][k + 1], rows[i + 1][k + 1]]:
				tool.add_vertex(corner)
	tool.index()
	tool.generate_normals()
	return Models.part(tool.commit(), body(SESAME, 13.0))
