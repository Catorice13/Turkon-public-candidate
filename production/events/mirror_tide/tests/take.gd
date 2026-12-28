extends "../room.gd"
var seats := 1
var stage := [0,0,0,0]
var claims := 0
var dives := 0
var stolen := 0
var shared := 0
var pause_until := [0,0,0,0]
var errors := 0
var bonks := 0
var knocks := 0
var surfaces := [0,0,0,0,0,0,0,0]
var lures := 0
var trap := false
var echo_faults := 0
var tricked := false
var wrong := 0
var series := false
static var next_seat := 1


func _ready() -> void:
	route = 0
	trap = "trap" in OS.get_cmdline_user_args()
	tricked = "tricked" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("route="):
			route = int(arg.trim_prefix("route="))
		if arg.begins_with("seats="):
			seats = int(arg.trim_prefix("seats="))
		if arg=="series":
			series = true
			seats = next_seat
	guests = [-1,101,102].slice(0,seats-1)
	super()
	if live and variant==T.CATCH and "silhouette" in OS.get_cmdline_user_args():
		var black := StandardMaterial3D.new()
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		black.albedo_color = Color.BLACK
		for node in pier.thief.find_children("*","MeshInstance3D",true,false):
			if node.material_override==pier.thief.solid:
				node.material_override = black


func _walk(cmd: T.InputFrame,diff: Vector2) -> void:
	if diff.length()>0.138:
		cmd.move = T.point(Vector2.from_angle(snappedf(diff.angle(),PI/4)))


func _shade(cmd: T.InputFrame,f: T.Fighter,p: Vector2) -> void:
	var slot := f.slot
	var wave := world.rounds.size()
	var side := T.bank(slot)
	var y := (1 if slot<2 else -1)*0.62 if seats>=3 else (0.55*side if seats>1 else 0.0)
	var dest := Vector2(side*3.52,y)
	if wave==1:
		dest.y = (-1.82 if side<0 else 2.16)+y*0.5
	if wave==3:
		dest = Vector2(side*(5.04 if side<0 else 2.79),side*1.25)
	if wave==4 and world.age>195:
		dest.y = -1.26 if side<0 else 1.22
	if wave==5 and world.age>205:
		dest.x = side*(2.72 if side<0 else 4.97)
	if world.ticks>=pause_until[slot]:
		_walk(cmd,dest-p)
	if trap and slot==0 and wave==1 and world.age==143:
		cmd.dodge = true
		cmd.move = T.point(Vector2.DOWN)
		pause_until[slot] = world.ticks+21
		return
	for ray in world.rays:
		if ray.echo or p.x*ray.bank<0 or ray.warm>0 or ray.shelter(p)>=0 or absf(ray.lane(p)-ray.opening)<ray.gap:
			continue
		if ray.distance(p)>0.86 or ray.distance(p)<0.05 or f.dodge_cool>0:
			continue
		cmd.dodge = true
		cmd.move = T.point(Vector2.from_angle(snappedf((-ray.normal).angle(),PI/4)))
		pause_until[slot] = world.ticks+23
		break


func _hunt(cmd: T.InputFrame,f: T.Fighter,p: Vector2) -> void:
	var h := world.hunt
	if h.finale():
		_walk(cmd,Vector2(T.bank(f.slot)*2.5,(f.slot/2-0.5)*3.0)-p)
		return
	var bait := tricked and h.turn==2 and f.slot==0 and h.decoys[0].fooled<0
	var target: Vector2 = h.decoys[0].target if bait else h.target
	var delta := target-p
	var goal := target+Vector2.from_angle(f.slot*TAU/seats)*1.64
	var limit := T.HALF-Vector2.ONE*0.49
	goal = goal.clamp(-limit,limit)
	if h.needs(f.slot) and h.clock>16:
		_walk(cmd,goal-p)
		if (goal-p).length()>3.65 and f.dodge_cool==0:
			cmd.dodge = true
	var delay := 15+((f.slot+h.turn)%seats)*21
	if bait: delay = 1
	if h.open() and h.elapsed()>=T.Chase.RISE+delay and delta.length()<2.3 and h.needs(f.slot) and f.state==T.Fighter.State.FREE:
		cmd.move = T.point(Vector2.from_angle(snappedf(delta.angle(),PI/4)))
		cmd.attack = true
	elif f.state==T.Fighter.State.ATTACK:
		cmd.move = Vector3.ZERO


