class_name TriggerRule
extends Resource
## 一条触发规则，纯数据：什么时候、满足什么条件、做什么。
## 食材、调味料、天赋、武器都用这一种格式，组合靠填表。时间单位均为 60 Hz 物理步。

const ShotDef = preload("../data/shot_def.gd")
const ShockwaveDef = preload("../data/shockwave_def.gd")

@export var id: StringName
## 属于哪件道具，留空就是自成一件。同一件道具的几条规则共用一本连锁账。
@export var item: StringName
@export var label := ""
@export_multiline var description := ""
## 玩法效果说明，与风味描述分开。
@export var hint := ""
@export_enum("未定", "普通", "稀有", "珍贵", "传说") var tier := "未定"
@export_flags("酸", "甜", "苦", "辣", "咸") var taste := 0

@export_group("When")
## 事前改写与事后信号互斥。前者既不报告事实也不建连锁。
@export var before: StringName
## 听哪个信号，见 signal_table.gd。
@export var on: StringName
## mine 只听自己的事，others 只听队友的事。
@export_enum("mine", "others") var whose := "mine"
@export_flags("近战", "远程", "武器", "投射物", "连招", "蓄力", "技能", "道具") var need := 0
@export_flags("近战", "远程", "武器", "投射物", "连招", "蓄力", "技能", "道具") var ban := 0
## 目标在事情发生前就要有的状态。
@export_flags("油渍") var target_has := 0
## 累计：每第几次才触发，永不断。
@export var every := 1
## 计数与间隔按武器分开。
@export var per_weapon := true
## 连续：读共用的连续记录，只能配 attack 或 hit。
## every 每 n 次；from 第 n 次起每次；next 满 n 次后的下一次；lasting 每持续 n 步。
@export_enum("no", "every", "from", "next", "lasting") var streak := "no"
@export var n := 1
@export_range(0.0, 1.0, 0.01) var chance := 1.0
## 概率按一次攻击算：同一次主动行为里只在第一件合条件的事上掷一次，不管打中几颗、几个。
@export var once := false
## 两次触发之间至少隔多少步。
@export var wait_ticks := 0
## 持续状态每满多少算一份：still 按步数，moved_far 按米。
@export var portion := 0.0

@export_group("Then")
## 做什么，见 effects.gd。
@export var effect: StringName
## 伤害、金币或回血的数量。
@export var value := 0.0
@export var radius := 0.0
@export var knockback := 0.0
@export var shot: ShotDef
@export var count := 1
## 360 为均匀一圈，否则朝目标方向展开。
@export var spread_deg := 0.0
## 效果 grow 用：这局里一直往上攒的是哪一项，名字同 gives。
@export var grows: StringName
## 效果 prime 用：下一次武器出手打出的弹多穿几个、多撞几次墙。
@export var gift_pierce := 0
@export var gift_bounce := 0
## 效果 waves 用：从自己身上先后放出的几道冲击波，每道都打 value，隔 wave_gap_ticks 步放一道。
@export var waves: Array[ShockwaveDef] = []
@export var wave_gap_ticks := 0
## 这条规则造成的伤害能不能暴击。道具和持续伤害默认不能，除非描述里写明了。
@export var can_crit := false

@export_group("Passive")
## 持有期间一直有效的能力。block：近战可以切碎和拍回子弹。
@export_enum("none", "block", "convert") var grants := "none"
## 持有期间加在自己身上的数，名字见 boons.gd 的 KINDS。0.2 就是 +20%。
@export var gives: Dictionary[StringName, float] = {}
## 血量低于这几成时 gives 才有效，以及各乘几倍，按从高到低写。不写就一直有效。
@export var hp_below: Array[float] = []
@export var hp_times: Array[float] = []
## 护盾上限，以及脱离战斗后从空到满要几步，0 是不会自己恢复。
## 护盾多少，就扣多少最大生命，收回时还回去；shield_free 是不扣，留给以后的强化版。
@export var shield := 0.0
@export var shield_mend_ticks := 0
@export var shield_free := false
## 倒下后能自己站起来几次、恢复几成血、站起来以后无敌几步。几件都有时 revive_order 小的先用。
@export var revives := 0
@export_range(0.0, 1.0, 0.05) var revive_hp := 0.5
@export var revive_safe_ticks := 120
## 全员倒下到自己站起来，整场战斗停住几步，只走演出。没有演出的来源用 45 就够。
@export var revive_ticks := 45
@export var revive_order := 0


## 有没有“拿着就有用”的部分。
func passive() -> bool:
	return grants != "none" or not gives.is_empty() or shield > 0.0 or revives > 0


## 现在这点血，gives 该算几倍。正好等于不算低于。
func times_at(hp: float, most: float) -> float:
	var times := 1.0 if hp_below.is_empty() else 0.0
	for i in hp_below.size():
		if hp < most * hp_below[i] - 0.0001:
			times = hp_times[i]
	return times


func owner_item() -> StringName:
	return item if item != &"" else id


static func make(data: Dictionary) -> Resource:
	var rule: Resource = new()
	for key: String in data:
		assert(key in rule, "触发规则没有字段 %s" % key)
		rule.set(key, data[key])
	return rule
