extends "hop_marks.gd"
## 青团碗画在地上的提示。打水漂沿用落点圈和细环；撒芝麻画一把扇形，空着的那一格就是能站的地方。
## 哪一格空着、朝哪边、多远、什么时候撒，全部读规则。

const FAN = preload("fan.gdshader")

var fan: MeshInstance3D
var _wave := -1


func build() -> Array[MeshInstance3D]:
	var out := super()
	fan = Ground.plane(FAN)
	fan.material_override.set_shader_parameter("open", Ground.all_open())
	_dial[fan] = &"strength"
	out.append(fan)
	return out


func show_off() -> void:
	for node: MeshInstance3D in [spot, halo, fan]:
		node.show()
		node.transform = Transform3D(Basis.from_scale(Vector3(2, 1, 2)), Vector3.UP * 0.04)


func present(foe: Foe, hops: Array) -> void:
	_hop(foe, hops)
	_pour(foe)
	_here = foe.global_position


func _pour(foe: Foe) -> void:
	var wave: int = foe.pouring()
	_fade(fan, wave >= 0)
	if wave < 0:
		_wave = -1
		fan.position += _here - foe.global_position
		return
	var strike: Resource = foe.run.def.strikes[wave]
	var spread: Resource = strike.fan
	var radius: float = strike.reach + strike.shot.speed * strike.shot.life_ticks * DT
	var paint: ShaderMaterial = fan.material_override
	if _wave != wave:
		_wave = wave
		paint.set_shader_parameter("open", Ground.open_ways(foe.battle, foe.global_position, radius))
		paint.set_shader_parameter("radius", radius)
		paint.set_shader_parameter("half_size", radius)
		paint.set_shader_parameter("start", strike.reach)
		paint.set_shader_parameter("cell", deg_to_rad(spread.cell_deg))
		paint.set_shader_parameter("cells", float(spread.cells))
		paint.set_shader_parameter("gap", float(foe.gap_of(wave)))
		paint.set_shader_parameter("heading", atan2(foe.facing.z, foe.facing.x))
	paint.set_shader_parameter("progress", 1.0 - float(strike.open_tick - foe.run.clock) / spread.warn_ticks)
	fan.transform = Transform3D(Basis.from_scale(Vector3(radius * 2.0, 1, radius * 2.0)), Vector3.UP * 0.03)
