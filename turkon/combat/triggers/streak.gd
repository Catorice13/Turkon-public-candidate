extends RefCounted
## 一把武器的一条连续记录。所有“连续……”类规则都读它，不各记各的。

## 常用间隔 3 秒，要容得下 1.5–3 秒的蓄力。
const GAP := 180

var count := 0
var began := 0
var last := 0


func add(tick: int) -> void:
	if tick - last > GAP:
		count = 0
	if count == 0:
		began = tick
	count += 1
	last = tick


func live(tick: int) -> int:
	return count if tick - last <= GAP else 0


func snap() -> void:
	count = 0
