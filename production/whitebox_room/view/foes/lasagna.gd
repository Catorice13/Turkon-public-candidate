extends RefCounted
## 仅对练房。飞饼和留在身上的半根芝士共用同一条表现轨迹。

const Models = preload("../models.gd")
const Shot = preload("res://combat/shot.gd")
const Film = preload("cheese_film.gd")
const FILE := "enemies/mall_four/lasagna/Lasagna.glb"
const SNAP := [5.0, 7.0, 4.0, 8.0]
const WIDTH := [0.024, 0.018, 0.020, 0.026]
var body: Node3D
var parts := {}
var sheets: Array[MeshInstance3D] = []
var films: Array[Film] = []
var feet: Array[Node3D] = []
var lids: Array[Node3D] = []
var mantle: MeshInstance3D
var pool: MeshInstance3D
var mouth: Node3D
var threads := MultiMesh.new()
var roots: Array[Node3D] = []
var pulls: Array[Vector3] = []
var _sat_at := -1
var _count := 0


static func available() -> bool:
	return FileAccess.file_exists((Models.production() + FILE).simplify_path())


static func flight(shot: Shot, layer: int) -> Transform3D:
	var age := float(shot.def.life_ticks - shot.life)
	var spin := age * .126 * smoothstep(0., 13., age)
	var turn := Basis.looking_at(shot.flight.normalized(), Vector3.UP, true)
	var height := lerpf(1.31 + .11 * layer, shot.height(), smoothstep(2., 18., age))
	var roll := .13 * sin(spin * 1.3)
	return Transform3D(turn * Basis(Vector3.UP, spin) * Basis(Vector3.BACK, roll), shot.at + Vector3.UP * height)


static func curl(age: float) -> float:
	return 1. - smoothstep(0., 12., age)


func build() -> Node3D:
	body = Models.read(FILE)
	mantle = body.find_child("Mantle", true, false)
	mouth = body.find_child("Mouth", true, false)
	for spec in [["Base", 0., .014, 0., 0.], ["Lower", -.02, .085, .022, .019],
			["Middle", .029, .204, .059, .057], ["Upper", .077, .328, .11, .108]]:
		var part: Node3D = body.find_child(spec[0], true, false)
		var rest := Transform3D(Basis(Vector3.BACK, spec[4]).scaled_local(Vector3(1.035, .84, 1.07)),
			Vector3(spec[1], spec[2], spec[3]))
		parts[part] = [part.transform, rest]
	for side in ["L", "R"]:
		feet.append(body.find_child("Foot_" + side, true, false))
		lids.append(body.find_child("Lid_" + side, true, false))
		lids.back().hide()
	var paint := Models.paint(Color("ffce65"), .21)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.backlight_enabled = true
	paint.backlight = Color(.24, .12, .03)
	for i in 5:
		sheets.append(body.find_child("Sheet%d" % (i+1), true, false))
		var film := Film.new()
		film.setup(i, paint)
		sheets[i].get_parent().add_child(film)
		film.position.y = i*.11
		films.append(film)
		for j in 4:
			roots.append(body.find_child("Root%d_%d" % [i,j], true, false))
			pulls.append(body.find_child("Pull%d_%d" % [i,j], true, false).position)
	var disk := SphereMesh.new()
	disk.radius = .669
	disk.height = .034
	disk.radial_segments = 32
	disk.rings = 6
	pool = Models.part(disk, mantle.mesh.surface_get_material(0), Vector3.UP * .017)
	pool.name = "CheesePool"
	body.add_child(pool)
	pool.hide()
	var strand: MeshInstance3D = body.find_child("Strand", true, false)
	strand.hide()
	threads.transform_format = MultiMesh.TRANSFORM_3D
	threads.mesh = strand.mesh
	threads.instance_count = 20
	threads.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = threads
	body.add_child(batch)
	return body


