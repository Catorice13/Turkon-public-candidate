extends Node3D
## The film's bank, clipped to the lot and extended at the side to the dungeon door.
const Stop = preload("../dungeon_floor/reception.gd")
const Stage = preload("scenery.gd")
const Landing = preload("landing.gd")
const Well = preload("well.gd")
const Guide = preload("attendant.gd")
const Shape = Stage.Shape
const Forge = Stage.Pier.Forge
const Coat = Stage.Pier.Coat
var site:Stop
var guide := Guide.new()
var well:Well
var mall_side := false


func build(stop:Stop,market:Node3D,mall:Node3D,lift:bool,is_mall:bool,inks:Array[Texture2D]) -> void:
	site=stop
	transform=site.frame
	mall_side=is_mall
	name=("ElevatorLobby" if is_mall else "WellYard") if lift else ("FerryLounge" if is_mall else "FogPier")
	var half:=Stop.HALF
	var d:=site.half_door
	var m:=site.mouth
	var back:=Stop.CAR+.49 if lift and is_mall else Stop.BACK
	var end:=Stop.FRONT if lift else Stop.BERTH
	var pads:Array[Rect2]=[Rect2(half*m,-d,m*Stop.THROAT,2.*d).abs()]
	var trim:=Forge.new()
	var stone:=Shape.new()
	if lift:
		pads.append(Rect2(-half,Stop.BACK,2.*half,end-Stop.BACK))
		_lift(market,mall,trim,stone)
		_rail(market,trim,Stage.pos(0,0,end),2.*half)
	else:
		_bank(market,mall,trim,stone)
		# Seven stones across, six rows deep, exactly as in Stage.dock.
		for side:float in [-1.,1.]:
			var extent:=d if side==m else end
			pads.append(Rect2(side*4.153,back,side*(half-4.153),extent-back).abs())
			_rail(market,trim,Stage.pos(side*4.677,0,extent),1.05)
	if not (lift and is_mall):
		_rail(market,trim,Stage.pos(0,0,back),2.*half)
	_rail(market,trim,Stage.pos(-m*half,0,(back+end)*.5,PI*.5),end-back)
	_rail(market,trim,Stage.pos(m*half,0,(back-d)*.5,PI*.5),-d-back)
	if end>d:
		_rail(market,trim,Stage.pos(m*half,0,(end+d)*.5,PI*.5),end-d)
	for side:float in [-1.,1.]:
		_rail(market,trim,Stage.pos(m*(half+Stop.THROAT*.5),0,d*side),Stop.THROAT)
	var tiles:=Forge.new()
	var pavers:=Shape.new()
	for rect in pads:
		var mid:=rect.get_center()
		if is_mall:
			mall._plate(tiles,mall._corners(rect),Color("f0f3f6"),0.,true)
			trim.box(Stage.pos(mid.x,-.51,mid.y),Vector3(rect.size.x,.487,rect.size.y),Coat.stone,.021)
		else:
			var cells:=Vector2(ceilf(rect.size.x/1.28),ceilf(rect.size.y/.82))
			var cell:=rect.size/cells
			for i in int(cells.x):
				for j in int(cells.y):
					var p:=rect.position+cell*Vector2(i+.5,j+.5)
					pavers.block(Stage.pos(p.x,-.78,p.y),Vector3(cell.x-.005,.78,cell.y-.005),.012,
						Well.ROCK.lightened(.092+.06*cos(j*1.76+i*4.2)))
	if is_mall:
		mall._put(self,"Concourse",tiles,mall._tile,false)
		mall._put(self,"Terminal",trim,mall._solid,true)
		mall._mirror(self,AABB(Vector3(-5.32,-1,-4.78),Vector3(10.64,6.9,8.81)))
	else:
		var paving:ShaderMaterial=market._solid
		if lift:
			paving=ShaderMaterial.new()
			paving.shader=preload("yard.gdshader")
			paving.set_shader_parameter("cloud",Stage.Weather.cloud())
			paving.set_shader_parameter("opening",Stop.WELL)
		market._put(self,pavers,paving,false,true)
		market._put(self,stone,market._solid,true,false)
	add_child(guide)
	guide.position=site.attendant
	guide.dress(is_mall,inks)
	present(0.)


func present(age:float) -> void:
	guide.act(age,-1.,-1.,0.)
	guide.rotation.y+=Stage.PartyFrame.YAW-site.frame.basis.get_euler().y
	if well:
		well.move(-1.,age)


func _rail(market:Node3D,f:Forge,p:Transform3D,width:float) -> void:
	if width<.15:
		return
	var n:=ceili(width/1.68)
	if mall_side:
		f.box(p*Stage.pos(0,-.38,0),Vector3(width,.49,.163),Coat.white,.022)
		f.box(p*Stage.pos(0,-.256,0),Vector3(width,.044,.17),Coat.warm)
		f.box(p*Stage.pos(0,.5,0),Vector3(width,.065,.093),Coat.steel,.023)
		f.box(p*Stage.pos(0,.466,0),Vector3(width,.032,.062),Coat.cool)
		for i in n:
			f.box(p*Stage.pos(width*((i+.5)/n-.5),.1,0),Vector3(.053,.411,.072),Coat.dark_steel,.009)
	else:
		for i in n:
			var start:=width*(float(i)/n-.5)
			market._good(self,&"post_low",p*Stage.pos(start,0,0))
			market._good(self,&"rail_low",(p*Stage.pos(start+.5*width/n,0,0)).scaled_local(Vector3(width/n-.12,1,1)))


