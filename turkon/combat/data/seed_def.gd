class_name SeedDef
extends Resource
## 水镜花生：倒影先跟着一个人走，停住，顿一下，再从水里爆出来。时间单位为 60 Hz 物理步，长度为米。

## 跟着人走多久。红圈在这段时间里合拢，合拢那一刻停住。
@export_range(1, 300) var follow_ticks := 50
## 停住以后多久才爆。
@export_range(1, 300) var hold_ticks := 52
@export var radius := 0.95
@export var damage := 16.0
@export var knockback := 0.5
@export var safe_ticks := -1


func burst_tick() -> int:
	return follow_ticks + hold_ticks
