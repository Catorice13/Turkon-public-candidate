extends Node3D

signal embark

const Scenery = preload("scenery.gd")
const Actor = preload("../whitebox_room/view/actor_view.gd")
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const CORN = preload("res://combat/content/corn.tres")
const LOAF = preload("res://combat/content/baguette.tres")
const DURATION := 18.
const RATE := 60
const FRAMES := 1080
const TOUCH := Scenery.TOUCH
const PUSH := Scenery.PUSH
const HOP := .5
const BOARD := TOUCH-HOP
const LAND := PUSH+HOP
const EDGE := -1.77
const TRANSFER := .23
const FIRST := 4.02
const LAST := 17.99
const OUT := "res://../../production/reviews/fog_ferry_r2/"
var eye := Camera3D.new()
var river: Scenery
var actor: Actor
var fighter: Actor.Fighter
var sound: AudioStreamPlayer
var contact: MeshInstance3D
var shade := ShaderMaterial.new()
var returning := false
var shot_time := 0.
var plate


func handle_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			get_tree().quit()
		elif event.keycode in [KEY_SPACE,KEY_F,KEY_ENTER]:
			embark.emit()


func setup(empty: bool, corn: bool, background = null, by_lift := false, tandem := false) -> void:
	plate=background
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.far=220.
	add_child(eye)
	if plate==null:
		river=Scenery.new()
		add_child(river)
		river.lift_stop=by_lift
		river.two_boats=tandem
		river.build()
	else:
		plate.install(self)
	if not empty:
		sound=AudioStreamPlayer.new()
		setup_rider(0,corn)
		add_child(sound)
		sound.stream=AudioStreamWAV.load_from_file("res://../production/audio/exports/ambience/fog_ferry.wav")
	pose(0.,1./RATE)


func setup_rider(slot: int,corn: bool,source: Actor=null) -> void:
	fighter=Actor.Fighter.new()
	add_child(fighter)
	var base := source.fighter.weapon.base if source else (CORN if corn else LOAF)
	fighter.setup(slot,source.fighter.def if source else BODY,Weapon.new(base))
	actor=Actor.new()
	add_child(actor)
	actor.setup(fighter,source.look if source else Actor.Look.MUYE)
	actor._mist.hide()
	var shadow := PlaneMesh.new()
	shadow.size=Vector2(1.22,.88)
	shade.shader=preload("contact.gdshader")
	contact=MeshInstance3D.new()
	contact.mesh=shadow
	contact.material_override=shade
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.layers=Scenery.Mirror.REAL
	add_child(contact)


static func vessel(t: float,back: bool) -> Transform3D:
	var x := Scenery.course(t,back)
	var lag := maxf(0.,t-3.77)
	var settling := sin(8.*lag)*exp(-2.43*lag)
	# A footfall on the foredeck excites heave and pitch at different frequencies.
	var on := maxf(0.,t-TOUCH)
	var off := maxf(0.,t-PUSH+.09)
	var loaded := smoothstep(0.,.21,on)*(1.-smoothstep(.09,.32,off))
	var bob := .022*sin(t*2.41)+.017*sin(t*1.62)+.053*settling-.036*loaded
	bob-=.162*sin(9.9*on)*exp(-2.72*on)+.088*sin(10.8*off)*exp(-2.65*off)
	var tilt := .009*sin(t*2.16)+.017*settling-.009*loaded
	tilt-=.046*sin(8.3*on)*exp(-2.33*on)+.028*sin(8.6*off)*exp(-2.45*off)
	var roll := .042*sin(11.8*on)*exp(-2.8*on)-.026*sin(11.*off)*exp(-2.86*off)
	var turn := Basis(Vector3.UP,PI if back else 0.)
	return Transform3D(turn*Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,roll),Vector3(x,Scenery.TIDE+bob,0))


