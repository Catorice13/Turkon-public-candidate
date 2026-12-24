extends Node
## Presentation attached only to the prototype burger.

enum Edge { NONE, FAR, NEAR, WARNING }
const COLORS := [Color.TRANSPARENT, Color("#272c29a0"), Color("#fff7e3ba"), Color("#b33e32fa")]
const WIDTHS := [0., 1.25, 1.8, 2.5]
var edge := Edge.NONE
var paint := ShaderMaterial.new()
var shells:Array[MeshInstance3D]=[]
var model:Node3D
var reaction:=Node3D.new()
var move_age := -1

func setup(food:Node3D):
	model=food
	food.add_child(reaction)
	paint.shader=preload("res://shared/hint_outline.gdshader")
	paint.render_priority=-2
	for original in food.find_children("*","MeshInstance3D",true,false):
		for pick in original.get_children():
			if pick is StaticBody3D:pick.reparent(food)
		original.reparent(reaction)
		var shell:=MeshInstance3D.new()
		shell.mesh=original.mesh
		shell.material_override=paint
		shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		original.add_child(shell)
		paint.set_shader_parameter("pivot_local",original.get_aabb().get_center())
		shell.hide()
		shells.append(shell)

func set_edge(value:Edge):
	if value==edge:return
	edge=value
	paint.set_shader_parameter("pigment",COLORS[value])
	paint.set_shader_parameter("line_px",WIDTHS[value])
	for shell in shells:shell.visible=value!=Edge.NONE

func windup()->bool:
	return move_age>=0 and move_age<42

func stop_move():
	move_age=-1
	model.scale=Vector3.ONE
	model.position=Vector3.ZERO
	reaction.transform=Transform3D.IDENTITY

func press_body(incoming:Vector3, amount:float):
	var axis:Vector3=(model.global_basis.inverse()*incoming).normalized()
	if axis.length_squared()<.5:return
	var pressure:=clampf(amount,-.12,.32)
	# Shorten along the flight vector and bulge across it, anchored at the heel.
	var cross_scale:=1.+pressure*.46
	var axial_change:=1.-pressure-cross_scale
	var deformation:=Basis.IDENTITY.scaled(Vector3.ONE*cross_scale)
	deformation.x+=axis*(axis.x*axial_change)
	deformation.y+=axis*(axis.y*axial_change)
	deformation.z+=axis*(axis.z*axial_change)
	reaction.transform=Transform3D(deformation,axis*.30*pressure)

func advance_move(axis:Vector3):
	if move_age<0:return
	move_age+=1
	if move_age>=70:
		stop_move()
		return
	var press:=smoothstep(0.,36.,move_age)*(1.-smoothstep(41.,49.,move_age))
	var bump:=smoothstep(41.,49.,move_age)*(1.-smoothstep(49.,68.,move_age))
	model.scale=Vector3(1.+.07*press,1.-.15*press+.05*bump,1.+.07*press)
	model.position=axis*(-.085*press+.18*bump)
