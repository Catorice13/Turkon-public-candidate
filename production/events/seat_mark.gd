extends RefCounted
const Shape = preload("../morning_room/view/shape.gd")
const Models = preload("../whitebox_room/view/models.gd")
const PAINT := [Color("da3827"),Color("1161cc"),Color("e59910"),Color("8433ae")]


static func make(slot: int) -> MeshInstance3D:
	var stamp := Shape.new()
	var stroke := func(u: float,v: float) -> Vector3:
		var r := 0.37+0.13*v*sin(PI*u)+0.019*sin(18*u)
		return Vector3.RIGHT.rotated(Vector3.UP,u*TAU)*r
	stamp.sheet(stroke,func(_u,_v): return Color.WHITE,40,2)
	var mark := Models.part(stamp.mesh(),Models.paint(PAINT[slot],0.6,0.39))
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mark
