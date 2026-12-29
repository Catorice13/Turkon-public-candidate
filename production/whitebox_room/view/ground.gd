extends RefCounted
## 贴地提示共用的两样东西：一块平面，和一圈“到墙有多远”。

const Models = preload("models.gd")
## 往多少个方向量墙，与 wave.gdshader、sweep.gdshader 里 open 的容量一致。
const RAYS := 96


static func plane(shader: Shader) -> MeshInstance3D:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.render_priority = 2
	var node := Models.part(sheet, paint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	return node


## 从正 X 方向起，每隔一份角度量一次到墙有多远。
static func open_ways(battle: Node, at: Vector3, reach: float) -> PackedFloat32Array:
	var open := PackedFloat32Array()
	for i in RAYS:
		var turn := TAU * i / RAYS
		open.append(battle.reach_to_wall(at, Vector3(cos(turn), 0, sin(turn)), reach))
	return open


static func all_open() -> PackedFloat32Array:
	var open := PackedFloat32Array()
	open.resize(RAYS)
	open.fill(1000.0)
	return open
