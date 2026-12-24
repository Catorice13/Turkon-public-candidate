extends "res://soy/footing.gd"

const Jiao = preload("res://jiao/jiao.gd")
const Stick = preload("res://stick/stick.gd")
const Milk = preload("res://milk/milk.gd")
const YAW := deg_to_rad(42.)
const PITCH := deg_to_rad(32.)
const GROUP := ["rolling_dough", "baoyu_zhe", "baoli_zha", "soy_skin", "milk_ray"]
const BRIDGE := Vector3(-6.25, 0., PASSAGE.CENTER_Z)
var corn := preload("res://jiao/corn_fan.gd").new()
var oil := preload("res://stick/oil_wave.gd").new()
var milk_rays := preload("res://milk/rays.gd").new()
var dough := preload("res://dough/drop.gd").new()
var baoyu := preload("res://jiao/baoyu_zhe.gd").new()
var baoli := preload("res://stick/baoli_zha.gd").new()
var crowd := false
var take := ""
var dough_shake := 1.
var close_up := false
var improved := true

func spawn_residents() -> CharacterBody3D:
	var layout := [Vector3(-1.86,0,.62), Vector3(-.02,0,2.05), Vector3(1.85,0,-1.74),
		Vector3(-.55,0,-2.), Vector3(3.58,0,.34)]
	if crowd:
		layout = [Vector3(-1.36,0,1.22), Vector3(-3.31,0,-1.18), Vector3(.46,0,-2.05),
			Vector3(2.66,0,-.85), Vector3(1.77,0,2.62)]
	var bao := spawn_enemy("Bao",true,layout[0],resident_seed(0))
	var actors := [Jiao.new(), Stick.new(), Soy.new(), Milk.new()]
	for i in actors.size():
		var actor: CharacterBody3D = actors[i]
		actor.name = ["Jiao","Stick","Soy","Milk"][i]
		actor.position = layout[i+1]
		add_child(actor)
		if actor is Soy or actor is Milk:
			actor.setup(self,resident_seed(i+1))
		else:
			actor.setup(self,false,resident_seed(i+1))
		targets.append(actor)
		enemy_hints[actor] = actor
		crusts[actor] = []
	return bao

func resident_seed(index: int) -> int:
	return randi() if take.is_empty() else 103+index*47

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--check": take = "check"
		if arg=="--original": improved = false
		if arg.begins_with("--take=") and arg.trim_prefix("--take=") in ["approach","bare","crowd","flour"]:
			take = arg.trim_prefix("--take=")
	crowd = "--crowd" in OS.get_cmdline_user_args() or take in ["crowd","bare"]
	super()
	for pickup in pickups: pickup.anchor.queue_free()
	pickups.clear()
	add_child(corn)
	corn.setup(self)
	add_child(oil)
	oil.setup(self)
	add_child(milk_rays)
	milk_rays.room = self
	add_child(dough)
	dough.room = self
	baoyu.setup(self)
	baoli.room = self
	for listener in [dough, baoyu, baoli]:
		fact_created.connect(listener.observe)
	fact_created.connect(on_burst)
	food_rng.randomize()
	look_rng.randomize()
	cam_yaw = YAW
	hero.position = Vector3.ZERO if crowd else BRIDGE
	rig.last_pos = Vector3.INF
	apply_readability()
	if crowd:
		result = "battle"
		passage.seal(true)
		if take!="bare": equip_set()
	else:
		make_pickup("breakfast","早市五味",BRIDGE+Vector3(-.26,0,.55),breakfast())
	if take!="":
		verifier = preload("res://mixed/audit.gd").new()
		verifier.setup(self, take)
	camera_step()

func apply_readability() -> void:
	figures.mixed_view = improved
	milk_rays.mixed_view = improved
	for actor in targets:
		if actor.is_bao or actor is Stick:
			var style_id := 1 if actor.is_bao else 2
			actor.warning.paint.set_shader_parameter("mark_style",style_id if improved else 0)
			actor.warning.paint.render_priority = (-1 if actor.is_bao else -2) if improved else -9
		else:
			actor.warning_paint.render_priority = -2 if improved else -9
	update_effect_style()

func update_effect_style() -> void:
	for stain in soy_fx.stains:
		if stain.get("mixed_view",false)==improved: continue
		stain.mixed_view = improved
		stain.node.material_override.set_shader_parameter("mixed_view",improved)

