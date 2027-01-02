extends RefCounted
## 一名玩家身上的护盾，按来源各存一份。跟着人走，换房、换层都在。
## 先扣会自己恢复的，再扣不会恢复的；同类里先扣先拿到的。全部用尽才轮到血。

class Layer:
	var source: StringName
	var most := 0.0
	var left := 0.0
	## 脱离战斗后从空到满要几步。0 是不会自己恢复。
	var mend_ticks := 0
	## 跟着手上的道具来去。
	var item := false

## 没写来源的那一份。
const PLAIN := &""

var layers: Array[Layer] = []
## 收回去的道具当时还剩多少。再拿起来接着用，不会变满。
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


func of(source: StringName) -> Layer:
	for layer in layers:
		if layer.source == source:
			return layer
	return null


## 加一份，给的时候是满的。已经有了就改上限。
func put(source: StringName, most_now: float, mend_ticks := 0) -> Layer:
	var layer := of(source)
	if layer == null:
		layer = Layer.new()
		layer.source = source
		layer.left = most_now
		layers.append(layer)
	layer.most = most_now
	layer.left = minf(layer.left, most_now)
	layer.mend_ticks = mend_ticks
	return layer


## 手上带护盾的规则变了，跟着对一遍。
func match_rules(rules: Array) -> void:
	for i in range(layers.size() - 1, -1, -1):
		var layer := layers[i]
		if layer.item and not rules.any(func(rule: Resource) -> bool: return rule.id == layer.source):
			_kept[layer.source] = layer.left
			layers.remove_at(i)
	for rule: Resource in rules:
		var fresh := of(rule.id) == null
		var layer := put(rule.id, rule.shield, rule.shield_mend_ticks)
		layer.item = true
		if fresh and _kept.has(rule.id):
			layer.left = minf(_kept[rule.id], layer.most)


## 挨了 amount，返回护盾没挡住、该扣血的部分。
func absorb(amount: float) -> float:
	for mends: bool in [true, false]:
		for layer in layers:
			if (layer.mend_ticks > 0) != mends:
				continue
			var paid := minf(layer.left, amount)
			layer.left -= paid
			amount -= paid
	return amount


## 脱离战斗时每步长回来一点。会自己恢复的几份刚好全满时返回真。
func mend() -> bool:
	var short := 0
	var filled := false
	for layer in layers:
		if layer.mend_ticks > 0 and layer.left < layer.most:
			layer.left += layer.most / layer.mend_ticks
			if layer.left >= layer.most - 0.0001:
				layer.left = layer.most
				filled = true
			else:
				short += 1
	return filled and short == 0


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
