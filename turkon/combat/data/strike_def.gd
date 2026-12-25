class_name StrikeDef
extends Resource
## 攻击动作里的一次打击窗口（Strike）。判定只由这里的数据决定。

const ShotDef = preload("shot_def.gd")

enum Shape { ARC, LINE, RING, SHOT }

@export var shape := Shape.ARC
@export_range(0, 240) var open_tick := 7
@export_range(0, 240) var close_tick := 11
@export var damage := 10.0
@export var poise := 1.0
@export var knockback := 0.2
## 命中顿帧：只冻结出手者的攻击时钟，不影响其他玩家。
@export_range(0, 12) var hold_ticks := 2

@export_group("Reach")
@export var reach := 1.8
@export var width := 0.3
@export var arc_deg := 112.0
## 1 从右向左，-1 从左向右。
@export_enum("右起:1", "左起:-1") var side := 1
@export var forward_offset := 0.0

@export_group("Counter")
## 切碎扫到的小弹。
@export var cuts_shots := true
## 可拍回大弹的步数区间；x 小于 0 表示不能拍回。
@export var reflect_window := Vector2i(-1, -1)

@export_group("Shot")
@export var shot: ShotDef
@export var shot_count := 1
@export var spread_deg := 0.0
