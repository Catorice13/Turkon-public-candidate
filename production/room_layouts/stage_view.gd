extends "seating_view.gd"
## Low exhibition stages. All ornament stays inside the walk-around footprint.
var jade := Coat.paint(Color("12495c"),.23)
var pearl := Coat.lamp(Color("ffe5ad"),1.04)
var reels: Array[MeshInstance3D] = []
var axles: Array[Transform3D] = []
var zeppelin: MeshInstance3D
var projection: Transform3D


func _raise(i: int) -> void:
	super._raise(i)
	if i>=world.plan.rooms.size() or not world.sheet.fittings[i] is Hall:
		return
	var f: Hall = world.sheet.fittings[i]
	var root := pieces[i]
	if f.variant==Hall.CINEMA:
		var screen := Forge.new()
		var at := pos(f.center.x,0,f.center.y,f.axis)*pos(Hall.HUB.x,0,Hall.HUB.y)
		_cinema(root,screen,at)
		_put(root,"Hall_Cinema",screen,_solid,true)
	for j in f.props.size():
		var p := f.props[j]
		var at := pos(p.at.x,0,p.at.y,p.turn)
		var s := Forge.new()
		match p.def.look:
			&"moon_stage":
				_plinth(s,at,p.def.size,jade,lit)
				_moon(s,at)
				_glow(root,at*Vector3(-.58,2.28,.54),Color("ffd197"),1.62,3.58)
				_glow(root,at*Vector3(2.52,1.24,.82),Color("6cfff2"),.92,3.36)
			&"tea_stage":
				_plinth(s,at,p.def.size,velvet if j==0 else cherry,warm_bulb)
				_teatime(s,at,j==0,f.edition)
				_glow(root,at*Vector3(0,1.77,.93),Color("ffce91"),1.21,3.16)
			_: continue
		_put(root,"Hall_"+String(p.def.look)+str(j),s,_solid,true)


func _plinth(s: Forge,at: Transform3D,size: Vector3,color: Coat,light: Coat) -> void:
	var w := size.x
	var d := size.z
	s.box(at,Vector3(w-.21,.17,d-.21),Coat.stone,.053)
	s.box(at*pos(0,.128,0),Vector3(w-.075,.059,d-.075),light,.022)
	s.box(at*pos(0,.175,0),Vector3(w-.127,.421,d-.127),color,.047)
	var n := roundi(w/.23)
	for side: float in [-1,1]:
		for j in n:
			var x := (w-.204)*((j+.5)/n-.5)
			var rib := at*pos(x,.189,(d*.5-.07)*side)
			s.box(rib,Vector3(.191,.397,.108),color,.051)
			if j%4==1:
				s.box(rib,Vector3(.02,.401,.115),brass,.009)
	s.box(at*pos(0,.574,0),Vector3(w,.052,d),brass,.023)
	s.box(at*pos(0,.621,0),Vector3(w-.04,.124,d-.04),porcelain,.053)
	s.box(at*pos(0,.744,0),Vector3(w-.324,.011,d-.324),color,.005)


func _cloud(s: Forge,at: Transform3D,r: float,paint: Coat) -> void:
	var base := at.scaled_local(Vector3.ONE*r)
	s.ball(base,Vector3(1.04,.197,.316),paint)
	for j in 3:
		s.ball(base*pos((j-1)*.494,.154,0),Vector3(.38,.309 if j!=1 else .578,.312),paint)
	s.box(base*pos(.29,-.059,.295),Vector3(1.78,.061,.056),brass,.025)


