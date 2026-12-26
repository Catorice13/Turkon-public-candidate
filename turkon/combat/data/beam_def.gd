class_name BeamDef
extends Resource
## 一种持续光束的静态定义，敌我共用。打击窗口开着时一直存在，被墙和障碍物挡住。

@export var id: StringName
@export var look: StringName = &"cola"
@export_range(0.5, 30.0, 0.1) var length := 6.0
## 光束半径。
@export_range(0.02, 2.0, 0.01) var radius := 0.3
## 每隔多少步结算一次伤害。
@export_range(1, 120) var every_ticks := 6
## 每次结算的伤害、削韧和推力。
@export var damage := 6.0
@export var poise := 0.5
@export var knockback := 0.05
## 出手期间还能转多快，度每秒。0 表示锁死方向。
@export var turn_deg := 0.0
