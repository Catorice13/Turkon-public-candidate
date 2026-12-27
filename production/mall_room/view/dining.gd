extends RefCounted
## 三组桌椅都留在原 2.6 × 1.3 米占地内。点餐后有人把椅子扭向了店铺。

const Forge = preload("forge.gd")
const Coat = preload("coat.gd")
const Shops = preload("shops.gd")


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


static func promotion(f: Forge, part: int, cuts: Array) -> void:
	var blue := Coat.paint(Color("146365"))
	var gold := Coat.paint(Color("ffc753"))
	var rose := Coat.paint(Color("c46272"))
	if part==0:
		for side: float in [-1,1]:
			var frame := Transform3D(Basis(Vector3.RIGHT,-side*0.28),Vector3(0,0.008,side*0.26))
			for x: float in [-0.325,0.325]:
				f.box(frame*_at(x,0,0),Vector3(0.067,0.944,0.06),Coat.wood,0.015)
			f.box(frame*_at(0,0.18,0),Vector3(0.617,0.701,0.053),blue,0.014)
			f.box(frame*_at(0,0.215,0.03*side),Vector3(0.534,0.041,0.018),gold)
			if side>0:
				f.words("试吃",0.199,frame*_at(0,0.674,0.055),Coat.white,Coat.wood,0.012)
				f.box(frame*_at(-0.025,0.388,0.046),Vector3(0.33,0.044,0.016),gold)
				for dy: float in [-0.095,0.095]:
					f.bar(frame*Vector3(0.073,0.41+dy,0.047),frame*Vector3(0.19,0.41,0.047),Vector2(0.021,0.04),gold)
			else:
				cuts.append(f.count())
		f.bar(Vector3(-0.37,0.91,0),Vector3(0.37,0.91,0),Vector2(0.068,0.061),Coat.steel,0.014)
	else:
		for i in 2:
			var at := _at(-0.049*i,0.419*i,0,0.08-0.25*i)
			var w := 0.647-0.158*i
			var d := 0.533-0.10*i
			f.box(at, Vector3(w,0.34,d),rose if i else blue,0.027)
			for side: float in [-1,1]:
				f.box(at*_at(0,0,side*d*0.5),Vector3(0.078,0.34,0.009),gold)
			cuts.append(f.count())
			f.box(at*_at(0,0.34,0),Vector3(w+0.037,0.079,d+0.031),Coat.white,0.018)
			f.box(at*_at(0,0.418,0),Vector3(0.08,0.006,d+0.03),gold)
			if i==0:
				cuts.append(f.count())
			else:
				for side: float in [-1,1]:
					f.ball(at*_at(0.093*side,0.47,0),Vector3(0.105,0.05,0.061),gold,12)


