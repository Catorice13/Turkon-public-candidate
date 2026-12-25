extends Node3D
## 一层的外观。每个主题继承它，用图纸搭出自己的样子；规则不读取这里的任何东西。

const World = preload("floor_world.gd")
const Session = preload("dungeon_session.gd")
const Plan = preload("floor_plan.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const Walls = preload("floor_walls.gd")
## 镜头外再多留这么远才藏起来，影子和拉远镜头时不会露馅。
const MARGIN := 4.0
const LOW_WALL := 0.42

var world: World
## 每处地面一个根节点，与地图同序：先房间，后走廊。镜头外整个藏起来，不参与绘制。
var pieces: Array[Node3D] = []

var _boxes: Array[AABB] = []


## 搭建步骤，格式见 crossing.gd。执行时本节点已在场景树里。子类先调用 super，再接上自己的。
func jobs(from: World) -> Array[Array]:
	world = from
	return []


## 数据和场景里都找不到、只有某些时刻才出现的东西，预热时要额外摆出来。格式见 warm_up.gd。
func exhibits() -> Array[Array]:
	return []


## 每个画面步调用一次。
func present(_session: Session, _delta: float) -> void:
	pass


## 低俯角下不挡人的最高墙高：站在墙后的人，被遮住的部分不超过一道矮墙。
static func wall_height(behind: float, tallest: float) -> float:
	return clampf(LOW_WALL + behind * tan(PartyFrame.PITCH_CALM), LOW_WALL, tallest)


## 登记一处地面的根节点和它的范围。要按地图的顺序登记。
func add_piece(root: Node3D, box: AABB) -> void:
	pieces.append(root)
	_boxes.append(box)


## 藏起镜头外的地面。没找到的暗门，后面那条走廊一直藏着。
func cull(camera: Camera3D, height: float) -> void:
	var view := camera.global_transform.affine_inverse()
	var half := Vector2(height * PartyFrame.ASPECT, height) * 0.5
	var window := camera.get_viewport().get_visible_rect().size
	half.x = maxf(half.x, half.y * window.x / maxf(window.y, 1.0)) + MARGIN
	half.y += MARGIN
	var secret := -1 if world.secret_open else world.plan.rooms.size() + world.plan.secret().index
	for i in pieces.size():
		var seen: AABB = view * _boxes[i]
		pieces[i].visible = i != secret and seen.position.x < half.x and seen.end.x > -half.x and seen.position.y < half.y and seen.end.y > -half.y
