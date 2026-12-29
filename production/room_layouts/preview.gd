extends "../dungeon_floor/floor.gd"
## Isolated full-floor preview. Keep the normal floor, encounters and door events.
const Layout = preload("layout.gd")
const Dock = preload("dock.gd")
const Tea = preload("tea.gd")
const Terrace = preload("terrace.gd")
const TeaView = preload("strand_view.gd")
const Village = preload("village.gd")
const Strand = preload("strand.gd")
const Dessert = preload("dessert.gd")
const Hall = preload("concourse.gd")
const MallView = preload("stage_view.gd")
const FOCUS := ["A","B","C","T","TB","TC","DA","DB","DC","VA","VB","VC","SA","SB","SC",
	"LA","LB","LC","HA","HB","HC"]
const QueueHall = preload("queue.gd")
const DockTheme = preload("../morning_room/theme/morning.tres")
const HallTheme = preload("../mall_room/theme/mall.tres")
const PropWorld = preload("../room_props/prop_world.gd")
const BreakView = preload("../room_props/break_view.gd")
const Mirror = preload("../morning_room/view/mirror.gd")

class Towpath:
	extends "res://combat/foe.gd"

	# Only guide pursuit in the clear strip between the furniture and the water.
	# Never redirect attacks, knockback, retreat, or a specialized foe's movement.
	func _steer(want: Vector3) -> Vector3:
		var fit: Tea = battle.get_parent().bridge
		var here := fit.local(Vector2(global_position.x,global_position.z))
		var goal := fit.local(Vector2(target.global_position.x,target.global_position.z))
		if absf(here.x)>Tea.HALF_RIVER+Tea.Sheet.AISLE-radius() or want.dot(target.global_position-global_position)<=0:
			return super._steer(want)
		var waypoint: Vector2
		if absf(here.x)>=Tea.HALF_RIVER+radius()-.01:
			if here.x*goal.x>=0 and absf(goal.x)>=Tea.HALF_RIVER:
				return super._steer(want)
			if absf(here.y)>Tea.HALF_PATH-radius()-.25:
				waypoint = fit.point(signf(here.x)*Tea.LANDING,0)
			else:
				waypoint = fit.point(0,0)
		elif absf(goal.x)>=Tea.HALF_RIVER:
			waypoint = fit.point(signf(goal.x)*Tea.LANDING,0)
		else:
			return super._steer(want)
		return global_position.direction_to(World.solid(waypoint))*want.length()


class Waterway:
	extends "res://combat/foe.gd"

	var _waypoint: Vector2
	var _next_turn := 0

	# Aim past the next corner of the dry strip, not directly across the intervening water.
	func _steer(want: Vector3) -> Vector3:
		var toward := target.global_position-global_position
		if want.dot(toward)<=0:
			return super._steer(want)
		var here := Vector2(global_position.x,global_position.z)
		if battle.ticks>=_next_turn or here.distance_to(_waypoint)<.3:
			var goal := Vector2(target.global_position.x,target.global_position.z)
			var session := battle.get_parent()
			var grid: AStarGrid2D = session.walks.get(session.world.plan.room_at(here))
			if grid==null:
				return super._steer(want)
			var path := grid.get_id_path(_cell(grid,here),_cell(grid,goal))
			if path.size()<3:
				return super._steer(want)
			_waypoint = Vector2(path[2])*.5
			_next_turn = battle.ticks+10
		return World.solid(here.direction_to(_waypoint))*want.length()

	func _cell(grid: AStarGrid2D,at: Vector2) -> Vector2i:
		var cell := Vector2i((at*2).round())
		var best := cell
		var nearest := INF
		# Contact with a rail or a broken crate can put a body inside the safety margin.
		for ring in 5:
			for x in range(-ring,ring+1):
				for z in range(-ring,ring+1):
					var c := cell+Vector2i(x,z)
					if not grid.region.has_point(c) or grid.is_point_solid(c):
						continue
					var d := at.distance_squared_to(Vector2(c)*.5)
					if d<nearest:
						nearest = d
						best = c
			if nearest<INF:
				break
		return best


class PreviewSession:
	extends "../dungeon_floor/transfer.gd"

	const ICE = preload("res://combat/content/ice.tres")
	var bridge: Tea
	var walks := {}

	func enter(next: World) -> void:
		super.enter(next)
		bridge = null
		walks.clear()
		for room in world.plan.rooms:
			var fit := world.sheet.fittings[room.index]
			if fit is Tea:
				bridge = fit
			if fit is Terrace or fit is Hall or (fit is Strand and fit.variant!=Strand.SKY):
				var grid: AStarGrid2D = fit._walk_grid(room)
				grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
				walks[room.index] = grid
				_guide(world.battle_rooms[room.index],Waterway)
			elif fit is Tea:
				_guide(world.battle_rooms[room.index],Towpath)
		_ice_tracks()

	func _guide(arena: BattleRoom,behavior: Script) -> void:
		# Arena waves normally alias the theme's resources. Copy only this room's rows.
		for i in arena.waves.size():
			var wave := arena.waves[i].duplicate()
			for k in wave.size():
				if wave[k].behavior == null and wave[k].role == "brawler":
					wave[k] = wave[k].duplicate()
					wave[k].behavior = behavior
			arena.waves[i] = wave

	func restart() -> void:
		super.restart()
		_ice_tracks()

	# FloorSession.reset and leave clear patches. Only restore the room's own ice.
	func _ice_tracks() -> void:
		for fit in world.sheet.fittings:
			if fit is Layout:
				for point in fit.ice:
					battle.stain(World.solid(point),Layout.ICE_RADIUS,0x7fffffff,ICE.attacks[0].strikes[0].shot.slide_speed)

	func step(frames: Array) -> void:
		if outward and outward.turning:
			battle.events.clear()
			return
		super.step(frames)
		if world != null and not left and wiped_ticks < 0:
			world.resolve_props(battle)


