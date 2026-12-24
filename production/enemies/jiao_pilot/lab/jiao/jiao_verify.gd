extends RefCounted
var t:=0
var room: Node3D
var checks: Array[Dictionary]=[]
var jiao: CharacterBody3D
var bao: CharacterBody3D
var first_axis:=Vector3.ZERO
var first_position:=Vector3.ZERO
var started := 0
var first_spawn: Dictionary
func setup(arena: Node3D, _name: String, _output: String) -> void:
	room=arena;jiao=arena.demo_target;bao=room.targets[0]
	room.result="approach";room.hero.position=Vector3(-3.4,0,1.3);room.player_hp=10000
func check(name: String, ok: bool, data: Variant=null) -> void:
	checks.append({"check":name,"pass":ok,"data":str(data)})
func before_tick(arena: Node3D) -> void:
	t+=1
	# This driver supplies actions and coordinates only to the review stage.
	if t==1:
		check("no_pickup_on_proximity",not room.inventory.has("baoyu_zhe"))
		check("shared_floor_api",jiao.get_script().get_base_script()==bao.get_script().get_base_script())
		jiao.position=Vector3(0,0,-2.);bao.position=Vector3(2.5,0,-2.)
		var a: Vector3=jiao.position;var b: Vector3=bao.position
		jiao.move_at_speed(Vector3.RIGHT,.6,.5);bao.move_at_speed(Vector3.RIGHT,.6,.5)
		check("same_speed_same_metres",absf(jiao.position.distance_to(a)-.3)<.0001 and absf(bao.position.distance_to(b)-.3)<.0001,[jiao.position.distance_to(a),bao.position.distance_to(b)])
		room.try_interact()
		check("F_picks_unique_food",room.inventory.has("baoyu_zhe"))
		room.hero.position=Vector3(0,0,2.5);jiao.position=Vector3.ZERO;bao.position=Vector3(4.,0,-2.)
		jiao.wander_to=jiao.position;jiao.wander_time=999.;bao.wander_to=bao.position;bao.wander_time=999.
		jiao.cooldown=9999;bao.cooldown=9999
		room.result="battle"
		room.test_aim=Vector3.FORWARD
		started=room.world_tick
		jiao.start_attack();first_axis=jiao.locked_axis;first_position=jiao.position
	if t==2:
		check("warning_red_before_release", jiao.current_edge==jiao.Edge.WARNING and jiao.warning.visible and jiao.shells.size()>0 and jiao.shells.all(func(mesh):return mesh.visible and mesh.skin!=null and mesh.get_node(mesh.skeleton)==jiao.model.skeleton))
		check("distant_bao_dark",bao.current_edge==bao.Edge.FAR and bao.shells[0].visible)
	if t==22:
		room.hero.position=Vector3(2.,0,2.2)
	if t==28:
		check("warning_cleared_at_commit",not jiao.warning.visible and jiao.current_edge!=jiao.Edge.WARNING)
		check("charge_450ms",room.corn.launches.size()==1 and room.corn.launches[0].world-started==27,room.world_tick-started)
		room.result="approach"
	if t==35:
		check("seven_visible_strokes_within_travel", room.corn.flying.size()==7 and room.corn.flying.all(func(p):return p.trail.visible and p.trail.scale.z<=p.distance and p.trail.scale.z<.8))
	if t==59:
		check("charge_axis_locked",jiao.locked_axis.distance_to(first_axis)<.000001)
		check("charge_stays_on_ground_point",jiao.position.distance_to(first_position)<.0001)
		var fan: Dictionary=room.corn.launches.back()
		check("enemy_fan_seven",fan.count==7)
		check("fan_arc_six_metres",absf(fan.angle_rad*fan.range_m-6.)<.00001)
		check("fan_arc_spacing_one_metre",absf(fan.angle_rad*fan.range_m/(fan.count-1)-1.)<.00001)
	if t==130:
		var ends: Array=room.events.filter(func(e):return e.kind=="corn_projectile_end" and e.faction=="enemy")
		check("seven_enemy_projectiles_end",ends.size()==7,ends.size())
		check("all_unblocked_reach_3m",ends.all(func(e):return absf(e.travel_m-3.)<.0001 and not e.hit and not e.blocked),ends.map(func(e):return e.travel_m))
		check("three_metres_in_twenty_steps",ends.size()==7 and ends.all(func(e):return e.world-room.corn.launches[0].world+1==20))
		check("no_stale_corn_or_strokes",room.corn.get_child_count()==0 and room.corn.fades.is_empty())
		room.result="battle"
		room.hero.position=Vector3(0,0,1.4)
		jiao.start_attack()
	if t==135:
		check("warning_overrides_melee_highlight", jiao.current_edge==jiao.Edge.WARNING and jiao.shells[0].material_override.get_shader_parameter("pigment")==bao.EDGE_COLORS[bao.Edge.WARNING])
	if t==146:
		jiao.receive_damage(1,Vector3.LEFT,jiao.Impact.Level.MEDIUM)
		check("hit_interrupts_charge",jiao.state==jiao.Mode.STAGGER and not jiao.warning.visible)
	if t==147:
		check("melee_edge_after_interrupt",jiao.current_edge==jiao.Edge.NEAR and jiao.shells[0].material_override.get_shader_parameter("pigment")==bao.EDGE_COLORS[bao.Edge.NEAR])
		check("directional_flash_on_damage",jiao.flash_meshes[0].material_overlay!=null)
	if t==154:
		check("flash_clears",jiao.flash_meshes[0].material_overlay==null)
	if t==205:
		check("interrupted_attack_does_not_fire",room.corn.launches.size()==1)
		room.result="battle";jiao.cooldown=9999;bao.cooldown=9999
		room.hero.position=Vector3(0,0,-2.);jiao.position=Vector3(0,0,.7);jiao.hp=10000
		room.facing=Vector3.BACK;room.direction=Vector3.BACK;room.heading_input=Vector3.BACK
		room.begin_dodge()
		first_spawn=room.corn.launches.back()
		check("item_fan_five",first_spawn.count==5)
		check("friendly_speed_and_spacing",is_equal_approx(first_spawn.speed_mps,5.8) and is_equal_approx(first_spawn.range_m*first_spawn.angle_rad/(first_spawn.count-1),1.5))
		check("item_base_snapshot_100",absf(first_spawn.base-100.)<.0001)
		check("item_cd_three_seconds",absf(room.baoyu.remaining()-3.)<.02)
		var same: Dictionary=room.events.filter(func(e):return e.kind=="dodge_started").back()
		room.baoyu.observe(same)
		check("same_event_idempotent",room.corn.launches.size()==2)
	if t==219:
		room.carried_weapons.append("lab_baguette_2")
		room.weapon_instances["lab_baguette_2"].slot=0
		check("switch_while_projectiles_fly",room.switch_weapon_instance("lab_baguette_2"))
		room.begin_dodge()
		check("cooldown_blocks_repeated_dodge",room.corn.launches.size()==2)
	if t==260:
		var damage: Array=room.events.filter(func(e):return e.kind=="damage" and e.get("source","")=="corn" and e.get("faction","")=="player")
		check("item_hits_live_enemy",not damage.is_empty() and jiao.hp<10000,[jiao.hp,damage.size()])
		check("projectile_keeps_source_after_switch",not damage.is_empty() and damage.all(func(e):return e.weapon=="lab_baguette_1" and e.source_weapon_instance_id=="lab_baguette_1" and absf(e.base-100.)<.0001 and absf(e.amount-60.)<.0001),damage)
		check("source_fields_present",not damage.is_empty() and damage.all(func(e):return e.has("direct_source") and e.has("original_source") and e.has("created_by_effect_id") and e.has("parent_effect_id") and e.has("root_event_id")))
		room.result="approach";room.corn.clear();jiao.wander_to=jiao.position;jiao.wander_time=999.
	if t==386:
		room.hero.position=Vector3(-1.4,0,-1.);room.dash_ticks=0;room.style="idle";room.facing=Vector3.RIGHT;room.heading_input=Vector3.RIGHT
		room.begin_dodge()
		check("cooldown_reopens_at_3s",room.corn.launches.size()==3)
		check("next_fan_reads_new_weapon",room.corn.launches.back().weapon=="lab_baguette_2" and room.corn.launches.back().base==150.)
		room.corn.clear()
	if t==405:
		# Reusable actor starts an attack at a translated point, with no stage-specific path.
		jiao.position=Vector3(-2.,0,-1.5);room.hero.position=Vector3(-.3,0,-1.5);room.result="battle";jiao.start_attack()
		check("translated_attack_origin",jiao.source_point.distance_to(jiao.position+jiao.locked_axis*.44)<.00001)
	if t==430:
		jiao.receive_damage(100000,Vector3.LEFT,jiao.Impact.Level.LIGHT)
		check("death_hides_shell",jiao.current_edge==jiao.Edge.NONE and jiao.shells.all(func(mesh):return not mesh.visible))
		check("death_cancels_uncommitted_fan",jiao.state==jiao.Mode.DEAD and not jiao.warning.visible)
	if t==441:
		bao.cancel_attack("fixture_reset")
		bao.position = Vector3.ZERO
		bao.knockback_remaining = Vector3.ZERO
		room.hero.position = Vector3.BACK*2.
		bao.start_attack()
		if bao.state == bao.Mode.WINDUP:
			bao.commit_attack()
			bao.receive_damage(1,Vector3.RIGHT,bao.Impact.Level.LIGHT)
	if t==447:
		check("light_hit_shifts_airborne_bao_and_landing_warning",
			bao.state == bao.Mode.AIR and bao.position.x > .04 and bao.target_point.x > .04
			and bao.warning.position.is_equal_approx(bao.target_point+Vector3.UP*.034))
	if t==480:
		check("death_no_extra_fan",room.corn.launches.size()==3)
		var output:={"pass":checks.all(func(c):return c.pass),"checks":checks,"frames":t,"physics_hz":60}
		var path:=ProjectSettings.globalize_path("res://../review/verification.json")
		var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(output,"\t"));file.close()
		print("JIAO_VERIFY ",output.pass," ",checks.size()," checks")
		room.get_tree().quit(0 if output.pass else 1)
func after_tick(_arena: Node3D) -> void:pass


