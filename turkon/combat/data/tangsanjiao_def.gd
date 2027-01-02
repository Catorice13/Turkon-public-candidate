class_name TangsanjiaoDef
extends "foe_def.gd"
## 烫嘴糖三角的数。鼓气多久是招式的 open_tick，每隔 every_ticks 步左右角各喷一团，共 pairs 对。

@export_group("Pincer")
@export var pairs := 3
## 出手前这么多步，把合拢的地方定死。
@export var lock_ticks := 9
## 糖团一秒飞几米，在路上最少、最多多少步。
@export var flow := 8.8
@export var flight_ticks := Vector2i(34, 66)
## 弧线往外鼓多少：离人多远乘这个数，夹在 bulge 里。
@export var bulge_share := 0.45
@export var bulge := Vector2(1.6, 3.2)
## 靠着栏杆时最少鼓多少，离栏杆留多宽。
@export var bulge_least := 0.15
@export var rail_gap := 0.34
## 左右两个角在身子的哪里：往旁边、往前多少米。
@export var corner := Vector2(0.58, 0.16)