func _moon(s: Forge,at: Transform3D) -> void:
	var sky := at*pos(-.28,2.28,-.71)
	var panel := sky.rotated_local(Vector3.RIGHT,PI*.5)
	s.tube(panel,1.692,1.692,.105,brass,72,.029)
	s.tube(panel*pos(0,.103,0),1.624,1.624,.043,jade,72,.019)
	for side: float in [-1,1]:
		for j in 9:
			var x := (1.38+.272*j)*side
			var h := 2.62-.216*j+.23*sin(j*.84+side)
			var fin := at*pos(x,.755,-.936+.029*j,side*.36)
			s.box(fin,Vector3(.283,h,.146),teal if j%2 else jade,.06)
			s.box(fin*pos(0,.04,.071),Vector3(.029,h-.071,.022),brass,.009)
			s.ball(fin*pos(0,h,0),Vector3.ONE*.05,warm_bulb,8)
	# A tilted paper shade with brass returns, open to the right.
	var shade := (sky*pos(-.04,0,.319)).rotated_local(Vector3.FORWARD,.46)
	var last: Array[Vector3] = []
	for k in 49:
		var a := (k/48.0-.5)*PI
		var row: Array[Vector3] = []
		for x: float in [.15-1.42*cos(a),.15-.732*cos(a)]:
			row.append(shade*Vector3(x,1.361*sin(a),0))
			row.append(shade*Vector3(x,1.361*sin(a),-.133))
		if k>0:
			var normal := shade.basis*Vector3(-cos(a),sin(a),0)
			var front := [last[0],row[0],row[2],last[2]]
			if k==1 or k==48:
				front.remove_at(3 if k==1 else 2)
			s.face(front,shade.basis.z,pearl)
			s.face([last[0],last[1],row[1],row[0]],normal,brass)
			s.face([last[2],row[2],row[3],last[3]],-normal,brass)
			if k%4==0 and k<48:
				s.bar(row[0],row[2],Vector2(.012,.012),brass)
		last = row
	for j in 5:
		var star := sky*pos(.52+.628*sin(2.44*j),.98-.438*j,.263)
		for angle: float in [0,PI*.5]:
			var spoke := star.rotated_local(Vector3.FORWARD,angle)
			s.ball(spoke,Vector3(.042,.179-.014*j,.032),warm_bulb,8)
	for side: float in [-1,1]:
		_cloud(s,at*pos(side*2.47,1.011,-.114),1.15,frost)
		_cloud(s,at*pos(side*1.465,.942,.242),.821,cream)
		for j in 3:
			var tray := at*pos(side*(2.52+j*.508),.755,.706-.113*j)
			s.tube(tray,.248,.221,.108+j*.091,brass,18,.017)
			_mooncake(s,tray*pos(0,.108+j*.091,0))
	s.box(at*pos(0,.756,.59),Vector3(1.91,.32,.872),teal,.059)
	for k in 3:
		_mooncake(s,at*pos((k-1)*.576,1.076,.604).scaled_local(Vector3.ONE*1.36))
	s.words("纸 月",.206,at*pos(0,.92,1.038),cream,brass,.018)


func _mooncake(s: Forge,at: Transform3D) -> void:
	s.tube(at,.179,.208,.048,porcelain,16,.011)
	s.tube(at*pos(0,.047,0),.156,.156,.129,biscuit,16,.018)
	for k in 12:
		var rim := at*pos(0,.052,0,k*TAU/12)
		s.tube(rim*pos(0,0,.143),.031,.033,.117,biscuit,8,.014)
		if k%2==0:
			s.ball(rim*pos(0,.177,.075),Vector3(.028,.012,.044),honey,8)


func _handle(s: Forge,at: Transform3D,rx: float,ry: float,thick: float,coat: Coat) -> void:
	var prior: Array[Vector3] = []
	for i in 25:
		var a := i*PI/24
		var center := at*Vector3(rx*sin(a),-ry*cos(a),0)
		var normal := (at.basis*Vector3(sin(a)/rx,-cos(a)/ry,0)).normalized()
		var ring: Array[Vector3] = []
		for j in 10:
			var dir := normal*cos(j*TAU/10)+at.basis.z*sin(j*TAU/10)
			ring.append(center+dir*thick*.5)
		if i>0:
			for j in 10:
				s.face([prior[j-1],prior[j],ring[j],ring[j-1]],ring[j]-center,coat)
		prior = ring


