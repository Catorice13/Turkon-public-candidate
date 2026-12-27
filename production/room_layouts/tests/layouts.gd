extends SceneTree
## Test actual generated outlines, including secret door mouths before discovery.
const Blueprint = preload("res://floors/floor_blueprint.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Rules = preload("res://floors/rules_default.tres")
const Dock = preload("../../morning_room/theme/morning.tres")
const Queue = preload("../../mall_room/theme/mall.tres")
const Fragile = preload("../../room_props/fragile.gd")
const Layout = preload("../layout.gd")

var fails := 0
var ports := 0
var branches := 0
var counted := {}


func check(ok: bool, reason: String) -> void:
	if not ok:
		fails += 1
		if fails < 10:
			printerr(reason)


func _initialize() -> void:
	var path := "res://../production/room_layouts/layout.gd"
	if not ResourceLoader.exists(path):
		printerr("FAIL: no seeded combat room fitter")
		quit(1)
		return
	var layouts = load(path)
	var runs := 100 if "batch" in OS.get_cmdline_user_args() else 8
	for n in range(1, runs + 1):
		for theme in [Dock, Queue]:
			var a: Blueprint = layouts.draft(Rules, theme, n)
			var b: Blueprint = layouts.draft(Rules, theme, n)
			var base := Blueprint.draft(Rules, theme, n)
			check(a.plan.fingerprint() == base.plan.fingerprint(), "changed topology")
			var order := []
			var available := {}
			for room in a.plan.rooms:
				var f := a.fittings[room.index]
				check(f.encounter == base.fittings[room.index].encounter, "encounter changed")
				if room.kind != Plan.Kind.FIGHT:
					continue
				var trace := "%s %d:%d" % [theme.id,n,room.index]
				if not "variant" in f:
					counted["base"] = counted.get("base",0)+1
					continue
				var id := str(theme.id) + "ABC"[f.variant]
				if not available.has(f.variant):
					available[f.variant] = f
				counted[id] = counted.get(id,0)+1
				order.append("%d%s(%d)" % [room.index,id,room.links.size()])
				check(signature(f) == signature(b.fittings[room.index]), trace+" seed mismatch")
				check(f.props.size() >= 4 and f.props.size() <= 6, trace+" prop count")
				check(f.props.any(func(p): return p is Fragile), trace+" no breakables")
				check(f.props.filter(func(p): return not p is Fragile).size() >= 2,trace+" too little cover")
				check(f.ice.is_empty() == (id != "mallC"),trace+" ice in wrong room")
				if theme == Dock:
					check(f.props.any(func(p): return p.def.look == &"sled"),trace+" missing sled")
				for p in f.props:
					var half := Vector2(p.def.size.x,p.def.size.z)*.5
					check(clearance(p,f.center) >= 1.319,trace+" centre")
					for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
						var v := p.at+(half*corner).rotated(-p.turn)
						check(Blueprint.room_to_wall(room,v) >= Blueprint.AISLE-.001,trace+" wall")
						for other in f.props:
							if other != p:
								check(clearance(other,v) >= Blueprint.AISLE-.001,trace+" aisle")
					for vertex in room.outline:
						check(clearance(p,vertex) >= Blueprint.AISLE-.001,trace+" notch")
					for point in f.ice:
						check(clearance(p,point) >= Layout.ICE_RADIUS,trace+" ice intersects prop")
					for k in room.links:
						var door := a.plan.links[k].door(room.index)
						check(clearance(p,door[0]) >= Blueprint.DOOR_CLEAR-.001, trace+" door")
						for point in f.ice:
							check(point.distance_to(door[0]) >= Layout.ICE_RADIUS+Blueprint.DOOR_CLEAR-.001,trace+" icy door")
				ports += room.links.size()
				branches += int(room.links.size() >= 3)
				check(connected(a.plan, room, f), trace+" disconnected")
				if not f.ice.is_empty():
					check(connected(a.plan,room,f,true),trace+" no dry bypass")
			if n <= 8:
				print(n, " ",order)
			if available.size() == 3 and theme == Dock and absf(available[2].normal.x*available[2].normal.y) > .1:
				print("Chamfer sample ",n," ",order)
	for key in ["morningA","morningB","morningC","mallA","mallB","mallC"]:
		check(counted.get(key,0)>0,"missing "+key)
	print("LAYOUTS ",counted," ports=",ports," branching rooms=",branches," failures=",fails)
	quit(int(fails > 0))


func signature(f) -> Array:
	var out := [f.variant, f.front, f.normal, f.ice]
	for p in f.props:
		out.append([p.def.look,p.def.size,p.at,p.turn])
	return out


func clearance(p: Blueprint.Prop,point: Vector2) -> float:
	var local := (point-p.at).rotated(p.turn).abs()-Vector2(p.def.size.x,p.def.size.z)*.5
	return local.max(Vector2.ZERO).length()


## Check the actual boxes, not the enclosing shapes used when fitting the room.
func connected(plan: Plan, room: Plan.Room, f: Layout, dry := false) -> bool:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(room.bounds.position*2, room.bounds.size*2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for x in range(grid.region.position.x,grid.region.end.x):
		for y in range(grid.region.position.y,grid.region.end.y):
			var pos := Vector2(x,y)*.5
			if Blueprint.room_to_wall(room,pos) < .72:
				grid.set_point_solid(Vector2i(x,y))
				continue
			for p in f.props:
				if clearance(p,pos) < .72:
					grid.set_point_solid(Vector2i(x,y))
					break
			if dry:
				for point in f.ice:
					if point.distance_to(pos) < Layout.ICE_RADIUS+.4:
						grid.set_point_solid(Vector2i(x,y))
						break
	var center := Vector2i(f.center*2)
	if grid.is_point_solid(center):
		return false
	for k in room.links:
		var door := plan.links[k].door(room.index)
		var inside := Vector2i((door[0]+door[1]*1.5)*2)
		if grid.is_point_solid(inside) or grid.get_id_path(center,inside).is_empty():
			return false
	return true
