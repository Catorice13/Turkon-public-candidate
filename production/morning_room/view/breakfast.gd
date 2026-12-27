extends "goods.gd"
## 北岸的三条早点船。船上做高件，岸上是同一摊的出餐长案。

const FLOUR := Color("f1e5c9", C)
const BOARD := Color("bf9462", W)
const INK := Color("354652", G)
const COPPER := Color("bc7745", G)


func _dough(s: Shape, at: Transform3D) -> void:
	s.dressed(at, Vector3(1.30, 0.052, 0.76), 0.042, BOARD)
	var board := at.translated_local(Vector3.UP * 0.052)
	for i in 6:
		var spot := board * _at(-0.39 + 0.175 * (i % 3), 0, 0.06 + 0.16 * (i / 3), i * 0.57)
		s.tube(spot, 0.076, 0.073, 0.012, FLOUR, 14)
		if i > 2:
			s.ball(spot * Vector3(0, 0.032, 0), 0.043, _c("ab7850", C), 8, 4)
	for i in 4:
		var spot := board * _at(0.169 + 0.24 * (i % 2), 0, -0.19 + 0.245 * (i / 2), i * 0.38)
		s.sheet(func(u: float, v: float) -> Vector3:
			var t := sin(PI * u)
			var a := TAU * v
			return spot * Vector3((u-0.5)*0.224, 0.041 + t*0.041*cos(a), 0.061*t*(1+sin(a))),
			func(_u: float, _v: float) -> Color: return FLOUR, 8, 8, false)
		s.sheet(func(u: float, v: float) -> Vector3:
			var t := sin(PI*u)
			var crease := sin(u*TAU*5.0+v*0.73)
			return spot * Vector3((u-0.5)*0.221,0.039+t*(0.037+v*(0.045+0.008*crease)), t*(0.061+0.016*crease*v)),
			func(u: float, _v: float) -> Color: return _c("e4c8a0" if int(u*10)%2 else "fff1d3",C),16,2)
	var pin := board * _at(-0.24, 0.044, -0.19, -0.19)
	for length: float in [0.40, 0.265]:
		s.stick(pin * Vector3(-length, 0, 0), pin * Vector3(length, 0, 0), 0.02 if length > 0.3 else 0.044, _c("86502c", W), 12)


func _wok(s: Shape, at: Transform3D) -> void:
	s.lathe(at, PackedVector2Array([Vector2(0.18, 0), Vector2(0.32, 0.07), Vector2(0.43, 0.20), Vector2(0.44, 0.24), Vector2(0.412, 0.235), Vector2(0.34, 0.13), Vector2(0, 0.09)]), INK, 28, true)
	s.tube(at.translated_local(Vector3.UP*0.14), 0.34, 0.37, 0.035, _c("925320", G), 24)
	for side: float in [-1.0, 1.0]:
		s.stick(at * Vector3(0.39*side, 0.21, 0), at * Vector3(0.53*side, 0.28, 0), 0.031, INK)
	for k in 2:
		s.stick(at * Vector3(0.08, 0.18, k*0.06), at * Vector3(0.47, 0.281, k*0.10-0.13), 0.014, BOARD)


func _rack(s: Shape, at: Transform3D) -> void:
	for x: float in [-0.49, 0.49]:
		s.box(at * _at(x, 0, 0), Vector3(0.038, 0.09, 0.68), INK)
	for i in 10:
		s.stick(at * Vector3(-0.50, 0.08, i*0.07-0.315), at * Vector3(0.50, 0.08, i*0.07-0.315), 0.009, INK)
	for i in 6:
		var stick := at * _at((i%4-1.5)*0.206 + 0.10*(i/4), 0.145 + 0.084*(i/4), 0.025*sin(i), 0.052*cos(i*4))
		for side: float in [-1.0, 1.0]:
			var length := 0.575 + 0.048*cos(2.7*i+side*0.2)
			s.sheet(func(u: float, v: float) -> Vector3:
				var r := (0.047 + 0.006*sin(14*v+i+u*TAU) + 0.004*cos(25*v+side))*smoothstep(0,0.10,minf(v,1.0-v))
				return stick * Vector3(side*0.041 + r*cos(u*TAU)+0.009*sin(5*v+i),(v-0.5)*0.014 + r*sin(u*TAU),(0.5-v)*length),
				func(u: float, v: float) -> Color:
					return _c("b36529" if minf(v,1.0-v)<0.11 else ("f4b445" if sin(u*TAU)>0.45 else "d48330"),C),8,9,false)


