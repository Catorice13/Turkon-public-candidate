extends Node3D
## Local poses only. The actor and its ground shadow stay independent of the jump arc.
const ASSET = preload("res://stick/Stick.glb")
var rig: Node3D
var skeleton: Skeleton3D
var crust := ShaderMaterial.new()
var parts: Array[MeshInstance3D] = []
var lift := 0.
var charred := 0.
var gap := 0.
var age := 0.
var tilt := 0.
var core := 0
var stem := 0
var tips := PackedInt32Array()
var rest := {}

func _ready() -> void:
	rig = ASSET.instantiate()
	add_child(rig)
	skeleton = rig.find_children("*", "Skeleton3D", true, false)[0]
	stem = skeleton.find_bone("Stem")
	core = skeleton.find_bone("Bend")
	for key in ["TipL", "TipR"]: tips.append(skeleton.find_bone(key))
	for i in skeleton.get_bone_count(): rest[i] = skeleton.get_bone_rest(i).basis.orthonormalized()
	crust.shader = preload("res://stick/toast.gdshader")
	crust.set_shader_parameter("finish", 1.)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://jiao/wash.gdshader")
	ink.set_shader_parameter("finish", 3.)
	for mesh in rig.find_children("*", "MeshInstance3D", true, false):
		if "Crisp" in mesh.name:
			mesh.material_override = crust
			parts.append(mesh)
		else: mesh.material_override = ink

func bend(id: int, pitch: float, roll: float) -> void:
	var basis_pose: Basis = Basis.from_euler(Vector3(pitch,0.,roll)) * rest[id]
	skeleton.set_bone_pose_rotation(id, basis_pose.get_rotation_quaternion())

func pose(dt: float, phase: float, height: float, pressure: float, burn: float, hurt: float, death: float) -> void:
	age += dt
	charred = burn
	crust.set_shader_parameter("charred", burn)
	crust.set_shader_parameter("heated", pressure * (.7+.3*sin(age*26.)))
	var crouch := smoothstep(.0,.19,phase)*(1.-smoothstep(.205,.29,phase))
	var airborne := clampf((phase-.27)/.40,0.,1.)
	var spring := sin(PI * airborne)
	var launch := smoothstep(.19,.30,phase)*(1.-smoothstep(.30,.45,phase))
	var land := smoothstep(.59,.71,phase)*(1.-smoothstep(.71,.84,phase))
	var settle := sin(PI*clampf((phase-.75)/.25,0.,1.))
	var bounce := sin(age*3.8)
	var height_scale := 1.+.012*bounce-.275*crouch+.09*launch-.18*land+.055*settle-.048*pressure-.13*hurt
	var target_lean := .16*crouch+.12*spring+.19*land-.105*settle-.13*hurt
	tilt = lerpf(tilt,target_lean,1.-exp(-dt/.038))
	lift = height*4.*airborne*(1.-airborne)
	var width := 1./sqrt(height_scale)
	rig.scale = Vector3(width, height_scale*maxf(.025,1.-death), width)
	# Rotate from the soles through take-off. Upper body settles slightly later.
	rig.rotation.x = .215*spring+.048*launch
	rig.position.y = lift+.006+.029*spring
	bend(core,tilt,.015*bounce+.045*spring)
	# Most of the seam is shared. Only the last third can flex apart.
	gap = .067*burn - .045*crouch + .034*spring
	for i in 2:
		var sign_side := 1. if i==0 else -1.
		var lag := .046*sin(phase*TAU*2.+i*.8)*sin(phase*PI)
		var quiver := sin(age*17.+i*1.1)*burn*.031
		bend(tips[i], .132*crouch+.13*land-.15*launch+lag+quiver,sign_side*(gap+lag*.58+quiver))

