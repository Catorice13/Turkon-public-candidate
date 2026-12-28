extends Node3D
const W = preload("encounter.gd")
const Reflection = preload("reflection.gd")
const Treasure = preload("treasure.gd")
const Quay = Reflection.Quay
const P = Quay.Props
const S = P.Shape
const Models = Quay.Models
const Weather = Quay.Weather
const CROWN = preload("crown.gdshader")
const WASH = preload("../../morning_room/view/landfall.gdshader")
var quay := Quay.new()
var obstacles: MeshInstance3D
var key: MeshInstance3D
var chest: MeshInstance3D
var crown: MeshInstance3D
var wash: MeshInstance3D
var drops := MultiMesh.new()
var spray := MultiMeshInstance3D.new()
var pivot := Node3D.new()
var lid: MeshInstance3D
var treasure := Treasure.new()
var _chests: Array[MeshInstance3D] = []
var _lids: Array[MeshInstance3D] = []
var _gifts: Array[Treasure] = []
var _marks: Array[MeshInstance3D] = []
var _dyed := false


func build(w: W, weather: Weather) -> void:
	add_child(quay)
	quay.build(W.Scale.Layout.new(0),weather)
	quay.scale = Vector3(w.extent.x/W.Scale.Layout.HALF.x,1,w.extent.y/W.Scale.Layout.HALF.y)
	var footprint := Image.create(128,128,false,Image.FORMAT_L8)
	for z in 128:
		for x in 128:
			var q := W.flat(Vector3(x-64,0,z-64)/4).abs()
			if q.x < w.extent.x+0.45 and q.y < w.extent.y+0.34:
				footprint.set_pixel(x,z,Color.WHITE)
	weather.set_ground([footprint,Rect2(-16,-16,32,32)])
	add_child(pivot)
	pivot.rotation.y = W.PartyFrame.YAW
	var s := S.new()
	for y in w.map.size():
		for x in w.map[y].length():
			if w.map[y][x] == "X":
				var p := w.tile(Vector2i(x,y))
				var at := P._at(p.x,0,p.y)
				s.dressed(at,Vector3(1.19,0.23,1.21),0.073,P.TAR)
				s.dressed(at.translated_local(Vector3.UP*0.21),Vector3(1.17,0.13,1.18),0.042,P.HEMP)
				P.new()._steamer(s,at.translated_local(Vector3.UP*0.339),0.49,2,(x+y)%3 != 0)
	obstacles = Models.part(s.mesh(),quay.solid)
	pivot.add_child(obstacles)
	key = Models.part(_socket(),quay.solid)
	if w.teams.size() > 1:
		var ratio := w.socket_radius()/W.SOCKET_RADIUS
		key.scale = Vector3(ratio,0.36,ratio)
	pivot.add_child(key)
	for i in w.teams.size():
		var box := Models.part(Reflection.chest_body(),quay.solid)
		var cover := Models.part(Reflection.chest_lid(),quay.solid,Vector3(0,0.554,-0.42))
		var gift := treasure if i == 0 else Treasure.new()
		box.add_child(cover)
		pivot.add_child(box)
		box.add_child(gift)
		gift.build(quay.solid)
		_chests.append(box)
		_lids.append(cover)
		_gifts.append(gift)
	chest = _chests[0]
	lid = _lids[0]
	if w.teams.size() > 1:
		for f in w.fighters:
			var mark := W.Twin.SeatMark.make(f.slot)
			add_child(mark)
			_marks.append(mark)
	_splash(weather)


func _socket() -> Mesh:
	var s := S.new()
	var base := P._at(0,0,0)
	s.lathe(base,PackedVector2Array([Vector2(0.622,0),Vector2(0.62,0.123),Vector2(0.572,0.175),
		Vector2(0.50,0.177),Vector2(0.487,0.129),Vector2(0,0.13)]),P.TAR,48)
	s.ring(Vector3.UP*0.18,0.51,0.561,48,P.GOLD)
	s.tube(P._at(0,0.129,0),0.482,0.466,0.033,P.ROSE,48)
	for i in 10:
		var angle := TAU*i/10.0
		var arc := func(u: float,v: float) -> Vector3:
			return Vector3(0.095+v*0.32,0.164+0.022*sin(PI*v),(0.5-u)*0.139*sin(PI*v)).rotated(Vector3.UP,angle+v*0.42)
		s.sheet(arc,func(_u,_v): return P.MILK,2,8,false)
	s.ball(Vector3.UP*0.167,0.105,P.GOLD,18)
	return s.mesh()


