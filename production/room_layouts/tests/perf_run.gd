extends SceneTree
## One host-only sample. Observe the packed playable scene; never substitute a timed view.
const Host = preload("../../pressure_host.gd")
const Fixture = preload("pressure_case.gd")
const Preview = Fixture.Preview
const SCENE := "res://../production/room_layouts/preview.tscn"
const WARM := 150
const STEPS := 480
const CASES := {
	"morning seed=55": ["cove", Preview.Strand.COVE],
	"morning seed=21 mill": ["mill", Preview.Village.MILL],
	"mall seed=43": ["cinema", Preview.Hall.CINEMA],
}


class EndStep:
	extends Node
	var sample: Callable

	func _physics_process(_delta: float) -> void:
		sample.call()


var room: Preview
var hud: CanvasItem
var name_of_case: String
var started := 0
var tick := 0
var previous := 0
var pending := 0
var frames := PackedInt64Array()
var updated := PackedInt64Array()
var physics := PackedInt64Array()
var hits := 0
var shots := 0
var gpu := 0.0
var calls := 0
var late := 0
var late_idle := 0
var memory := []
var spikes := []
var first_conversion := {}
var step_us := 0
var draw_start := 0
var invalid := false


func _initialize() -> void:
	if not Host.allowed(true):
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var late_items := "late_items" in args
	if late_items:
		args.remove_at(args.find("late_items"))
	var key := " ".join(args)
	if not CASES.has(key) or "--fixed-fps" in OS.get_cmdline_args() or "--write-movie" in OS.get_cmdline_args():
		printerr("Use Pressure.cmd regression, without recording or extra overrides.")
		quit(2)
		return
	await process_frame
	name_of_case = CASES[key][0]
	room = load(SCENE).instantiate()
	room.live = false # No interaction log on disk. The normal HUD and physics callback stay active.
	room.crossing.least_seconds = 0
	root.add_child(room)
	room.set_physics_process(false)
	if late_items:
		# Diagnostic control only: reproduce the old loading policy before the curtain opens.
		room.warm.available_items = []
	while room.crossing.busy or not room.curtain.opened():
		await process_frame
	if late_items:
		name_of_case += "_late"
	var index := room.find_room(CASES[key][1])
	var fixture := Fixture.new()
	hud = room.hud
	if index < 0 or room.dungeon.battle.fighters.size() != 1 or not _valid_view():
		printerr("Invalid room, HUD, resolution, render mode or tick rate")
		quit(2)
		return
	if fixture.prepare(room,index,4,12,true,true) != 0 or fixture.season(room) != 0:
		quit(2)
		return
	var end := EndStep.new()
	end.process_physics_priority = 100000
	end.sample = _end_step
	root.add_child(end)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	physics_frame.connect(_begin_step)
	RenderingServer.frame_pre_draw.connect(_pre_draw)
	RenderingServer.frame_post_draw.connect(_frame)
	room.set_physics_process(true)
	print("OBSERVE ",name_of_case," ",room.scene_file_path," HUD=",hud.get_script().resource_path)


func _valid_view() -> bool:
	return is_instance_valid(hud) and hud == room.hud and hud.is_visible_in_tree() and not root.disable_3d \
		and root.size == Vector2i(1920,1080) and root.msaa_3d == Viewport.MSAA_4X \
		and Engine.physics_ticks_per_second == 60 and Engine.max_fps == 0 and Engine.time_scale == 1.0 \
		and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED


func _begin_step() -> void:
	started = Time.get_ticks_usec()


func _end_step() -> void:
	var us := Time.get_ticks_usec()-started
	if tick == WARM+STEPS:
		return
	tick += 1
	if room.ticks != tick or not _valid_view():
		invalid = true
	if tick <= WARM:
		return
	physics.append(us)
	step_us += us
	pending += 1
	var battle := room.dungeon.battle
	shots = maxi(shots,battle.shots.size())
	for event in battle.events:
		hits += int(event.kind == &"hit")
		if event.kind == &"converted" and first_conversion.is_empty():
			first_conversion = {"tick":tick,"step_ms":us/1e3}
	if tick == WARM+STEPS:
		room.set_physics_process(false)


