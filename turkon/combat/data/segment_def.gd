class_name SegmentDef
extends Resource
## 一招里的一段：从 from_tick 起，到下一段开始或整招结束为止。
## 打击窗口仍写在 ActionDef.strikes 里，用整招的步数。这里只管这段时间身体怎么动、往哪走、会不会被打中。

enum Goal {
	## 朝身前。
	FRONT,
	## 朝提交时锁定的瞄准处，最多走到离它 gap 米。
	AIM,
	## 每段开始时现找一个敌人穿过去，规则见 battle.pick。没有敌人就朝瞄准方向。
	FOES,
}

@export_range(1, 1200) var from_tick := 1
## 身体动作，词表与 ActionDef.gesture 相同。
@export_enum("swing", "thrust", "slam", "spin", "fire", "lob", "vault", "draw", "rise") var gesture := "swing"
## 武器走法，只影响画面。strike 跟着打击范围走；plant 往地上一撑；wheel 随身翻转；chop 从头顶劈下；
## sheath 收在腰侧；draw 从腰侧划出；sweep 沿路横掠；rise 由低处挑起。
@export_enum("strike", "plant", "wheel", "chop", "sheath", "draw", "sweep", "rise") var weapon := "strike"
## 这一段打不中。带位移时还会像闪避一样穿过敌人。
@export var safe := false
## 沿路留下几道影子，只影响画面。
@export_range(0, 8) var shades := 0

@export_group("Air")
## 这一段最高离地多少米、向前翻几圈。只影响画面，判定不分高度。
@export var lift := 0.0
@export var flips := 0.0
## 只给首领的跳用：写在起跳前压扁的那一段，这一跳按目标的走向预判多少。负数照整招的 lead。
@export var lead := -1.0

@export_group("Travel")
@export var goal := Goal.FRONT
@export var travel := 0.0
@export_range(0, 300) var travel_ticks := 0
## 1 是匀速，越大越是先快后慢。
@export_range(1.0, 4.0, 0.1) var ease_out := 1.0
## AIM：停在离瞄准处多远。FOES：至少冲过敌人身后多远。
@export var gap := 0.0
## 只给 FOES：为了穿过敌人，最多比 travel 多冲多远。
@export var stretch := 0.0
