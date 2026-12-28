extends Node3D
const Room = preload("encounter.gd")
const Layout = Room.Layout
const Weather = preload("../../morning_room/view/weather.gd")
const Goods = preload("../../morning_room/view/goods.gd")
const Shape = Goods.Shape
const Models = preload("../../whitebox_room/view/models.gd")
const Props = preload("props.gd")
const STONE = preload("../../morning_room/view/stone.gdshader")
const SOLID = preload("../../morning_room/view/solid.gdshader")
const MASONRY := Color("859592",Shape.STONE)
const CAP := Color("b2bbae",Shape.STONE)
const BEAM := Color("644338",Shape.WOOD)
var solid := ShaderMaterial.new()
var stone := ShaderMaterial.new()
var _boats: Array[Node3D] = []
var _props := Props.new()


func build(layout: Layout, weather: Weather) -> void:
	rotation.y = Room.PartyFrame.YAW
	solid.shader = SOLID
	solid.set_shader_parameter("cloud",Weather.cloud())
	stone.shader = STONE
	stone.set_shader_parameter("stone",Color("859490"))
	stone.set_shader_parameter("soak",0.47)
	stone.set_shader_parameter("basin",Vector4(0,0.4,3.05,0.08))
	weather.add_wet(stone)
	var ferry := layout.index == Layout.FERRY
	var surface := Shape.new()
	var side := Shape.new()
	var h := Layout.HALF
	if ferry:
		_bank(surface,side,-h,Vector2(-2.68,h.y))
		_bank(surface,side,Vector2(2.68,-h.y),h)
		_bank(surface,side,Vector2(-2.68,-h.y),Vector2(2.68,-2.17))
		for sign_x: float in [-1,1]:
			var skiff := Models.part(_props.skiff(),solid,Vector3(sign_x*1.82,0,0.79))
			add_child(skiff)
			_boats.append(skiff)
		for z: float in [-0.74,1.82]:
			_props.bridge(side,z)
	else:
		_bank(surface,side,-h,h)
		if layout.index == Layout.CROSS:
			_props.tray(side)
	_rim(side,ferry)
	var floor_node := Models.part(surface.mesh(),stone)
	floor_node.layers = Weather.Mirror.REAL
	add_child(floor_node)
	var facing := Models.part(side.mesh(),solid)
	facing.layers = Weather.Mirror.REAL
	add_child(facing)
	var mask := Image.create(128,128,false,Image.FORMAT_L8)
	for z in 128:
		for x in 128:
			var p := Room.flat(Vector3(x-64,0,z-64)/4)
			if absf(p.x) < h.x+0.35 and absf(p.y) < h.y+0.35:
				# Keep the two decks above the fog even where there isn't masonry.
				mask.set_pixel(x,z,Color.WHITE)
	weather.set_ground([mask,Rect2(-16,-16,32,32)])
	_harbour(layout.index)
	if not ferry:
		for i in layout.blocks.size():
			var form := layout.blocks[i]
			var block := Models.part(_props.make(layout.index,i),solid,Vector3(form.origin.x,0,form.origin.y))
			block.rotation.y = -form.get_rotation()
			add_child(block)


func _bank(surface: Shape, side: Shape, a: Vector2, b: Vector2) -> void:
	surface.slab(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),0,Color.WHITE)
	side.block(Goods._at((a.x+b.x)*0.5,-1.22,(a.y+b.y)*0.5),Vector3(b.x-a.x,1.21,b.y-a.y),0.025,MASONRY)


