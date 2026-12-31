extends RefCounted
## 开场演出的画面：镜头从门口滑到西北角，四个餐罩随传送带滑进来，依次掀盖，四只摆好合照的姿势，
## 先上场的跃下来，没轮到的盖回罩子继续绕场。演到第几步读 boss_arena.gd，每一步的样子都只由步数算出来。
## 身子借 sushi_view.gd 排队用的那四份，演完直接交回去，前后是同一个，不会换人。

const Arena = preload("../boss_arena.gd")
const Place = preload("boss_place.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const Flow = preload("../../whitebox_room/view/foes/pose_flow.gd")
const Hud = preload("../../whitebox_room/view/hud.gd")
const SushiView = preload("../../whitebox_room/view/sushi_view.gd")
const Actor = preload("../../whitebox_room/view/foes/sushi.gd")
const Look = preload("../../enemies/sushi_four/look.gd")
const Play = Arena.Play

## 合照从左到右站谁。
const LINE: Array[StringName] = [&"eel_sushi", &"mango_sushi", &"roe_sushi", &"avocado_sushi"]
## 两只之间隔多远（沿带子量）。
const APART := 2.08
## 每种演法：餐罩从第几步滑到第几步、滑多远；每只第几步掀盖；一起亮相在第几步。
const SLIDE := {Play.FULL: Vector2i(26, 108), Play.BRIEF: Vector2i(4, 40)}
const FAR := {Play.FULL: 13.0, Play.BRIEF: 6.0}
const LIDS := {Play.FULL: [116, 126, 136, 146], Play.BRIEF: [42, 45, 48, 51]}
const POSE := {Play.FULL: 172, Play.BRIEF: 60}
## [从锁门起第几步, 多少]。take 镜头借走几成，size 画面多高（米），up 画面正中离地多高。
const TRACK := {
	Play.FULL: {"take": [[0, 0.0], [54, 1.0]], "size": [[0, 6.0], [54, 5.3], [110, 5.15], [166, 5.0], [173, 4.72], [222, 4.62]]},
	Play.BRIEF: {"take": [[0, 0.0], [26, 1.0]], "size": [[0, 5.6], [26, 5.1], [56, 5.0], [61, 4.72], [74, 4.65]]},
}
## 接在后面，以跃下来那一步为 0。
const TAIL := {"take": [[-8, 1.0], [28, 0.50], [74, 0.0]], "size": [[-8, 4.62], [10, 6.4], [28, 8.0]]}
const UP := 1.42
const FADE := 16.0
const LIGHT := 24.0
## 盖子飞起、落下各要几步；飞多高。
const OFF := 20.0
const DOWN := 9.0
const FLY := 5.2
## 没轮到的从第几步起盖回罩子（以跃下来那一步为 0），一只隔一只几步，多少步以后完全转回朝里。
const COVER := 5
const BACK := 74.0
## 亮相的姿势：[身子前后左右歪多少, 右手, 左手]。
const HANDS := {
	&"mango_sushi": [Vector3(-0.05, 0.10, 0.05), Vector3(-0.90, 1.00, 0.30), Vector3(0.88, 0.34, 0.42)],
	&"roe_sushi": [Vector3(0.02, 0.0, -0.04), Vector3(-0.94, 0.98, 0.30), Vector3(0.94, 0.98, 0.30)],
	&"eel_sushi": [Vector3(-0.12, -0.10, 0.07), Vector3(-0.96, 0.78, 0.30), Vector3(0.86, 0.32, 0.50)],
	&"avocado_sushi": [Vector3(0.10, 0.12, -0.06), Vector3(-0.90, 0.46, 0.60), Vector3(0.92, 0.38, 0.30)],
}
const REST := [Vector3(-0.84, 0.36, 0.24), Vector3(0.84, 0.36, 0.24)]

var _curves := {}
var _place: Place
var _sushi: SushiView
var _middle := Vector3.ZERO
var _corner := 0.0
var _clock := 0.0


func _init() -> void:
	for play: Arena.Play in TRACK:
		_curves[play] = {}
		for key: String in TAIL:
			_curves[play][key] = TRACK[play][key] + TAIL[key].map(func(point: Array) -> Array: return [point[0] + Arena.MARKS[play].y, point[1]])


## 四份身子先做好，放进排队用的架子里。
func setup(place: Place, sushi: SushiView, roster: Array) -> void:
	_place = place
	_sushi = sushi
	for def: Resource in roster:
		var stand := Node3D.new()
		var actor := Actor.new(def.look)
		stand.add_child(actor.build())
		var dome := Look.piece(&"ServingDome")
		dome.name = "Dome"
		stand.add_child(dome)
		sushi.add_child(stand)
		stand.hide()
		sushi._queue[def.id] = [stand, actor]
	_corner = place.table.near(place.arena.photo)
	for k in LINE.size():
		_middle += place.table.at(spot(k)).origin / LINE.size()
	_middle.y = 0.0


## 合照时第 k 只在带子上的位置（米）。
func spot(k: int) -> float:
	return _corner + (k - 1.5) * APART


## 餐罩这一步离合照的位置还差多少米。
static func behind(play: Arena.Play, clock: int) -> float:
	var span: Vector2i = SLIDE[play]
	var t := clampf(float(clock - span.x) / (span.y - span.x), 0.0, 1.0)
	return FAR[play] * pow(1.0 - t, 2.1)


## 每步在镜头移动之前调用。
func direct(arena: Arena, camera: PartyCamera, hud: Hud) -> void:
	if arena.clock < 0:
		camera.shot_mix = 0.0
		hud.clear = 1.0
		return
	var curves: Dictionary = _curves[arena.play]
	var step := float(arena.clock)
	camera.shot_mix = Flow.along(curves.take, step)
	camera.shot_size = Flow.along(curves.size, step)
	camera.shot_at = _middle + Vector3.UP * UP
	# 合照用探索的低俯角拍，看得见脸和身后的展示柜；跃下来时一边拉远一边抬到战斗的俯角。
	camera.fighting = arena.clock >= arena.marks().x
	if camera.lures.is_empty():
		camera.lures.append(_middle)
	hud.clear = maxf(1.0 - step / FADE, clampf((step - arena.landing()) / LIGHT, 0.0, 1.0))


## 规则开场的那一步，画面还没动之前：告诉上场的从哪里跃下来。
func hand_over(arena: Arena) -> void:
	Actor.bare_entry = arena.clock >= 0
	if arena.clock == arena.marks().y:
		for k in LINE.size():
			Actor.stands[LINE[k]] = _ground(spot(k))
			_sushi.seats[LINE[k]] = spot(k)


func _ground(s: float) -> Vector3:
	var at := _place.table.at(fposmod(s, _place.table.long)).origin
	return Vector3(at.x, 0, at.z)


## 每步在 sushi_view 画完之后调用。
func act(arena: Arena, delta: float) -> void:
	_clock += delta
	if arena.clock < 0:
		_place.staged = NAN
		_place.guests.clear()
		return
	if arena.wave == 0:
		_line_up(arena)
	else:
		_go_back(arena)


func _line_up(arena: Arena) -> void:
	var gap := behind(arena.play, arena.clock)
	_place.staged = -gap
	_place.guests.clear()
	for k in LINE.size():
		var s := spot(k) - gap
		var row: Array = _sushi._queue[LINE[k]]
		var stand: Node3D = row[0]
		_place.guests.append(fposmod(s, _place.table.long))
		stand.visible = arena.clock >= SLIDE[arena.play].x
		if not stand.visible:
			continue
		var age := float(arena.clock - LIDS[arena.play][k])
		_seat(stand, s, _size(age), 1.0)
		_pose(LINE[k], row[1], age, arena)
		_lid(stand.get_node("Dome"), clampf(age / OFF, 0.0, 1.0), 0.0)


## 亮了相以后从 0.62 弹到正常大小。
static func _size(age: float) -> float:
	return Flow.along([[0, SushiView.DISHED], [6, 1.10], [12, 0.96], [18, 1.0]], age)


## 坐在带子 s 米处。turned 是朝镜头转过去几成。
func _seat(stand: Node3D, s: float, size: float, turned: float) -> void:
	var here := _place.table.at(fposmod(s, _place.table.long))
	var centre := Vector3(0, 0, -15.6)
	var inward := here.basis.z * signf(here.basis.z.dot(centre - here.origin))
	var lens := -PartyFrame.ahead()
	# 微侧身：越靠边的越往中间收一点。
	var aside := clampf((here.origin - _middle).dot(PartyFrame.right()) / 3.0, -1.0, 1.0)
	var face := inward.slerp(lens.rotated(Vector3.UP, -0.30 * aside), 0.80 * turned).normalized()
	stand.global_transform = Transform3D(Basis(Vector3.UP.cross(face), Vector3.UP, face).scaled(Vector3.ONE * size), Vector3(here.origin.x, Actor.TABLE + 0.01, here.origin.z))


func _pose(kind: StringName, actor: Actor, age: float, arena: Arena) -> void:
	if age < -8.0:
		actor.idle(_clock)
		return
	var since := float(arena.clock - POSE[arena.play])
	var crouch := float(arena.clock - arena.marks().x)
	var tall := 1.0 + 0.018 * sin(_clock * 3.4 + kind.length())
	# 掀盖前先缩一下，盖子一走就蹿起来。
	tall *= Flow.along([[-8, 1.0], [-1, 0.72], [5, 1.24], [11, 0.88], [18, 1.04], [26, 1.0]], age)
	if since > -5.0:
		tall *= Flow.along([[-5, 1.0], [0, 0.80], [5, 1.16], [11, 0.94], [18, 1.0]], since)
	if crouch > 0.0:
		tall *= Flow.along([[0, 1.0], [9, 0.64], [14, 0.60]], crouch)
	# 掀盖时先随便摆着，一起亮相时猛地摆到位，蹲下时收回来。
	var on := 0.35 * smoothstep(4.0, 16.0, age) + 0.65 * smoothstep(-1.0, 5.0, since)
	on *= 1.0 - smoothstep(2.0, 11.0, crouch)
	var kick := 0.16 * exp(-maxf(since - 3.0, 0.0) * 0.22) * sin(maxf(since - 3.0, 0.0) * 0.9)
	var goal: Array = HANDS[kind]
	var lean: Vector3 = goal[0] * on
	lean.x += kick
	var hands := []
	for i in 2:
		var hand: Vector3 = (REST[i] as Vector3).lerp(goal[i + 1], on * (1.0 + kick))
		hand.y += 0.02 * sin(_clock * 4.0 + i * 1.9) + 0.42 * sin(PI * clampf(age / 14.0, 0.0, 1.0))
		if kind == &"avocado_sushi" and i == 0:
			# 一拳一拳往前捶。
			hand.z += 0.16 * absf(sin(maxf(since, 0.0) * 0.16)) * on
		hands.append(hand)
	actor.posing(&"Ready", tall, lean, hands)


## 盖子：up 是飞起几成。斜着往上翻出画面，落下来时反着走。
func _lid(dome: Node3D, up: float, knock: float) -> void:
	dome.visible = up < 1.0
	var t := up * up * (1.6 - 0.6 * up)
	dome.transform = Transform3D(Basis(Vector3.RIGHT, -1.5 * t) * Basis(Vector3.BACK, 0.35 * t), Vector3(0.0, FLY * t, -1.1 * t))
	Actor._ring_dome(dome, maxf(knock, 0.8 * sin(PI * minf(up * 3.0, 1.0))))


## 没轮到的：罩子从上面扣回来，缩回碟子大小，就从合照的位置接着往前转，最后完全交给 sushi_view。
func _go_back(arena: Arena) -> void:
	_place.staged = NAN
	var party: RefCounted = _place.session.battle.encounter
	if party == null:
		return
	var age := float(arena.clock - arena.marks().y)
	for nth in party.waiting.size():
		var id: StringName = party.waiting[nth].id
		var k := LINE.find(id)
		var stand: Node3D = _sushi._queue[id][0]
		var since: float = age - COVER - 4.0 * nth
		var on := 1.0 - smoothstep(12.0, BACK, age)
		var shut := clampf(since / DOWN, 0.0, 1.0)
		var size := lerpf(1.0, SushiView.DISHED, smoothstep(0.5, 1.0, shut))
		_seat(stand, spot(k) + party.rolled, size, on)
		var hit := maxf(since - DOWN, 0.0)
		_lid(stand.get_node("Dome"), 1.0 - shut, exp(-hit * 0.16) if shut >= 1.0 else 0.0)
		if shut < 1.0:
			(_sushi._queue[id][1] as Actor).posing(&"Ready", lerpf(0.62, 0.85, shut), Vector3.ZERO, REST)


## 换一场或重打。
func rest(arena: Arena) -> void:
	Actor.bare_entry = false
	_sushi.seats.clear()
	_place.rest()
	for id: StringName in _sushi._queue:
		var dome: Node3D = _sushi._queue[id][0].get_node("Dome")
		dome.transform = Transform3D.IDENTITY
		dome.show()
		_sushi._queue[id][0].hide()
