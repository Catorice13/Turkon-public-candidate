class_name ShotDef
extends Resource
## 一种飞行物的静态定义。时间单位均为 60 Hz 物理步。

@export var id: StringName
@export var look: StringName = &"kernel"
@export_range(0.5, 30.0, 0.1) var speed := 12.0
@export_range(0.02, 1.0, 0.01) var radius := 0.12
@export_range(1, 600) var life_ticks := 45
@export var damage := 5.0
@export var poise := 0.5
@export var knockback := 0.05
## 大弹不会被轻击切碎，只能在反击时机里拍回。
@export var big := false

@export_group("Burst")
## 结束（命中、撞墙或到时）时的爆开范围；0 表示不爆开。
@export var blast_radius := 0.0
@export var blast_damage := 0.0
@export var blast_poise := 0.0
@export var burst_count := 0
@export var burst_shot: ShotDef
