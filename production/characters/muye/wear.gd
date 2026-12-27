extends RefCounted
## 木叶穿哪一版。白盒房、整层地牢和两间样板房都从这里取：
## 新版是正式模型、墨雾披风、胖法棍和新的跑步冲刺；旧版是换之前的样子，留着对比。
## 只换画面，不影响规则。

const Moves = preload("res://players/look/muye_moves.gd")
const MuyeSkin = preload("res://players/look/muye_skin.gd")
const Paint = preload("res://players/look/muye_paint.gd")
const BODY := "../production/characters/muye/muye.glb"
const LOAF := "../production/characters/muye/weapons/baguette.glb"
## 法棍的画法比人更听灯光一些。
const CRUST := {"painted": 0.35}

static var fresh := true
static var _kept := {}


static func label() -> String:
	return "新版木叶" if fresh else "旧版木叶"


## 换成另一版，返回新的叫法。画面要由房间重新搭一遍。
static func flip() -> String:
	fresh = not fresh
	return label()


## 该穿新版，而且模型读得到。
static func ready() -> bool:
	return fresh and _read(BODY, {}) != null


static func performer() -> Moves:
	return Moves.new()


## 给已经挂进场景的表演者穿上。
static func dress(actor: Moves, fighter: Node3D, weapon: Node3D) -> void:
	var skin := MuyeSkin.new()
	actor.setup(fighter, weapon, skin)
	skin.setup(_read(BODY, {}).duplicate())


## 胖法棍；旧版或模型缺失时返回空，由调用的地方用原来的。
static func baguette() -> Node3D:
	var loaf := _read(LOAF, CRUST) if fresh else null
	return loaf.duplicate() if loaf != null else null


static func forget() -> void:
	for scene: Variant in _kept.values():
		if scene != null:
			scene.free()
	_kept.clear()


## 每个文件只读一次、画一次，几个人共用同一份模型和贴图。
static func _read(path: String, style: Dictionary) -> Node3D:
	if not _kept.has(path):
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var scene: Node3D = null
		if document.append_from_file(ProjectSettings.globalize_path("res://").path_join(path).simplify_path(), state) == OK:
			scene = document.generate_scene(state)
			Paint.dress(scene, style)
		else:
			push_warning("找不到 %s，改用旧版。" % path)
		_kept[path] = scene
	return _kept[path]
