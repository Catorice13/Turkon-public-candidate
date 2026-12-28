extends Node3D

const Take = preload("take.gd")
const Scenery = Take.Scenery
const Guide = preload("attendant.gd")
const Caption = preload("caption.gd")
const Route = preload("route.gd")
const Lift = preload("lift.gd")
const LiftAudio = preload("lift_audio.gd")
const SeatMark = preload("../events/seat_mark.gd")
const CALL := 1.42
var route := Route.new()
var stage := Take.new()
var people: Array[Take]=[]
var guides: Array[Guide]=[]
var hud := Caption.new()
var second: Node3D
var lift: Lift
var lift_audio: LiftAudio
var eye: Camera3D
var river: Scenery
var sound := AudioStreamPlayer.new()
var elapsed := 0.
var age := 0.
var close := 0.
var talk := 0.
var positions: Array[Vector3]=[]
var starts: Array[Vector3]=[]
var seats: Array[float]=[]
var entrance: Array[int]=[]
var marks: Array[MeshInstance3D]=[]
var pads: Array[int]=[]
var embedded := false
var before := false
var ready_for_input := false
var leaving := -1.
var focus := CameraAttributesPractical.new()


static func gate(mall: bool) -> Vector3:
	return Vector3(17.13 if mall else -14.87,Scenery.LAND,-3.07)


func setup(mall: bool,by_lift: bool,count: int,corn: bool,actors: Array=[]) -> void:
	embedded=not actors.is_empty()
	route.setup(mall,by_lift,count)
	pads=Input.get_connected_joypads()
	add_child(stage)
	stage.setup(true,corn,null,by_lift,count>1)
	eye=stage.eye
	eye.attributes=focus
	focus.dof_blur_far_distance=36.52
	focus.dof_blur_far_transition=2.5
	river=stage.river
	var pair := Guide.inks()
	for bank in [false,true]:
		var guide := Guide.new()
		(river.mall if bank else river.market).add_child(guide)
		guide.position=gate(bank)+Lift.Stop.guide_offset(by_lift,bank)
		guide.dress(bank,pair)
		guides.append(guide)
	if by_lift:
		lift_audio=LiftAudio.new()
		add_child(lift_audio)
		lift=Lift.new()
		add_child(lift)
		lift.build(river,gate(true),gate(false))
	elif count>1:
		second=river.ferry.duplicate() as Node3D
		river.add_child(second)
	for i in count:
		var rider := Take.new()
		rider.eye.free()
		rider.eye=eye
		add_child(rider)
		rider.setup_rider(i,corn!=(i%2==1),actors[i] if embedded else null)
		if count>1:
			var mark := SeatMark.make(i)
			mark.layers=Scenery.Mirror.REAL
			mark.scale=Vector3.ONE*.84
			rider.contact.add_child(mark)
			marks.append(mark)
		people.append(rider)
		var spot := Vector3(1.14+(i%2)*.96,0,-1.16*(i/2))
		if lift and count>1:
			spot=[Vector3(.01,0,0),Vector3(.91,0,-.78),Vector3(1.84,0,.03),Vector3(2.79,0,-.84)][i]
		if i==0:
			spot.x=-.98 if lift else -.69
		positions.append(gate(mall)+spot)
		rider.fighter.position=positions[i]
		rider.fighter.facing=positions[i].direction_to(guides[int(mall)].position)
		rider.actor.snap()
	add_child(sound)
	if not by_lift:
		sound.stream=AudioStreamWAV.load_from_file("res://../production/audio/exports/ambience/fog_ferry.wav")
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	step(0.)
	ready_for_input=true


func interact() -> void:
	if route.state==Route.TRAVEL:
		return
	if route.state==Route.WALK:
		# The dungeon already checked proximity, combat, rescue and discovery.
		route.interact(true)
		if route.state==Route.TALK:
			talk=0.
			hud.line(route.mall,route.lift,people.size())
		return
	if talk<.46 or (embedded and close<.995):
		return
	if hud.choice:
		route.cancel()
		return
	route.interact(true)
	leaving=-1.
	before=route.mall
	starts=positions.duplicate()
	elapsed=0.
	if lift:
		lift_audio.start(before,people.size())
		entrance.assign(range(people.size()))
		if before:
			entrance.sort_custom(func(a: int,b: int) -> bool: return starts[a].x<starts[b].x)
		else:
			# The clock runs backwards. Clear the closest takeoff first.
			var hub := lift.court.position
			entrance.sort_custom(func(a: int,b: int) -> bool: return starts[a].distance_squared_to(hub)>starts[b].distance_squared_to(hub))
		return
	_assign_boats()