func bench(s: Shape, steamed: bool) -> void:
	const TOP := 0.69
	_counter(s, Vector3(3.1, TOP-0.055, 0.98), "326763" if steamed else "465974", "e7dbbe")
	s.dressed(_at(0, TOP-0.055, 0), Vector3(3.2, 0.055, 1.10), 0.046, _c("93673f", W))
	if steamed:
		_steamer(s, _at(-1.12, TOP, 0.02), 0.37, 1, false)
		_dough(s, _at(0, TOP, 0, -0.075))
		_bowl(s, _at(1.07, TOP, -0.12), 0.27, "385471", "ab7041")
		_greens(s, _at(0.99, TOP, 0.28), Vector2(0.40, 0.11), 4)
	else:
		_wok(s, _at(-1.01, TOP, 0))
		_rack(s, _at(0.15, TOP, 0, 0.12))
		for pos: Vector2 in [Vector2(1.02, 0.17), Vector2(1.27, -0.18), Vector2(0.88, -0.23)]:
			_bowl(s, _at(pos.x, TOP, pos.y), 0.18, "37526a", "f0ddae")


func _mill(s: Shape) -> void:
	s.lathe(_at(-0.85, 1.03, 0), PackedVector2Array([Vector2(0.39,0), Vector2(0.52,0.13), Vector2(0.52,0.23), Vector2(0.46,0.23), Vector2(0.44,0.17), Vector2(0,0.17)]), _c("868c87", S), 28)
	s.tube(_at(-0.85, 1.19, 0), 0.404, 0.40, 0.27, _c("646b69", S), 28)
	for y: float in [1.24, 1.42]:
		s.tube(_at(-0.85, y, 0), 0.414, 0.414, 0.036, _c("98a19b", S), 28)
	s.tube(_at(-0.85, 1.46, 0), 0.39, 0.20, 0.14, _c("a9ada3", S), 28)
	s.stick(Vector3(-0.85,1.62,0), Vector3(-0.15,1.62,0.20), 0.04, BOARD)
	s.stick(Vector3(-0.15,1.61,0.2), Vector3(-0.15,1.93,0.2), 0.046, BOARD)
	s.lathe(_at(-0.85, 1.58, 0), PackedVector2Array([Vector2(0.10,0), Vector2(0.25,0.31), Vector2(0.22,0.31), Vector2(0,0.11)]), BOARD, 10)
	_wok(s, _at(0.78, 1.03, 0))
	_rack(s, _at(1.47, 1.03, 0).scaled_local(Vector3(0.44, 1, 1)))
	_pail(s,_at(-1.56,1.03,0.14),0.185)
	# 挤浆的滤布兜从横撑垂下来，收尖对准桶心。
	s.sheet(func(u: float, v: float) -> Vector3:
		var a := TAU*u
		var r := (0.043 + 0.23*pow(sin(v*2.91),0.76))*(1.0+0.085*cos(7*a+v))
		return Vector3(-1.56+r*cos(a),1.49+0.67*v,0.14+r*sin(a)),
		func(_u: float, v: float) -> Color: return _c("ceb68e" if v<0.25 else "f2dfbe",Shape.CANVAS),24,9)
	s.stick(Vector3(-1.56,2.13,0.14),Vector3(-1.56,2.48,0.14),0.019,BOARD)
	s.stick(Vector3(-1.76,2.48,-0.78),Vector3(-1.55,2.48,0.19),0.031,BOARD)
	for y: float in [2.11,2.14,2.17]:
		s.tube(_at(-1.56,y,0.14),0.139,0.132,0.026,BOARD,14)


