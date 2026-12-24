extends Node3D

const Item: Dictionary = preload("res://dough/food.rolling_dough.json").data
const Visual = preload("res://dough/drop_visual.gd")
const Impact = preload("res://impact.gd")
const Source := "dough_drop"

var room: Node3D
var drops: Array[Dictionary] = []
var last_melee_hit_id := 0
var guaranteed_preview := false

func observe(hit: Dictionary) -> void:
	if hit.kind != "hit" or hit.get("faction", "player") != "player":
		return
	if hit.get("source") != "melee" or hit.get("attack_source_key") != "melee":
		return
	if str(hit.get("source_weapon_instance_id", "")).is_empty() or not room.inventory.has(Item.id):
		return
	if room.result != "battle" or hit.id <= last_melee_hit_id:
		return
	var target := room.get_node_or_null(NodePath(str(hit.target))) as Node3D
	if not room.targetable(target):
		return
	last_melee_hit_id = int(hit.id)
	if not guaranteed_preview and room.food_rng.randf() >= float(Item.chance):
		return

	var point := target.position.slide(Vector3.UP)
	var effect_id: int = room.next_id()
	var context := {
		"source": Source, "rule": Item.id, "faction": "player",
		"action": hit.action, "strike": hit.strike, "weapon": hit.weapon,
		"source_weapon_instance_id": hit.source_weapon_instance_id,
		"base": hit.base, "original_source": hit.original_source, "root_event_id": hit.id,
		"attack_source_key": "food_area", "direct_source": "%s:%d" % [Source, effect_id],
		"created_by_effect_id": effect_id, "impact_level": Impact.Level.LIGHT,
	}
	var activation: Dictionary = room.log_event("rule", context.merged({"parent": hit.id, "parent_event_id": hit.id}))
	var spawn: Dictionary = room.log_event("dough_spawn", context.merged({
		"parent": activation.id, "parent_event_id": activation.id,
		"origin": [point.x, point.y, point.z], "radius_m": Item.radius_m,
	}))
	var visual := Visual.new()
	add_child(visual)
	visual.position = point
	visual.setup(Item.radius_m, room.look_rng.randi())
	drops.append({"point": point, "context": context, "spawn_id": spawn.id, "spawn_tick": room.world_tick,
		"age": 0., "landed": false, "visual": visual})

func advance(dt: float) -> void:
	# The logical timer owns the contact frame. Expanding powder is a visual after-effect.
	for drop in drops.duplicate():
		if room.world_tick == drop.spawn_tick:
			continue
		drop.age += dt
		var impact_age := float(drop.age) - float(Item.fall_seconds)
		if impact_age < -.000001:
			drop.visual.fall(float(drop.age) / float(Item.fall_seconds))
			continue
		if not drop.landed:
			drop.landed = true
			land(drop)
		drop.visual.scatter(maxf(0., impact_age), room.camera)
		if impact_age >= Visual.POWDER_SECONDS:
			drop.visual.queue_free()
			drops.erase(drop)

func land(drop: Dictionary) -> void:
	var context: Dictionary = drop.context
	var point: Vector3 = drop.point
	var contact: Dictionary = room.log_event("dough_landed", context.merged({
		"parent": drop.spawn_id, "parent_event_id": drop.spawn_id,
		"origin": [point.x, point.y, point.z], "radius_m": Item.radius_m,
	}))
	room.sound("heavy_hit", -21., .76)
	if room.result != "battle":
		return
	var amount := roundi(float(context.base) * float(Item.base_multiplier))
	for target in room.targets:
		if not room.targetable(target):
			continue
		var delta: Vector3 = (target.position - point).slide(Vector3.UP)
		if delta.length_squared() > float(Item.radius_m) ** 2 + .000001:
			continue
		if delta.length_squared() > .000001 and not room.segment_wall(point, target.position).is_empty():
			continue
		var axis: Vector3 = delta.normalized() if delta.length_squared() > .000001 else -target.facing
		var fields := context.merged({"target": target.name, "incoming": [axis.x, 0., axis.z]})
		var hit: Dictionary = room.log_event("hit", fields.merged({"parent": contact.id, "parent_event_id": contact.id}))
		room.log_event("damage", fields.merged({"parent": hit.id, "parent_event_id": hit.id, "amount": amount}))
