extends RefCounted
## 一枚已经发出的飞行物（Effect Instance），出手之后与武器当前状态无关。

const ShotDef = preload("data/shot_def.gd")
const Deed = preload("triggers/deed.gd")
const Firing = preload("triggers/firing.gd")
const Edge = preload("edge.gd")

static var _next_id := 1

var id := 0
var def: ShotDef
var team: StringName
var owner: Node3D
var action_id := 0
var weapon_id := 0
var source: StringName = &"ranged"
## 武器打出的记在那次出手的账上；道具发出的记在 cause 名下，爆开的子弹丸照样继承。
var deed: Deed
var cause: Firing
## 出手那一刻的加成快照。道具发出的没有，看 cause 的。
var edge: Edge
## 裹着酱：落点按这次触发炸开。
var coat: Firing
## 还能穿过几个目标（-1 不限）、撞墙折回几次、弹向下一个敌人几次。定义是共用的，扣只扣在这里。
var pierce := 0
var bounce := 0
var chain := 0
## 出手时额外拿到的（穿透, 反弹）。画面靠它认出强化过的弹，自爆弹把它传给炸出来的小弹。
var gift := Vector2i.ZERO
## 这一段直线里已经打过的目标，每个只打一次；撞墙折回来算新的一段。从背后喷出的也不会回头打原来那个。
var struck: Array[Node3D] = []
## 已经穿过几个目标。
var passed := 0
var at := Vector3.ZERO
var flight := Vector3.ZERO
var life := 0
var power := 1.0
var returned := false
var over := false
var warning := 0
var landing := Vector3.ZERO
var start := Vector3.ZERO
## 出手的人反胃，这颗弹偏了多少弧度。落点和路线另外算好的弹，靠它把整条路一起偏过去。
var veer := 0.0
## 单体高抛弹。目标失效后只落地，不改为范围爆炸。
var locked: Node3D


func height() -> float:
	if def.arc_height <= 0.0:
		return 0.72
	var t := 1.0 - float(life) / def.life_ticks
	return lerpf(1.35, def.radius, t) + 4.0 * t * (1.0 - t) * def.arc_height


func _init(definition: ShotDef) -> void:
	id = _next_id
	_next_id += 1
	def = definition
	life = def.life_ticks
	warning = def.charge_ticks
	if not def.self_destructs():
		pierce = def.pierce
		chain = def.enemy_chain
	if def.bursts() != ShotDef.Blast.ON_END:
		bounce = def.wall_bounce


## 多穿几个、多撞几次墙。一炸就没了的弹自己用不上，只记着。
func empower(extra: Vector2i) -> void:
	gift += extra
	if not def.self_destructs() and pierce >= 0:
		pierce += extra.x
	if def.bursts() != ShotDef.Blast.ON_END:
		bounce += extra.y
