class_name FloorTheme
extends Resource
## 一个主题提供的全部内容：敌人安排、摆设和外观。换主题只换这一份数据，生成器和规则不用改。

const EncounterDef = preload("encounter_def.gd")
const PropDef = preload("prop_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")

@export var id: StringName
@export var label := ""
@export var encounters: Array[EncounterDef] = []
@export var boss_encounters: Array[EncounterDef] = []
## 休息处的木桩。
@export var dummy: FoeDef

@export_group("Props")
@export var props: Array[PropDef] = []
## 每间战斗房摆几件，首领房另算。
@export var fight_props := Vector2i(2, 4)
@export var boss_props := Vector2i(0, 2)

@export_group("Look")
## 搭外观的脚本，要继承 res://floors/scenery.gd。空着时只有规则没有画面，供无画面测试使用。
@export var scenery: Script
