extends SceneTree
## Diagnostic probes only. Use perf_run.gd for the unmodified scene and regression results.
const Preview = preload("../preview.gd")
const Fixture = preload("pressure_case.gd")
const ROOM_FOES := Fixture.ROOM_FOES

class TransformMark:
	extends Node3D
	var transformed := 0

	func _ready() -> void:
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			transformed = Time.get_ticks_usec()


class FrameTail:
	extends TransformMark
	var done := 0
	var physics := 0

	func _physics_process(_delta: float) -> void:
		physics = Time.get_ticks_usec()

	func _process(_delta: float) -> void:
		done = Time.get_ticks_usec()


class TimedMap:
	extends "../../dungeon_floor/view/mini_map.gd"
	var usec := 0
	var draws := 0
	var plans := 0
	var pins := 0
	var force_redraw := false

	func _process(delta: float) -> void:
		super._process(delta)
		if force_redraw:
			queue_redraw()
			_ink.queue_redraw()
			_pins.queue_redraw()

	func _draw_plan() -> void:
		var start := Time.get_ticks_usec()
		super._draw_plan()
		usec += Time.get_ticks_usec()-start
		plans += 1

	func _draw_party() -> void:
		var start := Time.get_ticks_usec()
		super._draw_party()
		usec += Time.get_ticks_usec()-start
		pins += 1

	func _draw() -> void:
		var start := Time.get_ticks_usec()
		super._draw()
		usec += Time.get_ticks_usec()-start
		draws += 1


class TimedHud:
	extends "../../dungeon_floor/view/floor_hud.gd"
	var usec := 0
	var text_us := 0
	var lines := 0
	var started := 0

	func _init() -> void:
		super()
		map.free()
		map = TimedMap.new()
		map.tints = COLORS
		add_child(map)

	func _draw() -> void:
		text_us = 0
		lines = 0
		started = Time.get_ticks_usec()
		super._draw()
		usec = Time.get_ticks_usec()-started

	func _text(at: Vector2, text: String, size_px: int, color: Color, width := -1.0, center := false) -> void:
		var start := Time.get_ticks_usec()
		super._text(at,text,size_px,color,width,center)
		text_us += Time.get_ticks_usec()-start
		lines += 1


class TimedEdge:
	extends "../../whitebox_room/view/foe_edge.gd"
	var usec := 0

	func present(foe: Foe) -> void:
		var start := Time.get_ticks_usec()
		super.present(foe)
		usec = Time.get_ticks_usec()-start


class TimedFoe:
	extends "../../whitebox_room/view/foe_view.gd"
	var usec := 0
	var overlay_changes := 0
	var previous := 0

	func _init() -> void:
		edge = TimedEdge.new()

	func present(delta: float) -> void:
		var start := Time.get_ticks_usec()
		super.present(delta)
		usec = Time.get_ticks_usec()-start
		var state := 1 if foe.flash>0 else (2 if foe.frozen>0 else 0)
		overlay_changes = _meshes.size() if state!=previous else 0
		previous = state


class TimedLink:
	extends "../../whitebox_room/view/link_view.gd"
	var usec := 0
	func present(delta: float, eye: Vector3) -> void:
		var start := Time.get_ticks_usec()
		super.present(delta,eye)
		usec = Time.get_ticks_usec()-start


class TimedTrail:
	extends "../../whitebox_room/view/trail_view.gd"
	var usec := 0
	func present(delta: float) -> void:
		var start := Time.get_ticks_usec()
		super.present(delta)
		usec = Time.get_ticks_usec()-start


class TimedCoat:
	extends "../../whitebox_room/view/sauce_view.gd"
	var done := 0
	func present(delta: float, battle: Battle) -> void:
		super.present(delta,battle)
		done = Time.get_ticks_usec()


class TimedCamera:
	extends "res://players/party_camera.gd"
	var start := 0
	var done := 0
	func advance(delta: float) -> void:
		start = Time.get_ticks_usec()
		super.advance(delta)
		done = Time.get_ticks_usec()