func _teatime(s: Forge,at: Transform3D,pot: bool,edition: int) -> void:
	var center := at*pos(0,.755,-.168)
	s.tube(center,1.019,.969,.182,cream,36,.041)
	s.tube(center*pos(0,.152,0),.988,.988,.043,brass,36,.014)
	var top := center*pos(0,.195,0)
	if pot:
		s.lathe(top,PackedVector2Array([Vector2(.479,0),Vector2(.49,.114),Vector2(.76,.281),
			Vector2(.823,.514),Vector2(.798,.768),Vector2(.644,.947),Vector2(.41,1.077)]),frost,36)
		for h: float in [.097,.583,1.063]:
			var r := .83 if h==.583 else (.458 if h>1 else .513)
			s.tube(top*pos(0,h,0),r,r,.039,brass,36,.012)
		s.ball(top*pos(0,1.098,0),Vector3(.451,.166,.451),porcelain,28)
		s.tube(top*pos(0,1.218,0),.061,.094,.131,brass,16)
		s.ball(top*pos(0,1.385,0),Vector3(.136,.092,.136),velvet)
		_handle(s,top*pos(.415,.625,0),.877,.431,.117,brass)
		var spout := top*pos(-.624,.465,0).rotated_local(Vector3.BACK,.968)
		s.lathe(spout,PackedVector2Array([Vector2(.275,0),Vector2(.144,.509),
			Vector2(.119,.78),Vector2(.163,.947),Vector2(.099,.947),Vector2(.075,.703)]),porcelain)
		s.lathe(spout*pos(0,.894,0),PackedVector2Array([Vector2(.157,0),Vector2(.169,.038)]),brass)
		for j in 12:
			var bloom := top*pos(0,.346,0,j*TAU/12)
			for k in 2:
				var sprig := (bloom*pos(0,0,.812)).rotated_local(Vector3.FORWARD,.539*(2*k-1))
				s.ball(sprig,Vector3(.046,.122,.027),teal,10)
	else:
		s.tube(top,.053,.046,1.758,brass,14)
		for tier in 3:
			var r := .914-.176*tier
			var shelf := top*pos(0,tier*.549,0)
			s.tube(shelf,r-.104,r,.094,porcelain,32,.019)
			s.tube(shelf*pos(0,.064,0),r,r,.024,brass,32)
			var n := 9-tier*2
			for k in n:
				var item := shelf*pos(0,0,0,k*TAU/n)*pos(0,.094,r-.244)
				if tier==2:
					_berry(s,item,.164,true)
				elif tier==1:
					_croissant(s,item.scaled_local(Vector3.ONE*.691))
				else:
					var icing: Coat = [frost,rose,honey][(k+edition)%3]
					s.tube(item,.16,.164,.178,biscuit,12,.019)
					s.ball(item*pos(0,.175,0),Vector3(.176,.109,.176),icing,12)
					_berry(s,item*pos(0,.249,0),.063)
		for side: float in [-1,1]:
			_handle(s,top*pos(0,1.958,0),side*.219,.234,.039,brass)
	for side: float in [-1,1]:
		_cloud(s,at*pos(side*1.378,.918,-.703),.671,porcelain)
		for j in 2:
			var cup := at*pos(side*(1.255+.531*j),.755,.625-.382*j,side*.317)
			s.tube(cup,.221,.266,.051,porcelain,20,.011)
			s.tube(cup*pos(0,.047,0),.104,.205,.244,porcelain_blue if pot else velvet,20,.027)
			s.tube(cup*pos(0,.277,0),.21,.213,.026,brass,20)
			s.tube(cup*pos(0,.301,0),.182,.182,.006,caramel,20)
			_handle(s,cup*pos(side*.147,.189,0),side*.138,.086,.028,brass)


