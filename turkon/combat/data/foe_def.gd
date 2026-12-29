class_name FoeDef
extends Resource
## 敌人静态定义。攻击与玩家共用 ActionDef。

const ActionDef = preload("action_def.gd")
const ShotDef = preload("shot_def.gd")

@export var id: StringName
@export var label := ""
@export_multiline var description := ""
@export_multiline var effect := ""
enum Rank { NORMAL, ELITE, BOSS }
@export var rank := Rank.NORMAL
@export var behavior: Script
@export var death_shot: ShotDef
@export_enum("brawler", "shooter") var role := "brawler"
@export var max_hp := 60.0
@export var speed := 2.0
@export var radius := 0.45
## 普通敌人：韧性耗尽就硬直，打断前摇。精英和首领：韧性条有多长，打空才破韧。
@export var poise := 3.0
@export var weight := 1.0
@export var stagger_ticks := 24
@export var attacks: Array[ActionDef] = []
@export var attack_range := 1.6
@export var keep_range := Vector2(1.0, 1.6)
@export var rest_ticks := Vector2i(40, 80)
@export var look: StringName

@export_group("Steady")
## 只管普通敌人：一次硬直结束后，这么多步内不会再被打断。-1 按“最长一次休息加最长一招”自动算，够它完整出一次手。
@export var steady_ticks := -1

@export_group("Break")
## 只管精英和首领：第一次破韧倒多久。韧性条在这段时间里从空长满，长满就醒。
@export var break_ticks := 240
## 每多破一次，时长乘一次这个数，最短不低于 break_least_ticks。
@export_range(0.1, 1.0, 0.05) var break_shrink := 0.8
@export var break_least_ticks := 120
## 破韧期间受到的伤害乘这个数。打出破韧的那一下不算。
@export var break_damage := 1.5

@export_group("Boss")
## 只在第一轮代替 attacks 的第一招。空着就照名单打。
@export var opener: ActionDef
## 打完一轮招后自己累瘫多久。
@export var spent_ticks := 150
## 血条打空后，转换到下一阶段要演多久。大于 0 时血条最低锁在 1 滴，不算击杀，接着强制进入转换。
@export var change_ticks := 0

@export_group("Dummy")
## 木桩：照常挨打、死亡、触发战斗效果，但不给任何带得走的好处，也不影响清场。
@export var practice := false
## 扎在原地，推不动也不会自己走。
@export var rooted := false


func steady_for() -> int:
	if steady_ticks >= 0:
		return steady_ticks
	var longest := 0
	for action in attacks:
		longest = maxi(longest, action.total_ticks)
	return rest_ticks.y + longest


## 第 nth 次破韧（从 1 数）倒多久。
func break_for(nth: int) -> int:
	return maxi(roundi(break_ticks * pow(break_shrink, nth - 1)), break_least_ticks)
