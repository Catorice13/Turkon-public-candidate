extends Node3D
## 飘起来的伤害数字和短词，循环使用。只读战斗事件，与命中同一步出现。
## 武器伤害是墨色大字、白边；道具触发的伤害是青色小字，排在右侧。
## 暴击是更大的琥珀金字，带一个“!”；红色只留给自己受伤。

enum Look { WEAPON, TRIGGER, HURT, GOLD, HEAL, WORD, PLATE, CRIT, FROST, BURN, MOULD, FROST_CRIT, BURN_CRIT, MOULD_CRIT }

const Fighter = preload("res://combat/fighter.gd")
const MAX_LABELS := 96
## 同一个目标同一步里，每种颜色最多分几行，再多就加进最后一行。
const ROWS := 3
## 前后几步的数字轮流错开。左右和高低一起错，免得两个 5 并排看成 55。
const SIDEWAYS := [0.0, 0.50, 0.25]
const LIFT := [0.0, 0.10, 0.20]
## 共用一条血的两个身体挨得比 CLOSE 米还近时，数字各往自己那边挪 APART 米，不叠在一起。
const CLOSE := 1.8
const APART := 0.62
const INK := Color("22343a")
## 颜色、描边、字号、停留秒数。
const STYLES := {
	Look.WEAPON: [INK, Color("fffaf0"), 54, 0.60],
	Look.TRIGGER: [Color("3fd9c8"), INK, 36, 0.60],
	Look.HURT: [Color("ff6a4d"), INK, 50, 0.75],
	Look.GOLD: [Color("ffcf3d"), Color("5b3a08"), 46, 1.20],
	Look.HEAL: [Color("8fe07a"), INK, 42, 0.90],
	Look.WORD: [Color("d6f0ff"), INK, 44, 0.90],
	# 打在饼盾上，不是打在身上：锅盔手里的那块，或玩家身上的护盾。
	Look.PLATE: [Color("d9a14c"), Color("4a2e12"), 38, 0.55],
	Look.CRIT: [Color("ffb429"), Color("3a1d08"), 80, 0.80],
	# 冻伤、燃烧、中毒每跳的小字，谁身上都用自己那一色，靠左一排，比道具的字还小。
	Look.FROST: [Color("dcebf0"), Color("3b5d70"), 31, 0.55],
	Look.BURN: [Color("f0a257"), Color("56230f"), 31, 0.55],
	Look.MOULD: [Color("a5cbb0"), Color("1e423a"), 31, 0.55],
	# 天赋“恨”让它们暴击的那一跳：还是自己那一色，更亮、大一倍，停得也久一点。
	Look.FROST_CRIT: [Color("f4fbfd"), Color("2c5878"), 60, 0.80],
	Look.BURN_CRIT: [Color("ffbe74"), Color("6e260c"), 60, 0.80],
	Look.MOULD_CRIT: [Color("c6ecce"), Color("123c33"), 60, 0.80],
}
## 每种状态：什么颜色，从多高的地方飘起来。霜在脚边，火在上沿，霉在身上。
const AILS := {&"frostbite": [Look.FROST, 0.62], &"burn": [Look.BURN, 1.42], &"poison": [Look.MOULD, 1.02]}
const FIERCE := {Look.FROST: Look.FROST_CRIT, Look.BURN: Look.BURN_CRIT, Look.MOULD: Look.MOULD_CRIT}

var _labels: Array[Label3D] = []
var _from := PackedVector3Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _next := 0
## 这一步里 [目标, 颜色] → [行数, 最后一行的序号, 最后一行的数值]
var _rows := {}
var _turn := 0


func _init() -> void:
	for i in MAX_LABELS:
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.shaded = false
		label.pixel_size = 0.0062
		label.outline_size = 12
		label.render_priority = 4
		label.outline_render_priority = 3
		label.visible = false
		add_child(label)
		_labels.append(label)
	_from.resize(MAX_LABELS)
	_age.resize(MAX_LABELS)
	_life.resize(MAX_LABELS)


func damage(e: Dictionary) -> void:
	if e.target is Fighter:
		# 护盾挡下的和真正扣掉的分开写。
		if e.get("soaked", 0.0) > 0.0:
			_count(e, Look.PLATE, e.soaked)
		if e.lost > 0.0:
			_count(e, Look.HURT, e.lost)
	elif e.has("plate"):
		_count(e, Look.PLATE, e.amount)
	elif e.get("crit", false):
		_count(e, Look.CRIT, e.amount)
	else:
		_count(e, Look.WEAPON if e.by == &"" else Look.TRIGGER, e.amount)


