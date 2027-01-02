extends RefCounted
## 一名玩家身上的护盾，按来源各存一份。跟着人走，换房、换层都在。
## 先扣现在剩得最多的那一份，一样多时先扣先拿到的。全部用尽才轮到血。
## 护盾比生命珍贵：拿到一份，就从最大生命里扣掉它的 price，来源没了才还回去。

class Layer:
	var source: StringName
	var most := 0.0
	var left := 0.0
	## 脱离战斗后从空到满要几步。0 是不会自己恢复。
	var mend_ticks := 0
	## 为它扣掉了多少最大生命。
	var price := 0.0
	## 跟着手上的道具来去。
	var item := false

## 没写来源的那一份。
const PLAIN := &""
## 存着小数，差这么一点算一样多。
const NEAR := 0.0001

var layers: Array[Layer] = []
## 最近一次挨打：最先扣的是哪一份；打空了哪一份，没打空是空的。
var struck: Layer
var burst: Layer
## 最近一次恢复满的是哪一份。
var filled: Layer
## 收回去的当时还剩多少。再拿起来接着用，不会变满。
var _kept := {}


func total() -> float:
	var sum := 0.0
	for layer in layers:
		sum += layer.left
	return sum


func most() -> float:
	var sum := 0.0
	for layer in layers:
		sum += layer.most
	return sum


## 为这些护盾一共扣掉了多少最大生命。
func price() -> float:
	var sum := 0.0
	for layer in layers:
		sum += layer.price
	return sum


func of(source: StringName) -> Layer:
	for layer in layers:
		if layer.source == source:
			return layer
	return null


## 加一份，给的时候是满的；以前收回去过的，接着用当时剩下的。已经有了就改上限。
func put(source: StringName, most_now: float, mend_ticks := 0, price_now := 0.0) -> Layer:
	var layer := of(source)
	if layer == null:
		layer = Layer.new()
		layer.source = source
		layer.left = _kept.get(source, most_now)
		_kept.erase(source)
		layers.append(layer)
	layer.most = most_now
	layer.left = minf(layer.left, most_now)
	layer.mend_ticks = mend_ticks
	layer.price = price_now
	return layer


## 收走一份，记着还剩多少。
func drop(source: StringName) -> void:
	var layer := of(source)
	if layer != null:
		_kept[source] = layer.left
		layers.erase(layer)


## 手上带护盾的规则变了，跟着对一遍。
func match_rules(rules: Array) -> void:
	for layer: Layer in layers.duplicate():
		if layer.item and not rules.any(func(rule: Resource) -> bool: return rule.id == layer.source):
			drop(layer.source)
	for rule: Resource in rules:
		put(rule.id, rule.shield, rule.shield_mend_ticks, 0.0 if rule.shield_free else rule.shield).item = true


## 挨了 amount，返回护盾没挡住、该扣血的部分。
## swallow 是天赋“春”：哪一份被这一下打空，就由它吃掉剩下的全部，不再算到别的护盾和血上。
func absorb(amount: float, swallow := false) -> float:
	struck = null
	burst = null
	while amount > 0.0:
		var thick: Layer
		for layer in layers:
			if layer.left > 0.0 and (thick == null or layer.left > thick.left + NEAR):
				thick = layer
		if thick == null:
			break
		if struck == null:
			struck = thick
		var paid := minf(thick.left, amount)
		thick.left -= paid
		amount -= paid
		if thick.left <= 0.0:
			if burst == null:
				burst = thick
			if swallow:
				return 0.0
	return amount


## 脱离战斗时每步长回来一点。会自己恢复的几份刚好全满时返回真。
func mend() -> bool:
	var short := 0
	var done := false
	for layer in layers:
		if layer.mend_ticks > 0 and layer.left < layer.most:
			layer.left += layer.most / layer.mend_ticks
			if layer.left >= layer.most - NEAR:
				layer.left = layer.most
				filled = layer
				done = true
			else:
				short += 1
	return done and short == 0


## 直接定一个总数，旧写法 fighter.shield = 12 用它：多的记在没写来源的那份上，少的从各份里扣掉。
func set_total(amount: float) -> void:
	var extra := amount - total()
	if extra < 0.0:
		absorb(-extra)
	elif extra > 0.0:
		var plain := of(PLAIN)
		var left := extra + (plain.left if plain != null else 0.0)
		plain = put(PLAIN, left)
		plain.left = left


## 新开一局：道具给的补满，别的都没了。
func restart() -> void:
	_kept.clear()
	layers = layers.filter(func(layer: Layer) -> bool: return layer.item)
	for layer in layers:
		layer.left = layer.most
