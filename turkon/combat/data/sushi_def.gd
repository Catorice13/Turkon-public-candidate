class_name SushiDef
extends "foe_def.gd"
## 四只寿司共用的数。各自的招另写在自己的定义里。

@export_group("Sushi")
## 掉料以后坐在地上发懵多久。
@export var bare_ticks := 210
## 平时坐在海苔滑板上，彼此至少隔开多远。
@export var elbow := 3.6
## 坐在传送带上放的那一招，和放出去以后过多久才轮到下一只。
@export var ride: ActionDef
@export var ride_wait := 50
