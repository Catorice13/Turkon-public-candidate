extends SubViewport
## 平面反射：以地面为镜面，把镜头翻到地下再拍一遍，水面和积水按屏幕位置直接取用。
## 正交镜头有个便利：镜面换个高度，倒影只是整体上下平移，所以地面积水和低一截的水面共用这一张图。
## 不用屏幕空间反射，是因为它照不到画面外的天和高处的东西，战斗俯角下恰恰全靠这些。

const PartyFrame = preload("res://combat/party_frame.gd")
## 只有主镜头看得见的层：地面、岸壁、水面、正面的天。它们在镜面以下或另有一份倒过来的，不进镜子。
const REAL := 2
## 只有镜像镜头看得见的层：倒过来摆的天和城。
const TWIN := 4
## 四周多拍一圈，涟漪把倒影推歪时不会取到画面外。
const ZOOM := 1.2

var eye := Camera3D.new()


func _init() -> void:
	name = "Mirror"
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	# 存线性的亮度，水面再和场景一起做色调映射，否则倒影会发灰。
	use_hdr_2d = true
	positional_shadow_atlas_size = 0
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.cull_mask = 1 | TWIN
	add_child(eye)


static func flipped(v: Vector3) -> Vector3:
	return Vector3(v.x, -v.y, v.z)


func follow(camera: Camera3D) -> void:
	var window := camera.get_viewport()
	var want := Vector2i(Vector2((window as Window).size if window is Window else (window as SubViewport).size) * ZOOM)
	if size != want:
		size = want
	msaa_3d = window.msaa_3d
	# follow() runs after each scene step. Extra draws still animate surface ripples
	# against the last reflection. Interpolated transforms require a fresh view.
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if get_tree().physics_interpolation else SubViewport.UPDATE_ONCE
	camera.cull_mask &= ~TWIN
	eye.keep_aspect = camera.keep_aspect
	eye.size = camera.size * ZOOM
	eye.near = camera.near
	eye.far = camera.far
	var from := camera.get_camera_transform()
	# 上方向取反，仍是正常的右手坐标；代价是画面上下颠倒，取用时翻回来。
	eye.global_transform = Transform3D(Basis(from.basis.x, -flipped(from.basis.y), flipped(from.basis.z)), flipped(from.origin))
