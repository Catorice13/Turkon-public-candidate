class_name WeaponDef
extends Resource
## 武器静态定义。运行时状态见 weapon_instance.gd。

const RecipeDef = preload("recipe_def.gd")

@export var id: StringName
@export var label := ""
## 道具倍率的标尺，独立于招式、蓄力和调味料。
@export var base_damage := 0.0
## 只用于道具触发规则区分近战与远程。
@export_enum("melee", "ranged") var attack_source := "melee"
@export var recipe: RecipeDef
## 调味料槽，从第一段连招起一槽管一段，数字是换上的招式乘几倍。
## 有几个数就有几个槽，要比连招段数少，剩下的是收尾段。
@export var slot_power: Array[float] = [1.0, 1.25, 1.6]
@export_group("Look")
@export var look: StringName
@export var length := 1.3


func slots() -> int:
	return slot_power.size()