func _new_session() -> PreviewSession:
	return PreviewSession.new()


func _make_parts() -> void:
	theme = HallTheme if "mall" in _options() else DockTheme
	if theme == HallTheme:
		# The mall shaders disable cutaways for cameras that see the probe-only ceiling.
		camera.cull_mask &= ~QueueHall.SeeThrough.MIRROR_LAYER
	dungeon = _new_session()
	session = dungeon
	hud = FloorHud.new()
	hud.dungeon = dungeon
	hud.map.session = dungeon
	play_log = FloorLog.new()
	play_log.folder = "room_layouts/logs/"+String(theme.id)
	play_log.title = theme.label+" · 子样房试玩"


func _build_place() -> void:
	super._build_place()
	# The party may acquire these after entering the floor, without a startup loadout.
	warm.available_items = MALL_ITEMS


func _begin(options: PackedStringArray) -> void:
	# Temporary preview switches. Keep the default presentation and physics tick rate.
	for option in options:
		if option in ["fps=0","fps=60","fps=90","fps=144","fps=240","fps=300"]:
			Engine.max_fps = int(option.trim_prefix("fps="))
		if RenderingServer.get_current_rendering_method()!="gl_compatibility":
			match option:
				"msaa=off": get_viewport().msaa_3d = Viewport.MSAA_DISABLED
				"msaa=2": get_viewport().msaa_3d = Viewport.MSAA_2X
				"msaa=4": get_viewport().msaa_3d = Viewport.MSAA_4X
	super._begin(options)


func _draft(seed_value: int) -> Callable:
	if theme == HallTheme:
		return Hall.with_halls.bind(RULES,theme,seed_value)
	return Strand.with_strands.bind(RULES,theme,seed_value)


func _make_world() -> World:
	var made := PropWorld.new()
	made.melee_contact.connect(BreakView.contact.bind(effects,camera))
	return made


func _make_scenery() -> Scenery:
	var made: Scenery = MallView.new() if theme == HallTheme else TeaView.new()
	made._breaks._foley.actors = actors
	return made


func _last_jobs() -> Array[Array]:
	if theme == DockTheme:
		for label: Label3D in effects.find_children("*","Label3D",true,false):
			label.layers = Mirror.REAL
		return []
	var jobs: Array[Array] = scenery.mirror_jobs()
	for i in 10:
		jobs.append(["Mirror",func(): return Crossing.NEXT_FRAME])
	return jobs


func _present_place() -> void:
	if theme == HallTheme:
		scenery.ground.clock = dungeon.battle.ticks*DT
	if theme == HallTheme or (scenery is TeaView and scenery.see != null):
		var see: RefCounted = scenery.see
		for fighter in dungeon.battle.fighters:
			see.follow(fighter,fighter.global_position+Vector3.UP*.9,Vector2(1.15,1.35),DT)
		see.present(camera,DT)
	super._present_place()


func _enter() -> void:
	super._enter()
	for room in world.plan.rooms:
		var f := world.sheet.fittings[room.index]
		if f is Layout:
			var title: String
			var count := f.props.size()
			if f is Hall:
				title = f.title()
				if f.variant==Hall.CINEMA:
					count -= Hall.SLICES-1
			elif f is Strand:
				title = "空石埠 · "+Strand.NAMES[f.variant-Strand.SKY]
				count = f.props.filter(func(p): return p.def.look!=&"channel").size()
			elif f is Village:
				title = "早点街 · "+Village.NAMES[f.variant-Village.ALLEY]
			elif f is Dessert:
				title = "甜品岛 · "+Dessert.NAMES[f.variant-Dessert.RING]
				count += (2 if f.variant==Dessert.PAIR else 1)-f.counter.size()
			elif f is Tea:
				title = "茶座 · "+Tea.NAMES[f.variant-3]
			else:
				title = ("卸货码头" if _theme_of(room) == DockTheme else "排队区")+" "+"ABC"[f.variant]
			print("LAYOUT ",_theme_of(room).id," ",room.index+1," ",title," ports=",room.links.size(),
				" props=",count," centre=",f.center," front=",f.front," normal=",f.normal)
			if live:
				play_log.line("房间 %d · %s · %d 个接口，%d 组陈设" % [
					room.index+1,title,room.links.size(),count])
	if dungeon.depth != 1 or dungeon.battle.fighters.size() != 1:
		return
	for arg in _options():
		if arg.begins_with("focus=") and arg.trim_prefix("focus=") in FOCUS:
			var i := find_room(FOCUS.find(arg.trim_prefix("focus=")))
			if i >= 0:
				var fit := world.sheet.fittings[i]
				var start: Vector2 = fit.point(-Tea.LANDING,0) if fit is Tea else fit.center
				if fit is Terrace:
					start = fit.landing(-1)
				dungeon.battle.fighters[0].relocate(World.solid(start),0)
			return


func _theme_of(_room: Plan.Room) -> FloorTheme:
	return theme


func find_room(which: int) -> int:
	for room in world.plan.rooms:
		var f := world.sheet.fittings[room.index]
		if f is Layout and f.variant == which:
			return room.index
	return -1
