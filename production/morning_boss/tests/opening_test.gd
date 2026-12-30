extends SceneTree
## 首领战的镜头和青团苏醒演出的无画面测试，一分钟内跑完。
##   camera：没设偏移目标时，镜头和加偏移之前逐步相同；取景高度不受首领影响；谁都不会被挤出边距；拉到最远时不偏
##   intro：全程没人受伤、没人能动；跳过和短版都能开打；第一招的预警晚于镜头回位；直接二阶段不演
## 不带参数全部跑。分段同时跑：-- camera、-- intro

const Kit = preload("../../whitebox_room/tests/kit.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const Fighter = preload("res://combat/fighter.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const Foe = preload("res://combat/foe.gd")
const Arena = preload("../arena.gd")
const Stage = preload("../stage.gd")
const Opening = preload("../view/opening.gd")
const Marks = preload("res://rooms/battle_room.gd")
const DT := 1.0 / 60.0
## 加偏移之前的镜头走同一段路时，每 90 步的 [位置 x, y, z, 取景高度, 俯角]。由当时的脚本录下来，不要重录。
const BEFORE := [
	[29.67604, 10.76369, 30.09129, 6.30000, 0.22689],
	[24.88512, 10.76369, 28.87717, 6.30000, 0.22689],
	[22.78261, 11.74806, 26.29294, 6.38341, 0.25680],
	[23.87436, 22.03677, 24.35331, 9.14762, 0.55851],
	[24.85783, 22.03677, 26.94502, 9.15000, 0.55851],
	[26.84680, 18.76082, 25.91570, 8.87083, 0.45573],
	[31.00112, 10.76369, 24.56915, 6.34059, 0.22689],
	[27.17583, 10.76369, 26.53303, 6.30033, 0.22689],
	[21.76143, 17.54393, 28.25913, 7.35548, 0.42022],
	[23.17149, 22.03677, 26.55081, 9.14972, 0.55851],
	[26.63039, 22.03677, 23.82733, 9.15000, 0.55851],
	[25.90765, 12.65478, 26.47880, 7.86085, 0.28220],
	[25.97030, 9.93129, 28.26567, 6.30000, 0.22689],
	[23.19969, 10.32072, 26.18312, 6.30000, 0.22689],
	[25.09196, 11.04797, 29.49451, 6.38341, 0.25680],
	[27.77982, 22.03677, 28.09864, 9.66780, 0.55851],
	[25.12827, 22.03677, 24.64302, 9.15426, 0.55851],
	[23.17560, 18.45045, 22.46589, 8.94394, 0.45573],
	[27.81366, 9.83804, 27.07269, 6.34119, 0.22689],
	[27.91538, 10.18188, 30.27852, 6.30034, 0.22689],
	[24.26265, 17.15844, 27.46598, 7.35548, 0.42022],
	[23.83235, 22.03677, 24.18920, 9.14972, 0.55851],
	[25.08080, 22.03677, 24.64819, 9.15000, 0.55851],
	[24.31959, 12.22386, 28.66303, 7.86085, 0.28220],
]


class Fitted:
	extends "../room.gd"
	var words := PackedStringArray()

	func _init(options: PackedStringArray) -> void:
		words = options
		super._init()

	func _options() -> PackedStringArray:
		return words


## 往前走，also 按着攻击。
class Walker:
	extends "../../whitebox_room/pilot.gd"
	var way := Vector3.FORWARD
	var hold := false

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.move = way
		frame.attack_held = hold
		return frame


var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty():
		parts = PackedStringArray(["camera", "intro"])
	if "camera" in parts:
		await _same_as_before()
		await _lean()
		await _far_apart()
	if "intro" in parts:
		await _full()
		await _brief()
		await _skip()
		await _no_show()
		await _round()
		await _glimpse()
	kit.finish("首领战镜头和苏醒演出（%s）" % "，".join(parts))


# --- 镜头 ---------------------------------------------------------------

func _party(count: int) -> Object:
	var battle: Object = kit.field([Kit.BAGUETTE, Kit.CORN].slice(0, count))
	return battle


func _camera(battle: Node, script: Script = PartyCamera) -> Camera3D:
	var camera: Camera3D = script.new()
	battle.add_child(camera)
	camera.members = battle.fighters
	return camera


## 固定的一段路：忽远忽近、进出战斗、急转、瞬移、震动。
static func path(t: int, slot: int) -> Vector3:
	var a := t * 0.013 + slot * 1.9
	var far := 2.0 + 5.5 * (0.5 + 0.5 * sin(t * 0.0041)) * slot
	var jump := 4.0 if t % 700 > 520 else 0.0
	return Vector3(cos(a) * far + sin(t * 0.021) * 2.0 + jump, 0, sin(a * 1.3) * far - jump * 0.5)


static func step(camera: Camera3D, members: Array, t: int) -> void:
	for f: Node3D in members:
		f.global_position = path(t, f.slot)
	camera.fighting = (t / 260) % 2 == 1
	if t % 410 == 0:
		camera.shake(0.12)
	camera.advance(DT)


static func reading(camera: Camera3D) -> Array:
	var at := camera.global_position
	return [at.x, at.y, at.z, camera.height, camera.pitch()]


func _same_as_before() -> void:
	var worst := 0.0
	var row := 0
	for count: int in [1, 2]:
		var battle := _party(count)
		var camera := _camera(battle)
		for t in 1080:
			step(camera, battle.fighters, t)
			if t % 90 == 89:
				var now := reading(camera)
				for i in 5:
					worst = maxf(worst, absf(now[i] - BEFORE[row][i]))
				row += 1
		battle.free()
	kit.expect(row == BEFORE.size() and worst < 0.0005, "没有设偏移目标时，镜头和加偏移之前一样（%d 处对照，最多差 %.6f）" % [row, worst])
	await process_frame


## 每个人离画面边缘还剩几成。
func _room_left(camera: Camera3D) -> float:
	var worst := INF
	var up := Vector3.UP * cos(camera.pitch()) + PartyFrame.ahead() * sin(camera.pitch())
	for f: Node3D in camera.members:
		var off := f.global_position + Vector3.UP * 0.84 - camera.global_position
		worst = minf(worst, minf(0.5 - absf(off.dot(PartyFrame.right())) / (camera.height * PartyFrame.ASPECT), 0.5 - absf(off.dot(up)) / camera.height))
	return worst


func _lean() -> void:
	for count: int in [1, 2]:
		var battle := _party(count)
		var plain := _camera(battle)
		var leaning := _camera(battle)
		var tall := true
		var squeezed := 0.0
		var fastest := 0.0
		var most := Vector2.ZERO
		var was := Vector2.ZERO
		for t in 2400:
			var boss := Vector3(cos(t * 0.017) * 9.0, 0, sin(t * 0.011) * 9.0)
			leaning.lures.assign([boss, boss + Vector3(2, 0, 1)] if t % 900 > 600 else [boss])
			step(plain, battle.fighters, t)
			step(leaning, battle.fighters, t)
			plain.shake(0.0)
			tall = tall and plain.height == leaning.height
			# 偏移不能让谁比原来更靠近边缘，除非离边缘还有该留的那么多。
			var left := _room_left(leaning)
			squeezed = maxf(squeezed, minf(PartyFrame.MARGIN, _room_left(plain)) - left)
			fastest = maxf(fastest, (leaning._bias - was).length() / DT)
			was = leaning._bias
			most = most.max(was.abs())
		kit.expect(tall, "%d 个人：首领在哪里，取景高度都不变" % count)
		kit.expect(squeezed < 0.012, "%d 个人：偏移没有把谁挤出边距（最多差画面的 %.4f）" % [count, squeezed])
		kit.expect(most.y > 1.0 and most.x > 0.6 and most.x < 1.51 and most.y < 3.01 and fastest < leaning.lure_speed + 0.01, "%d 个人：最多偏了左右 %.2f、上下 %.2f 米，最快每秒 %.2f 米" % [count, most.x, most.y, fastest])
		battle.free()
	# 站着不动时，首领小幅挪动，镜头不跟；跳得再高也不跟。
	var battle := _party(1)
	var camera := _camera(battle)
	battle.fighters[0].global_position = Vector3.ZERO
	camera.fighting = true
	camera.lures.assign([PartyFrame.ahead() * 5.0])
	for t in 600:
		camera.advance(DT)
	var still := Vector3.ZERO
	var moved := 0.0
	for t in 600:
		camera.lures.assign([PartyFrame.ahead() * (5.0 + 0.25 * sin(t * 0.05))])
		camera.advance(DT)
		# 头一回挪到最远处时会跟上一小步，之后来回挪就都在死区里。
		if t == 170:
			still = camera.global_position
		elif t > 170:
			moved = maxf(moved, camera.global_position.distance_to(still))
	kit.expect(moved < 0.02, "首领小幅挪动时镜头不跟着晃（最多动 %.3f 米）" % moved)
	camera.lures.clear()
	for t in 600:
		camera.advance(DT)
	kit.expect(camera._bias == Vector2.ZERO, "首领没了，镜头收回到原来的地方")
	battle.free()
	await process_frame


func _far_apart() -> void:
	var battle := _party(2)
	var plain := _camera(battle)
	var leaning := _camera(battle)
	var gone := []
	for apart: float in [2.0, 11.0, 12.5, 18.0]:
		for f: Node3D in battle.fighters:
			f.global_position = PartyFrame.right() * apart * (f.slot - 0.5)
		for camera: Camera3D in [plain, leaning]:
			camera.fighting = true
			camera.lures.assign([PartyFrame.ahead() * 7.0] if camera == leaning else [])
			for t in 900:
				camera.advance(DT)
		gone.append(snappedf(plain.global_position.distance_to(leaning.global_position), 0.001))
	kit.expect(gone[0] > 2.0 and gone[1] < gone[0] and gone[2] <= gone[1] and gone[3] == 0.0, "两个人越散偏得越少，拉到最远时为 0：%s 米" % [gone])
	battle.free()
	await process_frame


# --- 演出 ---------------------------------------------------------------

func _open(words: Array, seen: bool) -> Fitted:
	Arena.seen = seen
	var room := Fitted.new(PackedStringArray(words))
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	return room


## 站到 at，走近它，把整段看完，一路记下来。hold_at：第几步开始按住攻击，-1 是不按。
func _watch(room: Fitted, crew: int, hold_at := -1) -> Dictionary:
	var arena: Arena = room.arena()
	var battle: Object = room.session.battle
	var out := {"hurt": 0, "moved": 0.0, "landed": -1, "back": -1, "came": -1, "warned": -1, "away": 0.0, "peek": 0.0, "hud": [1.0, 0.0], "doors": true, "jump": 0.0, "locked": -1.0}
	room.pilots.clear()
	for i in crew:
		var pilot := Walker.new()
		room.pilots.append(pilot)
		battle.fighters[i].relocate(Vector3(-0.6 + 1.2 * i, 0, 8.6), 0)
	var stood: Array[Vector3] = []
	var t := 0
	var before := Vector3.INF
	var last_mix := 0.0
	while t < 1400 and out.warned < 0:
		if arena.clock >= 0 and hold_at >= 0:
			for pilot: Walker in room.pilots:
				pilot.hold = arena.clock >= hold_at and arena.holding()
		room.advance()
		if arena.phase == Arena.Phase.IDLE:
			out.peek = maxf(out.peek, room.camera.shot_mix)
			continue
		if out.locked < 0.0:
			out.locked = battle.fighters[0].global_position.distance_to(Stage.SEAT)
		if t % 8 == 0:
			await physics_frame
		if t > 0 and arena.clock > 0 and before != Vector3.INF:
			out.jump = maxf(out.jump, room.camera.global_position.distance_to(before))
		before = room.camera.global_position
		last_mix = room.camera.shot_mix
		if arena.holding():
			if stood.is_empty():
				for f: Node3D in battle.fighters:
					stood.append(f.global_position)
			for f: Node3D in battle.fighters:
				# 刚收到空输入时还会滑一小段。
				out.moved = maxf(out.moved, f.global_position.distance_to(stood[f.slot]))
			out.doors = out.doors and arena.locked() and arena.doors[0].blocker.collision_layer != 0
			out.hud[0] = minf(out.hud[0], room.hud.clear)
		elif out.landed < 0:
			out.landed = t
		if out.came < 0 and not _bosses(battle).is_empty():
			out.came = t
		for e: Dictionary in battle.events:
			if e.kind == &"fighter_hurt" or e.kind == &"hurt":
				out.hurt += 1
		if out.landed < 0 or t <= out.landed:
			for f: Node3D in battle.fighters:
				out.hurt += int(f.hp < f.def.max_hp)
		if out.back < 0 and arena.clock < 0:
			out.back = t
			out.away = last_mix
			out.hud[1] = room.hud.clear
		if not _bosses(battle).is_empty() and _bosses(battle)[0].state == Foe.State.ATTACK:
			out.warned = t
		t += 1
	return out


func _check(title: String, saw: Dictionary, play: Arena.Play) -> void:
	var land: int = Arena.MARKS[play].y + Arena.LAND
	print("    %s：上场 %d，落地 %d，镜头回位 %d，第一招 %d，镜头最快每步挪 %.2f 米" % [title, saw.came, saw.landed, saw.back, saw.warned, saw.jump])
	kit.expect(saw.hurt == 0 and saw.moved < 0.9 and saw.doors, "%s：没人受伤、没人能走动、门一直锁着（滑步 %.2f 米）" % [title, saw.moved])
	kit.expect(saw.landed <= land and saw.came >= 0 and saw.back == saw.landed + Arena.RETURN, "%s：落地时恢复操作，再过 %d 步镜头回到玩家身上" % [title, Arena.RETURN])
	kit.expect(saw.warned > saw.back and saw.away < 0.01, "%s：第一招的预警在镜头回位 %d 步以后" % [title, saw.warned - saw.back])
	kit.expect(saw.hud[0] == 0.0 and saw.hud[1] == 1.0, "%s：界面全淡掉过，回来时全亮" % title)
	kit.expect(saw.jump < 0.6, "%s：镜头没有跳" % title)


func _full() -> void:
	for crew: int in [1, 2]:
		var room := await _open(["foe=qingtuan", "seed=5"] + (["duo"] if crew == 2 else []), false)
		var saw := await _watch(room, crew)
		_check("%d 个人看完整版" % crew, saw, Arena.Play.FULL)
		kit.expect(saw.landed == Arena.MARKS[Arena.Play.FULL].y + Arena.LAND, "完整版从锁门到落地 %d 步" % saw.landed)
		if crew == 1:
			kit.expect(saw.locked <= Arena.WAKE and saw.locked > Arena.WAKE - 1.6, "走到离它 %.1f 米才锁门" % saw.locked)
			kit.expect(saw.peek > 0.2, "进门时镜头先朝它带过去 %.2f 成" % saw.peek)
		room.free()
		await process_frame


func _brief() -> void:
	var room := await _open(["foe=qingtuan", "seed=5"], false)
	await _watch(room, 1)
	room.session.restart()
	room._react()
	room.advance()
	kit.expect(room.arena().clock == -1 and room.hud.clear == 1.0 and room.camera.shot_mix < 0.01, "R 重来：演出、界面和镜头都复位")
	var saw := await _watch(room, 1)
	_check("R 重打看短版", saw, Arena.Play.BRIEF)
	kit.expect(saw.landed == Arena.MARKS[Arena.Play.BRIEF].y + Arena.LAND, "短版从锁门到落地 %d 步" % saw.landed)
	room.free()
	await process_frame


func _skip() -> void:
	var room := await _open(["foe=qingtuan", "seed=5"], false)
	var saw := await _watch(room, 1, 40)
	_check("第 40 步起按住攻击跳过", saw, Arena.Play.FULL)
	var due: int = 40 + Arena.HOLD + Arena.CROUCH + Arena.MARKS[Arena.Play.FULL].y - Arena.MARKS[Arena.Play.FULL].x + Arena.LAND
	kit.expect(absi(saw.landed - due) <= 2, "按满半秒就接到起跳，%d 步落地" % saw.landed)
	room.free()
	await process_frame
	room = await _open(["foe=qingtuan", "seed=5"], false)
	saw = await _watch(room, 1, 0)
	kit.expect(saw.landed == Arena.MARKS[Arena.Play.FULL].y + Arena.LAND, "进门时就按着攻击不算跳过")
	room.free()
	await process_frame


func _no_show() -> void:
	var room := await _open(["foe=qingtuan2", "seed=5"], false)
	var saw := await _watch(room, 1)
	kit.expect(room.arena().play == Arena.Play.NONE and saw.came == Marks.WAVE_GAP and saw.hud[0] == 1.0 and saw.peek == 0.0, "直接打二阶段不演，锁门 %d 步后上场" % saw.came)
	room.free()
	await process_frame


## 设计者点名不要鸡蛋：从睡着到落地坐稳，身子都不高过宽。
func _round() -> void:
	for play: Arena.Play in [Arena.Play.FULL, Arena.Play.BRIEF]:
		var room := await _open(["foe=qingtuan", "seed=5"], play == Arena.Play.BRIEF)
		var arena: Arena = room.arena()
		room.pilots.assign([Walker.new()])
		room.session.battle.fighters[0].relocate(Vector3(0, 0, 8.6), 0)
		# [最高时是宽的几倍, 在第几步]：醒来跳起的那只，和从天而降的那只。
		var worst := [Vector2.ZERO, Vector2.ZERO]
		var looked := 0
		for t in 700:
			room.advance()
			if t % 8 == 0:
				await physics_frame
			var sizes := []
			var which := int(not room.place._sleeper.visible)
			if which == 0:
				sizes = room.place._sleeper._pair.map(func(actor: RefCounted) -> Vector2: return actor.extent())
			elif arena.clock > 0 and not _bosses(room.session.battle).is_empty():
				sizes = [_extent(room.foe_views[_bosses(room.session.battle)[0]]._actor)]
			for size: Vector2 in sizes:
				looked += 1
				if size.y / size.x > worst[which].x:
					worst[which] = Vector2(size.y / size.x, arena.clock)
			if arena.clock > arena.landing() + 40:
				break
		var title := "完整版" if play == Arena.Play.FULL else "短版"
		kit.expect(looked > 200 and worst[0].x <= 1.0, "%s醒来到跳到最高处，身子高不超过宽（最高时是宽的 %.2f，在第 %d 步）" % [title, worst[0].x, worst[0].y])
		kit.expect(worst[1].x > 0.0 and worst[1].x <= 1.0, "%s从天而降到坐稳，身子高不超过宽（最高时是宽的 %.2f，在第 %d 步）" % [title, worst[1].x, worst[1].y])
		room.free()
		await process_frame


## 护盾也是规则里的一个身体，这里不算。
func _bosses(battle: Object) -> Array:
	return battle.foes.filter(func(foe: Node3D) -> bool: return not foe.def.practice)


func _extent(actor: RefCounted) -> Vector2:
	var low := Vector3.ONE * INF
	var high := -low
	var weights := {&"low": actor.flow.low, &"high": actor.flow.high}
	for i in 25:
		for j in 24:
			var at: Vector3 = actor.Dough.at(actor._shape, Vector3.UP.rotated(Vector3.RIGHT, PI * i / 24.0).rotated(Vector3.UP, TAU * j / 24.0), weights)
			low = low.min(at)
			high = high.max(at)
	var size: Vector3 = (high - low) * actor.body.transform.basis.get_scale()
	return Vector2(minf(size.x, size.z), size.y)


## 从石台直着走进门：进门两步以内就看全睡着的青团，走的人也还在画面里。
func _glimpse() -> void:
	for crew: int in [1, 2]:
		var room := await _open(["foe=qingtuan", "seed=5"] + (["duo"] if crew == 2 else []), false)
		var battle: Object = room.session.battle
		for i in crew:
			room.pilots.append(Walker.new())
			battle.fighters[i].relocate(Stage.GATE + Vector3(-0.6 * i, 0, 6.0 + 0.8 * i), 0)
		room.camera.snap()
		var least := INF
		for t in 400:
			room.advance()
			for f: Node3D in battle.fighters:
				least = minf(least, _edge(room.camera, f.global_position + Vector3.UP * 0.84, 0.0))
			if battle.fighters[0].global_position.z < Stage.GATE.z - 1.4:
				break
			if t % 8 == 0:
				await physics_frame
		var whole := _edge(room.camera, Stage.SEAT + Vector3.UP * 0.8, 1.0)
		kit.expect(room.arena().phase == Arena.Phase.IDLE and whole > 0.0 and least > 0.08, "%d 个人进门 1.4 米就看全它（离画面边还有 %.0f%%），人离边最近 %.0f%%" % [crew, whole * 100.0, least * 100.0])
		room.free()
		await process_frame


## 一个半径 wide 的东西离画面边缘还有几成。
func _edge(camera: Camera3D, at: Vector3, wide: float) -> float:
	var off := camera.global_transform.affine_inverse() * at
	# 窗口比 16:9 窄时，size 记的是画面多宽。
	var tall := camera.size / PartyFrame.ASPECT if camera.keep_aspect == Camera3D.KEEP_WIDTH else camera.size
	return minf(0.5 - (absf(off.x) + wide) / (tall * PartyFrame.ASPECT), 0.5 - (absf(off.y) + wide) / tall)
