extends Node3D
## An isolated visual trial, one weapon, one invulnerable practice target. All IDs are local to one trial.
signal fact_created(entry:Dictionary)
const ACTOR=preload("res://shared/actor.gd")
const INK=preload("res://shared/ink_fx.gd")
const BOB=preload("res://shared/bob.glb")
const Impact = preload("res://impact.gd")
const ORIGIN=Vector3(-.95,0,.45)
const TARGET=Vector3(.8,0,.45)
const HP_BASE=100.0
const BASE=["sweep","thrust","double","heavy"]
const SAUCED=["sauce1","sauce2","sauce3"]
# commit, duration, hit windows [open,close), legal dodge windows.
const STEPS={
	"sweep":[6,23,[[8,12]],[[0,7],[15,23]]],"thrust":[3,15,[[4,7]],[[0,4],[9,15]]],
	"double":[4,24,[[5,8],[12,15]],[[0,5],[8,12],[17,24]]],"heavy":[10,36,[[13,19]],[[0,11],[25,36]]],
	"sauce1":[5,21,[[7,11]],[[0,6],[14,21]]],"sauce2":[3,21,[[4,7],[10,13]],[[0,4],[7,10],[15,21]]],
	"sauce3":[9,33,[[11,17]],[[0,10],[22,33]]],"wave":[0,22,[],[[8,22]]],
	"hand":[3,15,[[4,7]],[[0,4],[9,15]]]}
const LABELS={"idle":"候势","sweep":"小横扫","thrust":"单点刺","double":"双点刺","heavy":"重扫","sauce1":"抹酱横扫","sauce2":"左右快扫","sauce3":"重抹","wave":"酱浪","cast":"席卷蚕食"}
const FOOD=["无食材","西红柿","水煮蛋","火辣辣炸蛋","番茄＋水煮蛋","好柿发生"]
var character:=0
var route:=0
var hero:=CharacterBody3D.new()
var bob:Node3D=CharacterBody3D.new()
var rig=ACTOR.new()
var ink=INK.new()
var camera:=Camera3D.new()
var landscape:Node3D
var body:Node3D
var bob_flash := ShaderMaterial.new()
var floor_body:=StaticBody3D.new()
var cam_yaw:=0.0
var review_camera:=false
var close_view:=false
var cam_target:=Vector3.ZERO
var move_override:=Vector2.ZERO
var face_override:=Vector3.ZERO
var facing:=Vector3.RIGHT
var aim_cache:=Vector3.RIGHT
var direction:=Vector3.RIGHT
var look_mode:=true
var sauce:=false
var food:=0
var events:Array[Dictionary]=[]
var recent_damage:Array[Dictionary]=[]
var world_tick:=0
var cooldown:=0
var serial:=0
var action:=0
var strike:=0
var style:="idle"
var tick:=0
var last_pose:=0
var committed:=false
var cursor:=0
var grace:=0
var action_hit:=false
var hit_strikes:Dictionary={}
var closed:=false
var qualified_food:=-1
var hit_parent:=0
var active_weapon_id := "lab_baguette_1"
var first_hit_context: Dictionary = {}
var total_hits:=0
var frozen:=0
var stun:=0
var recoil:=Vector3.ZERO
var squish:=0.0
var envelope:=100
var charge_ticks:=-1
var tap_window_on_press:=false
var dash_ticks:=0
var dash_dir:=Vector3.RIGHT
var dodge_request:=false
var buffered:=false
var phase:=0.0
var move_blend:=0.0
var demo_cancel:=false
var demo_owned:=false
var cast_pose:=0
var projectiles:Array[Dictionary]=[]
var waves:Array[Dictionary]=[]
var winds:Array[Dictionary]=[]
var contacts: Array[MeshInstance3D]=[]
var action_caption:=""
var caption_until:=0
var demo_previous_aim:=Vector3.ZERO
var cast_direction:=Vector3.RIGHT

