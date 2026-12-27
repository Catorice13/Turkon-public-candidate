extends "quay.gd"
## 样板房的外观：在石埠上加尽头的积水，和两块临时的目的地。
## 目的地只是占位，用来说明它可以是任何主题：甲是暖木台和红门楼，乙是白瓷砖和蓝灯箱。

const SampleWorld = preload("../sample_world.gd")
const SamplePlan = preload("../sample_plan.gd")
const Breakfast = preload("breakfast.gd")
const Fragile = preload("../../room_props/fragile.gd")
const BreakView = preload("../../room_props/break_view.gd")

var _breaks := BreakView.new()


func jobs(from: World) -> Array[Array]:
	_breaks.setup(from,self,true)
	return super.jobs(from)


func present(session: Session, delta: float) -> void:
	super.present(session, delta)
	_breaks.present(session.battle, delta)


func _dress_boat(boat: Node3D, kind: StringName, room: int, wall: Walls.Wall, berth: int) -> void:
	if room != SamplePlan.FIGHT or wall.outward.y > -0.95:
		super._dress_boat(boat, kind, room, wall, berth)
		return
	var s := Shape.new()
	var shop := berth % 3
	Breakfast.new().barge(s, shop)
	_put(boat, s, _solid, true, false).name = ["Mill", "Steamers", "Dairy"][shop]
	_puff(boat, [Vector3(0.78, 1.26, 0), Vector3(-0.27, 1.7, 0.08), Vector3(-0.4, 1.56, 0)][shop], [1.25, 1.8, 0.72][shop])


func _raise(i: int) -> void:
	if i < 2 or i >= world.plan.rooms.size():
		super._raise(i)
		if i == SamplePlan.FIGHT:
			var stones := Shape.new()
			for wall: Walls.Wall in world.sheet.walls[i]:
				if wall.outward.dot(Vector2.ONE) < 0.95:
					continue
				var span := wall.from.distance_to(wall.to)
				var count := maxi(1, ceili(span / 1.46))
				for k in count:
					var center := wall.from.lerp(wall.to, (k + 0.5) / count)
					for step in 2:
						var width := 0.46 + 0.09 * sin(k * 4.3 + step)
						var at := World.solid(center + wall.outward * (0.24 + step * 0.23))
						at.y = -Weather.DROP - 0.17
						stones.dressed(Transform3D(_facing(wall.from, wall.to), at), Vector3(span/count-0.014, 0.42-step*0.19+0.08*cos(k*2.25), width), 0.092, Shape.of("788a7c", Shape.STONE))
			_put(get_node("Piece%d" % i), stones, _solid, false, true)
		return
	var room := world.plan.rooms[i]
	var root := Node3D.new()
	root.name = "Guest%d" % i
	add_child(root)
	var top := Shape.new()
	var base := Shape.new()
	if i == 2:
		_wood_yard(top, base, room)
	else:
		_tile_hall(top, base, room)
	# 地面要能进镜子：它还倒挂在天上时，水里就照出它正过来的样子。
	_put(root, top, _solid, true, false)
	_put(root, base, _solid, true, true)
	for prop in world.sheet.fittings[i].props:
		_prop(root, prop)
	var paint := Shape.new()
	_emblem(paint, World.solid(room.center()), room.kind, 1.7)
	_put(root, paint, _paint, false, true)
	add_piece(root, AABB(World.solid(Vector2(room.bounds.position)) - Vector3(1, 1, 1), World.solid(Vector2(room.bounds.size)) + Vector3(2, 5, 2)))


func _deck(base: Shape, room: Plan.Room, color: Color) -> void:
	var size := Vector2(room.bounds.size) + Vector2(0.8, 0.8)
	var at := World.solid(room.center())
	base.box(Transform3D(Basis.IDENTITY, at + Vector3.DOWN * 0.50), Vector3(size.x, 0.46, size.y), color)
	# 底面：倒挂时朝上，从镜头里看得见。中间一块往下收的石头根。
	var low := Basis(Vector3.RIGHT, PI)
	for k in 4:
		var part := 1.0 - 0.20 * k
		base.box(Transform3D(low.rotated(Vector3.UP, 0.13 * k), at + Vector3.DOWN * (0.42 + 0.34 * k)), Vector3(size.x * part, 0.42, size.y * part), color.darkened(0.10 * k))


