extends SceneTree

const Piles = preload("../piles.gd")

var checks := 0
var failures := 0

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _initialize() -> void:
	var divided := Piles.new()
	divided.clear_path = func(a: Vector2, b: Vector2): return a.x*b.x >= 0.
	for i in 6:
		divided.drop(Vector2(-.4, 0))
	divided.drop(Vector2(.4, 0))
	expect(divided.pieces.size() == 7, "隔水七枚不能合条")
	expect(divided.drop(Vector2(-.4, 0)).amount == 7 and divided.pieces.size() == 2, "同岸七枚合条")
	var opening := Piles.Wallet.new([2000], 5)
	opening.credit(0, 5)
	expect(opening.balance(0) == 11 and opening.collected(0) == 6, "开局金不吃收益加成、不计收集")
	var field := Piles.new()
	for i in 6:
		field.drop(Vector2(i * .12, 0))
	expect(field.pieces.size() == 6, "六枚仍为金币")
	var far := field.drop(Vector2(5, 0))
	var private := field.drop(Vector2.ZERO, 0)
	var second := field.drop(Vector2.ZERO, 1)
	expect(field.pieces.size() == 9, "远处及不同归属不参与凑数")
	var bar := field.drop(Vector2.ZERO)
	expect(field.pieces.size() == 4 and bar.amount == 7, "第七枚替换为一根，面值为七")
	var wallet := Piles.Wallet.new([0, 2000, 5000, 10000])
	expect(not field.take(second, 0, wallet), "不能吸走他人的个人币")
	expect(field.take(bar, 2, wallet) and not field.take(bar, 1, wallet), "同一根金条只领一次")
	expect(wallet.balance(0) == 7 and wallet.balance(1) == 8 and wallet.balance(2) == 10
			and wallet.balance(3) == 14, "共享面值，四席加成独立")
	expect(not wallet.pay(1, 9) and wallet.pay(1, 8) and wallet.balance(0) == 7,
			"不足拒付，只扣付款人的整数余额")
	expect(field.take(second, 1, wallet) and wallet.balance(1) == 1 and wallet.balance(0) == 7,
			"个人币只给本人")
	field.take(far, 0, wallet)
	field.take(private, 0, wallet)
	field.take(field.drop(Vector2.ZERO, 1), 1, wallet)
	expect(wallet.balance(1) == 4 and wallet.balance(0) == 9, "付款保留余量，累计十枚的 20% 分毫不丢")
	expect(wallet.collected(1) == 12 and wallet.collected(2) == 12, "累计收集任务取整且不受支付影响")
	var single := Piles.Wallet.new([2000])
	for i in 8:
		field.take(field.drop(Vector2.ZERO), 0, single)
	expect(single.balance(0) == 9 and single.collected(0) == 9 and not single.pay(0,10),
			"9.6 不能付十金或完成十金任务")
	for i in 20:
		field.drop(Vector2(.02 * i, 0), 0)
	expect(field.pieces.size() == 1 and field.pieces[0].amount == 20, "后续同归属散币并入现有金条")
	expect(field.take(field.pieces[0], 0, single) and single.balance(0) == 33,
			"金条不另乘倍率，领取后不残留")
	print("铸金试验：%d 项检查，%d 项失败" % [checks,failures])
	quit(1 if failures else 0)
