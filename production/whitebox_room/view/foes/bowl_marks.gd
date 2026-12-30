extends "hop_marks.gd"
## 青团碗画在地上的提示：打水漂沿用落点圈和细环，撒芝麻的扇面和小青团共用 pour.gd。

const Pour = preload("pour.gd")

var pour := Pour.new()
var fan: MeshInstance3D:
	get:
		return pour.fan


func build() -> Array[MeshInstance3D]:
	var out := super()
	out.append(pour.build())
	return out


func show_off() -> void:
	for node: MeshInstance3D in [spot, halo]:
		node.show()
		node.transform = Transform3D(Basis.from_scale(Vector3(2, 1, 2)), Vector3.UP * 0.04)
	pour.show_off()


func present(foe: Foe, hops: Array) -> void:
	_hop(foe, hops)
	pour.present(foe)
	_here = foe.global_position
