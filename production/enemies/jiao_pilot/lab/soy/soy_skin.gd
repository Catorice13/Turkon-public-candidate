extends RefCounted
const ID := "soy_skin"
const Flight = preload("res://soy/flight.gd")
static var recipe: Dictionary = preload("res://soy/food.soy_skin.json").data
var room: Node3D
var seen := {}

func reset_dodge() -> void:
	seen.clear()

func observe(event: Dictionary) -> void:
	if event.kind != "enemy_evaded" or event.get("target") != "Traveler" or room.dash_ticks < 3 or not room.inventory.has(ID): return
	var key := [event.original_source,event.action]
	if seen.has(key): return
	seen[key] = true
	if room.food_rng.randf() >= recipe.chance: return
	var axis: Vector3 = room.dash_dir
	var origin: Vector3 = room.hero.position + axis*.24
	var reach := Flight.clear_travel(room,origin,axis,recipe.range_m,recipe.width_m)
	if reach < .05: return
	var source: Dictionary = room.weapon_source(event.id,"dodge_success")
	source.merge({"action":0,"strike":0,"faction":"player","source":ID,"rule":ID,
		"attack_source_key":"food_projectile","source_weapon_instance_id":source.weapon,
		"original_source":event.original_source,"parent_event_id":event.id,"parent":event.id,
		"root_event_id":event.get("root_event_id",event.id),"parent_effect_id":event.get("created_by_effect_id",0),
		"amount":source.base*recipe.multiplier},true)
	var activation: Dictionary = room.log_event("rule",source)
	source.parent_event_id = activation.id
	source.parent = activation.id
	room.soy_fx.launch(room.hero,origin,axis,reach,.64,recipe,true,source)
