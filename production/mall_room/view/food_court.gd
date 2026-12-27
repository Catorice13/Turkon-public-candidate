extends RefCounted
## 样板房北墙。沿用店面 4.2 米开间，玻璃和实体分开，原点在门槛中心。

const Forge = preload("forge.gd")
const Coat = preload("coat.gd")
const Shops = preload("shops.gd")
enum { SODA, OVEN, TEA, COCOA }
const NAMES := ["汽水", "千层面", "奶茶", "巧克力"]
const NEON := [Color("36bfff"), Color("ffa250"), Color("ff83b7"), Color("ffcc77")]
const WALL := [Color("123960"), Color("542e29"), Color("823f5c"), Color("35202b")]
const LIGHT := [Color("8bdcff"), Color("ff903c"), Color("ffbed7"), Color("ffc074")]
const POWER := [2.25, 0.98, 1.60, 0.85]
const GOLD := Color("e6ac5a")

var f := Forge.new()
var glass := Forge.new()
var motion := Forge.new()
var letters := Forge.new()
var pivot := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var brass := Coat.new(GOLD, 0.23, 0.70)
var pearl := Coat.new(Color("311620"), 0.14)
var dark: Coat
var accent: Coat
var light: Coat
var sign: Coat


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x,y,z))


func build(shop: int, layout: int) -> void:
	rng.seed = hash([shop, layout, "display"])
	dark = Coat.new(WALL[shop], 0.32)
	accent = Coat.new(NEON[shop], 0.24)
	light = Coat.lamp(NEON[shop], POWER[shop] * 0.83)
	sign = Coat.lamp(NEON[shop].lerp(Color.WHITE, 0.46), 0.68 + 0.15 * POWER[shop])
	f.box(_at(0,0,-1.25), Vector3(4.2,0.024,2.5), Coat.stone)
	f.box(_at(0,0,-2.54), Vector3(4.2,3.0,0.08), dark)
	for side: float in [-1,1]:
		f.box(_at(side*2.05,0,-1.25),Vector3(0.1,2.85,2.5),dark)
	f.box(_at(0,2.65,-1.14),Vector3(4.2,1.5,2.72),dark,0.055)
	f.box(_at(0,2.61,0.09),Vector3(3.92,0.045,0.085),light)
	match shop:
		SODA: _soda()
		OVEN: _oven()
		TEA: _tea()
		COCOA: _cocoa()


func _counter(x: float, width: float, body: Coat, slab: Coat) -> void:
	f.box(_at(x,0.025,-0.62),Vector3(width-0.13,0.13,0.65),Coat.stone,0.025)
	f.box(_at(x,0.155,-0.62),Vector3(width-0.06,0.735,0.72),body,0.043)
	f.box(_at(x,0.89,-0.62),Vector3(width,0.085,0.85),slab,0.028)
	f.box(_at(x,0.16,-0.255),Vector3(width-0.17,0.027,0.036),light)


func _pendant(x: float, y: float, z: float, radius: float, coat: Coat) -> void:
	f.tube(_at(x,y,z),0.012,0.012,2.66-y,brass,6)
	f.tube(_at(x,y,z),0.065,0.065,0.10,brass,10)
	f.ball(_at(x,y-radius*0.80,z),Vector3.ONE*radius,coat,12)


## 横放的圆盘：压力表、轮轴、招牌上嵌入的徽章。局部轴朝向店外。
func _disc(at: Transform3D, r: float, depth: float, coat: Coat, sides := 20) -> void:
	f.tube(at.rotated_local(Vector3.RIGHT, PI/2), r, r, depth, coat, sides, minf(0.009,depth*0.3))


func _dial(at: Transform3D, r: float) -> void:
	_disc(at, r, 0.048, brass)
	_disc(at*_at(0,0,0.048), r*0.82, 0.012, Coat.white)
	for i in 7:
		var a := i*PI/6
		var dir := Vector3(cos(a),sin(a),0)*r
		f.bar(at*(dir*0.57+Vector3.BACK*0.061),at*(dir*0.74+Vector3.BACK*0.061),Vector2(0.008,0.009),Coat.stone)
	f.bar(at*Vector3(0,0,0.063),at*Vector3(0.38*r,0.47*r,0.063),Vector2(0.012,0.011),dark)
	_disc(at*_at(0,0,0.064),0.015,0.012,Coat.black,8)


