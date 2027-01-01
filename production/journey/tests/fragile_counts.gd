extends SceneTree
## H03: count distinct breakable positions and actual pieces, not all furniture.
const Floor = preload("../floor.gd")
const Fragile = preload("../../room_props/fragile.gd")


func _initialize() -> void:
	await process_frame
	var themes := {&"morning": {}, &"mall": {}}
	var pieces := {&"morning": 0, &"mall": 0}
	var invalid := 0
	var triples := 0
	var rooms := 0
	var args := OS.get_cmdline_user_args()
	# Match the journey catalog, including the rare bend.
	var seeds := range(1, 129) + [294]
	if "banks" in args:
		seeds = [4, 6, 31, 34, 63, 88, 89]
	for seed_value: int in seeds:
		var mall_first := seed_value % 2 == 0
		var sheet := Floor.paired(seed_value, mall_first) if "baseline" in args else Floor.trip_sheet(seed_value, mall_first)
		for room in sheet.plan.rooms:
			if room.kind != Floor.Plan.Kind.FIGHT:
				continue
			var theme := &"mall" if (room.plot == 0) == mall_first else &"morning"
			var groups := 0
			var fit := sheet.fittings[room.index]
			for prop in fit.props:
				if prop is Fragile:
					groups += 1
					pieces[theme] += prop.count
			var counts: Dictionary = themes[theme]
			counts[groups] = counts.get(groups, 0) + 1
			triples += int(groups == 3)
			var paths := "strict" not in args or _connected(Floor.Clusters.space_for(fit), sheet.plan, room)
			if groups < 2 or groups > 4 or not paths:
				if invalid < 20:
					print("CHECK ", seed_value, ":", room.index, " ", theme, " variant=",
							fit.variant if fit is Floor.Layout else -1, " groups=", groups, " paths=", paths)
				invalid += 1
			rooms += 1
	print("FIGHT rooms=", rooms, " groups -> rooms=", themes, " pieces=", pieces,
			" invalid=", invalid)
	var varied := triples * 2 > rooms
	for counts: Dictionary in themes.values():
		varied = varied and counts.has_all([2, 3, 4])
	quit(int(rooms == 0 or ("strict" in args and (invalid > 0 or (not varied and "banks" not in args)))))


func _connected(space: Floor.Layout, plan: Floor.Plan, room: Floor.Plan.Room) -> bool:
	var grid := space._walk_grid(room)
	for point in space.ice:
		var origin := Vector2i((point * 2).round())
		for x in range(origin.x - 4, origin.x + 5):
			for y in range(origin.y - 4, origin.y + 5):
				var pos := Vector2i(x, y)
				if grid.region.has_point(pos) and point.distance_to(Vector2(pos) * .5) < Floor.Layout.ICE_RADIUS + .4:
					grid.set_point_solid(pos)
	var entries: Array[Vector2i] = []
	for link in room.links:
		var door := plan.links[link].door(room.index)
		entries.append(Vector2i((door[0] + door[1] * 1.5) * 2))
		if grid.is_point_solid(entries[-1]) or grid.get_id_path(entries[0], entries[-1]).is_empty():
			return false
	return true
