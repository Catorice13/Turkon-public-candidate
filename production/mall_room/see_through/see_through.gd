extends RefCounted
## 视角虚化：挡在镜头和人之间的墙、柱子、楼板变成半透明，人走开就恢复。可以单独拿去别处用，不依赖商场的任何东西。
##
## 用法：
##   var see := SeeThrough.new()
##   node.material_override = see.paint()          顶点色网格，数值写在顶点上，见 surface.gdshaderinc
##   node.material_override = see.wrap(旧材质)      普通模型，照旧材质的颜色、贴图、粗糙度和发光转一份
##   see.adopt(我的材质)                             自己写的着色器，引用 see_through.gdshaderinc 即可
##   每个画面步：
##     see.follow(谁, 胸口位置, 半宽和半高, delta)    一人一句，最多 12 个；这一步没提到的会慢慢合上。
##                                                  胸口离脚不是 0.9 米时，再加一个数写明多高；
##                                                  两边都有墙时，再写明哪一侧算前面，另一侧就不会变淡
##     see.present(镜头, delta)
##
## 判断在着色器里逐像素做：比人更靠近镜头、又盖在人身上的那一块才变淡，边缘是渐变的，墙不会整块消失。
## 几个人站在不同的地方，各有各的一块。只影响玩家的镜头：影子照常是完整的墙投下来的，反射探头里也没有洞。

const SOLID = preload("solid.gdshader")
const FADED = preload("faded.gdshader")
const MOST := 12
## 反射探头和“只在倒影里出现的东西”用的层，玩家的镜头不要看这一层。与 see_through.gdshaderinc 里的数一致。
const MIRROR_LAYER := 1 << 10
## layer = 0 的绘制优先级。
const FIRST := -10
## 中间全虚的部分占多大，其余是渐变。
const CORE := 0.42
## 出现和消失各要多久，椭圆改变大小有多快。
const OPEN_SECONDS := 0.28
const CLOSE_SECONDS := 0.40
const STRETCH := 4.5
## 一步里挪动超过这么远算瞬移，在新地方重新张开。
const JUMP := 1.6


class Spot:
	extends RefCounted
	var at := Vector3.ZERO
	var half := Vector2.ONE
	## 哪个方向算前面，零表示朝镜头；front 是平滑过渡后的结果。
	var side := Vector3.ZERO
	var front := Vector3.ZERO
	## 脚在 at 下面多少米。
	var feet := 0.9
	var strength := 0.0
	var wanted := true


var spots := {}
var _paints: Array[ShaderMaterial] = []


func adopt(paint: ShaderMaterial) -> ShaderMaterial:
	_paints.append(paint)
	if paint.next_pass is ShaderMaterial:
		_paints.append(paint.next_pass)
	return paint


## 顶点色网格用的材质，一份就够整个场景用。
## 虚化的部分不写深度，谁盖住谁全看先后，画反了边缘就是一道硬边。所以要由远到近画：
## 同一份网格里按搭的顺序；不同的网格给不同的 layer，数大的后画，盖在上面。
func paint(layer := 0) -> ShaderMaterial:
	var out := _pair()
	out.next_pass.render_priority += layer
	return adopt(out)


## keep 是虚化后还留多少。
func wrap(from: BaseMaterial3D, keep := 0.1) -> ShaderMaterial:
	var out := _pair()
	for layer: ShaderMaterial in [out, out.next_pass]:
		layer.set_shader_parameter("plain", true)
		layer.set_shader_parameter("base", from.albedo_color)
		layer.set_shader_parameter("base_picture", from.albedo_texture)
		layer.set_shader_parameter("plain_rough", from.roughness)
		layer.set_shader_parameter("plain_metal", from.metallic)
		layer.set_shader_parameter("plain_keep", keep)
		if from.emission_enabled:
			layer.set_shader_parameter("plain_glow", from.emission)
			layer.set_shader_parameter("plain_glow_power", from.emission_energy_multiplier)
	return adopt(out)