static func group(f: Forge, at: Transform3D, style: int, seed_value: int, only_side := 0, cuts: Array = []) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, at.origin, "lunch"])
	var seat := Coat.new([Color("288d88"), Color("e69c46"), Color("658faa")][style], 0.43)
	if style == 0:
		f.box(at*_at(0,0,-0.36), Vector3(2.44,0.34,0.49), Coat.wood, 0.038)
		f.box(at*_at(0,0.35,-0.36), Vector3(2.48,0.115,0.50), seat, 0.05)
		for i in 8:
			f.box(at*_at((i-3.5)*0.307,0.46,-0.566), Vector3(0.306,0.48,0.154), seat, 0.05)
		f.box(at*_at(0,0.30,-0.594),Vector3(2.49,0.14,0.056),Coat.steel,0.014)
		_bag(f,at*_at(0.98,0.465,-0.32,-0.15))
	for side in Forge.far_first(at.basis.x):
		if only_side != 0 and side != only_side:
			continue
		var round_top := style == 1
		var y := 0.78 if round_top else 0.725
		var table := at*_at(side*0.63,0,0.19 if style == 0 else 0.0)
		f.tube(table,0.256,0.214,0.048,Coat.dark_steel,20,0.012)
		f.tube(table*_at(0,0.04,0),0.052,0.046,y-0.09,Coat.steel,12)
		if round_top:
			cuts.append(f.count())
			f.tube(table*_at(0,y-0.07,0),0.414,0.414,0.07,Coat.wood,32,0.015)
			# 掀翻后可见的底板和中央安装孔座。
			var under := table*_at(0,y-0.07,0)
			var base := []
			for k in 32:
				base.append(under*Vector3(cos(k*TAU/32)*0.414,0,sin(k*TAU/32)*0.414))
			f.face(base,Vector3.DOWN,Coat.wood)
			f.tube(under.rotated_local(Vector3.RIGHT,PI),0.114,0.104,0.043,Coat.dark_steel,16)
			f.tube(table*_at(0,y,0),0.396,0.391,0.01,Coat.white,32)
			cuts.append(f.count())
			_chair(f,at*_at(side*1.08,0,-0.12*side,side*PI/2),seat,true)
			cuts.append(f.count())
		else:
			f.box(table*_at(0,y-0.065,0),Vector3(1.18,0.065,0.64),Coat.wood,0.025)
			for z in Forge.far_first(at.basis.z):
				if style == 0 and z < 0:
					continue
				if style == 2 and side > 0 and z > 0:
					_child(f,at*_at(0.73,0,0.399,0.05))
					continue
				var chair := at*_at(side*0.68+rng.randf_range(-0.19,0.19),0,z*rng.randf_range(0.36,0.415),
					(PI if z < 0 else 0.0)+rng.randf_range(-0.32,0.32))
				_chair(f,chair,seat,false)
		var top := table*_at(rng.randf_range(-0.066,0.066),y+(0.01 if round_top else 0.0),0,rng.randf_range(-0.35,0.35))
		if side > 0 and style == 0:
			f.box(top, Vector3(0.21,0.125,0.14), Coat.white,0.026)
			f.box(top*_at(0,0.123,0),Vector3(0.125,0.039,0.025),Coat.trim,0.01)
			var vase := table*_at(0.39,y,-0.095)
			f.tube(vase,0.064,0.084,0.105,Coat.white,14,0.012)
			for i in 6:
				f.leaf(vase.origin+Vector3.UP*0.10,Vector3.RIGHT.rotated(Vector3.UP,i*2.4),0.112,0.056,0.45,Coat.leaf,Coat.leaf_tip)
		else:
			_tray(f,top,side < 0,style,rng,cuts)


static func _bag(f: Forge, at: Transform3D) -> void:
	var kraft := Coat.paint(Color("cc9463"),0.69)
	f.box(at,Vector3(0.30,0.314,0.15),kraft,0.014)
	f.box(at*_at(0,0.312,0),Vector3(0.278,0.005,0.128),Coat.paint(Color("69422e")))
	f.box(at*_at(0,0.053,0.076),Vector3(0.29,0.061,0.005),Coat.white)
	for z: float in [-0.062,0.062]:
		for j in 8:
			var a := PI*j/8
			var b := PI*(j+1)/8
			f.bar(at*Vector3(0.082*cos(a),0.308+0.11*sin(a),z),at*Vector3(0.082*cos(b),0.308+0.11*sin(b),z),Vector2(0.012,0.012),Coat.wood)


static func _child(f: Forge, at: Transform3D) -> void:
	var butter := Coat.paint(Color("ffc767"))
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			f.bar(at*Vector3(x*0.184,0.02,z*0.197),at*Vector3(x*0.129,0.52,z*0.12),Vector2(0.036,0.036),Coat.wood,0.008)
		f.box(at*_at(x*0.158,0.54,0),Vector3(0.046,0.105,0.301),butter,0.018)
	f.box(at*_at(0,0.22,-0.167),Vector3(0.36,0.034,0.137),Coat.wood,0.009)
	f.box(at*_at(0,0.49,0),Vector3(0.36,0.064,0.33),butter,0.025)
	f.box(at*_at(0,0.52,0.155),Vector3(0.35,0.364,0.071),butter,0.031)
	f.box(at*_at(0,0.635,-0.105),Vector3(0.424,0.044,0.165),Coat.white,0.021)