func _maze(cmd: T.InputFrame,f: T.Fighter,p: Vector2) -> void:
	var i := f.slot
	var lower := i%2
	var route := [lower,lower+2,3-lower,5-lower,4+lower,6+lower]
	var s: int = stage[i]
	if world.turns[i] or world.ticks<pause_until[i]:
		return
	if s>=route.size():
		_walk(cmd,T.EXIT+Vector2(0.42*(i-(seats-1.0)/2.0),0)-p)
		return
	var dest := world.pools[route[s]]
	var delta := dest-p
	if delta.length()<0.25:
		var swap := s in [0,1,3,5]
		if swap:
			cmd.interact_held = true
		stage[i] += 1
		pause_until[i] = world.ticks+5
		return
	_walk(cmd,delta)
	for ray in world.rays:
		if ray.layer!=int(world.below[i]) or absf(ray.lane(p))<1.45:
			continue
		if ray.distance(p)>0.48 and ray.distance(p)<1.18 and delta.normalized().dot(ray.normal)<-0.70 and delta.length()>2.6:
			cmd.dodge = true


func _physics_process(_delta: float) -> void:
	var frames := []
	for f in world.fighters:
		var i := f.slot
		var cmd := T.InputFrame.new()
		var pos := T.flat(f.global_position)
		if pos.abs().x>T.HALF.x-0.31 or pos.abs().y>T.HALF.y-0.31:
			errors += 1
		match world.phase:
			T.WAIT:
				if world.ticks>28+6*i:
					_walk(cmd,world.pad+Vector2((-1 if i%2==0 else 1)*0.62,(i/2-0.5)*1.32)-pos)
			T.PLAY:
				if variant==T.SHADE:
					_shade(cmd,f,pos)
				elif variant==T.DUSK:
					_maze(cmd,f,pos)
				else:
					_hunt(cmd,f,pos)
			T.REVEAL:
				if pos.distance_to(world.prize)>1.19:
					_walk(cmd,world.prize-pos)
				cmd.interact_held = world.age>81 and world.age%17==0
			T.CLAIMED: cmd.interact_held = world.age%8==0
		frames.append(cmd)
	advance(frames)
	if variant==T.SHADE and world.phase==T.PLAY:
		if world.rays.any(func(r): return r.echo and r.bank==-1) and world.rays.any(func(r): return r.echo and r.bank==1):
			lures += 1
		if world.ticks-world.started>T.PUSH_OFF:
			for f in world.fighters:
				if T.flat(f.global_position).x*T.bank(f.slot)<0.93: errors += 1
	for e in world.events:
		if e.kind==&"claimed": claims += 1
		if e.kind==&"surface" and not e.final:
			surfaces[world.hunt.turn] += 1
			if live:
				var visible_count := int(pier.thief.real.is_visible_in_tree())
				for lid in pier.thief.empties:
					visible_count += int(lid.is_visible_in_tree())
				if visible_count!=1+world.hunt.decoys.size(): errors += 1
		if e.kind==&"empty_lid": wrong += 1
		if e.kind==&"bonk":
			bonks += 1
			if e.hands!=(1<<seats)-1: errors += 1
		if e.kind==&"knock":
			knocks += 1
			if e.hands==(1<<seats)-1: errors += 1
		if e.kind==&"burn" and variant==T.SHADE and e.echo and world.rounds.size()==1:
			echo_faults += 1
		if e.kind==&"dive": dives += 1
		if e.kind==&"save":
			if e.by==e.slot: stolen += 1
			else: shared += 1
		if e.kind==&"burn" and variant==T.DUSK:
			var i: int = e.slot
			if stage[i]==3 or stage[i]==5: stage[i]-=1
		if e.kind in [&"dive",&"ripple_cut",&"save",&"burn",&"lit",&"round",&"result",&"begin",&"surface",&"bonk",&"knock",&"empty_lid",&"surrender"] and not series:
			print(world.ticks," ",e.kind," slot=",e.get("slot",-1)," at=",T.flat(e.at))
	if world.phase==T.CLAIMED and world.age>133 or world.ticks>4050 or world.phase==T.MISSED:
		var ok := claims==1 and errors==0 and world.tier>0
		if variant==T.SHADE: ok = ok and stolen>0 and lures>0 and world.bridge()==1.0
		if trap: ok = ok and echo_faults==1 and world.rounds[1]==seats-1
		if variant==T.DUSK: ok = ok and dives==seats*4
		if variant==T.CATCH:
			ok = ok and bonks==world.hunt.score and bonks==8 and knocks==8*(seats-1) and world.hunt.finale()
			ok = ok and surfaces==[1,1,2,2,2,2,3,3]
		if tricked: ok = ok and wrong==1
		print("Tide ",variant," ",seats,"P ticks=",world.ticks," lamps=",world.rounds," burns=",world.faults," dives=",dives," breaks=",world.breaks," saves=",stolen+shared," bonks=",bonks," knocks=",knocks," claims=",claims," tier=",world.tier," ok=",ok)
		if ok and series and next_seat<4:
			next_seat+=1
			get_tree().reload_current_scene()
		else:
			get_tree().quit(0 if ok else 1)
