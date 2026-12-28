extends "../room.gd"
## Full room, camera and mouse path. No changes to the player's transform or puzzle state.
var claims := 0
var faults := 0
var crossings := 0
var stage := 0
var start_tick := 0
var retry := "retry" in OS.get_cmdline_user_args()
var restart_tick := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("level="):
			sample = int(arg.trim_prefix("level="))-1
	super()


func _click(id: int,p: Vector2,down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = camera.unproject_position(W.point(p))
	e.button_index = MOUSE_BUTTON_LEFT if id==0 else MOUSE_BUTTON_RIGHT
	e.pressed = down
	_input(e)


func _stroke(tick: int,id: int,p: Vector2,delta := Vector2.ZERO,length := 8) -> void:
	if tick==0:
		_click(id,p,true)
	if tick>=0 and tick<=length:
		var motion := InputEventMouseMotion.new()
		motion.position = camera.unproject_position(W.point(p+delta*smoothstep(0,length,tick)))
		_input(motion)
	if tick==length:
		_click(id,p+delta,false)


func _next() -> void:
	stage += 1
	start_tick = world.ticks


func _walk(cmd: W.InputFrame,destination: Vector2) -> void:
	var diff := destination-W.flat(player.global_position)
	if diff.length()<0.16:
		_next()
	else:
		cmd.move = W.point(diff.normalized())


func _fire(cmd: W.InputFrame) -> void:
	var n := world.ticks-start_tick
	match stage:
		0:
			_stroke(n-53,0,Vector2(-5.4,1.51))
			if n>=75:
				_walk(cmd,Vector2(-5.4,-0.85))
		1:
			_stroke(n-31,1,Vector2(0.2,-2.00))
			if n>=69:
				cmd.move = W.point(Vector2.DOWN)
				if crossings==1: _next()
		2:
			if n>=22: _walk(cmd,Vector2(0.2,-2.9))
		3:
			_stroke(n-35,0,Vector2(0.1,2.12))
			if n>=62:
				cmd.move = W.point(Vector2.DOWN)
				if crossings==2: _next()
		4:
			if n>=12: _walk(cmd,Vector2(0.1,2.98))
		5:
			_stroke(n-32,1,Vector2(5.62,0.37))
			if n>=61:
				cmd.move = W.point(Vector2.UP)
				if crossings==3: _next()
		6:
			cmd.move = W.point(Vector2.UP)


func _sun(t: int) -> void:
	_stroke(t-62,0,Vector2(2.5,-2.63))
	_stroke(t-121,1,Vector2(-4.0,3.55))
	_stroke(t-211,1,Vector2(-4.0,3.55),Vector2(7.29,-1.36)*0.75,55)


func _cake(t: int) -> void:
	_stroke(t-79,0,Vector2(-5.35,1.0))
	_stroke(t-135,1,Vector2(0,-2.62),Vector2(2.89,0),24)
	if retry:
		if world.laps==0:
			return
		t -= restart_tick-16
	_stroke(t-244,0,Vector2(5.5,-2.62))
	_stroke(t-286,1,Vector2(1.0,2.79),Vector2(2.74,0),34)


func _physics_process(_delta: float) -> void:
	var cmd := W.InputFrame.new()
	if world.phase == W.ACTIVE:
		match sample:
			W.FIRE: _fire(cmd)
			W.SUN: _sun(world.ticks)
			W.CAKE: _cake(world.ticks)
		if cursor.is_finite():
			cmd.aim = player.global_position.direction_to(W.point(cursor))
	elif world.phase == W.REVEAL:
		cmd.interact_held = world.age==93
		if world.age==61:
			_stroke(0,0,world.start,Vector2.ZERO,0)
	elif world.phase == W.CLAIMED:
		cmd.interact_held = world.age%8==0
	advance(cmd)
	for e in world.events:
		if e.kind in [&"cross",&"skip",&"claimed",&"gong",&"complete",&"cast",&"bloom",&"hiss",&"plop",&"ember"]:
			print(world.ticks," ",e.kind," ",W.flat(e.at))
		if e.kind==&"cross" or e.kind==&"skip": crossings += 1
		if e.kind==&"plop": restart_tick = world.ticks
		if e.kind==&"claimed": claims += 1
	if world.bank(W.flat(player.global_position),0.26)<0:
		faults += 1
	if world.phase!=W.ACTIVE and (world.doors[0].is_finite() or world.doors[1].is_finite() or world.holding or drag>=0 or (live and gun.visible)):
		faults += 1
	if world.phase==W.CLAIMED and world.age>=136 or world.ticks>1150:
		var ok: bool = faults==0 and claims==1 and crossings==[3,0,2][sample]+int(retry) and world.shots.is_empty() and player.weapon.actions_committed==0
		ok = ok and world.laps==int(retry)
		print("Water gates ",sample+1," stage=",stage," player=",W.flat(player.global_position)," claims=",claims," crossings=",crossings," faults=",faults," ok=",ok)
		get_tree().quit(0 if ok else 1)
