extends Node
## 试玩日志：帧率、卡顿和战斗过程，写进 production 下各入口自己的 logs/，一局一个文件。
## 逐行落盘，中途崩溃也不丢。只读战斗状态，不影响规则。不写用户名和本机路径。

const Fighter = preload("res://combat/fighter.gd")
const Sushi = preload("res://combat/foes/sushi.gd")
const Models = preload("view/models.gd")
const Statuses = preload("res://combat/statuses.gd")
const PIPELINES := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW]
const EVERY_MS := 5000.0
## 一帧超过平时的 2.5 倍，且超过 40 毫秒，记作一次卡顿。
const SLOW := 2.5
const SLOW_MS := 40.0
## 平时的水平取最近这么多帧的中位数，攒够 LEARN 帧才开始判断。
const RECENT := 60
const LEARN := 15
## 画面比规则晚几帧才画出来，对原因时往回看这么多帧。
const LOOK_BACK := 5


## 引擎报的错误和警告。可能来自别的线程，先攒着，由主线程写。
class ErrorTap:
	extends Logger
	var _lock := Mutex.new()
	var _lines: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		_lock.lock()
		_lines.append("%s %s（%s:%d）" % ["警告" if type == ERROR_TYPE_WARNING else "错误", rationale if rationale != "" else code, file.get_file(), line])
		_lock.unlock()

	func take() -> Array[String]:
		_lock.lock()
		var out := _lines
		_lines = []
		_lock.unlock()
		return out


var room: Node3D
var folder := "whitebox_room/logs"
var title := "白盒战斗房试玩日志"
var path := ""
## 右上角显示的文字。
var text := ""

var _file: FileAccess
var _errors := ErrorTap.new()
var _error_count := 0
var _began := 0
var _measuring := false
var _last := 0
var _recent := PackedFloat32Array()
var _window := PackedFloat32Array()
var _window_ms := 0.0
var _logic_ms := 0.0
var _gpu_ms := 0.0
var _text_ms := 0.0
var _text_frames := 0
var _text_worst := 0.0
var _frames := 0
var _total_ms := 0.0
var _worst := 0.0
var _hitches := 0
var _compiled := 0
## 见过的东西。第一次出现的写进卡顿记录，方便对上原因。
var _seen := {}
var _fresh: Array[String] = []
var _older: Array[Array] = []
## 敌人中的每种状态：挂上几次、跳了几下、一共多少伤害。
var _ails := {}
var _sheet := {}
## 出手编号 → 这是哪一招。敌人的弹和冲击波打中人时，靠它查是哪一招放出来的。
var _moves := {}
## 有搭档的首领和它叫出来的小的：各身体掉了几层屏障、挪了几片、一下打中两个几次、小的冒出几只、清掉几只、打中人几次。
var _duel := {}
var _room_ticks := 0
## 泗寿司：每招 → 出手、命中、被躲、被打掉各几次；三种窗口、打错分身、翻板各几次。
var _bouts := {}
var _windows := {}
var _slipped := {}
## 早市第二批的敌人：哪次出手打中过人。出手编号 → 哪一招。没打中过的就算被躲开。
var _open_throws := {}
## 锅盔的盾挡下几次、碎了几次，茶叶蛋弹了几次。
var _plates := {}
## 每招打掉的是什么，写进日志的说法。
const CUTS := {&"小鱼籽": "打爆", &"大鱼籽": "打爆", &"甩头飞片": "打落", &"滚核保龄": "打回", &"果核对攻": "打回", &"转盘合击 · 果核": "打回", &"转盘合击 · 飞片": "打落"}
## 这几只和泗寿司一样，每招分开数出手、命中和被躲开。
const COUNTED: Array[StringName] = [&"egg", &"guokui", &"sweet_douhua", &"salty_douhua", &"roujiamo", &"chunjuan", &"tangsanjiao"]
const HOWS := {&"slices": "打落飞片", &"big_roe": "头上打爆大鱼籽", &"shades": "认出真身", &"crash": "引到场边翻板", &"bowl": "果核打回去撞到它", &"duel": "赢下对攻"}