func _ready():
	landscape=load("res://env_%s/island.tscn"%("a" if route==0 else "b")).instantiate()
	add_child(landscape)
	var environment:=WorldEnvironment.new()
	environment.name="TrialLight"
	environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color("d4dfd0")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("d4dee0")
	environment.environment.ambient_light_energy=0.70
	add_child(environment)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-55,-35,-12)
	sun.light_color=Color("fff1d9")
	sun.light_energy=0.79
	add_child(sun)
	floor_body.name="WalkableEllipse"
	var points:=PackedVector3Array()
	for i in 64:
		var a:=TAU*i/64
		for y in [-.28,0.]: points.append(Vector3(6*cos(a),y,4.2*sin(a)))
	var hull:=ConvexPolygonShape3D.new()
	hull.points=points
	var collider:=CollisionShape3D.new()
	collider.shape=hull
	floor_body.add_child(collider)
	add_child(floor_body)
	hero.name="Traveler"
	hero.position=ORIGIN
	add_child(hero)
	hero.add_child(rig)
	rig.setup(character)
	bob.name="BOB"
	bob.position=TARGET
	add_child(bob)
	body=BOB.instantiate()
	bob.add_child(body)
	bob_flash.shader=preload("res://shared/contact_flash.gdshader")
	add_child(ink)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=8.4
	add_child(camera)
	camera.current=true
	for x in [hero,bob]:
		var decal:=MeshInstance3D.new()
		decal.mesh=PlaneMesh.new()
		decal.mesh.size=Vector2(.91,.53) if x==hero else Vector2(1.44,.99)
		var material:=ShaderMaterial.new()
		material.shader=preload("res://shared/foot.gdshader")
		decal.material_override=material
		decal.position.y=.010
		x.add_child(decal)
		decal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in body.find_children("*","MeshInstance3D",true,false): contacts.append(m)
	update_camera(true)
	rig.pose(facing,0,0,"idle",0,-1,0,false)

func next_id()->int:
	serial+=1
	return serial
func log_event(kind:String,fields:Dictionary={})->Dictionary:
	var entry:={"id":next_id(),"kind":kind,"world":world_tick,"tick":tick,"action":action,"strike":strike,"weapon":active_weapon_id}
	entry.merge(fields,true)
	entry["source_weapon_instance_id"] = entry.get("source_weapon_instance_id", entry.weapon)
	events.append(entry)
	fact_created.emit(entry)
	if kind=="damage":
		recent_damage.append(entry)
		if recent_damage.size()>96: recent_damage.pop_front()
	return entry
func project_ground(p:Vector3,margin:float)->Vector3:
	var x:=6.-margin
	var z:=4.2-margin
	var q:=sqrt(p.x*p.x/(x*x)+p.z*p.z/(z*z))
	return Vector3(p.x/maxf(1,q),0,p.z/maxf(1,q))
func step_hero(delta:Vector3):
	var destination:=project_ground(hero.position+delta,.29)
	var gap:=destination-bob.position
	if gap.length_squared()<.68*.68:
		var normal:=gap.normalized() if gap.length_squared()>.000001 else -facing
		destination=project_ground(bob.position+normal*.68,.29)
	hero.position=destination
func walk(input:Vector2)->Vector3:
	if input.length_squared()<.01: return Vector3.ZERO
	var a:=snappedf(input.angle(),PI/4.)
	return Vector3(cos(a),0,sin(a)).rotated(Vector3.UP,cam_yaw)
func get_aim()->Vector3:
	if face_override.length_squared()>.1: return face_override.normalized()
	if not look_mode: return facing
	var mouse:=get_viewport().get_mouse_position()
	var ray:=camera.project_ray_normal(mouse)
	var hit=Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(mouse),ray)
	if hit!=null and hero.position.distance_to(hit)>.17: aim_cache=hero.position.direction_to(hit)
	return aim_cache
func sound(key:String, db:float=-13, pitch:float=1.):
	var player:=AudioStreamPlayer.new()
	player.stream=load("res://shared/sound/"+key+".wav")
	player.volume_db=db
	player.pitch_scale=pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
func toggle_recipe():
	if style!="idle" or dash_ticks>0: return
	clear_input()
	sauce=not sauce
	cursor=0
	grace=0
func cycle_food():
	if style=="idle": food=(food+1)%FOOD.size()
func clear_input():
	charge_ticks=-1
	buffered=false
	dodge_request=false
	ink.end_field(-1)
func press_attack():
	if dash_ticks>0: return
	if sauce:
		if charge_ticks<0:
			charge_ticks=0
			tap_window_on_press=style=="idle" or tick>=int(STEPS[style][1])-5
		return
	if style!="idle":
		if tick>=int(STEPS[style][1])-5: buffered=true
		return
	begin_attack()
