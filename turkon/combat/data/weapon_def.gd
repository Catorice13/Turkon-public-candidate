class_name WeaponDef
extends Resource
## 武器静态定义。运行时状态见 weapon_instance.gd。

const RecipeDef = preload("recipe_def.gd")

@export var id: StringName
@export var label := ""
## 只用于道具触发规则区分近战与远程。
@export_enum("melee", "ranged") var attack_source := "melee"
@export var recipe: RecipeDef
@export_group("Look")
@export var look: StringName
@export var length := 1.3
