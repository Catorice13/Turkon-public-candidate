class_name ActionDef
extends Resource
## 一个完整攻击动作（Attack Action）。玩家的连招段、蓄力、技能和敌人的攻击共用这一格式。

const StrikeDef = preload("strike_def.gd")

@export var id: StringName
@export var label := ""
## 动作语义。角色各自决定怎样演，武器数据不关心角色是谁。
@export_enum("swing", "thrust", "slam", "spin", "fire", "lob") var gesture := "swing"
@export var strikes: Array[StrikeDef] = []

@export_group("Timeline")
@export_range(0, 240) var commit_tick := 7
@export_range(1, 1200) var total_ticks := 24
## 从这一步起，可接下一段。
@export_range(0, 300) var chain_tick := 17
## 提交之后，从这一步起可用闪避取消。
@export_range(0, 300) var cancel_tick := 12

@export_group("Motion")
@export var lunge := 0.16
@export var lunge_from := 5
@export var lunge_ticks := 5
@export_range(0.0, 1.0, 0.01) var move_windup := 0.8
@export_range(0.0, 1.0, 0.01) var move_active := 0.4
@export_range(0.0, 1.0, 0.01) var move_recover := 0.7


func first_open() -> int:
	return strikes[0].open_tick if not strikes.is_empty() else commit_tick


func last_close() -> int:
	return strikes[-1].close_tick if not strikes.is_empty() else commit_tick
