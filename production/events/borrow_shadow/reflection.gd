extends CanvasLayer
const World = preload("encounter.gd")
const Double = preload("double.gd")
const Quay = preload("../../rewards/morning_scale/quay.gd")
const S = Quay.Shape
const P = Quay.Props
const Models = Quay.Models
const Weather = Quay.Weather
const WATER = preload("tide.gdshader")
const SEAM = preload("seam.gdshader")
const SLATE := Color("22454b",S.STONE)
const PORCELAIN := Color("c7ddc8",S.GLAZE)
const HEIGHT := 5.63
var viewport := SubViewport.new()
var sheet := TextureRect.new()
var lens := Camera3D.new()
var ink := Double.new()
var inks: Array[Double] = []
var bank := Node3D.new()
var tide := ShaderMaterial.new()
var join := ShaderMaterial.new()
var prizes: Array[MeshInstance3D] = []
var _panels: Array[Array] = []
var _feet := PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var height := HEIGHT
var width := 15.5


static func chest_lid() -> ArrayMesh:
	var s := S.new()
	s.dressed(P._at(0,0,0.42),Vector3(1.2,0.235,0.84),0.076,P._c("ad6330",S.WOOD))
	var inside := Transform3D(Basis(Vector3.RIGHT,PI),Vector3(0,0.005,0.42))
	s.dressed(inside,Vector3(1.196,0.025,0.83),0.024,P.BARK)
	s.dressed(inside.translated_local(Vector3.UP*0.024),Vector3(1.056,0.009,0.698),0.038,P.GOLD)
	s.dressed(inside.translated_local(Vector3.UP*0.033),Vector3(1.017,0.006,0.658),0.035,P._c("713326",S.WOOD))
	for i in 10:
		var petal := func(u: float,v: float) -> Vector3:
			var p := Vector3(0.056+v*0.207,0.041,(0.5-u)*0.094*sin(PI*v))
			return inside*p.rotated(Vector3.UP,i*TAU/10.0+v*0.42)
		s.sheet(petal,func(_u,_v): return P.HEMP,2,6,false)
	s.ball(inside*(Vector3.UP*0.04),0.046,P.GOLD)
	for d: float in [-1,1]:
		s.dressed(P._at(d*0.42,0,0.42),Vector3(0.096,0.245,0.85),0.026,P.GOLD)
		s.stick(Vector3(d*0.42-0.098,0,0),Vector3(d*0.42+0.098,0,0),0.041,P.GOLD)
		for z: float in [0.09,0.75]:
			s.ball(Vector3(d*0.42,0.25,z),0.024,P.HEMP)
	s.dressed(P._at(0,-0.081,0.853),Vector3(0.205,0.222,0.061),0.024,P.GOLD)
	s.ball(Vector3(0,0.042,0.894),0.052,P.JADE)
	return s.mesh()


static func chest_body() -> ArrayMesh:
	var s := S.new()
	P.new()._chest(s)
	s.dressed(P._at(0,0.5,0),Vector3(1.016,0.009,0.667),0.01,P._c("3f2721",S.WOOD))
	for d: float in [-1,1]:
		s.dressed(P._at(d*0.42,0.432,-0.409),Vector3(0.12,0.123,0.061),0.015,P.GOLD)
	return s.mesh()


static func lacquer(box: MeshInstance3D, lid: MeshInstance3D, slots: Array) -> Array:
	var panels := []
	for i in 2:
		var top := S.new()
		var face := S.new()
		var dye := Models.paint(World.Twin.PAINT[slots[i%slots.size()]],0.43,0.12)
		var x := (i-0.5)*0.36
		top.dressed(P._at(x,0.235,0.42),Vector3(0.345,0.012,0.72),0.023,Color.WHITE)
		top.dressed(P._at(x,0.008,0.838),Vector3(0.345,0.16,0.014),0.008,Color.WHITE)
		face.dressed(P._at(x,0.156,0.399),Vector3(0.345,0.33,0.014),0.008,Color.WHITE)
		lid.add_child(Models.part(top.mesh(),dye))
		box.add_child(Models.part(face.mesh(),dye))
		panels.append(dye)
	return panels


