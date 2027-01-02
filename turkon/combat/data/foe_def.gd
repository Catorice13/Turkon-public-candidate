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
## 上场以后第一次出手前歇几步。x 小于 0 就和平时一样。
@export var first_rest_ticks := Vector2i(-1, -1)
@export var look: StringName
## 免疫哪几种状态，写 content/statuses/ 里的 id。首领天生免疫冻结，不用写。
@export var immune: Array[StringName] = []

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
## 打乱顺序时，这几招永远照这里的顺序连着打。写招的 id，空着就全部打乱。
## 两个身体搭档时写在领头的这里，可以跨着两边写：前一招打过以后，后一招的主人下一次出手一定是它。
@export var linked: Array[StringName] = []
## 独门绝技，什么时候用由它自己的脚本定。
@export var ultimate: ActionDef
## 打完一轮招后自己累瘫多久。
@export var spent_ticks := 150
## 上场后先演多久开场再开打，这段时间打不动，血条慢慢涨满。0 是一落地就开打。
@export var opening_ticks := 0

@export_group("Phases")
## 血条打空以后变成谁。填了它，血条最低锁在 1 滴，不算击杀，演完 change_ticks 就换它上场。
@export var next_phase: FoeDef
@export var change_ticks := 0

@export_group("Bodies")
## 和它一起上场、共用它这条血和韧性的其他身体。血量和韧性以它写的为准。
## 不想共用的别写在这里，和平时一样各自上场就有各自的血条。例外是甜咸豆花：总是成对上场，由它自己的脚本改成各有各的血条。
@export var bodies: Array[FoeDef] = []
## 两个身体搭档出招时：前一个打到几成，后一个才接上。
@export_range(0.0, 1.0, 0.05) var overlap := 0.5
## 两边真正伤人的时刻至少错开几步，免得同时封死退路。
@export var apart_ticks := 16
## 开场、醒来以后歇几步再开始下一轮。
@export var gather_ticks := 36

@export_group("Shield")
## 屏障一共几层，每多一名玩家再加几层，两个身体各拿一半，见 foes/barrier.gd。写在搭档的那个身体上。
@export var shield_layers := 0
@export var shield_each := 0
## 同一名玩家对同一个身体，至少隔几步才能再打掉一层。可乐喷得最快时隔四步多，不能比它长。
@export var shield_gap_ticks := 4
## 两边都打光以后瘫倒多久。醒来时屏障整个长回来。
@export var crack_ticks := 200
## 搭档的这么久没被武器打中，就往领头的身上飞一片；之后每隔一阵再飞一片，被打中就重新等。
@export var shift_after_ticks := 180
@export var shift_every_ticks := 90
## 一片在路上飞多久，到了才算换手。
@export var shift_fly_ticks := 36
## 屏障每次长满以后最多给几片，自己至少留几层。
@export var shift_most := 3
@export var shift_keep := 1

@export_group("Keeper")
## 被别的敌人叫出来的：主人撒一把，它晚 echo_ticks 步也跟着撒一把。空着就不跟。
@export var echo: ActionDef
@export var echo_ticks := 27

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
