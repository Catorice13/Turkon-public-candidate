class_name EelDef
extends "sushi_def.gd"
## 鳗鱼寿司的数。招式时间线在 attacks 和 ultimate 里。时间单位为 60 Hz 物理步，长度为米。

const SurgeDef = preload("surge_def.gd")
const ShockwaveDef = preload("shockwave_def.gd")

@export_group("Charge")
## 第二次冲锋用的招，前摇短一些。
@export var charge_again: ActionDef
@export var charges := 2
@export var charge_from := 5.0
@export var charge_top := 17.0
@export var charge_ramp := 34
## 前摇走到几成就不再转向。
@export_range(0.1, 1.0, 0.05) var charge_lock := 0.7
## 第二次紧接着第一次：刹住以后只滑这么几步就掉头，头 again_aim 步转过来认准人，之后不再转向，从 again_from 起步。
## 冲刺躲过第一次的人，第二次撞到面前时离上次起冲大约 48～61 步，下一次冲刺刚好。站着不动、顺着原方向跑都会挨。
## 横着走开躲得掉。改这几个数要重跑 sushi_test 的 eel。
@export var again_skid := 1
@export var again_from := 15.0
@export var again_aim := 2
## 停下来的地方离场边不到这么远，就刹不住，会撞上场边翻板。
@export var charge_brake := 2.0
## 越过瞄准的地方多远才停，一次最多冲多远。
@export var charge_past := 0.8
@export var charge_most := 15.0
## 踩到果汁以后快多少、多滑多远。
@export var slick := 1.3
@export var slick_extra := 3.0

@export_group("Belt")
## 借浪跳劈前沿传送带滑多快；掀浪前赶路多快。
@export var belt_speed := 8.0
@export var rush_speed := 17.0

@export_group("Ride Wave")
## 坐在传送带上时：朝场里推出 crescents 片月牙浪，相邻两片错开 crescent_step 度，浪和浪之间是空当。
@export var crescent: ShockwaveDef
@export var crescents := 5
@export var crescent_step := 38.0

@export_group("Surge")
@export var surge: SurgeDef
## 浪过以后从浪尖上扑下来的那一招。
@export var dive: ActionDef
