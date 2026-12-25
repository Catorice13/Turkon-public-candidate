class_name RecipeDef
extends Resource
## 一套完整的 AttackRecipe：连招、蓄力和配方主动技能。近战与远程共用。

const ActionDef = preload("action_def.gd")

@export var id: StringName
@export var label := ""
@export var combo: Array[ActionDef] = []
## 松手到连招归零的步数。
@export var combo_reset_ticks := 42

@export_group("Charge")
@export var charge: ActionDef
## 按住超过这一步转入蓄力；更早松手就是轻击。
@export var hold_tick := 7
@export var charge_min_ticks := 14
@export var charge_full_ticks := 40
@export var charge_move := 0.5
@export var charge_power := 1.8

@export_group("Skill")
@export var skill: ActionDef
@export var skill_cooldown_ticks := 300