func _assign_boats() -> void:
	seats.clear()
	if people.size()==4:
		var order := [0,1,2,3]
		order.sort_custom(func(a: int,b: int) -> bool: return starts[a].z>starts[b].z)
		for j in 4:
			route.seats[order[j]]=int(j<2)
	elif people.size()==3:
		# Keep the random pairing. Let the front row go first, even when
		# that puts the solo passenger on the inner boat.
		var solo := route.seats.find(1)
		for i in 3:
			if starts[i].z>starts[solo].z+.5:
				for j in 3:
					route.seats[j]=1-route.seats[j]
				break
	for i in people.size():
		var lane := route.seats[i]
		var offset := 0.
		if route.seats.count(lane)==2:
			var left := route.seats.find(lane)
			var right := route.seats.rfind(lane)
			if starts[left].x>starts[right].x:
				left=right
			offset=-.46 if left==i else .46
		seats.append(offset)


func handle(event: InputEvent) -> void:
	if not ready_for_input:
		return
	if event is InputEventMouseMotion and route.state==Route.TALK and close>.95:
		if hud.confirm_box.has_point(event.position) or hud.cancel_box.has_point(event.position):
			hud.choice=hud.cancel_box.has_point(event.position)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if route.state==Route.TALK and close>.95:
			if hud.confirm_box.has_point(event.position):
				hud.choice=false
				interact()
			elif hud.cancel_box.has_point(event.position):
				route.cancel()
		return
	if not event.is_pressed() or event.is_echo():
		return
	var key: int=event.keycode if event is InputEventKey else 0
	var pad: int=event.button_index if event is InputEventJoypadButton else -1
	var slot := 1 if key==KEY_KP_0 else 0
	if pad>=0:
		slot=_pad_slot(event.device)
	if slot<0 or slot>=people.size():
		return
	if key==KEY_ESCAPE or pad==JOY_BUTTON_B:
		if route.state==Route.TALK:
			route.cancel()
		elif key==KEY_ESCAPE and not embedded:
			get_tree().quit()
	elif route.state==Route.TALK and (key in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB] or pad in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]):
		hud.choice=not hud.choice
	elif key in [KEY_F,KEY_ENTER,KEY_SPACE,KEY_KP_0] or pad in [JOY_BUTTON_X,JOY_BUTTON_A]:
		interact()


func _pad_slot(device: int) -> int:
	var n := pads.find(device)
	if n<0:
		return -1
	# Reserve up to two keyboard seats before assigning the connected pads.
	return n+clampi(people.size()-pads.size(),0,2)


func _ground(i: int,p: Vector3,facing: Vector3,dt: float) -> void:
	var rider := people[i]
	rider.actor.transform=Transform3D.IDENTITY
	var fighter := rider.fighter
	# Only cinematic doubles sample a directed path. Never write to a live fighter.
	var moved := (p-fighter.position)*Vector3(1,0,1)
	var velocity := moved/maxf(dt,.0001)
	var walking := velocity.length()>.25
	fighter.last_motion=moved
	fighter.input.move=(velocity/fighter.def.walk).limit_length() if walking else Vector3.ZERO
	fighter.position=p
	fighter.facing=velocity.normalized() if walking else facing
	rider.actor.weapon.transform=Transform3D.IDENTITY
	rider.actor.present(maxf(dt,.0001),eye.basis.z)
	rider.contact.position=p+Vector3.UP*.009
	rider.contact.basis=Basis.IDENTITY
	rider.shade.set_shader_parameter("weight",1.)


func _bank_camera(mall: bool,amount:=close) -> Transform3D:
	var wide := gate(mall)+Vector3(-.25,1.01,.48)
	if lift:
		wide=gate(mall)+Vector3(0,1.24,-1.12)
	var portrait := guides[int(mall)].position+Vector3(.115,1.035,0)
	var yaw := .31 if mall and lift else (.21 if mall else -.063)
	var orbit := Basis(Vector3.UP,lerpf(0. if lift else .12,yaw,amount))*Basis(Vector3.RIGHT,-lerpf(.29,.09,amount))
	return Transform3D(orbit,wide.lerp(portrait,amount)+orbit.z*36.)


