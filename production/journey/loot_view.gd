extends RefCounted
## All models live under their own room's culling and elevation node.
const Loot = preload("loot.gd")
const Metal = preload("../rewards/mint/metal.gd")
const Paired = preload("../room_layouts/paired_view.gd")
const Frame = preload("res://combat/party_frame.gd")
var _mint: Metal
var _stage: Paired
var _chests := {}
var models := {}


func _init(loot: Loot, stage: Paired, mint: Metal) -> void:
	_mint = mint
	_stage = stage
	loot.chest_placed.connect(_chest)
	loot.chest_opened.connect(_unpack)
	loot.launched.connect(_launch)
	loot.landed.connect(_land)
	loot.removed.connect(_pull)


func _chest(spot: Loot.Spot) -> void:
	var plot := _stage.world.plan.rooms[spot.index].plot
	var view: Node3D = _stage.market if plot == _stage.market.plot else _stage.mall
	view._place(spot)
	# The two themes already have closed/open looks keyed by the same Spot.
	var pivot := Node3D.new()
	_stage.pieces[spot.index].add_child(pivot)
	pivot.position = spot.at
	for look: Node3D in view._spots[spot]:
		look.reparent(pivot)
	_chests[spot] = pivot
	pivot.position.y = .44
	pivot.create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).tween_property(
			pivot, "position:y", 0., .4)


func _unpack(spot: Loot.Spot) -> void:
	# Leave the landing circle clear, especially when the seventh coin becomes a bar.
	var pivot: Node3D = _chests[spot]
	var tween := pivot.create_tween()
	tween.tween_property(pivot, "scale", Vector3.ONE * .01, .22).set_delay(.1).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(pivot.hide)
	_chests.erase(spot)


func _launch(flight: Loot.Flight) -> void:
	var mesh := _mint.make()
	_stage.pieces[flight.room].add_child(mesh)
	mesh.position = flight.start
	models[flight] = mesh


func _land(flight: Loot.Flight, piece: Loot.Piles.Piece) -> void:
	var mesh: MeshInstance3D = models[flight]
	models.erase(flight)
	if models.has(piece):
		_pull_mesh(mesh, models[piece].position)
		return
	if piece.is_bar():
		mesh.mesh = _mint.ingot
		mesh.scale = Vector3.ONE * .1
		mesh.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(
				mesh, "scale", Vector3.ONE, .18)
	models[piece] = mesh


func _pull(piece: Loot.Piles.Piece, to: Vector3) -> void:
	_pull_mesh(models[piece], to)
	models.erase(piece)


func _pull_mesh(mesh: MeshInstance3D, to: Vector3) -> void:
	var tween := mesh.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(mesh, "position", to, .135)
	tween.tween_property(mesh, "scale", Vector3.ONE * .04, .135)
	tween.chain().tween_callback(mesh.queue_free)


func present(tick: int) -> void:
	var t := tick * Loot.Battle.DT
	for key in models:
		var mesh: MeshInstance3D = models[key]
		if not mesh.is_visible_in_tree():
			continue
		if key is Loot.Flight:
			var u := clampf(float(tick - key.born) / Loot.FLIGHT, 0., 1.)
			mesh.position = key.start.lerp(key.end + Vector3.UP * .32, u) + Vector3.UP * (.56 * sin(PI*u))
			mesh.basis = Metal.orient(false, Frame.YAW + u * TAU + key.end.x)
		else:
			var bar: bool = key.is_bar()
			var angle: float = .26*sin(t*2.4) if bar else t*2.6 + key.at.x
			mesh.basis = Metal.orient(bar, Frame.YAW + angle)
			mesh.position = Loot.World.solid(key.at) + Vector3.UP * (.32 + .032*sin(3.65*t + key.at.y))
