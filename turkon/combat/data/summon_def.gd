class_name SummonDef
extends Resource
## 叫几只小的出来。时间单位为 60 Hz 物理步，长度为米。

@export var foe: Resource
## 一次叫几只；场上最多几只，每多一名玩家再多几只。
@export_range(1, 12) var count := 3
@export_range(1, 30) var limit := 4
@export var limit_each := 1
## 从离玩家多远的地方冒出来。
@export var near := Vector2(3.0, 4.5)
## 冒出来之前多久，水面先有动静。
@export var warn_ticks := 30
