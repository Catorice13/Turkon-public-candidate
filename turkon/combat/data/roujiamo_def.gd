class_name RoujiamoDef
extends "foe_def.gd"
## 潜水肉夹馍的数。潜跃的时间线写在招式里：出手那一步是冲出水面，之前有 lurk_ticks 步停在水下张嘴。

@export_group("Dive")
## 从起跳到整个身子没进水里。
@export var hop_ticks := 30
## 在水下一秒游几米，一秒最多转多少弧度。对不准的时候会慢下来。
@export var swim_speed := 3.75
@export var swim_turn := 2.3
## 最少、最多游多久。场上只剩它一只时最多用 alone_ticks。
@export var least_ticks := 140
@export var swim_ticks := 272
@export var alone_ticks := 192
## 还没游够就追到了，先绕着人转，离人多远。
@export var circle := 1.5
## 离目标多近算游到脚下。
@export var arrive := 0.45
## 头顶站不下人的时候，最多往旁边挪多远，挪得多快。
@export var shift_far := 7.0
@export var shift_speed := 9.0
## 停下、张嘴、亮红圈，到冲出水面。
@export var lurk_ticks := 24

@export_group("Leap")
## 冲出水面以后：到最高点合嘴、在最高点停一下、落地、翻过身来各是第几步，都从出手那一步数。
@export var snap_tick := 11
@export var hang_ticks := 7
@export var land_tick := 34
@export var flop_ticks := 90
## 跳到多高。只影响画面，判定不分高度。
@export var leap_height := 3.1

@export_group("Shore")
## 多近才会扑上去咬。
@export var bite_range := 2.6
## 潜过一次以后，没咬过人就得在岸上待这么久才能再潜。
@export var dry_ticks := 240
## 两口之间一秒最多转多少弧度。
@export var bite_turn := 4.4