func _milk(s: Shape) -> void:
	var boiler := _at(0.76, 1.03, 0)
	s.lathe(boiler, PackedVector2Array([Vector2(0.30,0), Vector2(0.41,0.09), Vector2(0.45,0.46), Vector2(0.41,0.65), Vector2(0.27,0.75), Vector2(0.095,0.84), Vector2(0.088,1.13), Vector2(0,1.15)]), COPPER, 26, true)
	for y: float in [0.12,0.58]:
		s.tube(boiler * _at(0,y,0), 0.444, 0.444, 0.05, INK, 24)
	var pipes := [Vector3(0.76,2.14,0),Vector3(0.70,2.31,0),Vector3(0.53,2.4,0),Vector3(-0.26,2.20,0),Vector3(-0.4,2.06,0),Vector3(-0.4,1.55,0)]
	for i in pipes.size()-1:
		s.stick(pipes[i], pipes[i+1], 0.057, COPPER, 12)
		s.ball(pipes[i+1], 0.067, COPPER, 10)
	s.lathe(_at(-0.4,1.03,0), PackedVector2Array([Vector2(0.2,0),Vector2(0.23,0.035),Vector2(0.25,0.36),Vector2(0.19,0.43),Vector2(0.19,0.49),Vector2(0.21,0.51),Vector2(0.18,0.52),Vector2(0.17,0.47),Vector2(0,0.46)]), INK, 20,true)
	s.tube(_at(-0.4,1.49,0),0.17,0.17,0.01,_c("efe9cd",G),20)
	s.stick(Vector3(0.76,1.25,0.31),Vector3(0.76,1.25,0.521),0.047,COPPER,12)
	s.stick(Vector3(0.76,1.153,0.512),Vector3(0.76,1.34,0.512),0.028,INK,10)
	s.stick(Vector3(0.65,1.34,0.512),Vector3(0.87,1.34,0.512),0.021,BOARD,10)
	for k in 3:
		_bowl(s,_at(1.44,1.03+0.049*k,0.18),0.166,"f0dfba")
	for x: float in [0.26,1.26]:
		s.stick(Vector3(x,1.49,0),Vector3(x,1.71,0),0.035,INK)
		s.stick(Vector3(x,1.71,0),Vector3(0.76,1.71,0),0.035,INK)
		s.stick(Vector3(x,1.49,0),Vector3(0.76,1.49,0),0.035,INK)
	for x: float in [-1.58, -1.06]:
		var crate := _at(x,1.03,0,0.055)
		for z: float in [-0.36,0.36]:
			s.box(crate * _at(0,0,z), Vector3(0.49,0.26,0.04), BOARD)
		for end: float in [-0.23,0.23]:
			s.box(crate * _at(end,0,0), Vector3(0.035,0.26,0.72), BOARD)
		for i in 6:
			var bottle := crate * _at((i%2-0.5)*0.222,0,(i/2-1)*0.22)
			s.lathe(bottle,PackedVector2Array([Vector2(0.087,0),Vector2(0.098,0.30),Vector2(0.089,0.38),Vector2(0.046,0.43),Vector2(0.046,0.52)]),_c("ecf7ea",G),12,true)
			s.tube(bottle * _at(0,0.515,0),0.06,0.06,0.035,INK,12)
			s.lathe(bottle,PackedVector2Array([Vector2(0.099,0.265),Vector2(0.099,0.312)]),_c("73999c",C),12)


func _pail(s: Shape, at: Transform3D, r: float) -> void:
	for i in 12:
		var a := TAU*i/12.0
		var stave := at * _at(0,0,0,a) * _at(0,0,r*0.91)
		s.block(stave,Vector3(r*0.487,r*1.78,0.032),0.009,_c(["ac8052","987045","c59a69"][i%3],W))
	for y: float in [0.17,1.43]:
		s.lathe(at*_at(0,r*y,0),PackedVector2Array([Vector2(r+0.009,0),Vector2(r+0.009,0.036),Vector2(r*0.87,0.036)]),INK,16)
	s.tube(at,r*0.89,r*0.89,r*1.29,_c("3d595a",G),16)
	for i in 12:
		var a := i*PI/12
		var b := (i+1)*PI/12
		s.stick(at*(Vector3(cos(a),1.57+sin(a),0)*r),at*(Vector3(cos(b),1.57+sin(b),0)*r),0.012,INK)