func release_attack():
	if charge_ticks<0: return
	var held:=charge_ticks
	charge_ticks=-1
	ink.end_field(-1)
	if held<=30:
		if style=="idle":begin_attack()
		elif tap_window_on_press or tick>=int(STEPS[style][1])-5:buffered=true
	else:
		# The shortest charged hold is longer than most swings. If it
		# overlaps the very end of the heavy, settle its existing hit set.
		if style!="idle":
			buffered=false
			finish_attack(false)
		launch_wave(clampf((held-30)/90.,0,1))
func begin_attack():
	style="hand" if active_weapon_id.is_empty() else (SAUCED if sauce else BASE)[cursor]
	action=next_id()
	tick=0
	last_pose=0
	strike=0
	action_hit=false
	qualified_food=-1
	hit_parent=0
	first_hit_context = {}
	hit_strikes.clear()
	committed=false
	closed=false
	direction=get_aim()
	action_caption=""
func commit_action():
	if committed: return
	committed=true
	direction=committed_aim()
	cursor=0 if style=="hand" else (cursor+1)%(3 if sauce else 4)
	log_event("commit",{"style":style,"direction":str(direction),"base":weapon_base_damage()})
func finish_attack(cancelled:bool):
	if style=="idle": return
	if cancelled:
		var cancelled_fact:=log_event("cancel",{"committed":committed})
		cancel_attack_stroke(cancelled_fact)
		if style=="double" and hit_strikes.has(1) and not hit_strikes.has(2):
			action_caption="第一刺保留 · 第二刺取消"
			caption_until=world_tick+75
	if style!="wave": close_hit_set()
	if committed: grace=24
	var again:=buffered and not cancelled
	buffered=false
	style="idle"
	if demo_owned: face_override=demo_previous_aim
	demo_owned=false
	demo_cancel=false
	if again: begin_attack()

func cancel_attack_stroke(fact: Dictionary) -> void:
	ink.cancel_stroke(fact)

func dodge(): dodge_request=true
func begin_dodge():
	if dash_ticks>0: return
	var away:=demo_owned
	if style!="idle": finish_attack(true)
	clear_input()
	dash_dir=facing if move_override==Vector2.ZERO else walk(move_override)
	if away: dash_dir=-direction
	dash_ticks=13
	ink.burst("dodge",hero.position,dash_dir)
	sound("dodge")
func start_demo(cancel:bool):
	# A third-step review fixture. It still uses normal acceptance, commit and dodge methods.
	if style!="idle": finish_attack(true)
	clear_input()
	bob.position=TARGET
	hero.position=TARGET-Vector3.RIGHT*1.58
	demo_previous_aim=face_override
	face_override=Vector3.RIGHT
	facing=Vector3.RIGHT
	food=4
	sauce=false
	cursor=2
	demo_cancel=cancel
	demo_owned=true
	begin_attack()
func close_hit_set():
	if closed: return
	closed=true
	if committed and action_hit: trigger_rules(action,qualified_food,hit_parent,first_hit_context)
var food_rng:=RandomNumberGenerator.new()
var look_rng:=RandomNumberGenerator.new()
func weapon_base_damage() -> float:
	if active_weapon_id.is_empty():
		return 30.
	return HP_BASE * (1.5 if sauce else 1.)

func weapon_source(action_id: int, source_key: String) -> Dictionary:
	var attacker := "hand" if active_weapon_id.is_empty() else active_weapon_id
	return {"weapon":active_weapon_id,"original_source":"attack:%s:%d" % [attacker,action_id],
		"source_key":source_key,"sauced":sauce,"base":weapon_base_damage()}