func _soda() -> void:
	# 两条弧线穿过一枚偏置的搪瓷圆标。
	for k in 2:
		var last := Vector3.ZERO
		for i in 29:
			var x := (i-14)*0.14
			var p := Vector3(x,3.12+0.17*k+0.18*sin(2.42*x+0.45*k),0.29)
			if i:
				f.bar(last,p,Vector2(0.044,0.044),light if k else sign)
			last = p
	_disc(_at(-0.90,3.37,0.30),0.685,0.074,Coat.steel,48)
	_disc(_at(-0.90,3.37,0.374),0.626,0.04,light,48)
	_disc(_at(-0.90,3.37,0.414),0.59,0.024,dark,48)
	f.words(NAMES[SODA],0.46,_at(-0.90,3.36,0.489),sign,accent)
	for p: Vector3 in [Vector3(0.44,3.75,0.091),Vector3(0.73,3.64,0.045),Vector3(1.34,3.56,0.13),Vector3(1.61,3.81,0.062)]:
		_disc(_at(p.x,p.y,0.25),p.z,0.039,light)
		_disc(_at(p.x,p.y,0.29),p.z*0.70,0.012,dark)
	_counter(0,3.84,Coat.white,Coat.steel)
	f.box(_at(0,0.237,-0.25),Vector3(3.55,0.57,0.045),dark,0.017)
	for i in 12:
		var h := 0.27+0.11*sin(i*0.76)
		f.box(_at(-1.63+i*0.295,0.51-h/2,-0.21),Vector3(0.17,h,0.046),light if i%3 else accent,0.021)
	f.box(_at(0,0.03,-1.65),Vector3(3.79,1.13,1.06),Coat.dark_steel,0.06)
	f.box(_at(0,2.38,-1.48),Vector3(3.68,0.16,0.63),Coat.steel,0.045)
	f.box(_at(0,2.42,-1.154),Vector3(3.48,0.058,0.024),light,0.009)
	f.box(_at(0,0.977,-0.81),Vector3(3.47,0.033,0.31),Coat.black,0.015)
	for i in 40:
		f.box(_at(-1.65+i*0.085,1.01,-0.81),Vector3(0.037,0.011,0.255),Coat.steel)
	for i in 5:
		var x := (i-2)*0.705
		var syrup := Coat.lamp([Color("2be0f1"),Color("67c6ff"),Color("ffd567"),Color("43e4b8"),Color("47a7ff")][i],0.65)
		f.box(_at(x,1.18,-1.62),Vector3(0.66,1.27,0.35),Coat.black,0.032)
		f.tube(_at(x,1.42,-1.33),0.222,0.222,0.71,syrup,20)
		glass.tube(_at(x,1.42,-1.33),0.28,0.28,0.85,Coat.white,24)
		for y: float in [1.34,2.24]:
			f.tube(_at(x,y,-1.33),0.292,0.292,0.11,Coat.steel,20,0.025)
		f.tube(_at(x,2.35,-1.33),0.076,0.062,0.05,Coat.steel,12)
		for side: float in [-1.0,1.0]:
			f.tube(_at(x+side*0.253,1.45,-1.22),0.014,0.014,0.79,Coat.steel,8)
		for j in 5:
			f.box(_at(x-0.12,1.55+0.115*j,-1.084),Vector3(0.046 if j%2 else 0.078,0.009,0.012),Coat.white)
		for k in 8:
			var a := rng.randf_range(-1.0,1.0)
			motion.ball(_at(x+0.225*sin(a),1.48+0.079*k,-1.33+0.225*cos(a)),Vector3.ONE*rng.randf_range(0.018,0.043),sign,8)
		f.box(_at(x,1.24,-1.16),Vector3(0.29,0.20,0.41),Coat.dark_steel,0.03)
		f.tube(_at(x,1.17,-1.02),0.054,0.065,0.095,Coat.steel,12,0.009)
		f.tube(_at(x,1.117,-1.02),0.028,0.042,0.06,Coat.rubber,10)
		f.bar(Vector3(x,1.375,-0.965),Vector3(x,1.55,-0.856),Vector2(0.026,0.021),Coat.steel)
		f.ball(_at(x,1.555,-0.856),Vector3(0.055,0.075,0.055),accent,10)
		f.box(_at(x,1.29,-0.948),Vector3(0.19,0.082,0.025),syrup,0.01)
	for i in 3:
		Shops._sample(f,4,_at(-1.60+i*0.245,0.975,rng.randf_range(-0.54,-0.36)),0.30)
	var fallen := Transform3D(Basis(Vector3.BACK,-1.49),Vector3(0.70,1.075,-0.53))
	f.tube(fallen,0.092,0.124,0.34,Coat.white,18,0.01)
	f.tube(fallen.translated_local(Vector3.UP*0.08),0.104,0.117,0.135,accent,18)
	for i in 5:
		f.box(_at(1.15+i*0.12,0.976,rng.randf_range(-0.69,-0.35),i*1.9),Vector3.ONE*0.085,Coat.new(Color("a0e8ff"),0.12),0.018)


