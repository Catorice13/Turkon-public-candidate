extends Node3D
## Local origin: sill centre. All moving panels retract into the back wall.
const Scenery = preload("scenery.gd")
const Forge = Scenery.Court.Forge
const Coat = Scenery.Court.Coat
const Models = Scenery.Models
var paint := ShaderMaterial.new()
var leaves: Array[Node3D]=[]
var arrows: Array[Node3D]=[]
var call: Node3D
var satin := Coat.new(Color("dbe0e6"),.37,.88)
var edge := Coat.new(Color("f7fafc"),.18,.73)
var smoke := Coat.new(Color("475057"),.33,.64)
var rubber := Coat.new(Color("11171c"),.49)
var tile := Coat.new(Color("b7b8ba"),.31)
var panel := Coat.new(Color("e0ded8"),.51)
var ice := Coat.strip(Color("e1f3ff"),2.75)
var lamp := Coat.strip(Color("fff5e1"),2.5)
var text := Coat.strip(Color("e2f4ff"),1.43)


static func at(x: float,y: float,z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(x,y,z))


func part(f: Forge) -> Node3D:
	var out := Models.part(f.mesh(),paint)
	add_child(out)
	return out


func _paving(river:Scenery) -> void:
	var floor_mesh := Forge.new()
	floor_mesh.box(at(0,-.19,0),Vector3(40,.17,24),smoke)
	for j in range(-5,9):
		for i in range(-10,11):
			floor_mesh.box(at(i*1.36,-.084,j*1.36+.68),Vector3(1.355,.084,1.355),tile,.004)
	var polish := ShaderMaterial.new()
	polish.shader=preload("porcelain.gdshader")
	polish.set_shader_parameter("mirror",river.weather.mirror.get_texture())
	polish.set_shader_parameter("mirror_zoom",Scenery.Mirror.ZOOM)
	var slab := Models.part(floor_mesh.mesh(),polish)
	slab.layers=Scenery.Mirror.REAL
	add_child(slab)


func build(river: Node3D,cinematic:=true) -> void:
	paint.shader=preload("silver.gdshader")
	paint.set_shader_parameter("car_space",global_transform.affine_inverse())
	if cinematic:
		_paving(river)
	var f := Forge.new()
	if cinematic:
		for x in [-3.51,-3.45,3.45,3.51]:
			f.box(at(x,.001,4.),Vector3(.023,.002,8.),smoke)
	# Deep reveal: the door is behind the architrave and ahead of the car.
	f.box(at(0,0,-2.08),Vector3(4.76,3.35,.14),smoke)
	for j in range(-3,4):
		f.box(at(j*.644,.12,-1.991),Vector3(.636,2.72,.055),satin,.008)
	f.box(at(0,.82,-1.88),Vector3(4.51,.068,.088),edge,.023)
	f.box(at(0,2.68,-1.84),Vector3(4.48,.094,.143),lamp)
	for s: float in [-1,1]:
		f.box(at(2.23*s,.0,-1.03),Vector3(.18,3.13,2.03),smoke)
		f.box(at(s*1.92,.033,-1.89),Vector3(.064,2.69,.07),lamp,.009)
		f.box(at(s*2.855,0,.21),Vector3(1.99,5.41,.23),panel,.052)
		f.box(at(s*2.064,0,.279),Vector3(.4,3.47,.37),smoke,.026)
		f.box(at(s*2.025,0,.35),Vector3(.31,3.43,.245),satin,.028)
		f.box(at(s*1.898,0,.478),Vector3(.031,2.975,.027),edge,.009)
		f.box(at(s*2.256,.074,.471),Vector3(.05,3.41,.024),ice,.007)
		f.box(at(s*2.916,.0,.35),Vector3(1.22,.139,.11),smoke,.012)
		f.box(at(s*2.923,.139,.35),Vector3(1.21,.026,.123),edge)
		f.box(at(s*3.622,0,.38),Vector3(.32,5.26,.4),smoke,.055)
		for i in 6:
			f.tube(at(s*(3.493+.053*i),0,.579),.023,.023,5.26,satin,12)
		f.box(at(s*3.829,0,.35),Vector3(.097,4.57,.36),lamp,.021)
		f.box(at(s*4.34,0,-.91),Vector3(1.01,4.79,2.37),panel,.082)
		f.tube(at(s*4.66,0,.219),.262,.262,4.67,panel,48)
		for j in [0.,.16,3.75]:
			f.tube(at(s*4.66,j,.219),.266,.266,.054,satin,48)
		_planter(f,s*4.21)
		var leaf := Forge.new()
		leaf.box(at(0,0,0),Vector3(1.903,3.08,.117),satin,.013)
		if s<0.:
			leaf.box(at(.948,0,-.074),Vector3(.075,3.08,.04),rubber)
		leaf.box(at(-s*.943,.015,.059),Vector3(.01,2.98,.009),smoke,.002)
		leaf.box(at(0,.018,.06),Vector3(1.876,.085,.006),smoke)
		_brand(leaf,s)
		leaves.append(part(leaf))
	f.box(at(0,2.956,.24),Vector3(4.47,.537,.41),satin,.027)
	f.box(at(0,3.493,.13),Vector3(7.12,2.,.404),panel,.018)
	f.box(at(0,3.56,.36),Vector3(7.13,.035,.054),smoke)
	f.box(at(0,3.65,.48),Vector3(10.01,.21,.78),panel,.064)
	f.box(at(0,3.652,.868),Vector3(9.87,.038,.02),lamp)
	f.box(at(0,2.962,.454),Vector3(3.74,.03,.063),lamp)
	for j in 6:
		f.box(at(0,.002,-.16+.07*j),Vector3(3.79,.011,.068),satin if j%2 else smoke)
	_controls(f)
	part(f)
	if cinematic:
		river._light(self,Vector3(.94,2.43,-.79),Color("ffefda"),2.44,1.86)
		river._light(self,Vector3(-1.34,2.87,1.23),Color("f4fbff"),3.28,1.46)
	else:
		river._glow(self,Vector3(-1.34,2.87,1.23),Color("f4fbff"),1.46,3.28)


