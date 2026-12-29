extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const Room = preload("../encounter.gd")
const M = Room.M
var kit := Kit.new(self)


func _initialize() -> void:
	call_deferred("_test")


func open(s: int) -> Room:
	var w := Room.new()
	root.add_child(w)
	w.setup(s)
	for i in 2:
		var f := Kit.Fighter.new()
		f.setup(i,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
		w.add_fighter(f,w.spawn(i))
		f.gold = 20
	return w


func tick(w: Room, n: int, press := 0) -> void:
	var a := kit.frame()
	var b := kit.frame()
	a.interact_held = (press & 1) != 0
	b.interact_held = (press & 2) != 0
	for i in n:
		w.step([a,b])


func _test() -> void:
	var w := open(3)
	var different := false
	for s in 12:
		var other := open(s)
		different = different or other.items != w.items
		other.free()
	kit.expect(different,"menus vary between runs")
	_test_menu(w)
	w.free()
	w = open(3)
	var p := w.fighters[0]
	p.gold = 1
	tick(w,1,1)
	kit.expect(p.gold == 1 and w.m.used == 0,"insufficient funds")
	p.gold = 20
	tick(w,1)
	tick(w,200,3)
	kit.expect(w.m.used == 1 and p.gold == 18 and w.fighters[1].gold == 20 and w.phase == Room.TRAY,"race + held input")
	tick(w,1)
	tick(w,1,2)
	kit.expect(w.phase == Room.TRAY and w.triggers.holdings(1).is_empty(),"only payer can take food")
	tick(w,180,1)
	kit.expect(w.triggers.held(0,w.items[w.m.faces[0]].id) != null and w.menu(0).size() == 2 and w.m.used == 1,"actual rule granted once")
	for i in w.menu(0):
		w.triggers.hold(0,w.items[i])
	tick(w,1)
	tick(w,1,1)
	kit.expect(p.gold == 18 and w.m.used == 1,"no eligible food, no sale")
	w.free()
	w = open(0)
	for i in 4:
		tick(w,1,1)
		tick(w,240)
	kit.expect(w.m.courtesy() and w.m.price() == 6 and w.fighters[0].gold == 16,"pairs cost 1 net, courtesy shown before fifth purchase")
	tick(w,240,2)
	kit.expect(w.closed() and w.phase == Room.TRAY and w.m.result == M.HEARTS,"last receipt survives closing")
	tick(w,1)
	tick(w,1,2)
	tick(w,100)
	tick(w,1,3)
	kit.expect(w.m.used == 5 and w.drinks[1] == 1 and w.fighters[1].gold == 14,"no sixth purchase")
	p = w.fighters[1]
	p.position = w.spawn(1)*2
	tick(w,1)
	tick(w,1,2)
	kit.expect(w.drinks[1] == 1,"no overheal waste")
	p.hp -= 36
	tick(w,1)
	tick(w,1,2)
	kit.expect(p.hp == 94 and w.drinks[1] == 0,"packed drink heals 30%")
	w.free()
	w = open(17)
	tick(w,320,1)
	kit.expect(w.fighters[0].gold == 48 and w.m.used == 1,"jackpot once")
	w.free()
	for action in ["stay","leave","dodge"]:
		w = open(14)
		p = w.fighters[0]
		tick(w,1,1)
		tick(w,Room.STOPS[2])
		var spot := p.position
		w.fighters[1].position = spot
		if action == "leave":
			p.position += Vector3.RIGHT * 2.2
		tick(w,83,2)
		kit.expect(w.phase == Room.FUSE and w.mark == spot and p.hp == 100 and w.m.used == 1,"84 ticks fixed danger: "+action)
		var f := kit.frame()
		f.dodge = action == "dodge"
		w.step([f])
		kit.expect(p.hp == (70 if action == "stay" else 100) and w.fighters[1].hp == 100,"payer only: "+action)
		w.free()
	w = open(146)
	tick(w,1,1)
	tick(w,Room.STOPS[2]+Room.DROP_TICKS+40)
	var pet: Room.Pet = w.pets[0]
	kit.expect(w.living().size() == 2 and w.battle.nearest_fighter(pet.position) == pet,"targetable, not a player")
	var target := kit.target(w.battle,pet.position+Vector3.RIGHT*0.75,100)
	tick(w,56)
	kit.expect(target.hp < 100 and w.fighters[0].hp == 100,"friendly blast")
	w.battle.deal(pet,Vector3.ZERO,99,0,0,{})
	kit.expect(not pet.alive() and pet.hp > 0 and not w.battle.deal(pet,Vector3.ZERO,99,0,0,{}) and not pet in w.battle._targets(&"foes"),"retreat, untargetable, invulnerable")
	tick(w,100)
	kit.expect(not pet.alive() and pet.hp < pet.def.max_hp and pet.hp > 1,"recovering")
	tick(w,270)
	kit.expect(pet.alive() and pet.hp == pet.def.max_hp,"only rejoin at full")
	var ice := w.add_foe(preload("res://combat/content/ice.tres"),pet.position)
	var spin := Room.AttackRun.new(ice.def.attacks[1],ice)
	for i in 2:
		w.battle.contact(spin,0)
	kit.expect(pet.hp == pet.def.max_hp,"brief graze is safe")
	w.battle.contact(spin,0)
	kit.expect(pet.hp == pet.def.max_hp-6,"ice spin hits after three continuous ticks")
	w._deliver_pet()
	kit.expect(w.pets.size() == 1 and pet.fuses == 1 and pet.hp == 32,"second drop upgrades, no reset")
	w.free()
	for enemy in [preload("res://combat/content/chocolate.tres"),preload("res://combat/content/lasagna.tres")]:
		w = open(146)
		tick(w,1,1)
		tick(w,Room.STOPS[2]+Room.DROP_TICKS+40)
		pet = w.pets[0]
		var foe := w.add_foe(enemy,pet.position+Room.PartyFrame.right()*3.0)
		w.fighters[1].position = w.spawn(0)-Room.PartyFrame.right()*2.0
		var aimed := false
		var struck := false
		for i in 185:
			tick(w,1)
			aimed = aimed or foe.target == pet
			struck = struck or pet.hp < pet.def.max_hp
		kit.expect(aimed and struck,"actual enemy targets and hits helper: "+enemy.label)
		w.free()
	kit.finish("Food slots: flow")


func _test_menu(w: Room) -> void:
	var cocoa := [&"pearl",&"chocolate",&"layers"]
	var next := [&"snow",&"layers",&"pearl"]
	kit.expect(w.set_menu(cocoa) and w.items[1].id == &"chocolate","live three-food selection")
	kit.expect(not w.set_menu([&"snow",&"snow",&"layers"]) and not w.set_menu([&"snow",&"layers",&"unknown"]),"reject incomplete or duplicate recipes")
	w.triggers.hold(1,w.items[0])
	w.triggers.hold(1,w.items[2])
	tick(w,1,2)
	kit.expect(w.set_menu(next) and w.items[1].id == &"chocolate","a paid spin keeps its menu")
	tick(w,Room.STOPS[2]+Room.TRAY_TICKS)
	kit.expect(w.items[w.m.faces[0]].id == &"chocolate" and w.phase == Room.TRAY,"the tray and reels still match")
	tick(w,1,2)
	tick(w,60)
	kit.expect(w.triggers.held(1,&"chocolate") != null and w.items[0].id == &"snow" and w.m.used == 1,"next menu on idle, payer keeps chocolate")
	var duo := open(146)
	tick(duo,1,2)
	tick(duo,Room.STOPS[2]+Room.DROP_TICKS+40)
	var pet: Room.Pet = duo.pets[1]
	var owner := duo.fighters[1]
	owner.position += Room.point(2,1)
	tick(duo,48)
	kit.expect(pet.keeper == owner and pet.position.distance_to(owner.position)<1 and pet.position.distance_to(duo.fighters[0].position)>3,"P2 wins and keeps its own helper")
	var dummy := kit.target(duo.battle,pet.position+Room.point(0,-0.9),100)
	tick(duo,10)
	dummy.position += Room.point(0.5,0.2)
	tick(duo,12)
	kit.expect(pet.facing.dot(pet.position.direction_to(dummy.position)) > 0.99 and dummy.hp == 86,"turn to moving target, one blast")
	duo.free()