func _splash(weather: Weather) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = CROWN
	weather.add_wet(mat)
	var plane := PlaneMesh.new()
	plane.subdivide_width = 127
	plane.subdivide_depth = 14
	crown = Models.part(plane,mat)
	crown.extra_cull_margin = 4.0
	var runoff := ShaderMaterial.new()
	runoff.shader = WASH
	runoff.set_shader_parameter("direction",1.0)
	weather.add_wet(runoff)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(12,12)
	sheet.subdivide_width = 78
	sheet.subdivide_depth = 78
	wash = Models.part(sheet,runoff,Vector3.UP*0.036)
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.instance_count = 38
	drops.mesh = Models.ball(1.0)
	spray.multimesh = drops
	spray.material_override = Models.paint(Color("9ce3dc"),0.12,0.19)
	for part: GeometryInstance3D in [crown,wash,spray]:
		part.layers = Weather.Mirror.REAL
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(part)
		part.hide()


func present(w: W, split: float) -> void:
	quay.present(w.ticks*W.DT)
	obstacles.visible = split > 0.01
	obstacles.scale.y = maxf(0.001,smoothstep(0.22,1,split))
	var sink := smoothstep(0,19,w.age) if w.phase == W.OPEN else float(w.phase != W.WAIT)
	key.position = Vector3(w.socket().x,-0.29*sink,0)
	for i in _marks.size():
		var at := w.fighters[i].global_position
		var height := 0.042
		if sink < 1.0 and W.flat(at).distance_to(w.socket()) < w.socket_radius()+0.6:
			height = maxf(height,key.position.y+0.08)
		_marks[i].position = at+Vector3.UP*height
	var breach := w.phase == W.RISE
	var seconds := w.age*W.DT
	quay.stone.set_shader_parameter("basin",Vector4(0,0,2.27+0.58*split,0.11+0.76*split))
	for box in _chests:
		box.visible = w.phase >= W.RISE
	crown.visible = breach and seconds < 0.92
	spray.visible = breach
	wash.visible = breach and w.age > 11
	if not chest.visible:
		return
	if not _dyed and _chests.size() > 1:
		for i in _chests.size():
			Reflection.lacquer(_chests[i],_lids[i],[w.winners[i]])
		_dyed = true
	if breach:
		_water(seconds)
	var t := clampf((w.age-5.0)/(W.FLIGHT-5.0),0,1) if breach else 1.0
	var height := 0.013+2.65*4.0*t*(1.0-t)-0.844*(1.0-smoothstep(0,0.23,t))
	for i in _chests.size():
		var box := _chests[i]
		var land: Vector2 = w.lands[i]
		var offset := 0.0 if _chests.size() == 1 else signf(land.x)*0.68
		var bounce := 0.0
		if w.phase == W.READY and w.taken_at[i] < 0:
			bounce = 0.21*absf(sin(0.215*w.age))*exp(-0.12*w.age)
		box.position = Vector3(lerpf(offset,land.x,t),height+bounce,land.y*t)
		box.rotation = Vector3(-0.23*sin(TAU*t),-0.18+0.61*sin(PI*t),0.26*sin(TAU*t))
		if w.taken_at[i] >= 0:
			_gifts[i].open(w.ticks-w.taken_at[i],box,_lids[i],w.fighters[w.winners[i]].global_position)


func _water(t: float) -> void:
	crown.material_override.set_shader_parameter("age",minf(t/0.92,1.0))
	wash.material_override.set_shader_parameter("age",clampf((t-0.18)/0.94,0,1))
	for i in drops.instance_count:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.39996)
		var s := maxf(0,t-0.081-0.017*(i%11))
		var h := s*(5.3+2.46*cos(i*3.37)-8.72*s)
		var at := dir*(0.32+s*(2.46+0.58*sin(i*4.1)))+Vector3.UP*h
		var r := (0.042+0.016*cos(5*i))*smoothstep(0,0.16,h)
		var axis := Basis(dir.cross(Vector3.UP),-0.53).scaled(Vector3(1,1.81,1)*maxf(0.001,r))
		drops.set_instance_transform(i,Transform3D(axis,at))
