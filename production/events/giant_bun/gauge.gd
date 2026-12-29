extends Control
## Diegetic hints are on the props. Only show vitals and markers during play.
const Encounter = preload("encounter.gd")
const Draw = Encounter.Draw
const HUD = preload("../../whitebox_room/view/hud.gd")
var world: Encounter
var camera: Camera3D


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _bar(p: Vector2, width: float, ratio: float, tint: Color) -> void:
	draw_rect(Rect2(p-Vector2(2,2), Vector2(width+4,10)),Color("162428c9"))
	draw_rect(Rect2(p,Vector2(width*clampf(ratio,0,1),6)),tint)


func _draw() -> void:
	var draw := world.draw
	if world.living().is_empty():
		draw_string(ThemeDB.fallback_font,Vector2(0,0.34*size.y),"全员倒下",HORIZONTAL_ALIGNMENT_CENTER,size.x,23,Color("562420"))
	elif draw.waiting() and world.fighters.size() > 1:
		_pool_marks()
	if draw.phase == Draw.FIGHT:
		for f in world.fighters:
			var w := minf(120,(size.x-56)/4-14)
			_bar(Vector2(26+f.slot*(w+14),size.y-32),w,f.hp/f.def.max_hp,HUD.COLORS[f.slot])
		for enemy in world.foes:
			if enemy is Encounter.Champion:
				_bar(Vector2(size.x*0.38,22),size.x*0.24,enemy.hp/enemy.def.max_hp,Color("e6583d"))
			elif enemy.hp < enemy.def.max_hp:
				_bar(camera.unproject_position(enemy.global_position+Vector3.UP*1.3)-Vector2(23,0),46,enemy.hp/enemy.def.max_hp,Color("e6583d"))
	if draw.phase == Draw.PRIZE and draw.age >= 24:
		var nearby := world.battle.nearest_fighter(world.drop)
		if nearby != null and nearby.global_position.distance_to(world.drop) <= Encounter.PICKUP:
			var p := camera.unproject_position(world.drop + Vector3.UP * 1.54)
			var points := PackedVector2Array([p-Vector2(7,0),p+Vector2(0,6),p+Vector2(7,0)])
			draw_polyline(points,Color("293536"),6.0,true)
			draw_polyline(points,Color("ffdf80"),2.5,true)


func _pool_marks() -> void:
	var party := world.living()
	var near := world.pool_center() - Encounter.PartyFrame.ahead()*Encounter.POOL_RADIUS
	var middle := camera.unproject_position(near) + Vector2.DOWN*15.0
	for i in party.size():
		var p := middle + Vector2.RIGHT*21.0*(i-(party.size()-1)*0.5)
		var lit := world.ready_in_pool(party[i])
		var diamond := PackedVector2Array([p+Vector2.UP*8,p+Vector2.RIGHT*8,p+Vector2.DOWN*8,p+Vector2.LEFT*8,p+Vector2.UP*8])
		draw_colored_polygon(diamond,Color("ffda79") if lit else Color("21444a"))
		draw_polyline(diamond,Color("6c4928") if lit else Color("ebf8dc"),1.6,true)
		if lit:
			draw_circle(p,2.6,Color("fff9d8"))
