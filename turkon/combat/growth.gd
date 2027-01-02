extends RefCounted
## 天赋“长”：把一招连同它打出的弹一起放大，存成副本，原来的资源不动。
## 判定、武器模型、挥砍特效和弹的样子读的都是出手时的这一份，所以一定一样大，不用各放大各的。
## 放大的是范围和粗细；伤害、速度、飞多远、走多远都不变。光束只变粗，不变长。

const ActionDef = preload("data/action_def.gd")
const StrikeDef = preload("data/strike_def.gd")
const ShotDef = preload("data/shot_def.gd")

## 原来那份 → {倍数: 放大的副本}。同一招同一个倍数只做一次。
static var _made := {}


static func action(plain: ActionDef, size: float) -> ActionDef:
	if size == 1.0 or plain == null:
		return plain
	var sizes: Dictionary = _made.get_or_add(plain, {})
	if not sizes.has(size):
		var big: ActionDef = plain.duplicate()
		big.plain = plain
		big.size = size
		var strikes: Array[StrikeDef] = []
		for strike in plain.strikes:
			strikes.append(_strike(strike, size))
		big.strikes = strikes
		sizes[size] = big
	return sizes[size]


static func shot(plain: ShotDef, size: float) -> ShotDef:
	if size == 1.0 or plain == null:
		return plain
	var sizes: Dictionary = _made.get_or_add(plain, {})
	if not sizes.has(size):
		var big: ShotDef = plain.duplicate()
		big.plain = plain
		big.size = size
		for what: StringName in [&"radius", &"span", &"blast_radius", &"trail_radius"]:
			big.set(what, plain.get(what) * size)
		big.burst_shot = shot(plain.burst_shot, size)
		big.back_shot = shot(plain.back_shot, size)
		sizes[size] = big
	return sizes[size]


static func _strike(plain: StrikeDef, size: float) -> StrikeDef:
	var big: StrikeDef = plain.duplicate()
	for what: StringName in [&"reach", &"width", &"head_width", &"head_length", &"forward_offset"]:
		big.set(what, plain.get(what) * size)
	big.shot = shot(plain.shot, size)
	big.back_shot = shot(plain.back_shot, size)
	if plain.beam != null:
		big.beam = plain.beam.duplicate()
		big.beam.radius *= size
	return big
