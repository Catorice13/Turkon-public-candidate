extends RefCounted
## 撒芝麻的样子，青团碗和跟着它撒的小青团共用：身子怎么往后收再往前泼，地上的扇面怎么画。
## 空着的那一格就是能站的地方；哪一格空着、朝哪边、多远、什么时候撒，全部读规则。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const Flow = preload("pose_flow.gd")
const Ground = preload("../ground.gd")
const FAN = preload("fan.gdshader")

const DT := 1.0 / 60.0
const FADE := 1.0 / 7.0
const PUT_AWAY := 0.2

var fan: MeshInstance3D

var _wave := -1
var _glow := 0.0
## 上一步身子在哪。淡出的扇面留在原地，不跟着身子走。
var _here := Vector3.ZERO


## 每一波：沿往后收，往前一泼，再晃回来。泼到底的那一刻正好撒出去。返回高矮和前后倾两条曲线。
static func curves(def: ActionDef) -> Array:
	var tall := [[0, 1.0]]
	var low := [[0, 0.0]]
	var tilt := [[0, 0.0]]
	for strike in def.strikes:
		var at := strike.open_tick
		tilt += [[at - 22, -0.05], [at - 9, -0.30], [at + 1, 0.50], [at + 11, 0.10], [at + 18, 0.0]]
		tall += [[at - 22, 1.0], [at - 9, 0.86], [at + 1, 1.05], [at + 9, 0.93], [at + 16, 1.02], [at + 22, 1.0]]
		low += [[at - 22, 0.0], [at - 9, 0.55], [at + 1, -0.55], [at + 9, 0.35], [at + 16, -0.10], [at + 22, 0.0]]
	return [tall, tilt, low]


func build() -> MeshInstance3D:
	fan = Ground.plane(FAN)
	fan.material_override.set_shader_parameter("open", Ground.all_open())
	return fan


func show_off() -> void:
	fan.show()
	fan.transform = Transform3D(Basis.from_scale(Vector3(2, 1, 2)), Vector3.UP * 0.04)


func present(foe: Foe) -> void:
	var wave: int = foe.pouring()
	var paint: ShaderMaterial = fan.material_override
	_glow = move_toward(_glow, 1.0 if wave >= 0 else 0.0, FADE if wave >= 0 else PUT_AWAY)
	fan.visible = _glow > 0.0
	paint.set_shader_parameter("strength", _glow)
	if wave < 0:
		_wave = -1
		fan.position += _here - foe.global_position
		_here = foe.global_position
		return
	_here = foe.global_position
	var strike: Resource = foe.run.def.strikes[wave]
	var spread: Resource = strike.fan
	var radius: float = strike.reach + strike.shot.speed * strike.shot.life_ticks * DT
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
