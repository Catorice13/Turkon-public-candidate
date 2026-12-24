extends "res://source_trial.gd"
const NUMBERS=preload("res://figures.gd")
const DASH_DURATION_TICKS := 13
const PATH_BUDGET={"sweep":.23,"thrust":.32,"double":.45,"heavy":.47,"sauce1":.23,"sauce2":.26,"sauce3":.47}
const POWER={"sweep":1,"thrust":0,"double":0,"heavy":2,"sauce1":1,"sauce2":0,"sauce3":2,"hand":0}
var sauce_slot:=-1
const Loadout=preload("res://pantry_loadout.gd")
var pending_release:=false
var mouse_edges:Array[Dictionary]=[]
var charge_pose_age:=-1
var pressure=preload("res://shared/charge_pressure.gd").new()
var glaze:=ShaderMaterial.new()
var sauce_drops:=preload("res://shared/sauce_drops.gd").new()
var knot_glaze:=StandardMaterial3D.new()
var food_preset:=0
var taste_preset:=0
const PANTRY=["无食材","西红柿","水煮蛋","两种食材"]
const TASTES=["普通","甜3 酸3","辣4 苦0"]
var weapon_instances := {
	"lab_baguette_1": {"definition":"baguette","slot":-1,"cursor":0,"grace":0},
	"lab_baguette_2": {"definition":"baguette","slot":-1,"cursor":0,"grace":0},
}

func food_targets()->Array:return targets

func equip_slot(slot:int):
	if style!="idle" or charge_ticks>=0 or dash_ticks>0:return
	if slot < -1 or slot > 2:
		return
	weapon_instances[active_weapon_id].slot = slot
	cursor=0
	grace=0
	show_loadout(slot)

func switch_weapon_instance(weapon_id: String) -> bool:
	if not can_change_weapon() or weapon_id == active_weapon_id or (not weapon_id.is_empty() and not weapon_instances.has(weapon_id)):
		return false
	if weapon_instances.has(active_weapon_id):
		var previous: Dictionary = weapon_instances[active_weapon_id]
		previous.cursor = cursor
		previous.grace = grace
	var next: Dictionary = weapon_instances.get(weapon_id,{"cursor":0,"grace":0,"slot":-1})
	active_weapon_id = weapon_id
	cursor = next.cursor
	grace = next.grace
	committed = grace > 0
	show_loadout(next.slot)
	return true

func can_change_weapon() -> bool:
	return style == "idle" and charge_ticks < 0 and dash_ticks == 0

func movement_input() -> Vector2:
	if recording:
		return move_override
	var raw := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	raw += Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	return raw

func show_loadout(slot: int) -> void:
	sauce_slot = slot
	rig.loaf.visible = not active_weapon_id.is_empty() and not flat
	var slots:=["","",""]
	if slot>=0:slots[slot]=Loadout.SAUCE
	sauce=Loadout.recipe_for(slots)==Loadout.SAUCE
	glaze.shader=preload("res://shared/glaze.gdshader")
	glaze.set_shader_parameter("band",[1.03,.70,.40][slot] if sauce else .0)
	for mesh in rig.loaf.find_children("*","MeshInstance3D",true,false):
		mesh.material_overlay=glaze if sauce else null
	knot_glaze.albedo_color=Color("#9a513c")
	knot_glaze.roughness=.92
	for mesh in rig.silhouette_subjects:
		if mesh.mesh.resource_name=="Sash knot":
			mesh.set_surface_override_material(0,knot_glaze if sauce else null)

func update_food():
	food=Loadout.food_group(food_preset in [1,3],food_preset in [2,3],Loadout.PROFILES[taste_preset])
var consume_after_hit:=false
var grey:=false
var mode:=1
var pursuit:=true
var dash_step_metres := .105
var targets:Array[CharacterBody3D]=[]
var floor_card:=MeshInstance3D.new()
var primary:CharacterBody3D
var locked:CharacterBody3D
var last_lock:CharacterBody3D
var wall:=StaticBody3D.new()
var motion_total:=0.
var travel:=0.
var collisions:Array=[]
var transitions:Array=[]
var inputs:Array=[]
var seen:Dictionary={}
var effects:Array=[]
var figures=NUMBERS.new()
var panel:=Label.new()
var side:=false
var quiet:=false
var shake_enabled:=true
var hitstop_enabled:=true
var shake:=0.
var shake_vector:=Vector2.ZERO
var shake_age:=0
var target_fx:Dictionary={}
var kicks:Dictionary={}
var recoil_wait:Dictionary={}
var state:="Idle"
var age:=0
var shown:="Idle"
var visual_hold:=0
var hold_next:=0
var shot_dir:=Vector3.RIGHT
var heading_input:=Vector3.ZERO
var last_motion:=Vector3.ZERO
var review_name:=""
var fixed_ink_camera:=false
var pointer_override:=Vector2.INF
var press_pixel:=Vector2.INF
var queued_axis:=Vector3.ZERO
var hovered:CharacterBody3D
var hover_clear:=false
var preview_axis:=Vector3.RIGHT
var body_echo=preload('res://shared/body_echo.gd').new()
var mantle=preload('res://shared/mist_mantle.gd').new()
var guide_on:=false
var crusts:Dictionary={}
var guide=preload('res://aim_guide.gd').new()
var range_pointer=preload("res://reach_pointer.gd").new()
var pointer_on := true
var surface_on := false # Historical comparison replays opt in.
var nearest_seal := true
var edges_on := true
var enemy_hints := {}
var group_trial := false
var group_start := 0
var flour_level := 0.
var flour_target:CharacterBody3D
var trace:Array=[]
var recording:=false
var recording_dir:=""
var recording_id:=""
var driver
var preset:=0
var dress:=0
var flat:=false
var test_aim:=Vector3.ZERO
var max_step_turn:=0.
var pending_attack:=false
var pending_dodge:=false
var pending_hurt:=false
var shoulder_before:=Vector3.ZERO
var last_world_tip:=Vector3.ZERO
var active_anchor:=Vector3.ZERO
var blocked_step:=false
var clip_lock:=""
var prepared_from_idle:=false

