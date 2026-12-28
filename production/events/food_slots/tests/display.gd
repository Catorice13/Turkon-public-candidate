extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const Room = preload("../encounter.gd")
const Cabinet = preload("../cabinet.gd")
var kit := Kit.new(self)
var world := Room.new()
var counter := Cabinet.new()


func _initialize() -> void:
	call_deferred("_test")


func _advance(n: int, press := false) -> void:
	var input := kit.frame()
	input.interact_held = press
	for i in n:
		world.step([input])
		counter.present(world)


func _test() -> void:
	root.add_child(world)
	world.setup(3)
	var f := Kit.Fighter.new()
	f.setup(0,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
	f.gold = 20
	world.add_fighter(f,world.spawn(0))
	root.add_child(counter)
	counter.build()
	world.set_menu([&"snow",&"layers",&"pearl"])
	counter.present(world)
	var drum: Mesh = counter.reels[0].mesh
	var tray: Mesh = counter.prizes[0].mesh
	world.set_menu([&"chocolate",&"layers",&"pearl"])
	_advance(1)
	kit.expect(drum != counter.reels[0].mesh and tray != counter.prizes[0].mesh,"new run menu updates reel and food model together")
	for i in [1,2]:
		world.triggers.hold(0,world.items[i])
	_advance(1,true)
	_advance(23)
	kit.expect(counter.lever.rotation.x>1.45,"lever reaches stop before free return")
	_advance(23)
	kit.expect(counter.lever.rotation.x < -0.24,"lever overshoots neutral")
	for i in 3:
		_advance(Room.STOPS[i]-world.age)
		kit.expect(counter.stops[i].visible and absf(angle_difference(counter.reels[i].rotation.x,Cabinet.TILT))<0.001,"paid chocolate symbol locked on wheel %d" % i)
	_advance(Room.TRAY_TICKS)
	kit.expect(world.phase == Room.TRAY and counter.prizes[0].visible and counter.carriage.position.z > 1.8,"matching food exposed at take time")
	_advance(1,true)
	_advance(60)
	kit.expect(counter.carriage.position.z < 1.0 and world.triggers.held(0,&"chocolate") != null,"tray resets after delivery")
	world.free()
	counter.free()
	kit.finish("Food slots: display")