# Test-only boundaries around the real advance(). No changes to the shared room.
class ProfiledRoom:
	extends Preview
	var rules_start := 0
	var rules_end := 0
	var place_start := 0
	var place_end := 0
	var actors_start := 0

	func _make_parts() -> void:
		camera.free()
		camera = TimedCamera.new()
		super._make_parts()
		if "render" in OS.get_cmdline_user_args():
			hud.free()
			var timed := TimedHud.new()
			timed.dungeon = dungeon
			timed.map.session = dungeon
			hud = timed

	func _dress(slot: int, look: ActorView.Look) -> void:
		super._dress(slot,look)
		# Install the probes before warm-up. Keep the normal actor and weapon.
		var actor := actors[slot]
		actor._link.free()
		actor._trail.free()
		coats[slot].free()
		actor._link = TimedLink.new()
		actor.add_child(actor._link)
		actor._link.setup(actor.performer,look==ActorView.Look.WEAVER)
		actor._trail = TimedTrail.new()
		actor.add_child(actor._trail)
		actor._trail.setup(actor.weapon)
		coats[slot] = TimedCoat.new()
		actor.add_child(coats[slot])
		coats[slot].setup(actor.fighter,actor.weapon)

	func _keep_dummy() -> void:
		super._keep_dummy()
		rules_start = Time.get_ticks_usec()

	func _after_rules() -> void:
		super._after_rules()
		rules_end = Time.get_ticks_usec()

	func _react() -> void:
		super._react()
		actors_start = Time.get_ticks_usec()

	func _present_place() -> void:
		place_start = Time.get_ticks_usec()
		super._present_place()
		place_end = Time.get_ticks_usec()


var scene: Preview
var index: int
var times := PackedInt64Array()
var steps := PackedInt64Array()
var last := 0
var draws := 0
var hits := 0
var shot_peak := 0
var failures := 0
var rules_us := 0
var views_us := 0
var place_us := 0
var gpu_ms := 0.0
var fixture := Fixture.new()
var tick_frames := 0
var tick_over := 0
var draw_over := 0
var ticked := false
var parts := {}
var render_probe := false
var mirror: SubViewport
var pre_draw := 0
var draw_times := [[],[]]
var gaps := [[],[]]
var tail: FrameTail
var head: TransformMark
var process_start := 0
var tick_end := 0
var deferred_end := 0
var sync_parts := [{"before":[],"process":[],"after":[]},
	{"before":[],"process":[],"after":[],"to_hud":[],"from_hud":[],"post_queue":[],
	"transforms":[],"after_transforms":[],"physics_tail":[],"no_text":[],"one_text":[],"many_text":[]}]
var new_labels := 0
var alternate := false
var trials := [[],[],[],[]]
var extra_steps := 0
var step_us := 0
var root_cpu := 0.0
var root_calls := 0
var mirror_calls := 0
var mirror_cpu := 0.0
var mirror_gpu := 0.0
var refreshes := 0
var refreshing := false
var overlay_total := 0
var overlay_changes := 0
var hud_us := 0
var text_us := 0
var lines := 0
var hud_draws := 0
var watched: Array[TimedFoe] = []


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var check := "check" in args
	if not preload("../../pressure_host.gd").allowed(not check):
		quit(2)
		return
	if not check and (DisplayServer.get_name()=="headless" or "--fixed-fps" in OS.get_cmdline_args()
			or "--write-movie" in OS.get_cmdline_args()):
		printerr("Use an uncaptured render window and real time.")
		quit(1)
		return
	render_probe = "render" in args
	alternate = render_probe and "map_ab" in args
	var focus := "focus" in args and not render_probe
	var compare := "compare" in args or focus or render_probe
	if compare and (args.has("items") or args.has("mall_items") or args.has("heavy")
			or args.has("weapon=corn") or Array(args).any(func(arg): return arg.begins_with("sauces="))):
		printerr("Comparison requires unmodified loadouts.")
		quit(1)
		return
	scene = ProfiledRoom.new() if compare else load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	var variant := Preview.Hall.CINEMA if "mall" in args else Preview.Strand.COVE
	if "mill" in args:
		variant = Preview.Village.MILL
	index = scene.find_room(variant)
	if index<0 or scene.dungeon.battle.fighters.size()!=1:
		printerr("Expected gallery/shore seed and one initial player.")
		quit(1)
		return
	print("BENCH ",RenderingServer.get_video_adapter_name()," size=",root.size,
		" debug=",OS.is_debug_build()," cap=",Engine.max_fps," vsync=",DisplayServer.window_get_vsync_mode(),
		" msaa_enum=",root.msaa_3d," physics=",Engine.physics_ticks_per_second,
		" seed=",scene.floor_seed," room=",index+1)
	RenderingServer.frame_post_draw.connect(_draw)
	physics_frame.connect(_tick)
	if compare:
		if not check:
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		if render_probe:
			head = TransformMark.new()
			root.add_child(head)
			tail = FrameTail.new()
			tail.process_priority = 100000
			tail.process_physics_priority = 100000
			root.add_child(tail)
			process_frame.connect(_process_start)
			if scene.theme==Preview.DockTheme:
				mirror = scene.scenery.weather.mirror
				if not check:
					RenderingServer.viewport_set_measure_render_time(mirror.get_viewport_rid(),true)
			RenderingServer.frame_pre_draw.connect(_pre_draw)
			await _case("sauced_4p",4,12,true,480,check)
			RenderingServer.frame_pre_draw.disconnect(_pre_draw)
			process_frame.disconnect(_process_start)
		elif focus:
			await _case("fight_4p",4,4,false,480,check)
		else:
			for players: int in [1,2,4]:
				await _case("idle_%dp" % players,players,0,false,300,check)
				await _case("fight_%dp" % players,players,4,false,480,check)
			await _case("crowd_4p",4,12,false,480,check)
		if not render_probe:
			await _case("items_4p",4,12,true,480,check)
		if focus:
			await _case("sauced_4p",4,12,true,480,check)
	else:
		if "heavy" not in args:
			await _case("idle",1,0,false,360,check)
			await _case("solo",1,4,false,480,check)
		await _case("heavy",4,12,true,960,check)
	physics_frame.disconnect(_tick)
	RenderingServer.frame_post_draw.disconnect(_draw)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failures>0))


