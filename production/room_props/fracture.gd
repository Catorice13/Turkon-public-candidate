extends RefCounted
## 按原模型三角面分件。陶器按不等宽裂瓣分，木器和百货道具按制作时标的装配缝分。
const FOOT := 11
const COVER := 12

static func split(mesh: ArrayMesh, cuts: Array, ceramic: bool) -> Array[ArrayMesh]:
	var src := mesh.surface_get_arrays(0)
	var xyz: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var box := mesh.get_aabb()
	var groups := {}
	var part := 0
	for first in range(0,xyz.size(),3):
		if ceramic and first >= cuts[1]*3:
			break
		if ceramic and first >= cuts[0]*3:
			part = COVER
		elif ceramic:
			# 同一个车削面片的两个三角共用对角线中点，避免在长三角尖端产生悬空细刺。
			var pair := first-first%6
			var point := (xyz[pair]+xyz[pair+2])*0.5 - box.get_center()
			var y := point.y/box.size.y+0.5
			var a := atan2(point.z,point.x)
			var cut := 0.47+0.067*sin(3*a+0.3)+0.034*cos(5*a)
			if y < 0.13:
				part = FOOT
			elif y < cut:
				part = floori(fposmod(a+0.55*y,TAU)*5/TAU)
			else:
				part = 5+floori(fposmod(a+0.81-0.42*y,TAU)*6/TAU)
		elif part < cuts.size() and first/3 >= cuts[part]:
			part += 1
		var triangles: Array = groups.get_or_add(part,[])
		triangles.append(first)
	var result: Array[ArrayMesh] = []
	for key: int in groups:
		var triangles: Array = groups[key]
		var clay := ceramic and key != COVER
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var edges := {}
		var tiled := src[Mesh.ARRAY_TEX_UV] != null
		for first: int in triangles:
			for j in 3:
				var i := first+j
				points.append(xyz[i])
				normals.append(src[Mesh.ARRAY_NORMAL][i])
				colors.append(src[Mesh.ARRAY_COLOR][i])
				if tiled:
					uv.append(src[Mesh.ARRAY_TEX_UV][i])
					uv2.append(src[Mesh.ARRAY_TEX_UV2][i])
				if clay:
					var end := first+(j+1)%3
					var a := xyz[i].snappedf(0.0001)
					var b := xyz[end].snappedf(0.0001)
					if not edges.erase([b,a]):
						edges[[a,b]] = points.size()-1
		# 陶胎内壁和浅色断口。营业时看不到的桌面底、木板底也要能翻到镜头前。
		var count := points.size()
		var inner := Color("956545",0.6)
		for j in range(count-1,-1,-1):
			points.append(points[j]-normals[j]*0.019 if clay else points[j])
			normals.append(-normals[j])
			colors.append(inner if clay else colors[j].darkened(0.23))
			if tiled:
				uv.append(uv[j])
				uv2.append(uv2[j])
		for i: int in edges.values():
			var j := i+1 if i%3!=2 else i-2
			var a := 2*count-1-i
			var b := 2*count-1-j
			var normal := (points[a]-points[i]).cross(points[j]-points[i]).normalized()
			if normal.length_squared()<0.5:
				continue
			for k: int in [i,j,b,i,b,a]:
				points.append(points[k])
				normals.append(normal)
				colors.append(Color("e6c9a0",0.6))
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_COLOR] = colors
		if tiled:
			data[Mesh.ARRAY_TEX_UV] = uv
			data[Mesh.ARRAY_TEX_UV2] = uv2
		var fragment := ArrayMesh.new()
		fragment.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		if ceramic and key == COVER:
			fragment.resource_name = "lid"
		result.append(fragment)
	return result