func open(target: Node3D, options: PackedStringArray, seed_used: int) -> void:
	room = target
	_began = Time.get_ticks_usec()
	var home := Models.production() + folder
	DirAccess.make_dir_recursive_absolute(home)
	path = home.path_join("play_%s.txt" % Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-"))
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_warning("日志文件建不了，这局不记日志。")
	OS.add_logger(_errors)
	RenderingServer.viewport_set_measure_render_time(room.get_viewport().get_viewport_rid(), true)
	var window := DisplayServer.window_get_size()
	line("%s %s" % [title, Time.get_datetime_string_from_system(false, true)])
	line("Godot %s，%s / %s" % [Engine.get_version_info().string, RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()])
	line("显卡 %s，处理器 %s（%d 线程）" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name(), OS.get_processor_count()])
	line("窗口 %d×%d，屏幕刷新率 %.0f，垂直同步 %s" % [window.x, window.y, DisplayServer.screen_get_refresh_rate(), "开" if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED else "关"])
	line("参数 %s，随机种子 %d" % [" ".join(options) if not options.is_empty() else "无", seed_used])


func line(words: String) -> void:
	if _file == null:
		return
	var at := (Time.get_ticks_usec() - _began) / 1000000.0
	_file.store_line("[%02d:%05.2f] %s" % [int(at / 60.0), fmod(at, 60.0), words])
	_file.flush()


## 过场用时。times 是预热每件用的毫秒数。
func crossing(report: Dictionary, times: Array[Array]) -> void:
	var list := func(rows: Array) -> String: return "、".join(rows.map(func(row: Array) -> String: return "%s %.0f 毫秒" % row))
	if not times.is_empty():
		line("  预热了 %d 件：%s" % [times.size(), "、".join(times.map(func(row: Array) -> String: return row[0]))])
	line("准备完毕，用时 %.1f 秒，%d 帧，最长一帧 %.0f 毫秒" % [report.seconds, report.frames, report.worst_ms])
	line("  停得最久的几帧在这些工作之后：" + list.call(report.stalls))
	line("  最慢的几件工作：" + list.call(report.slowest))


## 准备完毕，开始计帧。
func begin() -> void:
	_measuring = true
	line("现在是%s" % Models.Wear.label())
	for fighter: Fighter in room.session.battle.fighters:
		if not fighter.weapon.cells().is_empty():
			seasoned(fighter)
	_last = Time.get_ticks_usec()
	_compiled = _compile_count()


## 过场期间不计帧，准备工作占的时间另有记录。
func pause() -> void:
	_measuring = false


func mark() -> void:
	line("★ 玩家按下 F4：%s" % _scene())


func _exit_tree() -> void:
	OS.remove_logger(_errors)
	if _file == null:
		return
	_write_errors()
	_write_sheet("结束时")
	if _frames > 0:
		line("合计 %d 帧，平均 %.0f 帧/秒，最慢一帧 %.0f 毫秒，卡顿 %d 次，错误和警告 %d 条" % [_frames, _frames * 1000.0 / maxf(_total_ms, 0.001), _worst, _hitches, _error_count])
	_file.close()
	_file = null


# --- 帧 -----------------------------------------------------------------

func _process(_delta: float) -> void:
	_write_errors()
	if not _measuring:
		return
	# 不用 delta：引擎会把它抹平，长卡顿看不出来。
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_frames += 1
	_total_ms += ms
	_worst = maxf(_worst, ms)
	_window.append(ms)
	_window_ms += ms
	_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(room.get_viewport().get_viewport_rid())
	var compiled := _compile_count()
	var usual := _median()
	_older.append(_fresh)
	_fresh = []
	if _recent.size() >= LEARN and ms > maxf(SLOW_MS, usual * SLOW):
		_hitches += 1
		var first := []
		for some in _older:
			first.append_array(some)
		line("!! 卡顿 %.0f 毫秒（平时 %.0f）。刚刚第一次出现：%s。新编译管线 %d 条。%s" % [ms, usual, "、".join(first) if not first.is_empty() else "无", compiled - _compiled, _scene()])
	_recent.append(ms)
	if _recent.size() > RECENT:
		_recent.remove_at(0)
	if _older.size() > LOOK_BACK:
		_older.pop_front()
	_compiled = compiled
	_show(ms)
	if _window_ms >= EVERY_MS:
		_write_window()


func _median() -> float:
	var sorted := _recent.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0


func _show(ms: float) -> void:
	_text_ms += ms
	_text_frames += 1
	_text_worst = maxf(_text_worst, ms)
	if _text_ms >= 500.0:
		text = "%.0f 帧  最慢 %.0f 毫秒" % [_text_frames * 1000.0 / _text_ms, _text_worst]
		_text_ms = 0.0
		_text_frames = 0
		_text_worst = 0.0


