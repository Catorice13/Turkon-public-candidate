extends RefCounted
## 店铺单元。每种店只拼一次网格，墙上有几间就放几份。
## 局部坐标：原点在店面正中的地上，+z 朝向走道，店堂向 -z 退进去。

const Forge = preload("forge.gd")
const Coat = preload("coat.gd")
const WIDE := 4.2
const DEEP := 2.5
## 店门洞口的高度，再往上是招牌。
const MOUTH := 2.55
const TALL := 4.15
## 店名、招牌颜色、内装颜色、灯光颜色。
const BRANDS := [
	["汉堡", Color("ff4a2b"), Color("7d1f16"), Color("ffb27a")],
	["奶茶", Color("ff5fa8"), Color("6b2347"), Color("ffc2d8")],
	["甜筒", Color("27d3c2"), Color("14595c"), Color("b5fff2")],
	["薯条", Color("ffb300"), Color("8a3c08"), Color("ffd694")],
	["汽水", Color("2f8dff"), Color("173a7d"), Color("b0d6ff")]]

static var _made := {}


static func mesh(brand: int) -> ArrayMesh:
	if not _made.has(brand):
		var forge := Forge.new()
		_build(forge, brand)
		_made[brand] = forge.mesh()
	return _made[brand]


static func forget() -> void:
	_made.clear()


static func light_of(brand: int) -> Color:
	return BRANDS[brand][3]


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