func _ready():
	super()
	primary=bob as CharacterBody3D
	floor_body.collision_layer=0
	floor_body.collision_mask=0
	add_capsule(hero, .29,1.6)
	add_capsule(primary,.39,1.06)
	targets.append(primary)
	var second:=CharacterBody3D.new()
	second.name="BOB_2"
	second.add_child(BOB.instantiate())
	add_capsule(second,.39,1.06)
	add_child(second)
	targets.append(second)
	create_wall()
	wall.collision_layer|=4
	for target in targets:
		add_pick_surface(target)
		prepare_crust(target)
		prepare_enemy_hint(target)
	floor_card.mesh=PlaneMesh.new()
	floor_card.mesh.size=Vector2(26,20)
	var floor_paint:=StandardMaterial3D.new()
	floor_paint.albedo_color=Color("bec3b0")
	floor_card.material_override=floor_paint
	floor_card.position.y=-.02
	add_child(floor_card)
	var layer:=CanvasLayer.new()
	add_child(layer)
	layer.add_child(guide)
	guide.arena=self
	guide.mouse_filter=Control.MOUSE_FILTER_IGNORE
	guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(figures)
	figures.camera=camera
	figures.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	panel.position=Vector2(24,20)
	panel.add_theme_constant_override("outline_size",5)
	panel.add_theme_color_override("font_outline_color",Color("293d39"))
	panel.add_theme_font_size_override("font_size",18)
	fact_created.connect(on_fact)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--run="): recording_id=arg.trim_prefix("--run=")
		if arg.begins_with("--evidence="): recording_dir=arg.trim_prefix("--evidence=")
	add_child(body_echo)
	body_echo.setup(rig)
	add_child(mantle)
	add_child(range_pointer)
	add_child(sauce_drops)
	add_child(pressure)
	reset_case()
	if recording_id!="":
		recording=true
		driver=preload("res://replay.gd").new()
		driver.setup(self,recording_id)

func add_capsule(node:PhysicsBody3D,radius:float,height:float):
	var shape:=CapsuleShape3D.new()
	shape.radius=radius
	shape.height=height
	var col:=CollisionShape3D.new()
	col.shape=shape
	col.position.y=height/2.+.02
	node.add_child(col)
	node.collision_layer=2
	node.collision_mask=2

func create_wall():
	wall.name="StoneBarrier"
	var box:=BoxShape3D.new()
	box.size=Vector3(.20,1.60,2.1)
	var collider:=CollisionShape3D.new()
	collider.shape=box
	wall.add_child(collider)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=BoxMesh.new()
	mesh.mesh.size=box.size
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("52685b")
	mesh.material_override=paint
	wall.add_child(mesh)
	wall.position=Vector3(3.65,.8,-1.7)
	wall.collision_layer=2
	wall.collision_mask=2
	add_child(wall)

func reset_case():
	sauce_drops.reset()
	mouse_edges.clear()
	charge_pose_age=-1
	pressure.reset()
	group_trial=false
	for hint in enemy_hints.values():hint.stop_move()
	mantle.has_pose=false
	update_food()
	consume_after_hit=false
	style="idle"
	cursor=0
	grace=0
	committed=false
	buffered=false
	dash_ticks=0
	visual_hold=0
	hold_next=0
	pending_attack=false
	pending_dodge=false
	pending_hurt=false
	charge_ticks=-1
	rig.planted=""
	rig.footholds.clear()
	rig.swing_leg=""
	state="Idle"
	age=30
	locked=null
	last_lock=null
	bob=primary
	hero.position=ORIGIN
	primary.position=TARGET
	targets[1].position=Vector3(2.8,0,-.8)
	for target in targets:
		target.visible=true
		for obj in target.find_children("*","StaticBody3D",true,false):obj.collision_layer=4
		target.collision_layer=2
		target.collision_mask=2
		target_fx.erase(target)
		for item in crusts.get(target,[]):
			for parameter in ["compression","flash","warmth"]:
				item.paint.set_shader_parameter(parameter,0.)
		kicks.erase(target)
		recoil_wait.erase(target)
		if target!=primary: target.get_child(0).scale=Vector3.ONE
	body.scale=Vector3.ONE
	wall.position=Vector3(3.65,.8,-1.7)
	shot_dir=Vector3.RIGHT
	facing=Vector3.RIGHT
	queued_axis=Vector3.ZERO
	press_pixel=Vector2.INF
	rig.rotation.y=PI/2
	rig.capture_entry("idle",12.)
	shake=0.
	for item in contacts: item.material_overlay=null
	for i in range(2,targets.size()):remove_target(targets[i])

func prepare_enemy_hint(target:CharacterBody3D):
	var hint:=preload("res://shared/enemy_hint.gd").new()
	target.add_child(hint)
	hint.setup(target.get_child(0))
	enemy_hints[target]=hint

