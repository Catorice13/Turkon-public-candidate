extends RefCounted
## 一枚已经发出的飞行物（Effect Instance），出手之后与武器当前状态无关。

const ShotDef = preload("data/shot_def.gd")
const Deed = preload("triggers/deed.gd")
const Firing = preload("triggers/firing.gd")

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
var at := Vector3.ZERO
var flight := Vector3.ZERO
var life := 0
var power := 1.0
var returned := false
var over := false


func _init(definition: ShotDef) -> void:
	id = _next_id
	_next_id += 1
	def = definition
	life = def.life_ticks
