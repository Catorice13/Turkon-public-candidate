extends SceneTree
const Kit = preload("../../dungeon_floor/tests/kit.gd")
const Transfer = preload("../../dungeon_floor/transfer.gd")
const Floor = preload("../../room_layouts/connected.gd")


static func make_world(s:Transfer,n:int,mall_first:bool) -> Kit.World:
	var world := Floor.PropWorld.new()
	s.add_child(world)
	for job in world.jobs(Floor.paired(n,mall_first)):
		job[1].call()
	return world


func _initialize() -> void:
	await physics_frame
	var kit := Kit.new(self)
	var blocked := 0
	for n in range(1,201):
		var chosen := Transfer.Reception.layout_seed(Kit.RULES,n)
		var plan := Kit.Blueprint.Maker.make(Kit.RULES,chosen)
		if n in [33,78]:
			print("Seed ",n," -> ",chosen," ",plan.one_way().points," ",plan.secret().points)
		blocked+=int(not Transfer.Reception.fits(plan))
	kit.expect(blocked==0,"200 maps: floor clearance and single outward run")
	var s := Transfer.new()
	root.add_child(s)
	var w := make_world(s,33,false)
	var f := Kit.Fighter.new()
	f.setup(0,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
	s.battle.add_fighter(f,Vector3.ZERO)
	s.plot_themes=[&"morning",&"mall"]
	s.enter(w)
	for arena in s.rooms:
		arena.phase=Kit.Session.BattleRoom.Phase.CLEARED
	var room := w.plan.secret().b
	s.place_party(room)
	await physics_frame
	var door := w.plan.secret().door(room)
	kit.expect(s.battle.open_path(f.position,-Kit.World.solid(door[1]),4.),"can enter before interacting")
	for tick in 31:
		await physics_frame
		var frame := kit.frame()
		frame.interact_held=true
		frame.attack=tick==0
		s.step([frame])
	kit.expect(not w.secret_open and s.departure<0,"no unlock or boarding by knocking or holding F")
	kit.expect(not s.near_passage(f),"cannot board at the threshold")
	s.free()
	kit.finish("Reception")
