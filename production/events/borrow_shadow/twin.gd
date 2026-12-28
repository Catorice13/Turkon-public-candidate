extends RefCounted
## Each arm terminates at the same inner pier as its opposing arm. The two
## halves of a race have equal distances but their turns sit on different banks.
const ARMS := [
	[".#...#..",".X.#.#..","...X...."],
	["..#...X.","..X.#.#.","....#..."],
	["...X....",".X.#.##.",".#....#."],
	["....#...","..#.#.X.","..X...#."],
	[".#...#..",".#.X.X#.","...#...."],
	[".X....#.",".#..#.X.","...##..."],
	["...#....",".#.#..X.",".X....#."],
	["....X...","..X.#.#.",".##...#."],
]
const SETS := [[0,1,2,3],[2,6,4,5],[5,0,1,4],[7,3,6,2],[1,5,7,6],[6,7,0,4]]
const SeatMark = preload("../seat_mark.gd")
const PAINT := SeatMark.PAINT


static func layout(index: int) -> Array:
	var arms: Array = SETS[index]
	var rows := []
	for y in 7:
		if y == 3:
			rows.append("##.####.#.####.##")
			continue
		var k := int(y > 3)
		var i := mini(y,6-y)
		rows.append(ARMS[arms[k]][i]+"#"+ARMS[arms[k+2]][i].reverse())
	return rows


static func draw(count: int, rng: RandomNumberGenerator) -> Array:
	var slots := range(count)
	for i in range(count-1,0,-1):
		var j := rng.randi_range(0,i)
		var other: int = slots[j]
		slots[j] = slots[i]
		slots[i] = other
	return slots
