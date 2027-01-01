extends RefCounted
## Top up the hand-placed clusters after both themes have chosen their rooms.
const Layout = preload("../room_layouts/layout.gd")
const Tea = preload("../room_layouts/tea.gd")
const Strand = preload("../room_layouts/strand.gd")
const Sheet = Layout.Sheet
const Fragile = Layout.Fragile
const Plan = Layout.Plan
const MARKET := [&"jars", &"baskets", &"freight"]
const MALL := [&"parcel", &"promotion", &"cafe"]


static func populate(sheet: Sheet, first_mall: bool) -> void:
	for room in sheet.plan.rooms:
		if room.kind != Plan.Kind.FIGHT:
			continue
		var rng := RandomNumberGenerator.new()
		var mall := (room.plot == 0) == first_mall
		rng.seed = hash([sheet.plan.seed_used, room.index, mall, "prop_clusters"])
		var roll := rng.randi_range(0, 99)
		var target := 2 if roll < 15 else (3 if roll < 85 else 4)
		var fit := sheet.fittings[room.index]
		var space := space_for(fit)
		var kinds := MALL.duplicate() if mall else MARKET.duplicate()
		if mall and not fit is Layout:
			kinds.erase(&"promotion")
		var present := 0
		for prop in fit.props:
			if prop is Fragile:
				present += 1
				kinds.erase(prop.def.look)
		var doors := PackedVector2Array()
		for k in room.links:
			doors.append(sheet.plan.links[k].door(room.index)[0])
		while present < target:
			if kinds.is_empty():
				kinds = [&"parcel"] if mall else [&"freight", &"baskets"]
			var look: StringName = kinds.pop_at(rng.randi_range(0, kinds.size() - 1))
			if not _place(space, room, doors, look, rng):
				if kinds.is_empty():
					break
				continue
			present += 1
		if present < target:
			_fill_edges(space, room, doors, mall, present, target)


static func space_for(fit: Sheet.Fitting) -> Layout:
	if fit is Layout:
		return fit
	# A plain fallback room still uses its original renderer and encounter.
	var space := Layout.new()
	space.center = fit.center
	space.props = fit.props
	return space


static func _place(space: Layout, room: Plan.Room, doors: PackedVector2Array,
		look: StringName, rng: RandomNumberGenerator) -> bool:
	var prop := _cluster(look)
	# Follow the edges before considering inland positions. Leave the middle open.
	var bounds := Rect2(room.bounds).grow(-Sheet.AISLE)
	var first := rng.randi_range(0, room.outline.size() - 1)
	for i in 128:
		if i < 64:
			var j := (first + i) % room.outline.size()
			var a := room.outline[j - 1]
			var b := room.outline[j]
			var normal := a.direction_to(b).orthogonal()
			if normal.dot(space.center - a) < 0:
				normal = -normal
			prop.at = a.lerp(b, rng.randf_range(.12, .88)) + normal * rng.randf_range(3.05, 4.2)
			prop.turn = atan2(normal.x, normal.y) + rng.randf_range(-.2, .2)
		else:
			prop.at = bounds.position + bounds.size * Vector2(rng.randf(), rng.randf())
			prop.turn = rng.randf_range(-PI, PI)
		if prop.at.distance_to(space.center) < 3.6 or not space.legal(room, doors, prop):
			continue
		space.props.append(prop)
		return true
	return false


static func _cluster(look: StringName) -> Fragile:
	var prop := Fragile.new(Layout.PARTS[look])
	prop.def = Sheet.PropDef.new()
	prop.def.look = look
	prop.def.size = Layout.SIZES[look]
	return prop


static func _fill_edges(space: Layout, room: Plan.Room, doors: PackedVector2Array,
		mall: bool, present: int, target: int) -> void:
	# A long channel is not a furniture capsule. Check the bank separately.
	var shore := space is Tea or (space is Strand and space.variant == Strand.SPINE)
	var check := space
	if shore:
		check = Layout.new()
		check.center = space.center
		check.props = space.props.filter(func(p): return p.def.look != &"channel")
	var before := check.props.size()
	for width in [2, 1]:
		var look := &"parcel" if mall else (&"freight" if width == 2 else &"baskets")
		var limit := target if width == 2 else 2
		while present + check.props.size() - before < limit:
			var prop := _cluster(look)
			if width == 1:
				# One vertical stack of steamers or takeaway boxes for a narrow bank.
				prop.count = 1
				prop.def.size.x *= .5
				if shore:
					prop.def.size *= Vector3(.6, 1, .6)
			if not _along_wall(space, check, room, doors, prop):
				break
	if shore:
		space.props.append_array(check.props.slice(before))


static func _along_wall(space: Layout, check: Layout, room: Plan.Room, doors: PackedVector2Array,
		prop: Fragile) -> bool:
	var setback := Sheet.AISLE + Layout.Footprint.new(prop).radius + .01
	for i in room.outline.size():
		var a := room.outline[i - 1]
		var b := room.outline[i]
		var tangent := a.direction_to(b)
		var normal := tangent.orthogonal()
		if normal.dot(space.center - a) < 0:
			normal = -normal
		var length := a.distance_to(b)
		for step in ceili(length * 4):
			prop.at = a + tangent * (.25 * step) + normal * setback
			prop.turn = atan2(normal.x, normal.y)
			if not check.legal(room, doors, prop):
				continue
			if check != space and not _on_bank(space, prop):
				continue
			check.props.append(prop)
			return true
	return false


static func _on_bank(space: Layout, prop: Fragile) -> bool:
	var at: Vector2 = space.local(prop.at)
	var along := Vector2.from_angle(space.axis - prop.turn).abs()
	var half := (along * prop.def.size.x + along.orthogonal().abs() * prop.def.size.z) * .5
	if space is Tea:
		return absf(at.x) - half.x >= space.half_width() + Sheet.AISLE
	if absf(at.x) < Strand.HALF + 1.35:
		return false
	for pool: Rect2 in space.pools:
		var gap := (at - pool.get_center()).abs() - half - pool.size * .5
		if gap.max(Vector2.ZERO).length() < Sheet.AISLE:
			return false
	return true
