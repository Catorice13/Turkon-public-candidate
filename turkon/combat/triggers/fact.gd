extends RefCounted
## 一件已经成立的事。只在有人听时才创建，填好以后不再修改。

const Deed = preload("deed.gd")

var kind: StringName
var slot := -1
var tick := 0
## 见 tags.gd。
var tags := 0
var weapon := 0
var base_damage := 0.0
var target: Node3D
## 目标当时的状态，之后目标怎么变都不影响本次判断。
var target_marks := 0
var amount := 0.0
var at := Vector3.ZERO
## 自己做的动作朝哪边。发生以后人会继续往前走，不能拿位置倒推方向。
var way := Vector3.ZERO
## 事情发生时的连续次数、已持续步数，以及这段连续从哪一步开始。
var run := 0
var run_ticks := 0
var run_began := 0
## 由哪一次触发（Firing）引起。空表示玩家直接做的。
var cause: RefCounted
var deed: Deed
## 打的是木桩，或由打木桩引起。带得走的好处一律不给。
var practice := false