static func _build(f: Forge, brand: int) -> void:
	var name: String = BRANDS[brand][0]
	var neon: Color = BRANDS[brand][1]
	var deep: Color = BRANDS[brand][2]
	var inside := Coat.new(deep, 0.55)
	var glossy := Coat.new(neon.darkened(0.12), 0.18)
	var sign := Coat.lamp(neon, 1.28)
	var pale := Coat.lamp(neon.lerp(Color.WHITE, 0.62), 1.5)
	var half := WIDE * 0.5
	# 店堂：地、后墙、两侧墙。
	f.box(_at(0, 0, -DEEP * 0.5), Vector3(WIDE, 0.02, DEEP), Coat.new(deep.lerp(Color("15171c"), 0.55), 0.22))
	f.box(_at(0, 0, -DEEP - 0.05), Vector3(WIDE, MOUTH + 0.3, 0.1), inside)
	for s: float in [-1.0, 1.0]:
		f.box(_at(s * (half - 0.05), 0, -DEEP * 0.5), Vector3(0.1, MOUTH + 0.3, DEEP), inside)
		f.box(_at(s * (half - 0.12), 0.0, -0.06), Vector3(0.05, MOUTH, 0.05), sign)
	# 后墙上的灯箱菜单：每块里有一份菜和几行价目。
	for i in 3:
		var x := (i - 1) * 1.28
		f.box(_at(x, 1.18, -DEEP + 0.04), Vector3(1.16, 0.98, 0.08), Coat.black, 0.02)
		f.box(_at(x, 1.23, -DEEP + 0.05), Vector3(1.06, 0.88, 0.09), pale)
		f.box(_at(x - 0.24, 1.40, -DEEP + 0.06), Vector3(0.44, 0.44, 0.09), Coat.lamp(neon, 1.1))
		for k in 4:
			f.box(_at(x + 0.26, 1.36 + 0.17 * k, -DEEP + 0.06), Vector3(0.36 - 0.07 * (k % 2), 0.05, 0.09), Coat.lamp(deep, 0.5))
	# 后厨台面和机器。
	f.box(_at(0, 0, -DEEP + 0.32), Vector3(WIDE - 0.3, 0.92, 0.5), Coat.steel, 0.02)
	for i in 4:
		var x := -1.5 + i * 0.98
		f.box(_at(x, 0.92, -DEEP + 0.34), Vector3(0.52, 0.20 + 0.10 * ((i + brand) % 3), 0.36), Coat.dark_steel if i % 2 == 0 else Coat.white, 0.03)
		f.box(_at(x, 1.0, -DEEP + 0.53), Vector3(0.16, 0.05, 0.02), Coat.lamp(Color("7dffb0") if i % 2 == 0 else Color("ffce6b"), 2.4))
	# 前台：石材台面，前脸一整条灯箱。
	f.box(_at(0, 0, -0.62), Vector3(WIDE - 0.5, 0.96, 0.62), Coat.white, 0.03)
	f.box(_at(0, 0, -0.30), Vector3(WIDE - 0.5, 0.12, 0.04), Coat.stone)
	f.box(_at(0, 0.20, -0.31), Vector3(WIDE - 0.8, 0.58, 0.05), glossy, 0.015)
	f.box(_at(0, 0.82, -0.30), Vector3(WIDE - 0.6, 0.045, 0.06), sign)
	f.box(_at(0, 0.96, -0.60), Vector3(WIDE - 0.4, 0.06, 0.76), Coat.stone, 0.02)
	# 台上：收银机、托盘、一排样品。
	f.box(_at(-1.42, 1.02, -0.66), Vector3(0.34, 0.04, 0.28), Coat.black)
	f.box(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(-1.42, 1.08, -0.62)), Vector3(0.36, 0.28, 0.04), Coat.black, 0.01)
	f.box(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(-1.42, 1.11, -0.605)), Vector3(0.30, 0.21, 0.04), Coat.lamp(Color("bfe4ff"), 1.3))
	for p: Vector3 in [Vector3(-0.72,0.22,-0.53),Vector3(-0.41,0.25,-0.78),Vector3(0.82,0.21,-0.42),Vector3(1.12,0.23,-0.58)]:
		_sample(f, brand, _at(p.x, 1.02, p.z, p.x), p.y)
	# 吊灯。
	for i in 3:
		var x := (i - 1) * 1.25
		f.box(_at(x, 2.24, -0.95), Vector3(0.02, 0.5, 0.02), Coat.black)
		f.lathe(_at(x, 2.02, -0.95), PackedVector2Array([Vector2(0.20, 0), Vector2(0.17, 0.10), Vector2(0.05, 0.24), Vector2(0.0, 0.25)]), Coat.black, 14)
		f.ball(_at(x, 2.02, -0.95), Vector3(0.10, 0.07, 0.10), Coat.warm, 10)
	# 连廊小店：甜筒用篷檐，汉堡用图章，其余做搪瓷字灯箱。
	f.box(_at(0, MOUTH, -DEEP * 0.5 + 0.1), Vector3(WIDE, TALL - MOUTH, DEEP + 0.2), Coat.black, 0.04)
	f.box(_at(0, MOUTH + 0.10, 0.22), Vector3(WIDE - 0.10, TALL - MOUTH - 0.25, 0.12), Coat.black, 0.03)
	var low := MOUTH + 0.17
	var high := TALL - 0.23
	var lettering := Coat.lamp(neon.lerp(Color.WHITE, 0.62), 0.82)
	if brand == 0:
		_sample(f, brand, _at(0, low + 0.04, 0.50), 1.15)
		for side: float in [-1, 1]:
			for i in 3:
				f.box(_at(side*1.32,3.12+i*0.16,0.30),Vector3(0.90-0.12*i,0.065,0.06),sign,0.018)
	elif brand == 2:
		f.words(name,0.66,_at(0,3.51,0.34),lettering,inside)
		for i in 13:
			f.box(Transform3D(Basis(Vector3.RIGHT,0.36),Vector3((i-6)*0.306,2.79,0.49)),Vector3(0.305,0.12,0.61),glossy if i%2 else Coat.white,0.024)
	else:
		f.box(_at(0,low,0.31),Vector3(3.95,high-low,0.08),inside,0.03)
		f.words(name,0.70,_at(0,3.32,0.42),lettering,glossy)
		f.box(_at(0,low,0.38),Vector3(3.86,0.035,0.045),sign)
	# 洞口上沿往下打的一条白光。
	f.box(_at(0, MOUTH - 0.05, 0.12), Vector3(WIDE - 0.3, 0.05, 0.08), Coat.warm)