func _planter(f: Forge,x: float) -> void:
	var bed := at(x,0,1.24)
	f.tube(bed,.31,.41,.63,panel,40,.049)
	f.tube(bed*at(0,.57,0),.41,.412,.028,satin,40)
	f.tube(bed*at(0,.628,0),.38,.38,.012,Coat.soil,36)
	for j in 30:
		var a := j*2.4+x
		var d := Vector3(sin(a),0,cos(a))
		var length := .86+.28*cos(j*1.71)
		f.leaf(bed*Vector3(0,.63,0)+d*.14,d*(.38+.165*sin(j*.97)),length,.188,.43+.52*cos(a*2.2),
			Coat.new(Color("315551").lightened(.103*sin(j))),Coat.new(Color("658766").lightened(.14*sin(a))))


func _controls(f: Forge) -> void:
	f.box(at(0,3.062,.457),Vector3(1.017,.328,.054),rubber,.025)
	f.words("1F",.247,at(.107,3.226,.493),text,smoke,.009)
	for j in 2:
		var direction := 1. if j else -1.
		var a := Forge.new()
		for k in 2:
			_chevron(a,Vector3(-.227,3.17+.087*k,.497),direction,.084,text)
		arrows.append(part(a))
	f.box(at(2.79,.714,.354),Vector3(.366,.956,.052),satin,.02)
	f.box(at(2.79,.734,.386),Vector3(.332,.908,.026),rubber,.012)
	for j in 2:
		var p := Vector3(2.79,.976+j*.34,.412)
		var axis := Transform3D(Basis(Vector3.RIGHT,PI*.5),p)
		f.tube(axis,.107,.107,.025,edge,36)
		f.tube(axis.translated(Vector3.BACK*.025),.086,.086,.009,smoke,36)
		_chevron(f,p+Vector3.BACK*.04,1. if j else -1.,.047,text)
		if j==1:
			var ring := Forge.new()
			ring.lathe(axis,PackedVector2Array([Vector2(.115,.031),Vector2(.094,.031)]),ice,48)
			call=part(ring)
	f.words("1",.832,at(2.79,2.417,.362),smoke,satin,.018)
	f.words("美食广场",.174,at(2.79,1.945,.362),smoke,satin,.017)


func _chevron(f: Forge,p: Vector3,d: float,w: float,coat: Coat) -> void:
	for s: float in [-1,1]:
		f.bar(p+Vector3(s*w,-d*w*.38,0),p+Vector3(0,d*w*.46,0),Vector2(.007,w*.33),coat)


func _brand(f: Forge,side: float) -> void:
	# Tur | kon. The lift's centre gap kerns the two halves of the wordmark.
	var strokes := [
		[[-.712,.124],[-.491,.124]],[[-.602,.124],[-.602,-.127]],
		[[-.442,.056],[-.442,-.081],[-.398,-.123],[-.329,-.123],[-.282,-.078],[-.282,.056]],
		[[-.282,-.078],[-.282,-.128]],[[-.207,-.125],[-.207,.056]],
		[[-.207,-.01],[-.143,.049],[-.054,.049]],
		[[.056,-.127],[.056,.145]],[[.216,.064],[.057,-.055]],[[.117,-.01],[.223,-.129]],
		[[.274,-.118],[.274,.047],[.444,.047],[.444,-.118],[.274,-.118]],
		[[.359,-.118],[.359,.047]],[[.521,-.127],[.521,.056]],
		[[.521,-.009],[.576,.049],[.647,.049],[.691,.005],[.691,-.127]]]
	for row in strokes:
		if row[0][0]*side<0:
			continue
		for j in range(1,row.size()):
			var p := Vector3(row[j-1][0]-side*.954,1.51+row[j-1][1],.068)
			var q := Vector3(row[j][0]-side*.954,1.51+row[j][1],.068)
			var w := .012 if row[0][0]==.359 else .032
			var v := p.direction_to(q)*w*.31
			f.bar(p-v,q+v,Vector2(.014,w),text,.002)
	if side>0:
		_chevron(f,Vector3(.359-.954,1.626,.068),1.,.052,text)
		_chevron(f,Vector3(.359-.954,1.321,.068),-1.,.052,text)


func move(t: float,gap: float,ascending: bool) -> void:
	paint.set_shader_parameter("night",smoothstep(4.16,4.85,t))
	for i in 2:
		leaves[i].position.x=(i*2-1)*(.954+gap)
		arrows[i].visible=i==int(ascending or t<=.01)
	call.visible=ascending and t>.01 and t<1.14