func freight(s: Shape, part: int, cuts: Array) -> void:
	var tall := 0.58+0.129*part
	var plank := _c("946545" if part else "b68b52",W)
	s.dressed(_at(0,0,0),Vector3(0.84,0.066,0.71),0.019,plank)
	cuts.append(s._points.size()/3)
	for side: float in [-1,1]:
		for i in 4:
			var h := (tall-0.064)/4
			s.block(_at(0,0.065+h*i,0.337*side),Vector3(0.844,h-0.014,0.037),0.006,plank if i%2 else BOARD)
		for x: float in [-0.327,0.327]:
			s.block(_at(x,0.063,0.365*side),Vector3(0.066,tall-0.062,0.036),0.008,plank)
			for y: float in [0.113,tall-0.053]:
				s.ball(Vector3(x,y,0.386*side),0.015,INK,7,4)
		s.box(_at(-0.096,0.216,0.358*side),Vector3(0.216,0.131,0.01),FLOUR)
		for i in 3:
			s.box(_at(-0.11,0.24+0.033*i,0.364*side),Vector3(0.12-i*0.019,0.014,0.004),INK)
		cuts.append(s._points.size()/3)
		for i in 4:
			var h := (tall-0.064)/4
			s.block(_at(0.396*side,0.065+h*i,0),Vector3(0.047,h-0.014,0.638),0.006,plank)
		cuts.append(s._points.size()/3)
	for k in 3:
		s.block(_at((k-1)*0.273,tall,0),Vector3(0.265,0.05,0.718),0.009,BOARD if k==1 else plank)
		if k<2:
			cuts.append(s._points.size()/3)


func provisions(s: Shape) -> void:
	# 卸下一担菜，箩筐、扎口米袋和提水桶仍放在原货箱的方形占地里。
	_pail(s,_at(-0.457,0,0.403,-0.3),0.294)
	var sack := _at(-0.418,0,-0.352)
	s.sheet(func(u: float,v: float) -> Vector3:
		var a := TAU*u
		var r := (0.275+0.07*sin(v*PI*1.62)-0.15*smoothstep(0.61,0.85,v)+0.071*smoothstep(0.88,1,v))*(1+0.056*sin(7*a+v*5))
		return sack*Vector3(cos(a)*r,0.827*v+0.026*sin(a*5)*v,sin(a)*r),
		func(u: float, _v: float) -> Color: return _c("638183" if int(u*32) in [6,8] else "c9ad82",Shape.CANVAS),32,12)
	s.tube(sack*_at(0,0.673,0),0.103,0.095,0.052,BOARD,16)
	var basket := _at(0.373,0,0.344,0.25)
	_basket(s,basket,0.346,0.314,"e59f38",9)
	for i in 5:
		var r := 0.288+i*0.016
		s.lathe(basket*_at(0,0.029+0.057*i,0),PackedVector2Array([Vector2(r,0),Vector2(r+0.005,0.018)]),BOARD,18)
	var greens := _at(0.379,0,-0.41,-0.07)
	for i in 3:
		for side: float in [-1,1]:
			s.box(greens*_at(0,0.116*i,side*0.296),Vector3(0.69,0.093,0.033),BOARD)
			s.box(greens*_at(side*0.33,0.116*i,0),Vector3(0.033,0.093,0.59),BOARD)
	s.box(greens*_at(0,0.17,0),Vector3(0.62,0.055,0.57),BOARD)
	_greens(s,greens*_at(0,0.22,0),Vector2(0.45,0.36),11)


func _dew(s: Shape, lip: Vector3, r: float) -> void:
	var at := Transform3D(Basis.IDENTITY,lip)
	s.lathe(at,PackedVector2Array([Vector2(0,-2.1*r),Vector2(0.82*r,-1.74*r),Vector2(r,-1.19*r),
		Vector2(0.65*r,-0.38*r),Vector2(0.36*r,0.37*r)]),_c("9cc7cf",Shape.DEW),10,true)