## 招牌菜的模型，tall 是高度。大小两用：台上的样品、招牌上的大模型。
static func _sample(f: Forge, brand: int, at: Transform3D, tall: float) -> void:
	var t := at * Transform3D(Basis.from_scale(Vector3.ONE * tall), Vector3.ZERO)
	var part := func(y: float) -> Transform3D: return t * Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	match brand:
		0:
			var bun := Coat.new(Color("d98a3a"), 0.38)
			f.lathe(part.call(0.0), PackedVector2Array([Vector2(0.40, 0), Vector2(0.50, 0.08), Vector2(0.48, 0.22), Vector2(0.44, 0.24)]), bun, 18)
			f.lathe(part.call(0.22), PackedVector2Array([Vector2(0.46, 0), Vector2(0.54, 0.05), Vector2(0.50, 0.10)]), Coat.new(Color("6fb53c"), 0.5), 18)
			f.lathe(part.call(0.30), PackedVector2Array([Vector2(0.46, 0), Vector2(0.50, 0.06), Vector2(0.46, 0.14)]), Coat.new(Color("5b2c19"), 0.55), 18)
			f.box(t * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.43, 0)), Vector3(0.80, 0.04, 0.80), Coat.new(Color("ffc52e"), 0.35))
			f.lathe(part.call(0.47), PackedVector2Array([Vector2(0.48, 0), Vector2(0.52, 0.08), Vector2(0.46, 0.27), Vector2(0.30, 0.42), Vector2(0.12, 0.48), Vector2(0, 0.49)]), bun, 18)
		1:
			f.lathe(part.call(0.0), PackedVector2Array([Vector2(0.24, 0), Vector2(0.27, 0.0), Vector2(0.36, 0.70), Vector2(0.36, 0.70), Vector2(0.39, 0.72), Vector2(0.39, 0.77), Vector2(0.30, 0.84), Vector2(0, 0.86)]), Coat.new(Color("d79c72"), 0.22), 18)
			f.lathe(part.call(0.30), PackedVector2Array([Vector2(0.318, 0), Vector2(0.352, 0.24)]), Coat.lamp(Color("ff8ec0"), 0.9), 18)
			for i in 7:
				f.ball(part.call(0.09 + 0.05 * (i % 2)) * Transform3D(Basis.IDENTITY, Vector3(cos(i * 0.9), 0, sin(i * 0.9)) * 0.25), Vector3.ONE * 0.065, Coat.new(Color("2a1712"), 0.2), 8)
			f.box(t * Transform3D(Basis(Vector3.BACK, -0.16), Vector3(0.06, 0.80, 0)), Vector3(0.07, 0.42, 0.07), Coat.new(Color("ff4f9a"), 0.3))
		2:
			f.lathe(part.call(0.0), PackedVector2Array([Vector2(0.03, 0), Vector2(0.25, 0.48), Vector2(0.28, 0.50), Vector2(0.26, 0.54)]), Coat.new(Color("dca05a"), 0.6), 16)
			var swirl := Coat.new(Color("fff2e2"), 0.35)
			for i in 4:
				f.ball(part.call(0.56 + 0.115 * i), Vector3(0.33 - 0.075 * i, 0.095, 0.33 - 0.075 * i), swirl if i % 2 == 0 else Coat.new(Color("ffb4d2"), 0.35), 16)
			f.ball(part.call(0.99), Vector3.ONE * 0.06, Coat.new(Color("e0263c"), 0.2), 10)
		3:
			var red := Coat.new(Color("d9281f"), 0.35)
			f.lathe(part.call(0.0), PackedVector2Array([Vector2(0.24, 0), Vector2(0.38, 0.52), Vector2(0.38, 0.52), Vector2(0.33, 0.50)]), red, 4)
			for i in 14:
				var turn := i * 2.4
				var out := Vector3(cos(turn), 0, sin(turn)) * (0.07 + 0.017 * i)
				f.box(t * Transform3D(Basis(Vector3(out.z, 0, -out.x).normalized(), out.length() * 1.1), out + Vector3(0, 0.30, 0)), Vector3(0.075, 0.46 + 0.05 * (i % 4), 0.075), Coat.new(Color("ffc640").lerp(Color("f0a020"), 0.25 * (i % 3)), 0.5))
		_:
			f.lathe(part.call(0.0), PackedVector2Array([Vector2(0.24, 0), Vector2(0.30, 0.05), Vector2(0.30, 0.05), Vector2(0.30, 0.84), Vector2(0.30, 0.84), Vector2(0.25, 0.92), Vector2(0.25, 0.92), Vector2(0.23, 0.90), Vector2(0, 0.90)]), Coat.new(Color("2473ea"), 0.2, 0.55), 18)
			f.lathe(part.call(0.30), PackedVector2Array([Vector2(0.303, 0), Vector2(0.303, 0.28)]), Coat.new(Color("f3f6fb"), 0.25, 0.2), 18)
			f.lathe(part.call(0.38), PackedVector2Array([Vector2(0.306, 0), Vector2(0.306, 0.11)]), Coat.new(Color("e5313d"), 0.25, 0.2), 18)