func _rim(s: Shape, ferry: bool) -> void:
	var h := Layout.HALF
	for d: float in [-1,1]:
		for i in 9:
			var z := (i-4)*(2*h.y/9.0)
			s.dressed(Goods._at(d*(h.x+0.04),-0.18,z),Vector3(0.29,0.24,0.82),0.038,CAP)
		for i in 13:
			var x := (i-6)*(2*h.x/13.0)
			if not (ferry and d > 0 and absf(x)<2.68):
				s.dressed(Goods._at(x,-0.18,d*(h.y+0.04)),Vector3(0.82,0.235,0.31),0.036,CAP)
		for z: float in [-3.69,-0.84,2.44,3.7]:
			var hewn := Goods._at(d*5.48,-0.55,z)
			s.dressed(hewn,Vector3(0.48,0.63,0.48),0.04,MASONRY)
			_prop(&"post_tall" if z < -2 else &"post_low",d*5.48,0.07,z)
		_prop(&"rail_low",d*5.48,0.06,-2.31,PI/2,2.71)
		for i in 3:
			_prop(&"post_tall",d*(0.92+1.52*i),0.04,-3.79)
			_prop(&"rail_tall",d*(1.68+1.52*i),0.04,-3.79,0,1.46)
		_prop(&"rail_low",d*4.69,0.04,3.78,0,1.46)
		_prop(&"post_low",d*3.94,0.05,3.77)
		for i in 2:
			var x := d*(4.43+0.29*i)
			s.stick(Vector3(x,-1.12,4.01),Vector3(x,0.22+0.07*i,4.01),0.105,BEAM,12)
			for j in 3:
				s.tube(Goods._at(x,0.03+0.047*j,4.01),0.123,0.126,0.04,Props.HEMP,12)
	# The low landing is outside the walkable lip.
	for i in 5:
		s.dressed(Goods._at(-2.52,-0.62-i*0.08,4.04+i*0.32),Vector3(2.17,0.52,0.31),0.022,MASONRY)


func _prop(key: StringName, x: float, y: float, z: float, turn := 0.0, wide := 1.0) -> MeshInstance3D:
	var p := Models.part(Goods.mesh(key),solid,Vector3(x,y,z))
	p.rotation.y = turn
	p.scale.x = wide
	add_child(p)
	return p


func _harbour(index: int) -> void:
	var shops := [&"boat_fruit",&"boat_tea",&"boat_buns"]
	var port := _prop(shops[index%3],-5.63,-0.41,-5.78,0.56)
	var starboard := _prop(shops[(index+1)%3],6.27,-0.41,-4.95,-0.72)
	_boats.append(port)
	_boats.append(starboard)
	_prop(&"lamp",-5.48,0.88,-3.69,0.47).scale.y = 0.74
	_prop(&"lamp",5.48,0.88,-3.69,2.94).scale.y = 0.8
	_prop(&"boat_tea",2.8,-0.47,-13.6,0.13)
	var reeds := Shape.new()
	# Tea leaves at the downstream edge, away from the walking surface.
	for i in 16:
		var tip := Vector3(-4.44+0.36*i,-0.522,4.5+0.62*sin(i*8.76))
		if absf(tip.x+2.52) < 1.24:
			continue
		var leaf := func(u: float,v: float) -> Vector3:
			var blade := Vector3(v*0.26,0.042*pow(2*u-1,2)+0.06*v*v,(u-0.5)*0.134*sin(PI*v))
			return tip+blade.rotated(Vector3.UP,i*2.39)
		reeds.sheet(leaf,func(_u,_v): return Color("9c9b4d" if i%3 else "b56d37",Shape.CLOTH),2,5)
	for d: float in [-1,1]:
		var from := Vector3(d*5.75,-0.08,3.62)
		var to := Vector3(d*6.22,-0.19,1.22)
		for i in 9:
			var p := from.lerp(to,i/9.0)-Vector3.UP*sin(PI*i/9)*0.30
			var q := from.lerp(to,(i+1)/9.0)-Vector3.UP*sin(PI*(i+1)/9)*0.30
			reeds.stick(p,q,0.023,Props.HEMP)
		reeds.stick(to-Vector3.UP,to+Vector3.UP*0.57,0.098,BEAM)
		for i in 17:
			var a := i*2.4
			var root := Vector3(d*(5.84+0.53*sin(a)),-0.59,2.85+0.94*cos(a))
			var tip := Vector3(0.42*sin(a),0.69+0.32*sin(i*17.4),0.31*cos(a))
			var leaf := func(u: float,v: float) -> Vector3:
				return root+tip*v+Vector3.UP*(0.21*sin(PI*v))+Vector3.RIGHT*(u-0.5)*0.092*(1-v*v)
			reeds.sheet(leaf,func(_u,_v): return Color("809951" if i%2 else "bec274",Shape.CLOTH),1,5)
	add_child(Models.part(reeds.mesh(),solid))


func present(t: float) -> void:
	for i in _boats.size():
		var boat := _boats[i]
		var near := i < _boats.size()-2
		boat.position.y = (-0.015 if near else -0.41)+(0.012 if near else 0.045)*sin(t*1.41+i*2.68)
		boat.rotation.z = (0.01 if near else 0.026)*sin(t*1.73+i*1.17)
