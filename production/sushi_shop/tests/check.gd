extends SceneTree
## 无画面检查：脚本能不能解析、GLB 读回来零件和表情齐不齐。几秒跑完：
## Godot --headless --path turkon --script ../production/sushi_shop/tests/check.gd

const Look = preload("../../enemies/sushi_four/look.gd")
const Shop = preload("../view/shop.gd")
const Belt = preload("../view/belt.gd")
const PIECES: Array[StringName] = [&"MangoSlice", &"SmallRoe", &"BigRoe", &"Pit", &"JuiceBomb", &"NoriStar", &"GuardFlake", &"GuardTile", &"SugarCoat", &"ServingDome", &"DizzyStar"]


func _initialize() -> void:
	var bad := 0
	for kind: StringName in Look.FILES:
		var one := Look.figure(kind)
		for word: String in ["Seat", "Board", "Torso", "Body", "Topping", "Scraps", "ScrapBits", "Face", "Eye_R", "Hand_L", "Hand_R"]:
			if one.find_child(word, true, false) == null:
				bad += 1
				print(kind, " 缺 ", word)
		var hand: Node3D = one.find_child("Hand_L", true, false)
		if not hand.position.is_equal_approx(Vector3(0.84, 0.36, 0.24)):
			bad += 1
			print(kind, " 手的位置不对 ", hand.position)
		for word in Look.MOODS:
			Look.mood(one, word)
			var shown := one.find_child("Face", true, false).find_children("*", "MeshInstance3D", true, false).filter(func(p: Node3D) -> bool: return p.visible)
			if shown.is_empty():
				bad += 1
				print(kind, " 没有表情 ", word)
		Look.bend(one, 1.0, 1.0)
		Look.rage(one, 1.0)
		one.free()
	for word in PIECES:
		Look.piece(word).free()
	var ring := Belt.rounded(Vector2(9.0, 7.0))
	print("圆角转台 ", ring.size(), " 个点")
	Look.forget()
	print("合格" if bad == 0 else "不合格 %d 处" % bad)
	quit(bad)