func place_group_trial():
	reset_case()
	while targets.size()<4:
		var target:=CharacterBody3D.new()
		target.name="BOB_%d"%(targets.size()+1)
		target.add_child(BOB.instantiate())
		add_capsule(target,.39,1.06)
		add_child(target)
		targets.append(target)
		add_pick_surface(target)
		prepare_crust(target)
		prepare_enemy_hint(target)
	hero.position=Vector3(-1.55,0,.4)
	var offsets:=[Vector3(1.16,0,-.36),Vector3(1.54,0,.67),Vector3(2.70,0,-.74),Vector3(3.,0,.76)]
	for i in targets.size():
		var target:=targets[i]
		target.position=hero.position+offsets[i]
		target.show()
		target.collision_layer=2
		target.collision_mask=2
		for pick in target.find_children("*","StaticBody3D",true,false):pick.collision_layer=4
	group_trial=true
	group_start=world_tick
	look_mode=true
	cursor=0
	camera_step()

func remove_target(target:CharacterBody3D):
	enemy_hints[target].stop_move()
	target.hide()
	if target==hovered:hovered=null
	for obj in target.find_children("*","StaticBody3D",true,false):obj.collision_layer=0
	target.collision_layer=0
	target.collision_mask=0
	kicks.erase(target)
	recoil_wait.erase(target)
	if locked==target: locked=null

func add_pick_surface(target:CharacterBody3D):
	for mesh in target.get_child(0).find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:continue
		var pick:=StaticBody3D.new();pick.collision_layer=4;pick.collision_mask=0
		pick.set_meta("target",target);mesh.add_child(pick)
		var surface:=CollisionShape3D.new();surface.shape=mesh.mesh.create_trimesh_shape();pick.add_child(surface)
func pointer_position()->Vector2:
	return pointer_override if pointer_override!=Vector2.INF else get_viewport().get_mouse_position()
func pointer_axis(pixel:Vector2)->Vector3:
	# Reconstruct the orthographic ray using the unshaken camera transform.
	var px:=pixel-get_viewport().get_visible_rect().size*.5
	var metres:=camera.size/get_viewport().get_visible_rect().size.y
	var origin:=camera.global_position+(camera.global_basis.x*px.x-camera.global_basis.y*px.y)*metres
	var ray:Vector3=-camera.global_basis.z
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+ray*80.,4)
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	hovered=null
	if not hit.is_empty() and hit.collider.has_meta("target"):
		var target:CharacterBody3D=hit.collider.get_meta("target")
		if targetable(target):hovered=target
	var point:Vector3=hovered.position if hovered else origin+ray*(-origin.y/minf(-.001,ray.y))
	point.y=hero.position.y
	if hero.position.distance_to(point)>.17:aim_cache=hero.position.direction_to(point)
	return aim_cache
func face_input()->Vector3:
	if test_aim!=Vector3.ZERO:return test_aim.normalized()
	if not look_mode:return facing
	return pointer_axis(pointer_position())
func get_aim()->Vector3: return face_input()
func committed_aim()->Vector3: return shot_dir
func selectable(target:CharacterBody3D,axis:Vector3)->bool:
	if not is_instance_valid(target) or not targetable(target): return false
	var delta:=target.position-hero.position
	return delta.length()<=2.55 and delta.length()>.01 and axis.angle_to(delta)<=deg_to_rad(12. if look_mode else 36.)
func select_target(axis:Vector3)->CharacterBody3D:
	if mode!=2 and grace>0 and selectable(last_lock,axis): return last_lock
	var best:CharacterBody3D
	var score:=INF
	for target in targets:
		if not selectable(target,axis): continue
		var delta:=target.position-hero.position
		var rank:=axis.angle_to(delta)*1.8+delta.length()*.28-(.14 if target==last_lock else 0.)
		if rank<score:
			best=target
			score=rank
	return best
func limited_yaw(a:Vector3,b:Vector3,cap:float)->Vector3:
	var y:=atan2(a.x,a.z)
	var n:=rotate_toward(y,atan2(b.x,b.z),cap)
	return Vector3(sin(n),0,cos(n))
func begin_attack():
	prepared_from_idle=state=="Idle"
	
	var aim:=queued_axis if look_mode and queued_axis!=Vector3.ZERO else face_input()
	queued_axis=Vector3.ZERO
	locked=select_target(aim)
	last_lock=locked
	clip_lock=str(locked.name) if locked else ""
	super()
	shot_dir=aim
	if locked and not look_mode:
		shot_dir=limited_yaw(aim,hero.position.direction_to(locked.position),deg_to_rad(5. if look_mode else 14.))
	direction=shot_dir
	travel=0.
	rig.contact_point=Vector3.INF
	rig.contact_strike=0
	rig.step_needed=pursuit and is_instance_valid(locked) and hero.position.distance_to(locked.position)>1.93 and not obstructed(locked)
	rig.capture_entry("thrust" if style=="hand" else style,float(STEPS[style][0]))
	enter("Attack")
	inputs.append({"f":world_tick,"take":style,"target":clip_lock,"blend":rig.blend_ticks,"entry":Array(rig.entry)})
func finish_attack(cancelled:bool):
	var before:=style
	super(cancelled)
	if style=="idle" and not cancelled:
		rig.capture_entry("return",22.)
		
		enter("Combat Return")
		inputs.append({"f":world_tick,"return_from":before,"length":rig.blend_ticks})
func enter(s:String):
	transitions.append({"f":world_tick,"from":state,"to":s,"action":action})
	state=s
	age=0
func begin_dodge():
	if dash_ticks>0: return
	var dir:=heading_input if heading_input.length_squared()>.01 else -shot_dir
	if style!="idle": finish_attack(true)
	clear_input()
	dash_dir=dir.normalized()
	facing=dash_dir
	rig.rotation.y=atan2(dash_dir.x,dash_dir.z)
	queued_axis=Vector3.ZERO
	dash_ticks=DASH_DURATION_TICKS
	hold_next=0
	visual_hold=0
	rig.capture_entry("dodge",5.)
	enter("Dodge")
	ink.burst("dodge",hero.position,dash_dir)
	sound("dodge")