func pose(t: float,dt: float) -> void:
	shot_time=t
	var boat := vessel(t,returning)
	var x := boat.origin.x
	var dir := -1. if returning else 1.
	var wide := smoothstep(5.31,8.34,t)*(1.-smoothstep(14.42,17.87,t))
	var near_bridge := smoothstep(8.57,10.79,t)*(1.-smoothstep(11.13,13.13,t))
	var yaw := .32*(1.-smoothstep(2.17,4.47,t))-.68*dir*smoothstep(6.35,8.87,t)*(1.-smoothstep(8.91,9.96,t))
	yaw+=.29*smoothstep(12.92,15.74,t)*(1.-smoothstep(15.74,17.25,t))
	var pitch := deg_to_rad(lerpf(15.,8.6,wide))
	var screen := eye.get_viewport().get_visible_rect().size
	var aspect := screen.x/maxf(1.,screen.y)
	# Keep the centre cut inside solid masonry even on ultrawide windows.
	var cut_height := minf(3.73,(2.*Scenery.PIER-.52)/maxf(.1,aspect))
	eye.size=lerpf(5.47+2.27*wide,cut_height,near_bridge)
	var hub := Vector3(lerpf(-15.59,x,smoothstep(3.47,5.7,t)) if not returning else x, .695+wide*.35,-1.28*(1.-wide))
	hub.x+=.61*(1.-wide)+1.1*wide*(1.-near_bridge)*dir
	if not returning:
		hub.x-=2.31*smoothstep(.54,2.33,t)*(1.-smoothstep(2.35,4.38,t))
	hub.y+=.54*wide
	# Let the wall take over briefly, without slowing the ferry or moving the approach shot.
	var glimpse := smoothstep(9.98,10.71,t)*(1.-smoothstep(11.32,12.02,t))
	hub.x=lerpf(hub.x,x*.12,glimpse)
	hub.y+=.106*glimpse
	var orbit := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-pitch)
	eye.transform=Transform3D(orbit,hub+orbit.z*36.)
	if river:
		river.pose(eye,t,returning,boat)
	else:
		plate.show_frame(t,eye,hub,x,returning)
	if actor:
		_passenger(t,dt,boat)


func _deck(boat: Transform3D) -> Transform3D:
	var deck := boat.translated_local(Vector3.UP*Scenery.Skiff.DECK)
	if returning:
		deck.basis=deck.basis*Basis(Vector3.UP,PI)
		deck.origin.x+=2.26
	return deck


func _passenger(t: float,dt: float,boat: Transform3D,seat := 1.13,via: Variant=null) -> void:
	# Outer passengers take the open foredeck as a stepping stone, in both directions.
	var outer := via!=null
	var stamp := t-TRANSFER if outer else t
	var boarding := t<11.
	var phase := (stamp-(BOARD if boarding else PUSH))/HOP
	var ashore := Transform3D(Basis.IDENTITY,Vector3(-16. if boarding!=returning else 16.,Scenery.LAND,EDGE-.11))
	if returning:
		ashore.origin.x+=2.26
	var aboard := _deck(boat)
	if outer:
		var intermediate := _deck(via)
		if (boarding and t<(FIRST+TOUCH+TRANSFER)*.5) or (not boarding and t>(PUSH+TRANSFER+LAST)*.5):
			phase=(t-(FIRST if boarding else LAST-HOP))/HOP
			aboard=intermediate
		else:
			ashore=intermediate
	var u := clampf(phase,0.,1.)
	var ride := lerpf(u,smoothstep(0.,1.,u),.18)
	if not boarding:
		ride=1.-ride
	var arc := 4.*u*(1.-u)
	var way := -1. if returning else 1.
	# The actor stays at a fixed rig origin. Neither flying nor sailing advances the gait.
	actor.transform=Transform3D.IDENTITY
	var turn := way*(1.59*smoothstep(5.39,6.01,stamp)+1.55*smoothstep(15.62,16.32,stamp))
	fighter.facing=Vector3(sin(turn),0,cos(turn))
	fighter.position=Vector3(seat*way,0,.11)
	fighter.last_motion=Vector3.ZERO
	fighter.input.move=Vector3.ZERO
	actor.weapon.transform=Transform3D.IDENTITY
	actor.present(maxf(.0001,dt),eye.basis.z)
	_jump(phase,.66)
	_cast_off(t,way,ride,arc)
	actor.transform=ashore.interpolate_with(aboard,ride)
	actor.position.y+=.385*arc
	contact.transform=aboard if ride>.5 else ashore
	contact.translate_object_local(fighter.position+Vector3.UP*(.014 if ride>.5 else .006))
	shade.set_shader_parameter("weight",1.-smoothstep(.0,.66,arc))


