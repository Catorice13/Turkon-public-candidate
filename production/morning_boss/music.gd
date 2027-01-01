extends RefCounted
## 「青团&花生之心」这首曲子什么时候放哪一段。只看战斗到了哪一步，不影响规则。
## 高潮不按时间等，由首领的血量叫出来，所以战斗打长打短都对得上：
##   一阶段：血还多时在平缓的部分里绕；掉到 FIRST_SHARE，等这一句唱完就推进高潮
##   二阶段：掉到 BRIDGE_SHARE 进低音铜管的桥段，桥段自己会推进高潮；掉到 LAST_SHARE 还没到高潮就直接推上去
## 每次都等到四小节一句的边上才换，所以最多晚五秒多。

const Deck = preload("../music/deck.gd")

# --- 重置数值以后调这几个 -------------------------------------------------
# 现在的血量和伤害都没平衡过，这几个只是先占位，没有照战斗时长调。

## 一阶段剩几成血进高潮。设计者定的“半血左右”。
const FIRST_SHARE := 0.5
## 二阶段剩几成血进桥段，剩几成血时不管在哪都推最后的高潮。
const BRIDGE_SHARE := 0.6
const LAST_SHARE := 0.25
## 桥段进高潮前放几小节，4 的倍数，最多 16。一小节 1.33 秒。
const BRIDGE_BARS := 16

# --- 曲子本身的结构，改曲子才动 ---------------------------------------------

const DIR := "res://../production/music/qingtuan/game/"
## 一小节多少秒：180 拍，一小节 4 拍。
const BAR := 4.0 / 3.0
const PHRASE := 4
## 过了句边多少小节以内还算赶上。
const LATE := 0.25
## 锁门到落地、血条打空到花生之心迸出来，曲子里各留了多少秒。
const WAKE := 4.5
const BURST := 2.5
## 两个阶段的第 0 小节各在文件的第几秒。二阶段迸出来以后先有两小节齐奏重击。
const ORIGIN := {&"one": WAKE, &"two": BURST + 2.0 * BAR}
const FILES := {
	&"near": [DIR + "near.ogg", 22.0 * BAR, 4.0],
	&"one": [DIR + "one.ogg", 52.5, 0.0],
	&"two": [DIR + "two.ogg", BURST + 38.0 * BAR, 0.0],
	&"end": [DIR + "end.ogg", -1.0, 0.0],
}
## 一阶段：推进从第几小节开始，血还多时绕回第几小节。
const FIRST_LIFT := 48
const FIRST_AGAIN := 16
## 二阶段：桥段从哪开始，推进从哪开始，高潮到哪，喘息后的最后一次推进从哪开始。
const BRIDGE := 32
const BRIDGE_LIFT := 48
const PEAK_END := 66
const LAST_LIFT := 82
## 和演出差多少秒就重新对上。刚对过的一秒内不再对，免得慢电脑上一直跳。
const DRIFT := 0.2

## 刚换到哪里，写进日志用；取走就清空。
var news := ""

var _deck: Node
var _clock := -1.0
var _aligned := 0
var _ticks := 0


func _init(deck: Node) -> void:
	_deck = deck


## 每步一次。where 是战斗到了哪一步，value 的意思跟着它变：
##   near 走近，还没开打；wake 苏醒演出，value 是还有几秒落地；first 一阶段，value 是血还剩几成；
##   change 换阶段，value 是演了几秒；second 二阶段，value 是血还剩几成；won 打赢；lost 全员倒下；wait 保持现状
func step(where: StringName, value := 0.0) -> void:
	_ticks += 1
	match where:
		&"near":
			if _deck.piece != &"near":
				_start(&"near", 0.0, 0.0, 0.8, "走近水池")
		&"wake":
			_follow(&"one", WAKE - value, 0.3, 0.9, "苏醒")
		&"first":
			if _deck.piece != &"one":
				_start(&"one", WAKE, 0.05, 0.3, "一阶段")
			_first(value)
		&"change":
			_follow(&"two", value, 0.25, 0.7, "换阶段")
		&"second":
			if _deck.piece != &"two":
				_start(&"two", BURST, 0.02, 0.3, "二阶段")
			_second(value)
		&"won":
			if _deck.piece != &"end" and _deck.piece != &"":
				_start(&"end", 0.0, 0.0, 0.08, "收尾")
		&"lost":
			if _deck.piece != &"":
				_deck.stop(1.4)
				news = "渐隐"
	if where != &"wake" and where != &"change":
		_clock = -1.0


## 现在在第几小节，从阶段的第 0 小节数起。
func bar() -> float:
	return (_deck.at() - ORIGIN.get(_deck.piece, 0.0)) / BAR


## 在听哪一段，给日志用。
func label() -> String:
	if _deck.piece == &"":
		return "没有音乐"
	return "音乐 %s 第 %.1f 秒" % [{&"near": "走近", &"one": "一阶段", &"two": "二阶段", &"end": "收尾"}[_deck.piece], _deck.at()]


func _start(piece: StringName, from: float, rise: float, fall: float, words: String) -> void:
	_deck.play(piece, from, rise, fall)
	_aligned = _ticks
	news = words


## 跟着演出走的两段：演出跳过或电脑卡了一下，音乐也跳到同一刻。
func _follow(piece: StringName, clock: float, rise: float, fall: float, words: String) -> void:
	if _deck.piece != piece:
		_start(piece, clock, rise, fall, words)
	else:
		var skipped := _clock >= 0.0 and absf(clock - _clock) > 0.1
		if skipped or (absf(_deck.at() - clock) > DRIFT and _ticks - _aligned > 60):
			_start(piece, clock, 0.04, 0.06, words + "，重新对拍")
	_clock = clock


func _first(share: float) -> void:
	var b := bar()
	if b < FIRST_LIFT - PHRASE + LATE and share <= FIRST_SHARE:
		_turn(FIRST_LIFT, "一阶段高潮")
	elif b >= FIRST_LIFT - 0.02 and b < FIRST_LIFT + 0.5 and share > FIRST_SHARE:
		_deck.leap(_time(FIRST_LIFT), _time(FIRST_AGAIN))
		news = "一阶段再绕一圈"


func _second(share: float) -> void:
	var b := bar()
	if b < 0.0:
		return
	var climbing := (b >= BRIDGE_LIFT and b < PEAK_END) or b >= LAST_LIFT
	if share <= LAST_SHARE and not climbing:
		if b < BRIDGE_LIFT:
			if b < BRIDGE_LIFT - PHRASE + LATE:
				_turn(BRIDGE_LIFT, "二阶段高潮")
		elif b < LAST_LIFT - PHRASE + LATE:
			_turn(LAST_LIFT, "最后高潮")
	elif share <= BRIDGE_SHARE and b < BRIDGE - PHRASE + LATE:
		_turn(BRIDGE_LIFT - BRIDGE_BARS, "低音铜管")


## 到了一句的边上才跳过去。推进段只有两小节，它后面的句子整体错开两小节，所以边从目的地往回数。
func _turn(to: int, words: String) -> void:
	var b := bar()
	var edge := to + roundi((b - to) / PHRASE) * PHRASE
	if edge < 1 or b < edge - 0.02 or b > edge + LATE:
		return
	_deck.leap(_time(edge), _time(to))
	news = words


func _time(bars: float) -> float:
	return ORIGIN[_deck.piece] + bars * BAR
