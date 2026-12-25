extends RefCounted
## 一次主动行为的账本。它引出的全部命中和触发共用这一本，用完随之释放。

## 道具 → 已经触发几次。
var fired := {}
## 这次出手打出的命中带什么标签、来自哪把武器。
var tags := 0
var weapon := 0
## 武器本身碰到过敌人或子弹。
var touched := false


func _init(marks := 0, from_weapon := 0) -> void:
	tags = marks
	weapon = from_weapon