static func planter(f: Forge, at: Transform3D) -> void:
	var bed := at.translated_local(Vector3(0,0,-0.34))
	f.box(bed,Vector3(1.56,0.50,0.86),Coat.white,0.044)
	f.box(bed.translated_local(Vector3.UP*0.50),Vector3(1.44,0.034,0.73),Coat.soil)
	for k in 24:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,k*2.4)
		var leaf := Vector3((k%8-3.5)*0.145,0.53,(k/8-1)*0.14)
		f.leaf(bed*leaf,bed.basis*dir,0.31+0.08*sin(k*3.8),0.116,0.67,Coat.leaf,Coat.leaf_tip)
	_cart(f,at.translated_local(Vector3(-0.035,0,0.43)).rotated_local(Vector3.UP,0.095))


## 挨花池停的收盘推车，顶层留一叠没送回去的餐盘。
static func _cart(f: Forge, at: Transform3D) -> void:
	for x: float in [-0.46,0.46]:
		for z: float in [-0.215,0.215]:
			var axle := Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(x,0.073,z-0.026))
			f.tube(at*axle,0.073,0.073,0.052,Coat.rubber,14,0.008)
			f.tube(at*_at(x,0.12,z),0.022,0.022,0.695,Coat.steel,9)
	for y: float in [0.16,0.454,0.735]:
		f.box(at*_at(0,y,0),Vector3(1.02,0.054,0.53),Coat.dark_steel,0.018)
		for z: float in [-0.24,0.24]:
			f.box(at*_at(0,y+0.048,z),Vector3(1.012,0.045,0.032),Coat.steel,0.011)
	for z: float in [-0.215,0.215]:
		f.bar(at*Vector3(0.46,0.79,z),at*Vector3(0.602,0.91,z),Vector2(0.033,0.033),Coat.steel)
	f.bar(at*Vector3(0.602,0.91,-0.224),at*Vector3(0.602,0.91,0.224),Vector2(0.049,0.05),Coat.rubber,0.016)
	for j in 4:
		f.box(at*_at(-0.15,0.508+j*0.036,0,j*0.018),Vector3(0.57,0.035,0.381),Coat.wood,0.012)
		f.tube(at*_at(-0.218,0.789+j*0.032,0),0.145,0.182,0.048,Coat.white,20,0.009)
	f.box(at*_at(0.226,0.789,-0.021,-0.11),Vector3(0.318,0.146,0.31),Coat.paint(Color("58a292")),0.022)
	f.box(at*_at(0.226,0.93,-0.021,-0.11),Vector3(0.276,0.007,0.264),Coat.stone)


