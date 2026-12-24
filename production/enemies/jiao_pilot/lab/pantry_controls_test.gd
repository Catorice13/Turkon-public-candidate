extends SceneTree

const Loadout=preload("res://pantry_loadout.gd")
var trial
var failures:Array[String]=[]

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	if not ok:failures.append(label)

func key(code:Key):
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	trial._unhandled_input(event)

func mouse(pressed:bool):
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=trial.camera.unproject_position(trial.primary.position+Vector3.UP*.7)
	event.pressed=pressed
	trial._unhandled_input(event)

func run():
	trial=load("res://main.tscn").instantiate()
	root.add_child(trial)
	trial.set_physics_process(false)
	for slot in 3:
		key(KEY_Q)
		check(trial.sauce and trial.sauce_slot==slot,"single sauce in slot %s"%slot)
	key(KEY_Q)
	check(not trial.sauce,"empty recipe")
	check(Loadout.recipe_key(["A","","B"])!=Loadout.recipe_key(["B","","A"]),"ordered ingredients")
	var keys := {}
	for slot in 3:
		var slots := ["","",""]
		slots[slot] = Loadout.SAUCE
		keys[Loadout.recipe_key(slots)] = true
		check(Loadout.recipe_for(slots) == Loadout.SAUCE, "recipe lookup for sauce in slot %d" % slot)
	check(keys.size() == 3 and not keys.has(Loadout.recipe_key(["","",""])), "three distinct positional keys and an empty key")
	key(KEY_E)
	key(KEY_U)
	check(trial.food==5,"sweet sour tomato")
	check(Loadout.food_group(false,true,{"sweet":0,"sour":0,"hot":4,"bitter":1})==2,"bitter blocks hot egg")
	key(KEY_Q)
	for held in [30,31]:
		trial.reset_case()
		mouse(true)
		trial._physics_process(1./60.)
		for i in held-1:trial._physics_process(1./60.)
		mouse(false)
		trial._physics_process(1./60.)
		check(trial.style==("sauce1" if held==30 else "wave"),"hold %d frames"%held)
	for held in [36,145]:
		trial.reset_case()
		var wave_count:int=trial.events.filter(func(e):return e.kind=="wave").size()
		mouse(true)
		mouse(false)
		for i in 6:trial._physics_process(1./60.)
		mouse(true)
		trial._physics_process(1./60.)
		check(trial.charge_ticks==0 and trial.pressure.brush.visible,"accepted during prior swing")
		for i in held-1:trial._physics_process(1./60.)
		mouse(false)
		trial._physics_process(1./60.)
		var emitted:Array=trial.events.filter(func(e):return e.kind=="wave")
		check(emitted.size()==wave_count+1 and is_equal_approx(emitted.back().power,clampf((held-30.)/90.,0.,1.)),"tap to charged release")
	trial.reset_case()
	mouse(true)
	for i in 42:trial._physics_process(1./60.)
	key(KEY_SPACE)
	trial._physics_process(1./60.)
	mouse(false)
	trial._physics_process(1./60.)
	check(trial.charge_ticks==-1 and trial.state=="Dodge","cancel charge on dodge")
	trial.queue_free()
	await process_frame
	await process_frame
	if not failures.is_empty():push_error(str(failures))
	else:print("Pantry controls, matcher, taste and 30/31 tick threshold passed")
	quit(0 if failures.is_empty() else 1)
