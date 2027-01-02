extends "foe_sound.gd"
## 早市六件道具和首批天赋自己的声音：取文件、发声位、声像、避让都用 foe_sound.gd 那一套，只是另占一组位子和一条声道，
## 双生花演出时把别的声音压进水里，这一条不压。文件由 production/audio/source/item_foley.py 做。
## 复活那几条由 view/twin/rebirth.gd 按步数点名，花开由 view/lilies.gd 点名，其余看规则事件。

const SPACED := {"guard_hit": 5, "crit_bite": 7, "egg_knock": 4, "petal_hit": 4, "lily_open": 4, "roll_whip": 6, "glaze_hit": 5, "coin_extra": 5}
const RANKS := {"guard_break": 3, "rise_drop": 3, "rise_under": 3, "rise_touch": 3, "rise_turn": 3, "rise_bloom": 3, "rise_land": 3, "wave_sweet": 3, "wave_salty": 3, "guard_full": 1, "spring_bloom": 3, "glaze_break": 3, "glaze_full": 1, "coin_rain": 1, "crit_bite": 1, "petal_hit": 1, "roll_whip": 1}

const DU := &"talent/du"

var _fury := {}
## 谁正靠天赋“休”回血。
var _resting := {}
## 双生花还在外面走的那几道浪。
var _waves := {}


func _folders() -> Array:
	return ["../audio/exports/items"]


func _held_notes() -> Array:
	return []


func _rank(key: String) -> int:
	return RANKS.get(key, 0)


func _gap(key: String) -> int:
	return SPACED.get(key, GAP)


## 双生花和魔法花点名用。
func call_out(key: StringName, at: Vector3) -> void:
	play(key, at)


func hush() -> void:
	super()
	_fury.clear()
	_resting.clear()
	_waves.clear()


func _happen(e: Dictionary) -> void:
	match e.kind:
		&"wheel":
			play("roll_whip", e.at)
		&"guard_hit":
			if e.bloom:
				play("spring_bloom", e.fighter.global_position)
			else:
				_guarded(e.fighter, e.source, e.broken or (e.source == DU and e.gone))
		&"status_bite":
			if e.target is Fighter and e.soaked > 0.0 and e.target.shield <= 0.0 and not e.get("bloom", false):
				_guarded(e.target, e.target.shields.struck.source, true)
		&"guard_full":
			play("glaze_full" if e.source == DU else "guard_full", e.fighter.global_position)
		&"lucky_coin":
			play("coin_extra", e.at)
		&"gold":
			if e.get("endowed", false):
				play("coin_rain", e.at)
		&"primed":
			play("egg_primed", e.fighter.global_position)
		&"wall_bounce":
			play("egg_knock", e.at)
		&"wave":
			if e.wave.def.id == &"twin_sweet":
				_waves[e.wave.id] = true
				play("wave_sweet", e.wave.at)
			elif e.wave.def.id == &"twin_salty":
				_waves[e.wave.id] = true
				later(maxi(e.wave.wait, 1), "wave_salty", e.wave.at)
		&"hit":
			if not e.dealt or e.target is Fighter:
				return
			if _waves.has(e.get("wave", 0)):
				play("petal_hit", e.at)
			elif e.get("crit", false) and e.get("owner") is Fighter and e.owner.battle.triggers.held(e.owner.slot, &"jaws") != null:
				play("crit_bite", e.at)


## 青瓷的归“杜”，别的都是锅盔护罩。
func _guarded(fighter: Fighter, source: StringName, gone: bool) -> void:
	play(("glaze_" if source == DU else "guard_") + ("break" if gone else "hit"), fighter.global_position)


## 三角冠和“休”没有规则事件，看血量掉过哪条线、是不是刚开始回。
func _watch(battle: Battle) -> void:
	for fighter in battle.fighters:
		var held: RefCounted = battle.triggers.held(fighter.slot, &"crown")
		var level := 0
		if held != null and fighter.alive():
			for line: float in held.rule.hp_below:
				level += 1 if fighter.hp / fighter.max_hp < line else 0
		if level > _fury.get(fighter, 0):
			play("crown_form", fighter.global_position, 3.0 * (level - 1))
		_fury[fighter] = level
		if fighter.recovering and not _resting.get(fighter, false):
			play("rest_warm", fighter.global_position)
		_resting[fighter] = fighter.recovering