func hurt_probe():
	if dash_ticks>0: return
	if style!="idle": finish_attack(true)
	clear_input()
	visual_hold=0
	hold_next=0
	rig.capture_entry("hurt",4.)
	enter("Hit Reaction")
func phase_for(s:String,t:int)->String:
	if not STEPS.has(s): return state
	var windows:Array=STEPS[s][2]
	if windows.is_empty():return "Drive" if t<5 else "Follow-through" if t<12 else "Attack Recovery"
	if s=="double" and t>=8 and t<12: return "Half Return" if t<11 else "Drive 2"
	if t<int(STEPS[s][0]): return "Anticipation"
	for w in windows:
		if t>=w[0] and t<w[1]: return "Contact"
	if t<windows[0][0]: return "Drive"
	return "Follow-through" if t<windows[-1][1]+3 else "Attack Recovery"

func obstructed(target:CharacterBody3D)->bool:
	return blocked_toward(target.position)
func blocked_toward(point:Vector3)->bool:
	var excluded:Array[RID]=[hero.get_rid()]
	for enemy in targets:excluded.append(enemy.get_rid())
	var q:=PhysicsRayQueryParameters3D.create(hero.position+Vector3.UP*.70,point+Vector3.UP*.70,2,excluded)
	var h:=get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty()

func update_reach_hints(dt:float):
	var available:=state not in ["Dodge","Hit Reaction"]
	var attack:String=(SAUCED if sauce else BASE)[cursor] if style=="idle" else style
	var thrust:=attack in ["thrust","double"]
	var heavy:=attack in ["heavy","sauce3"]
	var axis:=preview_axis if style=="idle" else shot_dir
	if pointer_on and available:
		range_pointer.point(hero.position,axis,.58 if style!="idle" else 1.)
	else:
		range_pointer.hide()
	var next_delivery:=style=="idle" and charge_ticks<=30
	if STEPS.has(style) and not STEPS[style][2].is_empty():
		next_delivery=tick<int(STEPS[style][2][-1][1])
	var candidate:CharacterBody3D
	var best:=INF
	for target in targets:
		var hint=enemy_hints[target]
		var reachable:=available and next_delivery and targetable(target) and in_melee_range(target.position-hero.position,axis,thrust,heavy) and not obstructed(target)
		if reachable and style!="idle":
			reachable=false
			for i in STEPS[style][2].size():
				if tick<int(STEPS[style][2][i][1]) and not hit_strikes.get(i+1,{}).has(target):
					reachable=true
					break
		var edge:int=hint.Edge.NONE
		if edges_on and targetable(target):
			if hint.windup():edge=hint.Edge.WARNING
			elif available and next_delivery:edge=hint.Edge.NEAR if reachable else hint.Edge.FAR
		hint.set_edge(edge)
		if surface_on and reachable and (nearest_seal or target==hovered):
			var dist:=target.position.distance_to(hero.position)
			# Prevent ties and sub-centimetre position changes repainting a crowd.
			var score:=dist-(.035 if target==flour_target else 0.)
			if score<best:
				candidate=target
				best=score
	if flour_target!=candidate:
		if is_instance_valid(flour_target):
			for item in crusts[flour_target]: item.paint.set_shader_parameter("flour_hint",0.)
		flour_target=null
		flour_level=0.
	flour_target=candidate
	if not is_instance_valid(flour_target): return
	flour_level=move_toward(flour_level,1.,dt*12.)
	var normal:Vector3=hero.position.direction_to(flour_target.position)
	# Move the flour onto the crown shoulder visible from above, still on
	# the incoming side even if that side faces away from the camera.
	var camera_side:=camera.global_basis.z.slide(Vector3.UP).normalized()
	var hint_axis:=(normal-camera_side*.45).normalized()
	var rim:=crust_contact(flour_target,hint_axis,.953)
	for item in crusts[flour_target]:
		item.paint.set_shader_parameter("hint_center",rim)
		item.paint.set_shader_parameter("rectangular_seal",nearest_seal)
		item.paint.set_shader_parameter("hint_side",Vector2(-hint_axis.z,hint_axis.x))
		item.paint.set_shader_parameter("flour_hint",flour_level)
	if flour_level==0.: flour_target=null
func melee_targets(thrust:bool,heavy:bool)->Array:
	var victims:Array[CharacterBody3D]=[]
	for target in targets:
		if targetable(target) and in_melee_range(target.position-hero.position,direction,thrust,heavy) and not obstructed(target):
			victims.append(target)
	victims.sort_custom(func(a:CharacterBody3D,b:CharacterBody3D):return hero.position.distance_squared_to(a.position)<hero.position.distance_squared_to(b.position))
	return victims
func in_melee_range(delta: Vector3, axis: Vector3, thrust: bool, heavy: bool) -> bool:
	if active_weapon_id.is_empty():
		return delta.length() <= .94 and delta.dot(axis) >= .10 and delta.angle_to(axis) <= deg_to_rad(46.)
	return MuyeReach.contains(delta,axis,thrust,heavy)