## 状态跳的伤。玩家的先扣护盾，挡下的照旧写成护盾那种字。
func bite(e: Dictionary) -> void:
	var style: Array = AILS.get(e.status, [Look.MOULD, 1.0])
	var at: Vector3 = e.at + _right() * (-0.52 + _apart(e.target, _right())) + Vector3.UP * (style[1] + LIFT[_turn % LIFT.size()])
	var amount: float = e.amount
	if e.target is Fighter:
		if e.get("soaked", 0.0) > 0.0:
			_count(e, Look.PLATE, e.soaked)
		amount = e.get("lost", 0.0)
	if amount > 0.0:
		var crit: bool = e.get("crit", false)
		_put(at + Vector3.UP * (0.16 if crit else 0.0), str(roundi(amount)) + ("!" if crit else ""), FIERCE[style[0]] if crit else style[0])


func _count(e: Dictionary, look: Look, amount: float) -> void:
	var tail := "!" if e.get("crit", false) else ""
	var key := [e.target, look]
	var row: Array = _rows.get(key, [0, -1, 0.0])
	if row[0] >= ROWS:
		row[2] += amount
		_labels[row[1]].text = str(roundi(row[2])) + tail
		_rows[key] = row
		return
	var right := _right()
	var at: Vector3 = e.at + Vector3.UP * ((1.72 if look == Look.CRIT else 1.45) + 0.33 * row[0])
	var aside: float = SIDEWAYS[_turn % SIDEWAYS.size()]
	at += right * ((0.42 + aside if look == Look.TRIGGER or (look == Look.PLATE and e.target is Fighter) else -aside) + _apart(e.target, right)) + Vector3.UP * LIFT[_turn % LIFT.size()]
	row = [row[0] + 1, _put(at, str(roundi(amount)) + tail, look), amount]
	_rows[key] = row


## 共用一条血的两个身体挨在一起，就各往各的那边让：在左边的往左，在右边的往右；叠在一起的按先后分。
static func _apart(target: Node3D, right: Vector3) -> float:
	if not "vitals" in target or target.vitals.bodies.size() < 2:
		return 0.0
	var bodies: Array = target.vitals.bodies
	var mine: int = bodies.find(target)
	var other: Node3D = bodies[1 if mine == 0 else 0]
	var away := target.global_position - other.global_position
	if away.length() > CLOSE:
		return 0.0
	var side := away.dot(right)
	return APART * (signf(side) if absf(side) > 0.2 else (-1.0 if mine == 0 else 1.0))


func word(at: Vector3, text: String, look: Look) -> void:
	var key := [Vector3i(at * 4.0), look]
	var row: Array = _rows.get(key, [0, -1, 0.0])
	_put(at + Vector3.UP * (1.75 + 0.3 * row[0]), text, look)
	_rows[key] = [row[0] + 1, -1, 0.0]


func _right() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_basis.x if camera != null else Vector3.RIGHT


## 只交换空闲标签。保留环形槽位、同一步合并行和仍在飘的数字。
func _reuse(i: int, text: String, style: Array) -> bool:
	if _labels[i].visible:
		return false
	for j in MAX_LABELS:
		var other := _labels[j]
		if other.visible or other.text != text or other.font_size != style[2]:
			continue
		if other.modulate != style[0] or other.outline_modulate != style[1]:
			continue
		_labels[j] = _labels[i]
		_labels[i] = other
		return true
	return false


## 备用的用完就盖掉最早的一个。
func _put(at: Vector3, text: String, look: Look) -> int:
	var i := _next
	_next = (_next + 1) % MAX_LABELS
	var style: Array = STYLES[look]
	if not _reuse(i, text, style):
		var label := _labels[i]
		label.text = text
		label.modulate = style[0]
		label.outline_modulate = style[1]
		label.font_size = style[2]
	_labels[i].visible = true
	_from[i] = at
	_age[i] = 0.0
	_life[i] = style[3]
	return i


## 预热用：每种字号把会用到的字先画一遍。
func show_off(at: Vector3) -> void:
	for look: Look in STYLES:
		_put(at + Vector3.UP * (0.6 + 0.2 * look), "0123456789+!金完美闪避破韧盾碎", look)


func rest() -> void:
	for label in _labels:
		label.visible = false


func present(delta: float) -> void:
	if not _rows.is_empty():
		_turn += 1
		_rows.clear()
	for i in MAX_LABELS:
		if not _labels[i].visible:
			continue
		var t := _age[i] / _life[i]
		if t >= 1.0:
			_labels[i].visible = false
			continue
		# 先弹一下，往上飘，最后缩小消失。不改透明度，免得每帧重做字形。
		var size := lerpf(1.35, 1.0, minf(t / 0.14, 1.0)) * minf((1.0 - t) / 0.22, 1.0)
		_labels[i].position = _from[i] + Vector3.UP * 0.55 * (1.0 - pow(1.0 - t, 2.0))
		_labels[i].scale = Vector3.ONE * maxf(size, 0.01)
		_age[i] += delta
