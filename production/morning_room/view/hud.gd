extends "../../dungeon_floor/view/floor_hud.gd"
## 样板房的界面：沿用整层地牢，只换标题、按键说明和单向门的提示。

const SampleWorld = preload("../sample_world.gd")
const ROOM_HELP := "WASD 移动 · 鼠标瞄准 · 左键连招，按住蓄力 · 右键技能 · 空格闪避 · F 按住救援和互动\n手柄按 Start 加入：左摇杆移动，右摇杆瞄准，RT/RB 攻击，LT/LB 技能，A 闪避，X 救援和互动\nF2 方向键 2P 加入（小键盘 1 攻击、2 技能、3 闪避、0 救援和互动）· 1/2 换武器 · C 换角色 · T 测试道具 · G 格挡\nR 从头再来 · N 换一个目的地再来 · F1 隐藏提示 · F3 帧率 · F4 觉得不对劲时按一下，会记进日志"


func _init() -> void:
	super()
	title = "早市样板房"
	help = ROOM_HELP


func _prompts() -> void:
	var place := dungeon.world as SampleWorld
	if place == null:
		super._prompts()
		return
	if dungeon.fighting() or dungeon.get("turning"):
		return
	for spot in place.spots:
		if not dungeon.battle.fighters.any(func(f: Fighter) -> bool: return spot.near(f)):
			continue
		var at := camera.unproject_position(spot.at + Vector3.UP * 1.7)
		_text(at - Vector2(130, 0), "按住 F（手柄 X）%s" % PROMPTS[spot.kind], 16, INK, 260, true)
		var held := 0
		for slot: int in spot.held:
			held = maxi(held, spot.held[slot])
		if held > 0:
			draw_arc(at + Vector2(0, 26), 14, 0, TAU, 32, Color(0, 0, 0, 0.2), 5.0, true)
			draw_arc(at + Vector2(0, 26), 14, -PI * 0.5, -PI * 0.5 + TAU * held / spot.HOLD_TICKS, 32, Color("49b58c"), 5.0, true)
	for fighter in dungeon.battle.living():
		var past := dungeon.past_line(fighter)
		if past > -4.5 and past < 1.5:
			_text(Vector2(size.x * 0.5 - 190, size.y - 92), "站进积水：水里的地方会翻到脚下，不能原路回来", 16, INK, 380, true)
			break
