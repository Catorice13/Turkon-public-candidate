extends "place.gd"
## 首领房的店：在对练房那间的基础上换成整间店面，管鱼缸、卷帘、灯和展示柜。
## 灯的亮度每步从“现在是什么时候”算出来，不靠记账：没开战时店里半暗，只有鱼缸和灯带亮着；
## 开场从门口一组组亮到最里面；平时全亮；最后一只狂暴时别的灯压下去，四盏射灯追着它；打赢后全亮。
## 芒果的安可也会压暗全店的灯（whitebox_room/view/sushi_fx.gd 的 _house），它压着的时候这里不动灯，等它还回来。

const BossShop = preload("boss_shop.gd")
const Tank = preload("tank.gd")
const BossArena = preload("../boss_arena.gd")
const BossStage = preload("../stage.gd")
const Fx = preload("../../whitebox_room/view/sushi_fx.gd")
const BEAM = preload("../../enemies/sushi_four/fx/beam.gdshader")
## 没开战时灯、天光、环境光各剩几成；狂暴时各剩几成；打赢后灯再亮多少。
const DUSK := Vector3(0.16, 0.45, 0.62)
const RAGE := Vector3(0.42, 0.66, 0.82)
const WON := 1.18
## 开场每组灯隔几步亮，头一组第几步亮。
const FIRST_ON := 10
const EACH_ON := 10
## 卷帘落下、升起各要几秒。
const FALL := 0.62
const LIFT := 1.1
## 四盏射灯挂在哪里，离地多高。
const HEADS := [Vector3(-10.5, 6.4, -23.5), Vector3(10.5, 6.4, -23.5), Vector3(10.5, 6.4, -7.5), Vector3(-10.5, 6.4, -7.5)]
const HOT := Color("ffb067")

var arena: BossArena
var tank := Tank.new()
var fx: Fx
## 开场时带子怎么走由演出给：走过多少米。空着就照平时。
var staged := NAN
## 开场时四只坐在带子的哪几处，那里的碟子先收掉。
var guests: Array[float] = []
## 狂暴的那只，没有就是空的。
var last: Node3D
## 每组灯现在几成亮。
var levels: Array[float] = []
var shutter_down := 0.0
## 带子现在跑多快（1 是照规则），狂暴时停到 0。
var pace := 1.0

var _sun: DirectionalLight3D
var _sun_full := 0.0
var _air: Environment
var _air_full := 0.0
var _rage := 0.0
var _victory := 0.0
var _gone := 0.0
var _rolled := 0.0
var _spots: Array[SpotLight3D] = []
var _beams: Array[MeshInstance3D] = []
var _aim := Vector3.ZERO
var _beaten := {}


func _init() -> void:
	shop.free()
	shop = BossShop.new()


