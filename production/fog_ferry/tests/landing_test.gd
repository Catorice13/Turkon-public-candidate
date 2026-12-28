extends SceneTree
## Validate against actual room fittings, not only the whitebox door dimensions.
const Floor = preload("../../room_layouts/connected.gd")
const Kit = preload("../../dungeon_floor/tests/kit.gd")


func _initialize() -> void:
	await physics_frame
	var failures := 0
	var count := 0
	for seed_value in range(1,25):
		var fingerprint := 0
		for first in [true,false]:
			var sheet := Floor.paired(seed_value,first)
			if first:
				fingerprint=sheet.plan.fingerprint()
			elif fingerprint!=sheet.plan.fingerprint():
				failures+=1
			var s := Floor.PreviewSession.new()
			root.add_child(s)
			s.plot_themes.assign([&"mall",&"morning"] if first else [&"morning",&"mall"])
			var w := Floor.PropWorld.new()
			s.add_child(w)
			for job in w.jobs(sheet):
				job[1].call()
			for i in 4:
				var f := Kit.Fighter.new()
				f.setup(i,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
				s.battle.add_fighter(f,Vector3.ZERO)
			s.enter(w)
			await physics_frame
			var link := w.plan.secret()
			if not Floor.Paired.Transfer.Reception.fits(sheet.plan):
				failures+=1
			var passage := w.plan.one_way()
			if w.plan.rooms[passage.a].plot!=0 or w.plan.rooms[link.b].plot!=1 or s.by_lift()==first or s.at_mall(passage.a)!=first:
				failures+=1
			for room: int in [link.b,link.a]:
				if room==link.a:
					s.departure=link.b
					if not s.finish_passage(true):
						failures+=1
				elif s.accessible(link.a) or not s.accessible(link.b):
					failures+=1
				s.place_party(room,true)
				for f in s.battle.fighters:
					count+=1
					if not s.near_passage(f) or s.stop_of(f)!=room or not w.boss_room().spot_is_clear(f.position,f.radius()):
						printerr("Blocked: ",seed_value," ",first," ",room," ",f.slot)
						failures+=1
				var dock: Floor.Paired.Transfer.Reception = s.stops[room]
				var into := Kit.World.solid(link.door(room)[1])
				var origin := dock.at(dock.mouth*(dock.EDGE+1.),0)
				if not s.battle.open_path(origin,-into,dock.EDGE+.5) or s.battle.open_path(origin,-into,dock.EDGE+dock.HALF+2.):
					printerr("Passage obstruction or missing wall: ",seed_value," ",room)
					failures+=1
			s.free()
	print("Landing checks=",count," failures=",failures)
	quit(int(failures>0))
