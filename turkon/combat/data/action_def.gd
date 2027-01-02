class_name ActionDef
extends Resource
## 一个完整攻击动作（Attack Action）。玩家的连招段、蓄力、技能和敌人的攻击共用这一格式。

const StrikeDef = preload("strike_def.gd")
const SegmentDef = preload("segment_def.gd")

@export var id: StringName
@export var label := ""
## 动作语义。角色各自决定怎样演，武器数据不关心角色是谁。
@export_enum("swing", "thrust", "slam", "spin", "fire", "lob", "vault", "draw", "rise") var gesture := "swing"
@export var strikes: Array[StrikeDef] = []
## 一招分几段，按 from_tick 从小到大。空着就从头到尾一种动作。
## 写了分段以后，身体动作以各段为准，转身在提交时就定住。
@export var segments: Array[SegmentDef] = []

@export_group("Timeline")
@export_range(0, 240) var commit_tick := 7
@export_range(1, 1200) var total_ticks := 24
## 从这一步起，可接下一段。
@export_range(0, 300) var chain_tick := 17
## 提交之后，从这一步起可用闪避取消。
@export_range(0, 300) var cancel_tick := 12

@export_group("Motion")
@export var lunge := 0.16
@export var lunge_from := 5
@export var lunge_ticks := 5
@export_range(0.0, 1.0, 0.01) var move_windup := 0.8
@export_range(0.0, 1.0, 0.01) var move_active := 0.4
@export_range(0.0, 1.0, 0.01) var move_recover := 0.7

@export_group("Aim")
## 只给“打在瞄准处”和“冲向瞄准处或敌人”的招用：看多远、偏离瞄准方向多少度以内。
@export var aim_reach := 8.0
@export_range(0.0, 180.0, 1.0) var aim_cone_deg := 30.0
## 只给首领的跳和弹射用：按目标现在的走向和速度预判多少。0 是瞄着他现在站的地方，1 是正好瞄在他照这样走会到的地方。
@export_range(0.0, 1.5, 0.05) var lead := 0.0
## 瞄准方向上没有敌人时，落在身前多远。
@export var aim_empty := 4.0

## 天赋“长”放大出来的副本才有：原来是哪一份，放大了几倍。见 growth.gd。
var plain: ActionDef
var size := 1.0


## 放大之前的那一份。拿去和资源比对时用它。
func origin() -> ActionDef:
	return plain if plain != null else self


func first_open() -> int:
	return strikes[0].open_tick if not strikes.is_empty() else commit_tick


func last_close() -> int:
	return strikes[-1].close_tick if not strikes.is_empty() else commit_tick


## 前摇里可以转身，到这一步必须对准。
func turn_tick() -> int:
	return first_open() if segments.is_empty() else commit_tick


## 提交时要不要锁定瞄准处。
func locks_aim() -> bool:
	return strikes.any(func(s: StrikeDef) -> bool: return s.place == StrikeDef.Place.AIM) \
		or segments.any(func(s: SegmentDef) -> bool: return s.goal == SegmentDef.Goal.AIM)