func barge(s: Shape, shop: int) -> void:
	_hull(s, "543e32")
	# 船头的短缆绕在木桩上，尾端松垂，随船一起浮动。
	var post := _at(2.006 if shop != 1 else -2.006,0.47,0.105)
	s.tube(post,0.081,0.075,0.39,BOARD,12)
	s.tube(post*_at(0,0.36,0),0.104,0.103,0.047,INK,12)
	var prior := Vector3.ZERO
	for i in 43:
		var a := i*TAU/12.0
		var t := maxf(0.0,(i-36)/6.0)
		var p := post*Vector3(0.10*cos(a-0.27)*(1-t),0.298-i*0.0042-0.35*t*t,0.10*sin(a-0.27)+0.58*t)
		if i:
			s.stick(prior,p,0.022,_c("c49f6b",B),5)
		prior = p
	s.dressed(_at(0,0.15,0),Vector3(3.52,0.79,1.0),0.06,_c("705039",W))
	s.dressed(_at(0,0.94,0),Vector3(3.68,0.09,1.14),0.05,BOARD)
	var dye: String = ["446879","326b62","996247"][shop]
	# 磨坊斜檐，蒸铺弓篷，鲜奶铺只遮瓶箱，铜管留在外面。
	var span := 1.82 if shop == 2 else 4.02
	var offset := -1.03 if shop == 2 else 0.0
	var roof := func(u: float, v: float) -> Vector3:
		var y := 2.68 + 0.43*sin(v*PI) + 0.16*v + 0.075*cos(u*TAU)
		if shop == 0:
			y = 2.94 - 0.48*v - 0.09*sin(u*PI)
		elif shop == 2:
			y = 2.22 + 0.30*sin(u*PI) - 0.28*v
		var slack := sin(PI*clampf((u-0.06)/0.88,0,1))
		y -= slack*(0.062+0.021*cos(19*v))+0.017*sin(31*u+3*v)*sin(v*PI)
		return Vector3(offset+(u-0.5)*span, y, v*1.88-1.02)
	for u: float in [0.06, 0.94]:
		for v: float in [0.13,0.90]:
			var tip: Vector3 = roof.call(u,v)
			s.stick(Vector3(tip.x,0.33,tip.z),tip,0.042,BOARD,9)
			s.stick(tip-Vector3.UP*0.37,roof.call(lerpf(u,0.5,0.20),v)-Vector3.UP*0.04,0.026,BOARD)
		for i in 10:
			s.stick(roof.call(u,i*0.1),roof.call(u,(i+1)*0.1),0.029,BOARD)
	for v: float in [0.13,0.90]:
		for i in 8:
			s.stick(roof.call(i/8.0,v),roof.call((i+1)/8.0,v),0.033,BOARD)
	s.sheet(roof, func(u: float, v: float) -> Color:
		var tint := _c("e1cfaa" if v < 0.09 or v > 0.91 or int(u*30)%6 == 0 else dye,Shape.CANVAS)
		return tint.darkened(0.13) if v>0.93 else tint, 30,14)
	var panels := 5 if shop == 2 else 9
	for i in panels:
		var drop := 0.164 + (0.215 if i >= 6 else 0.0) + 0.031*cos(3.7*i+shop)
		var hem := func(u: float, v: float) -> Vector3:
			var fold := 0.029*sin(u*TAU+i*2.1)+0.014*sin(u*TAU*2.0+v*1.2)
			return roof.call((i+u*0.983)/panels,1.0)+Vector3(0.012*v*sin(i),-v*(drop+0.054*sin(u*PI)),fold*v)
		s.sheet(hem,func(_u: float,v: float) -> Color:
			return _c("d6c7a9" if v>0.8 else dye,Shape.CANVAS).darkened(0.16*v*v),8,5)
		for j in 6:
			s.stick(hem.call(j/6.0,1.0),hem.call((j+1)/6.0,1.0),0.006,_c("aa9773",Shape.CANVAS),4)
		if i == [3,2,3][shop] or (shop == 1 and i == 6):
			_dew(s,hem.call(0.5,1.0),0.014 if shop==0 else 0.011)
	if shop != 2:
		var hook: Vector3 = roof.call(0.94,0.90)
		var arm := hook + Vector3(-0.24, -0.10, 0.46)
		s.stick(hook,arm,0.027,BOARD)
		_lantern(s, Transform3D(Basis.IDENTITY,arm-Vector3.UP*0.58),0.21,"ffad49")
		s.stick(arm,arm-Vector3.UP*0.30,0.013,INK)
	match shop:
		0: _mill(s)
		1:
			_steamer(s,_at(-1.17,1.03,0),0.43,6,true)
			_steamer(s,_at(-0.27,1.03,0.08),0.40,4,false)
			_steamer(s,_at(0.47,1.03,-0.10),0.29,3,true)
			for k in 6:
				var tier := _at(-1.17,1.059+k*0.165,0)
				s.lathe(tier,PackedVector2Array([Vector2(0.434,0),Vector2(0.436,0.026)]),_c("987148",B),20)
				for j in 3:
					var clasp := tier*_at(0,0,0,j*1.86+0.45+0.23*(k%2))*_at(0,0,0.435)
					s.box(clasp,Vector3(0.047,0.081,0.014),_c("876444",W))
			_dough(s,_at(1.27,1.03,0).scaled_local(Vector3(0.68,1,1)))
		2: _milk(s)