func _lift(market:Node3D,mall:Node3D,f:Forge,s:Shape) -> void:
	if mall_side:
		var car:=Landing.new()
		add_child(car)
		car.position.z=Stop.CAR
		car.build(mall,false)
		car.move(0.,0.,true)
		for part:MeshInstance3D in car.find_children("*","MeshInstance3D",false,false):
			part.layers|=mall.PLACE_LAYER
		f.box(Stage.pos(0,5.402,Stop.CAR-.85),Vector3(7.76,.118,2.564),Coat.trim,.043)
		f.box(Stage.pos(0,5.516,Stop.CAR-.87),Vector3(7.29,.037,2.15),Coat.white,.018)
		for i in 11:
			f.box(Stage.pos(-2.+i*.4,5.551,Stop.CAR-.92),Vector3(.21,.021,1.21),Coat.dark_steel,.01)
		return
	well=Well.new()
	add_child(well)
	well.position=Vector3(Stop.WELL.x,0,Stop.WELL.y)
	well.build(market,false)
	# Keep the film's pots and striped awnings behind the well. The outer
	# shelf stops at the reserved setback rather than extending into a lane.
	var stalls:=Node3D.new()
	add_child(stalls)
	stalls.position=Vector3(-1.13,-Stage.LAND,Stop.LOBBY.z+3.07)
	Stage.stands(market,stalls,Stage.pos(-2.52,Stage.LAND,-7.89,-.22),Stage.pos(4.32,Stage.LAND,-7.98,.21),0.)
	s.block(Stage.pos(0,-.76,-5.07),Vector3(10.92,.76,1.83),.038,Well.ROCK)
	var tree:=Stage.pos(-1.37,.024,-5.68,2.43)
	s.dressed(tree*Stage.pos(0,-.98,0),Vector3(1.42,1.,.72),.144,Well.WET)
	market._willow(s,tree.scaled_local(Vector3.ONE*.78),17)
	market._reeds(s,tree*Stage.pos(.54,-.36,.04),17)
	market._reeds(s,Stage.pos(3.35,-.38,Stop.BACK-.16),18)


func _bank(market:Node3D,mall:Node3D,f:Forge,s:Shape) -> void:
	var bank:=Node3D.new()
	add_child(bank)
	bank.position=Vector3(0,-Stage.LAND,Stop.SHORE.z+3.07)
	Stage.dock(market,bank,0.,not mall_side,[])
	if not mall_side:
		Stage.stands(market,bank,Stage.pos(-2.98,Stage.LAND,-6.26,-.23),Stage.pos(2.37,Stage.LAND,-6.54,.16),0.)
		market._willow(s,Stage.pos(-4.57,.24,-3.93,2.72),0)
		market._reeds(s,Stage.pos(4.66,Stage.TIDE,1.21),17)
		return
	var furniture:=Forge.new()
	var waiting:=Node3D.new()
	bank.add_child(waiting)
	waiting.position.x=-16.
	Stage.waiting_area(furniture,waiting)
	furniture.box(Stage.pos(16.0,Stage.LAND,-7.245),Vector3(8.5,.404,1.36),Coat.white,.031)
	furniture.box(Stage.pos(16.0,.224,-6.547),Vector3(8.5,.047,.046),Coat.warm,.012)
	for i in 3:
		furniture.box(Stage.pos(16.,Stage.LAND+.104*i,-6.01-.254*i),Vector3(2.47,.104,.254),Coat.stone,.016)
	mall._put(waiting,"WaitingArea",furniture,mall._solid,true)
	var pool:=PlaneMesh.new()
	pool.size=Vector2(10.41,3.05)
	var water:=ShaderMaterial.new()
	water.shader=preload("basin.gdshader")
	water.set_shader_parameter("cloud",Stage.Weather.cloud())
	mall._hang(self,pool,water,Stage.pos(0,Stage.TIDE-Stage.LAND,2.36),false).layers=Stage.Mirror.REAL
	var enamel:=Coat.paint(Color("244452"),.27)
	f.box(Stage.pos(0,-1.04,3.97),Vector3(10.63,.94,.27),enamel,.038)
	f.box(Stage.pos(0,-.11,3.97),Vector3(10.63,.053,.29),Coat.steel,.015)
	f.box(Stage.pos(0,-.256,3.82),Vector3(10.4,.029,.024),Coat.warm)
	for side:float in [-1.,1.]:
		f.box(Stage.pos(5.24*side,-.94,2.39),Vector3(.18,.89,3.06),enamel,.021)
		f.box(Stage.pos(5.23*side,-.063,2.39),Vector3(.204,.064,3.053),Coat.steel,.016)
