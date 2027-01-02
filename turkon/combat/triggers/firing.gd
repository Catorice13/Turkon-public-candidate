extends RefCounted
## 一条规则的一次触发。它报告的事、发出的飞行物都指回这里，连锁来源由此自动继承。

const Holder = preload("holder.gd")
const Fact = preload("fact.gd")
const Edge = preload("../edge.gd")

var holder: Holder
## 引起它的那件事。
var fact: Fact
## 还能不能引出别的触发。同一次主动行为里只有第一次能。
var chains := true
## 由奖励引起：之后的事不再触发任何东西，包括奖励。
var paid := false
## 触发那一刻，拿着道具的人有哪些加成。这次触发造成的伤害都按它算。
var edge: Edge


func _init(from: Holder, why: Fact, may_chain: bool, reward: bool) -> void:
	holder = from
	fact = why
	chains = may_chain
	paid = reward