func trigger_rules(a:int,group:int,parent_id:int,origin_context:Dictionary,victims:Array=[]):
	var pool:Array=[]
	if victims.is_empty():
		for per_strike in hit_strikes.values():
			for target in per_strike:
				if targetable(target) and not pool.has(target):pool.append(target)
	else:pool=victims.filter(func(target):return targetable(target))
	if pool.is_empty():return
	for rule in ["tomato","egg"]:
		if (rule=="tomato" and group not in [1,4,5,6,7,8]) or (rule=="egg" and group not in [2,3,4,6,7,8]):continue
		var kind:String="hot_egg" if rule=="egg" and group in [3,7,8] else rule
		var count:int=(3 if group in [5,6,8] else 1) if rule=="tomato" else 2
		var effect_id := next_id()
		var origin_fields := {"weapon":origin_context.weapon,"original_source":origin_context.original_source,
			"source_key":origin_context.source_key,"root_event_id":parent_id,"parent_event_id":parent_id}
		var activation:=log_event("rule",{"action":a,"strike":0,"rule":rule,"parent":parent_id,"effect_id":effect_id}.merged(origin_fields))
		var first:=food_rng.randi_range(0,pool.size()-1)
		var other:=(first+food_rng.randi_range(1,maxi(1,pool.size()-1)))%pool.size()
		var split:bool=rule=="egg" or food_rng.randf()<.5
		var size_order:=look_rng.randi_range(0,count-1)
		for j in count:
			var victim:Node3D=pool[other if split and j%2 else first]
			var id:=next_id()
			var origin:Vector3=rig.launch_point()
			var visual_size:=.83+.34*(float((j+size_order)%count)+look_rng.randf_range(.15,.85))/count
			var lane:float=j-(count-1)*.5
			var provenance := origin_fields.merged({"direct_source":id,"created_by_effect_id":effect_id,"attack_source_key":kind})
			projectiles.append({"id":id,"kind":kind,"from":origin,"pos":origin,"age":0,"life":29+3*j,"lane":lane,"size":visual_size,"sauced":origin_context.sauced,"base":origin_context.base,"action":a,"parent":activation.id,"target":victim.name,"provenance":provenance})
			log_event("spawn",{"action":a,"strike":0,"entity":id,"source":kind,"base":origin_context.base,"parent":activation.id,"from":str(origin),"target":victim.name,"visual_scale":visual_size}.merged(provenance))
func contact_test(thrust:bool,heavy:bool)->bool:
	return preload('res://reach.gd').contains(bob.position-hero.position,direction,thrust,heavy)
func melee_targets(thrust:bool,heavy:bool)->Array:
	return [bob] if contact_test(thrust,heavy) else []
func feedback(dir:Vector3,amplitude:float,push:float,stop:int,fact:Dictionary):
	bob_flash.set_shader_parameter("impact_center",bob.position)
	bob_flash.set_shader_parameter("incoming",dir.normalized())
	bob_flash.set_shader_parameter("strength",.78+.22*amplitude)
	squish=maxf(amplitude,squish if envelope<3 else 0.)
	envelope=0
	stun=maxi(stop,stun)
	recoil+=dir*push
	# Keep the impact strokes on the rim facing the blow. A stamp centered
	# inside the bun was completely occluded in the normal game view.
	ink.paint_contact(fact,style,bob.position-dir*.64+Vector3.UP*.84,dir,amplitude)
func can_dodge_attack() -> bool:
	for window in STEPS[style][3]:
		if tick >= window[0] and tick < window[1]:
			return true
	return false