func _case(label: String,players: int,enemies: int,items: bool,ticks: int,check: bool) -> void:
	failures += fixture.prepare(scene,index,players,enemies,items,scene is ProfiledRoom)
	if render_probe:
		for foe in scene.dungeon.battle.foes:
			var view := TimedFoe.new()
			scene.add_child(view)
			view.setup(foe)
			scene.foe_views[foe] = view
			watched.append(view)
	if label=="sauced_4p":
		failures += fixture.season(scene)
	await _wait(80 if check else 150)
	if not check:
		times.clear()
		steps.clear()
		parts = {"actor_other":[],"link":[],"trail":[],"foes":[],"effects":[]}
		if render_probe:
			parts.merge({&"ice":[],&"tea":[],&"chocolate":[],&"lasagna":[],&"edges":[]})
			var map := (scene.hud as TimedHud).map as TimedMap
			map.usec = 0
			map.draws = 0
			map.plans = 0
			map.pins = 0
		draws = 0
		hits = 0
		shot_peak = 0
		rules_us = 0
		views_us = 0
		place_us = 0
		gpu_ms = 0
		tick_frames = 0
		tick_over = 0
		draw_over = 0
		ticked = false
		last = Time.get_ticks_usec()
		await _wait(ticks)
		last = 0
		_report(label)
	_check(players,enemies,items)


func _wait(ticks: int) -> void:
	for j in ticks:
		await physics_frame


func _tick() -> void:
	var slot := scene.effects.numbers._next if render_probe else 0
	if render_probe:
		head.position.x += 1
	var start := Time.get_ticks_usec()
	scene.advance()
	if last==0:
		return
	var elapsed := Time.get_ticks_usec()-start
	steps.append(elapsed)
	if render_probe:
		step_us += elapsed
	if scene is ProfiledRoom:
		ticked = true
		var profiled := scene as ProfiledRoom
		rules_us += profiled.rules_end-profiled.rules_start
		views_us += profiled.place_start-profiled.rules_end
		place_us += profiled.place_end-profiled.place_start
		var cam := scene.camera as TimedCamera
		var actors_end := (scene.coats[-1] as TimedCoat).done
		var links := 0
		var trails := 0
		for actor in scene.actors:
			links += (actor._link as TimedLink).usec
			trails += (actor._trail as TimedTrail).usec
		parts.actor_other.append(actors_end-profiled.actors_start-links-trails)
		parts.link.append(links)
		parts.trail.append(trails)
		parts.foes.append(cam.start-actors_end)
		parts.effects.append(profiled.place_start-cam.done)
		if render_probe:
			var edges := 0
			for def in ROOM_FOES:
				parts[def.look].append(0)
			for view in watched:
				parts[view.foe.def.look][-1] += view.usec
				edges += (view.edge as TimedEdge).usec
				overlay_total += view._meshes.size()
				overlay_changes += view.overlay_changes
			parts.edges.append(edges)
	var battle := scene.dungeon.battle
	shot_peak = maxi(shot_peak,battle.shots.size())
	for event in battle.events:
		if event.kind==&"hit":
			hits += 1
	if render_probe:
		extra_steps += int(tick_end!=0)
		new_labels = posmod(scene.effects.numbers._next-slot,scene.effects.numbers.MAX_LABELS)
		# Bracket the room's dirty transforms, independent of the engine's flush order.
		tail.position.x += 1
		tick_end = Time.get_ticks_usec()
		_end_queue.call_deferred()
		if alternate:
			# 15-step ABBA blocks, eight cycles. Same scene, no additional gameplay steps.
			((scene.hud as TimedHud).map as TimedMap).force_redraw = ((steps.size()-1)/15)%4 in [1,2]


