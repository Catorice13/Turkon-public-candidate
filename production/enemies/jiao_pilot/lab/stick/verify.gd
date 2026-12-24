extends RefCounted
## Isolated physics review. No actor, attack or item reads the review clock.
var room: Node3D
var stick: CharacterBody3D
var step := 0
var checks: Array[Dictionary] = []
var warning_start := Vector3.ZERO
var warning_count := 0
var floor_error := 0.
var jump := 0.
var full_hp := 0
var burst_center := Vector3.ZERO
var previous_hp := 0
var source: Dictionary
var rng_before := 0

func check(label:String, ok:bool, data:Variant=null) -> void:
	checks.append({"check":label,"pass":ok,"data":str(data)})
	if not ok: print("FAIL ",label," ",data)

func setup(arena: Node3D) -> void:
	room=arena
	stick=room.resident
	full_hp=stick.hp
	room.test_aim=Vector3.FORWARD

func seed_roll(success:bool) -> void:
	for i in 100:
		room.food_rng.seed=i
		if (room.food_rng.randf()<.20)==success:
			room.food_rng.seed=i
			return

func facts(kind:String, side:String) -> Array:
	return room.events.filter(func(e):return e.kind==kind and e.get("faction","")==side)

func before_tick(_arena:Node3D) -> void:
	step+=1
	if step==1:
		check("pickup_requires_F",room.inventory.is_empty())
		room.try_interact()
		check("food_equipped",room.inventory.has("baoli_zha"))
		check("skin_and_hints",stick.shells.size()==2 and stick.shells.all(func(m):return m.skin!=null and m.get_node(m.skeleton)==stick.model.skeleton))
		room.hero.position=Vector3(0,0,2.55)
		stick.position=Vector3(0,0,-1.35)
		seed_roll(true)
	if step==124:
		check("real_damage_and_wet_glints",room.player_hp==86 and room.oil.wet_time>0. and room.oil.wet_parts.size()>=3 and room.oil.wet_parts.all(func(m):return m.material_overlay==room.oil.coating),room.player_hp)
		check("survives_own_burst",stick.hp==full_hp and stick.model.charred>.9)
		check("small_tip_split",stick.model.gap>0. and stick.model.gap<.13,stick.model.gap)
		check("one_counter",facts("oil_wave_spawn","player").size()==1)
		var dmg: Dictionary=facts("damage","enemy")[0]
		room.baoli.observe(dmg)
		check("stable_origin_after_recoil",room.oil.waves[1].origin.distance_to(room.hero.position)>.05)
		check("traceable_enemy_wave",dmg.direct_source==facts("oil_wave_spawn","enemy")[0].direct_source and dmg.parent_event_id==facts("hit","enemy")[0].id)
		check("same_event_not_duplicated",facts("rule","player").size()==1)
		room.carried_weapons.append("lab_baguette_2")
		room.weapon_instances["lab_baguette_2"].slot=0
		check("switch_during_oil_wave",room.switch_weapon_instance("lab_baguette_2"))
	if step==142:
		var dmg:=facts("damage","player")
		check("single_damage_300_from_snapshot",dmg.size()==1 and dmg[0].amount==300 and dmg[0].source_weapon_instance_id=="lab_baguette_1" and stick.hp==full_hp-300,dmg)
		check("preserve_root_and_parent",dmg.size()==1 and dmg[0].root_event_id==facts("damage","enemy")[0].root_event_id and dmg[0].parent_effect_id==facts("oil_wave_spawn","enemy")[0].effect_id)
		check("both_radii",facts("oil_wave_spawn","enemy")[0].radius_m==1.5 and facts("oil_wave_spawn","player")[0].radius_m==1.)
		check("only_one_hit_during_fade",facts("damage","enemy").size()==1)
		stick.cooldown=100.
		stick.hp=2000
	if step==151:
		room.player_invulnerable_until=0
		seed_roll(true)
		rng_before=room.food_rng.state
		room.damage_player(stick,Vector3.BACK,1,500,501,"fixture")
		check("cooldown_before_30_steps",room.food_rng.state==rng_before and facts("rule","player").size()==1)
	if step==153:
		room.player_invulnerable_until=0
		room.damage_player(stick,Vector3.BACK,1,502,503,"fixture")
		check("cooldown_reopens_at_30_steps",facts("rule","player").size()==2 and facts("rule","player")[1].amount==450.)
	if step==204:
		check("wet_coating_cleared",room.oil.wet_time==0 and room.oil.wet_parts.all(func(m):return m.material_overlay!=room.oil.coating))
		check("effects_retired",room.oil.waves.is_empty() and room.oil.get_child_count()==0)
		seed_roll(false)
		rng_before=room.food_rng.state
		room.damage_player(stick,Vector3.BACK,1,504,505,"fixture")
		check("failed_roll_no_wave",room.food_rng.state!=rng_before and facts("rule","player").size()==2)
	if step==226:
		check("restored_after_scorch",stick.model.charred==0. and stick.visible)
		stick.cooldown=0.
		room.hero.position=stick.position+Vector3.BACK*1.15
	if step==240:
		check("warning_before_interrupt",stick.windup() and stick.warning.visible)
		stick.receive_damage(1,Vector3.RIGHT,stick.Impact.Level.MEDIUM)
		check("cancel_removes_warning",not stick.warning.visible and not stick.windup())
		stick.cooldown=99.
	if step==300:
		check("interrupted_no_wave",facts("oil_wave_spawn","enemy").size()==1)
		stick.position=Vector3.ZERO
		stick.phase=1.
		room.hero.position=Vector3(1.501,0,0)
		stick.cooldown=99.
		previous_hp=room.player_hp
		emit_enemy()
	if step==311:
		check("outside_radius_safe",room.player_hp==previous_hp)
		room.hero.position=Vector3(1.5,0,0)
		room.player_invulnerable_until=0
		seed_roll(false)
		emit_enemy()
	if step==322:
		check("boundary_hit",room.player_hp==previous_hp-14,room.player_hp)
		room.player_invulnerable_until=0
		room.hero.position=Vector3(.90,0,0)
		room.heading_input=Vector3.LEFT
		room.begin_dodge()
		previous_hp=room.player_hp
		rng_before=room.food_rng.state
		emit_enemy()
	if step==335:
		check("evaded_no_roll",room.player_hp==previous_hp and room.food_rng.state==rng_before and not facts("enemy_evaded","enemy").is_empty())
		stick.position=Vector3(-1.3,0,-1.)
		room.hero.position=stick.position+Vector3.BACK*1.3
		stick.cooldown=0.
	if step==341:
		check("can_charge_after_translation",stick.windup() and stick.warning.global_position.distance_to(stick.global_position+Vector3.UP*.034)<.0001)
		room.log_event("damage",{"faction":"player","source":"fixture","amount":3000,"target":stick.name,"parent":0})
		check("dead_hides_warning_and_edges",not stick.warning.visible and stick.current_edge==stick.Edge.NONE and stick.collision_layer==0)
	if step==414:
		check("one_clear_no_posthumous_attack",room.result=="cleared" and room.defeated==1 and not stick.visible and facts("oil_wave_spawn","enemy").size()==4)
		var ok:=checks.all(func(c):return c.pass)
		var report:={"pass":ok,"checks":checks,"physics_hz":60,"steps":step}
		var file:=FileAccess.open("res://../../stick_pilot/review/verification.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"\t"))
		file.close()
		print("STICK_VERIFY ",ok," ",checks.size()," checks")
		room.get_tree().quit(0 if ok else 1)

func emit_enemy() -> void:
	room.oil.launch(stick,stick.position,stick.recipe,false,{"faction":"enemy","source":"oil","action":900,"strike":1,"weapon":"","original_source":"Stick","parent_event_id":10,"root_event_id":9,"amount":14})

func after_tick(_arena: Node3D) -> void:
	if step<119 and stick.windup():
		if warning_count==0: warning_start=stick.position
		warning_count+=1
		floor_error=maxf(floor_error,stick.warning.global_position.distance_to(stick.global_position+Vector3.UP*.034))
		jump=maxf(jump,stick.model.lift)
		if stick.current_edge!=stick.Edge.WARNING: floor_error=99.
	if step==119:
		check("warning_tracks_ground",floor_error<.0001 and warning_count==54,[floor_error,warning_count])
		check("travel_and_lift_during_charge",stick.position.distance_to(warning_start)>1. and jump>.2,[stick.position.distance_to(warning_start),jump])
		check("fixed_burst_center",not stick.warning.visible and room.oil.waves.size()==1 and room.oil.waves[0].origin==stick.last_burst)