func _fence(top: Shape, room: Plan.Room, tall: float, body: Color, cap: Color) -> void:
	for wall: Walls.Wall in world.sheet.walls[room.index]:
		var turn := _facing(wall.from, wall.to)
		var length := wall.from.distance_to(wall.to)
		var at := World.solid((wall.from + wall.to) * 0.5)
		top.box(Transform3D(turn, at), Vector3(length, tall, 0.20), body)
		top.block(Transform3D(turn, at + Vector3.UP * tall), Vector3(length, 0.09, 0.34), 0.02, cap)
		var posts := int(length / 2.4)
		for k in posts + 1:
			top.block(Transform3D(turn, World.solid(wall.from.lerp(wall.to, float(k) / posts))), Vector3(0.30, tall + 0.22, 0.32), 0.04, cap)


func _wood_yard(top: Shape, base: Shape, room: Plan.Room) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var low := Vector2(room.bounds.position)
	for k in 24:
		var color := Shape.of(["9c6b42", "8e5f3a", "a8764c"][rng.randi() % 3], Shape.WOOD)
		top.box(Transform3D(Basis.IDENTITY, World.solid(low + Vector2(6.0, 0.5 * k + 0.25)) + Vector3.DOWN * 0.05), Vector3(12.0, 0.05, 0.47), color)
	_deck(base, room, Shape.of("6d5648", Shape.STONE))
	_fence(top, room, 0.24, Shape.of("8c2f22", Shape.WOOD), Shape.of("b5442f", Shape.WOOD))
	# 门楼：两柱一梁，挂两串灯笼。
	var gate := Transform3D(Basis(Vector3.UP, PartyFrame.YAW), World.solid(room.center() + SamplePlan.GATE))
	for x: float in [-1.7, 1.7]:
		top.lathe(gate.translated_local(Vector3(x, 0, 0)), PackedVector2Array([Vector2(0.24, 0), Vector2(0.24, 0.20), Vector2(0.17, 0.24), Vector2(0.16, 2.7)]), Shape.of("b03524", Shape.WOOD), 14)
	top.block(gate.translated_local(Vector3(0, 2.45, 0)), Vector3(4.3, 0.24, 0.30), 0.03, Shape.of("b03524", Shape.WOOD))
	top.block(gate.translated_local(Vector3(0, 2.00, 0)), Vector3(3.4, 0.16, 0.18), 0.02, Shape.of("8c2f22", Shape.WOOD))
	top.box(gate.translated_local(Vector3(0, 2.10, 0.08)), Vector3(1.3, 0.40, 0.10), Shape.of("2c3d3b", Shape.WOOD))
	top.box(gate.translated_local(Vector3(0, 2.16, 0.12)), Vector3(1.1, 0.28, 0.08), Shape.of("f0b34a", Shape.GLOW))
	for z: float in [-1.0, 1.0]:
		top.sheet(func(u: float, v: float) -> Vector3:
			return gate * Vector3((u - 0.5) * (4.7 + 0.5 * v), 3.05 - 0.42 * v + 0.10 * pow(absf(u - 0.5) * 2.0, 3.0), z * v * 0.85),
			func(u: float, _v: float) -> Color: return Shape.of("3e5a55" if int(u * 32.0) % 2 == 0 else "4b6a63", Shape.GLAZE), 32, 3)
	for x: float in [-1.15, 1.15]:
		for k in 2:
			Goods._lantern(top, gate.translated_local(Vector3(x, 1.60 - 0.42 * k, 0)), 0.19)


