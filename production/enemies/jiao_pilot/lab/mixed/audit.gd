extends RefCounted
## Review driver. Controls the traveler only, never the residents' attack decisions.
const RESIDENTS := ["Bao", "Jiao", "Stick", "Soy", "Milk"]
const FOODS := ["rolling_dough", "baoyu_zhe", "baoli_zha", "soy_skin", "milk_ray"]
var checks := {}
var take := ""
var ticks := 0
var actors := {}
var pickups := {}
var clock := []
var records := []
var peak_warning := 0
var peak_danger := 0
var dual_beams := 0
var crowded_ticks := 0
var entries := 0
var cleared := 0
var seed_value := 28
const REVIEW := "res://../../mixed_pilot/review/"

func setup(room: Node3D, name: String) -> void:
	take = name
	var roster: Array = room.targets.map(func(actor): return str(actor.name))
	checks["five_residents"] = roster.size()==5 and RESIDENTS.all(func(key): return roster.has(key))
	if not checks.five_residents:
		print("Expected one of each resident, got ", roster)
		room.get_tree().quit(1)
		return
	# This seed includes the low-probability soy counter and dough drop.
	if take=="flour": seed_value=334
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): seed_value = int(arg.trim_prefix("--seed="))
		if arg=="--silhouette":
			var ink := StandardMaterial3D.new()
			ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			ink.albedo_color=Color("152725")
			for actor in room.targets+[room.rig]:
				for mesh in actor.model.find_children("*","MeshInstance3D",true,false):
					mesh.material_override=ink
			room.edges_on=false
	room.food_rng.seed=seed_value
	room.look_rng.seed=381
	room.fact_created.connect(observe)
	if take=="check": checks["no_auto_pickup"]=room.inventory.is_empty()

func observe(event: Dictionary) -> void:
	var side: String = event.get("faction","player")
	if event.kind=="room_entered": entries=event.enemies
	if event.kind=="room_cleared": cleared+=1
	if event.kind=="commit" and side=="enemy": actors[event.original_source] = ticks
	if event.kind=="rule" and event.has("rule"): pickups[event.rule]=ticks
	if event.kind not in ["enemy_windup","commit","enemy_landed","dodge_started","dough_landed","rule","damage","cancel","milk_prime","enemy_died","enemy_evaded","room_cleared","room_entered"] and not event.kind.ends_with("_spawn"): return
	if event.get("flow_damage",false): return
	records.append([ticks,event.kind,side,event.get("original_source",""),event.get("rule",event.get("attack",event.get("target","")))])

func before_tick(room: Node3D) -> void:
	ticks+=1
	if ticks==2 and not room.crowd: room.entry_held=true
	if ticks==4 and not room.crowd:
		checks["bridge_loadout"]=FOODS.all(func(key): return room.inventory.has(key))
	var nearest: Node3D
	for foe in room.targets:
		if foe.hp<=0: continue
		if nearest==null or foe.position.distance_to(room.hero.position)<nearest.position.distance_to(room.hero.position): nearest=foe
	if nearest: room.test_aim=room.hero.position.direction_to(nearest.position)
	if room.crowd:
		# Both takes use identical movement, no melee, and no forced attack timings.
		if ticks==43: room.move_override=Vector2.RIGHT; room.pending_dodge=true
		if ticks==48: room.move_override=Vector2.ZERO
		if ticks==114: room.move_override=Vector2.UP
		if ticks==151: room.move_override=Vector2.LEFT
		if ticks==212: room.move_override=Vector2.DOWN
		if ticks==242: room.pending_dodge=true
		if ticks==258: room.move_override=Vector2.RIGHT
		if ticks==297: room.move_override=Vector2.ZERO
	else:
		if ticks==26: room.move_override=Vector2(1,1)
		if ticks==109: room.move_override=Vector2.ZERO
		var dodge_tick := 128 if take=="flour" else 125
		if ticks in [dodge_tick,212,335,519]:
			room.move_override = {dodge_tick:Vector2.RIGHT,212:Vector2.UP,335:Vector2.DOWN,519:Vector2.LEFT}[ticks]
			room.pending_dodge = true
		if ticks in [149,231,363,537]: room.move_override=Vector2.ZERO
		if ticks>=100 and ticks%14==0 and nearest and room.result=="battle":
			room.pending_attack=true
		if ticks>=250 and room.dash_ticks==0 and nearest:
			var gap: Vector3 = (nearest.position-room.hero.position).rotated(Vector3.UP,-room.YAW)
			room.move_override=Vector2(gap.x,gap.z).normalized() if gap.length()>1.28 else Vector2.ZERO

