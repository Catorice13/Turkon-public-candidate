extends RefCounted
## A lunchbox remembers IDs, never a fighter, item instance or a saved run.
const FIELDS := ["guest", "weapon", "item", "sauce"]
const GUESTS := {&"muye": "木叶", &"weaver": "织丝者 · 试型"}
var pools := {"guest": GUESTS, "weapon": {}, "item": {}, "sauce": {}}
var last := {}
var draft := {}
var serial := 0
var _path: String
var _pending := {}


func _init(weapons: Array, items: Array, sauces: Array, path: String) -> void:
	_path = path
	for field in ["weapon", "item", "sauce"]:
		for definition: Resource in {"weapon": weapons, "item": items, "sauce": sauces}[field]:
			pools[field][definition.id] = definition
	var config := ConfigFile.new()
	if not _path.is_empty() and config.load(_path) == OK and config.has_section("bento"):
		for field in FIELDS:
			last[field] = StringName(str(config.get_value("bento", field, "")))


func begin() -> void:
	if not _pending.is_empty():
		return
	draft = {}
	for field in FIELDS:
		var pool: Dictionary = pools[field]
		var id: StringName = last.get(field, pool.keys()[0] if not pool.is_empty() else &"")
		draft[field] = id if pool.has(id) else &""


func change(field: String, delta: int) -> void:
	if not draft.has(field):
		return
	var ids: Array = pools[field].keys()
	if ids.is_empty():
		return
	var i := ids.find(draft[field])
	draft[field] = ids[wrapi(i + delta, 0, ids.size()) if i >= 0 else 0]


func valid() -> bool:
	for field in FIELDS:
		if not draft.has(field) or not pools[field].has(draft[field]):
			return false
	return pools.sauce[draft.sauce].cell_for(draft.weapon) != null


func submit() -> Dictionary:
	if not _pending.is_empty() or not valid():
		return {}
	_pending = draft.duplicate()
	draft = {}
	return _pending.duplicate()


func cancel() -> void:
	draft = {}
	_pending = {}


func arrived() -> void:
	if _pending.is_empty():
		return
	last = _pending
	_pending = {}
	serial += 1
	if _path.is_empty():
		return
	var config := ConfigFile.new()
	for field in FIELDS:
		config.set_value("bento", field, String(last[field]))
	if config.save(_path) != OK:
		push_warning("本次便当仅保留到退出游戏")