func breakfast() -> Node3D:
	var mount := Node3D.new()
	var bun := preload("res://dough/CR_Bao.glb").instantiate() as Node3D
	mount.add_child(bun)
	bun.scale = Vector3.ONE*.51
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://jiao/wash.gdshader")
	for part: MeshInstance3D in bun.find_children("*","MeshInstance3D",true,false):
		part.visible = "PleatedDough" in part.name
		part.material_override = wash
	return mount

func try_interact() -> void:
	var pickup := nearest_pickup()
	if pickup.get("id")!="breakfast":
		super()
		return
	if result=="approach":
		pickup.anchor.hide()
		equip_set()
		sound("page",-22.,1.32)

func equip_set() -> void:
	for key in GROUP:
		if inventory.has(key): continue
		inventory[key] = true
		log_event("pickup",{"item":key,"action":0,"strike":0,"parent":0})

func begin_dodge() -> void:
	var before := dash_ticks
	super()
	if before>0 or dash_ticks<=0 or result!="battle": return
	var dodge := log_event("dodge_started",{"action":0,"strike":0,"source":"dodge",
		"source_key":"dodge","snapshot":weapon_source(0,"dodge")})
	milk_rays.on_dodge(dash_dir,dodge)

func after_hero_motion() -> void:
	var entered := result=="approach"
	super()
	if entered and result=="battle":
		for pickup in pickups:
			if pickup.id=="breakfast": pickup.anchor.hide()
	oil.advance(ENEMY.TICK_SECONDS)
	corn.advance(ENEMY.TICK_SECONDS)
	milk_rays.advance()
	update_effect_style()
	dough.advance(ENEMY.TICK_SECONDS)
	if result!="battle": corn.clear()

func reach_clear(death: Dictionary) -> void:
	if result!="battle": return
	result="cleared"
	passage.seal(false)
	var cleared := log_event("room_cleared",{"action":0,"strike":0,"weapon":"","parent":death.id,"defeated":defeated})
	clear_event_id=cleared.id
	sound("page",-15.,1.14)

func crust_contact(target: CharacterBody3D, axis: Vector3, height := .82) -> Vector3:
	if target is Jiao: return target.position-axis*.43+Vector3.UP*.42
	if target is Soy: return target.position-axis*.52+Vector3.UP*.46
	if target is Milk: return target.position-axis*.39+Vector3.UP*.69
	return super(target,axis,height)

func on_burst(fact: Dictionary) -> void:
	if fact.kind=="dough_landed" and shake_enabled: dough_shake=0.

func camera_step() -> void:
	super()
	var focus := hero.position*(.66 if close_up else .23)+Vector3.UP*.48
	camera.size = 6.15 if close_up else 9.15
	camera.position=focus+Vector3(sin(YAW)*cos(PITCH),sin(PITCH),cos(YAW)*cos(PITCH))*22.
	camera.look_at(focus)
	if dough_shake<.22:
		var damp := .039*exp(-dough_shake*22.)
		camera.h_offset += damp*sin(dough_shake*69.)*.33
		camera.v_offset -= damp*cos(dough_shake*72.)
		dough_shake += ENEMY.TICK_SECONDS

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_G:
		improved = not improved
		apply_readability()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_V:
		close_up = not close_up
		return
	super(event)

func movement_input() -> Vector2:
	return move_override if verifier!=null else super()

func update_room_hud() -> void:
	super()
	if not room_initialized: return
	var status := "早市五味" if inventory.has("milk_ray") else "原味法棍"
	if result=="approach" and not nearest_pickup().is_empty(): status="F  取早市五味"
	if result=="cleared": status="已清场"
	if result=="failed": status="木叶倒下了"
	var dash := "闪避" if dash_recharge<.00001 else "闪避 %.1f"%(ceilf(dash_recharge*10.)/10.)
	room_state_label.text = "%s　%d / 5\n木叶 %d　%s"%[status,defeated,player_hp,dash]
	if inventory.has("milk_ray") and result=="battle":
		var milk := maxf(0.,(milk_rays.ready_tick-world_tick)*ENEMY.TICK_SECONDS)
		room_state_label.text += "\n抱玉褶 %s　奶柱 %s"%[timer_text(baoyu.remaining()),timer_text(milk)]

func timer_text(seconds: float) -> String:
	return "可用" if seconds<=.00001 else "%.1f"%(ceilf(seconds*10.)/10.)

func _physics_process(dt: float) -> void:
	var failed := result=="failed"
	super(dt)
	if failed:
		corn.clear()
		soy_fx.advance(dt)
		milk_rays.advance()
		oil.advance(dt)
		dough.advance(dt)