func after_tick(room: Node3D) -> void:
	var warnings: Array = []
	var danger: Array = []
	for actor in room.targets:
		if actor.warning.is_visible_in_tree():
			warnings.append(str(actor.name))
			danger.append(str(actor.name))
	var enemy_ray: bool = room.milk_rays.rays.any(func(r): return not r.friendly)
	var player_ray: bool = room.milk_rays.rays.any(func(r): return r.friendly)
	if enemy_ray and player_ray: dual_beams+=1
	if enemy_ray: danger.append("Milk")
	if room.corn.flying.any(func(p): return not p.friendly): danger.append("Jiao")
	if room.soy_fx.flights.any(func(p): return not p.friendly): danger.append("Soy")
	if room.oil.waves.any(func(p): return not p.friendly and p.age<=p.duration): danger.append("Stick")
	if danger.size()>=3: crowded_ticks+=1
	peak_warning=maxi(peak_warning,warnings.size())
	peak_danger=maxi(peak_danger,danger.size())
	clock.append([ticks,",".join(warnings),",".join(danger),room.soy_fx.stains.size(),room.corn.flying.size(),int(enemy_ray),int(player_ray),room.dough.drops.size(),room.oil.waves.size(),room.figures.marks.size(),room.player_hp])
	var length := 690 if take=="check" else (360 if room.crowd else 600)
	if ticks<length: return
	if take=="check":
		checks["five_enter"]=entries==5
		checks["real_overlap"]=peak_danger>=3
		checks["same_dodge_two_items"]=records.any(func(e): return e[1]=="rule" and e[4]=="baoyu_zhe" and records.any(func(f):return f[0]==e[0] and f[1]=="rule" and f[4]=="milk_ray"))
		checks["all_committed"]=actors.size()==5
		checks["unique_clear"]=cleared==1 and room.defeated==5 and room.result=="cleared"
		checks["no_lingering_warnings"]=room.targets.all(func(actor):return not actor.warning.visible and not actor.visible)
		checks["released_effects"]=room.corn.flying.is_empty() and room.milk_rays.rays.is_empty() and room.soy_fx.flights.is_empty() and room.oil.waves.is_empty() and room.dough.drops.is_empty()
	if take=="flour": checks["all_five_foods"]=FOODS.all(func(key):return pickups.has(key))
	if room.crowd:
		checks["peak_overlap"]=peak_danger==5
		checks["two_beams" if take=="crowd" else "plain_weapon"]=dual_beams>0 if take=="crowd" else pickups.is_empty()
	var ok := not checks.values().has(false)
	var result := {"take":take,"seed":seed_value,"hz":60,"ticks":ticks,"enemy_commits":actors,"item_rules":pickups,
		"peak_warnings":peak_warning,"peak_danger":peak_danger,"three_or_more_ticks":crowded_ticks,"two_beams_ticks":dual_beams,
		"state":room.result,"hp":room.player_hp,"defeated":room.defeated,"checks":checks}
	print("MIX ",result)
	var file := FileAccess.open(ProjectSettings.globalize_path(REVIEW+take+("_b" if room.improved else "")+".json"),FileAccess.WRITE)
	result["events"]=records
	result["columns"]=["tick","warnings","warnings_or_live_attack","traces","corn","enemy_ray","player_ray","drops","waves","marks","hp"]
	result["samples"]=clock
	file.store_string(JSON.stringify(result))
	file.close()
	room.get_tree().quit(0 if ok else 1)