func _cinema(root: Node3D,s: Forge,at: Transform3D) -> void:
	var dusk := Coat.lamp(Color("da6740"),.55)
	var mulberry := Coat.paint(Color("662b46"),.56)
	var pulp := Coat.lamp(Color("ffab45"),.88)
	for k in Hall.SLICES:
		var a := at*pos(0,0,0,Hall.angle(k))
		var b := at*pos(0,0,0,Hall.angle(k+1))
		var r := Hall.RADIUS
		var dir := (a.basis.z+b.basis.z).normalized()
		for j in 2:
			var h := .587+.224*j
			var d := r-.816*j
			var u := a*Vector3(0,h,d)
			var v := b*Vector3(0,h,d)
			var base := 0.0 if j==0 else .587
			s.face([u,v,at*Vector3(0,h,0)],Vector3.UP,cocoa if j==0 else mulberry)
			s.face([u,v,b*Vector3(0,base,d),a*Vector3(0,base,d)],dir,mulberry if j==0 else cocoa)
			for drop: float in [.037,.178]:
				s.bar(u-Vector3.UP*drop,v-Vector3.UP*drop,Vector2(.039,.039),brass if drop<.1 else warm_bulb)
			if k==0 or k==Hall.SLICES-1:
				var side := a if k==0 else b
				var edge := side*Vector3(0,h,d)
				s.face([at*Vector3(0,h,0),edge,side*Vector3(0,base,d),at*Vector3(0,base,0)],
					side.basis.x*(-1 if k==0 else 1),wine)
				s.bar(at*Vector3(0,h,0),edge,Vector2(.051,.051),brass)
			if j==0:
				for t: float in [.25,.75]:
					s.ball(Transform3D(at.basis,u.lerp(v,t)-Vector3.UP*.371),Vector3.ONE*.054,warm_bulb,8)
	var picture := at*pos(0,.811,2.072)
	s.box(picture,Vector3(5.318,2.451,.273),cocoa,.087)
	s.box(picture*pos(0,.087,.136),Vector3(5.169,2.271,.063),brass,.028)
	s.box(picture*pos(0,.147,.183),Vector3(5.031,2.133,.053),dusk,.024)
	# The sunset is also a slice of orange.
	var fruit := (picture*pos(-.376,1.16,.239)).rotated_local(Vector3.RIGHT,PI*.5)
	s.tube(fruit,.903,.903,.027,pearl,48)
	for k in 10:
		var wedge := fruit*pos(0,.029,0,k*TAU/10+.094)
		for j in 6:
			var a := wedge*pos(0,0,0,j*.095)
			var b := wedge*pos(0,0,0,(j+1)*.095)
			s.face([a*Vector3(0,0,.089),b*Vector3(0,0,.089),b*Vector3(0,0,.825),a*Vector3(0,0,.825)],
				fruit.basis.y,pulp)
	_movie(root,s,picture)
	for j in 3:
		var fill: Coat = [caramel,cocoa,ink][j]
		for k in 36:
			var points := []
			for i: int in [k,k+1]:
				var x := (i-18)*.139
				var h := .951-.264*j+.18*sin(x*1.616+2*j)+.16*absf(x)
				points.append(picture*Vector3(x,h,.281+.028*j))
				points.append(picture*Vector3(x,.15,.281+.028*j))
			s.face([points[0],points[1],points[3],points[2]],at.basis.z,fill)
	for side: float in [-1,1]:
		for j in 5:
			var roll := picture*pos(side*(2.18+.153*j),0,.411-.058*j)
			s.tube(roll,.159,.123,2.314-.093*j,mulberry if j%2==0 else cherry,14)
			s.tube(roll*pos(0,1.002,0),.153,.151,.071,brass,12)
		var box := at*pos(side*2.21,.811,3.047)
		s.box(box,Vector3(.844,.604,.494),ink,.048)
		for j in 5:
			s.box(box*pos(0,.104+.087*j,.248),Vector3(.632,.043,.031),Coat.rubber,.011)
		_glow(root,at*Vector3(side*1.807,1.36,3.896),Color("ff974e"),1.22,3.56)
	for j in 23:
		s.ball(picture*pos((j-11)*.229,2.394,.164),Vector3.ONE*.054,warm_bulb,10)
	_projector(root,s,at*pos(.63,.811,3.758,-.114))