func _resources() -> Dictionary:
	return {"nodes":get_node_count(), "objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"static_mb":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0,
		"vram_mb":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,
		"active_bodies":int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))}


func _pre_draw() -> void:
	draw_start = Time.get_ticks_usec()


func _frame() -> void:
	var now := Time.get_ticks_usec()
	if tick <= WARM:
		previous = now
		return
	var us := now-previous
	previous = now
	frames.append(us)
	if not first_conversion.is_empty() and not first_conversion.has("frame_ms"):
		first_conversion.frame_ms = us/1e3
	if us*60 > 1000000:
		var events := {}
		if pending:
			for event in room.dungeon.battle.events:
				events[event.kind] = events.get(event.kind,0)+1
		spikes.append({"tick":tick,"steps":pending,"frame":us/1e3,"physics":step_us/1e3,
			"draw":(now-draw_start)/1e3,"nodes":get_node_count(),"events_last_step":events})
	step_us = 0
	if pending > 0:
		updated.append(us)
		pending = 0
	elif us*144 > 1000000:
		late_idle += 1
	late += int(us*144 > 1000000)
	gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if memory.size() < 1 or (memory.size() == 1 and physics.size() >= STEPS/2):
		memory.append(_resources())
	if tick == WARM+STEPS:
		RenderingServer.frame_pre_draw.disconnect(_pre_draw)
		RenderingServer.frame_post_draw.disconnect(_frame)
		physics_frame.disconnect(_begin_step)
		memory.append(_resources())
		_finish.call_deferred()


func _finish() -> void:
	var battle := room.dungeon.battle
	var see: RefCounted = room.scenery.see
	var count: int = see.spots.size() if see != null else 0
	if see != null:
		invalid = invalid or count != 4 or not battle.fighters.all(func(hero): return see.spots.has(hero))
	elif not name_of_case.begins_with("cove"):
		invalid = true
	var fired := 0
	for hero in battle.fighters:
		var held := battle.triggers.holdings(hero.slot)
		if held.filter(func(item): return item.weapon == 0).size() != 4:
			invalid = true
		for item in held:
			fired += item.fired+item.changed
	var n := frames.size()
	if invalid or not _valid_view() or physics.size() != STEPS or n < 2 or updated.is_empty() \
			or battle.fighters.size() != 4 or battle.enemies_left() != 12 or room.foe_views.size() < 12 \
			or hits == 0 or shots == 0 or fired == 0 or gpu <= 0 or calls == 0:
		printerr("INVALID sample: tick=",tick," hits=",hits," shots=",shots," triggers=",fired," GPU=",gpu," invalid=",invalid)
		quit(2)
		return
	var total := 0
	for us in frames:
		total += us
	frames.sort()
	physics.sort()
	updated.sort()
	var report := {
		"profile":{"schema":1,"case":name_of_case,"seed":room.floor_seed,"scene":room.scene_file_path,
			"hud":hud.get_script().resource_path,"adapter":RenderingServer.get_video_adapter_name(),
			"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
			"driver":RenderingServer.get_current_rendering_driver_name(),"debug":OS.is_debug_build(),
			"size":str(root.size),"msaa":root.msaa_3d,"hz":Engine.physics_ticks_per_second,"warm":WARM,"steps":STEPS},
		"combat":{"hits":hits,"shots":shots,"triggers":fired,"cutaways":count,"players":4,"foes":12,
			"items":4,"sauces":3,"backlog":battle.triggers.backlog,"late_ticks":battle.triggers.late},
		"fps":n*1e6/total,"frames":n,"updates":updated.size(),"late_idle":late_idle,"over144":100.0*late/n,
		"p95":frames[ceili(.95*n)-1]/1e3,"p99":frames[ceili(.99*n)-1]/1e3,"worst":frames[-1]/1e3,
		"step95":physics[ceili(.95*STEPS)-1]/1e3,"update95":updated[ceili(.95*updated.size())-1]/1e3,
		"gpu":gpu/n,"calls":float(calls)/n,"resources":memory,"spikes":spikes,"conversion":first_conversion}
	room.queue_free()
	await process_frame
	await process_frame
	print("PERF_JSON ",JSON.stringify(report))
	quit()
