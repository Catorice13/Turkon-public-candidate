extends RefCounted
## 踩在粘脚的东西上走路的脚感。人身后像拖着一小根有弹性的丝：
## 走得越远拉得越紧、越走不动，拉满以后在后面拖着；一松开方向，人当场停住，再被丝往回扯一小段。
## 只管脚感，在不在上面由 battle.goo_at 说了算。参数都在 GooDef 的 Feel 里。

const GooDef = preload("data/goo_def.gd")

## 从丝粘住的地方到人，长度为米。
var strand := Vector3.ZERO
## 已经往回扯了几步。0 是还没松手。
var _pulled := 0


## 脚离开了，或者人冲刺、倒地，丝就断了。
func loose() -> void:
	strand = Vector3.ZERO
	_pulled = 0


## 现在走路速度乘多少。
func pace(goo: GooDef) -> float:
	return lerpf(goo.slow, goo.heavy, clampf(strand.length() / goo.stretch, 0.0, 1.0))


## 自己走了这么远，丝跟着拉长。往回扯到一半又走起来的，从剩下的那截接着拉。
func drag(motion: Vector3, goo: GooDef) -> void:
	if _pulled > 0:
		strand *= 1.0 - _share(_pulled, goo)
		_pulled = 0
	strand = (strand + motion).limit_length(goo.stretch)


## 松开方向以后，这一步要被扯回去多少。慢慢起、慢慢停，不会一下弹开。
func snap_back(goo: GooDef) -> Vector3:
	if strand == Vector3.ZERO:
		return Vector3.ZERO
	var before := _share(_pulled, goo)
	_pulled += 1
	var step := -strand * goo.recoil / goo.stretch * (_share(_pulled, goo) - before)
	if _pulled >= goo.recoil_ticks:
		loose()
	return step


static func _share(ticks: int, goo: GooDef) -> float:
	return smoothstep(0.0, 1.0, float(ticks) / goo.recoil_ticks)
