extends RefCounted
## 目前做好的全部天赋，按辣、甜、酸、苦、咸排。新天赋加一个 .tres，再写进这里。

const TalentDef = preload("../../data/talent_def.gd")

const ALL: Array[TalentDef] = [
	preload("shang.tres"), preload("hen.tres"), preload("ma.tres"), preload("chang.tres"),
	preload("xiu.tres"), preload("du.tres"), preload("chun.tres"), preload("sheng.tres"),
	preload("xing.tres"), preload("xun.tres"), preload("fan.tres"),
	preload("tian.tres"), preload("kai.tres"), preload("cai.tres"), preload("qing.tres"),
	preload("dong.tres"), preload("xia.tres"), preload("qiu.tres"),
]


static func of(id: StringName) -> TalentDef:
	for def in ALL:
		if def.id == id:
			return def
	return null