func advance_action():
	if style=="idle": return
	var step:Array=STEPS[style]
	if tick==step[0]: commit_action()
	if demo_cancel and tick==9: dodge()
	if dodge_request:
		dodge_request=false
		if can_dodge_attack():
			begin_dodge()
			if dash_ticks > 0: return
	move_attack_body()
	var windows:Array=step[2]
	for i in windows.size():
		var w:Array=windows[i]
		if tick<w[0] or tick>=w[1]: continue
		strike=i+1
		var thrust:bool=style in ["thrust","double"]
		var heavy:bool=style in ["heavy","sauce3"]
		var impact_level: int = Impact.MELEE_LEVELS[style]
		if tick==w[0]:
			var strike_fact:=log_event("strike",{"style":style,"impact_level":impact_level})
			var brush:String=("thrust2" if i==1 else "thrust1") if thrust else ("sauce_heavy" if heavy and sauce else ("heavy" if heavy else ("sauce_sweep" if sauce else "sweep")))
			on_strike(strike_fact,brush,w[1])
			
		for victim:Node3D in melee_targets(thrust,heavy):
			var already_hit:Dictionary=hit_strikes.get(strike,{})
			if already_hit.has(victim):continue
			already_hit[victim]=true
			hit_strikes[strike]=already_hit
			var context := weapon_source(action,"melee")
			var he:=log_event("hit",{"source":"melee","target":victim.name,"direct_source":action,
				"original_source":context.original_source,"attack_source_key":"hand" if style=="hand" else "melee",
				"base":context.base,"impact_level":impact_level})
			if not action_hit:
				bob=victim
				qualified_food=food
				hit_parent=he.id
				first_hit_context = context
			action_hit=true
			if style=="double":
				action_caption="第一刺命中 · 收腕" if strike==1 else "第二刺命中 · 一次动作"
				caption_until=world_tick+42
			total_hits+=1
			var multiplier := 1.5 if heavy else (.65 if thrust else 1.)
			log_event("damage",{"source":"melee","target":victim.name,"amount":context.base * multiplier,"base":context.base,
				"parent":he.id,"impact_level":impact_level,"incoming":[direction.x,direction.y,direction.z]})
			
			apply_recoil_and_notify(he,direction,.47 if heavy else (.07 if thrust else .18))
			
	if not windows.is_empty() and tick==windows.back()[1]: close_hit_set()
	last_pose=tick
	tick+=1
	if tick>=step[1]: finish_attack(false)

func launch_wave(u:float):
	begin_attack()
	style="wave"
	rig.capture_entry("wave",3.)
	committed=true
	cursor=0
	log_event("commit",{"style":"wave","direction":str(direction)})
	var id:=next_id()
	var wave:=log_event("wave",{"power":u,"entity":id})
	waves.append({"id":id,"from":hero.position,"dir":direction,"age":0,"u":u,"action":action,"effect":wave.id,"victims":[],"group":food,"parent":0,"context":weapon_source(action,"wave")})
	sound("sauce",-9,.86)
func cast_wind():
	if cooldown>0 or dash_ticks>0: return
	var dir:=get_aim()
	cast_direction=dir
	cooldown=1800
	cast_pose=16
	var id:=next_id()
	var event:=log_event("cast",{"action":0,"strike":0,"base":HP_BASE,"entity":id,"direction":str(dir)})
	winds.append({"id":id,"pos":hero.position,"dir":dir,"age":0,"base":HP_BASE,"parent":event.id})
	ink.burst("cast",hero.position,dir)
	sound("cast")
func advance_winds():
	for k in range(winds.size()-1,-1,-1):
		var w:Dictionary=winds[k]
		w.age+=1
		w.pos+=w.dir*(1.02/60.)
		var delta:Vector3=w.pos-bob.position
		var dist:=delta.length()
		if dist<=2.21 and dist>.0001:
			bob.position=project_ground(bob.position+delta.normalized()*minf(dist,1.53*pow(dist/2.21,2)/60.),.51)
		if w.age%60==0:
			var e:=log_event("wind_tick",{"entity":w.id,"action":0,"strike":0,"parent":w.parent,"inside":dist<=2.21,"n":w.age/60})
			if dist<=2.21:
				var dmg:=log_event("damage",{"source":"wind","action":0,"strike":0,"amount":5*w.base,"parent":e.id})
				feedback(w.dir,.32,0,1,dmg)
				sound("tick",-15)
		if w.age%120==1: sound("wind",-19)
		ink.field("tornado",w.id,w.pos,w.dir,w.age/480.,1.)
		if w.age>=480:
			ink.end_field(w.id)
			winds.remove_at(k)
func food_targets()->Array:
	return [bob]

