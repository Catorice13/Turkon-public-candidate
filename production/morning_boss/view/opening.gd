extends RefCounted
## 苏醒演出的镜头和界面：镜头从玩家那里贴着水面滑到青团跟前，跳起来时往回拉，落地后约一秒回到玩家身上。
## 演到第几步读 arena.gd。镜头仍是大家共用的那一台，只是临时借走取景，所以倒影、雾和鼠标瞄准都照常跟着它。

const Arena = preload("../arena.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const Flow = preload("../../whitebox_room/view/foes/pose_flow.gd")
const Hud = preload("../../whitebox_room/view/hud.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const Play = Arena.Play

## [从锁门起第几步, 多少]。take 镜头借走几成，size 画面多高（米），up 画面正中比水面高多少，side 往右挪多少。
const TRACK := {
	Play.FULL: {
		"take": [[0, 0.0], [50, 1.0]],
		"size": [[0, 5.4], [50, 4.7], [112, 4.35], [156, 4.2], [165, 3.6], [188, 3.5]],
		"up": [[0, 0.5], [50, 0.02], [112, 0.10], [156, 0.08], [165, 0.24], [188, 0.24]],
	},
	Play.BRIEF: {
		"take": [[0, 0.0], [26, 1.0]],
		"size": [[0, 5.0], [26, 4.1], [52, 3.8]],
		"up": [[0, 0.5], [26, 0.15], [52, 0.2]],
	},
}
## 接在后面，以离开水面那一步为 0。落地是第 54 步。
const TAIL := {
	"take": [[2, 1.0], [54, 0.62], [114, 0.0]],
	"size": [[-22, 3.5], [-2, 3.75], [11, 5.9], [54, 7.2]],
	"up": [[-22, 0.24], [-3, 0.10], [13, 2.45], [30, 2.4], [54, 0.9]],
}
## 界面多少步淡掉，落地后多少步亮回来。
const FADE := 16.0
const LIGHT := 24.0
## 近景时玩家正好站在倒影前面，让一团晨雾从身上飘过去，最浓的那一步把人收起来；往回拉时同样放出来。
## GONE 从锁门起算，BACK 以离开水面那一步为 0。雾提前几步聚起来，过后几步散掉。
const GONE := {Play.FULL: 18, Play.BRIEF: 10}
const BACK := 9
const THICKEN := 9.0
const THIN := 20.0
## 离近景正中左右这么多米以内的人才会挡住它，要收起来；站在外面的本来就不在画面里。
const BLOCKS := 2.4
## 开打前有人快到门口，镜头就朝水池正中带过去这么多成，进门走上两步就能看全那里睡着的东西。
## 从离门线多远开始带，画面多高，每秒走完几成。
const PEEK := 0.5
const PEEK_FROM := 2.6
const PEEK_SIZE := 11.4
const PEEK_SPEED := 1.1

var _curves := {}
## 进门时带过去的进度，0 到 1。
var _peek := 0.0


func _init() -> void:
	for play: Arena.Play in TRACK:
		_curves[play] = {}
		for key: String in TAIL:
			_curves[play][key] = TRACK[play][key] + TAIL[key].map(func(point: Array) -> Array: return [point[0] + Arena.MARKS[play].x, point[1]])


## 站在 at 的人会不会挡住近景。
static func blocks(arena: Arena, at: Vector3) -> bool:
	var off := at - arena.seat
	return absf(off.dot(PartyFrame.right())) < BLOCKS and off.dot(PartyFrame.ahead()) < 0.5


## 挡着近景的玩家这一步收起来没有。
func hidden(arena: Arena) -> bool:
	return arena.clock >= GONE.get(arena.play, 0) and arena.clock < arena.marks().x + BACK and arena.clock >= 0


## 玩家身上的雾有多浓。
func mist(arena: Arena) -> float:
	if arena.clock < 0:
		return 0.0
	var out := 0.0
	for peak: int in [GONE[arena.play], arena.marks().x + BACK]:
		var off := float(arena.clock - peak)
		out = maxf(out, smoothstep(-THICKEN, 0.0, off) if off < 0.0 else smoothstep(THIN, 3.0, off))
	return out


## 每步在镜头移动之前调用。
func direct(arena: Arena, camera: PartyCamera, hud: Hud) -> void:
	if arena.clock < 0:
		_look_over(arena, camera)
		hud.clear = 1.0
		return
	var curves: Dictionary = _curves[arena.play]
	var step := float(arena.clock)
	var take := Flow.along(curves.take, step)
	# 从刚才带过去的那一点接着推，不往回退。
	if step >= arena.marks().x:
		_peek = 0.0
	var fresh := smoothstep(0.0, 1.0, clampf(take / 0.8, 0.0, 1.0)) if _peek > 0.0 else 1.0
	camera.shot_mix = lerpf(PEEK * smoothstep(0.0, 1.0, _peek), 1.0, take)
	camera.shot_size = lerpf(PEEK_SIZE, Flow.along(curves.size, step), fresh)
	camera.shot_at = arena.seat + Vector3.UP * lerpf(0.84, Flow.along(curves.up, step), fresh)
	# 推近时保持探索的低俯角，倒影才完整；跳起来时一边往回拉一边抬到战斗的俯角。
	camera.fighting = arena.clock >= arena.marks().x
	# 镜头占住的时候就按首领的位置摆好偏移，回来时一步到位。
	if camera.lures.is_empty():
		camera.lures.append(arena.seat)
	hud.clear = maxf(1.0 - step / FADE, clampf((step - arena.landing()) / LIGHT, 0.0, 1.0))


## 开打前朝它那边带一点。人散得开时少带，免得把谁挤出画面。
func _look_over(arena: Arena, camera: PartyCamera) -> void:
	var want := 0.0
	if arena.sleeps and arena.phase == Arena.Phase.IDLE and not camera.members.is_empty():
		var apart := 0.0
		for fighter in camera.members:
			apart = maxf(apart, fighter.global_position.distance_to(camera.members[0].global_position))
			if (fighter.global_position - arena.doors[0].at).dot(arena.doors[0].inward) > -PEEK_FROM:
				want = 1.0
		want *= clampf(1.0 - (apart - 1.5) / 5.0, 0.0, 1.0)
	_peek = move_toward(_peek, want, PEEK_SPEED / 60.0)
	camera.shot_mix = PEEK * smoothstep(0.0, 1.0, _peek)
	camera.shot_size = PEEK_SIZE
	camera.shot_at = arena.seat + Vector3.UP * 0.84
