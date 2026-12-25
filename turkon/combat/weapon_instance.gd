extends RefCounted
## 局内某一把具体武器的运行时状态。

const WeaponDef = preload("data/weapon_def.gd")
const RecipeDef = preload("data/recipe_def.gd")

static var _next_id := 1

var id := 0
var def: WeaponDef
var combo_index := 0
var idle_ticks := 0
var skill_wait := 0
var actions_committed := 0


func _init(definition: WeaponDef) -> void:
	id = _next_id
	_next_id += 1
	def = definition


func recipe() -> RecipeDef:
	return def.recipe


## 冷却与连招保留时间始终推进，与是否手持无关。
func tick(attacking: bool) -> void:
	skill_wait = maxi(skill_wait - 1, 0)
	idle_ticks = 0 if attacking else idle_ticks + 1
	if idle_ticks > recipe().combo_reset_ticks:
		combo_index = 0


func commit_combo() -> void:
	combo_index = (combo_index + 1) % recipe().combo.size()
