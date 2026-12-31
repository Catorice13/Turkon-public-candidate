class_name SurgeDef
extends Resource
## 三连怒涛：横贯全场的浪，每次前后紧挨 layers 层，每层留一个缺口。时间单位为 60 Hz 物理步，长度为米。
## 只靠冲刺过不去靠的是两件事：两层隔 layer_ticks 步，落在“冲刺无敌已过、下一次还没好”的空档里；
## 迎着冲也不行，两层的距离加浪厚加身子，要大于一次冲刺的 2.75 米加这段时间浪自己走的路。改这几个数要重跑 sushi_test 的 surge 一段。

## 一共来几次，每次隔多久。
@export var count := 3
@export var every_ticks := 190
## 第一次从第几步开始画预警，画多久才放浪。
@export var first_tick := 34
@export var warn_ticks := 56
@export_group("Layers")
@export var layers := 2
@export var layer_ticks := 31
@export var speed := 7.0
## 一层浪有多厚。
@export var band := 0.6
@export_group("Gap")
## 缺口多宽，第二层的缺口比第一层往旁边挪多少。第一层的首领宽一些。
@export var gap_width := 3.4
@export var shift := 0.7
## 缺口离人横着多远。太近就不用走，太远走不到。
@export var aside := Vector2(2.2, 3.8)
@export_group("Hit")
@export var damage := 15.0
@export var knockback := 0.5
@export var safe_ticks := -1
@export_group("Dive")
## 最后一次站在浪尖上，浪从人身上过去多远以后俯冲。
@export var past := 1.2
