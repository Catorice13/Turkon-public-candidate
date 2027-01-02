extends Node
## 复活演出用的三张图：只拍倒影里那个人的镜像，只拍玻璃花和光带的正面，以及据此给世界褪色的那一层。
## 都只在演出的两三秒里开着，平时不画。

const Pond = preload("../pond.gd")
const GREY = preload("grey.gdshader")
## 只有这里的镜像看得见的层：倒影里的人。主镜头和房间自己的镜子都看不见。
const ECHO := 1 << 16
## 褪色时保住颜色的层：玻璃花、光带、碎瓣，和已经站到水面上的那个人。
const KEPT := 1 << 17

var echo: SubViewport = Pond.Mirror.new()
var kept := SubViewport.new()
var eye := Camera3D.new()
var sheet := ColorRect.new()
var paint := ShaderMaterial.new()

var _air: Environment
var _air_of: Environment


func _init() -> void:
	name = "TwinReflection"
	echo.name = "Echo"
	echo.transparent_bg = true
	echo.eye.cull_mask = ECHO
	add_child(echo)
	kept.name = "Kept"
	kept.transparent_bg = true
	kept.positional_shadow_atlas_size = 0
	kept.render_target_update_mode = SubViewport.UPDATE_DISABLED
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.cull_mask = KEPT
	kept.add_child(eye)
	add_child(kept)
	# 界面在第 1 层，褪色压在它下面、三维画面上面。
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	paint.shader = GREY
	sheet.material = paint
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.hide()
	layer.add_child(sheet)


## 拿房间自己的天光来照，只是背景空着、不叠后期，亮度才和倒影里别的东西一致。
func _breathe(camera: Camera3D) -> void:
	var from := camera.environment if camera.environment != null else camera.get_world_3d().environment
	if _air != null and from == _air_of:
		return
	_air_of = from
	_air = from.duplicate() if from != null else Environment.new()
	_air.background_mode = Environment.BG_CLEAR_COLOR
	_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_air.tonemap_exposure = 1.0
	for off: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "sdfgi_enabled", "glow_enabled", "adjustment_enabled", "volumetric_fog_enabled", "fog_enabled"]:
		_air.set(off, false)
	echo.eye.environment = _air
	eye.environment = _air


## 每步调用：跟上镜头，把各人脚下灰圈、彩圈走到哪写进去。spots 是 (x, z, 灰, 彩)。
func follow(camera: Camera3D, ground: float, spots: PackedVector4Array, pool: float, echo_show: float) -> void:
	_breathe(camera)
	echo.follow(camera)
	camera.cull_mask &= ~ECHO
	var window := camera.get_viewport()
	var want := Vector2i(window.get_visible_rect().size) if not window is Window else (window as Window).size
	want = Vector2i((Vector2(want) * 0.5).max(Vector2(2, 2)))
	if kept.size != want:
		kept.size = want
	kept.render_target_update_mode = echo.render_target_update_mode
	eye.keep_aspect = camera.keep_aspect
	eye.size = camera.size
	eye.near = camera.near
	eye.far = camera.far
	var view := camera.get_camera_transform()
	eye.global_transform = view
	var back := view.basis.z
	var focus := view.origin - back * ((view.origin.y - ground) / back.y)
	var seen := window.get_visible_rect().size
	var tall := camera.size if camera.keep_aspect == Camera3D.KEEP_HEIGHT else camera.size * seen.y / maxf(seen.x, 1.0)
	var across := view.basis.x * tall * seen.x / maxf(seen.y, 1.0)
	# 画面往上一米，在地上要往深处走多远。
	var deep := Vector3(-back.x, 0, -back.z).normalized() * tall / back.y
	var filled := spots.duplicate()
	filled.resize(4)
	for pair: Array in [["centre", Vector2(focus.x, focus.z)], ["along_x", Vector2(across.x, across.z)], ["along_y", Vector2(deep.x, deep.z)], ["spots", filled], ["count", spots.size()],
			["pool", pool], ["echo_show", echo_show], ["echo", echo.get_texture()], ["kept", kept.get_texture()], ["mirror_zoom", Pond.Mirror.ZOOM]]:
		paint.set_shader_parameter(pair[0], pair[1])
	sheet.visible = spots.size() > 0


## 预热用：三张图都开起来画一遍，褪色那层一个圈也没有，画面照旧。
func show_off(camera: Camera3D) -> void:
	follow(camera, 0.0, PackedVector4Array(), 0.0, 0.0)
	sheet.show()


func stop() -> void:
	sheet.hide()
	echo.render_target_update_mode = SubViewport.UPDATE_DISABLED
	kept.render_target_update_mode = SubViewport.UPDATE_DISABLED
