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
@export var safe_ticks := -1
## 高抛弹只在落点结算；冲锋在原地预警后出发，不属于可格挡弹幕。
@export var arc_height := 0.0
@export var charge_ticks := 0
@export var trail_radius := 0.0
@export var trail_ticks := 0
@export var slide_speed := 1.0
## 还能穿过几个目标，-1 不限。每个目标只打一次。
@export_range(-1, 50) var pierce := 0
## 横着的宽度，像一道浪那样推过去。0 就是普通的一颗。
@export_range(0.0, 8.0, 0.1) var span := 0.0
## 碰到的敌人被带着一起走，1 表示跟浪一样快。越重的敌人越带不动。
@export_range(0.0, 1.5, 0.05) var carry := 0.0

## 从水道上空飞过去，不被水道挡下；墙、栏杆和摊位照样挡。
@export var over_water := false

@export_group("Burst")
## 结束（命中、撞墙或到时）时的爆开范围；0 表示不爆开。
@export var blast_radius := 0.0
@export var blast_damage := 0.0
@export var blast_poise := 0.0
@export var burst_count := 0
@export var burst_shot: ShotDef

@export_group("Back")
## 打中敌人后，从他背后朝外喷出的飞行物。不会再打到他自己。
@export var back_shot: ShotDef
@export var back_count := 0
@export var back_spread_deg := 60.0