func _movie(root: Node3D,s: Forge,at: Transform3D) -> void:
	for j in 4:
		var bank := at*pos([-1.73,1.18,1.742,-1.43][j],[1.73,1.311,1.976,1.204][j],.249)
		s.ball(bank,Vector3(.318,.022,.008),pearl,10)
		s.ball(bank*pos(.091,.044,0),Vector3(.121,.056,.008),pearl,10)
	var craft := Forge.new()
	craft.ball(pos(0,0,0),Vector3(.296,.109,.009),ink,22)
	craft.ball(pos(.047,.027,.008),Vector3(.192,.036,.004),cocoa,14)
	for side: float in [-1,1]:
		craft.box(pos(-.251,.019*side,0).rotated_local(Vector3.BACK,.421*side),Vector3(.086,.119,.013),ink)
		craft.box(pos(side*.071,-.153,0),Vector3(.018,.094,.012),ink)
	craft.box(pos(.019,-.184,0),Vector3(.198,.063,.018),ink,.008)
	for j in 3:
		craft.box(pos(j*.044-.034,-.167,.009),Vector3(.025,.021,.005),warm_bulb)
	projection = at*pos(0,1.604,.266)
	zeppelin = _hang(root,craft.mesh(),_solid,projection,false)
	zeppelin.name = "Hall_Airship"


func _projector(root: Node3D,s: Forge,at: Transform3D) -> void:
	s.box(at,Vector3(1.01,.479,.532),Coat.wood,.047)
	s.box(at*pos(0,.434,0),Vector3(1.035,.056,.558),brass,.024)
	s.box(at*pos(0,.488,0),Vector3(.814,.511,.432),ink,.059)
	for j in 7:
		s.box(at*pos(-.292+.049*j,.604,.214),Vector3(.019,.187,.016),Coat.dark_steel)
	for j in 2:
		s.tube((at*pos(.167+.113*j,.676,.214)).rotated_local(Vector3.RIGHT,PI*.5),.04,.038,.029,brass,12)
	s.tube((at*pos(-.342,.723,0)).rotated_local(Vector3.BACK,PI*.5),.122,.17,.428,brass,18)
	var spool := Forge.new()
	spool.tube(Transform3D.IDENTITY,.259,.259,.099,Coat.dark_steel,24)
	spool.tube(pos(0,.097,0),.267,.267,.023,brass,24)
	spool.tube(pos(0,.117,0),.074,.056,.033,Coat.steel,12)
	for k in 6:
		spool.tube(pos(0,.119,0,k*TAU/6)*pos(0,0,.166),.067,.067,.009,ink,12)
	var mesh := spool.mesh()
	for side: float in [-1,1]:
		var axle := (at*pos(side*.303,1.192,.146)).rotated_local(Vector3.RIGHT,PI*.5)
		axles.append(axle)
		var node := _hang(root,mesh,_solid,axle)
		node.name = "Hall_Reel"+str(reels.size())
		reels.append(node)


func present(session: Session,delta: float) -> void:
	super.present(session,delta)
	for j in reels.size():
		reels[j].transform = axles[j].rotated_local(Vector3.UP,ground.clock*(.76+.18*j))
	if is_instance_valid(zeppelin):
		var t: float = ground.clock*.294+.418
		var turn := clampf(cos(t)*3.8,-1,1)
		zeppelin.transform = projection*pos(1.68*sin(t),.161*sin(2*t),0).scaled_local(Vector3(.51+.49*absf(turn),1,1))