func setup(target: Session, stage: Stage) -> void:
	super(target, stage)
	arena = room as BossArena
	add_child(tank)
	tank.position = BossStage.TANK
	tank.build(shop.paint, shop.see)
	_sun = shop.find_child("Skylight", true, false)
	_sun_full = _sun.light_energy
	_air = (shop.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	_air_full = _air.ambient_light_energy
	for i in BossShop.GROUPS:
		levels.append(DUSK.x)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.10
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 32
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var paint := ShaderMaterial.new()
	paint.shader = BEAM
	paint.render_priority = 3
	paint.set_shader_parameter("tint", HOT)
	for i in HEADS.size():
		var beam := MeshInstance3D.new()
		beam.name = "Track%d" % i
		beam.mesh = cone
		beam.material_override = paint
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.hide()
		add_child(beam)
		_beams.append(beam)
		if i % 2 == 0:
			var spot := SpotLight3D.new()
			spot.light_color = HOT
			spot.spot_range = 26.0
			spot.spot_angle = 9.0
			spot.spot_attenuation = 0.35
			spot.light_energy = 0.0
			spot.hide()
			add_child(spot)
			_spots.append(spot)
	_light(0.0)


func _exit_tree() -> void:
	# 环境是整个商场共用的一份，走的时候一定要还回去。
	if _air != null:
		_air.ambient_light_energy = _air_full


## 规则走过的米数换成画面上的：狂暴时带子慢慢停下，别的时候一步不差。碟子只认自己跟着走，错开多少米都不要紧。
func roll(rolled: float) -> void:
	var step := rolled - _rolled
	_rolled = rolled
	# 换一场时规则的数会跳回去，画面接着原来的走。
	if absf(step) < 1.0:
		_gone += step * pace
	if session.battle.encounter == null:
		busy.assign(guests)
	table.roll(_gone, busy)


func present(delta: float) -> void:
	last = null
	var party: RefCounted = session.battle.encounter
	if party != null:
		for one: Node3D in party.stage:
			if one.enraged and one.alive():
				last = one
	pace = move_toward(pace, 0.0 if last != null else 1.0, delta / 1.2)
	if party == null and is_finite(staged):
		# 开场：带子照演出走。先写好，父类就当它是平时那样走过的。
		_idle = staged - delta * 1.2
	super(delta)
	shutter_down = move_toward(shutter_down, 1.0 if room.locked() else 0.0, delta / (FALL if room.locked() else LIFT))
	# 落下时越落越快，磕一下；升起时先慢后快再慢。
	var here: BossShop = shop
	here.shut(pow(shutter_down, 1.7) if room.locked() else smoothstep(0.0, 1.0, shutter_down))
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		here.follow(camera, camera.get("height") if camera.get("height") != null else camera.size)
	tank.present(delta)
	_light(delta)
	_cases(party, delta)


# --- 灯 -----------------------------------------------------------------

## 开场第几步时这一组亮了几成：啪地一闪，暗一下，再稳住。
static func flick(age: float) -> float:
	if age < 0.0:
		return 0.0
	return 1.0 + 0.45 * exp(-age * 0.30) - (0.55 if age >= 3.0 and age < 6.0 else 0.0)


func _light(delta: float) -> void:
	_rage = move_toward(_rage, 1.0 if last != null else 0.0, delta / 0.7)
	_victory = move_toward(_victory, 1.0 if arena.phase == arena.Phase.CLEARED else 0.0, delta / 0.9)
	var open := 0.0
	var each := EACH_ON if arena.play != arena.Play.BRIEF else 4
	if arena.phase != arena.Phase.IDLE:
		open = smoothstep(float(FIRST_ON), float(FIRST_ON + each * BossShop.GROUPS), float(arena.clock)) if arena.clock >= 0 else 1.0
	for i in BossShop.GROUPS:
		var on := 0.0
		if arena.phase != arena.Phase.IDLE:
			on = flick(float(arena.clock - FIRST_ON - each * i)) if arena.clock >= 0 else 1.0
		levels[i] = lerpf(DUSK.x, 1.0, on) * lerpf(1.0, RAGE.x, _rage) * lerpf(1.0, WON, _victory)
	_track(delta)
	if fx != null and fx._dim > 0.0:
		return
	var here: BossShop = shop
	for i in BossShop.GROUPS:
		for pair: Array in here.lamps[i]:
			# 灯管自己可以闪得更亮，照在台沿上的只到这么亮，不然会烧出一团白。
			pair[0].light_energy = pair[1] * minf(levels[i], 1.06)
		here.glows[i].set_shader_parameter("glow_power", maxf(levels[i], 0.10))
		if here.glows[i].next_pass != null:
			here.glows[i].next_pass.set_shader_parameter("glow_power", maxf(levels[i], 0.10))
	_sun.light_energy = _sun_full * lerpf(DUSK.y, 1.0, open) * lerpf(1.0, RAGE.y, _rage)
	_air.ambient_light_energy = _air_full * lerpf(DUSK.z, 1.0, open) * lerpf(1.0, RAGE.z, _rage)


## 狂暴：四盏射灯一起转过来，追着它走，慢半拍。
func _track(delta: float) -> void:
	var on := _rage > 0.001
	if last != null:
		var goal := last.global_position + Vector3.UP * 0.6
		_aim = goal if not _beams[0].visible else _aim.lerp(goal, 1.0 - exp(-delta * 5.0))
	for i in _beams.size():
		var beam := _beams[i]
		beam.visible = on
		if not on:
			continue
		# 从场地正中扫过来，一圈一圈收到它身上。
		var from: Vector3 = HEADS[i]
		var sweep := 1.0 - smoothstep(0.0, 1.0, _rage)
		var to := _aim + Vector3(cos(i * 1.7 + _rage * 3.0), 0, sin(i * 1.7 + _rage * 3.0)) * 7.0 * sweep
		var along := to - from
		var up := -along.normalized()
		var side := up.cross(Vector3.FORWARD).normalized()
		beam.global_transform = Transform3D(Basis(side * 1.5, up * along.length(), side.cross(up) * 1.5), (from + to) * 0.5)
		if i % 2 == 0:
			var spot := _spots[i / 2]
			spot.visible = true
			spot.global_position = from
			spot.global_basis = Basis.looking_at(along.normalized(), Vector3.FORWARD)
			spot.light_energy = 7.0 * _rage
	if not on:
		for spot in _spots:
			spot.hide()
		return
	(_beams[0].material_override as ShaderMaterial).set_shader_parameter("strength", 0.85 * _rage)


# --- 展示柜 -------------------------------------------------------------

func _cases(party: RefCounted, delta: float) -> void:
	var here: BossShop = shop
	# 最后一只倒下的同一步规则就收场了，所以还要听倒下的那一声。
	var fallen: Array = party.beaten.duplicate() if party != null else []
	for e: Dictionary in session.battle.events:
		if e.kind == &"sushi_down":
			fallen.append(e.foe.def.id)
	for kind: StringName in here.niches:
		var t: float = _beaten.get(kind, 0.0)
		# 亮起来就一直亮到换场，打赢到开门之间规则已经不记得谁倒下了。
		var done: bool = t > 0.0 or kind in fallen
		t = minf(t + delta, 2.0) if done else 0.0
		_beaten[kind] = t
		var row: Array = here.niches[kind]
		# 先留一格昏昏的底光，看得出是空的；亮起来时闪一下。
		var glow := 0.10
		if t > 0.0:
			glow = 1.15 + 1.6 * exp(-t * 5.0)
		row[0].set_shader_parameter("glow_power", glow)
		row[0].next_pass.set_shader_parameter("glow_power", glow)
		row[1].light_energy = 0.0 if t <= 0.0 else 0.9 + 1.4 * exp(-t * 4.0)
		var dish: MeshInstance3D = row[2]
		dish.visible = t > 0.0
		if dish.visible:
			# 碟子从上面落下来，转着晃几下停住。
			var fall := clampf(t / 0.22, 0.0, 1.0)
			var rock := exp(-maxf(t - 0.22, 0.0) * 5.0) * 0.16 * sin(t * 34.0)
			dish.position.y = BossShop.NICHE_LOW + 0.132 + 0.55 * (1.0 - fall * fall)
			dish.basis = Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.RIGHT, rock) * Basis.from_scale(Vector3.ONE * 1.12)


## 换一场或重打：灯和展示柜立刻回到该有的样子。
func rest() -> void:
	_rage = 0.0
	_victory = 0.0
	_beaten.clear()
	staged = NAN
	guests.clear()
	pace = 1.0
