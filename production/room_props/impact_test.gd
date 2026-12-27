extends SceneTree
## -- morning|mall [extra] [second] [weapon=corn] [reverse] [fight] [out=...]，录制用 --fixed-fps 60。
const BreakView = preload("break_view.gd")

class Pilot:
	extends "../whitebox_room/pilot.gd"
	var aim := Vector3.ZERO
	var strike := false
	var walk := Vector3.ZERO

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.aim = aim
		frame.attack = strike
		frame.move = walk
		strike = false
		return frame

var place: Node3D
var failed := false
var prefix := ""


func expect(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok


func snap(label: String) -> void:
	if prefix.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(prefix+label+".png")


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var mall := "mall" in args
	var extra := "extra" in args
	var theme := "mall" if mall else "morning"
	for arg in args:
		if arg.begins_with("out="):
			prefix = arg.trim_prefix("out=")
	place = load("res://../production/"+theme+"_room/room.tscn").instantiate()
	place.live = false
	place.crossing.least_seconds = 0.0
	root.add_child(place)
	place.set_physics_process(false)
	while place.crossing.busy or not place.curtain.opened():
		await process_frame
	place.hud.help_shown = false
	place.hud.say("")
	var s: Node3D = place.dungeon
	var f: Node3D = s.battle.fighters[0]
	var pilot := Pilot.new()
	place.pilots.assign([pilot])
	var group: Array = place.world.parts.values()[int(extra)]
	var piece = group[int("second" in args)]
	var view: BreakView = place.scenery._breaks
	var item: BreakView.Item = view._pieces[piece]
	var way := Vector3.FORWARD if mall else Vector3.RIGHT
	if extra:
		way = Vector3.RIGHT if not mall else Vector3(0.79,0,-0.613).normalized()
	if "reverse" in args:
		way = -way
	var start: Vector3 = piece.center - way*1.94
	if not "fight" in args:
		for room in s.rooms:
			room.phase = room.Phase.CLEARED
	f.relocate(start,0)
	place.actors[0].snap()
	place.camera.snap()
	pilot.aim = way
	for i in 60:
		await physics_frame
		place.advance()
	if "fight" in args:
		await _combat(pilot,piece)
		# 战斗录制可能刚好在发声中结束，留几帧给 Movie Maker 混音器释放播放对象。
		s.restart()
		for i in 6:
			await process_frame
		quit(int(failed))
		return
	print("START frame ",Engine.get_frames_drawn())
	await snap("ready")
	expect(not s.battle.clear_line(start,piece.center),"solid before strike")
	var impact := -1
	for i in 172:
		await physics_frame
		pilot.strike = i == 35
		place.advance()
		if impact<0 and piece.broken_at>=0:
			impact = i
			print("HIT frame ",Engine.get_frames_drawn()," impulse ",piece.impulse)
			expect(item.model.visible and not item.released and piece.impulse.dot(way)>0.5,"intact at contact, pushing away")
			await snap("impact")
		if impact>=0 and i==impact+10:
			await snap("split")
		if impact>=0 and i==impact+25:
			await snap("flight")
	expect(impact>=35 and item.released and piece.shape.disabled,"separation after contact")
	expect(s.battle.clear_line(start,piece.center),"path open")
	var advance := 0.0
	var grounded := 0
	for shard in item.pieces:
		advance += (shard.body.position-shard.origin).dot(piece.impulse)
		if shard.mesh.visible and shard.body.position.y>=-0.01 and shard.body.position.y<0.6:
			grounded += 1
	print("SHARDS ",item.pieces.size()," grounded ",grounded," mean forward ",advance/item.pieces.size())
	expect(grounded==item.pieces.size() and advance>0.15*grounded,"resting debris in strike direction")
	await snap("landed")
	if prefix.is_empty():
		for i in 480:
			await physics_frame
			place.advance()
	var rest := {}
	for part in group:
		var model: BreakView.Item = view._pieces[part]
		if model.released:
			for shard in model.pieces:
				rest[shard] = shard.body.position
	expect(rest.size()>=item.pieces.size() and item.pieces.all(func(shard): return shard.mesh.visible),"persists while idle")
	var goal: Vector3 = piece.center+piece.impulse*1.45
	var destination := goal
	var target := INF
	for shard: BreakView.Shard in rest:
		var at: Vector3 = rest[shard]
		var score := at.distance_to(goal)
		if score<target:
			destination = at
			target = score
	destination.y = 0.0
	pilot.walk = f.global_position.direction_to(destination)
	pilot.aim = pilot.walk
	print("WALK frame ",Engine.get_frames_drawn()," to ",destination)
	var kicked := -1
	for i in 164:
		await physics_frame
		if i==96:
			pilot.walk = Vector3.ZERO
		place.advance()
		if kicked<0 and view.kicks>0:
			kicked = i
			print("KICK frame ",Engine.get_frames_drawn())
		if kicked>=0 and i==kicked+10:
			await snap("kick")
	var moved := 0
	for shard: BreakView.Shard in rest:
		if shard.last_kick>0 and shard.body.position.distance_to(rest[shard])>0.18:
			moved += 1
	print("KICKS ",view.kicks," moved ",moved," walk ",f.global_position-start)
	expect(view.kicks>0 and moved>0,"foot moves settled bodies")
	expect((f.global_position-start).dot(way)>2.57,"player walks through")
	await snap("after")
	print("END frame ",Engine.get_frames_drawn())
	s.restart()
	expect(view.kicks == 0 and not item.released,"instant reset")
	place._react()
	await physics_frame
	place.advance()
	expect(not s.battle.clear_line(start,piece.center) and item.model.visible and item.pieces.all(func(shard): return shard.body.freeze and not shard.mesh.visible),"restart")
	for i in 6:
		await process_frame
	if prefix.is_empty():
		var old: WeakRef = weakref(item.pieces[0].body)
		await place.change_floor(7)
		await process_frame
		expect(old.get_ref()==null and place.scenery._breaks.kicks==0,"floor replacement frees bodies")
	quit(int(failed))


func _combat(pilot: Pilot, piece: BreakView.PropWorld.Piece) -> void:
	var battle: Node3D = place.dungeon.battle
	var hits := 0
	print("START frame ",Engine.get_frames_drawn())
	for i in 480:
		await physics_frame
		if i==30:
			pilot.strike = true
		if i==74:
			place.pilots.assign(place._make_pilots(1))
		place.advance()
		if piece.broken_at == battle.ticks:
			print("HIT frame ",Engine.get_frames_drawn()," pitch ",rad_to_deg(place.camera.pitch()))
		for event in battle.events:
			if event.kind == &"hit" and event.dealt:
				hits += 1
		if i==61 or i==230:
			await snap("fight%d" % i)
	print("END frame ",Engine.get_frames_drawn()," combat hits ",hits)
	expect(piece.broken_at>=0 and hits>0,"prop and combat in live room")
