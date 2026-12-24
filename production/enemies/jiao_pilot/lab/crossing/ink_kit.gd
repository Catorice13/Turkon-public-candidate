extends RefCounted
## Keep the early market's vertex wash and normals. All cuts are in mesh-local
## metres and only affect copies of the index buffer in this study.

var parts := {}
var cuts := {}
var crowns: Array
var quay

func _init(source) -> void:
	quay = source
	for node in quay.stage.find_children("*", "MeshInstance3D", true, false):
		parts[node.name.get_slice("_", 2)] = node
	crowns = JSON.parse_string(FileAccess.get_file_as_string(quay.scenery_path + "crowns.json"))
	cut("Grove", "Willow", func(p): return p.x < -8.6)
	cut("Bridge", "Railing", func(p): return p.z > 1.46 and p.y > -.032)
	cut("Bridge", "Slab", func(p): return absf(p.x + 12.292) < .291 and p.y < .002 and p.y > -.311, true)
	cut("Gate", "Eaves", func(p): return p.y > 3.34)
	cut("Gate", "Frame", func(p): return p.y <= 3.34)


func cut(source: String, label: String, accept: Callable, entire_face := false) -> void:
	var arrays: Array = parts[source].mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var selected := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var centre := (vertices[indices[i]] + vertices[indices[i+1]] + vertices[indices[i+2]]) / 3.
		var keep: bool = accept.call(centre)
		if entire_face and keep:
			for j in 3:
				if not accept.call(vertices[indices[i+j]]): keep = false
		if keep:
			selected.append_array(indices.slice(i, i+3))
	assert(not selected.is_empty(), "Missing component: " + label)
	arrays[Mesh.ARRAY_INDEX] = selected
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cuts[label] = [mesh, parts[source].material_override]


func place(parent: Node3D, label: String, at := Vector3.ZERO, yaw := 0., size := Vector3.ONE) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	if cuts.has(label):
		piece.mesh = cuts[label][0]
		piece.material_override = cuts[label][1]
	else:
		piece.mesh = parts[label].mesh
		piece.material_override = parts[label].material_override
		if label == "Bank": piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.name = label
	parent.add_child(piece)
	piece.position = at
	piece.rotation.y = yaw
	piece.scale = size
	return piece


func willow(parent: Node3D) -> void:
	var root := Vector3(-11.52, 0., -6.34)
	place(parent, "Willow", -root)
	for i in 27:
		var c: Array = crowns[i]
		var at := Vector3(c[0],c[1],c[2]) - root
		var width := 1.72 + .58*sin(i*1.75)
		var leaves: MeshInstance3D = quay.card(parent, at, Vector2(width,width*.85), "leaves%d.png" % (i%3))
		leaves.rotation = Vector3(-.38,0.,.32*cos(i))
		leaves.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaves.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	for i in 4:
		var fringe: MeshInstance3D = quay.card(parent,Vector3(-1.48+i*.81,3.46+.27*cos(i),-.7),Vector2(1.61,2.8),"willow.png")
		fringe.rotation.z = .11*sin(i)


func furnish(parent: Node3D, label: String) -> void:
	match label:
		"Willow": willow(parent)
		"Reef":
			for i in 3:
				var rock := place(parent,"Slab",Vector3.ZERO,PI*.5+.35*i)
				rock.scale = Vector3(.89+.34*cos(i),1.28,.66-.13*i)
				rock.position = Vector3(.15*sin(i*5.),.31+i*.31,0.)+rock.basis.x*12.292
		"Railing": place(parent,label,Vector3(15.5,0.,-1.62))
		"Frame", "Eaves":
			var lift := 3.36 if label == "Eaves" else 0.
			var pivot := Node3D.new()
			parent.add_child(pivot)
			pivot.scale.z = 1.86 if label == "Eaves" else 1.
			place(pivot,label,Vector3.DOWN*lift,deg_to_rad(55.))
			if label == "Frame":
				place(pivot,label,Vector3(0.,0.,-1.16),deg_to_rad(55.))
		_:
			place(parent,label,Vector3.ZERO,-deg_to_rad(quay.layout[label][2]))
