extends "../../whitebox_room/view/room_view.gd"
## 对练房里的回转寿司店：地面、灯光、台桌和远侧的吧台都来自 shop.gd，铺在规则给的圆角场地上。
## 门就是那段活板：开战升起来，清场沉下去，所以不另立门柱、不挂雾。
## 只给白盒房的 foe=sushi 用。整间首领房以后另做。

const Shop = preload("shop.gd")
const Belt = preload("belt.gd")
const Arena = preload("../arena.gd")
const SeeThrough = preload("../../mall_room/see_through/see_through.gd")
## 活板升起、沉下各要几秒。
const RISE := 0.55

var shop := Shop.new()
var table: Belt
var room: Arena
## 有寿司坐在带上、排在带上的位置，那里的碟子先收掉。由 sushi_view.gd 每步写进来。
var busy: Array[float] = []
var _door_open := 1.0
var _idle := 0.0


func setup(target: Session, stage: Stage) -> void:
	session = target
	room = session.rooms[0]
	add_child(shop)
	shop.furnish(room.belt, room.gap_at, room.gap_wide)
	table = shop.belt
	table.sink(1.0)
	# 走廊的矮墙。
	var f := Shop.Forge.new()
	for item: Array in stage.walls:
		if item[2]:
			continue
		var from: Vector3 = item[0]
		var to: Vector3 = item[1]
		# 贴着台桌外侧的那一道不画，台桌自己就是墙。
		if absf(from.z - room.doors[0].at.z) < 0.3 and absf(to.z - from.z) < 0.1:
			continue
		var along := from.direction_to(to)
		var spin := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		f.box(Transform3D(spin, (from + to) * 0.5), Vector3(from.distance_to(to), 0.42, Stage.THICK), Shop.ink_stone, 0.02)
		f.box(Transform3D(spin, (from + to) * 0.5 + Vector3.UP * 0.42), Vector3(from.distance_to(to) + 0.06, 0.05, Stage.THICK + 0.08), Shop.ash, 0.015)
	shop._hang(f.mesh(), shop.paint).name = "Hall"


## 传送带没在比赛时自己慢慢转；开战以后按规则走过的米数转，寿司和碟子才对得上。
func roll(rolled: float) -> void:
	table.roll(rolled, busy)


func present(delta: float) -> void:
	super(delta)
	_door_open = move_toward(_door_open, 0.0 if room.locked() else 1.0, delta / RISE)
	table.sink(ease(_door_open, -2.2))
	if session.battle.encounter == null:
		_idle += delta * 1.2
		busy.clear()
		roll(_idle)
	var see := shop.see
	for fighter in session.battle.fighters:
		if fighter.alive():
			see.follow(fighter, fighter.global_position + Vector3.UP * 0.9, Vector2(1.0, 1.35), delta)
	if session.battle.encounter != null:
		for one: Node3D in session.battle.encounter.stage:
			if one.alive() and not one.perched():
				see.follow(one, one.global_position + Vector3.UP * 0.7, Vector2(1.45, 1.3), delta, 0.7)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		see.present(camera, delta)
