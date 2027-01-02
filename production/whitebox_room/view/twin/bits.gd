extends "../toss.gd"
## 抛出去的玻璃碎瓣，抛法和 toss.gd 一样，换了画法。tone 0 是粉，1 是蓝。

const Petals = preload("petals.gd")
const BITS = preload("bits.gdshader")


func _init(count: int, dyes: Array[Color], heavy: float) -> void:
	super(_shard(), count, {"pale": dyes[0], "dark": dyes[1], "gravity": heavy, "spin": 5.0})
	material_override.shader = BITS
	material_override.render_priority = 4


## MultiMesh 的颜色会和网格自己的颜色相乘，所以哪一面改记在 UV2 上。
static func _shard() -> ArrayMesh:
	var from := Petals.single().surface_get_arrays(0)
	var ids := PackedVector2Array()
	for tone: Color in from[Mesh.ARRAY_COLOR]:
		ids.append(Vector2(tone.r, 0.0))
	from[Mesh.ARRAY_TEX_UV2] = ids
	from[Mesh.ARRAY_COLOR] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from)
	return out
