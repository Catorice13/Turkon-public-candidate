extends "../../whitebox_room/view/hud.gd"
## 整层地牢的界面：在白盒界面上加小地图、互动提示、首领血条和换层进度。

const Dungeon = preload("res://floors/dungeon_session.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const MiniMap = preload("mini_map.gd")
const INK := Color("22343a")
const PROMPTS := {&"stove": "喝汤回血", &"chest": "打开宝箱", &"shrine": "抽一支签", &"activity": "赴约"}
const FLOOR_HELP := "WASD 移动 · 鼠标瞄准 · 左键连招，按住蓄力 · 右键技能 · 空格闪避 · F 按住救援和互动\n手柄按 Start 加入：左摇杆移动，右摇杆瞄准，RT/RB 攻击，LT/LB 技能，A 闪避，X 救援和互动\nF2 方向键 2P 加入（小键盘 1 攻击、2 技能、3 闪避、0 救援和互动）· 1/2 换武器 · C 换角色 · T 测试道具 · G 格挡\nM 放大地图 · R 从本层起点重来 · N 直接换下一层 · F1 隐藏提示 · F3 帧率 · F4 觉得不对劲时按一下，会记进日志"

var dungeon: Dungeon
var map := MiniMap.new()
var floor_line := ""
var interact_label := "按住 F（手柄 X）"


func _init() -> void:
	super()
	title = "整层地牢 · 早市（占位）"
	help = FLOOR_HELP
	map.tints = COLORS
	add_child(map)


func _draw() -> void:
	if dungeon == null or dungeon.world == null:
		return
	# 打首领时收起按键提示，把上方让给血条。
	var help_wanted := help_shown
	help_shown = help_wanted and (dungeon.current == null or dungeon.current != dungeon.world.boss_room())
	super._draw()
	help_shown = help_wanted
	_text(Vector2(size.x - 240, 256), floor_line, 13, INK)
	_boss()
	_prompts()


func _boss() -> void:
	if dungeon.current == null or dungeon.current != dungeon.world.boss_room():
		return
	var row := 0
	for foe in dungeon.battle.foes:
		if foe.def.practice or foe.def.max_hp < 150.0:
			continue
		var x := size.x * 0.5 - 190
		var y := 60.0 + 34.0 * row
		_text(Vector2(x, y - 5), foe.def.label, 15, INK)
		draw_rect(Rect2(x, y, 380, 10), Color(0, 0, 0, 0.25))
		draw_rect(Rect2(x, y, 380 * maxf(foe.hp, 0.0) / foe.def.max_hp, 10), Color("c1442f"))
		row += 1


func _prompts() -> void:
	if dungeon.fighting():
		return
	for spot in dungeon.world.spots + dungeon.world.secret_spots:
		var close := dungeon.battle.fighters.any(func(f: Fighter) -> bool: return spot.near(f))
		if not close:
			continue
		var at := camera.unproject_position(spot.at + Vector3.UP * 1.7)
		if spot.kind == &"activity":
			at = camera.unproject_position(spot.at + Vector3.UP * 2.13)
		# 可疑的墙不写提示，按住之后才看得到进度。
		if PROMPTS.has(spot.kind):
			_text(at - Vector2(130, 0), interact_label + PROMPTS[spot.kind], 16, INK, 260, true)
		var held := 0
		for slot: int in spot.held:
			held = maxi(held, spot.held[slot])
		if held > 0:
			draw_arc(at + Vector2(0, 26), 14, -PI * 0.5, -PI * 0.5 + TAU, 32, Color(0, 0, 0, 0.2), 5.0, true)
			draw_arc(at + Vector2(0, 26), 14, -PI * 0.5, -PI * 0.5 + TAU * held / spot.HOLD_TICKS, 32, Color("49b58c"), 5.0, true)
	if dungeon.exit_open:
		var crew := dungeon.battle.living()
		var ready := crew.filter(func(f: Fighter) -> bool: return f.global_position.distance_to(dungeon.world.exit_at) <= Dungeon.EXIT_REACH).size()
		var at := camera.unproject_position(dungeon.world.exit_at + Vector3.UP * 2.3)
		_text(at - Vector2(170, 0), "下一层入口：所有人站进来 %d/%d" % [ready, crew.size()], 17, INK, 340, true)
	for fighter in dungeon.battle.living():
		var past := dungeon.past_line(fighter)
		if past > -6.0 and past < 0.0:
			var line := dungeon.world.plan.one_way().along(dungeon.world.one_way_line())
			var at := camera.unproject_position(dungeon.world.solid(line[0]) + Vector3.UP * 2.0)
			_text(at - Vector2(170, 0), "单向门：过去就不能原路回来" if dungeon.battle.fighters.size() == 1 else "单向门：有人过去，全队都会跟过去", 16, INK, 340, true)
			break
