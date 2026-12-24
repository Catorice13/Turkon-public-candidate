extends Node3D
## Scrub a fixed pose by distance, including on the way back.

var pieces: Array[Dictionary] = []
var kit
var half: Vector2
var fraction := 0.
var settled := 0
var berth: Vector3


func prepare(source, anchor: Vector3, extent: Vector2) -> void:
	kit = source
	berth = anchor
	half = extent
	var size := Vector3(half.x/12.,1.,half.y/8.)
	for label in ["Bank", "Paving"]:
		kit.place(self,label,Vector3.ZERO,0.,size)
	for i in 9:
		var side := -1 if i % 2 else 1
		var at := Vector3(side*half.x*(.28+i*.076),-.72+.13*cos(i),half.y+.12)
		kit.quay.card(self,at,Vector2(1.36,1.67+.38*sin(i)),"vine.png")
	var cloud: MeshInstance3D = kit.quay.card(self,Vector3(0.,-1.94,half.y+.36),Vector2(half.x*2.8,3.8),"vapour.png")
	cloud.material_override.albedo_color.a = .84
	cloud.material_override.render_priority = -2
	dock(0.)


func dock(t: float) -> void:
	var drift := 1. - smoothstep(0.,1.,t)
	position = berth + Vector3(2.25, -.24, -3.1)*drift
	rotation.y = -.17*drift
	scale = Vector3.ONE*(1.-.49*drift)


func add_piece(label: String, at: Vector3, start: float, size := Vector3.ONE, yaw := 0.) -> void:
	var item := Node3D.new()
	item.name = label
	add_child(item)
	kit.furnish(item,label)
	var side := -1. if at.x < 0. else 1.
	var rise := 3.6
	var span := 4.6
	var turn := 1.68
	match label:
		"Reef": rise = 1.35; span = 3.3
		"Railing": rise = 2.4; turn = 2.35
		"Frame": rise = 2.9; span = 1.6
		"Eaves": rise = 3.4; span = 2.8; turn = 1.21
		"Willow": rise = 1.85; span = 5.5; turn = 1.14
	var shadow := Node3D.new()
	add_child(shadow)
	shadow.position = Vector3(at.x,0.,at.z)
	shadow.rotation.y = yaw
	if label != "Eaves":
		var footprint := Vector2(7.*size.x,.48) if label == "Railing" else Vector2(3.4,1.87)
		kit.quay.contact(shadow,Vector3.ZERO,footprint)
	var wash: MeshInstance3D = kit.quay.card(self,shadow.position+Vector3.UP*.14,Vector2(3.8,.84),"vapour.png")
	wash.material_override.render_priority = 4
	item.hide()
	shadow.hide()
	wash.hide()
	pieces.append({"item":item, "at":at, "yaw":yaw, "size":size, "delay":start,
		"from":Vector3(side*span,rise,-1.8),"turn":-side*turn,"shadow":shadow,"wash":wash,"t":0.})


func raise_to(requested: float) -> void:
	fraction = clampf(requested,0.,1.)
	settled = 0
	for piece in pieces:
		var t := clampf(inverse_lerp(piece.delay,minf(1.,piece.delay+.35),fraction),0.,1.)
		if t == 1.: settled += 1
		if t == piece.t: continue
		piece.t = t
		var item: Node3D = piece.item
		item.visible = t > 0.
		var flight := smoothstep(0.,.86,t)
		var landing := sin(PI*clampf((t-.86)/.14,0.,1.))
		item.position = piece.at + piece.from*(1.-flight) + Vector3.UP*(.54*sin(flight*PI)+.065*landing)
		item.rotation = Vector3(-.74*(1.-flight),piece.yaw+.49*(1.-flight),piece.turn*(1.-flight))
		item.scale = piece.size * Vector3(1.,maxf(.025,smoothstep(.03,.6,t)),1.) * lerpf(.12,1.,smoothstep(0.,.65,t))
		piece.shadow.visible = t > .47
		piece.shadow.scale = Vector3.ONE * maxf(.01,smoothstep(.47,.9,t))
		piece.wash.visible = t > .63 and t < 1.
		piece.wash.scale.x = .32 + 1.27*smoothstep(.63,1.,t)
		piece.wash.material_override.albedo_color.a = .76*sin(PI*smoothstep(.63,1.,t))
		if t == 1.:
			item.position = piece.at
			item.rotation = Vector3(0.,piece.yaw,0.)
			item.scale = piece.size
