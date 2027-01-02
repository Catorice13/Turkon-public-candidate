extends RefCounted
## 把战斗声和音乐压进水里：给每条通向总线的声道临时加一道低通，演完原样拿走。
## 道具自己的声音那一条不压。只记自己加上去的，别的效果一个不碰，所以什么时候中断都能复原。

const CLEAR := 20500.0
const DEEP := 300.0
## 压到底时再小几分贝。
const QUIET := -7.0

## 不压的那一条。
var spare: StringName
var _on: Array[Array] = []


## 压几成，0 是完全不压，同时把加上去的都拿走。
func press(amount: float) -> void:
	if amount <= 0.0:
		release()
		return
	if _on.is_empty():
		for i in range(1, AudioServer.bus_count):
			if AudioServer.get_bus_send(i) != &"Master" or AudioServer.get_bus_name(i) == spare:
				continue
			var low := AudioEffectLowPassFilter.new()
			low.resonance = 0.35
			low.db = AudioEffectFilter.FILTER_12DB
			var soft := AudioEffectAmplify.new()
			AudioServer.add_bus_effect(i, low)
			AudioServer.add_bus_effect(i, soft)
			_on.append([AudioServer.get_bus_name(i), low, soft])
	# 按倍数走，听起来才是均匀沉下去的。
	var cut := CLEAR * pow(DEEP / CLEAR, clampf(amount, 0.0, 1.0))
	for row in _on:
		row[1].cutoff_hz = cut
		row[2].volume_db = QUIET * clampf(amount, 0.0, 1.0)


func release() -> void:
	for row in _on:
		var bus := AudioServer.get_bus_index(row[0])
		if bus < 0:
			continue
		for k in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
			if AudioServer.get_bus_effect(bus, k) in [row[1], row[2]]:
				AudioServer.remove_bus_effect(bus, k)
	_on.clear()


func pressed() -> bool:
	return not _on.is_empty()
