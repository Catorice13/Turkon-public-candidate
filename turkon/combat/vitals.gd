extends RefCounted
## 一份血量、韧性和状态。平时一只敌人拿一份；几个身体拿着同一份，就是共用一条血、一条韧性、同一身状态。
## 每个身体照样各挨各的打：同一下碰到两个，就从这一份里扣两次。

const Statuses = preload("statuses.gd")

var hp := 0.0
var poise := 0.0
## 冻伤、燃烧这些。
var statuses := Statuses.new()
## 破过几次韧；这一次一共倒多久、还剩多久。
var breaks := 0
var broken_ticks := 0
var broken_left := 0
## 拿着这一份的身体。第一个是领头的：血条只画它，破韧的倒计时只由它走，倒下也只算它一个。
var bodies: Array[Node3D] = []

## 记得最近多少下。
const BLOWS := 48
## [出手, 第几段打击] → 最先打中的身体。两个都打中以后记成空的，不再报。
var _blows := {}


func leads(body: Node3D) -> bool:
	return bodies[0] == body


## 同一次出手的同一段打击先后打中两个身体：打中第二个的那一刻返回最先那个，只返回这一次。
func paired(action: int, strike: int, body: Node3D) -> Node3D:
	if bodies.size() < 2:
		return null
	var key := Vector2i(action, strike)
	if not _blows.has(key):
		_blows[key] = body
		if _blows.size() > BLOWS:
			_blows.erase(_blows.keys()[0])
		return null
	var first: Node3D = _blows[key]
	if first == null or first == body:
		return null
	_blows[key] = null
	return first


## 已经破韧时再多倒几步。韧性条停在原来的高度，只是从这里开始长得慢一点。
func linger(ticks: int) -> void:
	broken_ticks = roundi(float(broken_left + ticks) * broken_ticks / broken_left)
	broken_left += ticks
