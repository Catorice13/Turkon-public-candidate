extends RefCounted
const ID := "baoyu_zhe"
const COOLDOWN_SECONDS := 3.0
var room: Node3D
var ready_at := 0.0
var consumed_events := {}
func setup(arena: Node3D) -> void:
	room=arena
func observe(event: Dictionary) -> void:
	if event.kind!="dodge_started" or not room.inventory.has(ID):return
	if consumed_events.has(event.id):return
	consumed_events[event.id]=true
	var now: float=event.world/60.0
	if now+0.000001<ready_at or str(event.weapon).is_empty():return
	ready_at=now+COOLDOWN_SECONDS
	var snapshot: Dictionary=event.snapshot.duplicate(true)
	snapshot.merge({"faction":"player","speed_mps":5.8,"action":event.action,"strike":0,"source":"corn","source_weapon_instance_id":event.weapon,"weapon":event.weapon,"original_source":"dodge:Traveler:%d"%event.id,"attack_source_key":"food_projectile","source_key":"dodge","parent_event_id":event.id,"root_event_id":event.id},true)
	var activation: Dictionary=room.log_event("rule",snapshot.merged({"rule":ID,"parent":event.id,"cooldown_s":COOLDOWN_SECONDS}))
	snapshot.parent_event_id=activation.id
	room.corn.launch(room.hero,room.hero.position,room.dash_dir,5,true,snapshot)
func remaining() -> float:
	return maxf(0.,ready_at-room.world_tick/60.0)
