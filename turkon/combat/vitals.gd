extends RefCounted
## 一份血量和韧性。平时一只敌人拿一份；几个身体拿着同一份，就是共用一条血、一条韧性。
## 每个身体照样各挨各的打：同一下碰到两个，就从这一份里扣两次。

var hp := 0.0
var poise := 0.0
## 破过几次韧；这一次一共倒多久、还剩多久。
var breaks := 0
var broken_ticks := 0
var broken_left := 0
## 拿着这一份的身体。第一个是领头的：血条只画它，破韧的倒计时只由它走，倒下也只算它一个。
var bodies: Array[Node3D] = []


func leads(body: Node3D) -> bool:
	return bodies[0] == body


## 已经破韧时再多倒几步。韧性条停在原来的高度，只是从这里开始长得慢一点。
func linger(ticks: int) -> void:
	broken_ticks = roundi(float(broken_left + ticks) * broken_ticks / broken_left)
	broken_left += ticks