func _end_queue() -> void:
	deferred_end = Time.get_ticks_usec()


func _process_start() -> void:
	process_start = Time.get_ticks_usec()


func _pre_draw() -> void:
	# UPDATE_ONCE stays on the node even after the server consumes the request.
	# In this isolated run only advance() calls follow(), once per scene step.
	refreshing = mirror!=null and (mirror.render_target_update_mode==SubViewport.UPDATE_ALWAYS
		or (ticked and mirror.render_target_update_mode==SubViewport.UPDATE_ONCE))
	pre_draw = Time.get_ticks_usec()


func _draw() -> void:
	if last==0:
		return
	var now := Time.get_ticks_usec()
	times.append(now-last)
	last = now
	draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if scene is ProfiledRoom:
		if render_probe:
			var hud := scene.hud as TimedHud
			if hud.usec>0:
				hud_us += hud.usec
				text_us += hud.text_us
				lines += hud.lines
				hud_draws += 1
			if times.size()>1:
				draw_times[int(ticked)].append(now-pre_draw)
				gaps[int(ticked)].append(pre_draw-(now-times[-1])-step_us)
				# On catch-up frames measure only the tail of the final physics step.
				var boundary := tick_end if ticked else now-times[-1]
				var spans: Dictionary = sync_parts[int(ticked)]
				spans.before.append(process_start-boundary)
				spans.process.append(tail.done-process_start)
				spans.after.append(pre_draw-tail.done)
				if ticked and hud.started>=boundary and hud.started+hud.usec<=process_start:
					spans.to_hud.append(hud.started-boundary)
					spans[["no_text","one_text","many_text"][mini(new_labels,2)]].append(hud.started-boundary)
					spans.from_hud.append(process_start-hud.started-hud.usec)
					spans.post_queue.append(process_start-deferred_end)
					if mini(head.transformed,tail.transformed)>=deferred_end:
						spans.transforms.append(absi(head.transformed-tail.transformed))
						spans.after_transforms.append(process_start-maxi(head.transformed,tail.transformed))
					spans.physics_tail.append(process_start-tail.physics)
				if alternate:
					var group := 2*int((hud.map as TimedMap).force_redraw)+int(ticked)
					trials[group].append([times[-1],pre_draw-process_start,now-pre_draw])
			hud.usec = 0
			tick_end = 0
			step_us = 0
			root_cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
			root_calls += root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			if refreshing:
				refreshes += 1
				mirror_calls += mirror.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
				mirror_cpu += RenderingServer.viewport_get_measured_render_time_cpu(mirror.get_viewport_rid())
				mirror_gpu += RenderingServer.viewport_get_measured_render_time_gpu(mirror.get_viewport_rid())
		if times.size()>1:
			var late := int(times[-1]*144>1000000)
			if ticked:
				tick_frames += 1
				tick_over += late
			else:
				draw_over += late
		ticked = false
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())


