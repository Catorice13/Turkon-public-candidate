extends RefCounted
## 冻伤让敌人的时钟隔几步停一步，直接照画会一顿一顿。这里把停下的那几步匀开：画面走在上一拍和这一拍之间，
## 看起来就是动作慢了。最多晚一拍，几厘米。不慢的时候一点不改。只管画面，规则不知道它。

const Statuses = preload("res://combat/statuses.gd")
## 一拍挪得比这还远就是瞬移，不匀。
const LEAP := 1.0
## 一步里最多给这么多只连零件一起匀，再多的只匀位置和身子。
const MOST := 12

## 画在哪里；这一步在画面上挪了多少。
var at := Vector3.ZERO
var moved := Vector3.ZERO

var _from := Vector3.ZERO
var _to := Vector3.ZERO
## 走到上一拍和这一拍之间的几成；匀到几成，开头和结尾各过渡几步。
var _part := 1.0
var _much := 0.0
var _beat := true
var _started := false
var _last_motion := Vector3.ZERO

var _body: Node3D
var _nodes: Array[Node3D] = []
## 每个零件：上一拍、这一拍。
var _old: Array[Transform3D] = []
var _new: Array[Transform3D] = []
## 骨头 [骨架, 第几根] 和形变 [模型, 第几个]，同样记上一拍、这一拍。
var _bones: Array[Array] = []
var _bone_old: Array[Transform3D] = []
var _bone_new: Array[Transform3D] = []
var _shapes: Array[Array] = []
var _shape_old := PackedFloat32Array()
var _shape_new := PackedFloat32Array()
## 上一步零件也匀过，这一步开头要先放回去。
var _whole := false
static var _tick := -1
static var _busy := 0


func setup(body: Node3D) -> void:
	_body = body


func slow() -> bool:
	return _much > 0.0


## 每步开头调一次，算出画在哪里。motion 是规则这一步挪了多少。
func follow(tick: int, pace: float, now: Vector3, motion: Vector3) -> void:
	_beat = Statuses.beats(tick, pace)
	_much = move_toward(_much, 1.0 if pace < 1.0 else 0.0, 0.1)
	if _much <= 0.0 or not _started:
		_started = true
		_from = now
		_to = now
		at = now
		moved = motion
		if not _nodes.is_empty():
			_forget()
		return
	if _beat:
		_from = _to
		_last_motion = motion
	_to = now
	if _from.distance_to(_to) > LEAP:
		_from = _to
	_part = lerpf(1.0, fposmod(tick * pace, 1.0) if pace < 1.0 else 1.0, _much)
	at = _from.lerp(_to, _part)
	moved = _last_motion * pace
	if _whole:
		_put_back()


## 先把零件放回规则算出来的样子，姿势代码接着上一步的往下算。
func _put_back() -> void:
	for i in range(1, _nodes.size()):
		_nodes[i].transform = _new[i]
	for i in _bones.size():
		_bones[i][0].set_bone_pose(_bones[i][1], _bone_new[i])
	for i in _shapes.size():
		_shapes[i][0].set_blend_shape_value(_shapes[i][1], _shape_new[i])


## 姿势摆好以后调一次，把身子和零件也匀开。
func settle(tick: int) -> void:
	if _much <= 0.0:
		return
	if tick != _tick:
		_tick = tick
		_busy = 0
	_busy += 1
	if _nodes.is_empty():
		_gather()
	var fresh := not _whole
	_whole = _busy <= MOST
	for i in _nodes.size() if _whole else 1:
		var raw := _nodes[i].transform
		if _beat:
			_old[i] = _new[i]
		if fresh and i > 0:
			_old[i] = raw
		_new[i] = raw
		if _old[i] == raw:
			continue
		# 一拍就转过去大半圈的不匀，中间会挤扁。
		if _old[i].basis.z.dot(raw.basis.z) < 0.3 * raw.basis.z.length_squared():
			_old[i] = raw
			continue
		_nodes[i].transform = _between(_old[i], raw, _part)
	if not _whole:
		return
	for i in _bones.size():
		var raw: Transform3D = _bones[i][0].get_bone_pose(_bones[i][1])
		if fresh:
			_bone_old[i] = raw
		elif _beat:
			_bone_old[i] = _bone_new[i]
		_bone_new[i] = raw
		if _bone_old[i] != raw:
			_bones[i][0].set_bone_pose(_bones[i][1], _between(_bone_old[i], raw, _part))
	for i in _shapes.size():
		var raw: float = _shapes[i][0].get_blend_shape_value(_shapes[i][1])
		if fresh:
			_shape_old[i] = raw
		elif _beat:
			_shape_old[i] = _shape_new[i]
		_shape_new[i] = raw
		if _shape_old[i] != raw:
			_shapes[i][0].set_blend_shape_value(_shapes[i][1], lerpf(_shape_old[i], raw, _part))


## 两拍离得很近，直接按分量取中间，缩到 0 的零件也不会出错。
static func _between(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	return Transform3D(a.basis.x.lerp(b.basis.x, t), a.basis.y.lerp(b.basis.y, t), a.basis.z.lerp(b.basis.z, t), a.origin.lerp(b.origin, t))


func _gather() -> void:
	_nodes.append(_body)
	for node: Node3D in _body.find_children("*", "Node3D", true, false):
		# 轮廓壳跟着自己的零件走。
		if node.name == &"HintEdge" or node.top_level or node is SkeletonModifier3D:
			continue
		_nodes.append(node)
		if node is Skeleton3D:
			for i in node.get_bone_count():
				_bones.append([node, i])
				_bone_new.append(node.get_bone_pose(i))
		elif node is MeshInstance3D and node.mesh != null:
			for i in node.get_blend_shape_count():
				_shapes.append([node, i])
				_shape_new.append(node.get_blend_shape_value(i))
	for node in _nodes:
		_new.append(node.transform)
	_old.assign(_new)
	_bone_old.assign(_bone_new)
	_shape_old = _shape_new.duplicate()


func _forget() -> void:
	if _whole:
		_put_back()
	for list: Array in [_nodes, _old, _new, _bones, _bone_old, _bone_new, _shapes]:
		list.clear()
	_shape_old.clear()
	_shape_new.clear()
	_whole = false
