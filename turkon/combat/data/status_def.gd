class_name StatusDef
extends Resource
## 一种状态的全部数值。敌人和玩家用同一份，五种都放在 content/statuses/。
## 怎么计时、怎么叠在 ../statuses.gd，怎么挂上、怎么扣血在 ../battle.gd 的“状态”一节。

@export var id: StringName
@export var label := ""
@export_multiline var description := ""

@export_group("Time")
## 施加一次维持多久。
@export var ticks := 240
## 精英和玩家身上另算多久。0 是和普通敌人一样。
@export var elite_ticks := 0
@export var crew_ticks := 0
## 重新施加时，把剩下的时间和新的时间加起来。不勾就是刷新成新的时间。
@export var adds := false
## 勾了 adds 的：总长最多加到多久。没勾的：从挂上算起，一直刷新最多能连着多久。都是施加一次的几倍，0 是不限。
@export var most_times := 0.0
## 结束以后，这么久之内不能再挂上。
@export var guard_ticks := 0

@export_group("Bite")
## 几步跳一次伤害。0 是不伤人。
@export var every_ticks := 0
## 每跳是施加者主武器基础伤害的几成。
@export var bite := 0.0
## 没有施加者，或施加者是敌人时，每跳扣多少血。
@export var crew_bite := 0.0
## 对首领打几折。
@export_range(0.0, 1.0, 0.05) var boss_bite := 1.0
## 每跳等差递减，最后一跳降到 1。
@export var fades := false

@export_group("Body")
## 完全动不了。
@export var stops := false
## 时钟走多快，1 是平常。分普通和精英、首领、玩家。
@export_range(0.1, 1.0, 0.01) var pace := 1.0
@export_range(0.1, 1.0, 0.01) var boss_pace := 1.0
@export_range(0.1, 1.0, 0.01) var crew_pace := 1.0
## 射出去的弹最多偏多少度，左右各算各的。后一个是多人时。
@export var stray_deg := 0.0
@export var stray_party_deg := 0.0

@export_group("Who")
## 挂上这种时，一定同时挂上这几种。各算各的时间、各看各的免疫。
@export var brings: Array[StringName] = []
## 首领天生免疫。别的敌人免疫哪几种写在 foe_def.gd 的 immune。
@export var spares_boss := false


## 一共占多久：精英、玩家各有各的。
func ticks_on(elite: bool, crew: bool) -> int:
	if crew and crew_ticks > 0:
		return crew_ticks
	return elite_ticks if elite and elite_ticks > 0 else ticks