func _report(label: String) -> void:
	if times.size()<2 or steps.is_empty():
		failures += 1
		return
	# The first callback may cover only the tail of a frame.
	times.remove_at(0)
	times.sort()
	steps.sort()
	var total := 0
	var over := 0
	for us in times:
		total += us
		over += int(us*144>1000000)
	var n := times.size()
	print("RESULT %s frames=%d seconds=%.2f fps=%.1f p95=%.2fms p99=%.2fms over144=%.2f%% step95=%.2fms draws=%.0f hits=%d shots_peak=%d" % [
		label,n,total/1e6,n*1e6/total,times[ceili(.95*n)-1]/1e3,
		times[ceili(.99*n)-1]/1e3,100.0*over/n,steps[ceili(.95*steps.size())-1]/1e3,
		float(draws)/(n+1),hits,shot_peak])
	if scene is ProfiledRoom:
		var divisor := steps.size()*1000.0
		print("MEAN %s rules=%.3fms views=%.3fms place=%.3fms root_gpu=%.3fms" % [
			label,rules_us/divisor,views_us/divisor,place_us/divisor,gpu_ms/(n+1)])
		var report := "PARTS %s mean/p95_ms" % label
		for key in parts:
			var sample: Array = parts[key]
			sample.sort()
			var sum := 0
			for us: int in sample:
				sum += us
			report += " %s=%.3f/%.3f" % [key,sum/divisor,sample[ceili(.95*sample.size())-1]/1e3]
		print(report)
		if render_probe:
			var map := (scene.hud as TimedHud).map as TimedMap
			print("MAP background=%d plans=%d pins=%d draw_per_frame=%.4fms extra_steps=%d" % [
				map.draws,map.plans,map.pins,map.usec/((n+1)*1e3),extra_steps])
			if alternate:
				for i in trials.size():
					var rows: Array = trials[i]
					if rows.is_empty():
						continue
					var summary := "MAP_AB forced=%d tick=%d n=%d median_ms" % [i>>1,i%2,rows.size()]
					for column in 3:
						var data := rows.map(func(row): return row[column])
						data.sort()
						summary += " %s=%.3f" % [["frame","process_to_draw","draw"][column],data[data.size()>>1]/1e3]
					print(summary)
			if hud_draws>0:
				print("HUD draws=%d mean=%.3fms text=%.3fms lines=%.1f" % [
					hud_draws,hud_us/(hud_draws*1e3),text_us/(hud_draws*1e3),float(lines)/hud_draws])
			print("RENDER root_cpu=%.3fms root_calls=%.0f overlay_changed=%d/%d" % [
				root_cpu/(n+1),float(root_calls)/(n+1),overlay_changes,overlay_total])
			if mirror!=null:
				print("MIRROR size=%s requested=%d/%d cpu=%.3fms gpu=%.3fms calls=%.0f" % [
					mirror.size,refreshes,n+1,mirror_cpu/maxi(refreshes,1),mirror_gpu/maxi(refreshes,1),
					float(mirror_calls)/maxi(refreshes,1)])
				if refreshes==0:
					failures += 1
			for i in 2:
				var span: Array = draw_times[i]
				if span.is_empty():
					continue
				span.sort()
				gaps[i].sort()
				print("DRAW tick=%d frames=%d median=%.3fms p95=%.3fms other_median=%.3fms" % [
					i,span.size(),span[span.size()>>1]/1e3,span[ceili(.95*span.size())-1]/1e3,
					gaps[i][span.size()>>1]/1e3])
				var sync := "SYNC tick=%d median/p95_ms" % i
				for key in sync_parts[i]:
					var data: Array = sync_parts[i][key]
					if data.is_empty():
						continue
					data.sort()
					if data[0]<0:
						printerr("Out-of-order frame boundaries: ",key)
						failures += 1
					sync += " %s=%.3f/%.3f" % [key,data[data.size()>>1]/1e3,data[ceili(.95*data.size())-1]/1e3]
					if data.size()!=span.size():
						sync += "(n=%d)" % data.size()
				print(sync)
		print("LATE %s with_step=%d/%d no_step=%d/%d" % [
			label,tick_over,tick_frames,draw_over,n-tick_frames])
		if tick_over+draw_over!=over:
			printerr("Incomplete frame classification")
			failures += 1


func _check(players: int,enemies: int,items: bool) -> void:
	var battle := scene.dungeon.battle
	var see: RefCounted = scene.scenery.see
	var count := 0
	if see!=null:
		count = see.spots.size()
		if count!=battle.fighters.size() or not battle.fighters.all(func(h): return see.spots.has(h)):
			printerr("Cutaway must track players only")
			failures += 1
	elif scene.theme==Preview.HallTheme or "mill" in OS.get_cmdline_user_args():
		printerr("Missing player cutaway")
		failures += 1
	var fired := 0
	for hero in battle.fighters:
		var holdings := battle.triggers.holdings(hero.slot)
		var item_count := holdings.filter(func(h): return h.weapon==0).size()
		if scene is ProfiledRoom and item_count!=(Preview.MALL_ITEMS.size() if items else 0):
			printerr("Unexpected item count: ",item_count)
			failures += 1
		for item in holdings:
			fired += item.fired+item.changed
	print("CHECK players=",battle.fighters.size()," foes=",battle.enemies_left()," cutaways=",count," triggers=",fired)
	if battle.enemies_left()!=enemies or battle.fighters.size()!=players:
		failures += 1
