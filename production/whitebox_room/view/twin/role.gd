extends RefCounted
## 复活演出里的一个演员。演出只通过这里碰角色画面（room.actors 里的那个节点），不认具体是哪个角色。
## 角色画面给得出什么就用什么，没有的安静跳过：
##   performer                 照姿势摆身体的表演者（players/look/performer.gd）。有它就按人形演，手脚落点照它的 build 换算；
##                             没有，就拿整个模型翻转、浮起、落下
##   double(home) -> Node3D    在 home 下面再造一个只有身子的自己，站在水里当倒影。没写就把模型照样抄一份
##   put_away(on)              翻的时候把武器、牵引收起来，演完放回去
##   flutter(push)             衣摆扬起来的风
##   body_height() -> float    多高（米）。人形照 build 算；别的没写就量模型外框

const Performer = preload("res://players/look/performer.gd")
const Stance = preload("stance.gd")
## 木叶的身高。花、光带、水镜的大小都是照这个高度定的。
const HEIGHT := 1.56
## 再高再矮，花和水镜也只跟到这里。
const LIMIT := Vector2(0.75, 1.5)

var view: Node3D
## 不是人形就是空的。
var performer: Performer
## 是木叶的几倍高，没有收过上下限。
var size := 1.0

## 身上原来各在哪一层：[节点, 层]。
var _layers: Array[Array] = []
## 整个模型一起动时：它自己该在哪，和上一步被搬到了哪。
var _base := Transform3D.IDENTITY
var _put := Transform3D.IDENTITY
var _carried := false
## 倒影是抄来的模型时，它相对脚下那一点、脸朝的方向摆在哪。
var _from := Transform3D.IDENTITY


## stood 是角色这时候脚下的位置和脸朝的方向。
func _init(node: Node3D, stood := Transform3D.IDENTITY) -> void:
	view = node
	performer = node.get(&"performer") as Performer
	_from = stood.affine_inverse() * (node.global_transform if node.is_inside_tree() else node.transform)
	if performer == null:
		size = maxf(node.call(&"body_height") if node.has_method(&"body_height") else _measure(stood.origin.y), 0.2) / HEIGHT


## 水里的那一个，收着不显示。
func twin(home: Node, stood: Transform3D) -> RefCounted:
	var copy: Node3D
	if view.has_method(&"double"):
		copy = view.call(&"double", home)
	else:
		# 只抄模型和骨架，不抄脚本。
		copy = view.duplicate(0)
		home.add_child(copy)
		copy.global_transform = view.global_transform
	copy.hide()
	return get_script().new(copy, stood)


## 花、光带、光晕、水镜跟着放大几倍。
func scale() -> float:
	if performer != null:
		size = Stance.stature(performer.build)
	return clampf(size, LIMIT.x, LIMIT.y)


func _measure(ground: float) -> float:
	var top := 0.0
	for node: Node in bodies():
		if node is MeshInstance3D and node.mesh != null:
			top = maxf(top, (node.global_transform * node.get_aabb()).end.y - ground)
	return top if top > 0.0 else HEIGHT


func bodies() -> Array[Node]:
	var out := view.find_children("*", "VisualInstance3D", true, false)
	if view is VisualInstance3D:
		out.append(view)
	return out


# --- 图层 ---------------------------------------------------------------

## 只在 mask 这几层露面；also 是在原来的层之外再加上它们。
func show_on(mask: int, also := false) -> void:
	if _layers.is_empty():
		for node: VisualInstance3D in bodies():
			_layers.append([node, node.layers])
	for pair in _layers:
		if is_instance_valid(pair[0]):
			pair[0].layers = pair[1] | mask if also else mask


# --- 身体 ---------------------------------------------------------------

## 马上照 pose 摆好，不等它自己下一步。
func wear(pose: Stance.Pose, delta: float) -> void:
	performer.skin.apply(pose)
	if performer.skin.has_method(&"flow"):
		performer.skin.flow(delta)


## 飘带马上归位，不拖着上一个姿势。
func settle() -> void:
	if performer != null and performer.skin.has_method(&"snap"):
		performer.skin.snap()


func guide(by: Callable) -> void:
	if performer != null:
		performer.guide = by


func put_away(on: bool) -> void:
	if view.has_method(&"put_away"):
		view.call(&"put_away", on)


func flutter(push: Vector3) -> void:
	if view.has_method(&"flutter"):
		view.call(&"flutter", push)


## 没有人形骨架的：从它自己这一步该在的地方起，整个搬一下。它自己每步摆不摆位置都行。
func carry(by: Transform3D) -> void:
	if not _carried or not view.global_transform.is_equal_approx(_put):
		_base = view.global_transform
	_carried = true
	_put = by * _base
	view.global_transform = _put


## 抄来的倒影：站到 stood 那里，脸朝它的 -z。
func stand_at(stood: Transform3D) -> void:
	view.global_transform = stood * _from


## 演完或半路停下：图层、武器、衣摆、位置都还给角色自己。
func let_go() -> void:
	if not is_instance_valid(view):
		return
	guide(Callable())
	put_away(false)
	flutter(Vector3.ZERO)
	for pair in _layers:
		if is_instance_valid(pair[0]):
			pair[0].layers = pair[1]
	_layers.clear()
	if _carried and view.global_transform.is_equal_approx(_put):
		view.global_transform = _base
	_carried = false
