extends Node3D

var bones: Skeleton3D
var step := 0.0
var pace := 0.0
var age := 0.0
var layers: Array[MeshInstance3D] = []


func _ready() -> void:
	var body := preload("art/Muye.glb").instantiate()
	add_child(body)
	bones = body.find_children("*","Skeleton3D",true,false)[0]
	for mesh in body.find_children("*","MeshInstance3D",true,false):
		mesh.layers = 32
		layers.append(mesh)
	rotation.y = PI


func lean(bone: String, angle: Vector3) -> void:
	var id := bones.find_bone(bone)
	var bind := bones.get_bone_global_rest(id).basis
	var parent := bones.get_bone_parent(id)
	var basis_parent := bones.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := basis_parent.inverse() * Basis.from_euler(angle) * bind
	bones.set_bone_pose_rotation(id,local.orthonormalized().get_rotation_quaternion())


func pose(delta: float, stride: float, vanish: float) -> void:
	age += delta
	pace = move_toward(pace,clampf(stride/maxf(.001,delta*2.4),0,1),delta*7.)
	step += stride*TAU/1.56
	var sway := sin(step)*pace
	lean("Pelvis",Vector3(0,sway*.078,.014*sway))
	lean("Spine",Vector3(.025*pace,-sway*.058,0))
	lean("Chest",Vector3(.039*pace+.009*sin(age*2.5),-.064*sway,0))
	lean("Head",Vector3(-.021*pace,.018*sway,0))
	for tag in ["R","L"]:
		var k := 1. if tag == "L" else -1.
		var angle := sway*k*.41
		var flex := maxf(0.,k*cos(step))*pace*.52
		lean("Thigh"+tag,Vector3(-angle-flex*.45,0,0))
		lean("Shin"+tag,Vector3(-angle+flex*.6,0,0))
		lean("Foot"+tag,Vector3(flex*.48,0,0))
		lean("Upper"+tag,Vector3(angle*.71,0,-.041*k))
		lean("Fore"+tag,Vector3(angle*.54-.27,0,-.08*k))
		lean("Palm"+tag,Vector3(angle*.54-.27,0,-.08*k))
	for mesh in layers:
		mesh.visible = vanish < .999
		mesh.transparency = vanish
