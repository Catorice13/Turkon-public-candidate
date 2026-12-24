extends RefCounted
var key:String
var end_at:=145
var pose_frames:Array=[]
func packed_transform(tf:Transform3D)->Array:
	var rot:=tf.basis.orthonormalized().get_rotation_quaternion()
	return [tf.origin.x,tf.origin.y,tf.origin.z,rot.x,rot.y,rot.z,rot.w]
func setup(w,k:String):
	if k in ["pressure_dry","pressure_metal","pressure_metal_dry"]:k="pressure_full"
	if k=="glaze_chain":k="pantry_chain"
	if k=="glaze_volley":k="pantry_volley"
	if k=="glaze_miss":k="pantry_miss"
	if k=="mist_chain":k="gold_chain"
	var hide_numbers:=k=="bold_clean"
	if k.begins_with("bold_"):k="gold_"+("double" if hide_numbers else k.trim_prefix("bold_"))
	var full_fx:=k.begins_with("gold_")
	if full_fx:k={"gold_chain":"bread_chain","gold_cancel":"bread_one","gold_miss":"bread_short","gold_double":"bread_two"}[k]
	key=k
	if k=="walk" or k=="rise":w.side=true
	w.look_mode=false
	w.test_aim=Vector3.RIGHT
	w.quiet=true
	w.remove_target(w.targets[1])
	if k.begins_with("pressure_"):
		if w.recording_id in ["pressure_dry","pressure_metal_dry"]:w.pressure.ripple.layers=0
		w.fixed_ink_camera=true
		w.equip_slot(0)
		w.food_preset=0
		w.update_food()
		w.figures.hide()
		end_at=120 if k=="pressure_link" else 237
	if k=="glaze_drip":
		w.fixed_ink_camera=true
		w.remove_target(w.primary)
		w.equip_slot(0)
		w.figures.hide()
		end_at=318
	if k.begins_with("pantry_"):
		w.fixed_ink_camera=true
		w.food_rng.seed=531
		w.look_rng.seed=917
		w.place_group_trial()
		w.group_trial=false
		for i in range(2,w.targets.size()):w.remove_target(w.targets[i])
		w.targets[0].position=w.hero.position+Vector3(1.32,0,-.33)
		w.targets[1].position=w.hero.position+Vector3(1.40,0,.62)
		w.equip_slot(1 if k=="pantry_wave" else 2 if k=="pantry_cancel" else 0)
		w.food_preset=1 if k=="pantry_single" else 2 if k=="pantry_wave" else 3
		w.taste_preset=2 if k=="pantry_wave" else 1 if k=="pantry_volley" else 0
		w.update_food()
		if k=="pantry_cancel":w.cursor=1
		if k=="pantry_miss":
			w.remove_target(w.primary)
			w.remove_target(w.targets[1])
		w.figures.hide()
		end_at=219 if k=="pantry_wave" else 180
	if k.begins_with("seal_") or k=="outline_final":
		w.fixed_ink_camera=true
		w.test_aim=Vector3.ZERO
		w.place_group_trial()
		w.figures.hide()
		if k!="outline_final":
			w.nearest_seal=k!="seal_chalk"
			w.edges_on=k in ["seal_edges","seal_both"]
			w.surface_on=k!="seal_edges"
		end_at=198
	if k.begins_with("range_"):
		w.surface_on=true
		w.test_aim=Vector3.ZERO
		w.fixed_ink_camera=true
		var test_distance:float={"range_miss":2.22,"range_step":2.12}.get(k,1.925)
		w.place_reach_trial(test_distance,k=="range_step")
		w.figures.hide()
		if k in ["range_cut","range_cancel"]:
			w.cursor=2 if k=="range_cancel" else 3
			w.primary.position=w.hero.position+Vector3(1.28,0,-.46)
			if k=="range_cut":
				var second:CharacterBody3D=w.targets[1]
				second.position=w.hero.position+Vector3(1.38,0,.62)
				second.show()
				second.collision_layer=2
				second.collision_mask=2
				for collider in second.find_children("*","StaticBody3D",true,false):collider.collision_layer=4
			end_at=118
		if k=="range_wall":w.wall.position=w.hero.position+Vector3(.82,.8,0.)
		if k=="range_plain":
			w.rig.calibrated=false
			w.ink.calibrated=false
			w.surface_on=false
			w.pointer_on=false
		if k not in ["range_cut","range_cancel"]:end_at=106
	if k=="walk": w.remove_target(w.primary)
	if k in ["walk","rise","side"]:
		w.shake_enabled=false
		w.ink.visible=false
		w.figures.visible=false
	if k in ["side","silhouette","mantle","grey","chain"]:
		w.side=k=="side"
		w.set_flat(k=="silhouette")
		if k=="grey": w.set_grey(true)
		if k=="mantle": w.rig.setup(1)
		end_at=195
	elif k in ["return","stop","move","miss","hit","wall","edge","lost","body","hurt"]: w.cursor=1
	elif k.begins_with("track"):
		w.mode=int(k[-1])
		w.targets[1].visible=true
		w.targets[1].collision_layer=2
		w.targets[1].collision_mask=2
		w.targets[1].position=w.hero.position+Vector3(1.85,0,.36)
		w.primary.position=w.hero.position+Vector3(1.75,0,-.28)
	elif k in ["cancel","pre","same","feedback_off","double"]: w.cursor=2
	elif k in ["chase","still"]:
		w.pursuit=k=="chase"
		w.primary.position=w.hero.position+Vector3(1.87,0,0)
	if k in ["hit","miss","blind_hit","blind_miss"]:
		w.look_mode=true
		var lateral:=.49 if k in ["hit","blind_hit"] else .55
		w.primary.position=w.hero.position+Vector3(sqrt(1.6*1.6-lateral*lateral),0,lateral)
	if k=="feedback_off":
		w.shake_enabled=false
		w.hitstop_enabled=false
	if k.begins_with("blind_"):
		w.cursor=1
		w.figures.hide()
	if k=="food": w.food=4
	if k=="wall": w.wall.position=w.hero.position+Vector3(.56,.8,0)
	if k=="body": w.primary.position=w.hero.position+Vector3(.75,0,0)
	if k=="mouse":
		w.cursor=1
		w.look_mode=true
		w.test_aim=Vector3.LEFT
	if k=="lockloss":
		w.targets[1].visible=true
		w.targets[1].collision_layer=2
		w.targets[1].position=w.hero.position+Vector3(1.7,0,-.2)
	if k=="edge":
		w.hero.position=Vector3(5.65,0,0)
		w.primary.position=Vector3(-2,0,1)
	if k in ["left_dash","turn_dash","ink_chain","bun_cursor","ground_cursor","near_cursor","buffer_cursor","occluded_cursor"]:
		w.fixed_ink_camera=true
		w.guide_on=k not in ["ink_chain","left_dash","turn_dash"]
		w.shake_enabled=false
		w.figures.hide()
		w.look_mode=true
		w.test_aim=Vector3.ZERO
		w.camera_step()
		if k in ["bun_cursor","ground_cursor","near_cursor"]:w.cursor=1
		if k=="occluded_cursor":w.wall.position=w.primary.position+Vector3(.48,1.25,.96)
		if k=="left_dash":
			w.hero.position=Vector3(.85,0,.45)
			w.remove_target(w.primary)
		end_at=190 if k=="ink_chain" else 102
	if k in ["palm_front","palm_profile"]:
		k="bread_chain"
	if k.begins_with("bread_"):
		w.fixed_ink_camera=true
		w.guide_on=false
		w.shake_enabled=false
		w.figures.hide()
		w.primary.position=Vector3(.85,0,.45)
		var distance:float={"bread_short":2.22,"bread_edge":1.925,"bread_step":2.12,"bread_two":1.58,"bread_one":1.58,"bread_side":1.58}.get(k,1.75)
		w.hero.position=w.primary.position-Vector3.RIGHT*distance
		w.pursuit=k in ["bread_step","bread_chain","bread_two","bread_one","bread_side"]
		w.cursor=2 if k in ["bread_two","bread_one","bread_side","bread_grip"] else (0 if k=="bread_chain" else 1)
		end_at=185 if k=="bread_chain" else 98
		w.camera_step()
	if full_fx:
		w.figures.visible=not hide_numbers
		w.shake_enabled=true
	if k in ["mist_walk","mist_plain"]:
		w.remove_target(w.primary)
		w.hero.position=Vector3(.5,0,-.16)
		w.test_aim=Vector3.ZERO
		w.mantle.enabled=k=="mist_walk"
		w.fixed_ink_camera=true
		w.figures.hide()
		w.camera_step()
		end_at=216
	if k.begins_with("crowd_"):
		var second:CharacterBody3D=w.targets[1]
		second.show()
		second.collision_layer=2
		second.collision_mask=2
		for collider in second.find_children("*","StaticBody3D",true,false):collider.collision_layer=4
		w.fixed_ink_camera=true
		w.guide_on=false
		w.look_mode=true
		w.pursuit=false
		w.hero.position=Vector3(-1,0,.3)
		w.cursor=3 if k=="crowd_heavy" else (2 if k in ["crowd_double","crowd_cancel"] else (0 if k=="crowd_sweep" else 1))
		w.primary.position=w.hero.position+Vector3(.89,0,-.04)
		second.position=w.hero.position+Vector3(1.79,0,.03)
		if k in ["crowd_sweep","crowd_heavy","crowd_flank"]:
			w.primary.position=w.hero.position+Vector3(1.28,0,-.7)
			second.position=w.hero.position+Vector3(1.28,0,.7)
		if k=="crowd_wall":w.wall.position=w.hero.position+Vector3(1.36,.8,0)
		w.camera_step()
		end_at=100