func _oven() -> void:
	var clay := Coat.new(Color("b55f40"),0.76)
	var fire := Coat.lamp(Color("ff6919"),4.2)
	for row in 4:
		for col in 7+row%2:
			var x := (col-3.0-0.5*(row%2))*0.58
			var cut := absf(x)>1.8
			f.box(_at(clampf(x,-1.88,1.88),2.71+row*0.34,0.23),Vector3(0.29 if cut else 0.564,0.318,0.11),
				Coat.paint(Color("874b37").lightened(rng.randf_range(0.0,0.16)),0.72),0.021)
	for i in 3:
		var tile := _at((i-1)*0.89,3.37,0.332)
		_disc(tile,0.448,0.072,brass,12)
		_disc(tile*_at(0,0,0.072),0.414,0.038,Coat.paint(Color("472319")),12)
		letters.words(NAMES[OVEN][i],0.515,tile*_at(0,0,0.144),Coat.lamp(Color("ffb452"),1.0),clay,0.06)
	for side: float in [-1,1]:
		for j in 4:
			f.bar(Vector3(1.56*side,3.05+j*0.14,0.36),Vector3((1.75-0.09*(j%2))*side,3.17+j*0.14,0.36),Vector2(0.043,0.052),light)
	f.box(_at(-0.45,0.03,-1.45),Vector3(2.46,0.88,1.55),clay,0.045)
	f.box(_at(-0.45,0.91,-1.37),Vector3(2.66,0.10,1.83),Coat.stone,0.042)
	f.lathe(_at(-0.45,1.01,-1.45),PackedVector2Array([Vector2(1,0),Vector2(0.99,0.27),
		Vector2(0.91,0.59),Vector2(0.77,0.88),Vector2(0.52,1.17),Vector2(0.22,1.35),Vector2(0,1.37)]),clay,32)
	f.tube(_at(-0.45,2.25,-1.45),0.28,0.23,0.43,Coat.dark_steel,18)
	for y: float in [2.34,2.54]:
		f.tube(_at(-0.45,y,-1.45),0.282,0.28,0.04,brass,20)
	_dial(_at(-0.45,2.161,-0.90),0.138)
	# 偏心拱券。窑膛退在前沿之后，火床和烤盘保留纵深。
	var arch := []
	for i in 19:
		arch.append(Vector3(-0.45+0.80*cos(i*PI/18),1.01+0.80*sin(i*PI/18),-0.445))
	f.face(arch,Vector3.BACK,Coat.black)
	for i in 13:
		var a := (i+0.5)*PI/13
		var block := Transform3D(Basis(Vector3.BACK,a-PI/2),Vector3(-0.45+cos(a)*0.739,1.01+sin(a)*0.739,-0.67))
		f.box(block,Vector3(0.19,0.255,0.78),Coat.paint([Color("c67c4c"),Color("ad593e"),Color("e1955e")][i%3],0.75),0.018)
	pivot = Vector3(-0.45,1.06,-0.38)
	for i in 10:
		var x := (i-4.5)*0.125
		var h := (0.44-absf(x)*0.48)*rng.randf_range(0.48,1.16)
		var flame := Transform3D(Basis(Vector3.BACK,0.27*sin(i*1.7)),Vector3(x,0,0.018*cos(i)))
		motion.lathe(flame,PackedVector2Array([Vector2(0.081,0),Vector2(0.094,h*0.27),Vector2(0.065,h*0.58),Vector2(0,h)]),fire,9)
		motion.ball(_at(x,0.056,0.075),Vector3(0.067,h*0.29,0.044),sign,8)
	f.box(_at(-0.45,1.01,-0.47),Vector3(1.84,0.052,0.53),Coat.dark_steel,0.018)
	for i in 3:
		var log := _at(-0.78+0.31*i,1.086,-0.25,0.33*sin(i))
		f.bar(log*Vector3(-0.19,0,0),log*Vector3(0.19,0.03,0),Vector2(0.074,0.086),dark,0.015)
	var enamel := Coat.new(Color("245148"),0.26,0.18)
	_wood_box(enamel)
	_pass(enamel,clay)
	f.bar(Vector3(-1.78,0.03,-0.31),Vector3(-1.52,2.22,-0.56),Vector2(0.048,0.048),Coat.wood)
	f.box(_at(-1.76,0.03,-0.30),Vector3(0.38,0.45,0.06),Coat.steel,0.025)
	_pendant(0.94,2.28,-0.36,0.109,Coat.warm)
	f.tube(_at(0.94,2.22,-0.36),0.223,0.082,0.178,enamel,20,0.009)
	f.tube(_at(0.94,2.21,-0.36),0.227,0.224,0.025,brass,20)


