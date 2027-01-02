class_name TalentDef
extends Resource
## 一个天赋，纯数据。效果的数值全写在 content/talents/ 各自的文件里，代码里一个也没有。
## 下面每一项写 0（空、假）就是没有这回事，所以手上几个天赋的数可以直接加成一份，见 talents.gd 的 now。
## 时间单位均为 60 Hz 物理步。

@export var id: StringName
## 名字，就一个字。
@export var label := ""
## 和道具的味用同一套数。
@export_enum("酸:1", "甜:2", "苦:4", "辣:8", "咸:16") var taste := 1
## 给玩家看的一句话。
@export_multiline var hint := ""
## 能不能出现在候选里。
@export var offered := true

@export_group("Numbers")
## 加在出手上的数，名字见 boons.gd 的 KINDS。0.2 就是 +20%。
@export var gives: Dictionary[StringName, float] = {}
## 最大生命加多少。只加上限，不补血。
@export var life := 0.0

@export_group("Status")
## 这五样的意思见 boons.gd 的 give_status。
@export var longer: Dictionary[StringName, int] = {}
@export var times: Dictionary[StringName, float] = {}
@export var chance: Dictionary[StringName, float] = {}
@export var immune: Array[StringName] = []
@export var lasting_crit := false

@export_group("Gold")
## 拿到时给每个人多少金币，只给一次。
@export var coins := 0
## 得到的每一枚金币，几成机会再多一枚。
@export var coin_chance := 0.0
## 身上每有这么多金币算一层，每层全部伤害加多少，最多几层。
@export var hoard_step := 0
@export var hoard_gain := 0.0
@export var hoard_most := 0

@export_group("Pace")
## 技能冷却减几成、减多少步，取减得多的那个；最短不低于 cool_least，本来就更短的不动。
@export var cool_cut := 0.0
@export var cool_cut_ticks := 0
@export var cool_least := 0
## 闪避冷却减几成。
@export var dodge_cut := 0.0
@export var attack_speed := 0.0
@export var move_speed := 0.0
## 走在浅水里再快几成。
@export var shallows_speed := 0.0

@export_group("Guard")
## 扣掉拿到那一刻几成的最大生命，换成等量的护盾；脱离战斗后从空到满要几步。
@export var guard_share := 0.0
@export var guard_mend_ticks := 0
## 护盾被打空的那一击，由打空的那一份全部吃掉。
@export var guard_swallows := false

@export_group("Blood")
## 血量低于上限的几成时，造成的伤害多乘几成，是独立的一项。
@export var low_blood := 0.0
@export var low_final := 0.0
## 这么久没受伤就开始回血，每秒回上限的几成，回到上限的几成再减 1 为止。
@export var rest_ticks := 0
@export var rest_rate := 0.0
@export var rest_to := 0.0

@export_group("Shape")
## 扇形散布收窄几成，一圈 360° 的不收。
@export_range(0.0, 1.0, 0.05) var focus := 0.0
## 武器的模型、打到的范围、打出的弹放大几成。
@export var size := 0.0
## 近战出手能把敌人的弹打回去。
@export var returns := false


## 把另一个天赋的数加进来。成组的那几样（gives、状态）由 boons.gd 按来源各记各的，这里不管。
func add(other: Resource) -> void:
	for property in other.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or property.name in [&"taste", &"offered"]:
			continue
		match property.type:
			TYPE_FLOAT, TYPE_INT:
				set(property.name, get(property.name) + other.get(property.name))
			TYPE_BOOL:
				set(property.name, get(property.name) or other.get(property.name))