func _tile_hall(top: Shape, base: Shape, room: Plan.Room) -> void:
	var low := Vector2(room.bounds.position)
	for x in 12:
		for z in 12:
			var pale := (x + z) % 2 == 0
			top.box(Transform3D(Basis.IDENTITY, World.solid(low + Vector2(x + 0.5, z + 0.5)) + Vector3.DOWN * 0.05), Vector3(0.975, 0.05, 0.975), Shape.of("e6ebea" if pale else "7fb0bd", Shape.GLAZE))
	_deck(base, room, Shape.of("8f9da2", Shape.STONE))
	_fence(top, room, 0.26, Shape.of("dfe7e6", Shape.GLAZE), Shape.of("2f6f8a", Shape.GLAZE))
	# 一排柱子和一块灯箱。
	var gate := Transform3D(Basis(Vector3.UP, PartyFrame.YAW), World.solid(room.center() + SamplePlan.GATE))
	for x: float in [-2.0, 0.0, 2.0]:
		top.block(gate.translated_local(Vector3(x, 0, 0)), Vector3(0.46, 2.5, 0.46), 0.04, Shape.of("e9eeec", Shape.GLAZE))
		for y: float in [0.5, 1.9]:
			top.box(gate.translated_local(Vector3(x, y, 0)), Vector3(0.50, 0.12, 0.50), Shape.of("2f6f8a", Shape.GLAZE))
	top.block(gate.translated_local(Vector3(0, 2.5, 0)), Vector3(4.9, 0.42, 0.56), 0.05, Shape.of("2f6f8a", Shape.GLAZE))
	top.box(gate.translated_local(Vector3(0, 2.57, 0.26)), Vector3(3.6, 0.28, 0.08), Shape.of("7fe0ff", Shape.GLOW))


## 目的地自己的摆设。
func _prop(root: Node3D, prop: Blueprint.Prop) -> void:
	match prop.def.look:
		&"freight":
			var at := Transform3D(Basis(Vector3.UP,prop.turn),World.solid(prop.at))
			for part in prop.count:
				var s := Shape.new()
				var cuts: Array = []
				Breakfast.new().freight(s,part,cuts)
				var model := _put(root,s,_solid,true,false)
				model.transform = at.translated_local(Vector3((part-0.5)*0.97,0,0))
				_breaks.attach(model,world.parts[prop][part],Mirror.REAL,"wood",cuts)
		&"jars":
			if not prop is Fragile:
				super._prop(root, prop)
				return
			for part in prop.count:
				var pot := Shape.new()
				var cuts: Array = []
				Breakfast.new().jars(pot,part,cuts)
				var model := _put(root,pot,_solid,true,false)
				model.transform = Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
				_breaks.attach(model,world.parts[prop][part],Mirror.REAL,"ceramic",cuts)
		&"crates":
			if not world.sheet.fittings[SamplePlan.FIGHT].props.has(prop):
				super._prop(root, prop)
				return
			var s := Shape.new()
			Breakfast.new().provisions(s)
			_put(root, s, _solid, true, false).transform = Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
		&"stall":
			if not world.sheet.fittings[SamplePlan.FIGHT].props.has(prop):
				super._prop(root, prop)
				return
			var s := Shape.new()
			var steamed := is_zero_approx(prop.turn)
			Breakfast.new().bench(s, steamed)
			var at := Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
			_put(root, s, _solid, true, false).transform = at
			_puff(root, at * Vector3(-1.05, 0.96, 0), 0.86 if steamed else 0.55)
		&"pillar":
			pass
		&"bench":
			var s := Shape.new()
			var at := Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
			s.block(at, Vector3(2.2, 0.72, 0.9), 0.04, Shape.of("dfe7e6", Shape.GLAZE))
			s.block(at.translated_local(Vector3.UP * 0.72), Vector3(2.3, 0.08, 1.0), 0.02, Shape.of("d9a05a", Shape.WOOD))
			_put(root, s, _solid, true, false)
		_:
			super._prop(root, prop)


## 石埠尽头那汪水照得出天上那块地，踩进去就翻过去。
func _mark_one_way() -> void:
	var link := world.plan.one_way()
	var pool := (world as SampleWorld).pool_at()
	_arrows(pieces[world.plan.rooms.size() + link.index], link, world.one_way_line() - SampleWorld.POOL - 0.2)
	_stone.set_shader_parameter("basin", Vector4(pool.x, pool.z, SampleWorld.POOL, 0.16))