func pose(foe, time: float, gait: float) -> void:
	var tick: int = foe.battle.ticks
	if foe.sheets == 0 and _sat_at < 0:
		_sat_at = tick
	var seated := (tick - _sat_at) / 60. if _sat_at >= 0 else -1.
	var release: float = foe.run.clock - foe.run.def.first_open() if foe.run != null else -1000.
	var cast := smoothstep(-34., -10., release) * (1.-smoothstep(-10., 0., release))
	var recoil := sin(PI * clampf(release / 14., 0., 1.))
	var refill := 0.
	if foe.sheets == 0 and foe.refill_at > tick:
		refill = smoothstep(-94., -17., float(tick - foe.refill_at))
	_pose_body(seated, cast, recoil, refill, gait, time)
	var n: int = foe.sheets if foe.sheets > 0 else int(refill > .01)
	var peel := smoothstep(-23., -6., release) if release < 0. else 0.
	var slide := smoothstep(-8., 0., release) if release < 0. else 0.
	_count = 0
	for i in 5:
		var sheet := sheets[i]
		films[i].hide()
		sheet.visible = i < n
		if not sheet.visible:
			continue
		var lift := peel if i == n-1 else 0.
		var flick := slide if i == n-1 else 0.
		var stretch := .066*lift*(1.-flick)
		sheet.position = Vector3(0., .11*i + .204*lift + stretch + .23*flick*smoothstep(.5,1.,seated), .52*flick)
		sheet.set_blend_shape_value(0, lift)
		var growth := refill if foe.sheets == 0 else 1.
		if i == 0:
			sheet.set_blend_shape_value(1, 1.-growth)
		if growth > .92:
			_bridge(i, sheet.global_transform, lift, -1.)
	# 受击、碰墙或反弹后不再牵线。与出手前的形变使用同一张网格。
	if foe.frozen == 0 and foe.refill_at > 0 and tick - (foe.refill_at - foe.REFILL) < 14:
		for shot: Shot in foe.battle.shots:
			if shot.owner == foe and shot.def.look == &"pasta" and not shot.returned:
				var age := float(shot.def.life_ticks - shot.life)
				if age < 14.:
					var flying := flight(shot, foe.sheets)
					flying.origin.y += body.get_parent().global_position.y - foe.global_position.y
					_bridge(foe.sheets, flying, curl(age), age)
	threads.visible_instance_count = _count


func _pose_body(seated: float, cast: float, recoil: float, refill: float, gait: float, time: float) -> void:
	var sag := sin(clampf((seated-.16)/.45, 0., 1.)*PI)
	var settle := smoothstep(.18, .68, seated)
	var delay := 0.
	for part: Node3D in parts:
		var fall := smoothstep(.10+delay, .46+delay, seated)
		part.transform = parts[part][0].interpolate_with(parts[part][1], fall)
		part.rotation.z += gait * delay * .21 * (1.-fall)
		if part.name == &"Upper":
			part.rotation.x += -.14*cast + .13*sag + .09*recoil - .044*refill
			part.position.y += -.052*cast - .043*sag + .025*refill + .017*absf(gait)
		delay += .065
	var blink := maxf(0., 1.-absf(fmod(time, 3.7)-2.1)*10.) * (1.-settle)
	for i in 2:
		var side := -1. if i == 0 else 1.
		var step := side * gait * (1.-settle)
		feet[i].position = Vector3(.26*side, .076, .254).lerp(Vector3(.268*side, .14167, .445), settle)
		feet[i].position += Vector3(0., .038*sag + .048*maxf(step,0.), .092*step)
		feet[i].rotation.x = 1.1*settle
		lids[i].visible = settle + blink > .01
		lids[i].scale.y = maxf(.001, .81*settle + blink)
		lids[i].position.y = .16 - .121*settle - .16*blink
		lids[i].position.z = .015 + .005*settle
	mouth.scale.y = 1. + 1.7*settle + .75*cast
	pool.visible = seated > .26
	pool.scale = Vector3(1.,1.,.83)*maxf(.001, smoothstep(.26,1.14,seated))
	mantle.set_blend_shape_value(0, sin(PI*refill))


func _bridge(i: int, target: Transform3D, lift: float, age: float) -> void:
	films[i].stretch(films[i].global_transform.affine_inverse() * target, lift, age)
	var local := body.global_transform.affine_inverse()
	for j in range(2, 4):
		var k := 4*i+j
		var a := local * roots[k].global_position
		var contact := pulls[k]
		# Peel 的局部移量（Blender -Y 对应 Godot +Z）。
		contact.y += lift * (.115 * pow(.5+contact.z, 2.) + .043*contact.x)
		var b := local * (target * contact)
		var length := a.distance_to(b)
		if length < .026 or length > 2.:
			continue
		var retract := smoothstep(SNAP[j], SNAP[j]+5., age)
		if retract >= 1.:
			continue
		var sag := minf(.067, length*.17) * (1.-smoothstep(.51,1.15,length))
		var waist := a.lerp(b, .47+.07*sin(float(k))) - Vector3.UP*sag
		var radius: float = WIDTH[j] * clampf(sqrt(.28/length), .56, 1.22)
		radius *= lerpf(.55, 1., smoothstep(.04,.19,length))
		var bounce := Vector3.UP * .063 * sin(retract * PI)
		_half(a, waist.lerp(a, retract) + bounce, radius)
		_half(b, waist.lerp(b, retract) - bounce, radius)


func _half(start: Vector3, tip: Vector3, radius: float) -> void:
	var y := start.direction_to(tip)
	var x := y.cross(Vector3.BACK if absf(y.z) < .95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var basis := Basis(x * (radius/.012), (tip-start)/.06, z * (radius/.012))
	threads.set_instance_transform(_count, Transform3D(basis, start))
	_count += 1
