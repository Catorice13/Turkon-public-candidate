extends "res://room.gd"
const JIAO = preload("res://jiao/jiao.gd")
var corn:=preload("res://jiao/corn_fan.gd").new()
var baoyu:=preload("res://jiao/baoyu_zhe.gd").new()
var item_ui:=Label.new()
var demo_mode:=""
var demo_tick:=0
var demo_dodges:=0
var close_camera:=false
var caster:=MeshInstance3D.new()
var camera_orbit:=0.0
var demo_target: CharacterBody3D
var film_output:=""
func spawn_enemy(key: String, bao: bool, point: Vector3, seed_value: int) -> CharacterBody3D:
	if bao:return super(key,bao,point,seed_value)
	var enemy:=JIAO.new();enemy.name="Jiao";enemy.position=Vector3(.15,0,.05);add_child(enemy);enemy.setup(self,false,seed_value)
	targets.append(enemy);enemy_hints[enemy]=enemy;crusts[enemy]=[]
	return enemy
func _ready() -> void:
	super()
	add_child(corn);corn.setup(self);baoyu.setup(self);fact_created.connect(baoyu.observe)
	var stain:=PlaneMesh.new();stain.size=Vector2(1.9,1.18);caster.mesh=stain
	var shadow_paint:=ShaderMaterial.new();shadow_paint.shader=preload("res://jiao/shadow.gdshader");caster.material_override=shadow_paint
	caster.position.y=.026;caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(caster)
	for pickup in pickups:pickup.anchor.queue_free()
	pickups.clear()
	hero.position=Vector3(-3.4,0,1.3);rig.last_pos=Vector3.INF
	targets[0].position=Vector3(2.45,0,-1.25)
	demo_target=targets[1]
	make_pickup("baoyu_zhe","抱玉褶",hero.position+Vector3(.25,0,.60),item_prop())
	result="battle";passage.seal(false)
	var layer:=CanvasLayer.new();add_child(layer);layer.add_child(item_ui)
	item_ui.position=Vector2(1020,24);item_ui.add_theme_font_size_override("font_size",18)
	item_ui.add_theme_color_override("font_color",Color("f8e3a8"));item_ui.add_theme_constant_override("outline_size",4);item_ui.add_theme_color_override("font_outline_color",Color("2e463d"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--film="):demo_mode=arg.trim_prefix("--film=")
		if arg.begins_with("--out="):film_output=arg.trim_prefix("--out=")
		if arg=="--check":verifier=preload("res://jiao/jiao_verify.gd").new();verifier.setup(self,"","")
	if demo_mode!="":prepare_film()
	camera_step()
func item_prop() -> Node3D:
	var prop: Node3D=preload("res://jiao/approved_static.glb").instantiate()
	for mesh in prop.find_children("*","MeshInstance3D",true,false):
		if not ("Wrapper" in mesh.name or "Pleats" in mesh.name or "Kernels" in mesh.name or "Filling" in mesh.name):mesh.hide();continue
		var paint:=ShaderMaterial.new();paint.shader=preload("res://jiao/wash.gdshader");mesh.material_override=paint
	prop.scale=Vector3.ONE*.42
	return prop
func begin_dodge() -> void:
	var before:=dash_ticks
	super()
	if before==0 and dash_ticks>0:
		log_event("dodge_started",{"action":0,"strike":0,"source":"dodge","source_key":"dodge","snapshot":weapon_source(0,"dodge")})
func after_hero_motion() -> void:
	super()
	if is_instance_valid(corn) and corn.room!=null:
		corn.advance(1./60.)
		if result == "failed": corn.clear()
	if is_instance_valid(caster) and is_instance_valid(demo_target):caster.position.x=demo_target.position.x;caster.position.z=demo_target.position.z
func reach_clear(death: Dictionary) -> void:
	if result!="battle":return
	result="cleared";passage.seal(false)
	var clear:=log_event("room_cleared",{"action":0,"strike":0,"weapon":"","parent":death.id,"defeated":defeated})
	clear_event_id=clear.id
	var enemy: Node3D=get_node(NodePath(str(death.target)))
	if not inventory.has("baoyu_zhe"):make_pickup("baoyu_zhe","抱玉褶",find_reward_ground(enemy.position),item_prop(),clear.id)
func camera_step() -> void:
	var focus:=hero.position*.25+Vector3(0,.38,0)
	var yaw:=deg_to_rad(42.)
	var pitch:=deg_to_rad(32.)
	camera.size=9.15
	if close_camera:
		focus=demo_target.position+Vector3.UP*.55 if is_instance_valid(demo_target) else Vector3(0,.5,0)
		yaw=deg_to_rad(-22.)+camera_orbit;pitch=deg_to_rad(21.);camera.size=2.7 if demo_mode=="offscreen" else 3.6
	camera.position=focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*22.
	camera.look_at(focus)
	landscape.show();floor_card.hide()
func crust_contact(target: CharacterBody3D, axis: Vector3, height: float=.82) -> Vector3:
	if target is JIAO:return target.position-axis*.43+Vector3.UP*.42
	return super(target,axis,height)
func update_room_hud() -> void:
	super()
	var subtitle:="玉米猪猪水饺 · 褶皮踮步 / 扑倒 / 齐射 / 弹身"
	if result=="cleared":subtitle="已清场 · R 重新相遇"
	if result=="failed":subtitle="木叶倒下了 · R 重试"
	var pickup:=nearest_pickup()
	var prompt:="WASD 移动  左键 攻击  空格 闪避\nV 动作近景  Tab 换武  R 重开"
	if not pickup.is_empty():prompt="F  拾取「%s」\n%s"%[pickup.caption,prompt]
	room_state_label.text="%s\n木叶 %d / 100   %s\n%s"%[subtitle,player_hp,weapon_display_name(active_weapon_id),prompt]
	var remaining:=baoyu.remaining() if baoyu.room!=null else 0.
	item_ui.text="抱玉褶  ·  怀璧其罪\n冲刺发射五粒玉米\n60%% 基础伤害 · 3 秒冷却\n"+("未持有 · 靠近按 F" if not inventory.has("baoyu_zhe") else "可用" if remaining<=0. else "%.1f 秒"%remaining)
	item_ui.modulate=Color.WHITE if remaining<=0. else Color(.68,.72,.69)
	if demo_mode!="":room_state_label.get_parent().get_parent().hide();item_ui.visible=demo_mode=="item"
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode==KEY_V:
		close_camera=not close_camera;return
	super(event)
func movement_input() -> Vector2:
	return move_override if demo_mode!="" or verifier!=null else super()
func prepare_film() -> void:
	# Review direction belongs to this harness. Reusable actor code has no stage coordinates.
	for target in targets:
		if target!=demo_target and demo_mode not in ["pair", "offscreen"]:target.hide();target.collision_layer=0;target.collision_mask=0;target.state=target.Mode.DEAD
	player_hp=10000
	for pickup in pickups:pickup.anchor.hide()
	close_camera=demo_mode in ["walk","attack","rest"]
	demo_target.position=Vector3(0,0,0)
	if demo_mode=="rest":
		hero.position=Vector3(-7.3,0,-1.);result="approach";demo_target.wander_to=demo_target.position;demo_target.wander_time=999.;demo_target.model.rig.rotation.y=-.45
	elif demo_mode=="walk":
		hero.position=Vector3(-7.3,0,-1.);result="approach";demo_target.wander_to=Vector3(.45,0,2.0);demo_target.wander_time=4.
	else:
		hero.position=Vector3(-.5,0,3.15);demo_target.cooldown=20
	if demo_mode=="item":
		inventory["baoyu_zhe"]=true;hero.position=Vector3(-2.4,0,1.2);demo_target.position=Vector3(0,0,0);demo_target.hp=5000
	if demo_mode in ["pair", "offscreen"]:
		hero.position=Vector3(0,0,1.55)
		targets[0].position=Vector3(-1.15,0,2.65)
		demo_target.position=Vector3(1.15,0,.45)
		targets[0].cooldown=50
		demo_target.cooldown=54
		test_aim=Vector3.FORWARD
		if demo_mode=="offscreen":
			close_camera=true
			targets[0].position=Vector3(-3.65,0,.15)
			hero.position=Vector3(-1.85,0,.15)
	if demo_mode=="read":
		# Same input and camera for both takes. Only this film moves the player.
		hero.position=Vector3(0,0,2.35)
		demo_target.cooldown=36
		test_aim=Vector3.FORWARD
		fact_created.connect(report_take)
	camera_step()
func report_take(event: Dictionary) -> void:
	if event.kind in ["enemy_windup","corn_fan_spawn","damage","enemy_evaded"]:
		print("TAKE ",demo_tick," ",event.kind," ",event.get("faction","")," ",hero.position)
func _physics_process(dt: float) -> void:
	if demo_mode!="":
		demo_tick+=1
		if demo_mode=="walk":
			if demo_tick==230:demo_target.wander_to=Vector3(-.6,0,-.5);demo_target.wander_time=5.
			camera_orbit=.12*sin(demo_tick/130.)
		elif demo_mode=="attack":
			if demo_tick in [290,485] and demo_target.state not in [demo_target.Mode.WINDUP,demo_target.Mode.RECOVERY]:demo_target.start_attack()
			if demo_tick in [115,330,520]:hero.position+=Vector3(1.05,0,-.20)
		elif demo_mode=="item":
			if demo_tick in [30,225,420]:
				hero.position=Vector3(-2.3,0,1.2);demo_target.position=Vector3(0,0,0);facing=hero.position.direction_to(demo_target.position);direction=facing;heading_input=facing;move_override=Vector2.ZERO;begin_dodge()
			if demo_tick%120==80:demo_target.cooldown=80
		elif demo_mode=="read":
			if demo_tick==48:move_override=Vector2.RIGHT
			if demo_tick==120:move_override=Vector2.ZERO
			if demo_tick==143:move_override=Vector2.LEFT
			if demo_tick>143 and hero.position.x<=.1:move_override=Vector2.ZERO
			if demo_tick==211:move_override=Vector2.UP
			if demo_tick==226:move_override=Vector2.ZERO
			if demo_tick==262:demo_target.cooldown=1
			if demo_tick==289:
				inventory["baoyu_zhe"]=true
				move_override=Vector2.UP
				pending_dodge=true
			if demo_tick==290:move_override=Vector2.ZERO
		super(dt)
		if demo_mode in ["walk","rest"]:result="approach"
		if demo_mode in ["pair", "offscreen"] and demo_tick in [15,68,90]:save_image("%s_%03d"%[demo_mode,demo_tick])
		if demo_tick in [65,130,180,350,515] and DisplayServer.get_name() != "headless":save_image("%s_%03d"%[demo_mode,demo_tick])
	else:super(dt)
func save_image(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/"+file+".png"))

