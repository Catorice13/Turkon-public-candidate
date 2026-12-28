extends RefCounted
const W = preload("../service.gd")
var mistake := false
var fooled := false
var reaction := 30
var jitter := 0
var rng := RandomNumberGenerator.new()
var offsets := {}


func input(w: W, f: W.Fighter) -> W.InputFrame:
	var cmd := W.InputFrame.new()
	var at := W.flat(f.global_position)
	var dest := Vector2((f.slot-(w.fighters.size()-1)*0.5)*0.76,W.PAD)
	cmd.aim = W.PartyFrame.ahead()
	if w.phase == W.WAIT and w.ticks < 45:
		return cmd
	if w.phase == W.RUN:
		var due := 9999
		dest = Vector2(at.x,1.56)
		for d in w.dishes:
			if d.state != W.BELT or d.progress < reaction or d.fake and not (fooled and d.food == 4):
				continue
			var gate := 0 if d.fake else d.food
			if mistake and d.id == 0:
				gate = (d.food+1)%w.card.ports
			var seat := 0
			match w.fighters.size():
				2: seat = gate/2
				3: seat = maxi(0,gate-1)
				4: seat = gate
			if seat != f.slot:
				continue
			var x := w.card.window_x(gate)
			var eta := W.BEND+roundi((x*w.direction+W.HALF)/0.05)-d.progress
			if eta < -16:
				continue
			if eta < due:
				due = eta
				dest.x = x
		var press := 10
		if jitter > 0 and due < 9999:
			var key := Vector2i(f.slot,w.age+due)
			if not offsets.has(key):
				offsets[key] = rng.randi_range(-jitter,jitter)
			press += offsets[key]
		if due == press:
			cmd.attack = true
			cmd.aim = f.global_position.direction_to(W.point(dest.x,0))
		if absf(at.x-dest.x) > 2.38 and f.dodge_cool == 0 and f.state == W.Fighter.State.FREE:
			cmd.dodge = true
			dest.y = at.y
	elif w.phase == W.RESULT:
		cmd.interact_held = w.age >= 98 and w.age%7 == 0 and f.slot == 0
		if w.tier() > 0:
			dest = Vector2([-1.15,-2.67,1.55,3.06][f.slot],W.PAD+0.5)
	var delta := dest-at
	if delta.length() > 0.09:
		var v := Vector2.from_angle(snappedf(delta.angle(),PI/4))
		cmd.move = W.point(v.x,v.y)
	return cmd
