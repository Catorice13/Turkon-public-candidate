extends RefCounted
## 跳跃落点的地面提示：落点圈，和带波那一跳外面的细环。青团和青团碗各自的提示都接在它后面写。
## 位置、粗细和时刻全部读规则，这里只管浮现、淡出和跟随时的一点拖尾。

const Foe = preload("res://combat/foe.gd")
const Ground = preload("../ground.gd")
const WARNING = preload("../warning.gdshader")
const WAVE = preload("../wave.gdshader")

const DT := 1.0 / 60.0
const FADE := 1.0 / 7.0
## 跟人时的拖尾，约四分之一秒贴准。
const CATCH_UP := 16.0

var spot: MeshInstance3D
var halo: MeshInstance3D

var _glow := {}
## 每样东西用哪个参数淡入淡出。
var _dial := {}
var _halo_power := 0.0
## 现在标的是哪一次、标在哪、比真正的位置落后多少。
var _marked: Array = []
var _goal := Vector3.ZERO
var _lag := Vector3.ZERO
## 上一步身子在哪。淡出的东西留在原地，不跟着身子走。
var _here := Vector3.ZERO


func build() -> Array[MeshInstance3D]:
	spot = Ground.plane(WARNING)
	halo = Ground.plane(WAVE)
	halo.material_override.set_shader_parameter("open", Ground.all_open())
	_dial[spot] = &"presence"
	_dial[halo] = &"strength"
	return [spot, halo]


## 落点圈：压扁时跟着人走，只有红边；离地锁死后从里往外填满，填满就砸。
## 带波的那一跳，外面多一圈往外荡的细环；砸完到放波之间，细环收到出波的位置上亮起来。
func _hop(foe: Foe, hops: Array) -> void:
	var hop: RefCounted
	if foe.state == Foe.State.ATTACK:
		for each: RefCounted in hops:
			if foe.run.clock >= each.squash and foe.run.clock <= maxi(each.land + 2, each.wave - 1):
				hop = each
	_fade(spot, hop != null and foe.run.clock <= hop.land + 2)
	if hop == null and foe.battle.waves.any(func(wave: RefCounted) -> bool: return wave.owner == foe and wave.radius < wave.def.start + 0.2):
		# 真的波已经从这里出去了，由它接着往外走。
		_glow[halo] = 0.0
	_fade(halo, hop != null and hop.wave >= 0, _halo_power)
	if hop == null:
		# 圈留在原地淡掉，不跟着团子走。
		for node: MeshInstance3D in [spot, halo]:
			node.position += _here - foe.global_position
		return
	var at := foe.run.clock
	var middle := _follow(foe.landing, [foe.run.id, hop.land]) - foe.global_position
	spot.transform = Transform3D(Basis.from_scale(Vector3.ONE * hop.reach * 2.0), middle + Vector3.UP * 0.034)
	spot.material_override.set_shader_parameter("progress", clampf(float(at - hop.takeoff + 1) / (hop.land - hop.takeoff), 0.0, 1.0))
	if hop.wave < 0:
		return
	var radius: float
	if at < hop.land:
		var beat := fposmod(at - hop.squash, 40.0) / 40.0
		radius = hop.reach + 0.12 + 0.7 * beat
		_halo_power = 0.75 * sin(beat * PI)
	else:
		var near := clampf(float(at - hop.land) / (hop.wave - hop.land), 0.0, 1.0)
		radius = lerpf(hop.reach + 0.12, hop.wave_def.start, smoothstep(0.0, 1.0, near))
		_halo_power = lerpf(0.25, 1.0, near)
	var thin := 0.1 if at < hop.land else lerpf(0.1, hop.wave_def.band, float(at - hop.land) / (hop.wave - hop.land))
	var paint: ShaderMaterial = halo.material_override
	var half := radius + 0.4
	halo.transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), middle + Vector3.UP * 0.036)
	paint.set_shader_parameter("half_size", half)
	paint.set_shader_parameter("radius", radius)
	paint.set_shader_parameter("band", thin)
	paint.set_shader_parameter("strength", _halo_power * _glow[halo])


## 跟人时稍微拖一点，看着是滑过去的；锁定后很快贴准。
func _follow(goal: Vector3, key: Array) -> Vector3:
	if _marked != key:
		_marked = key
		_lag = Vector3.ZERO
	else:
		_lag = (_lag + _goal - goal) * exp(-CATCH_UP * DT)
	_goal = goal
	return goal + _lag


func _fade(node: MeshInstance3D, on: bool, power := 1.0) -> void:
	_glow[node] = move_toward(_glow.get(node, 0.0), 1.0 if on else 0.0, FADE)
	node.visible = _glow[node] > 0.0
	if _dial.has(node):
		node.material_override.set_shader_parameter(_dial[node], _glow[node] * power)