func move_attack_body():
	var step:=0.
	var drive:bool=(style=="sweep" and tick>=5 and tick<=10) or (style=="thrust" and tick>=2 and tick<=6) or (style=="double" and ((tick>=3 and tick<=6) or (tick>=10 and tick<=14))) or (style=="heavy" and tick>=8 and tick<=17)
	if style.begins_with("sauce"):
		for window in STEPS[style][2]:
			if tick>=window[0]-2 and tick<window[1]:drive=true
	if pursuit and drive and is_instance_valid(locked) and targetable(locked) and not obstructed(locked):
		var delta:=locked.position-hero.position
		var budget:float=PATH_BUDGET[style]*(.48 if style=="double" and tick<8 else 1.)
		if delta.length()<=2.65 and delta.angle_to(shot_dir)<deg_to_rad(32.) and heading_input.dot(shot_dir)>-.45:
			step=minf(minf(maxf(0.,delta.dot(shot_dir)-1.47),maxf(0.,budget-travel)),.062 if style=="heavy" else .052)
	var applied := apply_attack_displacement(step)
	travel+=applied
	motion_total+=applied

func apply_attack_displacement(pursuit_step: float) -> float:
	var phase_name := phase_for(style, tick)
	var weight := .5 if phase_name == "Anticipation" else (.65 if phase_name == "Attack Recovery" else .21)
	var requested := heading_input * .054 * weight + shot_dir * pursuit_step
	var before:=hero.position
	step_hero(requested.limit_length(.078))
	return minf(pursuit_step, maxf(0., (hero.position - before).dot(shot_dir)))
func hero_destination(point:Vector3)->Vector3:
	return project_ground(point,.29)
func step_hero(delta:Vector3):
	var dest:=hero_destination(hero.position+delta)
	var desired:=dest-hero.position
	blocked_step=desired.distance_to(delta)>.00001
	if desired.length_squared()<1e-12: return
	var col:=hero.move_and_collide(desired)
	if col:
		blocked_step=true
		var lateral:=col.get_remainder().slide(col.get_normal())
		if lateral.length_squared()>1e-9: hero.move_and_collide(lateral)
		if recording: collisions.append({"f":world_tick,"body":str(col.get_collider().name)})
func apply_recoil_and_notify(fact:Dictionary,dir:Vector3,push:float):
	var victim:=get_node(NodePath(str(fact.target)))
	kicks[victim]=Vector3(kicks.get(victim,Vector3.ZERO))+dir*push
	recoil_wait[victim]=5 if style=="heavy" else 2
func on_strike(_fact:Dictionary,_brush:String,_closing:int): pass # signal subscriber owns the brush
func on_fact(e:Dictionary):
	if e.kind=="wave":pressure.release_wave(hero.position,e.power)
	if e.get("source","melee")!="melee":
		if e.kind=="damage" and not e.get("flow_damage",false):
			var recipient:=get_node_or_null(NodePath(str(e.get("target",primary.name)))) as Node3D
			if recipient:figures.stamp(recipient.position+Vector3.UP*1.03,int(e.amount),false)
		if e.kind=="hit" and e.has("target"):
			var recipient:=get_node(NodePath(str(e.target))) as CharacterBody3D
			var impulse:=Vector3(e.incoming[0],e.incoming[1],e.incoming[2]) if e.has("incoming") else hero.position.direction_to(recipient.position)
			var rim:=crust_contact(recipient,impulse)
			for item in crusts[recipient]:
				item.paint.set_shader_parameter("contact_local",item.mesh.to_local(rim))
				item.paint.set_shader_parameter("impulse_local",item.mesh.global_basis.inverse()*impulse)
			var depth:float={"tomato":.19,"egg":.16,"hot_egg":.22,"wave":.14}.get(e.source,.12)
			enemy_hints[recipient].press_body(impulse,depth)
			target_fx[recipient]={"age":0,"hold":2,"power":.68,"direction":impulse,"body_press":depth}
		return
	if seen.has(e.id): return
	seen[e.id]=true
	if e.kind=="strike":
		var brush:String=("thrust2" if e.strike==2 else "thrust1") if style in ["double","thrust"] else ("heavy" if style=="heavy" else "sweep")
		if style.begins_with("sauce"):brush="sauce_heavy" if style=="sauce3" else "sauce_sweep"
		if style.begins_with("sauce"):
			sauce_drops.fling_count=3 if style=="sauce3" else 2
			sauce_drops.fling_axis=direction
		if style != "hand":
			ink.open_stroke(brush,e,rig.loaf.global_transform,STEPS[style][2][e.strike-1][1])
		sound("sauce" if style.begins_with("sauce") else brush,-13,1.13 if style=="sauce2" and e.strike==2 else 1.)
		effects.append({"f":world_tick,"event":e.id,"kind":"swing","strike":e.strike,"action":action})
	elif e.kind=="hit":
		var victim:=get_node(NodePath(str(e.target))) as CharacterBody3D
		if enemy_hints[victim]!=victim and enemy_hints[victim].move_age>=0:enemy_hints[victim].stop_move()
		var tier:int=POWER[style]
		if style=="double" and e.strike==2: tier=1
		var duration:int=[1,2,6][tier] if hitstop_enabled else 0
		hold_next=duration
		active_anchor=crust_contact(victim,direction)
		var first_contact:bool=hit_strikes[e.strike].size()==1
		if first_contact:
			rig.contact_point=active_anchor+direction*(.038 if tier==0 else .055)
			rig.contact_strike=e.strike
		for item in crusts.get(victim,[]):
			item.paint.set_shader_parameter("contact_local",item.mesh.to_local(active_anchor))
			item.paint.set_shader_parameter("impulse_local",item.mesh.global_basis.inverse()*direction)
			item.paint.set_shader_parameter("compression",[.038,.066,.155][tier])
		var depth:=.25 if tier==2 else 0.
		enemy_hints[victim].press_body(direction,depth)
		target_fx[victim]={"age":0,"hold":duration,"power":[.50,.73,1.][tier],"direction":direction,"body_press":depth}
		shake=[.012,.029,.055][tier] if shake_enabled else 0.
		shake_age=0
		shake_vector=Vector2(direction.dot(camera.global_basis.x),direction.dot(camera.global_basis.y))+Vector2(0,.25)
		ink.paint_contact(e,style,active_anchor,direction, .65+.27*tier)
		if style=="heavy":bake_crumbs(active_anchor,direction)
		if first_contact or effects.is_empty() or effects.back().f!=world_tick:
			sound("heavy_hit" if tier==2 else "hit",-11,1.12 if tier==0 else .92)
		effects.append({"f":world_tick,"event":e.id,"kind":"impact","action":action,"strike":e.strike,"tier":tier,"stop":duration,"shake_m":shake,"anchor":str(active_anchor)})
	elif e.kind=="damage":
		var victim:=get_node(NodePath(str(e.target))) as CharacterBody3D
		figures.stamp(victim.position+Vector3.UP*1.03,e.amount,style=="heavy")
