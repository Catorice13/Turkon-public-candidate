extends "../../room_layouts/preview.gd"
## Local sample only. Keep the preview room's real movement, camera, combat and lighting.
const Metal = preload("metal.gd")
const Piles = preload("piles.gd")
const Frame = preload("res://combat/party_frame.gd")
const REVIEW := "res://../../production/reviews/mint"
var field := Piles.new()
var wallet := Piles.Wallet.new([2000])
var mint := Metal.new(true)
var models := {}
var origin: Vector3
var age := 0


func _begin(options: PackedStringArray) -> void:
	live = false
	hud.visible = false
	super._begin(options)


func _unveil() -> void:
	super._unveil()
	origin = session.battle.fighters[0].global_position - Frame.ahead() * 1.2
	age = 0
	for n: MeshInstance3D in models.values():
		n.free()
	models.clear()
	field = Piles.new()


func _mint_coin(x: float, depth: float) -> void:
	var landing := origin + Frame.right()*x + Frame.ahead()*depth
	var piece := field.drop(Vector2(landing.x, landing.z))
	if models.has(piece):
		return
	var model := mint.make(piece.is_bar())
	add_child(model)
	model.position = landing
	model.set_meta("born",age)
	models[piece] = model
	for old: Piles.Piece in models.keys():
		if not field.pieces.has(old):
			_pull(old, landing+Vector3.UP*.26)
	if piece.is_bar():
		print("MINT merge tick=",age," amount=",piece.amount," live=",field.pieces.size())


func _pull(piece: Piles.Piece, target: Vector3) -> void:
	var n: MeshInstance3D = models[piece]
	models.erase(piece)
	var tween := n.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(n,"position",target,.135)
	tween.tween_property(n,"scale",Vector3.ONE*.04,.135)
	tween.chain().tween_callback(n.queue_free)


func advance() -> void:
	super.advance()
	if crossing.busy or not curtain.opened():
		return
	age += 1
	if age == 1:
		_mint_coin(-2.10, .35)
		_mint_coin(-1.38, -.06)
	if age >= 12 and age <= 72 and age%12 == 0:
		var a := (age / 12.0) * TAU / 6. + .18
		_mint_coin(1.93 + .76*cos(a), .35 + .89*sin(a))
	if age == 156:
		_mint_coin(1.93,.35)
	var hero := session.battle.fighters[0]
	for p: Piles.Piece in models.keys():
		var n: MeshInstance3D = models[p]
		var t := (age-int(n.get_meta("born"))) * DT
		var angle := .26*sin(t*2.4) if p.is_bar() else t*2.6 + p.at.x
		n.basis = Metal.orient(p.is_bar(),Frame.YAW+angle)
		var settle := clampf(t/.32,0,1)
		n.position.y = origin.y + .32 + .032*sin(3.65*t+p.at.y) + .24*sin(PI*settle)
		if p.is_bar():
			n.scale = Vector3.ONE * maxf(.02,smoothstep(.06,.21,t))
		if t > .24 and p.at.distance_to(Vector2(hero.global_position.x,hero.global_position.z)) < .8:
			if field.take(p,0,wallet):
				_pull(p,hero.global_position + Vector3.UP*.86)
				print("MINT wallet=",wallet.balance(0))
	if "film" in _options() and age%2 == 0 and age <= 234:
		_shot("room/%03d.jpg" % (age/2))
	elif "stills" in _options() and age in [120,210]:
		_shot("%s%d.png" % [theme.id,age])


func _shot(file: String) -> void:
	var path := ProjectSettings.globalize_path(REVIEW).path_join(file)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var done := age >= (234 if "film" in _options() else 210)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_jpg(path,.97) if file.ends_with(".jpg") else img.save_png(path)
	if err != OK:
		push_error(error_string(err))
	if done:
		print("MINT ",file," camera=",rad_to_deg(camera.pitch())," size=",camera.height)
		get_tree().quit()
