extends Control
const Reach=preload('res://reach.gd')
var arena
func _draw():
	if arena and arena.edges_on:
		for target in arena.targets:
			if arena.targetable(target) and arena.enemy_hints[target].windup():
				draw_offscreen_warning(target.global_position + Vector3.UP * .42)
	if not arena or not arena.look_mode or arena.state in ['Dodge','Hit Reaction'] or not arena.guide_on:return
	var attack:String=arena.style if arena.style!='idle' else str(arena.BASE[arena.cursor%4])
	var thrust:=attack in ['thrust','double'];var heavy:=attack=='heavy'
	var axis:Vector3=arena.shot_dir if arena.style!='idle' else arena.preview_axis
	var start:Vector3=arena.hero.position+Vector3.UP*.035;var side:=axis.cross(Vector3.UP)
	var camera:Camera3D=arena.camera;var outline:=PackedVector2Array()
	var lo:=Reach.minimum(thrust);var hi:=Reach.reach(thrust,heavy)
	for signum in [1.,-1.]:
		for j in range(31):
			var u:=j/30. if signum>0 else 1.-j/30.
			var f:=lerpf(lo,hi,u)
			outline.append(camera.unproject_position(start+axis*f+side*Reach.width(f,thrust,heavy)*float(signum)))
	outline.append(outline[0]);draw_polyline(outline,Color('#304f5168'),1.4,true)
	var tip:=camera.unproject_position(start+axis*hi);var tail:=camera.unproject_position(start+axis*(hi-.21))
	draw_line(tail,tip,Color('#293c3adb'),2.3,true)
	for s in [-1.,1.]:draw_line(tip,camera.unproject_position(start+axis*(hi-.10)+side*.065*float(s)),Color('#293c3adb'),2.1,true)
	if is_instance_valid(arena.hovered) and arena.hovered.visible:
		var t:CharacterBody3D=arena.hovered
		var inside:bool=Reach.contains(t.position-arena.hero.position,axis,thrust,heavy) and arena.hover_clear
		var c:=camera.unproject_position(t.position+Vector3.UP*.04)
		draw_arc(c,5.,0,TAU,20,Color('#254c46') if inside else Color('#887969'),2.,true)
		if inside:draw_circle(c,2.,Color('#34534b'))

# Keep danger readable even during a dodge, independently of the optional aim guide.
func draw_offscreen_warning(world: Vector3) -> void:
	var screen := get_viewport_rect()
	var projected: Vector2 = arena.camera.unproject_position(world)
	if screen.has_point(projected): return
	var center := screen.get_center()
	var delta := projected - center
	var margin := screen.size * .5 - Vector2.ONE * 20.
	var extent := maxf(absf(delta.x) / margin.x, absf(delta.y) / margin.y)
	var tip := center + delta / extent
	var heading := delta.normalized()
	var wing := heading.orthogonal() * 8.
	var base := tip - heading * 19.
	var shape := PackedVector2Array([tip, base + wing, tip - heading * 13., base - wing])
	draw_colored_polygon(shape, Color("c73529"))
	shape.append(tip)
	draw_polyline(shape, Color("fff7d5"), 1.6, true)
