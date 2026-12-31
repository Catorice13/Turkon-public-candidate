extends "../whitebox_room/stage.gd"
## 泗寿司首领房的场地：台桌、走得到的范围和白盒那间一模一样（同一份 SUSHI_NORTH、同一个 lay），
## 门外换成商场走道的一段，从东头走过鱼缸到店门口。只在这里写布局，规则全部来自正式工程。

const BossArena = preload("boss_arena.gd")
## 店外走得到的一段，两头有隔离带。
const OUTSIDE := [Vector2(-9.6, -3.0), Vector2(11.9, -3.0), Vector2(11.9, 3.0), Vector2(-9.6, 3.0)]
## 鱼缸靠着店面玻璃：底座正中、占地。
const TANK := Vector3(2.7, 0, -2.42)
const TANK_ROOM := Vector3(4.56, 2.0, 1.06)
const PLANTERS := [[Vector3(-10.6, 0, 0.4), Vector3(0.9, 1.0, 1.7)]]
## 合照在西北角的圆弧上拍，正对镜头。
const PHOTO := Vector3(-12.06, 0, -25.66)


func build(session: Session, _duel := "") -> void:
	session.start_points = [Vector3(8.6, 0, 0.5), Vector3(9.6, 0, -0.5), Vector3(9.8, 0, 1.4), Vector3(10.7, 0, 0.4)] as Array[Vector3]
	stalls = []
	var arena := BossArena.new()
	arena.id = &"boss"
	arena.waves = [[party(options)]] as Array[Array]
	arena.photo = PHOTO
	# 只练最后一只时没有四只可以合照，直接开打。
	arena.shows = not options.has("cut") and not arena.waves[0][0].only_last
	session.add_room(arena)
	arena.lay(PackedVector2Array(SUSHI_NORTH), SUSHI, NORTH_DOOR, DOOR + 0.4)
	arena.add_door(NORTH_DOOR, Vector3.FORWARD, DOOR, TALL, THICK)
	var corner: float = SUSHI.corner + SUSHI.counter_inset
	_ring(session, Array(SushiArena.Counter.rounded(PackedVector2Array(SUSHI_NORTH), corner, 6)), [NORTH_DOOR], true)
	_ring(session, OUTSIDE, [NORTH_DOOR], false)
	_box(session, TANK + Vector3.UP * TANK_ROOM.y * 0.5, TANK_ROOM, 0.0)
	# 画面全由 view/boss_shop.gd 搭，不画白盒的矮墙。
	walls.clear()
