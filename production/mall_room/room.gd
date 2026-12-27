extends "../dungeon_floor/floor.gd"
## 百货美食广场样板房入口：上层休息处 → 连廊 → 自动扶梯 → 下层战斗房。
## 规则、角色、武器、敌人和操作全部沿用整层地牢，这里换场地和外观，并把画面按高度场整体抬升。
## 规则层始终在一个平面上：谁也不读取高度，画面不回写规则。
## 启动参数（写在 -- 之后），另外支持 duo、weapon=corn、items、cold、seed=N：
##   demo      两名自动玩家坐扶梯下去、打完、再坐上来
##   crew=N    自动玩家的人数，1 到 4

const MallSession = preload("rules/mall_session.gd")
const MallWorld = preload("rules/mall_world.gd")
const BreakView = preload("../room_props/break_view.gd")
const Sample = preload("rules/sample.gd")
const Ground = preload("rules/ground.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const LiftedCamera = preload("view/lifted/camera.gd")
const LiftedEffects = preload("view/lifted/effects.gd")
const LiftedHud = preload("view/lifted/hud.gd")
const MallLog = preload("mall_log.gd")
const MallPilot = preload("pilot.gd")
const MALL = preload("theme/mall.tres")
const MALL_HELP := "WASD 移动 · 鼠标瞄准 · 左键连招，按住蓄力 · 右键技能 · 空格闪避 · F 按住救援和互动\n手柄按 Start 加入：左摇杆移动，右摇杆瞄准，RT/RB 攻击，LT/LB 技能，A 闪避，X 救援和互动\nF2 方向键 2P 加入（小键盘 1 攻击、2 技能、3 闪避、0 救援和互动）· 1/2 换武器 · C 换角色 · T 测试道具 · G 格挡\n扶梯靠右站，右边下楼，左边上楼 · R 重来 · N 换一批敌人重来 · F1 隐藏提示 · F3 帧率 · F4 觉得不对劲时按一下，会记进日志"
## 露出来的椭圆：平常只露出人和武器，乘扶梯时连同两侧一大片。半宽、半高，米。
const PEEK := Vector2(1.15, 1.35)
const PEEK_RIDING := Vector2(3.2, 2.4)
const PEEK_FOE := Vector2(1.0, 1.0)
const CHEST := Vector3(0, 0.9, 0)

var ground: Ground


func _make_parts() -> void:
	theme = MALL
	dungeon = MallSession.new()
	session = dungeon
	hud = LiftedHud.new()
	hud.dungeon = dungeon
	hud.map.session = dungeon
	hud.help = MALL_HELP
	play_log = MallLog.new()
	camera.free()
	camera = LiftedCamera.new()
	effects.free()
	effects = LiftedEffects.new()


func _make_pilots(count: int) -> Array[Pilot]:
	var out: Array[Pilot] = []
	for i in count:
		out.append(MallPilot.new())
	return out


func _begin(options: PackedStringArray) -> void:
	hud.eye = camera
	add_child(hud.stand_in)
	super._begin(options)


# --- 换场 ---------------------------------------------------------------

func _title() -> String:
	return theme.label


func _draft(seed_value: int) -> Callable:
	return Sample.draft.bind(theme, seed_value)


func _put_away() -> void:
	super._put_away()
	_use_ground(null)


func _use_ground(value: Ground) -> void:
	ground = value
	camera.ground = value
	effects.ground = value
	hud.ground = value


## 高度场要按图纸算，先备好再搭碰撞和外观。
func _build(sheet: Blueprint) -> Array[Array]:
	_use_ground(Sample.ground_of(sheet.plan))
	return super._build(sheet)


func _make_world() -> World:
	var made := MallWorld.new()
	made.ground = ground
	made.melee_contact.connect(BreakView.contact.bind(effects,camera))
	return made


func _make_scenery() -> Scenery:
	var made := super._make_scenery()
	made.ground = ground
	made.dining_room = Sample.ARENA
	made._breaks._foley.actors = actors
	return made


## 架子摆在抬高后的起点上。
func _warm_spot() -> Vector3:
	return ground.lifted(super._warm_spot())


## 场景全部画过以后再烤一次倒影：每个探头一帧画一面，再加几帧算不同粗糙度的倒影。
func _last_jobs() -> Array[Array]:
	var jobs: Array[Array] = scenery.mirror_jobs()
	for i in 10:
		jobs.append(["倒影 %d" % (i + 1), func() -> int: return Crossing.NEXT_FRAME])
	return jobs


func _unveil() -> void:
	super._unveil()
	_raise_all()
	hud.floor_line = ""
	hud.say(_title())


# --- 每步 ---------------------------------------------------------------

func _react() -> void:
	super._react()
	_set_down()


## 表演按平面计算，先把每个人放回平面；踩着扶梯被带走的那一截，脚也要跟着走。
func _set_down() -> void:
	for actor in actors:
		if actor == null:
			continue
		actor.position = Vector3.ZERO
		var push: Vector3 = dungeon.carried.get(actor.fighter.slot, Vector3.ZERO)
		if push != Vector3.ZERO:
			for foot in actor.performer._feet:
				foot.at += push
				foot.from += push
				foot.to += push


## 表演算完后整体抬到各自脚下的高度。
func _raise_all() -> void:
	if ground == null:
		return
	for actor in actors:
		actor.position.y = ground.footing(actor.fighter.global_position)
		# 早市地面的脚边水雾，商场里没有。
		actor._mist.visible = false
	for foe: Variant in foe_views:
		foe_views[foe].position.y = foe.global_position.y + ground.footing(foe.global_position)


func _present_place() -> void:
	if ground == null:
		return
	_raise_all()
	scenery.present(dungeon, DT)
	_look_through()
	scenery.cull(camera, camera.height)


## 谁被挡住就让谁露出来：玩家优先，剩下的名额给敌人。
func _look_through() -> void:
	var see: RefCounted = scenery.see
	for fighter in dungeon.battle.fighters:
		var riser := ground.riding(fighter.global_position)
		var at := ground.lifted(fighter.global_position) + CHEST
		if riser == null:
			see.follow(fighter, at, PEEK, DT, CHEST.y)
		else:
			# 扶梯两侧都有墙，只让朝镜头的一侧变淡。
			var side := Vector3(riser.right.x, 0, riser.right.y)
			see.follow(fighter, at, PEEK_RIDING, DT, CHEST.y, side * -signf(side.dot(PartyFrame.ahead())))
	if dungeon.fighting():
		for foe in dungeon.battle.foes:
			# 中途加入的玩家也要有名额，敌人最多占到只剩四个。
			if not foe.def.practice and (see.spots.has(foe) or see.spots.size() < see.MOST - 4 + dungeon.battle.fighters.size()):
				see.follow(foe, ground.lifted(foe.global_position) + CHEST * 0.6, PEEK_FOE * maxf(foe.def.radius * 2.0, 1.0), DT, CHEST.y * 0.6)
	see.present(camera, DT)
