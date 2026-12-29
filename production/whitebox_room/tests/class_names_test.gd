extends SceneTree
## 类名（class_name）全工程只能有一个。重名在旧的类名缓存下看不出来，换一台机器就会让其中一份加载失败。
## 只读文件，不靠缓存，所以在哪台机器上结果都一样。

var _found := {}
var _name := RegEx.create_from_string("(?m)^(?:@\\w+\\s+)*class_name\\s+(\\w+)")


func _initialize() -> void:
	var root := ProjectSettings.globalize_path("res://").simplify_path()
	_scan(root)
	_scan(root.path_join("../production").simplify_path())
	var twice := _found.keys().filter(func(id: String) -> bool: return _found[id].size() > 1 or ClassDB.class_exists(id))
	for id: String in twice:
		printerr("类名重复：%s 写在 %s" % [id, ", ".join(_found[id])])
	print("类名检查：%d 个类名，%d 个重复" % [_found.size(), twice.size()])
	quit(1 if not twice.is_empty() or _found.is_empty() else 0)


func _scan(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			for hit in _name.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
				_found.get_or_add(hit.get_string(1), []).append(folder.path_join(file))
	for next in DirAccess.get_directories_at(folder):
		# 自带 project.godot 的是另一个独立工程，类名互不影响。
		if not next.begins_with(".") and not FileAccess.file_exists(folder.path_join(next).path_join("project.godot")):
			_scan(folder.path_join(next))
