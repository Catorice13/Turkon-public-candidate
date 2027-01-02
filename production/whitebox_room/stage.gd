extends RefCounted
## 白盒场地：一条走廊，两侧各一间战斗房，两扇门几乎相对，方便测试多人同时进不同房间。
## 只在这里写布局，规则全部来自正式工程。

const Session = preload("res://rooms/floor_session.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const BUN = preload("res://combat/content/bun.tres")
const JIAO = preload("res://combat/content/jiao.tres")
const DUELS := {
	"bun": BUN, "jiao": JIAO,
	"milk": preload("res://combat/content/milk.tres"),
	"soy": preload("res://combat/content/soy.tres"),
	"stick": preload("res://combat/content/stick.tres"),
	"lasagna": preload("res://combat/content/lasagna.tres"),
	"ice": preload("res://combat/content/ice.tres"),
	"chocolate": preload("res://combat/content/chocolate.tres"),
	"tea": preload("res://combat/content/tea.tres"),
	"egg": preload("res://combat/content/egg.tres"),
	"guokui": preload("res://combat/content/guokui.tres"),
	"douhua": preload("res://combat/content/douhua.tres"),
	"roujiamo": preload("res://combat/content/roujiamo.tres"),
	"chunjuan": preload("res://combat/content/chunjuan.tres"),
	"tangsanjiao": preload("res://combat/content/tangsanjiao.tres"),
	"qingtuan": preload("res://combat/content/qingtuan.tres"),
	"qingtuan2": preload("res://combat/content/qingtuan_bowl.tres"),
}
## 泗寿司这一场：四只算一个首领。北房换成回转寿司店，见 ../sushi_shop/：靠墙一整圈台桌，四角圆弧，
## 走得到的地方仍是 24×20 米，和首领房一样大；没有南房。
const SUSHI := preload("res://combat/content/sushi/sushi.tres")
const SushiArena = preload("../sushi_shop/arena.gd")
const SUSHI_NORTH := [Vector2(-14.2, -27.8), Vector2(14.2, -27.8), Vector2(14.2, -3.4), Vector2(-14.2, -3.4)]
const THICK := 0.4
const TALL := 3.0
const DOOR := 3.2

const NORTH := [Vector2(-12, -23.4), Vector2(12, -23.4), Vector2(12, -3.4), Vector2(-12, -3.4)]
## 南房是 L 形，用来验证不规则房间。
const SOUTH := [Vector2(-12, 3.4), Vector2(12, 3.4), Vector2(12, 16.4), Vector2(4, 16.4), Vector2(4, 23.4), Vector2(-12, 23.4)]
const HALL := [Vector2(-18, -3.0), Vector2(18, -3.0), Vector2(18, 3.0), Vector2(-18, 3.0)]
const NORTH_DOOR := Vector3(-3, 0, -3.2)
const SOUTH_DOOR := Vector3(3, 0, 3.2)
## 摊台：中心、尺寸、转角。能挡弹幕，也能绕着走。
const STALLS := [
	[Vector3(-6.0, 0, -13.5), Vector3(3.2, 0.95, 1.1), 0.0], [Vector3(5.5, 0, -10.5), Vector3(1.1, 0.95, 3.0), 0.0],
	[Vector3(3.0, 0, -18.0), Vector3(3.4, 0.95, 1.1), 0.35], [Vector3(-5.5, 0, 11.0), Vector3(1.1, 0.95, 3.2), 0.0],
	[Vector3(5.5, 0, 9.5), Vector3(3.0, 0.95, 1.1), -0.3], [Vector3(-4.0, 0, 18.5), Vector3(3.0, 0.95, 1.1), 0.0]]

## 这次实际摆出来的摊台。首领要大范围跳压，它的对练房不摆。
var stalls: Array = STALLS
## 供画面使用的墙段：起点、终点、是否远侧高墙。
var walls: Array[Array] = []
## 启动参数，泗寿司从里面读出场顺序。搭房间以前给；首领房也接着这份搭，所以不加在 build 的参数里。
var options := PackedStringArray()


func build(session: Session, duel := "") -> void:
	session.start_points = [Vector3(-13, 0, 0.6), Vector3(-14, 0, -0.8), Vector3(-15.2, 0, 0.8), Vector3(-16, 0, -0.6)] as Array[Vector3]
	if duel == "sushi":
		_sushi(session)
		return
	var north := _room(session, &"north", NORTH, NORTH_DOOR, Vector3.FORWARD)
	north.waves = [[BUN, BUN, JIAO], [BUN, BUN, JIAO, JIAO]] as Array[Array]
	var south := _room(session, &"south", SOUTH, SOUTH_DOOR, Vector3.BACK)
	south.waves = [[JIAO, JIAO], [BUN, BUN, BUN, JIAO]] as Array[Array]
	if DUELS.has(duel):
		for room in [north, south]:
			room.waves = [[DUELS[duel]]] as Array[Array]
		if DUELS[duel].rank == DUELS[duel].Rank.BOSS:
			stalls = []
		for i in session.start_points.size():
			session.start_points[i] += Vector3(10, 0, -1)
	_ring(session, NORTH, [NORTH_DOOR], true)
	_ring(session, SOUTH, [SOUTH_DOOR], false)
	_ring(session, HALL, [NORTH_DOOR, SOUTH_DOOR], false)
	for stall in stalls:
		_box(session, stall[0] + Vector3.UP * stall[1].y * 0.5, stall[1], stall[2])


func _sushi(session: Session) -> void:
	stalls = []
	for i in session.start_points.size():
		session.start_points[i] += Vector3(10, 0, -1)
	var arena := SushiArena.new()
	arena.id = &"north"
	arena.waves = [[party(options)]] as Array[Array]
	session.add_room(arena)
	arena.lay(PackedVector2Array(SUSHI_NORTH), SUSHI, NORTH_DOOR, DOOR + 0.4)
	arena.add_door(NORTH_DOOR, Vector3.FORWARD, DOOR, TALL, THICK)
	# 外墙照圆角折着砌，画面里不单独画，台桌外沿就贴着它。
	var corner: float = SUSHI.corner + SUSHI.counter_inset
	_ring(session, Array(SushiArena.Counter.rounded(PackedVector2Array(SUSHI_NORTH), corner, 6)), [NORTH_DOOR], true)
	walls.clear()
	_ring(session, HALL, [NORTH_DOOR], false)


## 试招用的几种开法：order=mango,roe 指定出场顺序，没写到的随机排在后面；last=eel 只上这一只，直接从狂暴开始；
## 再加 ult，第一招就是绝技。都不写就是正式那一场。改的是一份抄件，按 R 重来也照样有效。
static func party(asked: PackedStringArray) -> Resource:
	var def := SUSHI.duplicate()
	for option in asked:
		if option.begins_with("order=") or option.begins_with("last="):
			var line: Array[StringName] = []
			for word in option.get_slice("=", 1).split(",", false):
				line.append(StringName(word.trim_suffix("_sushi") + "_sushi"))
			def.order = line
			def.only_last = option.begins_with("last=") and not line.is_empty()
	def.ultimate_first = "ult" in asked and def.only_last
	return def


func _room(session: Session, id: StringName, outline: Array, door: Vector3, inward: Vector3) -> BattleRoom:
	var room := BattleRoom.new()
	room.id = id
	room.floor_shape = PackedVector2Array(outline)
	session.add_room(room)
	room.add_door(door, inward, DOOR, TALL, THICK)
	return room


## 沿轮廓砌墙，遇到门就断开。
func _ring(session: Session, outline: Array, doors: Array, far_high: bool) -> void:
	for i in outline.size():
		var a := Vector3(outline[i].x, 0, outline[i].y)
		var next: Vector2 = outline[(i + 1) % outline.size()]
		var b := Vector3(next.x, 0, next.y)
		var along := a.direction_to(b)
		var length := a.distance_to(b)
		# 轮廓顺时针（从上往下看），外侧法线在行进方向左手边。
		var outward := Vector3.UP.cross(along)
		var cuts: Array[Vector2] = [Vector2(-THICK, length + THICK)]
		for door: Vector3 in doors:
			var t := (door - a).dot(along)
			if absf((door - a).dot(outward)) < 0.6 and t > 0.0 and t < length:
				var rest := cuts.pop_back() as Vector2
				cuts.append(Vector2(rest.x, t - DOOR * 0.5))
				cuts.append(Vector2(t + DOOR * 0.5, rest.y))
		for cut in cuts:
			var from := a + along * cut.x + outward * THICK * 0.5
			var to := a + along * cut.y + outward * THICK * 0.5
			var mid := (from + to) * 0.5 + Vector3.UP * TALL * 0.5
			_box(session, mid, Vector3(from.distance_to(to), TALL, THICK), atan2(-along.z, along.x))
			var far := outward.dot(Vector3(-0.669, 0, -0.743)) > 0.3
			walls.append([from, to, far and far_high])


func _box(session: Session, at: Vector3, size: Vector3, turn: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	session.add_child(body)
	body.transform = Transform3D(Basis(Vector3.UP, turn), at)
