extends Control
const Room = preload("encounter.gd")
const M = Room.M
const Frame = Room.PartyFrame
const F = preload("../../mall_room/view/forge.gd")
const HUD = preload("../../whitebox_room/view/hud.gd")
const PAPER := Color("fffae9")
const COIN := Color("ffdf85")
var world: Room
var camera: Camera3D
var devices: Node


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _text(p: Vector2, text: String, px: int, tint: Color, centered := false) -> void:
	var font := F.font()
	if centered:
		p.x -= font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
	draw_string_outline(font,p.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("10202af5"))
	draw_string(font,p.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)


func _bar(p: Vector2, width: float, ratio: float, tint: Color) -> void:
	draw_rect(Rect2(p-Vector2(2,2),Vector2(width+4,9)),Color("162428dc"))
	draw_rect(Rect2(p,Vector2(width*clampf(ratio,0,1),5)),tint)


func _draw() -> void:
	var w := world
	var m := w.m
	var h := size.y
	var center := Vector2(size.x*0.5,h-44)
	var status := ""
	var color := COIN
	for f in w.fighters:
		var x := 22.0+f.slot*minf(183,(size.x-32)/w.fighters.size())
		var tint: Color = HUD.COLORS[f.slot]
		_text(Vector2(x,34),"%dP" % (f.slot+1),18,PAPER)
		if not w.trial:
			draw_circle(Vector2(x+45,27),9,Color("794228"))
			draw_circle(Vector2(x+45,27),7,COIN)
			draw_circle(Vector2(x+45,27),4,Color("e89730"))
			_text(Vector2(x+59,34),str(f.gold),19,COIN)
		if w.drinks[f.slot]:
			_text(Vector2(x+97,34),"饮品×%d" % w.drinks[f.slot],15,Color("ffacc0"))
		_bar(Vector2(x,45),133,f.hp/f.def.max_hp,tint)
		var food := ""
		for item in Room.FOODS:
			if w.triggers.held(f.slot,item.id) != null:
				food += item.label+" "
		if food:
			_text(Vector2(x,71),food,13,PAPER)
		var key: String = ["F","0","X"][devices.seats[f.slot].source]
		if f.alive() and f.rescue_target == null and (w.fighters.size() > 1 or not w.near(f)):
			if w.near(f):
				if w.phase == Room.READY and not w.closed() and w.foes.is_empty() and w.shots.is_empty():
					var ok := f.gold >= m.price() and not w.menu(f.slot).is_empty()
					var cmd := "%s  投币" % key if ok else ("售罄" if f.gold >= m.price() else "余额不足")
					_prompt(f,key+"  试抽" if w.trial else cmd)
				elif w.phase == Room.TRAY and w.age >= Room.TRAY_TICKS and w.payer == f:
					_prompt(f,key+"  取餐")
			elif w.drinks[f.slot] > 0 and f.hp < f.def.max_hp:
				_prompt(f,key+"  喝饮品")
	for pet: Room.Pet in w.pets.values():
		var rise := 0.46*sin(PI*clampf((76.0-pet.cool)/34.0,0,1))
		var pos := camera.unproject_position(pet.global_position+Vector3.UP*(1.59+rise))
		_bar(pos-Vector2(21,0),42,pet.hp/pet.def.max_hp,HUD.COLORS[pet.slot] if pet.alive() else COIN)
		if w.fighters.size() > 1:
			_text(pos+Vector2(-44,6),"%dP" % (pet.slot+1),13,PAPER)
	for foe in w.foes:
		_bar(camera.unproject_position(foe.global_position+Vector3.UP*1.55)-Vector2(23,0),46,foe.hp/foe.def.max_hp,Color("ed5141"))
	match w.phase:
		Room.READY:
			if not w.closed() and w.foes.is_empty() and w.shots.is_empty():
				status = "余 %d 次" % (M.LIMIT-m.used) if w.trial else "%d 金   ·   余 %d 次" % [m.price(),M.LIMIT-m.used]
				if m.courtesy():
					status = "收摊招待   ·   "+status
		Room.TRAY:
			status = w.items[m.faces[0]].label if m.result == M.FOOD else "爱心饮品"
		Room.FUSE:
			color = Color("ff8060")
			status = "坏炸弹   %.1f" % ((Room.FUSE_TICKS-w.age)/60.0)
		Room.CHUTE:
			color = Color("86ffe6")
			status = "强化引信" if w.payer.slot in w.pets else "好炸弹"
		Room.SETTLE:
			match m.result:
				M.PAIR_7,M.PAIR_T: status = "双连" if w.trial else "退回 %d 金" % m.refund()
				M.JACKPOT: status = "头奖" if w.trial else "头奖   +30 金"
				M.MISS: status = "谢谢惠顾"
	if w.living().is_empty():
		status = "全员倒下"
	elif w.fighters.size() == 1 and status and w.near(w.fighters[0]):
		if w.phase == Room.READY:
			if w.menu(0).is_empty():
				status = "售罄"
			elif w.trial:
				status = "F  试抽   ·   "+status
			elif w.fighters[0].gold < m.price():
				status = "余额不足"
			else:
				status = "F  投币   ·   "+status
		if w.phase == Room.TRAY and w.age >= Room.TRAY_TICKS:
			status = "F  取餐   ·   "+status
	elif status and w.payer != null and w.fighters.size() > 1 and w.phase != Room.READY:
		status = "%dP   " % (w.payer.slot+1)+status
	if status:
		_text(center,status,22,color,true)


func _prompt(f: Room.Fighter,cmd: String) -> void:
	var p := camera.unproject_position(f.global_position)+Vector2(0,28)
	if p.y >= size.y-82:
		p = camera.unproject_position(f.global_position+Vector3.UP*1.99)
	_text(p,cmd,17,PAPER,true)