func advance_waves():
	for k in range(waves.size()-1,-1,-1):
		var w:Dictionary=waves[k]
		w.age+=1
		var length:float=(1.5+1.5*w.u)*1.7
		var half:float=(.45+.40*w.u)*1.7
		var travel:float=minf(length,w.age*.135)
		var at:Vector3=w.from+w.dir*travel
		for victim in food_targets():
			if not targetable(victim) or w.victims.has(victim):continue
			var delta:Vector3=victim.position-at
			if absf(delta.dot(w.dir))>.37 or absf(delta.dot(w.dir.cross(Vector3.UP)))>half+.30:continue
			w.victims.append(victim)
			var h:=log_event("hit",{"action":w.action,"strike":1,"source":"wave","target":victim.name,"parent":w.effect,
				"weapon":w.context.weapon,"direct_source":w.id,"original_source":w.context.original_source,"attack_source_key":"wave"})
			if not w.parent:w.parent=h.id
			total_hits+=1
			log_event("damage",{"action":w.action,"strike":1,"source":"wave","target":victim.name,"amount":w.context.base*(1.4+1.2*w.u),"parent":h.id,
				"weapon":w.context.weapon,"direct_source":w.id,"original_source":w.context.original_source,"attack_source_key":"wave"})
			apply_recoil_and_notify(h,w.dir,(.25+.55*w.u*w.u)*1.7)
			ink.paint_contact(h,"wave",victim.position-w.dir*.46+Vector3.UP*.77,w.dir,.86)
			sound("heavy_hit",-12)
		ink.field("wave",w.id,at,w.dir,travel/length,w.u)
		if travel>=length:
			if w.parent:trigger_rules(w.action,w.group,w.parent,w.context,w.victims)
			ink.end_field(w.id)
			waves.remove_at(k)

func advance_projectiles():
	for k in range(projectiles.size()-1,-1,-1):
		var p:Dictionary=projectiles[k]
		var victim:=get_node_or_null(NodePath(str(p.target))) as Node3D
		if not is_instance_valid(victim) or not targetable(victim):
			ink.end_field(p.id)
			projectiles.remove_at(k)
			continue
		p.age+=1
		var t:=clampf(float(p.age)/p.life,0,1)
		var end:=victim.position+Vector3.UP*.84
		var dir:Vector3=p.from.direction_to(end).slide(Vector3.UP).normalized()
		end-=dir*.36
		var side:=dir.cross(Vector3.UP)
		var bend:=sin(PI*t)
		var lift:=.96 if p.kind=="tomato" else .70
		var arc:Vector3=Vector3.UP*(lift+.22*absf(p.lane))+side*p.lane*.92
		var dest:Vector3=p.from.lerp(end,t)+arc*bend
		var tangent:Vector3=p.pos.direction_to(dest)
		p.pos=dest
		ink.field(p.kind,p.id,dest,tangent,t,p.size,p.sauced)
		if t<1:continue
		var hot:bool=p.kind=="hot_egg"
		for target in food_targets():
			if not targetable(target):continue
			if target!=victim and (not hot or target.position.distance_to(victim.position)>1.18):continue
			var incoming:=tangent if target==victim else victim.position.direction_to(target.position)
			var hit:=log_event("hit",{"action":p.action,"strike":0,"source":p.kind,"entity":p.id,"base":p.base,"parent":p.parent,"target":target.name,"incoming":[incoming.x,incoming.y,incoming.z]}.merged(p.provenance))
			var amounts:Array=[p.base*.40,p.base*.25] if hot and target==victim else [p.base*(.50 if p.kind=="tomato" else .25)]
			var damage_source: Dictionary = p.provenance.merged({"parent_event_id":hit.id},true)
			log_event("damage",{"action":p.action,"strike":0,"source":p.kind,"entity":p.id,"target":target.name,"amount":amounts.reduce(func(x,y):return x+y,0.),"base":p.base,"components":amounts,"parent":hit.id}.merged(damage_source))
			ink.paint_contact(hit,p.kind,target.position-dir*.44+Vector3.UP*.77,dir,.54 if hot else .38)
		if hot:ink.burst("explosion",end,dir)
		var clustered:=world_tick-last_food_sound<5
		sound("explosion" if hot else ("tomato" if p.kind=="tomato" else "shell"),(-17. if hot else -19.)-(4. if clustered else 0.),.85 if p.kind=="tomato" else .81 if not hot else .94)
		last_food_sound=world_tick
		ink.end_field(p.id)
		projectiles.remove_at(k)
var last_food_sound:=-100
func update_bob():
	if stun>0: stun-=1
	elif recoil.length_squared()>.000001:
		bob.position=project_ground(bob.position+recoil*.27,.51)
		recoil*=.73
	var pulse:=squish*exp(-envelope*.22)*cos(envelope*.55)
	body.scale=Vector3(1.+.12*pulse,1.-.18*pulse,1.+.07*pulse)
	for m in contacts: m.material_overlay=bob_flash if envelope<=1 and squish>0 else null
	envelope+=1
