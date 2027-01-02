extends RefCounted
## 局内某一把具体武器的运行时状态。
## 装酱时把整套招式拼好一次：先换形态，再换各槽的那一段。战斗中只读不改。

const WeaponDef = preload("data/weapon_def.gd")
const RecipeDef = preload("data/recipe_def.gd")
const ActionDef = preload("data/action_def.gd")
const SeasoningDef = preload("data/seasoning_def.gd")
const SeasoningCell = preload("data/seasoning_cell.gd")

static var _next_id := 1

var id := 0
## 原本是哪种武器。酱按它找格子。
var base: WeaponDef
## 现在的样子。平时就是 base，酱换了形态就是另一把。
var def: WeaponDef
## 每个槽里装的酱，空槽是 null。
var sauces: Array[SeasoningDef] = []
var combo_index := 0
var idle_ticks := 0
var skill_wait := 0
## 这一次冷却一共多长，开始计的时候定下。
var skill_span := 0
var actions_committed := 0

var _recipe: RecipeDef
var _cells: Array[SeasoningCell] = []


func _init(definition: WeaponDef) -> void:
	id = _next_id
	_next_id += 1
	base = definition
	season([])


## 按槽位装上一组酱，拼出整套招式。规矩和附带效果由 pantry.gd 负责，别处不要直接调用。
func season(list: Array) -> void:
	sauces.assign(list)
	sauces.resize(base.slots())
	_cells.assign(sauces.map(func(sauce: SeasoningDef) -> SeasoningCell: return sauce.cell_for(base.id) if sauce != null else null))
	def = base
	for cell in _cells:
		if cell != null and cell.form != null:
			def = cell.form
			break
	_recipe = def.recipe
	if _cells.any(func(cell: SeasoningCell) -> bool: return cell != null and cell.action != null):
		_recipe = def.recipe.duplicate()
		_recipe.combo = def.recipe.combo.duplicate()
		for i in _cells.size():
			if _cells[i] != null and _cells[i].action != null:
				_recipe.combo[i] = _cells[i].action
	combo_index = 0


## 面板基础伤害。酱换出来的形态没写自己的，就按原来那把算。
func might() -> float:
	return def.base_damage if def.base_damage > 0.0 else base.base_damage


func recipe() -> RecipeDef:
	return _recipe


# --- 酱 -----------------------------------------------------------------

## 装着的各格，同一种酱只算一份。
func cells() -> Array[SeasoningCell]:
	var out: Array[SeasoningCell] = []
	for cell in _cells:
		if cell != null and cell not in out:
			out.append(cell)
	return out


## 某一段是不是被酱换过。
func replaced(step: int) -> bool:
	return step < _cells.size() and _cells[step] != null and _cells[step].action != null


func step_sauce(step: int) -> SeasoningDef:
	return sauces[step] if replaced(step) else null


func step_power(step: int) -> float:
	return base.slot_power[step] if replaced(step) else 1.0


## 没有槽的那几段是收尾段，各种酱的附带效果强化到最大。
func finishing(step: int) -> bool:
	return step >= base.slots()


## 攒满层数后，这一段是否改成更强的动作。
func brims(step: int, layers: int) -> bool:
	return replaced(step) and _cells[step].full_action != null and layers >= _cells[step].stack_max


## 某一段实际出什么招。
func step_action(step: int, layers: int) -> ActionDef:
	return _cells[step].full_action if brims(step, layers) else _recipe.combo[step]


## 攻击速度倍数。收尾段按满层算。
func rate(layers: int, peak: bool) -> float:
	var sum := 1.0
	for cell in cells():
		sum += cell.stack_speed * (cell.stack_max if peak else mini(layers, cell.stack_max))
	return sum


## 技能好了几成，1 是可以用了。
func skill_ready() -> float:
	return 1.0 - float(skill_wait) / maxi(skill_span, 1)


# --- 每步 ---------------------------------------------------------------

## 冷却与连招保留时间始终推进，与是否手持无关。
func tick(attacking: bool) -> void:
	skill_wait = maxi(skill_wait - 1, 0)
	idle_ticks = 0 if attacking else idle_ticks + 1
	if idle_ticks > recipe().combo_reset_ticks:
		combo_index = 0


func commit_combo() -> void:
	combo_index = (combo_index + 1) % recipe().combo.size()
