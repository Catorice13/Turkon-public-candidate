extends "foe_sound.gd"
## 五种状态的声音：挂上时一声，跳伤时轻轻一声。取文件、发声位、声像、避让都用 foe_sound.gd 那一套，另占一组位子。
## 一大群敌人一起跳伤只合成一声，位置取离听的人最近的那个，人多时大一点点；连着响会越来越轻，不叠成一片。
## 文件由 production/audio/source/status_foley.py 做。新加一种状态：往 ON、BITE 里各添一行，文件放进同一个文件夹。

const ON := {&"freeze": "freeze_on", &"frostbite": "frost_on", &"burn": "burn_on", &"poison": "poison_on", &"nausea": "nausea_on"}
const BITE := {&"frostbite": "frost_bite", &"burn": "burn_bite", &"poison": "poison_bite"}
## 同一种跳伤隔这么多步才再响一声，挂上的那声隔多少步。
const BITE_GAP := 9
const ON_GAP := 12
## 每响一次轻多少，每步缓回来多少，最多轻多少。分贝。
const TIRE := 1.4
const REST := 0.035
const TIRED := 6.0
## 一起挂上时只响最要紧的那种：冻结盖过冻伤，反胃盖过它带着的中毒。
const OVER := {&"frostbite": &"freeze", &"poison": &"nausea"}

var _weary := {}


func _folders() -> Array:
	return ["../audio/exports/status"]


func _held_notes() -> Array:
	return []


func _rank(key: String) -> int:
	return 1 if key.ends_with("_on") else 0


func _gap(key: String) -> int:
	return ON_GAP if key.ends_with("_on") else BITE_GAP


func hush() -> void:
	super()
	_weary.clear()


func _happen(_e: Dictionary) -> void:
	pass


func _watch(battle: Battle) -> void:
	for key: String in _weary.keys():
		_weary[key] = maxf(_weary[key] - REST, 0.0)
	# 声音名 → [几个, 最近的在哪, 有多远]
	var on := {}
	var bites := {}
	var fresh := {}
	for e: Dictionary in battle.events:
		if e.kind == &"status_on" and e.fresh:
			fresh[[e.target, e.status]] = true
	for e: Dictionary in battle.events:
		if e.kind == &"status_on" and e.fresh and ON.has(e.status) and not fresh.has([e.target, OVER.get(e.status, &"")]) and not (e.status == &"frostbite" and _iced(e.target)):
			_gather(on, ON[e.status], e.at)
		elif e.kind == &"status_bite" and BITE.has(e.status):
			_gather(bites, BITE[e.status], e.at)
	for key: String in on:
		play(key, on[key][1], _more(on[key][0]))
	for key: String in bites:
		if play(key, bites[key][1], _more(bites[key][0]) - _weary.get(key, 0.0)):
			_weary[key] = minf(_weary.get(key, 0.0) + TIRE, TIRED)


## 敌人冻住要到下一步才记下来，冻伤却是当步就有，所以直接看它是不是已经冻上了。
static func _iced(target: Variant) -> bool:
	return is_instance_valid(target) and target is Foe and target.frozen > 0


func _gather(into: Dictionary, key: String, at: Vector3) -> void:
	var row: Array = into.get_or_add(key, [0, at, INF])
	row[0] += 1
	if _away(at) < row[2]:
		row[1] = at
		row[2] = _away(at)


## 一起响的有几个，就大一点点，封顶 4 分贝。
static func _more(count: int) -> float:
	return minf(2.0 * log(count) / log(2.0), 4.0)