func _wood_box(enamel: Coat) -> void:
	# 右侧是取柴口，左侧两扇搪瓷柜门。凹口的底板一直伸入暗处。
	f.box(_at(-0.45,0.03,-0.48),Vector3(2.46,0.151,0.57),Coat.stone,0.024)
	f.box(_at(-0.45,0.75,-0.48),Vector3(2.46,0.165,0.57),enamel,0.016)
	f.box(_at(-0.45,0.838,-0.19),Vector3(2.44,0.027,0.034),brass,0.008)
	f.box(_at(0.19,0.18,-0.64),Vector3(0.94,0.57,0.09),Coat.black)
	for x: float in [-1.286,-0.545]:
		f.box(_at(x,0.168,-0.48),Vector3(0.735,0.605,0.56),enamel,0.019)
		f.box(_at(x,0.215,-0.195),Vector3(0.624,0.484,0.036),Coat.paint(Color("193b38")),0.017)
		f.box(_at(x,0.241,-0.176),Vector3(0.566,0.43,0.027),enamel,0.012)
		_disc(_at(x+signf(-0.91-x)*0.192,0.566,-0.16),0.045,0.082,brass,12)
	for x: float in [-0.132,0.711]:
		f.box(_at(x,0.15,-0.48),Vector3(0.129,0.62,0.57),enamel,0.015)
	for y: float in [0.174,0.714]:
		f.box(_at(0.29,y,-0.187),Vector3(0.796,0.039,0.044),brass,0.009)
	for piece: Vector4 in [Vector4(0.044,0.305,0.101,0.02),Vector4(0.29,0.327,0.125,-0.05),
			Vector4(0.53,0.295,0.094,0.04),Vector4(0.165,0.491,0.108,-0.10),Vector4(0.411,0.499,0.084,0.11)]:
		var log := _at(piece.x,piece.y,-0.58,piece.w)
		var length := rng.randf_range(0.235,0.34)
		_disc(log,piece.z,length,Coat.soil,8)
		_disc(log*_at(0,0,length),piece.z*0.83,0.006,Coat.wood,8)


