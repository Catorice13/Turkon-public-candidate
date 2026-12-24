extends RefCounted
const Rays = preload("res://milk/rays.gd")
const Impact = preload("res://impact.gd")
var room: Node3D
var checks: Array[Dictionary] = []
var step := 0
var prime_tick := -1
var lock_axis := Vector3.ZERO
var hostile: Dictionary
var first: Dictionary
var first_origin := Vector3.ZERO
var first_axis := Vector3.ZERO
var dodge_tick := -1
var baseline := Vector3.ZERO
var farthest := 0.
var nearest := INF

func setup(arena: Node3D) -> void:
	room = arena

func check(label: String, ok: bool, value: Variant = null) -> void:
	checks.append({"check":label,"pass":ok,"value":value})
	if not ok: push_error("MILK_VERIFY %s %s"%[label,value])

func before_tick(_arena: Node3D) -> void:
	step += 1
	var milk: CharacterBody3D = room.resident
	var jiao: CharacterBody3D = room.dumpling
	if step == 1:
		room.try_interact()
		check("pickup_uses_room_interaction",room.inventory.has(Rays.Item.id))
		milk.position = Vector3(-1.6,0.,-.6)
		milk.cooldown = 0.
		room.hero.position = Vector3(.6,0.,1.09)
		jiao.position = Vector3(4.08,0.,-1.8)
		jiao.cooldown = 99999
		room.add_demo_wall()
	if step == 20:
		var origin: Vector3 = room.resident.position+Vector3.UP*Rays.HEIGHT
		var wall: StaticBody3D = room.demo_wall
		var wall_axis := origin.direction_to(Vector3(wall.position.x,Rays.HEIGHT,wall.position.z))
		var wall_hit: Dictionary = room.milk_rays.arena_limit(origin,wall_axis,.30)
		var exit: Dictionary = room.milk_rays.arena_limit(origin,Vector3.LEFT,.30)
		check("wall_clips_before_arena_boundary",wall_hit.along < origin.distance_to(Vector3(wall.position.x,Rays.HEIGHT,wall.position.z))
			and is_equal_approx(wall_hit.point.y,Rays.HEIGHT) and wall_hit.normal.dot(wall_axis) < -.3 and exit.along > 3.)
	if step == 26:
		room.hero.position += Vector3.RIGHT*.44
	if step == 58:
		room.hero.position = Vector3(.48,0.,-.95)
	if step == 96:
		check("enemy_slow_tracking_resumes_after_opening_jet",milk.spraying() and milk.facing.dot(lock_axis) < .97)
		milk.receive_damage(1,Vector3.RIGHT,Impact.Level.LIGHT)
		check("light_does_not_interrupt_active_stream",milk.spraying())
		milk.receive_damage(1,Vector3.RIGHT,Impact.Level.MEDIUM)
		check("medium_interrupts_active_stream",not milk.spraying() and not milk.warning.visible)
	if step == 100:
		check("interrupted_stream_removed",room.milk_rays.rays.is_empty())
		milk.position = Vector3(-3.75,0.,-2.28)
		milk.cooldown = 60.
		jiao.position = Vector3(-.31,0.,.12)
		jiao.hp = 9999
		baseline = jiao.position
		room.hero.position = Vector3(-2.71,0.,.12)
		room.heading_input = Vector3.RIGHT
		room.begin_dodge()
		dodge_tick = room.world_tick
	if step == 160:
		check("stream_body_height_is_above_waist",is_equal_approx(first_origin.y,Rays.HEIGHT)
			and first_origin.y > room.rig.sk.to_global(room.rig.frame("Pelvis").origin).y)
		check("contact_front_follows_dumpling_and_pushes_it",jiao.position.x > baseline.x+.60 and farthest-nearest > .60,
			[jiao.position.x,nearest,farthest])
		check("push_braces_enemy_and_leaves_two_scuffs",jiao.flow_brace > .8 and not room.milk_rays.scuffs.is_empty())
		check("player_ray_has_narrowed_during_sustain",first.width < .70*Rays.Item.width_m
			and first.width > .48*Rays.Item.width_m,first.width)
	if step == 181:
		room.hero.position = Vector3(-1.05,0.,-1.26)
		room.heading_input = Vector3.FORWARD
		room.begin_dodge()
		check("dodge_still_works_during_item_cooldown",room.dash_ticks > 0 and room.milk_rays.pending.is_empty())
	if step == 215:
		check("cooldown_dodge_leaves_only_the_anchored_first_ray",room.milk_rays.rays.size() == 1 and first.origin == first_origin and first.axis == first_axis)
		var key := jiao.get_instance_id()
		var exposure := int(first.exposure.get(key,0))
		var actual := int(first.paid.get(key,0))
		var mark_count := 0
		for mark in room.figures.marks:
			if mark.get("key") == "milk:%d:%d"%[first.fact.effect_id,key]: mark_count += 1
		check("one_growing_number_and_sixty_percent_base_per_second",exposure > 70 and actual == floori(first.fact.base*.60*exposure/60.) and mark_count == 1,
			[exposure,actual,mark_count])
	if step == 305:
		check("three_second_stream_lifetime",first.tick == 180 and not room.milk_rays.rays.has(first),first.tick)
		check("player_ray_finishes_thinner_than_sustain",first.width < .43*Rays.Item.width_m,first.width)
		jiao.super_armor = true
		jiao.add_flow_pressure(Vector3.RIGHT,.032)
		check("milk_pressure_respects_super_armor",jiao.flow_step == Vector3.ZERO)
	if step == 459:
		check("item_still_cooling_one_tick_before_six_seconds",room.milk_ray_ready_tick-room.world_tick == 1)
	if step == 460:
		room.heading_input = Vector3.BACK
		room.begin_dodge()
		check("item_rearms_at_six_seconds",room.world_tick-dodge_tick == 360 and room.milk_rays.pending.size() == 1)
	if step == 480:
		check("next_ray_spawns_after_cooldown_and_windup",room.milk_rays.rays.size() == 1 and room.milk_rays.rays[0].fact.effect_id != first.fact.effect_id)
		var ok := checks.all(func(row): return row.pass)
		var file := FileAccess.open("res://../../milk_pilot/review/verification.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"pass":ok,"checks":checks},"\t"))
		file.close()
		print("MILK_VERIFY ",ok," ",checks.size()," checks")
		room.get_tree().quit(0 if ok else 1)

func after_tick(_arena: Node3D) -> void:
	var milk: CharacterBody3D = room.resident
	if prime_tick < 0 and milk.mode == milk.Mode.PRIME:
		prime_tick = step
		lock_axis = milk.facing
		check("warning_disappears_at_direction_lock",not milk.warning.visible)
	if prime_tick >= 0 and step == prime_tick+10:
		check("milk_rises_in_straw_during_lock",milk.facing == lock_axis and milk.model.milk.visible
			and milk.model.milk_shape.height > .05 and milk.model.milk_shape.height < milk.model.STRAW_LENGTH)
	if prime_tick >= 0 and step == prime_tick+33:
		check("hostile_ray_thins_quickly_after_opening_burst",not hostile.is_empty()
			and hostile.width < .73*milk.RECIPE.width_m and hostile.width > .62*milk.RECIPE.width_m,hostile.get("width"))
	for ray in room.milk_rays.rays:
		if not ray.friendly and hostile.is_empty():
			hostile = ray
			check("first_jet_at_locked_angle_after_eighteen_frames",step-prime_tick == 18 and ray.axis == lock_axis,[step,prime_tick])
			check("hostile_opening_keeps_full_width",is_equal_approx(ray.width,milk.RECIPE.width_m))
		elif ray.friendly and first.is_empty():
			first = ray
			first_origin = ray.origin
			first_axis = ray.axis
			check("dodge_launches_after_eighteen_frames",room.world_tick-dodge_tick == 18 and first_axis == Vector3.RIGHT)
			check("player_opening_keeps_full_width",is_equal_approx(ray.width,Rays.Item.width_m))
	if not first.is_empty() and step < 282 and first.tick > 9:
		var along: float = (first.endpoint-first.origin).dot(first.axis)
		farthest = maxf(farthest,along)
		nearest = minf(nearest,along)