func build(w: World, actors: Array[Double.Actor], finish: Material) -> void:
	if actors.size() > 1:
		height = 7.25
		width = 23.1
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	add_child(viewport)
	viewport.add_child(lens)
	viewport.add_child(bank)
	bank.rotation.y = World.PartyFrame.YAW
	var light := DirectionalLight3D.new()
	bank.add_child(light)
	light.rotation = Vector3(-1.04,0.61,0.0)
	light.light_color = Color("ffefc6")
	light.light_energy = 1.78
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4d2dc")
	env.ambient_light_energy = 0.83
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	env.ssao_enabled = true
	lens.environment = env
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.make_current()
	for actor in actors:
		var copy := ink if inks.is_empty() else Double.new()
		viewport.add_child(copy)
		copy.bind(actor)
		if actors.size() > 1:
			copy._paint.set_shader_parameter("dye",World.Twin.PAINT[actor.fighter.slot])
		inks.append(copy)
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.texture = viewport.get_texture()
	join.shader = SEAM
	join.set_shader_parameter("cloud",Weather.cloud())
	sheet.material = join
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.hide()
	_fit()
	get_viewport().size_changed.connect(_fit)
	_scenery(w,finish)


func _fit() -> void:
	var window := get_viewport().get_visible_rect().size
	viewport.size = Vector2i(maxi(2,roundi(window.x)),maxi(2,roundi(window.y*0.5)))
	lens.size = maxf(height,width*viewport.size.y/float(viewport.size.x))


func _scenery(w: World, finish: Material) -> void:
	var water := PlaneMesh.new()
	water.size = Vector2(120,60)
	tide.shader = WATER
	tide.set_shader_parameter("cloud",Weather.cloud())
	tide.set_shader_parameter("extent",w.extent)
	tide.set_shader_parameter("count",w.fighters.size())
	bank.add_child(Models.part(water,tide,Vector3.DOWN*0.012))
	var s := S.new()
	for y in w.map.size():
		for x in w.map[y].length():
			if w.map[y][x] != "#":
				continue
			var p := w.tile(Vector2i(x,y))
			var at := P._at(p.x,-0.05,-p.y)
			s.dressed(at,Vector3(1.235,0.44,1.24),0.089,SLATE)
			s.dressed(at.translated_local(Vector3.UP*0.384),Vector3(1.24,0.08,1.25),0.052,P.GOLD)
			s.dressed(at.translated_local(Vector3.UP*0.45),Vector3(1.211,0.109,1.21),0.057,PORCELAIN)
			for k in 4:
				var r := at.translated_local(Vector3(0,0.553,(k-1.5)*0.245))
				var roof := P._c("3b6867" if k%2 else "355863",S.GLAZE)
				var tile := func(u: float,v: float) -> Vector3:
					var x_pos := (u-0.5)*1.17
					return r*Vector3(x_pos,0.03+0.34*pow(x_pos,4)+0.061*sin(v*PI),0.25*(v-0.5))
				s.sheet(tile,func(_u,_v): return roof,6,4,true)
				for d: float in [-1,1]:
					s.stick(r*Vector3(d*0.54,0.07,-0.13),r*Vector3(d*0.54,0.07,0.13),0.033,SLATE)
			if (x+3*y)%5 == 1:
				s.tube(at.translated_local(Vector3.UP*0.625),0.18,0.141,0.068,P.GOLD,8)
				s.ball(at*Vector3(0,0.716,0),0.109,PORCELAIN)
	var h := w.extent
	for d: float in [-1,1]:
		s.dressed(P._at(0,-0.04,d*(h.y+0.03)),Vector3(h.x*2+0.18,0.13,0.095),0.024,P.TAR)
		s.dressed(P._at(d*(h.x+0.035),-0.04,0),Vector3(0.13,0.14,h.y*2+0.1),0.022,P.TAR)
		for j in 5:
			var z := (j-2)*(h.y-0.2)*0.5
			var px := d*(h.x+0.165)
			s.tube(P._at(px,-0.09,z),0.158,0.13,0.51,SLATE,8)
			s.tube(P._at(px,0.42,z),0.18,0.17,0.073,P.GOLD,8)
			if j%2 == 0:
				P._lantern(s,P._at(px,0.49,z),0.181,"ee8d3b")
		for i in 17:
			var pos := Vector3(d*(h.x+1.045+0.63*sin(7*i)),0.02,h.y*cos(2.39*i))
			var r := 0.17+0.115*sin(i*4.72)
			s.tube(Transform3D(Basis.IDENTITY,pos),r,r*1.05,0.036,P._c("4e9081" if i%2 else "74aa86",S.CLOTH),12)
			if i%6 == 3:
				for k in 6:
					s.ball(pos+Vector3.UP*0.085+Vector3.RIGHT.rotated(Vector3.UP,k*TAU/6)*0.102,0.098,P.MILK)
				s.ball(pos+Vector3.UP*0.146,0.07,P.GOLD)
	bank.add_child(Models.part(s.mesh(),finish))
	for i in w.teams.size():
		var prize := Models.part(chest_body(),finish)
		var lid := Models.part(chest_lid(),finish,Vector3(0,0.554,-0.42))
		prize.add_child(lid)
		if w.teams.size() > 1:
			_panels.append(lacquer(prize,lid,w.teams[i]))
		prizes.append(prize)
		bank.add_child(prize)