## 保温台保持原占地，封闭两个餐盘，一侧搁盘碟，另一侧收餐具。
static func buffet(f: Forge, at: Transform3D) -> void:
	var teal := Coat.new(Color("285158"),0.31)
	var warm := Coat.lamp(Color("ffc873"),0.86)
	f.box(at,Vector3(3.01,0.103,0.93),Coat.stone,0.023)
	f.box(at*_at(0,0.10,0),Vector3(3.10,0.607,1.01),teal,0.038)
	for z in Forge.far_first(at.basis.z):
		for i in 3:
			var x := (i-1)*0.966
			f.box(at*_at(x,0.162,z*0.505),Vector3(0.931,0.453,0.038),Coat.wood,0.014)
			f.box(at*_at(x,0.536,z*0.529),Vector3(0.276,0.032,0.034),Coat.steel,0.009)
		f.box(at*_at(0,0.653,z*0.51),Vector3(3.03,0.031,0.025),warm)
	f.box(at*_at(0,0.70,0),Vector3(3.20,0.072,1.10),Coat.stone,0.031)
	for i in 4:
		var pan := at*_at(-0.87+i*0.58,0.772,0)
		f.box(pan,Vector3(0.543,0.068,0.70),Coat.steel,0.022)
		if i==1 or i==3:
			f.box(pan*_at(0,0.066,0),Vector3(0.498,0.064,0.664),Coat.trim,0.031)
			for x: float in [-0.077,0.077]:
				f.box(pan*_at(x,0.13,0),Vector3(0.025,0.036,0.027),Coat.dark_steel)
			f.box(pan*_at(0,0.163,0),Vector3(0.18,0.022,0.03),Coat.rubber,0.007)
		else:
			f.box(pan*_at(0,0.06,0),Vector3(0.475,0.02,0.62),Coat.paint(Color("cb742b") if i==0 else Color("527343")),0.009)
			for k in 15:
				var spot := pan*_at((k%3-1)*0.139+0.018*sin(k),0.08,(k/3-2)*0.114,2.4*k)
				if i==0:
					f.box(spot,Vector3(0.112,0.039,0.082),Coat.paint(Color("ffc773") if k%3 else Color("e6a34c")),0.017)
				else:
					f.leaf(spot.origin,spot.basis.z,0.104,0.072,0.73,Coat.leaf,Coat.leaf_tip)
		f.box(pan*_at(0,0.003,0.412),Vector3(0.235,0.02,0.093),Coat.white,0.007)
	for j in 5:
		f.tube(at*_at(-1.354,0.772+j*0.028,0.04),0.129,0.168,0.041,Coat.white,20,0.01)
	for z: float in [-0.156,0.156]:
		var cup := at*_at(1.34,0.772,z)
		f.tube(cup,0.094,0.106,0.142,Coat.steel,12)
		for i in 5:
			f.bar(cup*Vector3(0,0.114,0),cup*Vector3((i-2)*0.042,0.215-0.017*(i%2),0.047*sin(i)),Vector2(0.023,0.012),Coat.wood)


static func _chair(f: Forge, at: Transform3D, seat: Coat, tall: bool) -> void:
	var height := 0.56 if tall else 0.405
	f.tube(at,0.159,0.134,0.038,Coat.dark_steel,16,0.01)
	f.tube(at*_at(0,0.03,0),0.031,0.031,height,Coat.steel,10)
	if tall:
		f.tube(at*_at(0,0.21,0),0.135,0.135,0.018,Coat.steel,16)
	f.tube(at*_at(0,height,0),0.17,0.19,0.072,seat,18,0.018)
	for x: float in [-0.119, 0.119]:
		f.bar(at*Vector3(x,height+0.03,0.106),at*Vector3(x,height+0.235,0.162),Vector2(0.022,0.019),Coat.steel)
	for i in 5:
		var angle := (i-2)*0.32
		f.box(at*_at(0.244*sin(angle),height+0.195,0.244*cos(angle)-0.061,angle),Vector3(0.08,0.153,0.037),seat,0.012)


static func _tray(f: Forge, at: Transform3D, fries: bool, style: int, rng: RandomNumberGenerator, cuts: Array) -> void:
	f.box(at,Vector3(0.49,0.027,0.33),Coat.new(Color("365862"),0.22),0.013)
	f.box(at*_at(-0.01,0.027,0),Vector3(0.412,0.004,0.285),Coat.white)
	cuts.append(f.count())
	Shops._sample(f, 4 if style == 1 else 1, at*_at(0.144,0.031,-0.059),0.188)
	cuts.append(f.count())
	if fries:
		var fry := Coat.paint(Color("eca934"))
		f.box(at*_at(-0.13,0.032,-0.035,-0.32),Vector3(0.113,0.058,0.117),Coat.paint(Color("d27a38")),0.008)
		for i in 6:
			f.box(at*_at(rng.randf_range(-0.084,0.008),0.032+0.004*i,rng.randf_range(0.01,0.074),rng.randf_range(-1.15,1.15)),Vector3(0.017,0.015,0.117),fry)
	else:
		f.tube(at*_at(-0.085,0.032,0),0.107,0.127,0.024,Coat.white,16)
		Shops._sample(f,0,at*_at(-0.086,0.056,0),0.15)
