extends RefCounted
## 命中和行为的来源标签，次序与 trigger_rule.gd 里的勾选项一致。

const MELEE := 1
const RANGED := 2
const WEAPON := 4
const SHOT := 8
const COMBO := 16
const CHARGE := 32
const SKILL := 64
## 由道具造成。
const FOOD := 128

## 敌人身上的状态。
const OIL := 1


## 一次出手的标签。来源（近战或远程）与种类（连招、蓄力、技能）分开记。
static func of_attack(source: StringName, kind: StringName) -> int:
	var tags := WEAPON | (MELEE if source == &"melee" else RANGED)
	match kind:
		&"combo":
			tags |= COMBO
		&"charge":
			tags |= CHARGE
		&"skill":
			tags |= SKILL
	return tags
