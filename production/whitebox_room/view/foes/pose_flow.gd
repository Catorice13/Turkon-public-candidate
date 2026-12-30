extends RefCounted
## 软东西的姿势，青团、青团碗和花生之心共用。
## 姿势分成几条通道，每条各走一根平滑曲线；换动作的那一步，把当下和新动作的差慢慢收掉，所以从哪一刻切到哪一刻都接得上。
## 另有一根弹簧：挨打、落地时踢它一下，身子就压扁再弹回来，晃几下才停。
## 软身子不是整个一起变长变短：底下先动，顶上慢半拍跟着，一道波从底传到顶。low 和 high 就是这两层现在坠了多少。

const DT := 1.0 / 60.0
## 姿势差收掉的快慢，约四分之一秒收完。
const SETTLE := 18.0
## 弹簧有多硬、晃多久停。
const STIFF := 420.0
const DAMP := 14.0
## 顶上那层跟着底下走的弹簧：多硬、多稳。约慢四五步，冲过头再晃两三下。
const FOLLOW := Vector2(19.0, 0.35)
## 整个身子压扁一成，底下跟着摊开几成。
const SPREAD := 2.6

## 现在的姿势，每条通道一个数。
var shown := PackedFloat32Array()
## 弹簧现在让身子高了几成，负数是压扁。
var jelly := 0.0
## 底下、顶上各坠了几成。正数是摊开、往下坠，负数是收拢、鼓圆。
var low := 0.0
var high := 0.0

var _speed := PackedFloat32Array()
var _gap := PackedFloat32Array()
var _gap_speed := PackedFloat32Array()
var _jelly_speed := 0.0
var _high_speed := 0.0


## rest 是平时的样子。
func _init(rest: PackedFloat32Array) -> void:
	shown = rest.duplicate()
	_speed.resize(rest.size())
	_gap.resize(rest.size())
	_gap_speed.resize(rest.size())


## 踢弹簧一下。负数往下压，正数往上抻。
func kick(speed: float) -> void:
	_jelly_speed += speed


## 直接摆成这样，不过渡。只在第一次出现时用。
func snap(want: PackedFloat32Array) -> void:
	shown = want.duplicate()


## 底下坠到 want，顶上跟着来。step 之后调用；free 是还有几成能变形，搓成长条转起来时是 0。
func sag(want: float, free := 1.0) -> void:
	low = clampf(want - SPREAD * jelly, -1.0, 1.4) * free
	_high_speed += (FOLLOW.x * FOLLOW.x * (low - high) - 2.0 * FOLLOW.y * FOLLOW.x * _high_speed) * DT
	high = clampf(high + _high_speed * DT, -1.0, 1.5) * free


## 走一步。changed 表示这一步换了动作；least 是某些通道最低不能低过多少。
func step(want: PackedFloat32Array, changed: bool, least := {}) -> void:
	if changed:
		for i in shown.size():
			_gap[i] = shown[i] - want[i]
			_gap_speed[i] = _speed[i]
	_jelly_speed += (-STIFF * jelly - DAMP * _jelly_speed) * DT
	jelly += _jelly_speed * DT
	var fade := exp(-SETTLE * DT)
	for i in shown.size():
		var pull := _gap_speed[i] + SETTLE * _gap[i]
		_gap[i] = (_gap[i] + pull * DT) * fade
		_gap_speed[i] = (_gap_speed[i] - SETTLE * pull * DT) * fade
		var now := maxf(want[i] + _gap[i], least.get(i, -INF))
		_speed[i] = (now - shown[i]) / DT
		shown[i] = now


## 穿过每个 [时刻, 值] 的平滑曲线：速度也连续，两点之间不会冲过头。要冲过头，就多写一个点。
static func along(keys: Array, at: float) -> float:
	if at <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if at <= keys[i][0]:
			var span: float = keys[i][0] - keys[i - 1][0]
			return _hermite(keys[i - 1][1], keys[i][1], _slope(keys, i - 1) * span, _slope(keys, i) * span, (at - keys[i - 1][0]) / span)
	return keys[-1][1]


static func _slope(keys: Array, i: int) -> float:
	if i == 0 or i == keys.size() - 1:
		return 0.0
	var before: float = (keys[i][1] - keys[i - 1][1]) / (keys[i][0] - keys[i - 1][0])
	var after: float = (keys[i + 1][1] - keys[i][1]) / (keys[i + 1][0] - keys[i][0])
	return 0.0 if before * after <= 0.0 else 2.0 * before * after / (before + after)


static func _hermite(a: float, b: float, a_out: float, b_in: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return a * (2 * t3 - 3 * t2 + 1) + a_out * (t3 - 2 * t2 + t) + b * (3 * t2 - 2 * t3) + b_in * (t3 - t2)