func before_tick(w):
	var t:int=w.world_tick
	if key.begins_with("pressure_"):
		if t in [12,20]:w.pending_attack=true
		if t==14 or t==(56 if key=="pressure_link" else 178):w.pending_release=true
		return
	if key=="glaze_drip":return
	if key.begins_with("pantry_"):
		if t==20:w.pending_attack=true
		if t==(144 if key=="pantry_wave" else 23):w.pending_release=true
		if key=="pantry_cancel" and t==31:w.pending_dodge=true
		if key=="pantry_chain" and t in [41,62]:w.pending_attack=true
		if key=="pantry_chain" and t in [42,63]:w.pending_release=true
		return
	if key.begins_with("seal_") or key=="outline_final":
		w.pointer_override=w.camera.unproject_position(w.targets[1].position+Vector3.UP*.68)
		if t in range(80,109):
			w.pointer_override=w.camera.unproject_position(w.hero.position+Vector3(1.,0,-3.))
		if t==151:w.pending_attack=true
		if key=="outline_final" and t>=156:
			w.pointer_override=w.camera.unproject_position(w.hero.position+Vector3(0,0,-2.8))
		return
	if key.begins_with("range_"):
		if t<39:
			var angle:=lerpf(-1.9,0.,smoothstep(5.,39.,t))
			w.pointer_override=w.camera.unproject_position(w.hero.position+Vector3(cos(angle),0,sin(angle))*2.8)
		else:w.pointer_override=w.camera.unproject_position(w.primary.position+Vector3.UP*.68)
		if t==62:w.pending_attack=true
		if key=="range_cancel" and t==71:w.pending_dodge=true
		return
	if key in ["mist_walk","mist_plain"]:
		if t==21:w.move_override=Vector2.LEFT
		if t==51:w.move_override=Vector2.ZERO
		if t==113:w.move_override=Vector2.DOWN
		if t==126:w.pending_dodge=true
		if t==140:w.move_override=Vector2.ZERO
		return
	if key.begins_with("crowd_"):
		if t==24:w.pending_attack=true
		if key=="crowd_cancel" and t==33:w.pending_dodge=true
		return
	if key.begins_with("bread_") or key.begins_with("palm_"):
		if t==24 or (key in ["bread_chain","palm_front","palm_profile"] and t in [44,59,83]):w.pending_attack=true
		if key=="bread_one" and t==33:w.pending_dodge=true
		return
	if w.fixed_ink_camera:
		w.pointer_override=w.camera.unproject_position(w.primary.position+Vector3.UP*.60)
		if key=="ground_cursor":w.pointer_override=w.camera.unproject_position(w.hero.position+Vector3(0,0,2.3))
		if key=="near_cursor":w.pointer_override=w.camera.unproject_position(w.hero.position+Vector3(.01,0,.01))
		if key=="buffer_cursor":
			if t>=44:w.pointer_override=w.camera.unproject_position(w.hero.position+Vector3(0,0,2.4))
			if t>=45:w.pointer_override=w.camera.unproject_position(w.hero.position+Vector3(-2.4,0,0))
			if t in [24,44]:w.pending_attack=true
			return
		if key=="left_dash":
			if t==10:w.move_override=Vector2.LEFT
			if t==42:w.pending_dodge=true
			if t==59:w.move_override=Vector2.ZERO
		elif key=="turn_dash":
			if t==20:w.pending_attack=true
			if t==31:w.move_override=Vector2.LEFT
			if t==38:w.pending_dodge=true
			if t==55:w.move_override=Vector2.ZERO
		elif t==24 or (key=="ink_chain" and t in [44,59,83]):w.pending_attack=true
		return
	if key=="walk":
		if t==9:w.move_override=Vector2.RIGHT
		if t==48:w.move_override=Vector2.ZERO
		return
	
	if t==24: w.pending_attack=true
	if key in ["chain","side","silhouette","mantle","grey","chase","still"] and t in [44,59,83]: w.pending_attack=true
	if key=="return" and t==44: w.pending_attack=true
	if key=="food" and t==44: w.pending_attack=true
	if key=="cancel" and t==33: w.pending_dodge=true
	if key=="pre" and t==26: w.pending_dodge=true
	if key=="same" and t==28: w.pending_dodge=true
	if key=="hurt" and t==32: w.pending_hurt=true
	if key=="lockloss" and t==26: w.remove_target(w.locked)
	if key=="lost" and t==26: w.remove_target(w.primary)
	if key in ["wall","body","edge"] and t>=22 and t<70: w.move_override=Vector2.RIGHT
	if key=="move":
		if t==7: w.move_override=Vector2.RIGHT
		if t==30: w.move_override=Vector2.DOWN
		if t==44: w.pending_attack=true
		if t==54: w.pending_dodge=true
		if t==79: w.move_override=Vector2.ZERO
	if key.begins_with("track"):
		if t==26: w.primary.position.z+=.24
		if t==34: w.primary.position.z-=.64
		if t==49: w.pending_attack=true
