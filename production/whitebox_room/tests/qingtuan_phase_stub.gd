extends "res://combat/foes/qingtuan.gd"
## 只给测试用：生命第一次打空时换一条血，留在场上。

var _changed := false


func gives_in() -> bool:
	if _changed:
		return true
	_changed = true
	hp = def.max_hp
	return false