func _pass(enamel: Coat, clay: Coat) -> void:
	# 保温架向前伸，让两层烤盘的切面在斜视下都看得清。
	_counter(1.37,1.21,enamel,Coat.wood)
	for x: float in [0.86,1.865]:
		for z: float in [-0.897,-0.301]:
			f.tube(_at(x,0.97,z),0.026,0.026,0.94,brass,8)
	for i in 2:
		var base := _at(1.36,0.975+0.445*i,-0.565)
		f.box(base,Vector3(1.084,0.041,0.74),Coat.dark_steel,0.013)
		var pan := base*_at(0,0.042,0.063,0.04 if i else -0.037)
		f.box(pan,Vector3(0.829,0.05,0.489),Coat.white,0.022)
		for side: float in [-1,1]:
			f.box(pan*_at(side*0.419,0.035,0),Vector3(0.078,0.034,0.185),Coat.white,0.015)
		for k in 7:
			var sauce := Coat.paint(Color("b53819") if k%2 else Color("ffcd67"))
			f.box(pan*_at(0,0.05+k*0.027,0),Vector3(0.75-0.011*(k%2),0.028,0.434),sauce,0.009)
		for k in 12:
			var x := (k%4-1.5)*0.17
			var z := (k/4-1)*0.121
			f.ball(pan*_at(x,0.238,z),Vector3(0.101,0.029,0.078),clay if k%5==0 else Coat.paint(Color("ffa733")),8)
		for k in 3:
			f.leaf(pan*Vector3(0,0.26,0),Vector3.RIGHT.rotated(Vector3.UP,k*2.25+i),0.16,0.082,0.69,Coat.leaf,Coat.leaf_tip)
	f.box(_at(1.36,1.89,-0.585),Vector3(1.138,0.077,0.784),enamel,0.023)
	f.box(_at(1.36,1.875,-0.254),Vector3(1.012,0.024,0.058),Coat.warm)
	for i in 4:
		f.tube(_at(1.265,1.967+i*0.035,-0.589),0.131,0.189,0.044,Coat.white,16)
	f.tube(_at(1.699,1.967,-0.56),0.112,0.144,0.178,clay,14,0.012)
	for k in 10:
		f.leaf(Vector3(1.699,2.134,-0.56),Vector3.RIGHT.rotated(Vector3.UP,k*2.4),0.24,0.115,0.23+0.65*sin(k),Coat.leaf,Coat.leaf_tip)
	# 番茄串垂在窑铲旁。
	f.bar(Vector3(-1.61,2.65,-0.32),Vector3(-1.61,1.80,-0.32),Vector2(0.024,0.023),Coat.leaf)
	for k in 7:
		var p := Vector3(-1.61+0.084*cos(k*2.7),2.32-k*0.087,-0.32+0.08*sin(k*2.7))
		f.ball(Transform3D(Basis.IDENTITY,p),Vector3(0.091,0.085,0.091),Coat.paint(Color("dc4225")),10)
		f.leaf(p+Vector3.UP*0.072,Vector3.RIGHT.rotated(Vector3.UP,k),0.105,0.057,0.91,Coat.leaf,Coat.leaf_tip)


