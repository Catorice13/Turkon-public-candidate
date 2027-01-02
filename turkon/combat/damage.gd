extends RefCounted
## 伤害公式，全工程只写在这里：[((A + B) × C) × D × H + E] × F，乘完再四舍五入一次。
## 招式和弹上现在写的是绝对伤害，把它当作 A × C，所以 (A + B) × C = 原值 × (A + B) ÷ A。
## 各符号的意思见 edge.gd。只有 battle.gd 的 deal() 调用这里。

const Edge = preload("edge.gd")


## 武器直接打出的一段。flying 是飞行物，包括它的爆炸和炸出来的小弹。taken 是敌人这时承受几成。
static func weapon(raw: float, edge: Edge, flying: bool, crit: bool, taken: float) -> float:
	var more := 1.0 + edge.all + edge.weapon + (edge.shot if flying else 0.0)
	return _solve(raw * edge.lift(), more, edge.crit_damage if crit else 1.0, edge.flat, edge.final * taken)


## 道具或酱的附带效果。按基础伤害几成算的，送进来之前已经用了 A + B。不吃武器伤害和固定附加。
static func item(raw: float, edge: Edge, crit: bool, taken: float) -> float:
	return _solve(raw, 1.0 + edge.all + edge.item, edge.crit_damage if crit else 1.0, 0.0, edge.final * taken)


## 场地机关之类，谁的加成都不吃。
static func bare(raw: float, taken: float) -> float:
	return _solve(raw, 1.0, 1.0, 0.0, taken)


static func _solve(scaled: float, more: float, crit: float, flat: float, final: float) -> float:
	var sum := (scaled * more * crit + flat) * final
	# 加一点点，免得 6.5 存成 6.4999999 被舍掉。
	return maxf(roundf(sum + 1e-6), 1.0) if sum > 0.0 else 0.0