func present(w: World, actors: Array[Double.Actor], amount: float) -> void:
	sheet.visible = amount > 0
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if sheet.visible else SubViewport.UPDATE_DISABLED
	if not sheet.visible:
		return
	join.set_shader_parameter("split",amount)
	var pitch := deg_to_rad(34+amount*4)
	var target := Vector3.UP*0.70
	var opening := w.age/float(World.OPEN_TICKS) if w.phase == World.OPEN else 1.0
	var return_flow := w.age/float(World.FOLD_TICKS) if w.phase == World.FOLD else 0.0
	join.set_shader_parameter("opening",opening)
	join.set_shader_parameter("return_flow",return_flow)
	if opening < 1.0:
		# The incoming water overtakes the bank. Ease the bank back after it catches up.
		var lag := smoothstep(0.06,0.43,opening)*(1.0-smoothstep(0.46,0.83,opening))
		var recoil := smoothstep(0.70,0.83,opening)*(1.0-smoothstep(0.83,0.99,opening))
		target -= World.PartyFrame.ahead()*(lag*2.24-recoil*0.24)
	elif return_flow > 0.0:
		target -= World.PartyFrame.ahead()*3.55*smoothstep(0.23,0.89,return_flow)
	lens.position = target+20*(Vector3.UP*sin(pitch)-World.PartyFrame.ahead()*cos(pitch))
	lens.look_at(target)
	for i in inks.size():
		_feet[i] = w.reflection(i)
		inks[i].follow(actors[i],World.point(_feet[i]))
	tide.set_shader_parameter("bodies",_feet)
	var shrink := smoothstep(0,34,w.age) if w.phase == World.FOLD else 0.0
	for i in prizes.size():
		var end := w.tile(w.goals[i])
		var prize := prizes[i]
		var rise := 0.0
		if prizes.size() > 1 and w.winners[i] >= 0:
			var elapsed: int = w.ticks-w.marked_at[i]
			rise = smoothstep(0,23,elapsed)
			if elapsed <= 16:
				for j in 2:
					var panel: StandardMaterial3D = _panels[i][j]
					var dye: Color = World.Twin.PAINT[w.teams[i][j%w.teams[i].size()]]
					panel.albedo_color = dye.lerp(World.Twin.PAINT[w.winners[i]],smoothstep(0,16,elapsed))
		var lift := 1.82*rise-shrink*(3.1 if prizes.size() > 1 else 1.22)
		prize.position = Vector3(end.x,0.13+0.047*sin(w.ticks*0.058)+lift,-end.y)
		prize.rotation.y = -0.22+0.074*sin(w.ticks*0.034)
