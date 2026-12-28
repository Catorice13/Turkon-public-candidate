extends RefCounted

const Models = preload("../models.gd")
const FOLDER = Models.ICE
const BALL_SCALE := 1.25
var look: GDScript
var ball: Node3D
var body: Node3D
var tip: Node3D
var _lean := -1.0
var _spin := Vector2(-1,-1)
var _dizzy := -1.0


static func part(file: String) -> Node3D:
	var folder := (Models.production() + FOLDER).simplify_path() + "/"
	if not FileAccess.file_exists(folder + file):
		return null
	var model := Models.read(FOLDER + file)
	var finish: GDScript = load(folder + "look.gd")
	finish.body(model, folder)
	return model


func build() -> Node3D:
	body = part("IceCream.glb")
	if body == null:
		return null
	look = load((Models.production() + FOLDER + "look.gd").simplify_path())
	tip = body.find_child("Tip", true, false)
	ball = part("IceCreamBall.glb")
	body.find_child("BallSeat", true, false).add_child(ball)
	ball.hide()
	_lean = -1.0
	_spin = Vector2(-1,-1)
	_dizzy = -1.0
	return body


func pose(foe, time: float, gait: float) -> void:
	var lean := 0.0
	var speed := 0.0
	var open := 0.0
	var dizzy := 0.0
	var yaw := 0.0
	var pitch := 0.04 * gait
	var roll := sin(time * 3.2) * 0.045
	var show_ball := false
	if foe.run != null:
		var run = foe.run
		var age: float = run.clock
		var release: int = run.def.first_open()
		if run.def.gesture == "lob":
			lean = smoothstep(0, release - 6, age) * (1.0 - smoothstep(release - 5, release + 5, age))
			pitch = -0.227 * lean + 0.26 * sin(PI * clampf((age - release + 4) / 18.0, 0, 1))
			show_ball = age > 9 and age < release
			ball.scale = Vector3.ONE * BALL_SCALE * maxf(0.01, smoothstep(9, release - 9, age))
		else:
			var after: float = age - run.def.last_close()
			var start := clampf(age / (release - 1), 0, 1)
			var coast := clampf(after / 36.0, 0, 1)
			speed = start * (1.0 - coast)
			open = smoothstep(0.38, 1.0, start) * (1.0 - smoothstep(0, 13, after))
			# Integrate the ramp so deceleration lands on a whole turn, facing the target.
			var travel := start * start * (release - 1) * 0.5 + clampf(age - release + 1, 0, 480) + 36 * (coast - 0.5 * coast * coast)
			yaw = TAU * travel / 24.0
			dizzy = smoothstep(12, 37, after) * (1.0 - smoothstep(96, 120, after))
			roll = (-0.227 + 0.11 * sin(after * 0.16)) * dizzy
			pitch = -0.07 * dizzy + 0.06 * sin(yaw) * speed
	ball.visible = show_ball
	tip.rotation = Vector3(pitch, yaw, roll)
	# Keep the round pivot on the ground when rocking.
	tip.position.y = 0.075 * (1.0 - tip.basis.y.y)
	# Each look helper searches the model tree and writes several meshes.
	if lean != _lean:
		look.lean(body, lean)
		_lean = lean
	if open != _spin.x or speed != _spin.y:
		look.spin(body, open, speed)
		_spin = Vector2(open, speed)
	if dizzy != _dizzy:
		look.dizzy(body, dizzy)
		_dizzy = dizzy
