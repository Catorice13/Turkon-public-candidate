class_name FloorRules
extends Resource
## 一层地图的生成规则：数量权重、房间大小与形状、走廊尺寸。
## 数量表都是“数值 → 权重”，权重不必加起来等于 100。长度单位是米，只用整数。

@export_group("Counts")
@export var fights: Dictionary[int, float] = {3: 5.0, 4: 10.0, 5: 60.0, 6: 13.0, 7: 7.0, 8: 5.0}
@export var rewards: Dictionary[int, float] = {1: 50.0, 2: 46.0, 3: 4.0}
@export var events: Dictionary[int, float] = {2: 85.0, 3: 15.0}

@export_group("Route")
## 首领是第几间：只走最短路线时，连起点和首领房一起数。最小是 4。
@export var boss_order: Dictionary[int, float] = {4: 24.0, 5: 18.0, 6: 14.0, 7: 12.0, 8: 11.0, 9: 9.0, 10: 6.0, 11: 4.0, 12: 2.0}
## 最短路线之外至少留几间，保证总有可以不去的地方。
@export_range(1, 8) var least_spare := 1
## 每个地块至少几间。
@export_range(2, 5) var least_in_plot := 3
## 每个地块额外接几条走廊，形成环路。接不上时会少接。
@export var loops: Dictionary[int, float] = {0: 10.0, 1: 45.0, 2: 35.0, 3: 10.0}
## 房间出现在最短路线上的倾向，依次为战斗、奖励、事件。
@export var path_pull := Vector3(3.0, 0.7, 1.2)

@export_group("Rooms")
## 每类房间的宽和深范围：最小宽、最大宽、最小深、最大深。
@export var rest_size := Vector4i(16, 20, 13, 16)
@export var fight_size := Vector4i(21, 27, 18, 23)
@export var reward_size := Vector4i(11, 15, 10, 13)
@export var event_size := Vector4i(13, 17, 12, 15)
@export var boss_size := Vector4i(28, 33, 24, 28)
## 形状权重。大房间用 big_shapes，其余用 small_shapes。
@export var big_shapes: Dictionary[StringName, float] = {&"plain": 26.0, &"ell": 26.0, &"octagon": 16.0, &"tee": 10.0, &"zed": 12.0, &"cross": 10.0}
@export var small_shapes: Dictionary[StringName, float] = {&"plain": 55.0, &"octagon": 30.0, &"cross": 15.0}
@export var boss_shapes: Dictionary[StringName, float] = {&"octagon": 50.0, &"cross": 30.0, &"plain": 20.0}
## 两间房之间至少隔开这么多。
@export_range(2, 8) var room_gap := 4

@export_group("Corridors")
@export var corridor_width := 4
@export var door_width := 3.2
## 普通走廊的长度范围。
@export var corridor_length := Vector2i(5, 9)
@export_range(0.0, 1.0, 0.05) var bend_chance := 0.25
## 走廊之间、走廊和无关的房间之间至少隔开这么多。
@export_range(1, 6) var corridor_gap := 2
## 环路、单向门、暗门的走廊各自最长多少。
@export var loop_reach := 26
@export var one_way_reach := 44
@export var secret_reach := 48
