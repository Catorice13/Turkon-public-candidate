class_name EggDef
extends "foe_def.gd"
## 咕噜茶叶蛋的数。蓄力多久写在招式的 open_tick 里，最多滚多久是 close_tick，之后到 total_ticks 都在原地晕。

@export_group("Roll")
## 一秒滚几米。反弹之间不减速。
@export var roll_speed := 27.0
## 弹几次以后急刹。
@export var bounces := 3
## 急刹时每步剩下几成速度；慢到 calm_speed 以下就不再伤人，原地晕住。
@export_range(0.5, 0.99, 0.01) var brake := 0.87
@export var calm_speed := 2.4
