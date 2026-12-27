extends RefCounted
## 碎片在规则平面上的独立碰撞层内模拟，外观跟着地块抬升和翻转。
const PropWorld = preload("prop_world.gd")
const Fracture = preload("fracture.gd")
const Foley = preload("foley.gd")
const RIM = preload("rim.gdshader")
const GROUND := 1 << 13
const DEBRIS := 1 << 14

class Shard:
	var body: RigidBody3D
	var mesh: MeshInstance3D
	var origin: Vector3
	var start: Transform3D
	var surface: String
	var landed := false
	var last_kick := -100
	var vertical := 0.0

class Item:
	var model: MeshInstance3D
	var home: Transform3D
	var edge: MeshInstance3D
	var direction := Vector3.ZERO
	var kind: String
	var pieces: Array[Shard] = []
	var released := false
	var struck := false

var rim := ShaderMaterial.new()
var _pieces := {}
var _last := {}
var _world: PropWorld
var _foley := Foley.new()
var _feet := PhysicsShapeQueryParameters3D.new()
var _by_body := {}
var _tick := -1
var kicks := 0


## 近战接触沿用武器火花；远程由原有的弹丸终点画。镜头同帧只取最大震幅。
static func contact(at: Vector3, power: float, effects: Node3D, camera: Camera3D) -> void:
	effects._burst(at,0.43*power,Color("fff6e0"),0.13)
	camera.shake(0.032*power)


func _init() -> void:
	rim.shader = RIM
	_feet.collision_mask = DEBRIS
	_feet.shape = SphereShape3D.new()


func setup(world: PropWorld, root: Node, wet: bool) -> void:
	_world = world
	world.props_restored.connect(_restart)
	_foley.setup(root,wet)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = GROUND
	floor_body.collision_mask = 0
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)


func attach(node: MeshInstance3D, piece: PropWorld.Piece, layer: int, kind: String, cuts: Array = [], tabletop := Vector3.ZERO) -> void:
	var edge := MeshInstance3D.new()
	edge.mesh = node.mesh
	edge.material_override = rim
	edge.layers = layer
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(edge)
	var box := node.mesh.get_aabb()
	edge.set_instance_shader_parameter("center", box.get_center())
	edge.set_instance_shader_parameter("half_size", box.size*0.5)
	edge.set_instance_shader_parameter("tabletop", tabletop)
	var item := Item.new()
	item.model = node
	item.home = node.transform
	item.edge = edge
	item.kind = kind
	_pieces[piece] = item
	for fragment in Fracture.split(node.mesh,cuts,kind=="ceramic"):
		var shard := Shard.new()
		var box3 := fragment.get_aabb()
		var pivot := box3.get_center()
		shard.start = item.home.translated_local(pivot)
		shard.origin = shard.start.origin
		shard.surface = "ceramic" if kind=="ceramic" and fragment.resource_name!="lid" else "wood"
		if kind=="furniture" and item.pieces.size() in [0,2]:
			shard.surface = "furniture"
		shard.mesh = MeshInstance3D.new()
		shard.mesh.mesh = fragment
		shard.mesh.material_override = node.material_override
		shard.mesh.layers = node.layers
		shard.mesh.visible = false
		node.get_parent().add_child(shard.mesh)
		var body := RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = 0
		body.freeze = true
		body.transform = shard.start
		body.continuous_cd = true
		body.mass = clampf(box3.size.length_squared()*0.88,0.08,1.5)
		body.linear_damp = 0.34
		body.angular_damp = 0.88
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.29 if kind=="ceramic" else 0.16
		body.physics_material_override.friction = 0.66
		var collision := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		var points: PackedVector3Array = fragment.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in points.size():
			points[i] -= pivot
		hull.points = points
		hull.margin = 0.003
		collision.shape = hull
		body.add_child(collision)
		_world.add_child(body)
		shard.body = body
		_by_body[body] = shard
		item.pieces.append(shard)


func present(battle: PropWorld.Battle, delta: float) -> void:
	if _world == null or battle.ticks == _tick:
		return
	_tick = battle.ticks
	_foley.frame(battle)
	for piece: PropWorld.Piece in _pieces:
		var item: Item = _pieces[piece]
		var age := battle.ticks - piece.broken_at
		if piece.broken_at < 0:
			var player := battle.nearest_fighter(piece.center)
			var toward := piece.center.direction_to(player.global_position) if player != null else Vector3.ZERO
			item.direction = item.direction.lerp(toward,1.0-exp(-12.0*delta))
			item.edge.set_instance_shader_parameter("toward",item.direction)
			continue
		if not item.released:
			_strike(item,piece,age)
		if item.released:
			for shard in item.pieces:
				var body := shard.body
				shard.mesh.transform = body.transform.translated_local(-shard.mesh.mesh.get_aabb().get_center())
				if age >= 13 and not (body.collision_mask & DEBRIS):
					body.collision_mask |= DEBRIS
				# 一批碎片只取首次落地中分量最重的一次。之后被脚拨动不再重播落地声。
				if not shard.landed and shard.vertical < -1.1 and body.linear_velocity.y > shard.vertical*0.36:
					shard.landed = true
					_foley.land(shard.surface,body.position,-shard.vertical,body.mass)
				shard.vertical = body.linear_velocity.y
	_foley.finish_landings()
	for fighter in battle.living():
		var at := fighter.global_position
		var move: Vector3 = at-_last.get(fighter.slot,at)
		_last[fighter.slot] = at
		if move.length_squared()>0.00001 and move.length_squared()<0.25:
			var surface := _kick(at,move,fighter.radius())
			_foley.foot(at,move.length(),fighter.slot,surface)