func _waterfront(dt: float) -> void:
	var calling := route.state==Route.TRAVEL
	var back := route.mall
	eye.transform=_bank_camera(back)
	eye.size=lerpf(5.47,1.20,close)
	eye.near=lerpf(.05,35.5,smoothstep(.55,1.,close))
	var timing := 4. if lift else 0.
	river.pose(eye,timing,back,Take.vessel(timing,back))
	river.ferry.hide()
	if second:
		second.hide()
	if lift:
		lift.pose(0. if back else Lift.duration(people.size()),back,people.size(),age)
	river.weather.water.position.x=gate(back).x
	river.weather.water_paint.set_shader_parameter("age",age)
	river.weather.fog_paint.set_shader_parameter("focus",Vector2(gate(back).x,-2.8))
	river.weather.water_paint.set_shader_parameter("boat",Vector2(1000,0))
	river.weather.water_paint.set_shader_parameter("escort",Vector2.ZERO)
	if leaving>=0.:
		leaving+=dt
		var past := Take.vessel(sail_end()+leaving,before)
		past.origin.x+=(2.26 if before else 0.)+(-1. if before else 1.)*12.*smoothstep(.0,3.5,leaving)
		river.ferry.transform=past
		river.ferry.show()
		river.weather.water_paint.set_shader_parameter("boat",Vector2(past.origin.x,0))
		if second:
			second.transform=past.translated(Vector3(0,0,2.28))
			second.show()
			river.weather.water_paint.set_shader_parameter("escort",Vector2(past.origin.x,2.28))
		if leaving>3.6:
			leaving=-1.
	if not calling:
		for i in people.size():
			_ground(i,positions[i],positions[i].direction_to(guides[int(back)].position),dt)
			if people.size()>1 or lift:
				_tuck(people[i])
	else:
		for i in people.size():
			_ground(i,starts[i],Vector3.FORWARD if lift else Vector3.BACK,dt)
			if people.size()>1 or lift:
				_tuck(people[i])
			else:
				people[i]._cast_off(0.,-1. if before else 1.,0.,0.)


func _departure(i: int,t: float) -> Vector3:
	var target := gate(before)+Vector3.RIGHT*seats[i]
	var far := route.seats[i]==1
	var queue := target+Vector3.FORWARD*(.12 if far else 1.15)
	if not far:
		queue.x+=.48 if seats[i]>=0. else -.48
	var end := Take.FIRST if far else Take.BOARD
	var length := starts[i].distance_to(queue)
	var align := smoothstep(.25,.25+clampf(length*.74,.64,2.23),t)
	if people.size()==1:
		queue=target
		align=smoothstep(.31,1.48,t)
	target.z=Take.EDGE
	return starts[i].lerp(queue,align).lerp(target,smoothstep(end-(1.23 if far or people.size()==1 else 1.42),end-.27,t))


func sail_end() -> float:
	return 19.48 if second else 18.6


