class_name SeasoningCell
extends Resource
## “一种酱配一种武器”的一格：换掉哪一段动作、带什么附带效果。
## 加一格只需要新建一份这样的数据，再挂到那种酱的 cells 里。

const ActionDef = preload("action_def.gd")
const TriggerRule = preload("../triggers/trigger_rule.gd")
const WeaponDef = preload("weapon_def.gd")

## 配哪种武器，对应 WeaponDef.id。
@export var weapon: StringName
## 替换掉所在槽的那一段。留空则不换。
@export var action: ActionDef
## 附带效果，对这把武器的所有攻击生效。收尾段必定触发，不用另填。
@export var rules: Array[TriggerRule] = []
## 给玩家核对用的说明：这一段做什么，附带什么。
@export_multiline var action_hint := ""
@export_multiline var perk_hint := ""

@export_group("Stacks")
## 连续打中敌人的出手每次攒一层，最多几层。0 表示不攒。收尾段按满层算。
@export var stack_max := 0
## 每层加快多少攻击速度，0.05 即 5%。
@export var stack_speed := 0.0
## 攒满以后，这一段改成这个动作，提交时把层数用光。
@export var full_action: ActionDef

@export_group("Form")
## 换形态：整把武器改用另一套模型、基础招式、蓄力和技能。
## 其他槽的酱仍各自替换自己那一段。两种酱都会换形态时，只认最靠前的槽。
@export var form: WeaponDef
