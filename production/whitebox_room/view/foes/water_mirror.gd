extends Node3D
## 水镜花生的画面，单独放在这里。对练房没有水镜，所以在脚下画一小片水面和倒着的花生；
## 脚下本来就是镜面水的房间（见 ../pond.gd）只画红圈和爆开那一下，升上来的花生由那里的真倒影画。
## 跟着谁、停在哪、什么时候爆，全部读规则里的 MirrorSeed。

const Models = preload("../models.gd")
const Ground = preload("../ground.gd")
const Flow = preload("pose_flow.gd")
const Pond = preload("../pond.gd")
const Peanut = preload("peanut.gd")
const SPOT = preload("water_spot.gdshader")
const SPOUT = preload("spout.gdshader")
const RIPPLE = preload("../ripple.gdshader")

const DT := 1.0 / 60.0
## 面片半边长。红圈从 1.75 倍处开始合拢，要装得下。
const HALF := 1.8
const FADE := 8
## 爆开时花生从水里蹿出来再落回去：第几步、中心多高。
const LEAP := [[0, -0.7], [9, 1.25], [15, 1.15], [28, -0.8]]
const LEAP_TICKS := 28
## 水柱跟着花生起来，比它先落：第几步、多高。
const COLUMN := [[0, 0.0], [7, 1.05], [12, 0.92], [24, 0.0]]
## 爆开以后那圈涟漪荡到伤人范围的几倍。
const RIPPLED := 1.7

## 编号 → {seed, pool, nut, spout, ripple, left, burst}。burst 是爆开以后过了几步，没爆是 -1。
var _shown := {}
var _spare: Array[Array] = []
var _beat := 0.0


func _init() -> void:
	top_level = true


func present(seeds: Array) -> void:
	_beat += DT
	var live := {}
	for seed: RefCounted in seeds:
		live[seed.id] = true
		if not _shown.has(seed.id):
			var parts := _take()
			_shown[seed.id] = {"seed": seed, "pool": parts[0], "nut": parts[1], "spout": parts[2], "ripple": parts[3], "left": 0, "burst": -1}
		var entry: Dictionary = _shown[seed.id]
		entry.left = mini(entry.left + 2, FADE)
		_draw(entry)
	for id: int in _shown.keys():
		if live.has(id):
			continue
		var gone: Dictionary = _shown[id]
		if gone.seed.over() and gone.burst < LEAP_TICKS:
			gone.burst += 1
			_leap(gone)
		elif not gone.seed.over():
			# 屏障碎了，还没爆的直接散掉。
			gone.left -= 1
			_draw(gone)
		if gone.left <= 0 or gone.burst >= LEAP_TICKS:
			_put_away(id)


func show_off() -> void:
	var parts := _take()
	for node: Node3D in parts:
		node.show()
	_spare.append(parts)


func _take() -> Array:
	if not _spare.is_empty():
		return _spare.pop_back()
	var pool := Ground.plane(SPOT)
	pool.material_override.set_shader_parameter("patch", 0.0 if Pond.here() else 1.0)
	var nut := Models.part(Peanut.mesh(), Peanut.skin())
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 28
	tube.rings = 12
	tube.cap_top = false
	tube.cap_bottom = false
	var paint := ShaderMaterial.new()
	paint.shader = SPOUT
	Pond.dress(paint, &"spout")
	var spout := Models.part(tube, paint)
	spout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ripple := Ground.plane(RIPPLE)
	ripple.material_override.set_shader_parameter("open", Ground.all_open())
	for node: MeshInstance3D in [pool, nut, spout, ripple]:
		node.hide()
		add_child(node)
	return [pool, nut, spout, ripple]


func _put_away(id: int) -> void:
	var entry: Dictionary = _shown[id]
	var parts := [entry.pool, entry.nut, entry.spout, entry.ripple]
	for node: Node3D in parts:
		node.hide()
	_spare.append(parts)
	_shown.erase(id)


func _draw(entry: Dictionary) -> void:
	var seed: RefCounted = entry.seed
	entry.pool.show()
	entry.nut.hide()
	entry.pool.global_transform = Transform3D(Basis.from_scale(Vector3(HALF * 2.0, 1, HALF * 2.0)), seed.at + Vector3.UP * 0.032)
	_paint(entry.pool, {"radius": seed.def.radius, "half_size": HALF, "ripe": seed.ripe(), "nut": 1.0, "ring": 1.0, "beat": _beat,
		"progress": clampf(float(seed.age - seed.def.follow_ticks) / seed.def.hold_ticks, 0.0, 1.0), "strength": float(entry.left) / FADE})


## 爆开：倒影没了，真的花生顶破水面蹿出来，带起一根水柱，一圈涟漪荡开，然后都落回去。水珠由 effects_view.gd 抛。
func _leap(entry: Dictionary) -> void:
	var at: Vector3 = entry.seed.at
	var t := float(entry.burst) / LEAP_TICKS
	entry.nut.show()
	entry.nut.global_transform = Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, PI * 0.5 + entry.burst * 0.05), at + Vector3.UP * Flow.along(LEAP, entry.burst))
	_paint(entry.pool, {"nut": 0.0, "ring": 0.0, "ripe": 0.0, "beat": _beat * 2.0, "radius": entry.seed.def.radius * lerpf(1.0, 1.5, t), "strength": 1.0 - t * t})
	var tall := Flow.along(COLUMN, entry.burst)
	entry.spout.visible = tall > 0.02
	entry.spout.global_position = at
	_paint(entry.spout, {"tall": tall, "wide": entry.seed.def.radius * lerpf(0.42, 0.62, t), "broken": smoothstep(0.35, 0.95, t), "clock": entry.burst * DT})
	var far: float = entry.seed.def.radius * lerpf(0.35, RIPPLED, 1.0 - pow(1.0 - t, 2.0))
	entry.ripple.visible = not Pond.here()
	entry.ripple.global_transform = Transform3D(Basis.from_scale(Vector3(far * 2.0 + 0.2, 1, far * 2.0 + 0.2)), at + Vector3.UP * 0.034)
	_paint(entry.ripple, {"radius": far, "half_size": far + 0.1, "strength": 1.6 * (1.0 - t)})


static func _paint(pool: MeshInstance3D, values: Dictionary) -> void:
	for key: String in values:
		pool.material_override.set_shader_parameter(key, values[key])