func _strike(item: Item, piece: PropWorld.Piece, age: int) -> void:
	if not item.struck:
		item.struck = true
		_foley.play(item.kind,piece.contact,-5.0)
		item.edge.set_instance_shader_parameter("contact",piece.contact)
	var delay := 3 if item.kind=="ceramic" else 6
	var f := minf(1.0,(age+1.0)/delay)
	var axis := Vector3.UP.cross(piece.impulse)
	var tip := Basis(axis,f*f*(0.115 if delay==3 else 0.25))
	var pivot := piece.center+piece.impulse*piece.radius*0.56
	var shift := Transform3D(tip,pivot-tip*pivot+piece.impulse*0.056*f)
	item.model.transform = shift*item.home
	item.edge.set_instance_shader_parameter("struck",maxf(0.0,1.0-age*0.35))
	if age<delay:
		return
	item.model.visible = false
	item.released = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([piece.center,piece.broken_at])
	for shard in item.pieces:
		var body := shard.body
		var radial := shard.origin-piece.center
		radial.y = 0
		var high := clampf(shard.origin.y,0.06,1.0)
		var outward := radial.normalized() * (1.81 if delay==3 else 0.96)
		var speed := (1.16+high*2.45)*piece.power*rng.randf_range(0.82,1.18)
		var flight := piece.impulse*speed+outward+Vector3.UP*high*rng.randf_range(1.4,3.25)
		body.transform = shift*shard.start
		body.collision_layer = DEBRIS
		body.collision_mask = GROUND | PropWorld.Battle.WALL
		body.freeze = false
		body.sleeping = false
		body.linear_velocity = flight
		body.angular_velocity = axis*rng.randf_range(3.3,8.8)+Vector3.UP*rng.randf_range(-4.8,4.8)
		if delay==3:
			body.angular_velocity += radial.normalized()*rng.randf_range(-7.0,7.0)
			body.linear_velocity.y += rng.randf_range(0.15,0.88)
		elif body.mass > 0.75:
			body.angular_velocity *= 0.71
			body.linear_velocity.y *= 0.48
		shard.mesh.visible = true


func _kick(at: Vector3, move: Vector3, radius: float) -> String:
	var forward := move.normalized()
	var surface := ""
	var closest := INF
	_feet.shape.radius = radius+0.055
	_feet.transform.origin = at+forward*0.11+Vector3.UP*0.14
	for hit in _world.get_world_3d().direct_space_state.intersect_shape(_feet,24):
		var shard: Shard = _by_body.get(hit.collider)
		if shard == null or _tick-shard.last_kick<12:
			continue
		var body := shard.body
		var relative := body.position-at
		relative.y = 0
		if relative.dot(forward)<-0.04 or body.linear_velocity.length()>1.65:
			continue
		var speed := clampf(move.length()*60.0,1.4,5.4)
		var direction := (forward+relative.normalized()*0.53).normalized()
		var impulse := (direction*speed+Vector3.UP*0.94)*body.mass/(0.84+0.39*body.mass)
		body.apply_impulse(impulse,Vector3.UP*0.048)
		shard.last_kick = _tick
		shard.landed = true
		kicks += 1
		if relative.length_squared() < closest:
			closest = relative.length_squared()
			surface = shard.surface
	return surface


func _restart() -> void:
	_last.clear()
	_foley.reset()
	_tick = -1
	kicks = 0
	for item: Item in _pieces.values():
		if item.struck:
			_reset(item)


func _reset(item: Item) -> void:
	item.model.transform = item.home
	item.model.visible = true
	item.edge.set_instance_shader_parameter("struck",0.0)
	item.struck = false
	item.released = false
	for shard in item.pieces:
		shard.mesh.visible = false
		shard.body.freeze = true
		shard.body.collision_layer = 0
		shard.body.collision_mask = 0
		shard.body.transform = shard.start
		shard.last_kick = -100
		shard.landed = false
		shard.vertical = 0.0
