extends RefCounted
## 「泗寿司」这首曲子什么时候放哪一段。只看战斗到了哪一步，不影响规则，也不看血量，所以重置数值以后不用再调。
##   店外       喇叭里的爵士小调
##   开场演出   每个重音踩在灯、餐罩和亮相的那一步上
##   混战       四只各弹一件乐器，倒一只就少一件；倒得越多，底子越猛
##   最后一只   爆火那一步换成它自己的曲风，由低推到高潮，久了在后面几段里绕
##   绝技       曲子不停，只压低一点让提示音透出来。狂暴里绝技占一半以上的时间，停下来那一分钟就永远放不完
##   打赢       收尾和弦，几秒后喇叭又响起来

const Deck = preload("../music/deck.gd")

const DIR := "res://../production/music/sushi/game/"
## 混战的分轨，第 0 条是鼓、贝斯和节奏吉他。
const BAND: Array[StringName] = [&"", &"mango", &"roe", &"eel", &"avocado"]
## 一小节多少秒。
const BAR := {&"fight": 1.6, &"mango": 2.0, &"roe": 4.0 / 3.0, &"eel": 1.6, &"avocado": 2.4}
## 狂暴每一段前面的引子，第 0 小节正好是爆火那一步。
const PRE := 1.5
const FILES := {
	&"shop": [DIR + "shop.ogg", 2.5, 0.0],
	&"intro_full": [DIR + "intro_full.ogg", -1.0, 0.0],
	&"intro_brief": [DIR + "intro_brief.ogg", -1.0, 0.0],
	&"fight": [[DIR + "fight_back.ogg", DIR + "fight_mango.ogg", DIR + "fight_roe.ogg", DIR + "fight_eel.ogg", DIR + "fight_avocado.ogg"], 64 * 1.6, 0.0],
	&"mango": [DIR + "mango.ogg", PRE + 8 * 2.0, 0.0],
	&"roe": [DIR + "roe.ogg", PRE + 8 * 4.0 / 3.0, 0.0],
	&"eel": [DIR + "eel.ogg", PRE + 8 * 1.6, 0.0],
	&"avocado": [DIR + "avocado.ogg", PRE + 4 * 2.4, 0.0],
	&"end": [DIR + "end.ogg", 6.9, 0.0],
}
## 混战三层各从第几小节开始、各有多长。
const PART := 32
const LAYERS := 3
## 两小节一句，到了句边才换；过了边多少小节以内还算赶上。
const PHRASE := 2
const LATE := 0.25
## 场上还剩几只时，剩下的乐器各加几分贝，人少了也顶得住底子。
const LIFT := [4.0, 4.0, 2.5, 1.0, 0.0]
## 放绝技时压低几分贝。
const UNDER := -2.5
## 和演出差多少秒就重新对上；刚对过的一秒内不再对。
const DRIFT := 0.2
const DT := 1.0 / 60.0

## 刚换到哪里，写进日志用；取走就清空。
var news := ""

var _deck: Node
var _clock := -1.0
var _aligned := 0
var _ticks := 0
## 离爆火还有几步，-1 是没在引燃。
var _fuse := -1


func _init(deck: Node) -> void:
	_deck = deck


## 每步一次。now 由 room.gd 的 moment() 给：
##   where：shop 还没开打；intro 开场演出（clock 第几步，brief 是不是短的）；fight 混战（down 倒下的是谁）；
##          rage 最后一只（who 是谁，ultimate 是不是正放绝技）；won 打赢；lost 全员倒下；wait 保持现状
## events 是这一步的战斗事件。
func step(now: Dictionary, events: Array = []) -> void:
	_ticks += 1
	if _fuse >= 0:
		_fuse -= 1
	for e: Dictionary in events:
		if e.kind == &"enraged":
			_fuse = int(e.ticks)
	match now.where:
		&"shop":
			if _deck.piece != &"shop":
				_start(&"shop", 0.0, 1.2, 0.8, "店外的爵士")
		&"intro":
			_follow(&"intro_brief" if now.brief else &"intro_full", now.clock * DT)
		&"fight":
			if _deck.piece != &"fight":
				_start(&"fight", 0.0, 0.0, 0.35, "混战")
			_fight(now.down)
		&"rage":
			_rage(now.who)
		&"won":
			if _deck.piece != &"end" and _deck.piece != &"":
				_start(&"end", 0.0, 0.0, 0.08, "收尾")
		&"lost":
			if _deck.piece != &"":
				_deck.stop(1.4)
				news = "渐隐"
	if now.where != &"intro":
		_clock = -1.0
	if now.where != &"rage":
		_fuse = -1
	_deck.duck(UNDER if now.get("ultimate", false) else 0.0)


## 现在在第几小节。
func bar() -> float:
	return (_deck.at() - (PRE if _deck.piece in BAND else 0.0)) / BAR.get(_deck.piece, 1.0)


## 在听哪一段，给日志用。
func label() -> String:
	if _deck.piece == &"":
		return "没有音乐"
	var name: String = {&"shop": "爵士", &"intro_full": "开场", &"intro_brief": "短开场", &"fight": "混战", &"mango": "芒果·迪斯科放克", &"roe": "鱼籽·三味线速度金属",
		&"eel": "鳗鱼·海盗金属", &"avocado": "牛油果·重型律动", &"end": "收尾"}[_deck.piece]
	return "音乐 %s 第 %.1f 秒" % [name, _deck.at()] + ("，第 %.1f 小节" % bar() if BAR.has(_deck.piece) else "")


func _start(piece: StringName, from: float, rise: float, fall: float, words: String) -> void:
	_deck.play(piece, from, rise, fall)
	_aligned = _ticks
	news = words


## 跟着开场演出走：跳过演出或电脑卡了一下，音乐也跳到同一刻。
func _follow(piece: StringName, clock: float) -> void:
	if _deck.piece != piece:
		_start(piece, clock, 0.0, 0.1, "开场")
	else:
		var skipped := _clock >= 0.0 and absf(clock - _clock) > 0.1
		if skipped or (absf(_deck.at() - clock) > DRIFT and _ticks - _aligned > 60):
			_start(piece, clock, 0.02, 0.06, "开场，重新对拍")
	_clock = clock


func _fight(down: Array) -> void:
	for i in range(1, BAND.size()):
		var out: bool = BAND[i] in down
		_deck.blend(&"fight", i, Deck.SILENT if out else LIFT[BAND.size() - 1 - down.size()], 0.5 if out else 0.3)
	var want := mini(down.size(), LAYERS - 1)
	var b := bar()
	var here := floori((b + 0.02) / PART)
	if here == want + 1 and here < LAYERS and b < here * PART + 0.5:
		# 这一层放完了还没倒，绕回这一层的开头。
		_deck.leap(here * PART * BAR.fight, want * PART * BAR.fight)
		news = "混战第 %d 层再绕一圈" % (want + 1)
	elif here < want:
		var to := want * PART
		var edge := roundi(b / PHRASE) * PHRASE
		if edge != to and b >= edge - 0.02 and b <= edge + LATE:
			_deck.leap(edge * BAR.fight, to * BAR.fight)
			news = "混战第 %d 层" % (want + 1)


func _rage(who: StringName) -> void:
	if _deck.piece == who:
		return
	if _fuse < 0:
		_start(who, PRE, 0.0, 0.1, "狂暴")
	elif _fuse * DT <= PRE:
		# 引子有一秒半，提前点着的就等一等。
		_start(who, PRE - _fuse * DT, 0.0, 0.1, "狂暴")
