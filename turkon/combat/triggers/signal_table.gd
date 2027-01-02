extends RefCounted
## 信号登记表。没登记的信号发不出去；登记时必须选一类，选了哪类就守哪类的规矩。
## 新增信号只要在 table 里加一行，trigger_test 会自动把它也查一遍。

enum {
	ACT,     ## 主动行为：玩家自己做的一次动作，起一本新账。
	PULSE,   ## 等效主动行为：持续状态每满一份算一次新的主动行为，次数不受限。
	RESULT,  ## 结果：某次行为造成的事，由道具引起时自动算进那条连锁。
	REWARD,  ## 奖励：只出效果的道具也能引发，木桩不能；它引出的事不再触发任何东西。
}

static var table := {
	&"attack": ACT,          ## 一次攻击越过提交点
	&"skill": ACT,           ## 放出配方技能
	&"dodge": ACT,           ## 开始闪避
	&"moved": ACT,           ## 从站立变成移动
	&"stopped": ACT,         ## 从移动变成站立
	&"moved_far": PULSE,     ## 每主动移动 n 米
	&"still": PULSE,         ## 每站立 n 步
	&"hit": RESULT,          ## 打中敌人
	&"kill": RESULT,         ## 击杀时，木桩也算
	&"block": RESULT,        ## 近战切碎或拍回子弹
	&"whiff": RESULT,        ## 一次出手全部落空
	&"perfect_dodge": RESULT,
	&"struck": RESULT,       ## 受击：被外来攻击打中，不管掉没掉血
	&"wounded": RESULT,      ## 受击并且受伤
	&"self_hurt": RESULT,    ## 自己烧血
	&"healed": RESULT,       ## 真的回了血
	&"revived": RESULT,      ## 倒下后自己站起来。队友救起、换层站起、重开都不算
	&"kill_reward": REWARD,  ## 击杀奖励
}
