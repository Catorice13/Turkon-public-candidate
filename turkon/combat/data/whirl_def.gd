class_name WhirlDef
extends Resource
## 越转越快、同时追着人走。时间单位为 60 Hz 物理步，长度为米，角度为度。

const GooDef = preload("goo_def.gd")

@export_group("Spin")
## 窗口打开时每秒转多少度，加速完以后每秒转多少度。
@export var spin_from := 60.0
@export var spin_to := 840.0
## 从慢到快用几步。
@export_range(1, 600) var ramp_ticks := 95
## 窗口关上之前，用几步刹住。
@export_range(1, 120) var brake_ticks := 24

@export_group("Chase")
## 追人最快每秒几米。要比玩家走路快，比跑起来慢。
@export_range(0.0, 10.0, 0.1) var chase_speed := 3.8
## 从站住到追到最快用几步。
@export_range(1, 300) var chase_ramp_ticks := 30
## 每秒能把速度改变多少（米/秒）。越小惯性越大，急转弯越容易甩开它。
@export_range(0.5, 60.0, 0.5) var chase_grip := 5.0
## 追的是他多少步以前站的地方。
@export_range(0, 60) var lag_ticks := 12

@export_group("Goo")
## 开转时往人要逃的那边丢一块粘脚的东西，转完就化掉。空着就不丢。
@export var goo: GooDef