func _cast_off(t: float,way: float,ride: float,arc: float) -> void:
	actor.weapon.position.x=way*(.51+(.56 if returning else -.274)*absf(eye.basis.z.x))*ride
	actor.weapon.position.y=-.257*ride+.15*arc
	if not returning and fighter.weapon.def==LOAF:
		# Hold the tip clear of the lantern as the camera turns towards the arch.
		var tuck := smoothstep(.11,.62,-eye.basis.z.x)*ride
		var upright := Basis(Vector3.BACK,.365*tuck)
		actor.weapon.basis=upright
		actor.weapon.position+=actor.weapon.hub-upright*actor.weapon.hub
	# Lead the turn independently of the wrists, between the shoulder and lantern.
	var guard := 1.-smoothstep(6.,6.68,t)+smoothstep(14.96,15.61,t)
	var low := fighter.weapon.def==CORN
	if guard>0. or low:
		var w := actor.weapon
		var height := (.88 if low else .53)+.038*sin(3.*t)+.124*arc
		var root := fighter.position+Vector3(way*(.583+.103*arc),height,.08-.29*arc)
		var aim := Vector3(way*.13,.69 if low else 1.,-.62 if low else -.24).normalized()
		if low:
			var angle := smoothstep(.18,.60,-way*eye.basis.z.x)
			root+=Vector3(-way*.165,0.,.08-.10*angle)*(1.-guard)
			var carry := Vector3(way*(.65-.22*angle),.79,.02-.52*angle)
			aim=carry.normalized().slerp(aim,guard)
		var spin := Basis(Quaternion(w.hub.direction_to(w.tip),aim))
		var hover := Transform3D(spin,root-spin*w.hub)
		w.transform=hover if low else w.transform.interpolate_with(hover,guard)


func _jump(phase: float,strength: float,falling := false) -> void:
	var u := clampf(phase,0.,1.)
	var arc := 4.*u*(1.-u)*strength
	var coil := smoothstep(-.37,-.11,phase)*(1.-smoothstep(-.11,.08,phase))*strength
	var absorb := smoothstep(.94,1.16,phase)*(1.-smoothstep(1.16,1.50,phase))*strength
	if falling:
		absorb=0.
		arc+=.39*smoothstep(.65,1.,phase)*(1.-smoothstep(1.15,1.74,phase))
	if coil+arc+absorb<=0.:
		return
	var person := actor.performer
	var p := person.pose
	var build := person.build
	var f := person.forward
	var r := person.right
	var bend := .158*coil+.17*absorb+.088*arc
	var lean := Basis(r,-(.25*coil+.17*arc+.29*absorb))
	var lower := Vector3.DOWN*bend+f*(.11*arc-.06*coil+.045*absorb)
	p.hips.origin+=lower
	p.chest.origin=p.hips.origin+lean*(p.chest.origin+lower-p.hips.origin)
	p.chest.basis=lean*p.chest.basis
	p.head=Basis(r,-.12*(coil+arc+absorb))*p.head
	for i in 2:
		var side := -1. if i==0 else 1.
		var hand := p.wrist[i]+lower+r*side*(.158*arc+.09*absorb)+Vector3.UP*.12*arc
		hand+=f*(.21*side*arc-.21*coil+.14*absorb)
		p.shoulder[i]=p.chest*Vector3(build.shoulder.x*side,build.shoulder.y,build.shoulder.z)
		person.reach_to(i,hand,-f+r*side*.35)
		p.hip[i]+=lower
		var foot := p.ankle[i]+arc*(f*side*.164+Vector3.UP*(.218 if i==1 else .107))
		var leg := Actor.Performer.Pose.bend(p.hip[i],foot,build.thigh,build.shin,f+r*side*.13)
		p.knee[i]=leg[0]
		p.ankle[i]=leg[1]
		p.sole[i]=Basis(r,-arc*(.52 if i==0 else .11))*p.sole[i]
	person.skin.apply(p)


func _exit_tree() -> void:
	if plate:
		plate.close()
		Actor.Wear.forget()