func _sail(t: float,dt: float) -> void:
	stage.returning=before
	stage.pose(t,dt)
	var join := smoothstep(0.,1.14,t)
	var land := smoothstep(17.36,sail_end(),t)
	var size := eye.size
	if before and t<4.:
		eye.position.x-=Scenery.course(t,true)-16.-1.58
		eye.position.x-=1.58*smoothstep(2.5,4.,t)
	eye.transform=_bank_camera(before).interpolate_with(eye.transform,join).interpolate_with(_bank_camera(not before),land)
	eye.size=lerpf(lerpf(5.47,size,join),5.47,land)
	river.ferry.show()
	var boat := Take.vessel(t,before)
	var gap := 2.28
	var slide := smoothstep(5.75,7.25,t)*(1.-smoothstep(14.4,16.18,t))
	var alongside := Take.vessel(t-Take.TRANSFER,before)
	alongside.origin.x=boat.origin.x+(1. if before else -1.)*slide*1.87
	alongside.origin.z=gap
	if second:
		second.show()
		second.transform=alongside
		if before:
			second.position.x+=2.26
		var room := (1.-smoothstep(9.1,10.63,t)+smoothstep(11.4,13.1,t))*(join-land)
		eye.size+=1.05*room
		eye.position.z+=room*.92
		var dock := smoothstep(2.45,3.91,t)-smoothstep(5.69,7.01,t)+smoothstep(14.91,16.36,t)-smoothstep(18.,19.45,t)
		var focus_point := eye.position-eye.basis.z*36.
		eye.rotate_y(.36*dock)
		eye.rotate_object_local(Vector3.RIGHT,-.22*dock)
		eye.position=focus_point+eye.basis.z*36.
		river.weather.water_paint.set_shader_parameter("escort",Vector2(second.position.x,gap))
		var hit := Scenery.TOUCH if t<11. else Scenery.PUSH-.09
		river.weather.water_paint.set_shader_parameter("second_hit",Vector2(Scenery.course(hit,before)+1.13,t-Take.TRANSFER-hit))
	river.weather.follow(eye,0)
	for i in people.size():
		var rider := people[i]
		var far := route.seats[i]==1
		var start := Take.FIRST if far else Take.BOARD
		var finish := Take.LAST if far else Take.LAND
		if t<start-.22:
			_ground(i,_departure(i,t),Vector3.BACK,dt)
			if second:
				_tuck(rider)
			else:
				rider._cast_off(t,-1. if before else 1.,0.,0.)
			continue
		if t>finish+.23:
			_step_aside(i,t,far,dt)
			continue
		rider.returning=before
		var v := alongside if far else boat
		var seat := 1.13+seats[i]*(-1. if before else 1.)
		if rider.actor.position.is_zero_approx():
			rider.fighter.position=Vector3(seat*(-1. if before else 1.),0,.11)
			rider.actor.snap()
		rider._passenger(t,dt,v,seat,boat if far else null)
		if people.size()>1:
			_tuck(rider)
			marks[i].visible=not (t>start and t<start+Take.HOP or t>finish-Take.HOP and t<finish or
				far and (t>Take.BOARD+Take.TRANSFER and t<Take.TOUCH+Take.TRANSFER or t>Take.PUSH+Take.TRANSFER and t<Take.LAND+Take.TRANSFER))


func quay_spot(i: int) -> Vector3:
	if not second:
		return gate(not before)+Vector3(-.34,0,-.18)
	var far := route.seats[i]==1
	var right := seats[i]>0.
	var x := (1.87 if right else .03) if far else (1.02 if right else -.76)
	if people.size()==2 and not far:
		x=-.76
	return gate(not before)+Vector3(x,0,-.06 if far else -1.17)


func _step_aside(i: int,at: float,far: bool,dt: float) -> void:
	# Clear the landing in two staggered rows once the knees have uncoiled.
	var rider := people[i]
	var landing := gate(not before)+Vector3.RIGHT*seats[i]
	landing.z=Take.EDGE
	if not rider.actor.position.is_zero_approx():
		rider.fighter.position=landing
		rider.actor.snap()
	var target := quay_spot(i)
	var amount := smoothstep((Take.LAST if far else Take.LAND)+.23,19.36 if far else 18.55,at)
	var p := landing.lerp(target,amount)
	# Step through the gap in the parapet before fanning out on the quay.
	p.x=lerpf(landing.x,target.x,smoothstep(.46,1.,amount))
	var face := p.direction_to(guides[int(not before)].position)
	_ground(i,p,landing.direction_to(target).slerp(face,smoothstep(.58,1.,amount)),dt)
	if second:
		_tuck(rider)
		marks[i].show()
	else:
		var w := rider.actor.weapon
		var release := smoothstep(.38,1.,amount)
		var rest := w.transform
		rider._cast_off(at,-1. if before else 1.,0.,0.)
		var pivot := (w.transform*w.hub).lerp(rest*w.hub,release)
		w.basis=w.basis.slerp(rest.basis,release)
		w.position=pivot-w.basis*w.hub


func _tuck(rider: Take) -> void:
	var w := rider.actor.weapon
	var aim := Vector3(.04,1.,-.14).normalized()
	var spin := Basis(Quaternion(w.hub.direction_to(w.tip),aim))
	w.transform=Transform3D(spin,rider.fighter.position+Vector3(.34,.53,.04)-spin*w.hub)


