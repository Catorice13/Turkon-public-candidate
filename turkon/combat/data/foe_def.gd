class_name FoeDef
extends Resource
## 敌人静态定义。攻击与玩家共用 ActionDef。

const ActionDef = preload("action_def.gd")
const ShotDef = preload("shot_def.gd")

@export var id: StringName
@export var label := ""
@export_multiline var description := ""
@export_multiline var effect := ""
enum Rank { NORMAL, ELITE, BOSS }
@export var rank := Rank.NORMAL
@export var behavior: Script
@export var death_shot: ShotDef
@export_enum("brawler", "shooter") var role := "brawler"
@export var max_hp := 60.0
@export var speed := 2.0
@export var radius := 0.45
## 韧性耗尽时硬直并打断前摇。
@export var poise := 3.0
@export var weight := 1.0
@export var stagger_ticks := 24
@export var attacks: Array[ActionDef] = []
@export var attack_range := 1.6
@export var keep_range := Vector2(1.0, 1.6)
@export var rest_ticks := Vector2i(40, 80)
@export var look: StringName

@export_group("Dummy")
## 木桩：照常挨打、死亡、触发战斗效果，但不给任何带得走的好处，也不影响清场。
@export var practice := false
## 扎在原地，推不动也不会自己走。
@export var rooted := false
