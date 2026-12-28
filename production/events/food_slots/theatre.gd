extends Node3D
## Physical key light and follow spot. The projected haze uses the same anchors
## as the lamps so that it tracks a moving orthographic party camera.
const Room = preload("encounter.gd")
const M = Room.M
const Court = preload("court.gd")
var court: Court
var key := SpotLight3D.new()
var follow := SpotLight3D.new()
var wash := ColorRect.new()
var haze := ShaderMaterial.new()
var level := 0.0
var star := 0.0
var flare := 0.0
var _elapsed := -1
var _peak := -1


func build(stage: Court) -> void:
	court = stage
	rotation.y = Room.PartyFrame.YAW
	for lamp: SpotLight3D in [key,follow]:
		add_child(lamp)
		lamp.light_energy = 0.0
		lamp.light_specular = 0.045
		lamp.spot_range = 14
		lamp.spot_attenuation = 0.42
		lamp.spot_angle = 22.0 if lamp == key else 10.0
		lamp.light_color = Color("ffe9bc") if lamp == key else Color("bdfff1")
		lamp.visible = false
	key.position = Vector3(0,6.7,5.35)
	key.look_at(to_global(Vector3(0,1.58,0.96)))
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haze.shader = preload("show.gdshader")
	wash.material = haze
	wash.visible = false


func present(w: Room, camera: Camera3D, guest: Node3D) -> void:
	for event in w.events:
		if event.kind == &"receipt":
			_elapsed = 0
		elif event.kind == &"pull":
			_elapsed = -1
		elif event.kind == &"stop":
			_peak = 0
	if _elapsed >= 0:
		_elapsed += 1
	if _peak >= 0:
		_peak += 1
	var special := _elapsed >= 0 and w.m.result == M.GOOD
	var jackpot := _elapsed >= 0 and w.m.result == M.JACKPOT
	var dark := 0.0
	if w.phase == Room.SPIN:
		dark = smoothstep(13,26,w.age)
	elif _elapsed >= 0:
		var hold := Room.DROP_TICKS+19 if special else (46 if jackpot else 5)
		dark = 1.0-smoothstep(hold,hold+24,_elapsed)
		if w.m.result == M.BAD:
			dark = 1.0-smoothstep(0,8,_elapsed)
	if level == 0 and dark == 0:
		return
	level = dark
	court.dim(dark)
	star = smoothstep(4,27,_elapsed)*dark if special else 0.0
	flare = (1.0-smoothstep(0,14,_peak))*dark if _peak >= 0 else 0.0
	key.visible = dark > 0
	key.light_energy = (3.0+0.62*flare-1.99*star)*dark
	key.spot_angle = 23.0-3.4*smoothstep(42,147,w.age) if w.phase == Room.SPIN else 21.0
	var aim := guest.global_position if guest.visible else w.mark+Vector3.UP*0.55
	follow.visible = star > 0
	if follow.visible:
		follow.position = to_local(aim)+Vector3(1.7,5.32,2.61)
		follow.look_at(aim)
		follow.light_energy = 4.5*star
	wash.visible = dark > 0
	var focus := camera.unproject_position(Vector3.UP*1.9)
	var unit := camera.unproject_position(Room.PartyFrame.right()+Vector3.UP*1.9).distance_to(focus)
	haze.set_shader_parameter("center",focus)
	haze.set_shader_parameter("unit",unit)
	haze.set_shader_parameter("guest",camera.unproject_position(aim))
	haze.set_shader_parameter("clock",w.ticks/60.0)
	haze.set_shader_parameter("dim",dark)
	haze.set_shader_parameter("spark",flare)
	haze.set_shader_parameter("special",star)
	haze.set_shader_parameter("gold",dark if jackpot else 0.0)
