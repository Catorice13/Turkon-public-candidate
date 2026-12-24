extends Node3D
const ASSET = preload("res://jiao/Jiao.glb")
var rig: Node3D
var skeleton: Skeleton3D
var samples: Array = []
var rests := {}
var phase := 0.0
var blend := 0.0
var pitch := 0.0
var lift := 0.0
var squash := 1.0
var side_fold := 0.0
var roll := 0.0
var motion: Dictionary
var minimum_y := 0.0
func _ready() -> void:
	rig=ASSET.instantiate()
	add_child(rig)
	skeleton=rig.find_child("*",true,false) as Skeleton3D
	for node in rig.find_children("*","Skeleton3D",true,false):skeleton=node
	samples=JSON.parse_string(FileAccess.get_file_as_string("res://jiao/skin_samples.json"))
	motion=JSON.parse_string(FileAccess.get_file_as_string("res://jiao/motion.json"))
	for i in skeleton.get_bone_count():rests[skeleton.get_bone_name(i)]=skeleton.get_bone_global_rest(i)
	for mesh in rig.find_children("*","MeshInstance3D",true,false):
		var name_mat: String=mesh.mesh.surface_get_material(0).resource_name
		var paint:=ShaderMaterial.new()
		paint.shader=preload("res://jiao/film.gdshader") if name_mat.contains("DoughFilm") else preload("res://jiao/wash.gdshader")
		paint.set_shader_parameter("finish",3. if name_mat.contains("Eye") or name_mat.contains("Ink") else 0.)
		mesh.material_override=paint
func attack_values(t: float) -> Array:
	var keys: Array=motion.attack
	for i in range(1,keys.size()):
		if t<=keys[i][0]:
			var a: Array=keys[i-1]
			var b: Array=keys[i]
			var u:=smoothstep(float(a[0]),float(b[0]),t)
			return [lerpf(a[1],b[1],u),lerpf(a[2],b[2],u),lerpf(a[3],b[3],u),lerpf(a[4],b[4],u)]
	return keys.back().slice(1)
func bone_pose(key: String, rotation: Vector3, displacement: Vector3, scale_value: Vector3=Vector3.ONE) -> void:
	var id:=skeleton.find_bone(key)
	var rest:=skeleton.get_bone_rest(id)
	skeleton.set_bone_pose_rotation(id,(Basis.from_euler(rotation)*rest.basis.orthonormalized()).get_rotation_quaternion())
	skeleton.set_bone_pose_position(id,rest.origin+displacement)
	skeleton.set_bone_pose_scale(id,scale_value*rest.basis.get_scale())

func animate(dt: float, moved: float, attacking: bool, attack_age: float, dead: float=0., windup: float=0.,
	brace: float=0., stream_axis: Vector3=Vector3.ZERO) -> void:
	phase+=moved/float(motion.walk_stride_metres)*TAU
	blend=move_toward(blend,clampf(moved/(dt*.24),0.,1.) if not attacking else 0.,dt*7.)
	var goal_pitch:=0.0
	var goal_lift:=0.0
	var goal_squash:=1.+.009*sin(Time.get_ticks_msec()*.002)
	var goal_side:=0.0
	if attacking:
		# Retain the authored fall and spring, compress the prone hold to match gameplay.
		var fall := minf(.24, windup * .55)
		var release := float(motion.release_seconds)
		var pose_time := release + attack_age - windup
		if attack_age < fall:
			pose_time = remap(attack_age, 0., fall, 0., .30)
		elif attack_age < windup:
			pose_time = remap(attack_age, fall, windup, .30, release)
		var values:=attack_values(pose_time)
		goal_pitch=values[0];goal_lift=values[1];goal_squash=values[2];goal_side=values[3]
	var gain:=1.-exp(-dt/(.032 if attacking else .072))
	pitch=lerpf(pitch,goal_pitch,gain)
	lift=lerpf(lift,goal_lift,gain)
	squash=lerpf(squash,goal_squash,gain)
	side_fold=lerpf(side_fold,goal_side,gain)
	roll=lerpf(roll,sin(phase)*.10*blend,1.-exp(-dt/.06))
	var pressure_scale := squash*(1.-.115*brace)
	var local_force := global_basis.inverse()*stream_axis
	var stretch:=1./sqrt(maxf(.2,pressure_scale))
	var death_scale:=maxf(.04,1.-dead)
	bone_pose("Body",Vector3(.08*local_force.z*brace,0,roll-.08*local_force.x*brace),
		Vector3.UP*(.008*(1.-cos(phase*2.))*.5*blend),Vector3(stretch,pressure_scale,stretch))
	for tag in ["L","R"]:
		var sign_value: float=-1. if tag=="L" else 1.
		var cycle:=phase+(PI if tag=="R" else 0.)
		var kick := brace*(.4+.6*maxf(0.,sin(cycle*1.6)))
		bone_pose("Pleat"+tag,Vector3(-local_force.z*.17*kick,0,sign_value*((.52*maxf(0.,sin(cycle))-.13*maxf(0.,-sin(cycle)))*blend+side_fold+.22*kick)),Vector3(sign_value*.018*maxf(0.,sin(cycle))*blend,(.085*maxf(0.,sin(cycle))-.018*maxf(0.,-sin(cycle)))*blend,-.065*cos(cycle)*blend))
	rig.rotation=Vector3(pitch,0,roll*.25)
	rig.scale=Vector3(1.+dead*.13,death_scale,1.+dead*.13)
	# Use skin probes only for visual floor clearance. They never decide movement or hits.
	var deform:={}
	for key in rests:deform[key]=skeleton.get_bone_global_pose(skeleton.find_bone(key))*(rests[key] as Transform3D).affine_inverse()
	minimum_y=INF
	for sample in samples:
		var v: Array=sample.p
		var point:=Vector3(v[0],v[1],v[2])
		var final:=Vector3.ZERO
		for key in sample.weights:final+=(deform[key] as Transform3D)*point*float(sample.weights[key])
		minimum_y=minf(minimum_y,(rig.basis*final).y)
	rig.position.y=-minimum_y+.008+lift
