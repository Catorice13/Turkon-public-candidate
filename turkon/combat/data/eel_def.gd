class_name EelDef
extends "sushi_def.gd"
## 鳗鱼寿司的数。招式时间线在 attacks 和 ultimate 里。时间单位为 60 Hz 物理步，长度为米。

const SurgeDef = preload("surge_def.gd")

@export_group("Charge")
## 第二次冲锋用的招，前摇短一些。
@export var charge_again: ActionDef
@export var charges := 2
@export var charge_from := 5.0
@export var charge_top := 17.0
@export var charge_ramp := 34
## 前摇走到几成就不再转向。
@export_range(0.1, 1.0, 0.05) var charge_lock := 0.7
## 越过瞄准的地方多远才停，一次最多冲多远。前面不够停就翻板。
@export var charge_past := 2.8
@export var charge_most := 15.0
## 踩到果汁以后快多少、多滑多远。
@export var slick := 1.3
@export var slick_extra := 3.0

@export_group("Belt")
## 借浪跳劈前沿传送带滑多快；掀浪前赶路多快。
@export var belt_speed := 8.0
@export var rush_speed := 17.0

@export_group("Surge")
@export var surge: SurgeDef
## 浪过以后从浪尖上扑下来的那一招。
@export var dive: ActionDef
