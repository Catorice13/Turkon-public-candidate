extends RefCounted
const ID := "baoli_zha"
static var recipe: Dictionary = preload("res://stick/food.baoli_zha.json").data
var room: Node3D
var ready_tick := 0
var last_event := -1

func observe(event: Dictionary) -> void:
	if event.kind != "damage" or event.get("faction") != "enemy" or event.get("target") != "Traveler": return
	if event.id <= last_event: return
	last_event = event.id
	if event.amount <= 0. or not room.inventory.has(ID) or event.world < ready_tick: return
	if room.player_hp<=0 or room.result!="battle": return
	if room.food_rng.randf() >= recipe.chance: return
	ready_tick = event.world+roundi(recipe.cooldown_seconds*60.)
	var source: Dictionary = room.weapon_source(event.id,"damage_taken")
	source.merge({"action":0,"strike":0,"faction":"player","source":ID,"rule":ID,
		"attack_source_key":"food_area","source_weapon_instance_id":source.weapon,
		"original_source":event.original_source,"parent_event_id":event.id,"parent":event.id,
		"root_event_id":event.get("root_event_id",event.id),"parent_effect_id":event.get("created_by_effect_id",0),"amount":source.base*recipe.base_multiplier},true)
	var activated: Dictionary = room.log_event("rule",source)
	source.parent_event_id = activated.id
	source.parent = activated.id
	room.oil.launch(room.hero,room.hero.position,recipe,true,source)
