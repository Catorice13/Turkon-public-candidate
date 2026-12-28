extends Node3D
## A cherry-fuse bonbon. The shell turns as a unit; the bow and shoes trail it.
const E = preload("enamel.gd")
const F = E.F
const C = E.C
const Room = preload("encounter.gd")
const HEIGHT := 0.561
var shoes: Array[Node3D] = []
var gloves: Array[Node3D] = []
var eyes: Node3D
var bow: Node3D
var cherry: Node3D
var light: Node3D
var yaw := 0.0
var _lean := 0.0


func build() -> void:
	var shell := F.new()
	var blueberry := C.new(Color("253353"),0.21,0.35,0.033)
	var face := C.new(Color("ffdda0"),0.29,0,0.21)
	var dots := C.new(Color("28182d"),0.17)
	var candy := C.new(Color("f63152"),0.21,0.07,0.17)
	var cream := C.new(Color("fff5df"),0.33,0.0,0.17)
	shell.ball(E.at(),Vector3(0.439,0.415,0.408),blueberry,32)
	# Ivory heart-shaped face inset, framed by the dark round casing.
	var mask := E.at(0,0.035,0.268).rotated_local(Vector3.RIGHT,-0.26)
	shell.ball(mask,Vector3(0.373,0.267,0.164),face,28)
	var pupils := F.new()
	for s: float in [-1,1]:
		shell.ball(mask*E.at(s*0.147,0.068,0.015),Vector3(0.207,0.201,0.128),face,22)
		shell.ball((mask*E.at(s*0.246,-0.055,0.121)).rotated_local(Vector3.UP,s*0.29),Vector3(0.069,0.036,0.019),E.pink,16)
		var dot := E.at(s*0.138,0,0)
		pupils.ball(dot,Vector3(0.061,0.086,0.039),dots,20)
		pupils.ball(dot*E.at(-0.013,0.035,0.036),Vector3.ONE*0.021,E.milk,10)
		pupils.ball(dot*E.at(0.019,-0.024,0.037),Vector3.ONE*0.011,E.milk,8)
		var shoe := F.new()
		shoe.tube(E.at(0,-0.097,0),0.049,0.046,0.139,blueberry,12)
		shoe.ball(E.at(0,-0.121,0.051),Vector3(0.131,0.098,0.168),candy,16)
		shoe.ball(E.at(0,-0.182,0.051),Vector3(0.128,0.044,0.167),cream,16)
		shoes.append(E.attach(self,shoe,E.at(0.177*s,-0.339,0)))
		var paw := F.new()
		paw.ball(E.at(0,-0.054,0.018),Vector3(0.069,0.127,0.072),blueberry,14)
		paw.ball(E.at(0.034*s,-0.149,0.075),Vector3(0.087,0.107,0.096),cream,16)
		paw.ball(E.at(-0.017*s,-0.112,0.137),Vector3.ONE*0.048,cream,12)
		gloves.append(E.attach(self,paw,E.at(0.402*s,0.036,0.022)))
	eyes = E.attach(self,pupils,mask*E.at(0,0.035,0.157))
	shell.ball(mask*E.at(0,-0.067,0.158),Vector3(0.055,0.045,0.015),dots,16)
	shell.ball(mask*E.at(0,-0.083,0.168),Vector3(0.035,0.022,0.009),candy,14)
	shell.ball(E.at(0,-0.26,0),Vector3(0.392,0.094,0.393),candy,24)
	E.disc(shell,E.at(0,-0.263,0.371),0.078,0.045,E.brass,20)
	var jewel := F.new()
	E.disc(jewel,E.at(),0.052,0.025,E.mint,16)
	light = E.attach(self,jewel,E.at(0,-0.263,0.414))
	var scarf := F.new()
	for s: float in [-1,1]:
		var end := E.at(s*0.079,0.012,-0.173).rotated_local(Vector3.UP,-s*0.34)
		scarf.ball(end,Vector3(0.112,0.043,0.251),candy,16)
		scarf.ball(end*E.at(0,0,-0.142),Vector3(0.10,0.045,0.026),E.gold,12)
	bow = E.attach(self,scarf,E.at(-0.106,-0.226,-0.291))
	shell.tube(E.at(0,0.374,0),0.161,0.136,0.086,E.brass,22,0.016)
	var fuse := F.new()
	fuse.bar(Vector3.ZERO,Vector3(0.074,0.156,-0.013),Vector2(0.046,0.045),E.cocoa,0.012)
	fuse.ball(E.at(0.083,0.17,0),Vector3(0.117,0.117,0.108),candy,20)
	fuse.ball(E.at(0.049,0.218,0.083),Vector3.ONE*0.025,E.milk,10)
	fuse.ball(E.at(-0.081,0.126,0).rotated_local(Vector3.BACK,-0.48),Vector3(0.149,0.057,0.082),E.jade,16)
	fuse.ball(E.at(-0.082,0.145,0.024).rotated_local(Vector3.BACK,-0.48),Vector3(0.135,0.037,0.072),C.leaf_tip,14)
	cherry = E.attach(self,fuse,E.at(0,0.435,0.014))
	E.attach(self,shell)


func pose(tick: int, pet: Room.Pet = null) -> void:
	var walk := minf(pet.last_motion.length()*16,1.0) if pet else 0.0
	var resting := pet != null and not pet.alive()
	var step := sin(pet.hop) if pet else sin(tick*0.21)
	var braced := smoothstep(0,21,22-pet.wind) if pet and pet.wind else 0.0
	var recoil := clampf((76.0-pet.cool)/34.0,0,1) if pet else 1.0
	var spring := sin(PI*recoil)
	var breathe := 0.035*sin(tick*0.086)
	if pet:
		var way := get_parent_node_3d().global_basis.inverse()*pet.facing
		var want := atan2(way.x,way.z)
		yaw = lerp_angle(yaw,want,0.24 if not pet.wind else 0.57)
		if pet.wind == 1 or pet.cool == 76:
			yaw = want
		global_position = pet.global_position+Vector3.UP*(HEIGHT+absf(step)*walk*0.104+0.414*spring)
		rotation.y = yaw
		rotation.z = step*walk*0.115+sin(tick*0.94)*pet.flash*0.029
		_lean = lerpf(_lean,0.18*walk-0.26*braced,0.29)
		rotation.x = _lean-0.48*spring
		if resting:
			global_position.y -= 0.113
	var size := (0.8 if resting else 1.0)+0.17*braced-0.18*spring
	scale = Vector3.ONE*size
	scale.y *= 1.0+breathe-0.31*braced+0.16*spring
	cherry.rotation.z = 0.19*sin(tick*0.157)+walk*0.22*step+0.32*braced*sin(tick*0.83)
	eyes.scale.y = 0.13 if resting or braced>0.63 else 0.99-0.91*(1.0-smoothstep(0,5,absf(tick%165-37)))
	bow.rotation.x = 0.24+0.32*walk+0.18*sin(tick*0.209)
	light.visible = not resting
	for i in 2:
		var side := 1 if i else -1
		shoes[i].rotation.x = side*step*(walk*0.93 if pet else 0.36)+spring*0.66
		gloves[i].rotation.z = side*(0.21+0.43*walk+braced*1.02+1.47*spring if pet else 1.84+step*0.32)
		gloves[i].rotation.x = -0.29-side*walk*step*0.65