func _ride(clock: float,dt: float) -> void:
	var count := people.size()
	var t := clock if before else Lift.duration(count)-clock
	var bank := t<Lift.CHANGE
	lift.pose(t,before,count,age)
	lift.camera(eye,t,count,_bank_camera(bank))
	hud.veil=Lift.darkness(t)
	river.pose(eye,4.,bank,Take.vessel(4.,bank))
	river.ferry.hide()
	for i in count:
		# The well is single file; behind closed doors, return to parallel seat order.
		var slot := i if bank and not before else entrance[i]
		var rider := people[slot]
		var shore := starts[slot]-gate(bank) if bank==before else Lift.arrival(bank,i)
		var p := Lift.route_point(t,i,count,shore,before)
		var tick := Lift.emerge(t,i)
		var face := Vector3.FORWARD if before==bank else Vector3.BACK
		if bank and before:
			face=Vector3.FORWARD.rotated(Vector3.UP,PI*smoothstep(2.43+i*.24,2.96+i*.24,t))
		if not bank:
			face=Lift.well_way(i,shore,before)*(1. if before else -1.)
		if bank!=before:
			var end := 1.-smoothstep(.03,.68,t) if bank else smoothstep(2.03,2.72,tick)
			var aside := shore.direction_to(guides[int(bank)].position-gate(bank))
			if not bank and i<count-1:
				var wait := smoothstep(2.03,2.76,tick)*(1.-smoothstep(Lift.duration(count)-.83,Lift.duration(count)-.1,t))
				aside=aside.slerp(shore.direction_to(Vector3(0,0,Lift.WELL)),wait)
			face=face.slerp(aside,end)
		# Anchor the pose locally in flight: a leap is not a run up the wall.
		var air := not bank and tick<Lift.LAND
		var foot := gate(bank)+p
		var anchor := gate(bank)+Lift.route_point(Lift.RISE+Lift.OFFSETS[i]+Lift.LAND,i,count,shore) if air else foot
		if (rider.fighter.position-anchor).length()>1.:
			rider.fighter.position=anchor
			rider.actor.snap()
		_ground(slot,anchor,face,dt)
		var phase := (tick-Lift.LIP)/(Lift.LAND-Lift.LIP)
		var hop := clampf(phase,0.,1.)
		if not bank and tick>.0 and tick<Lift.LAND+.32:
			rider._jump(phase if before else 1.-phase,.72,not before)
		_tuck(rider)
		if air:
			var arc := 4.*hop*(1.-hop)
			rider.actor.weapon.position+=Vector3(.235,-.33,.14)*arc
		if not bank and i%2==0 and i<count-1:
			# Pass the weapon around the outside shoulder while watching the well.
			var pass_by := smoothstep(1.36,1.85,tick)*(1.-smoothstep(Lift.duration(count)-.63,Lift.duration(count),t))
			rider.actor.weapon.position+=Vector3(-.79*pass_by,-.13*pass_by,-.43*sin(PI*pass_by))
		# Skin.apply converts a world-space pose back to local bones. Move the
		# rig only after the jump pose, so the body travels with the mantle.
		rider.actor.position=foot-anchor
		rider.actor.visible=bank or tick>0.
		rider.contact.visible=not air


func step(dt: float) -> void:
	age+=dt
	if route.state==Route.TALK:
		talk+=dt
	var traveling := route.state==Route.TRAVEL
	var start := elapsed
	if traveling:
		elapsed+=dt
	var target := route.state==Route.TALK or traveling and elapsed<.86
	close=move_toward(close,float(target),dt/(.92 if embedded and not traveling else .52))
	focus.dof_blur_far_enabled=close>.12
	focus.dof_blur_amount=.22*close
	for rider in people:
		rider.actor.visible=close<.64
		rider.contact.visible=rider.actor.visible
	var t := elapsed-CALL
	if not traveling or t<0.:
		_waterfront(dt)
	else:
		eye.near=.05
		if start<CALL and not lift:
			sound.play()
		if lift:
			lift_audio.advance(t)
			_ride(t,dt)
		else:
			_sail(t,dt)
		if t>=(Lift.duration(people.size()) if lift else sail_end()):
			for i in people.size():
				var rider := people[i]
				positions[i]=rider.actor.transform*rider.fighter.position
				rider.fighter.position=positions[i]
				rider.actor.snap()
			if not lift:
				leaving=0.
			route.arrive()
			elapsed=0.
	for guide in guides:
		if guide.is_visible_in_tree():
			guide.act(age,talk if route.state==Route.TALK else -1.,elapsed if traveling and t<0. else -1.,eye.rotation.y)
	hud.hint=Vector2.ZERO
	if not embedded and route.state==Route.WALK and close==0.:
		hud.prompt="F"
		hud.hint=eye.unproject_position(guides[int(route.mall)].position+Vector3.UP*1.83)
	hud.answering=traveling
	hud.progress=smoothstep(.31,1.,close) if route.state!=Route.WALK else 0.
	hud.queue_redraw()


func _exit_tree() -> void:
	if not embedded:
		Scenery.Models.forget()
