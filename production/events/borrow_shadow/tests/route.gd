extends RefCounted
## Geometry oracle for QA only. No test route is included in the playable room.
const Room = preload("../encounter.gd")


static func find_path(w: Room, allowed := ".", start := Room.START, goal := Room.GOAL) -> Array[Vector2i]:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0,0,w.map[0].length(),w.map.size())
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in w.map.size():
		for x in w.map[y].length():
			if not w.map[y][x] in allowed:
				grid.set_point_solid(Vector2i(x,y))
	return grid.get_id_path(start,goal)
