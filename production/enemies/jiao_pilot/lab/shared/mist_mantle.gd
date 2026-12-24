extends MeshInstance3D
## The top rows follow the shoulder girdle. Older world-space samples drive the hem.
const ROWS := 12
const COLUMNS := 40
const MEMORY := 31
var history_center := PackedVector3Array()
var history_across := PackedVector3Array()
var history_wind := PackedVector3Array()
var cursor := 0
var elapsed := 0.0
var previous_center := Vector3.ZERO
var previous_across := Vector3.RIGHT
var wind := Vector3.ZERO
var hem_wind := Vector3.ZERO
var paint := ShaderMaterial.new()
var enabled := true
var has_pose := false

func _ready() -> void:
	var points := PackedVector3Array()
	var coords := PackedVector2Array()
	var corners := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in ROWS+1:
		for col in COLUMNS+1:
			var uv := Vector2(float(col)/COLUMNS,float(row)/ROWS)
			coords.append(uv)
			corners.append(Vector2.ZERO)
			points.append(Vector3(uv.x,-uv.y,0))
			if row>0 and col>0:
				var i := points.size()-1
				var prev := i-COLUMNS-1
				indices.append_array(PackedInt32Array([prev-1,prev,i,prev-1,i,i-1]))
	# Recycle a sparse fringe of soft ink fragments alongside the fluid surface.
	for mote in 42:
		var u:=fposmod(.19+mote*.618034,1.)
		var v:=float(7+(mote*7)%6)/ROWS
		var start:=points.size()
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			points.append(Vector3(u,-v,0))
			coords.append(Vector2(u,v))
			corners.append(Vector2(2,0)+corner)
		indices.append_array(PackedInt32Array([start,start+1,start+2,start+1,start+3,start+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_TEX_UV2]=corners
	arrays[Mesh.ARRAY_INDEX]=indices
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh=sheet
	custom_aabb=AABB(Vector3(-2,-1.8,-2),Vector3(4,2.7,4))
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paint.shader=preload('res://shared/ink/mist_mantle.gdshader')
	material_override=paint
	history_center.resize(MEMORY)
	history_across.resize(MEMORY)
	history_wind.resize(MEMORY)

func advance(actor, dt:float, clean_silhouette:bool) -> void:
	var left:Vector3=actor.to_global(actor.frame('UpperL').origin)
	var right:Vector3=actor.to_global(actor.frame('UpperR').origin)
	var center:Vector3=(left+right)*.5+Vector3.UP*.048
	var across:=right.direction_to(left)
	across.y=0
	across=across.normalized()
	if not has_pose or previous_center.distance_to(center)>1.0:
		history_center.fill(center)
		history_across.fill(across)
		history_wind.fill(Vector3.ZERO)
		previous_center=center
		previous_across=across
		wind=Vector3.ZERO
		has_pose=true
	var back:=Vector3.UP.cross(across)
	var velocity:=(center-previous_center)/maxf(dt,.001)
	var angular_speed:=previous_across.signed_angle_to(across,Vector3.UP)/maxf(dt,.001)
	var desired:=(-velocity*.25+across*clampf(angular_speed*.12,-.66,.66)).limit_length(1.1)
	desired+=back*minf(.18,absf(angular_speed)*.04)
	wind=wind.lerp(desired,1.-exp(-dt*6.8))
	cursor=(cursor+1)%MEMORY
	history_center[cursor]=center
	history_across[cursor]=across
	history_wind[cursor]=wind
	previous_center=center
	previous_across=across
	global_position=center
	elapsed+=dt
	visible=enabled and not clean_silhouette
	if not visible:return
	var centers:=PackedVector3Array()
	var axes:=PackedVector3Array()
	var winds:=PackedVector3Array()
	for row in ROWS+1:
		var t:=float(row)/ROWS
		var index:=posmod(cursor-roundi(30.*t*t),MEMORY)
		centers.append(((history_center[index]-center)*.42).limit_length(.42))
		# Keep the collar on the shoulders even through a rapid turn.
		axes.append(across.rotated(Vector3.UP,clampf(across.signed_angle_to(history_across[index],Vector3.UP),-1.1,1.1)*t))
		winds.append(history_wind[index])
	hem_wind=winds[ROWS]
	paint.set_shader_parameter('centers',centers)
	paint.set_shader_parameter('across',axes)
	paint.set_shader_parameter('wind',winds)
	paint.set_shader_parameter('clock_s',elapsed)
