extends RefCounted
## Local presentation only. A new floor or a new game never resets these.
const LIMITS := [0, 60, 90, 144, 240, 300]
var cap := 0
var sync := false
var _path: String


func _init(path: String) -> void:
	_path = path
	if DisplayServer.get_name() != "headless":
		sync = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	var config := ConfigFile.new()
	if not path.is_empty() and config.load(path) == OK:
		var saved: Variant = config.get_value("display", "cap", 0)
		if saved is int and saved in LIMITS:
			cap = saved
		var enabled: Variant = config.get_value("display", "sync", sync)
		if enabled is bool:
			sync = enabled


func apply() -> void:
	Engine.max_fps = cap
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if sync else DisplayServer.VSYNC_DISABLED)


func save() -> void:
	if _path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("display", "cap", cap)
	config.set_value("display", "sync", sync)
	if config.save(_path) != OK:
		push_warning("本次显示偏好仅保留到退出游戏")