func prepare_crust(target:CharacterBody3D):
	crusts[target]=[]
	for mesh in target.get_child(0).find_children("*","MeshInstance3D",true,false):
		for index in mesh.mesh.get_surface_count():
			var original=mesh.get_active_material(index) as StandardMaterial3D
			if not original or not original.resource_name.begins_with("Bun crown"):continue
			var paint:=ShaderMaterial.new()
			paint.shader=preload("res://shared/crust.gdshader")
			paint.set_shader_parameter("crust",original.albedo_texture)
			mesh.set_surface_override_material(index,paint)
			crusts[target].append({"mesh":mesh,"paint":paint})

func crust_contact(target:CharacterBody3D,axis:Vector3,height:=.82)->Vector3:
	var center:=target.position+Vector3.UP*height
	var q:=PhysicsRayQueryParameters3D.create(center-axis*1.15,center,4)
	var h:=get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty() and h.collider.get_meta("target",null)==target:return h.position
	return center-axis*.48

func bake_crumbs(origin:Vector3,axis:Vector3):
	var across:=axis.cross(Vector3.UP)
	for i in 3:
		var crumb:=MeshInstance3D.new()
		var chip:=SphereMesh.new()
		chip.radius=.025+.007*i
		chip.height=chip.radius*1.45
		chip.radial_segments=5
		chip.rings=2
		crumb.mesh=chip
		var pigment:=StandardMaterial3D.new()
		pigment.albedo_color=[Color("#ffe8ad"),Color("#c68c40"),Color("#ffefcb")][i]
		pigment.roughness=.95
		crumb.material_override=pigment
		add_child(crumb)
		crumb.position=origin-axis*.045
		var spread:=across*(i-1)*.16-axis*(.08+.05*i)
		var motion:=crumb.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		motion.tween_property(crumb,"position",origin+spread+Vector3.UP*(.10+.045*i),.095).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_property(crumb,"position",origin+spread*1.45+Vector3.DOWN*.055,.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		motion.parallel().tween_property(crumb,"scale",Vector3.ONE*.12,.14)
		motion.tween_callback(crumb.queue_free)
func update_targets():
	if group_trial:
		var elapsed:=world_tick-group_start
		var demo_target:=targets[2 if (elapsed/110)%2==0 else 1]
		if elapsed%110==26 and targetable(demo_target):enemy_hints[demo_target].move_age=0
	for target in targets:
		if not targetable(target): continue
		enemy_hints[target].advance_move(target.position.direction_to(hero.position))
		var kick:Vector3=kicks.get(target,Vector3.ZERO)
		if int(recoil_wait.get(target,0))>0:
			recoil_wait[target]-=1
		elif kick.length_squared()>.000001:
			target.move_and_collide(project_ground(target.position+kick*.27,.51)-target.position)
			kicks[target]=kick*.73
		var model:Node3D=body if target==primary else target.get_child(0)
		if target_fx.has(target):
			var fx:Dictionary=target_fx[target]
			var n:int=maxi(0,fx.age-fx.hold)
			var pulse:float=fx.power*exp(-n*.22)*cos(n*.55)
			var spring:=exp(-n*.15)*cos(n*.38) if n<24 else 0.
			enemy_hints[target].press_body(fx.direction,float(fx.get("body_press",0.))*spring)
			for item in crusts.get(target,[]):
				item.paint.set_shader_parameter("flash",fx.power*maxf(0.,1.-float(fx.age)/(2.+3.*fx.power)))
				item.paint.set_shader_parameter("warmth",fx.power*.48*exp(-.33*fx.age))
				item.paint.set_shader_parameter("compression",(.155 if fx.power>=1. else (.066 if fx.power>.6 else .038))*pulse/fx.power if fx.age<14 else 0.)
			fx.age+=1
			if fx.age>32: target_fx.erase(target)
func after_hero_motion() -> void:
	pass

func camera_step():
	var focus:=Vector3(hero.position.x*.37,.24,hero.position.z*.31)
	camera.size=4.8 if side else 8.4
	camera.position=focus+(Vector3(0,2.1,13.) if side else Vector3(0,9.38,12.))
	if fixed_ink_camera:
		focus=Vector3(-.50,.40,0)
		camera.size=6.8
		camera.position=focus+(Vector3(0,2.4,13.) if recording_id=="bread_side" else Vector3(5.5,9.38,12.))
	if recording_id=="bread_grip":
		focus=rig.loaf.to_global(Vector3(0,0,.11))
		camera.size=.98
		camera.position=focus+rig.global_basis*Vector3(-2.4,1.35,3.7)
	if recording_id in ['palm_front','palm_profile']:
		focus=rig.global_position+Vector3.UP*1.12
		camera.size=1.44
		var angle:=Vector3(.38,.38,3.7) if recording_id=='palm_front' else Vector3(3.7,.52,.30)
		camera.position=focus+rig.global_basis*angle
	camera.look_at(focus)
	landscape.visible=not side
	floor_card.visible=side
	var envelope:=shake*exp(-.35*shake_age)*cos(float(shake_age)*1.45)
	camera.h_offset=shake_vector.x*envelope
	camera.v_offset=shake_vector.y*envelope
	shake_age+=1
func set_grey(on:bool):
	grey=on
	flat=false
	rig.set_silhouette(false)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("858984")
	mat.roughness=.94
	for mesh in rig.silhouette_subjects: mesh.material_override=mat if on else null
func set_flat(on:bool):
	flat=on
	grey=false
	rig.set_silhouette(on)
func locomote():
	if state=="Dodge":
		facing=dash_dir
		step_hero(dash_dir * dash_step_metres)
		dash_ticks-=1
		if dash_ticks<=0:
			rig.capture_entry("guard",5.)
			enter("Idle")
		return
	var gain:=.65 if state=="Combat Return" else (.18 if state=="Hit Reaction" else 1.)
	step_walk(gain)
	if state=="Combat Return" and age>rig.blend_ticks:
		if heading_input==Vector3.ZERO:facing=shot_dir
		rig.capture_entry("idle",4.)
		enter("Idle")
	elif state=="Hit Reaction" and age>=13:
		rig.capture_entry("guard",5.)
		enter("Idle")
	elif state=="Guard" and age>=38:
		rig.capture_entry("idle",12.)
		enter("Idle")

func step_walk(gain: float) -> void:
	step_hero(heading_input * .054 * gain)

func update_move_facing() -> void:
	if heading_input != Vector3.ZERO:
		facing = heading_input

func pose_facing(visual_key: String) -> Vector3:
	if state == "Dodge": return dash_dir
	if visual_key == "charge": return face_input()
	if state == "Attack" or (state == "Combat Return" and heading_input == Vector3.ZERO):
		return shot_dir
	return facing

func _physics_process(_dt):
	world_tick+=1
	if recording: driver.before_tick(self)
	if consume_after_hit and style=="double" and tick==9:
		pending_dodge=true
		consume_after_hit=false
	heading_input=walk(movement_input())
	update_move_facing()
	if pending_hurt: hurt_probe()
	if pending_dodge: dodge_request=true
	if charge_ticks>=0:charge_ticks+=1
	if charge_ticks==120 and not pending_dodge and state!="Hit Reaction":
		pressure.full()
		sound("charge_full",-8.)
		if recording:effects.append({"kind":"full_charge","f":world_tick})
	for edge in mouse_edges:
		if pending_dodge or state=="Hit Reaction":break
		if edge.down:
			if look_mode and dash_ticks==0 and (style=="idle" or tick>=int(STEPS[style][1])-5):
				queued_axis=pointer_axis(edge.pixel)
			press_attack()
		else:
			if charge_ticks>=0 and look_mode:queued_axis=pointer_axis(edge.pixel)
			release_attack()
	mouse_edges.clear()
	if pending_attack and not pending_dodge and state!="Hit Reaction":
		if look_mode and dash_ticks==0 and (style=="idle" or tick>=int(STEPS[style][1])-5):
			queued_axis=pointer_axis(press_pixel) if press_pixel!=Vector2.INF else face_input()
		press_attack()
	if pending_release and not pending_dodge and state!="Hit Reaction":
		if charge_ticks>=0:queued_axis=face_input()
		release_attack()
	pending_release=false
	press_pixel=Vector2.INF
	pending_attack=false
	pending_hurt=false
	pending_dodge=false
	var from:=hero.position
	blocked_step=false
	update_targets()
	advance_waves()
	advance_projectiles()
	var pose_style:=style
	var pose_frame:=tick
	if style!="idle":
		if not look_mode and mode!=0 and not committed and locked and targetable(locked):
			var aim:=face_input()
			var desired:=hero.position.direction_to(locked.position) if selectable(locked,aim) else aim
			var bounded:=limited_yaw(direction,desired,deg_to_rad(6. if look_mode else 16.))
			var corrected:=limited_yaw(shot_dir,bounded,deg_to_rad(2.))
			max_step_turn=maxf(max_step_turn,rad_to_deg(shot_dir.angle_to(corrected)))
			shot_dir=corrected
		advance_action()
		if state=="Dodge": locomote()
	else:
		if dodge_request:
			dodge_request=false
			begin_dodge()
		locomote()
		if grace>0: grace-=1
		elif committed: cursor=0
	last_motion=hero.position-from
	after_hero_motion()
	move_blend=move_toward(move_blend,clampf(last_motion.length()/.054,0.,1.),.14)
	phase+=.022+move_blend*.25
	shown=phase_for(pose_style,pose_frame) if pose_style!="idle" else state
	var visual_key:="thrust" if pose_style=="hand" else pose_style
	var visual_tick:=float(pose_frame)
	
	if state in ["Dodge","Hit Reaction"] or pose_style=="idle":
		visual_key={"Combat Return":"return","Idle":"idle","Guard":"guard","Dodge":"dodge","Hit Reaction":"hurt"}.get(state,"guard")
		visual_tick=age
		shown=state
	if charge_ticks>=0 and pose_style=="idle":
		if charge_pose_age<0:rig.capture_entry("charge",22.)
		charge_pose_age+=1
		visual_key="charge"
		visual_tick=charge_pose_age
		shown="蓄酱" if charge_ticks>30 else "提棍"
	else:charge_pose_age=-1
	if visual_hold>0 and state not in ["Dodge","Hit Reaction"] and not (pose_style=="double" and pose_frame in [9,10,11,12]):
		visual_hold-=1
		rig.keep_planted_during_hold()
	else:
		rig.want_support=state not in ["Dodge"]
		var pose_axis := pose_facing(visual_key)
		rig.pose(pose_axis,move_blend,phase,visual_key,visual_tick,float(age)/DASH_DURATION_TICKS if state=="Dodge" else -1.,clampf(charge_ticks/120.,0.,1.),sauce)
	body_echo.advance(rig,last_motion.length(),state=="Dodge",state=="Idle" and heading_input!=Vector3.ZERO)
	mantle.advance(rig,_dt,flat or grey)
	if hold_next>0:
		visual_hold=hold_next
		hold_next=0
	ink.stroke_origin=hero.position
	ink.paint_motion(rig.loaf.global_transform,action,pose_frame,world_tick)
	sauce_drops.advance(_dt,rig.loaf,sauce_slot if sauce else -1,state=="Idle")
	pressure.advance(rig.loaf,hero.position,charge_ticks,camera)
	camera_step()
	preview_axis=face_input()
	hover_clear=is_instance_valid(hovered) and targetable(hovered) and not obstructed(hovered)
	update_reach_hints(_dt)
	guide.queue_redraw()
	panel.visible=not quiet
	panel.text="木叶 · B 路线     %s    |    %s\nWASD 移动   左键 攻击   空格 闪避    V 侧视    X 剪影    R 重置    H 帮助"%[["A 起手锁向","B 前摇修正","C 分段重选"][mode],shown]
	if help: panel.text+="\n1/2/3 索敌   Tab 鼠标/面朝   L 追击     J 受击   K 移除目标\nT 双刺   Y 自动插闪   M 灰模   I 身形墨影   P 判定线   N 飘字及界面   F 震屏"
	if help: panel.text+="   B 墨雾披风"
	if help: panel.text+="\n4 动作定尺 %s    6 攻击朝向墨弧 %s"%[on_label(rig.calibrated),on_label(pointer_on)]
	if help: panel.text+="\n7 / 8 / 9 直刺试位    准备好后左键出手"
	if help: panel.text+="\n0 四敌试位    O 敌人轮廓 %s"%on_label(edges_on)
	panel.text+="\nQ 调味：%s    E 食材：%s    U 味觉：%s"%[("番茄吐司酱·"+["前段","中段","末段"][sauce_slot]) if sauce else "原味",PANTRY[food_preset],TASTES[taste_preset]]
	if sauce:panel.text+="    短按横扫 / 按住蓄力，松开发波"
	if recording: driver.after_tick(self)
	if state=="Attack" and style!=pose_style and style!="idle":
		rig.capture_entry(style,float(STEPS[style][0]))
		inputs.back().entry=Array(rig.entry)
		inputs.back().blend=rig.blend_ticks
	if state=="Combat Return" and pose_style!="idle":
		rig.entry=rig.current_pose.duplicate()
		rig.momentum=rig.pose_velocity.duplicate()
	age+=1
var help:=false
func on_label(value:bool)->String: return "开" if value else "关"
func place_reach_trial(distance:float,with_step:bool):
	reset_case()
	remove_target(targets[1])
	cursor=1
	pursuit=with_step
	look_mode=true
	primary.position=Vector3(.85,0,.45)
	hero.position=primary.position-Vector3.RIGHT*distance
	rig.last_pos=Vector3.INF
	rig.walk_mix=0.
	camera_step()
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		mouse_edges.clear()
		clear_input()
		pending_release=false
		pending_attack=false
		pending_dodge=false
		buffered=false
		queued_axis=Vector3.ZERO
		press_pixel=Vector2.INF
func _unhandled_input(e):
	if recording: return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		mouse_edges.append({"down":e.pressed,"pixel":e.position})
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_SPACE: pending_dodge=true
		KEY_Q: equip_slot((sauce_slot+2)%4-1)
		KEY_E:
			if style=="idle" and charge_ticks<0:
				food_preset=(food_preset+1)%4
				update_food()
		KEY_U:
			if style=="idle" and charge_ticks<0:
				taste_preset=(taste_preset+1)%3
				update_food()
		KEY_1,KEY_2,KEY_3: mode=e.physical_keycode-KEY_1
		KEY_4:
			rig.calibrated=not rig.calibrated
			ink.calibrated=rig.calibrated
		KEY_6: pointer_on=not pointer_on
		KEY_0: place_group_trial()
		KEY_O: edges_on=not edges_on
		KEY_7: place_reach_trial(2.22,false)
		KEY_8: place_reach_trial(1.925,false)
		KEY_9: place_reach_trial(2.12,true)
		KEY_V: side=not side
		KEY_X: set_flat(not flat)
		KEY_H: help=not help
		KEY_P: guide_on=not guide_on
		KEY_I: body_echo.enabled=not body_echo.enabled
		KEY_B: mantle.enabled=not mantle.enabled
		KEY_F: shake_enabled=not shake_enabled
		KEY_TAB: look_mode=not look_mode
		KEY_L: pursuit=not pursuit
		KEY_J: pending_hurt=true
		KEY_K: remove_target(last_lock if last_lock else primary)
		KEY_R: get_tree().reload_current_scene()
		KEY_G:
			if style=="idle":
				rig.capture_entry("guard",6.)
				enter("Idle")
		KEY_C:
			dress=1-dress
			rig.setup(dress)
			set_flat(flat)
		KEY_N:
			quiet=not quiet
			figures.visible=not quiet
		KEY_M: set_grey(not grey)
		KEY_T,KEY_Y:
			reset_case()
			cursor=2
			consume_after_hit=e.physical_keycode==KEY_Y
			pending_attack=true













