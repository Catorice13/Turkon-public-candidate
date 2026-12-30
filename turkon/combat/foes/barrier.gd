extends RefCounted
## 两个身体分着用的屏障。谁身上还有几层、这一下能不能打掉一层、什么时候从花生之心挪给碗，都只写在这里，
## 两个身体挨打时都来问它。层数和时间写在花生之心定义的 Shield 分组里。
##
## 谁身上有层，打谁就不掉血、不削韧，武器直接打中才扣它自己一层。两边都打光才算碎。
## 花生之心一阵子没被武器打中，就掰一片飞给碗，飞到了才算换手。

const FoeDef = preload("../data/foe_def.gd")

var def: FoeDef
## 谁往外给、给谁。
var giver: Node3D
var taker: Node3D
## 正在飞的那一片走了几步。0 是没有。
var flying := 0
## 这次长满以后已经给过几片。
var given := 0

var _left := {}
var _full := {}
## [玩家槽位, 身体] → 上一次打掉一层是第几步。
var _chipped := {}
## 花生之心多久没被武器打中了，攒到多少就给下一片。
var _quiet := 0
var _next := 0


func _init(from: Node3D, to: Node3D) -> void:
	giver = from
	taker = to
	def = from.def


## 整个长满：两边各一半，分不匀的那一层归花生之心。
func fill(players: int) -> void:
	var total := def.shield_layers + def.shield_each * maxi(players - 1, 0)
	_full = {taker: total / 2, giver: total - total / 2}
	_left = _full.duplicate()
	given = 0
	settle()


func left(body: Node3D) -> int:
	return _left.get(body, 0)


func full(body: Node3D) -> int:
	return _full.get(body, 0)


func total() -> int:
	return left(giver) + left(taker)


func broken() -> bool:
	return total() == 0


## 打在还有层的身体上。返回这一下是不是把两边都打光了。
## info 里写下 shield（它自己还剩几层）和 chipped（这一下有没有打掉一层），给画面和日志用。
func block(body: Node3D, info: Dictionary) -> bool:
	var now: int = body.battle.ticks
	var who: Node3D = info.get("owner")
	# 道具和调味料触发的伤害也挡得住，只是不掉层，也不打断花生之心攒时间。
	var struck: bool = info.by == &"" and who != null and who.team == &"crew"
	var chipped := false
	if struck:
		if body == giver:
			_calm()
		var key := [who.slot, body]
		chipped = now - _chipped.get(key, -1000) >= def.shield_gap_ticks
		if chipped:
			_chipped[key] = now
			_left[body] -= 1
	info["amount"] = 0.0
	info["shield"] = _left[body]
	info["chipped"] = chipped
	return chipped and broken()


## 每步一次。standing 是两边都站着，别的时候不攒时间，正在飞的那片也作废。
func step(standing: bool) -> void:
	if not standing:
		settle()
		return
	_quiet += 1
	if flying > 0:
		if left(giver) <= def.shift_keep:
			_drop()
			return
		flying += 1
		if flying > def.shift_fly_ticks:
			flying = 0
			given += 1
			_left[giver] -= 1
			_left[taker] += 1
			giver.battle.note(&"shield_moved", {"foe": giver, "to": taker})
	elif _quiet >= _next and given < def.shift_most and left(giver) > def.shift_keep:
		flying = 1
		_next = _quiet + def.shift_every_ticks
		giver.battle.note(&"shield_leaves", {"foe": giver, "to": taker})


## 倒地、转换、开场：重新攒，飞着的作废。
func settle() -> void:
	_calm()
	if flying > 0:
		_drop()


func _calm() -> void:
	_quiet = 0
	_next = def.shift_after_ticks


func _drop() -> void:
	flying = 0
	giver.battle.note(&"shield_lost", {"foe": giver, "to": taker})
