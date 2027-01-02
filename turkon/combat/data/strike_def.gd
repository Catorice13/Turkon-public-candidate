class_name StrikeDef
extends Resource
## 攻击动作里的一次打击窗口（Strike）。判定只由这里的数据决定。

const ShotDef = preload("shot_def.gd")
const BeamDef = preload("beam_def.gd")
const ShockwaveDef = preload("shockwave_def.gd")
const WhirlDef = preload("whirl_def.gd")
const FanDef = preload("fan_def.gd")
const SeedDef = preload("seed_def.gd")
const SummonDef = preload("summon_def.gd")

## RING 一次打中整个圆；WAVE 在 open_tick 那一步从脚下放出一圈往外走的薄环，见 wave。
## SWEEP 跟着出招者的身子走：窗口期间由他每步报来身子盖住的一段，粗 width，两头是圆的，见 battle.sweep。
## 最后三种在 open_tick 那一步由出招者自己放出来，之后各走各的：FAN 撒一把带缺口的弹，见 fan 和 shot；
## SEED 给每名玩家脚下放一颗水镜花生，见 seed；SUMMON 叫几只小的出来，见 summon。
## CAST 放什么由那只敌人自己的脚本认，数写在它自己的定义里，这里只管哪一步放。
enum Shape { ARC, LINE, RING, SHOT, BOX, CONTACT, WAVE, SWEEP, FAN, SEED, SUMMON, CAST }
## 落在哪里。FRONT 是身前。AIM 是提交那一刻锁定的瞄准处，之后不跟着敌人跑。
## PATH 是这一招各段走过的路，半边宽 width 的一半；形状不起作用。
## 后两种只管打人，不切弹、不发弹。
enum Place { FRONT, AIM, PATH }

@export var shape := Shape.ARC
@export var place := Place.FRONT
@export_range(0, 240) var open_tick := 7
@export_range(0, 1200) var close_tick := 11
## -1 沿用受击者默认保护时间。
@export var safe_ticks := -1
@export var every_ticks := 0
@export var contact_ticks := 1
@export var damage := 10.0
@export var poise := 1.0
@export var knockback := 0.2
## 打中就挂上哪几种状态，写 content/statuses/ 里的 id。谁施加、带出哪种、免不免疫都由 battle.gd 的 afflict 管。
@export var afflicts: Array[StringName] = []
## 命中顿帧：只冻结出手者的攻击时钟，不影响其他玩家。
@export_range(0, 12) var hold_ticks := 2

@export_group("Reach")
@export var reach := 1.8
@export var width := 0.3
## 只用于 SWEEP：到终点时有多宽，中途按走过的路程渐变。负数表示一直是 width。
@export var width_to := -1.0
## 只用于 LINE：尖端是一个锐角箭头，底边宽 head_width、长 head_length。0 表示没有箭头。
@export var head_width := 0.0
@export var head_length := 0.0
@export var arc_deg := 112.0
## 1 从右向左，-1 从左向右。
@export_enum("右起:1", "左起:-1") var side := 1
@export var forward_offset := 0.0

@export_group("Counter")
## 切碎扫到的小弹。
@export var cuts_shots := true
## 可拍回大弹的步数区间；x 小于 0 表示不能拍回。
@export var reflect_window := Vector2i(-1, -1)

@export_group("Shot")
## SHOT 在窗口打开的那一步射出；ARC 和 RING 填了它，就随武器扫过沿途一枚枚甩出去。
@export var shot: ShotDef
@export var shot_count := 1
@export var spread_deg := 0.0
## 窗口期间持续喷出的光束，配合 SHOT 使用，此时 shot 留空。
@export var beam: BeamDef
## 只给 WAVE 用。伤害写在它自己身上。
@export var wave: ShockwaveDef

@export_group("Cast")
## 只给 FAN、SEED、SUMMON 用，各填各的。
@export var fan: FanDef
@export var seed: SeedDef
@export var summon: SummonDef

@export_group("Whirl")
## 只用于 SWEEP：窗口期间越转越快，还追着人走。空着就不转。
@export var whirl: WhirlDef
## 只用于 SWEEP：打中同一个人以后，至少隔这么多步才能再打中他。0 表示整个窗口只打一次。
@export var again_ticks := 0

@export_group("Back")
## 打中敌人后，从他背后朝外喷出的飞行物。不会再打到他自己。
@export var back_shot: ShotDef
@export var back_count := 0
@export var back_spread_deg := 60.0


## 由出招者自己放出来，不走通用的命中判定。
func cast_by_owner() -> bool:
	return shape >= Shape.FAN


## 真正会伤人的是第几步。水镜花生要等停住再爆；叫小的出来本身不伤人，返回 -1。
func danger_tick() -> int:
	if shape == Shape.SEED:
		return open_tick + seed.burst_tick()
	return -1 if shape == Shape.SUMMON else open_tick


## 走过全程的几成时有多宽。
func width_at(t: float) -> float:
	return width if width_to < 0.0 else lerpf(width, width_to, clampf(t, 0.0, 1.0))
