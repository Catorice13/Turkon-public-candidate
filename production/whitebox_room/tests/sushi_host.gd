extends "../room.gd"
## 测试和截图用的泗寿司对练房：参数由调用的脚本给，玩家由替身打，不看键盘。

const Kit = preload("sushi_kit.gd")

var asked := PackedStringArray(["foe=sushi"])
var kit: Kit
## 1P、2P 各用哪种打法：hugger、reader、still。
var play: Array[StringName] = [&"hugger", &"hugger"]
## 每步补满血，只看画面和流程。
var immortal := true
var crew := 0


func _init() -> void:
	super()
	live = false


func _crew(options: PackedStringArray) -> int:
	return crew if crew > 0 else super(options)


func _options() -> PackedStringArray:
	return asked


## 直接站到北房里，等它关门开战。
func enter() -> void:
	var fighters := session.battle.fighters
	for i in fighters.size():
		fighters[i].global_position = Vector3(-1.5 + 3.0 * i, 0, -6.0)


## 替身按“场地正中在原点”来想，这里把整场挪过去再挪回来太麻烦，只用贴身打和站着不动两种。
func _let_through(frames: Array) -> Array:
	if not session.fighting():
		return frames.map(func(_f: Variant) -> Variant: return kit.frame())
	var out := []
	for fighter in session.battle.fighters:
		if immortal:
			fighter.hp = fighter.def.max_hp
		out.append(kit.call(play[fighter.slot % play.size()], session.battle, fighter))
	return out
