extends "../morning_room/view/shape.gd"
## Hand drawn strokes in the plane of the quay, with bronze returns and a cut edge.
const GOLD := Color("efc481",.55)
const EDGE := Color("ffe6aa",.55)
const BRONZE := Color("785033",.55)
const KEEL := Color("bd7d44",.55)


func cast_sign() -> void:
	# T: curved bamboo canopy, binding, upright and a small hanging lamp.
	_pen([-2.32,.64,.018, -2.11,1.19,.19, -1.40,1.21,.22, -.99,.94,.013])
	_pen([-2.25,.64,.012, -2.05,.95,.067, -1.50,.99,.052, -1.13,.87,.009],KEEL)
	_pen([-1.58,1.01,.195, -1.63,.71,.184, -1.66,.01,.223, -1.79,-.045,.031],GOLD,.133)
	_pen([-1.78,-.04,.01, -1.72,.046,.105, -1.43,.04,.09, -1.36,.15,.012])
	stick(Vector3(-2.095,.772,.06),Vector3(-2.095,.36,.06),.013,GOLD)
	ball(Vector3(-2.095,.555,.079),.091,Color("ff8336",.2),16,12)
	for y: float in [.465,.642]:
		stick(Vector3(-2.149,y,.09),Vector3(-2.041,y,.09),.018,GOLD)
	# u
	_pen([-1.35,.59,.018, -1.23,.65,.116, -1.13,.72,.196, -1.17,.43,.142])
	_pen([-1.17,.43,.142, -1.25,-.065,.22, -.98,.043,.135, -.84,.274,.067])
	_pen([-.74,.667,.017, -.81,.62,.217, -.85,.31,.17, -.86,.14,.148])
	_pen([-.86,.14,.148, -.87,-.03,.166, -.72,.066,.09, -.64,.167,.013])
	# r
	_pen([-.655,.534,.021, -.39,.795,.21, -.506,.452,.19, -.56,.066,.132])
	_pen([-.52,.316,.055, -.42,.645,.085, -.10,.769,.234, -.19,.469,.043],GOLD,.127)
	# k
	_pen([-.14,.926,.018, .187,1.11,.192, .064,.704,.16, -.018,.06,.146])
	_pen([.015,.288,.028, .216,.347,.067, .485,.57,.211, .303,.671,.028])
	_pen([.133,.35,.141, .235,.25,.17, .269,-.075,.135, .535,.147,.021],GOLD,.126)
	# o
	_pen([.86,.642,.089, .57,.613,.143, .435,.062,.213, .765,.061,.082])
	_pen([.765,.061,.082, 1.061,.055,.13, 1.179,.656,.209, .86,.642,.089])
	# n
	_pen([1.127,.533,.02, 1.422,.823,.19, 1.281,.419,.172, 1.249,.075,.135])
	_pen([1.288,.278,.052, 1.398,.622,.087, 1.82,.847,.195, 1.693,.372,.148])
	_pen([1.693,.372,.148, 1.581,-.046,.208, 1.855,.112,.095, 2.111,.406,.014])
	# Sweeping gunwale, shaped hull, and one scull crossing the stern.
	_pen([-2.51,.216,.024, -2.04,-.267,.13, 1.45,-.256,.124, 2.466,.475,.024],GOLD,.123)
	_pen([-2.32,.049,.011, -1.557,-.817,.405, 1.704,-.638,.36, 2.36,.353,.017],KEEL,.096)
	_pen([-1.86,-.26,.009, -.88,-.665,.046, 1.325,-.622,.091, 2.12,.057,.015],GOLD,.128)
	_pen([-1.291,.26,.044, -1.498,.04,.042, -1.743,-.212,.06, -2.062,-.489,.054],EDGE,.163)
	_pen([-1.96,-.389,.026, -2.119,-.535,.157, -2.27,-.644,.162, -2.392,-.734,.056],GOLD,.163)


func _pen(c: Array,ink := GOLD,depth := .117) -> void:
	var a := Vector3(c[0],c[1],c[2])
	var b := Vector3(c[3],c[4],c[5])
	var d := Vector3(c[6],c[7],c[8])
	var e := Vector3(c[9],c[10],c[11])
	var last := PackedVector3Array()
	for i in 33:
		var u := i/32.
		var p := a.bezier_interpolate(b,d,e,u)
		var t := a.bezier_derivative(b,d,e,u)
		var axis := Vector3(-t.y,t.x,0).normalized()*p.z*.5
		var bevel := minf(.019,p.z*.2)
		var profile := PackedVector3Array()
		for pair: Vector2 in [Vector2(-1,-.018), Vector2(-1,depth-bevel), Vector2(-.7,depth),
				Vector2(0,depth+.004),Vector2(.7,depth),Vector2(1,depth-bevel),Vector2(1,-.018)]:
			profile.append(Vector3(p.x,p.y,pair.y)+axis*pair.x)
		if i>0:
			for j in 6:
				var tint := BRONZE if j==0 or j==5 else (ink if j==2 or j==3 else EDGE)
				quad(last[j],last[j+1],profile[j+1],profile[j],tint)
		if i==0 or i==32:
			var face := profile.duplicate()
			if i==32:
				face.reverse()
			quad(face[0],face[1],face[5],face[6],BRONZE)
			quad(face[1],face[2],face[4],face[5],ink)
		last=profile
