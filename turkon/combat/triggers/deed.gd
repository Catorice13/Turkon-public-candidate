extends RefCounted
## 一次主动行为的账本。它引出的全部命中和触发共用这一本，用完随之释放。

## 道具 → 已经触发几次。
var fired := {}
## 这次出手打出的命中带什么标签、来自哪把武器。
var tags := 0
var weapon := 0
## 武器本身碰到过敌人或子弹。
var touched := false
## 武器本身打中过敌人。一次出手不管打中几颗、几个，只算一回。
var landed := false
## 收尾段：这把武器上各种酱的附带效果必定触发。
var peak := false
## 已经替它掷过一次骰子的规则，见 trigger_rule.gd 的 once。
var rolled := {}
## 等着裹在这次出手第一枚飞行物上的酱（Firing）。
var coats: Array[RefCounted] = []


func _init(marks := 0, from_weapon := 0) -> void:
	tags = marks
	weapon = from_weapon
