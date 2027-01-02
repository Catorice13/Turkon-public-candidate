extends RefCounted
## 出手那一刻的加成快照。这一招的挥砍、已经飞出去的弹都只认它，之后血量和加成再变都不影响。

## 公式里的 A：武器面板基础伤害。
var base := 0.0
## 公式里的 B：加在基础伤害上的固定数。
var add := 0.0
## 公式里的 D，分四类，用的时候把沾边的几类相加。0.2 就是 +20%。
var all := 0.0
var weapon := 0.0
var item := 0.0
var shot := 0.0
var crit_chance := 0.0
## 公式里的 H，只在暴击时乘。
var crit_damage := 1.0
## 公式里的 E。
var flat := 0.0
## 公式里的 F，敌人那边的增伤减伤另外乘。
var final := 1.0


## A + B。道具写“主武器基础伤害的几成”，说的就是它。
func might() -> float:
	return base + add


## 招式上写的是绝对伤害，乘上这个就等于把 B 补进去。没有面板伤害的武器补不进去。
func lift() -> float:
	return might() / base if base > 0.0 else 1.0