func _write_window() -> void:
	var sorted := _window.duplicate()
	sorted.sort()
	var slow := sorted.slice(sorted.size() - maxi(1, sorted.size() / 100))
	var slow_ms := 0.0
	for ms in slow:
		slow_ms += ms / slow.size()
	line("%.0f 帧/秒，最慢 %.1f 毫秒，最慢 1%% 平均 %.1f；规则最慢 %.1f，显卡平均 %.1f；%s；绘制 %d 次，显存 %.0f MB" % [
		_window.size() * 1000.0 / _window_ms, sorted[-1], slow_ms, _logic_ms, _gpu_ms / _window.size(), _scene(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	_window.clear()
	_window_ms = 0.0
	_logic_ms = 0.0
	_gpu_ms = 0.0


static func _compile_count() -> int:
	var sum := 0
	for monitor: Performance.Monitor in PIPELINES:
		sum += int(Performance.get_monitor(monitor))
	return sum


func _scene() -> String:
	var battle: Node3D = room.session.battle
	return "%s，玩家 %d，敌人 %d，飞行物 %d%s" % [Models.Wear.label(), battle.fighters.size(), battle.enemies_left(), battle.shots.size(), "，战斗中" if room.session.fighting() else ""]


func _write_errors() -> void:
	for words in _errors.take():
		_error_count += 1
		if _error_count <= 50:
			line(words)


# --- 战斗 ---------------------------------------------------------------

## 每个规则步调用一次。logic_ms 是这一步规则用掉的时间。
func step(events: Array, logic_ms: float) -> void:
	_logic_ms = maxf(_logic_ms, logic_ms)
	_room_ticks += 1
	for e: Dictionary in events:
		match e.kind:
			&"foe_enter":
				_first("敌人 " + e.foe.def.label)
				if e.foe.keeper != null:
					_count("came")
			&"foe_down":
				if e.foe.keeper != null:
					_count("cleared")
			&"both_hit":
				_first("一下打中两个身体")
				_count("both")
			&"shield_moved":
				_first("屏障挪给碗")
				_count("moved")
			&"shed":
				line("%s 甩面后 %.1f 血，余 %d 张" % [e.foe.def.label, e.hp, e.sheets])
			&"topping_off":
				_opening(e.foe, "掉料（%s）" % HOWS.get(e.how, e.how), e.ticks)
			&"enraged":
				line("%s 进入狂暴，%.0f 血" % [e.foe.def.label, e.foe.hp])
			&"sushi_down":
				line("%s 倒下，还剩 %d 只" % [e.foe.def.label, e.left])
			&"ride":
				line("一起跳上传送带")
			&"slice_down":
				_bout(&"转盘合击 · 飞片" if e.get("row", false) else &"甩头飞片", "cut")
			&"roe_burst":
				_bout(&"大鱼籽", "cut")
				line("大鱼籽%s被打爆" % ("还在头上就" if e.head else "飞出来以后"))
			&"roe_pop":
				if e.get("cut", false):
					_bout(&"小鱼籽", "cut")
			&"pit_back":
				_bout(&"果核对攻" if e.has("returns") else (&"转盘合击 · 果核" if e.foe.move != &"bowl" else &"滚核保龄"), "cut")
			&"pit_break":
				if e.has("target"):
					line("打回去的果核撞到 %s，剩 %.0f 血" % [e.target.def.label, e.target.hp])
			&"fooled":
				line("第 %d 次打中假的影分身" % e.nth)
			&"plate_broken":
				line("%s 的饼盾碎了，本体剩 %.0f 血" % [e.foe.def.label, e.foe.hp])
				_plates["broken"] = _plates.get("broken", 0) + 1
			&"bounce":
				_plates["bounce"] = _plates.get("bounce", 0) + 1
			&"shocked":
				line("对泼时倒下一只，%s 愣 %.1f 秒" % [e.foe.def.label, e.ticks / 60.0])
			&"broken":
				if e.foe is Sushi:
					_opening(e.foe, "破韧", e.ticks)
					continue
				line("%s 第 %d 次破韧，倒 %.1f 秒，剩 %.0f 血" % [e.foe.def.label, e.nth, e.ticks / 60.0, e.foe.hp])
			&"changing":
				line("%s 血条打空，锁在 1 滴，进入转换 %.1f 秒，之后换第二阶段" % [e.foe.def.label, e.ticks / 60.0])
			&"spent":
				if e.foe is Sushi:
					_opening(e.foe, "转晕", e.ticks)
					continue
				line("%s 打完一轮累瘫，剩 %.0f 血" % [e.foe.def.label, e.foe.hp])
			&"cracked":
				line("%s 的屏障打碎，瘫倒 %.1f 秒，剩 %.0f 血" % [e.foe.def.label, e.ticks / 60.0, e.foe.hp])
			&"shield_back":
				line("%s 的屏障长回，两边一共 %d 层" % [e.foe.def.label, e.layers])
			&"seeds":
				_first("水镜花生")
			&"seed_burst":
				_first("水镜花生爆开")
			&"wave":
				_first("冲击波 " + e.wave.def.id)
			&"fire":
				_first("飞行物 " + e.shot.id)
			&"commit":
				if e.run.owner is Fighter:
					_first("%dP 出手（%s）" % [e.run.owner.slot + 1, e.run.owner.weapon.def.label])
					_add(e.run.owner, "swings")
					_tally(e.run.owner, "moves", e.run.def.label)
				else:
					_first("%s出手（预警圈）" % e.run.owner.def.label)
					_moves[e.run.id] = e.run.def.label
					if e.run.owner is Sushi:
						_bout(e.run.def.label, "thrown")
					elif e.run.owner.def.id in COUNTED:
						var move := StringName("%s·%s" % [e.run.owner.def.label, e.run.def.label])
						_bout(move, "thrown")
						_bout(move, "missed")
						_open_throws[e.run.id] = move
					if _moves.size() > 200:
						_moves.erase(_moves.keys()[0])
			&"hit":
				_hit(e)
			&"status_on":
				if e.fresh:
					var name_of := Statuses.of(e.status).label
					_first("状态：%s" % name_of)
					if e.target is Fighter:
						_add(e.target, "caught")
						line("%dP 中了%s" % [e.target.slot + 1, name_of])
					else:
						_ails[name_of] = _ails.get(name_of, Vector3i.ZERO) + Vector3i(1, 0, 0)
			&"status_bite":
				if e.target is Fighter:
					_add(e.target, "gnawed", e.lost)
				else:
					var name_of := Statuses.of(e.status).label
					_ails[name_of] = _ails.get(name_of, Vector3i.ZERO) + Vector3i(0, 1, roundi(e.amount))
			&"dodge":
				_add(e.fighter, "dodges")
			&"perfect_dodge":
				_first("完美闪避")
				_add(e.fighter, "perfect")
			&"trigger":
				_first("道具 " + e.by)
				_add(room.session.battle.fighters[e.slot], "triggers")
				_tally(room.session.battle.fighters[e.slot], "fired", e.by)
			&"cut", &"reflect":
				_first("挡子弹")
				if e.owner is Fighter:
					_add(e.owner, "blocks")
			&"down":
				_add(e.fighter, "downs")
				line("%dP 倒地" % (e.fighter.slot + 1))
			&"revive":
				line("%dP 起身" % (e.fighter.slot + 1))
			&"revived":
				_add(e.fighter, "risen")
				line("%dP 靠 %s 自己站起来，满血上限的 %d%%" % [e.fighter.slot + 1, e.by, roundi(100.0 * e.fighter.hp / e.fighter.def.max_hp)])
			&"guard_hit":
				_first("护盾挡下")
				_add(e.fighter, "soaked", e.amount)
				_add(e.fighter, "guards_broken", 1 if e.broken else 0)
			&"wheel":
				_first("春卷挥砍")
			&"wall_bounce":
				_first("弹撞墙折返")
				if e.shot.owner is Fighter:
					_add(e.shot.owner, "bounces")
			&"room_locked":
				_write_sheet("进房前")
				_first("房间关门")
				line("进入战斗房 %s" % e.room.id)
			&"room_cleared":
				_write_sheet("清场 %s，用时 %.1f 秒" % [e.room.id, _room_ticks / 60.0])
			&"wiped":
				_write_sheet("全员倒下，这间打了 %.1f 秒" % (_room_ticks / 60.0))
			&"restarted":
				_write_sheet("重来前")
				line("回到起点")


func _hit(e: Dictionary) -> void:
	if e.target is Fighter and is_instance_valid(e.get("owner")) and e.owner is Sushi:
		_against(e)
	elif e.target is Fighter and _open_throws.has(e.get("action", 0)):
		_counted(e)
	if not e.dealt:
		return
	if e.has("plate"):
		_plates["blocked"] = _plates.get("blocked", 0) + 1
	_first("命中数字（%s）" % ("武器" if e.by == &"" else "道具"))
	if e.target is Fighter:
		_add(e.target, "hurt")
		_add(e.target, "lost", e.lost)
		var from: Variant = e.get("owner")
		var by := "死后留下的飞行物" if e.has("shot") else "其他"
		if is_instance_valid(from) and from.get("def") != null and "label" in from.def:
			by = _name_of(from)
			if _moves.get(e.get("action", 0), "") != "":
				by += "·" + _moves[e.action]
			if e.has("wave"):
				by += "的冲击波"
			if from.get("keeper") != null:
				_count("stung")
		_tally(e.target, "by", by)
	elif e.get("chipped", false):
		var peeled: Dictionary = _duel.get_or_add("peeled", {})
		peeled[_name_of(e.target)] = peeled.get(_name_of(e.target), 0) + 1
	if e.get("owner") is Fighter and not e.target is Fighter:
		_add(e.owner, "hits" if e.by == &"" else "item_hits")
		_add(e.owner, "damage" if e.by == &"" else "item_damage", e.amount)
		if e.get("crit", false):
			_first("暴击")
			_add(e.owner, "crits")


## 泗寿司的一下：打中了，或者被冲刺躲开。同一下擦过去会连着报好几步，隔半秒以上才算又一次。
func _against(e: Dictionary) -> void:
	var move := StringName(_moves.get(e.get("action", 0), "其他"))
	if e.dealt:
		_bout(move, "landed")
	elif e.target.dodging():
		var key := [move, e.target.slot]
		if _room_ticks - _slipped.get(key, -100) > 30:
			_bout(move, "slipped")
		_slipped[key] = _room_ticks


## 茶叶蛋、锅盔、豆花的一下。出手时先算“没打中”，真打中人了再划掉，所以走开躲掉的也算躲开。
func _counted(e: Dictionary) -> void:
	var move: StringName = _open_throws[e.action]
	if e.dealt:
		_bout(move, "landed")
		if move != &"" and not _slipped.has([e.action, "hit"]):
			_slipped[[e.action, "hit"]] = 0
			_bout(move, "missed", -1)
	elif e.target.dodging():
		var key := [e.action, e.target.slot]
		if not _slipped.has(key):
			_bout(move, "slipped")
		_slipped[key] = _room_ticks


func _bout(move: StringName, what: String, by := 1) -> void:
	var row: Dictionary = _bouts.get_or_add(move, {})
	row[what] = row.get(what, 0) + by


func _opening(foe: Node3D, what: String, ticks: int) -> void:
	line("%s %s %.1f 秒，剩 %.0f 血" % [foe.def.label, what, ticks / 60.0, foe.hp])
	_windows[what] = _windows.get(what, 0) + 1


## 领头的那个定义里写着两个身体的名字，分开记时只用它自己的那一半。
static func _name_of(body: Node3D) -> String:
	# 血条上两个阶段同名，日志里要分得出打的是碗还是花生之心。
	if body.def.get("id") == &"qingtuan_bowl":
		return "青团碗"
	return body.def.label if "label" in body.def else "其他"


func _count(what: String) -> void:
	_duel[what] = _duel.get(what, 0) + 1


func _first(what: String) -> void:
	if not _seen.has(what):
		_seen[what] = true
		_fresh.append(what)


func _of(fighter: Fighter) -> Dictionary:
	return _sheet.get_or_add(fighter.slot, {"weapon": fighter.weapon.def.label})


func _add(fighter: Fighter, key: String, amount := 1.0) -> void:
	var row := _of(fighter)
	row[key] = row.get(key, 0.0) + amount


## 按名字分开数。
func _tally(fighter: Fighter, key: String, what: String) -> void:
	var list: Dictionary = _of(fighter).get_or_add(key, {})
	list[what] = list.get(what, 0) + 1


## 换过酱。之前的统计先写掉，免得两套酱混在一起。
func seasoned(fighter: Fighter) -> void:
	_write_sheet("换酱前")
	line("%dP %s的酱：%s" % [fighter.slot + 1, fighter.weapon.base.label, "，".join(fighter.weapon.sauces.map(func(sauce: Resource) -> String: return sauce.label if sauce != null else "空"))])


## 写下从上一次到现在每名玩家的统计，然后清零。
func _write_sheet(title: String) -> void:
	if not _sheet.is_empty():
		line(title)
	for slot: int in _sheet:
		var row: Dictionary = _sheet[slot]
		var n := func(key: String) -> int: return roundi(row.get(key, 0.0))
		var by := PackedStringArray()
		for who: String in row.get("by", {}):
			by.append("%s %d 次" % [who, row.by[who]])
		line("  %dP %s：出手 %d，命中 %d（伤害 %d），道具触发 %d、命中 %d（伤害 %d），闪避 %d（完美 %d），挡弹 %d，挨打 %d%s，掉血 %d，倒地 %d" % [
			slot + 1, row.weapon, n.call("swings"), n.call("hits"), n.call("damage"), n.call("triggers"), n.call("item_hits"), n.call("item_damage"),
			n.call("dodges"), n.call("perfect"), n.call("blocks"), n.call("hurt"), "（%s）" % "，".join(by) if not by.is_empty() else "", n.call("lost"), n.call("downs")])
		if ["crits", "soaked", "guards_broken", "risen", "bounces"].any(func(key: String) -> bool: return n.call(key) > 0):
			line("    暴击 %d 次，护盾挡下 %d 点、碎 %d 次，自己站起来 %d 次，弹反弹 %d 次" % [n.call("crits"), n.call("soaked"), n.call("guards_broken"), n.call("risen"), n.call("bounces")])
		for pair: Array in [["moves", "各招"], ["fired", "各触发"]]:
			if row.has(pair[0]):
				line("    %s：%s" % [pair[1], "，".join(row[pair[0]].keys().map(func(what: String) -> String: return "%s %d" % [what, row[pair[0]][what]]))])
		if n.call("caught") > 0:
			line("    自己中状态 %d 次，被跳掉血 %d" % [n.call("caught"), n.call("gnawed")])
	if not _ails.is_empty():
		line("  敌人中的状态：%s" % "，".join(_ails.keys().map(func(what: String) -> String: return "%s %d 次（跳 %d 下，伤害 %d）" % [what, _ails[what].x, _ails[what].y, _ails[what].z])))
	if not _duel.is_empty():
		var peeled: Dictionary = _duel.get("peeled", {})
		var n := func(key: String) -> int: return _duel.get(key, 0)
		line("  屏障：%s，挪给碗 %d 片；一下打中两个 %d 次；小青团冒出 %d 只、被清掉 %d 只、打中人 %d 次" % [
			"，".join(peeled.keys().map(func(who: String) -> String: return "%s掉 %d 层" % [who, peeled[who]])) if not peeled.is_empty() else "没打掉过",
			n.call("moved"), n.call("both"), n.call("came"), n.call("cleared"), n.call("stung")])
	for move: StringName in _bouts:
		var row: Dictionary = _bouts[move]
		if row.has("missed"):
			line("  %s：出手 %d，打中人 %d 下，整招被躲开 %d 次（冲刺穿过 %d 次）" % [move, row.get("thrown", 0), row.get("landed", 0), row.missed, row.get("slipped", 0)])
			continue
		line("  %s：出手 %d，命中 %d，被冲刺躲开 %d%s" % [move, row.get("thrown", 0), row.get("landed", 0), row.get("slipped", 0),
			"，被%s %d" % [CUTS[move], row.get("cut", 0)] if CUTS.has(move) else ""])
	if not _plates.is_empty():
		line("  茶叶蛋反弹 %d 次；锅盔的盾挡下 %d 次、碎 %d 次" % [_plates.get("bounce", 0), _plates.get("blocked", 0), _plates.get("broken", 0)])
	if _bouts.values().any(func(row: Dictionary) -> bool: return not row.has("missed")):
		line("  窗口：%s" % ("，".join(_windows.keys().map(func(what: String) -> String: return "%s %d 次" % [what, _windows[what]])) if not _windows.is_empty() else "一次也没有"))
	_bouts.clear()
	_windows.clear()
	_slipped.clear()
	_plates.clear()
	_open_throws.clear()
	_sheet.clear()
	_ails.clear()
	_duel.clear()
	_room_ticks = 0