static func _pair() -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = SOLID
	var veil := ShaderMaterial.new()
	veil.shader = FADED
	# 先于其他半透明的东西画，刀光和火花盖在淡掉的墙上面。
	veil.render_priority = FIRST
	out.next_pass = veil
	return out


## 让这个人露出来。half 是椭圆的半宽和半高，变化时平滑过渡。
func follow(who: Variant, at: Vector3, half: Vector2, delta: float, feet := 0.9, side := Vector3.ZERO) -> void:
	var spot: Spot = spots.get(who)
	if spot == null:
		if spots.size() >= MOST:
			return
		spot = Spot.new()
		spot.half = half
		spots[who] = spot
	elif spot.at.distance_to(at) > JUMP:
		spot.strength = 0.0
		spot.half = half
		spot.front = Vector3.ZERO
	spot.at = at
	spot.feet = feet
	spot.side = side
	spot.half = spot.half.lerp(half, 1.0 - exp(-STRETCH * delta))
	spot.strength = move_toward(spot.strength, 1.0, delta / OPEN_SECONDS)
	spot.wanted = true


func clear() -> void:
	spots.clear()


func present(camera: Camera3D, delta: float) -> void:
	for who: Variant in spots.keys():
		var spot: Spot = spots[who]
		if not spot.wanted:
			spot.strength = move_toward(spot.strength, 0.0, delta / CLOSE_SECONDS)
			if spot.strength <= 0.0:
				spots.erase(who)
		spot.wanted = false
	var view := camera.global_transform
	var flat := camera.projection == Camera3D.PROJECTION_ORTHOGONAL
	var at := PackedVector4Array()
	var front := PackedVector4Array()
	front.resize(MOST)
	var reach := PackedVector4Array()
	at.resize(MOST)
	reach.resize(MOST)
	var i := 0
	for spot: Spot in spots.values():
		at[i] = Vector4(spot.at.x, spot.at.y, spot.at.z, smoothstep(0.0, 1.0, spot.strength))
		reach[i] = Vector4(spot.half.x, spot.half.y, CORE, spot.feet)
		var want := spot.side
		if want == Vector3.ZERO:
			want = view.basis.z if flat else spot.at.direction_to(view.origin)
		spot.front = want if spot.front == Vector3.ZERO else spot.front.lerp(want, 1.0 - exp(-STRETCH * delta)).normalized()
		front[i] = Vector4(spot.front.x, spot.front.y, spot.front.z, 0.0)
		i += 1
	var eye := view.basis.z if flat else view.origin
	for paint in _paints:
		paint.set_shader_parameter("see_spots", at)
		paint.set_shader_parameter("see_reach", reach)
		paint.set_shader_parameter("see_front", front)
		paint.set_shader_parameter("see_count", i)
		paint.set_shader_parameter("see_eye", Vector4(eye.x, eye.y, eye.z, 0.0 if flat else 1.0))
		paint.set_shader_parameter("see_up", view.basis.y)


## 着色器里那套算法的同一份，供测试和别的脚本查询：at 这一点此刻虚化了多少。is_floor 表示问的是地面或楼板。
func amount_at(at: Vector3, camera: Camera3D, is_floor := false) -> float:
	var most := 0.0
	var view := camera.global_transform
	for spot: Spot in spots.values():
		var eye := view.basis.z if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else spot.at.direction_to(view.origin)
		var away := at - spot.at
		var ahead := away.dot(eye)
		var side := away - eye * ahead
		var up := side.dot(view.basis.y)
		var r := Vector2((side - view.basis.y * up).length() / spot.half.x, up / spot.half.y).length()
		var here := (1.0 - smoothstep(CORE, 1.0, r)) * smoothstep(0.15, 0.6, away.dot(spot.front)) * smoothstep(0.0, 1.0, spot.strength)
		if is_floor:
			here *= smoothstep(0.10, 0.45, away.y + spot.feet) * smoothstep(0.25, 0.9, ahead)
		most = maxf(most, here)
	return most
