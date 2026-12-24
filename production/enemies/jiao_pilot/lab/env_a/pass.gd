extends "res://env_a/scroll.gd"
## The painted route runs from a foreground ledge to the shelter above the cloud.

var terrace: MeshInstance3D
var low_cloud: MeshInstance3D
var high_cloud: MeshInstance3D

func _ready() -> void:
	sea = card("RicePaperSky",preload("res://env_a/pass_sky.png"),Vector2(27,12),Vector3(-.8,-11.2,-15),-38,false)
	far_range = card("DistantBrokenPeaks",preload("res://env_a/pass_range_0.png"),Vector2(32,8.2),Vector3(-.4,-6.4,-12),-38)
	middle_range = card("ShouldersInTheMist",preload("res://env_a/pass_range_1.png"),Vector2(24,7.3),Vector3(.5,-4.9,-9.5),-38)
	high_cloud = card("ThreadAcrossDistantPeaks",preload("res://env_a/pass_cloud_bank.png"),Vector2(23,1.8),Vector3(1,-4.78,-11.9),-38)
	far_mist = card("ValleyCloudSea",preload("res://env_a/pass_cloud_bank.png"),Vector2(20,2.5),Vector3(-1,-2.76,-8),-38)
	terrace = card("ShelterAboveTheFerry",preload("res://env_a/pass_terrace.png"),Vector2(6.45,3.62),Vector3(-2.67,-2.45,-8.3),-38,true,true)
	low_cloud = card("LowerMistBetweenTerraces",preload("res://env_a/pass_cloud_bank.png"),Vector2(13.5,2.0),Vector3(-2.3,-2.37,-6.65),-38)
	card("OldPavedPass",preload("res://env_a/pass_stone.png"),Vector2(16.5,11.5),Vector3.ZERO,-90,true,true)
	make_ink_wall()
	card("FerryPine",preload("res://env_a/pass_pine.png"),Vector2(3.66,3.26),Vector3(-5.43,1.43,-1.79),-3,true,true)
	card("EasternHearth",OUTCROP,Vector2(2.22,1.29),Vector3(4.80,.58,-2.17),-4,true,true)
	card("OldFerryLamp",preload("res://env_a/pass_lamp.png"),Vector2(1.08,1.45),Vector3(4.89,.69,1.60),-3,true,true)
	card("LampAtOldLanding",preload("res://env_a/pass_lamp.png"),Vector2(.78,1.05),Vector3(-3.55,.43,-3.15),-3,true,true)
	card("WaterOffEasternLip",preload("res://env_a/pass_falls.png"),Vector2(1.7,2.43),Vector3(5.16,-1.17,3.44),0)
	card("ForegroundMist",preload("res://env_a/pass_mist.png"),Vector2(14.5,2.7),Vector3(.75,-1.78,4.55),-38)

func make_ink_wall() -> void:
	var perimeter: Array = JSON.parse_string(FileAccess.get_file_as_string("res://env_a/pass_rim.json"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in perimeter.size():
		var j := (i+1)%perimeter.size()
		for uv: Vector2i in [Vector2i(i,0),Vector2i(i,1),Vector2i(j,0),Vector2i(j,0),Vector2i(i,1),Vector2i(j,1)]:
			var edge: Array = perimeter[uv.x]
			var a := TAU*uv.x/perimeter.size()
			var depth := 2.85+.64*cos(3*a-.7)+.54*sin(9*a+.4)+.23*cos(21*a)
			var foot := 1.0-.040*uv.y
			var s := float(uv.x)/perimeter.size()
			if uv.x==0 and i>0:
				s=1.0
			st.set_normal(Vector3(cos(a),0,sin(a)))
			st.set_uv(Vector2(s,float(uv.y)))
			st.add_vertex(Vector3(edge[0]*foot,.003-depth*uv.y,edge[1]*foot))
	var cliff := MeshInstance3D.new()
	cliff.name = "PaperCliffSkirts"
	cliff.mesh = st.commit()
	cliff.material_override = ink(WALL,true,true)
	cliff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cliff)

func set_view(target: Vector3,_yaw: float) -> void:
	if not is_instance_valid(terrace):
		return
	sea.position = Vector3(-.8,-11.2,-15)+target*.90
	far_range.position = Vector3(-.4,-6.4,-12)+target*.75
	middle_range.position = Vector3(.5,-4.9,-9.5)+target*.55
	high_cloud.position = Vector3(1,-4.78,-11.9)+target*.67
	far_mist.position = Vector3(-1,-2.76,-8)+target*.46
	terrace.position = Vector3(-2.67,-2.45,-8.3)+target*.27
	low_cloud.position = Vector3(-2.3,-2.37,-6.65)+target*.15
