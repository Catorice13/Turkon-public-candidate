extends RefCounted
## Reuse the same filled circle for every HUD pip instead of triangulating on redraw.
const SIDES := 64
static var _disk: ArrayMesh


static func draw(canvas: CanvasItem, at: Vector2, radius: float, ink: Color) -> void:
	if _disk == null:
		var vertices := PackedVector2Array([Vector2.ZERO])
		var indices := PackedInt32Array()
		for i in SIDES:
			vertices.append(Vector2.from_angle(TAU*i/SIDES))
			indices.append_array([0,i+1,(i+1)%SIDES+1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = indices
		_disk = ArrayMesh.new()
		_disk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	canvas.draw_mesh(_disk,null,Transform2D(Vector2.RIGHT*radius,Vector2.DOWN*radius,at),ink)