func _tea() -> void:
	var shell := Coat.lamp(Color("ffe3cf"),0.53)
	for i in 13:
		var x := (i-6)*0.308
		f.box(_at(x,2.82,0.22),Vector3(0.296,1.22,0.08),accent if i%2 else dark,0.025)
		f.box(_at(x,2.67,0.38),Vector3(0.304,0.19,0.50),shell,0.023)
		_disc(_at(x,2.68,0.545),0.152,0.086,shell,16)
	# 鱼鳞檐下的吊签，主立面只留茶叶和三颗珍珠。
	for x: float in [-1.67,-1.13]:
		f.tube(_at(x,2.39,0.53),0.012,0.012,0.30,brass,6)
	f.box(_at(-1.4,1.94,0.53),Vector3(1.01,0.53,0.09),dark,0.04)
	f.words(NAMES[TEA],0.35,_at(-1.4,2.21,0.61),sign,dark,0.045)
	for a: float in [-0.68,0.65]:
		var leaf := Transform3D(Basis(Vector3.BACK,a),Vector3(0.23,3.31,0.35))
		f.ball(leaf*_at(0,0.28,0),Vector3(0.125,0.335,0.048),shell,14)
		f.bar(leaf.origin,leaf*Vector3(0,0.445,0.05),Vector2(0.021,0.022),brass)
	for i in 3:
		_disc(_at(0.23+(i-1)*0.23,3.09+0.045*(i%2),0.31),0.092,0.074,pearl)
	_counter(0,3.75,accent,Coat.white)
	for i in 19:
		f.box(_at(-1.62+0.18*i,0.26,-0.25),Vector3(0.085,0.55,0.064),Coat.paint(Color("ffcccd")),0.029)
	for i in 4:
		_pendant(0.22+i*0.44,2.22+0.18*sin(i*2),-0.94,0.13+0.04*(i%2),sign)
	f.box(_at(0,0,-2.07),Vector3(3.72,1,0.75),Coat.wood,0.03)
	for i in 5:
		var jar := _at(-1.48+i*0.62,1.0,-2.0)
		f.tube(jar,0.158,0.17,0.49,Coat.paint([Color("e9a567"),Color("91af8a"),Color("fff1d6")][i%3]),14,0.012)
		f.tube(jar*_at(0,0.49,0),0.176,0.158,0.07,brass,14)
	var vessel := _at(-1.06,0.975,-0.62)
	glass.tube(vessel,0.46,0.46,1.24,Coat.white,32)
	for y: float in [0,1.18]:
		f.tube(vessel*_at(0,y,0),0.483,0.482,0.082,brass,32,0.018)
	f.tube(vessel*_at(0,0.08,0),0.407,0.407,0.89,Coat.new(Color("eab583"),0.20),28)
	f.tube(vessel*_at(0,0.97,0),0.409,0.409,0.042,Coat.white,28)
	pivot = vessel.origin
	for i in 34:
		var a := i*2.39996
		motion.ball(_at(0.394*cos(a),0.19+0.019*(i%12)+0.025*(i%5),0.394*sin(a)),Vector3.ONE*0.064,pearl,8)
	f.tube(vessel*_at(0,1.26,0),0.13,0.08,0.082,brass,16)
	# 取茶阀门、扳手和杯膜卷。小杯落在冲压头正下方。
	_disc(vessel*_at(0,0.34,0.43),0.088,0.145,brass)
	f.tube(vessel*_at(0,0.205,0.548),0.033,0.042,0.133,Coat.steel,10)
	f.bar(vessel*Vector3(0,0.39,0.54),vessel*Vector3(0.08,0.54,0.54),Vector2(0.035,0.03),pearl)
	Shops._sample(f,1,_at(-0.23,0.975,-0.39),0.26)
	Shops._sample(f,1,_at(0.14,0.975,-0.56),0.29)
	var press := _at(1.17,0.975,-0.65)
	f.box(press,Vector3(0.82,0.10,0.70),Coat.steel,0.023)
	f.box(press*_at(0,0.10,-0.20),Vector3(0.72,0.69,0.20),dark,0.032)
	f.box(press*_at(0,0.60,0),Vector3(0.83,0.32,0.61),Coat.white,0.035)
	f.box(press*_at(0,0.666,0.308),Vector3(0.56,0.18,0.028),Coat.stone,0.012)
	for i in 3:
		_disc(press*_at(0.09+0.07*i,0.76,0.32),0.022,0.02,light,10)
	f.box(press*_at(-0.11,0.713,0.326),Vector3(0.22,0.087,0.016),Coat.cool)
	for side: float in [-1,1]:
		var roll := press*_at(side*0.216,1.075,0)
		_disc(roll*_at(0,0,-0.22),0.19,0.43,accent,20)
		_disc(roll*_at(0,0,0.21),0.167,0.014,shell)
		_disc(roll*_at(0,0,0.224),0.051,0.035,brass,14)
	f.tube(press*_at(0,0.49,0.09),0.175,0.143,0.115,Coat.steel,16)
	f.tube(press*_at(0,0.10,0.09),0.104,0.135,0.31,accent,16)
	f.tube(press*_at(0,0.395,0.09),0.141,0.141,0.022,Coat.white,16)


