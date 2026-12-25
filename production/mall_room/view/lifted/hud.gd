extends "../../../dungeon_floor/view/floor_hud.gd"
## 会跟着地面升降的界面。血条和提示按平面位置换算屏幕坐标，所以给它一台“替身镜头”：
## 和玩家镜头一模一样，只是低了一层楼，平面上的点看过去正好落在抬高后的位置上。
## 每个人头顶的字再按各自的高度微调，扶梯上高低不同的几个人也都对得齐。

const Ground = preload("../../rules/ground.gd")

var ground: Ground
var eye: Camera3D
var stand_in := Camera3D.new()
## 替身镜头此刻按哪一层算。
var level := 0.0


func _init() -> void:
	super()
	title = "百货美食广场样板房"
	# 样板房只有两个地块，不显示小地图。
	map.visible = false


func _draw() -> void:
	if ground == null or eye == null or not stand_in.is_inside_tree():
		return
	follow_eye()
	super()


## 让替身镜头跟上玩家镜头。
func follow_eye() -> void:
	level = _level()
	stand_in.projection = eye.projection
	stand_in.keep_aspect = eye.keep_aspect
	stand_in.size = eye.size
	stand_in.h_offset = eye.h_offset
	stand_in.v_offset = eye.v_offset
	stand_in.global_transform = eye.global_transform.translated(Vector3.DOWN * level)
	camera = stand_in


## 敌人和互动点在哪一层就按哪一层。有人受伤的敌人优先，血条要贴着它。
func _level() -> float:
	var middle := Vector3.ZERO
	var crew := session.battle.fighters
	for fighter in crew:
		middle += fighter.global_position / crew.size()
	var best := INF
	var out := ground.height(middle)
	for foe in session.battle.foes:
		var gap := foe.global_position.distance_to(middle)
		if foe.hp < foe.def.max_hp and gap < minf(best, 20.0):
			best = gap
			out = ground.height(foe.global_position)
	return out


## 站在这里的人，字要在替身镜头的基础上再挪多少像素。
func shift_at(at: Vector3) -> Vector2:
	return camera.unproject_position(at + Vector3.UP * (ground.footing(at) - level)) - camera.unproject_position(at)


func _over_head(fighter: Fighter, tint: Color) -> void:
	draw_set_transform(shift_at(fighter.global_position))
	super(fighter, tint)
	draw_set_transform(Vector2.ZERO)
