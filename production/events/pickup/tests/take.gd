extends "../room.gd"
const Pilot = preload("pilot.gd")
var pilot := Pilot.new()
var claims := 0
var wrong := 0
var returned := 0
var faults := 0
var turns := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	pilot.mistake = "mistake" in args
	pilot.fooled = "fooled" in args
	if "party" in args:
		guests = [-1,101,102]
	elif "duo" in args:
		guests = [-1]
	elif "trio" in args:
		guests = [-1,101]
	var variant := 0 if guests.is_empty() else 7
	for arg in args:
		if arg.begins_with("variant="):
			variant = int(arg.trim_prefix("variant="))
	card = W.Card.new(guests.size()+1,variant,0,3)
	super()
	if live and "silhouette" in args:
		var black := StandardMaterial3D.new()
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		black.albedo_color = Color.BLACK
		for node in pass_view.trays:
			node.material_override = black


func _physics_process(_delta: float) -> void:
	advance(world.fighters.map(func(f): return pilot.input(world,f)))
	for e in world.events:
		if e.kind in [&"ring",&"feed",&"push",&"served",&"reject",&"result",&"claimed",&"reverse",&"clutch"]:
			print(world.ticks," ",e.kind," id=",e.get("id",-1)," score=",world.score)
		if e.kind == &"reverse":
			turns += 1
		if e.kind == &"claimed":
			claims += 1
			if e.bonus != maxi(0,[0,1,1,2][card.mode]-int(pilot.fooled)):
				faults += 1
		if e.kind == &"reject":
			wrong += 1
		if e.kind == &"again":
			returned += 1
	if live:
		if counter.lamps.size() != card.total or counter.flaps.size() != card.ports:
			faults += 1
		if counter.lamps.filter(func(lamp): return lamp.visible).size() != world.score:
			faults += 1
		if world.phase == W.RESULT and pass_view.extras.filter(func(token): return token.visible).size() != world.bonus():
			faults += 1
		for d in world.dishes:
			if d.state == W.SENT and world.ticks-d.sent == 49:
				if d.correct and not pass_view.checks[d.gate].visible:
					faults += 1
				if not d.correct and (not pass_view.gloves[d.gate].visible or not pass_view.tickets[d.id].visible):
					faults += 1
		if marks.size() != (0 if guests.is_empty() else 1+guests.size()):
			faults += 1
	if world.phase == W.TAKEN and world.age == 90 or world.ticks > 3600:
		var ok := claims == 1 and wrong == int(pilot.mistake)+int(pilot.fooled) and world.score == card.total-int(pilot.mistake) \
				and faults == 0 and returned == 0 and turns == int(card.reverses())
		print("Pickup take: score=",world.score," bonus=",world.bonus()," receipts=",claims," returns=",returned," faults=",faults," ok=",ok)
		get_tree().quit(0 if ok else 1)