func _cocoa() -> void:
	var cocoa := Coat.new(Color("743820"),0.16)
	for side: float in [-1,1]:
		for i in 3:
			f.box(_at(side*(1.16+0.098*i),3.29+0.11*i,0.259),Vector3(1.31-0.21*i,0.018,0.047),light if i==1 else brass)
	# 金色可可荚的五条棱脊；商品名移到柜门上。
	var pod := Transform3D(Basis(Vector3.BACK,-0.50),Vector3(0,3.42,0.355))
	for i in range(-2,3):
		var last := pod * Vector3(0,-0.53,0)
		for j in 12:
			var t := (j+1)/12.0
			var p := pod * Vector3(i*0.148*sin(t*PI),1.06*t-0.53,0.04*sin(t*PI))
			f.bar(last,p,Vector2(0.028,0.033),sign if absi(i)==2 else brass)
			last = p
	f.ball(pod*_at(-0.105,0.57,0,-0.3),Vector3(0.119,0.053,0.03),brass,12)
	for i in 12:
		f.box(_at(-1.82+i*0.33,0.10,-2.41),Vector3(0.047,2.49,0.05),brass)
	_counter(0,3.86,dark,brass)
	f.words(NAMES[COCOA],0.252,_at(0,0.53,-0.224),sign,brass,0.028)
	for x: float in [-1.71,-0.60,0.60,1.71]:
		f.box(_at(x,0.24,-0.25),Vector3(0.026,0.56,0.024),brass)
	var fountain := _at(0.98,0.975,-0.65)
	f.tube(fountain,0.45,0.49,0.17,brass,28,0.03)
	for i in 3:
		var r := 0.39-i*0.103
		var tier := fountain*_at(0,0.17+i*0.31,0)
		f.lathe(tier,PackedVector2Array([Vector2(r,0),Vector2(r-0.074,0.085),Vector2(r-0.046,0.265),Vector2(r-0.077,0.309),Vector2(0,0.319)]),cocoa,32)
		f.tube(tier,r+0.02,r+0.023,0.027,brass,28)
		for j in 9:
			var a := j*TAU/9.0+i
			f.ball(tier*_at((r-0.054)*cos(a),0.168,(r-0.054)*sin(a)),Vector3(0.028,0.15,0.028),Coat.new(Color("8f4b2f"),0.12),8)
	f.ball(fountain*_at(0,1.12,0),Vector3.ONE*0.094,cocoa,14)
	var shelf := _at(-0.78,0.975,-0.62)
	glass.box(shelf,Vector3(1.95,0.62,0.79),Coat.white)
	f.box(shelf*_at(0,0.60,0),Vector3(1.99,0.033,0.81),brass,0.012)
	f.box(shelf*_at(0,0.57,0.39),Vector3(1.90,0.025,0.027),sign)
	for side: float in [-1,1]:
		f.box(shelf*_at(0.96*side,0,0.384),Vector3(0.03,0.61,0.03),brass)
	for row in 3:
		var step := shelf*_at(0,0,0.237-row*0.24)
		f.box(step,Vector3(1.87,0.06+row*0.14,0.234),Coat.black,0.015)
		for k in 8:
			var piece := step*_at((k-3.5)*0.218,0.06+row*0.14,0)
			if row==1:
				f.tube(piece,0.081,0.091,0.051,brass,10)
				f.ball(piece*_at(0,0.06,0),Vector3.ONE*0.072,pearl if k%3 else cocoa,10)
			else:
				f.box(piece,Vector3(0.157,0.088,0.144),[cocoa,brass,pearl][(row+k/3)%3],0.029)
				f.box(piece*_at(0,0.088,0),Vector3(0.024,0.004,0.14),brass)
	for i in 3:
		_pendant(-1.51+i*0.60,2.39,-0.71,0.083,Coat.warm)
	for i in 2:
		var gift := _at(1.63,0.975+i*0.22,-0.47,0.29*i)
		f.box(gift,Vector3(0.32,0.22,0.36),dark,0.018)
		f.box(gift,Vector3(0.063,0.224,0.365),brass)
