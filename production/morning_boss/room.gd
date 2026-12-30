extends "../whitebox_room/room.gd"
## 早市的首领房「镜水臼」：和白盒首领战同一套规则、镜头、界面和特效，只换场地、外观和日志。
## 启动参数（写在 -- 之后）：
##   foe=qingtuan   从一阶段打（默认）；foe=qingtuan2 直接二阶段
##   duo、weapon=corn、cold、seed=N 等和白盒房一样

const BossStage = preload("stage.gd")
const Place = preload("view/place.gd")
const BossLog = preload("boss_log.gd")
const BossPilot = preload("pilot.gd")
const Shared = preload("../whitebox_room/view/pond.gd")
const Mirror = preload("../morning_room/view/mirror.gd")

var place: Place
## 每名玩家脚下的石面比水面高多少，走上走下时慢慢变。
var _raised: Array[float] = []


func _make_parts() -> void:
	super._make_parts()
	play_log.free()
	play_log = BossLog.new()


func _build_place() -> void:
	var duel := "qingtuan"
	for option in _options():
		if option.begins_with("foe="):
			duel = option.trim_prefix("foe=")
	BossStage.new().build(session, duel)
	place = Place.new()
	add_child(place)
	place.setup()
	if duel == "qingtuan":
		place.seat_boss(BossStage.DUELS[duel], session.battle)
	Shared.water = place.pond


func _make_pilots(count: int) -> Array[Pilot]:
	var out: Array[Pilot] = []
	for i in count:
		out.append(BossPilot.new())
	return out


func _exit_tree() -> void:
	if place != null and Shared.water == place.pond:
		Shared.water = null
	super._exit_tree()


func _begin(options: PackedStringArray) -> void:
	# 伤害数字是给玩家看的，不进倒影。
	for label: Label3D in effects.find_children("*", "Label3D", true, false):
		label.layers = Mirror.REAL
	if not live:
		return
	add_child(play_log)
	play_log.open(self, options, session.battle.rng.seed)
	if not "cold" in options:
		set_physics_process(false)
		camera.advance(DT)
		_present_place()
		var crossing := Crossing.new()
		crossing.least_seconds = 0.0
		crossing.curtain = Cover.new()
		add_child(crossing)
		crossing.add_child(crossing.curtain)
		var warm := WarmUp.new(self)
		await crossing.run(warm.jobs(self, session.battle.fighters[0].global_position, exhibits(warm), warm.finish))
		play_log.crossing(crossing.report, warm.times)
		crossing.queue_free()
		set_physics_process(true)
	play_log.begin()


## 开打前要给显卡先看一遍的东西：武器、敌人、弹丸，还有这间房自己的水和石头。
func exhibits(warm: WarmUp) -> Array[Array]:
	var sources: Array = [WEAPONS, Items.ALL, Items.DUMMY]
	for battle_room in session.rooms:
		sources.append(battle_room.waves)
	var out := warm.gather(sources)
	out.append_array(warm.from_scene(place))
	return out


func _present_place() -> void:
	_raised.resize(actors.size())
	for slot in actors.size():
		_raised[slot] = move_toward(_raised[slot], BossStage.footing(session.battle.fighters[slot].global_position), DT * 1.6)
		actors[slot].position.y += _raised[slot]
	place.present(session, foe_views, camera, camera.mix, DT)


## 这里不摆木桩。
func _keep_dummy() -> void:
	pass


func _dummy_at() -> Vector3:
	return BossStage.EXIT + Vector3(-2.6, 0, 0)