func update_camera(snap:bool=false):
	if review_camera: return
	var focus:=Vector3(hero.position.x*.37,.24,hero.position.z*.31)
	camera.size=lerpf(camera.size,3.55 if close_view else 8.4,.15)
	if close_view: focus=hero.position+Vector3.UP*.79+facing*.25
	cam_target=focus if snap else cam_target.lerp(focus,.10)
	camera.position=cam_target+Vector3(0,9.38,12.).rotated(Vector3.UP,cam_yaw)
	camera.look_at(cam_target)
	if landscape.has_method("set_view"): landscape.set_view(cam_target,cam_yaw)
func _physics_process(_delta):
	world_tick+=1
	cooldown=maxi(0,cooldown-1)
	var app=get_parent()
	var raw:=move_override
	if raw==Vector2.ZERO:
		raw=Vector2(int(app.key_down(KEY_D))-int(app.key_down(KEY_A)),int(app.key_down(KEY_S))-int(app.key_down(KEY_W)))
	var heading:=walk(raw)
	if heading!=Vector3.ZERO: facing=heading
	cam_yaw=clampf(cam_yaw+.0029*(int(app.key_down(KEY_Q))-int(app.key_down(KEY_Z))),-deg_to_rad(5),deg_to_rad(5))
	if charge_ticks>=0: charge_ticks+=1
	var charge:=clampf((charge_ticks-30)/90.,0.,1.)
	if charge_ticks>30: ink.field("charge",-1,rig.loaf.to_global(Vector3(0,0,.72)),get_aim(),charge,charge)
	update_bob()
	advance_winds()
	advance_waves()
	advance_projectiles()
	var local_frozen:=frozen>0
	ink.set_local_frozen(local_frozen)
	if local_frozen:
		frozen-=1
	else:
		if style!="idle": advance_action()
		elif dodge_request:
			dodge_request=false
			begin_dodge()
		elif grace>0:
			grace-=1
		elif grace==0 and committed: cursor=0
		if dash_ticks>0:
			step_hero(dash_dir*.105)
			dash_ticks-=1
		elif style=="idle" and heading!=Vector3.ZERO:
			step_hero(heading*(.028 if charge_ticks>=0 else .054))
		move_blend=move_toward(move_blend,1. if heading!=Vector3.ZERO and style=="idle" else 0.,.18)
		phase+=move_blend*.24+.022
		var pose_dir:=direction if style!="idle" else (face_override.normalized() if face_override!=Vector3.ZERO else facing)
		var pose_style:=style
		if cast_pose>0 and style=="idle":
			pose_style="cast"
			pose_dir=cast_direction
		var pose_tick:=16-cast_pose if pose_style=="cast" else last_pose
		rig.pose(pose_dir,move_blend,phase,pose_style,pose_tick,1.-dash_ticks/13. if dash_ticks>0 else -1.,charge,sauce)
		ink.paint_motion(rig.loaf.global_transform,action,last_pose,world_tick)
	cast_pose=maxi(0,cast_pose-1)
	update_camera()
	if world_tick%3==1:
		var label:String=LABELS[style]
		if style!="idle": label+="  ·  %s / %02d"%["第%d击"%strike if strike else "起势",last_pose]
		elif dash_ticks>0: label="闪避"
		elif charge_ticks>30: label="蓄力  %d%%"%roundi(100*charge)
		if world_tick<caption_until and not action_caption.is_empty(): label=action_caption
		while not recent_damage.is_empty() and world_tick-int(recent_damage[0].world)>90:
			recent_damage.pop_front()
		app.ui.update_hud({"recipe":"抹酱" if sauce else "原味","food":FOOD[food],"aim":"指针" if look_mode else "面朝","cooldown":cooldown/60.,"action":label,"charge":charge,"hits":total_hits,"recent_damage":recent_damage,"world_tick":world_tick})

func committed_aim()->Vector3:
	return get_aim()
func on_strike(fact:Dictionary, brush:String, closing:int):
	ink.open_stroke(brush,fact,rig.loaf.global_transform,closing)
func apply_recoil_and_notify(_fact:Dictionary,dir:Vector3,push:float):
	recoil+=dir*push


func move_attack_body(): pass


func targetable(target: Node3D) -> bool:
	return is_instance_valid(target) and target.visible
