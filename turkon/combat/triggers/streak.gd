extends RefCounted
## 一把武器的一条连续记录。所有“连续……”类规则都读它，不各记各的。

## 常用间隔 3 秒，要容得下 1.5–3 秒的蓄力。
const GAP := 180

var count := 0
## 打中敌人的出手次数，一次出手只算一回。可乐这类“越打越快”靠它攒层，用掉就清零。
var landed := 0
var began := 0
var last := 0


func add(tick: int) -> void:
	if tick - last > GAP:
		snap()
	if count == 0:
		began = tick
	count += 1
	last = tick


func live(tick: int) -> int:
	return count if tick - last <= GAP else 0


func layers(tick: int) -> int:
	return landed if tick - last <= GAP else 0


func snap() -> void:
	count = 0
	landed = 0