func vec(v:Vector3)->Array: return [snappedf(v.x,.00001),snappedf(v.y,.00001),snappedf(v.z,.00001)]
func after_tick(w):
	if key in ["walk","chain","rise","return","stop","cancel","double","move"]:
		var frame_data:Dictionary={}
		for n in w.rig.ids:frame_data[n]=packed_transform(w.rig.frame(n))
		frame_data["Baguette"]=packed_transform(w.rig.loaf.transform)
		pose_frames.append(frame_data)
	var row={"f":w.world_tick,"state":w.state,"phase":w.shown,"action":w.action,"tick":w.last_pose,"attack":w.style,"hold":w.visual_hold,"hero":vec(w.hero.position),"collider":vec(w.hero.get_child(1).global_position) if w.hero.get_child(1) is CollisionShape3D else vec(w.hero.position),"target":vec(w.primary.position),"pursuit":w.motion_total,"lock":w.clip_lock,"axis":vec(w.shot_dir),"tip":vec(w.rig.weapon_tip()),"pose":Array(w.rig.current_pose),"grip":w.rig.grip_errors(),"support":w.rig.planted,"plant_age":w.rig.support_age,"slip":w.rig.support_slip,"blocked":w.blocked_step,"heading":vec(w.heading_input),"shake":Vector2(w.camera.h_offset,w.camera.v_offset).length()}
	if w.rig.planted!="":
		row["sole"]=vec(w.rig.foot_point(w.rig.planted))
		row["support_anchor"]=vec(w.rig.anchor)
	row["body_center"]=vec((w.hero.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D).global_position)
	row["body_forward"]=vec(w.rig.global_basis.z)
	row["ink_counts"]=[w.body_echo.stamps_walk,w.body_echo.stamps_dash,w.body_echo.slots[0].skeleton.get_child_count()]
	row["dash_dir"]=vec(w.dash_dir)
	row["hips_local"]=vec(w.rig.frame("Pelvis").origin)
	row["shoulder_local"]=vec(w.rig.frame("UpperL").origin)
	row["elbow_local"]=vec(w.rig.frame("ForeR").origin)
	row["aim"]=vec(w.face_input())
	if w.recording_id.begins_with("mist_"):
		row["shoulder_drive"]=vec(w.mantle.wind)
		row["hem_drive"]=vec(w.mantle.hem_wind)
	row["hovered"]=str(w.hovered.name) if is_instance_valid(w.hovered) else ""
	if key.begins_with("seal_") or key=="outline_final":
		row["seal"]=str(w.flour_target.name) if w.flour_target else ""
		row["edges"]=w.targets.map(func(target):return w.enemy_hints[target].edge)
		row["windup"]=w.targets.map(func(target):return w.enemy_hints[target].windup())
	if key.begins_with("range_") or key=="outline_final":
		row["arc"]=w.range_pointer.visible
		row["arc_radius"]=w.range_pointer.RADIUS
		row["arc_axis"]=vec(w.range_pointer.global_basis.z)
		row["flour"]=w.flour_level
		row["foot_l"]=vec(w.rig.foot_point("L"))
	if key.begins_with("bread_") or key.begins_with("palm_"):
		var rim:Vector3=w.crust_contact(w.primary,Vector3.RIGHT)
		row["rim"]=vec(rim)
		row["tip_px"]=Array([w.camera.unproject_position(w.rig.weapon_tip()).x,w.camera.unproject_position(w.rig.weapon_tip()).y])
		row["foot_l"]=vec(w.rig.foot_point("L"))
		row["crust_materials"]=w.crusts[w.primary].size()
		row["guide"]=w.guide_on
		row["visible_numbers"]=w.figures.marks.size() if w.figures.visible else 0
	var facing:=Basis(Vector3.UP,deg_to_rad(w.rig.current_pose[5]))
	var centre:Vector3=w.rig.frame('Chest').origin
	row['right_wrist_to_left_shoulder']=vec(facing.inverse()*(w.rig.frame('PalmR').origin-w.rig.frame('UpperL').origin))
	for tag in ['L','R']:
		row['grip_center_'+tag]=vec(w.rig.grip_centres[tag])
		for joint in ['Fore','Palm']:
			row[joint+tag]=vec(facing.inverse()*(w.rig.frame(joint+tag).origin-centre))
	w.trace.append(row)
	if key.begins_with("pressure_"):
		row["held_ticks"]=w.charge_ticks
		row["charge_brush"]=w.pressure.brush.visible
		row["knee_load"]=w.rig.knee_load
	if w.recording_id.begins_with("glaze_"):
		row["stains"]=w.sauce_drops.stains.size()
		row["drops"]=w.sauce_drops.drops.size()
		var farthest:=0.
		for drop in w.sauce_drops.drops:
			var offset:Vector3=drop.node.position-w.hero.position
			farthest=maxf(farthest,Vector2(offset.x,offset.z).length())
		row["drop_radius_m"]=farthest
		row["body_vertical"]=w.enemy_hints[w.primary].reaction.basis.y.y
	row["flying"]=w.projectiles.map(func(projectile): return [projectile.id,projectile.age])
	if w.world_tick>=end_at:
		var output=FileAccess.open(w.recording_dir.path_join(w.recording_id+".json"),FileAccess.WRITE)
		if output==null:
			push_error("Cannot save evidence")
			w.get_tree().quit(2)
			return
		output.store_string(JSON.stringify({"case":w.recording_id,"paint":w.ink.presentation_events,"events":w.events,"effects":w.effects,"transitions":w.transitions,"inputs":w.inputs,"collisions":w.collisions,"trace":w.trace,"max_turn_deg_per_tick":w.max_step_turn}))
		output.close()
		if not pose_frames.is_empty():
			var baked=FileAccess.open(w.recording_dir.path_join(key+"_pose.json"),FileAccess.WRITE)
			baked.store_string(JSON.stringify(pose_frames));baked.close()
		w.get_tree().quit()
