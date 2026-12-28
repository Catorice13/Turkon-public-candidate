extends "film.gd"
## -- shots=items cold seed=3 out=.../  仅在这次录制中让四件道具必定生效。

const LASAGNA = preload("res://combat/content/lasagna.tres")
const ICE = preload("res://combat/content/ice.tres")
const TEA = preload("res://combat/content/tea.tres")

class Take:
	extends Still
	var frame := 0

	func drive(s: Session, f: Fighter, t: int) -> InputFrame:
		var input := super(s, f, t)
		input.dodge = frame == 94
		input.attack = frame in [179, 210, 241, 272]
		return input


func _shoot(_word: String) -> void:
	var pilot := Take.new()
	place.pilots.assign([pilot])
	_empty()
	_stand([Vector2(21.5, -4.6)])
	var b = place.dungeon.battle
	var player = b.fighters[0]
	place.hud.hide()
	var cam: Camera3D = place.camera
	cam.snap()
	# 等入场保护自然结束。
	for i in 95:
		place.advance()
	var right := cam.global_basis.x
	var forward := -cam.global_basis.z.slide(Vector3.UP).normalized()
	var center: Vector3 = player.position
	var target = b.add_foe(LASAGNA, center + right * 4.0 + forward * 1.1)
	var second = b.add_foe(ICE, center - right * 3.0 + forward * 1.2)
	for foe in [target, second]:
		foe.rest = 500
		foe.facing = foe.position.direction_to(center)
	for rule in place.MALL_ITEMS:
		var forced = rule.duplicate()
		forced.chance = 1.0
		b.triggers.hold(0, forced)
	var pellet := TEA.attacks[0].strikes[0].shot
	print("ITEMS START ", Engine.get_process_frames())
	for i in 330:
		pilot.frame = i
		pilot.aim = player.position.direction_to(target.position)
		pilot.walk = (right * 0.38 - forward).normalized() if i == 94 else Vector3.ZERO
		if i == 43:
			b._launch(pellet, &"foes", center + right * 2.0, -right, target)
		if i in [79, 82, 85]:
			var at := center - forward * (0.25 + (i - 79) * 0.24)
			b._launch(pellet, &"foes", at - right * 2.15, right, second)
		if i == 155:
			place._swap_weapon(1)
		place.advance()
		cam.fighting = true
		cam.mix = 1.0
		cam.snap()
		cam.advance(1.0 / 60.0)
		await RenderingServer.frame_post_draw
		if i in [65, 112, 145, 197, 290]:
			root.get_texture().get_image().save_png("%sitems_%d.png" % [out, i])
	for h in b.triggers.holdings(0):
		print(h.rule.label, " ", h.fired + h.changed)
		if h.fired + h.changed == 0:
			push_error("未拍到 " + h.rule.label)
	print("ITEMS END ", Engine.get_process_frames(), " pitch ", rad_to_deg(cam.pitch()), " size ", cam.size)
