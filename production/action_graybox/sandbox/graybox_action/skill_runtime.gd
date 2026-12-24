extends RefCounted
## Fixed-step SkillRecipe interpreter. All stage transitions are data or
## generic event predicates. It never moves a body or reads a rendered mesh.
const Space = preload("skill_space.gd")
const Trajectory = preload("skill_trajectory.gd")
const Feet = preload("skill_feet.gd")
const Afterimages = preload("skill_afterimages.gd")
const Reaction = preload("skill_reaction.gd")
const Delivery = preload("skill_delivery.gd")

var space := Space.new()
var feet := Feet.new()
var mirrors := Afterimages.new()
var delivery := Delivery.new()
var recipe := {}
var active := false
var tick := 0
var skill_id := 0
var index := 0
var age := 0
var next_stage := ""
var heading := Vector3.FORWARD
var entry_heading := Vector3.FORWARD
var start_root := Vector3.ZERO
var root := Vector3.ZERO
var height := 0.0
var plan := {}
var move_result := {}
var pose := {}
var live_weapon := {}
var traces: Array[Dictionary] = []
var events: Array[Dictionary] = []
var history: Array[Dictionary] = []
var targets := {}
var hits := {}
var feedback_seen := {}
var hold := {}
var impact := {}
var previous_samples := {}
var committed := false
var cancel_expires := -1
var health := 100.0
var first_hit := {}
var last_pose := {}
var foot_sample := {}
var seen_incoming := {}
var last_stop := ""
var blocked_branch := ""
var interrupt_branch := ""
var shadow := {}
var shadow_weapon := {}
var anchor := {}
var body_visible := true
var screen_fits := Callable()
var base_contact := {}
var preceding_weapon := {}
var bridge_weapon := {}
var charging := false
var charge_capped := false
var reaction_used := false
var disc := {}
var delivery_data := {}
var catch_at := Vector3.ZERO
var aim_target := Vector3.FORWARD
var world: CharacterBody3D

func configure(body: CharacterBody3D, target_map: Dictionary) -> void:
	world = body
	targets = target_map

func emit(kind: String, data := {}) -> void:
	var e := {"tick":tick, "skill":skill_id, "stage":stage_id(), "age":age, "event":kind}
	e.merge(data, true)
	events.append(e)
	history.append(e.duplicate(true))

func stage_id() -> String:
	return str(recipe.stages[index].id) if not recipe.is_empty() and index < recipe.stages.size() else ""

func start(r: Dictionary, origin: Vector3, facing: Vector3, old_feet: Array = []) -> bool:
	if active or delivery.state in ["Away","Return"] or not validate(r).is_empty():
		return false
	recipe = r
	active = true
	skill_id += 1
	index = 0
	age = 0
	next_stage = ""
	heading = flat(facing).normalized()
	if heading == Vector3.ZERO:
		heading = Vector3.FORWARD
	entry_heading = heading
	start_root = origin
	root = origin
	height = 0.0
	hits.clear()
	feedback_seen.clear()
	hold.clear()
	impact.clear()
	previous_samples.clear()
	seen_incoming.clear()
	first_hit.clear()
	committed = false
	cancel_expires = -1
	last_stop = ""
	blocked_branch = ""
	interrupt_branch = ""
	shadow.clear()
	shadow_weapon.clear()
	anchor.clear()
	body_visible = true
	base_contact.clear()
	preceding_weapon.clear()
	bridge_weapon.clear()
	charge_capped = false
	reaction_used = false
	delivery.reset()
	delivery_data.clear()
	disc.clear()
	last_pose.clear()
	pose.clear()
	foot_sample.clear()
	feet.reset(root, heading, old_feet)
	return true

static func validate(r: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var stages: Array = r.get("stages", [])
	if stages.is_empty():
		return ["No stages"]
	var ids := {}
	for s in stages:
		var id := str(s.get("id", ""))
		if id.is_empty() or ids.has(id):
			errors.append("Missing or duplicate stage " + id)
		ids[id] = true
		var length := int(s.get("ticks", 0))
		if length < 1:
			errors.append(id + " has no duration")
		var strike_ids := {}
		for w in s.get("contacts", []):
			if str(w.get("id", "")).is_empty() or strike_ids.has(w.get("id", "")):
				errors.append(id + " has duplicate or unnamed Strike")
			strike_ids[w.get("id", "")] = true
			if not (int(w.open) >= 1 and int(w.open) <= int(w.peak) and int(w.peak) <= int(w.close) and int(w.close) <= length):
				errors.append(id + " has invalid Contact interval")
	for s in stages:
		for key in ["on_block", "on_end", "on_miss", "interrupt"]:
			if s.has(key) and str(s[key]) != "$end" and not ids.has(str(s[key])):
				errors.append("Unknown stage " + str(s[key]))
	return errors

func begin_step(step: int, body_root: Vector3, aim: Vector3, cancel: bool, incoming: Array = [], charge_held := false) -> void:
	tick = step
	events.clear()
	traces.clear()
	move_result = {}
	if not live_weapon.is_empty():
		preceding_weapon = {"sample":live_weapon, "root":root}
	live_weapon = {}
	shadow = {}
	shadow_weapon = {}
	root = body_root
	_pending_incoming = incoming
	if not next_stage.is_empty():
		var dest := next_stage
		next_stage = ""
		_transition(dest)
		if not active:
			return
	if not hold.is_empty() and tick >= int(hold.until):
		emit("HoldExit", {"group":hold.group})
		hold.clear()
	if not active:
		_incoming_idle()
		return
	if cancel:
		cancel_expires = tick + int(recipe.get("buffer_ticks", 7))
		emit("BufferQueued", {"expires":cancel_expires})
	elif cancel_expires >= 0 and tick > cancel_expires:
		emit("BufferExpired")
		cancel_expires = -1
	var s: Dictionary = recipe.stages[index]
	if age == 0:
		reaction_used = false
		if s.get("aim_in", false) and flat(aim).length_squared() > 0.001:
			heading = flat(aim).normalized()
		var ability: Dictionary = s.get("space", {"kind":"Lunge", "distance":0.0}).duplicate(true)
		bridge_weapon = preceding_weapon.duplicate()
		ability.ticks = ability.get("ticks", s.ticks)
		ability.start_height = height
		if s.has("return_offset_m"):
			ability.destination = start_root + entry_heading * float(s.return_offset_m)
		var ability_heading := heading.rotated(Vector3.UP, deg_to_rad(float(ability.get("yaw_deg",0.0))))
		if s.has("afterimages"):
			mirrors.reset(s.afterimages, first_hit, heading)
			body_visible = false
			emit("BodyHidden", {"position":root, "selectable":true, "invulnerable":false, "armored":false})
		charge_capped = false
		space.start(ability, root, ability_heading)
		emit("Enter", {"id":s.id, "ability":ability.kind})
	if s.get("face_anchor", false) and anchor.has("pos"):
		_face(Vector3(anchor.pos) - root, 0.14)
	var old_age := age
	charging = bool(s.get("charge_input", false)) and charge_held
	if charging:
		age = mini(age + 1, int(s.ticks))
		if age == int(s.ticks) and not charge_capped:
			emit("ChargeFull")
			charge_capped = true
	else:
		age += 1
	aim_target = aim
	s = recipe.stages[index]
	if old_age < age and age == int(s.get("commit", -1)):
		committed = true
		emit("CommitPoint")
	if old_age < age and age == int(s.get("release", -1)):
		emit("Release")
	if s.has("delivery") and old_age < age and age == int(s.delivery.launch):
		delivery_data = s.delivery.duplicate(true)
		delivery.launch(delivery_data.spec, root, heading, tick)
	for edge in s.get("marks", []):
		if old_age < int(edge.at) and age >= int(edge.at):
			emit(str(edge.name))
	if cancel_expires >= tick and age >= int(s.get("cancel_from", 9999)) and height <= 0.001 and interrupt_branch.is_empty():
		emit("Cancel", {"kind":"dodge", "committed":committed})
		last_stop = "cancel"
		stop()
		return
	# Opponent inbox is serviced once after the authoritative ability sample
	# so invulnerability/height decisions use the same step as the movement.
	_pending_incoming = incoming

var _pending_incoming: Array = []

func movement(origin: Vector3, extra_delta: Vector3) -> Vector3:
	plan = space.plan(origin, targets, world, extra_delta)
	return Vector3(plan.delta) - extra_delta

func end_step(previous_root: Vector3, solved_root: Vector3) -> void:
	if not active or plan.is_empty():
		return
	root = solved_root
	var s: Dictionary = recipe.stages[index]
	move_result = space.after_move(previous_root, root, plan)
	height = float(plan.get("height", 0.0))
	var u := clampf(float(age - 1) / maxf(float(s.ticks) - 1.0, 1.0), 0.0, 1.0)
	pose = s.get("pose", {}).duplicate(true)
	var motion := flat(root - previous_root)
	pose["phase"] = u
	pose["segment_id"] = stage_id()
	pose["height_m"] = height
	if pose.get("legs") == "PoleVaultPlant" and height > 0.001:
		pose.legs = "AirTuck"
	pose["facing"] = motion.normalized() if s.get("motion_facing", false) and motion.length_squared() > 0.000001 else heading
	pose["aim"] = pose.facing if s.get("motion_facing", false) else heading
	if age < 5 and not last_pose.is_empty():
		pose.previous = last_pose
		pose.blend = smoothstep(0.0, 4.0, float(age))
	foot_sample = feet.step(root, pose.facing, pose, motion)
	pose.feet_frames = foot_sample.feet_frames
	pose.support = foot_sample.support
	pose.stride_phase = foot_sample.get("stride_phase", 0.0)
	for event in foot_sample.events:
		emit("Foot", {"detail":event})
	_incoming(_pending_incoming)
	_pending_incoming = []
	if not active or not next_stage.is_empty():
		return
	var blocked := bool(move_result.get("blocked", false))
	if not interrupt_branch.is_empty():
		if move_result.get("finished", false) and not plan.get("recovery_pending", false):
			next_stage = interrupt_branch
			interrupt_branch = ""
		return
	if blocked and s.has("on_block") and blocked_branch.is_empty():
		emit("MotionBlocked", {"reason":move_result.get("reason", "")})
		blocked_branch = str(s.on_block)
	if not blocked_branch.is_empty() and height <= 0.00001 and move_result.get("finished", false):
		next_stage = blocked_branch
	if move_result.get("landed", false):
		emit("LandContact")
	if s.has("afterimages"):
		_step_afterimages(s)
	var wp: Dictionary = s.get("weapon", {})
	if not wp.is_empty():
		live_weapon = _sample(wp, root, heading, u)
		live_weapon.enabled = false
		var bridge_steps := int(s.get("bridge_weapon_ticks", 0))
		if not bridge_weapon.is_empty() and age < bridge_steps:
			var blend := smoothstep(0.0, float(bridge_steps), float(age))
			var last_tip: Vector3 = Vector3(bridge_weapon.sample.tip) + root - Vector3(bridge_weapon.root)
			live_weapon.tip = last_tip.lerp(live_weapon.tip, blend)
			live_weapon.axis = Vector3(bridge_weapon.sample.axis).slerp(live_weapon.axis, blend).normalized()
	elif body_visible and s.get("carry_form","") != "disc" and delivery.state not in ["Away","Return"]:
		var carry := Trajectory.sample({"module":"PierceLine","reach":1.13,"start_reach":1.13,
			"axis_side_m":0.57,"guide_side_m":-0.11,"height":0.88,"enabled":false,"harmful":false,"fade_outside_strike":false},
			root + Vector3.UP * height, heading, 0.0)
		var restore_steps := int(s.get("carry_blend_ticks", 10))
		if not bridge_weapon.is_empty() and age < restore_steps:
			var wgt := smoothstep(0.0, float(restore_steps), float(age))
			carry.tip = (Vector3(bridge_weapon.sample.tip) + root - Vector3(bridge_weapon.root)).lerp(carry.tip, wgt)
			carry.axis = Vector3(bridge_weapon.sample.axis).slerp(carry.axis, wgt).normalized()
		live_weapon = carry
	if s.get("keep_weapon_between_contacts", false) and not base_contact.is_empty():
		live_weapon = base_contact.sample.duplicate()
		live_weapon.tip += root - Vector3(base_contact.root)
		live_weapon.enabled = false
		for next_contact in s.get("contacts", []):
			if int(next_contact.open) > age:
				var first := _sample(next_contact.weapon, root, heading, 0.0)
				var blend := smoothstep(float(base_contact.age), float(next_contact.open), float(age))
				live_weapon.tip = Vector3(live_weapon.tip).lerp(first.tip, blend)
				live_weapon.axis = Vector3(live_weapon.axis).slerp(first.axis, blend).normalized()
				break
	for w in s.get("contacts", []):
		var key := "%s/%s" % [s.id, w.id]
		if age == int(w.open):
			emit("ContactOpen", {"strike":key})
		if age == int(w.peak):
			emit("ContactPeak", {"strike":key})
		if age >= int(w.open) and age <= int(w.close):
			var alpha := clampf(float(age - int(w.open)) / maxf(float(int(w.close) - int(w.open)), 1.0), 0.0, 1.0)
			var spec: Dictionary = w.weapon.duplicate(true)
			var sample := _sample(spec, root, heading, alpha)
			live_weapon = sample
			base_contact = {"sample":sample, "root":root, "age":age}
			if (not blocked and blocked_branch.is_empty()) or (sample.module == "OrbitSweep" and float(move_result.get("angle_delta", 0.0)) > 0.00001):
				_strike(key, str(w.get("group", key)), sample, w)
		if age == int(w.close):
			emit("ContactClose", {"strike":key})
	var duration := int(s.get("charge_min_ticks", s.ticks)) if s.get("charge_input", false) and not charging else int(s.ticks)
	if next_stage.is_empty() and not charging and age >= duration:
		emit("StageEnd")
		if s.has("reaction"):
			emit("DeflectMiss")
			next_stage = str(s.reaction.on_fail)
		else:
			next_stage = str(s.get("on_miss" if first_hit.is_empty() and s.has("on_miss") else "on_end", _following()))

func _following() -> String:
	return str(recipe.stages[index + 1].id) if index + 1 < recipe.stages.size() else "$end"

func _transition(id: String) -> void:
	last_pose = pose.duplicate(true)
	last_pose.erase("feet_frames")
	last_pose.erase("previous")
	if id == "$end":
		stop()
		return
	for i in recipe.stages.size():
		if recipe.stages[i].id == id:
			index = i
			age = 0
			blocked_branch = ""
			previous_samples.clear()
			base_contact.clear()
			return
	stop()

func stop() -> void:
	if active:
		emit("SkillEnd", {"reason":last_stop})
	active = false
	body_visible = true
	space.clear()
	next_stage = ""
	hold.clear()
	plan.clear()
	live_weapon.clear()

func delivery_step(solved: Vector3, may_catch: bool, aim: Vector3) -> void:
	if disc.is_empty() and delivery.state == "Guided" and (not active or recipe.is_empty()):
		return
	var here := solved + Vector3.UP * float(delivery_data.get("spec", {}).get("y", 0.65))
	var receiver := flat(aim).normalized()
	if receiver.is_zero_approx():
		receiver = heading
	here += receiver * 0.24 + receiver.cross(Vector3.UP) * 0.13
	if delivery.state == "Guided":
		if active and recipe.stages[index].get("carry_form","") == "disc":
			disc = {"state":"Guided", "position":here, "radius":0.185, "tick":tick}
		else:
			disc = {}
		return
	if delivery.state == "Caught":
		var tail := tick - int(disc.get("caught_tick",tick))
		if (active and recipe.stages[index].get("carry_form", "") == "disc") or (not disc.is_empty() and tail < 6):
			var mix := smoothstep(0.0, 4.0, float(tick - int(disc.get("caught_tick", tick))))
			disc.position = catch_at.lerp(here, mix)
			disc.tick = tick
		else:
			disc.clear()
		return
	if delivery.state == "Expired" and disc.get("state", "") == "Expired":
		return
	var update := delivery.step(tick, world, here, may_catch)
	update.tick = tick
	disc = update
	var segment: Dictionary = update.get("segment", {})
	if not segment.is_empty():
		segment["module"] = "Boomerang"
		var key := "delivery/%s" % str(update.key)
		var w: Dictionary = delivery_data.get("weapon", {}).duplicate()
		if update.key == "return":
			w.damage = w.get("return_damage",w.get("damage",0.0))
		# This segment already is the conservative sweep over this physical
		# step. Do not bridge it to a previous segment at the turn.
		previous_samples.erase(key)
		_strike(key, key, segment, w, "disc")
	for e in update.get("events", []):
		emit(str(e.event), e)
		if e.event == "DeliveryCaught":
			catch_at = update.position
			disc.caught_tick = tick
			if active and delivery_data.has("on_catch"):
				next_stage = str(delivery_data.on_catch)
		elif e.event == "DeliveryExpired" and active and delivery_data.has("on_expire"):
			next_stage = str(delivery_data.on_expire)

func _face(direction: Vector3, limit: float) -> void:
	var target := flat(direction).normalized()
	if not target.is_zero_approx():
		heading = heading.rotated(Vector3.UP, clampf(heading.signed_angle_to(target, Vector3.UP), -limit, limit))

func _step_afterimages(s: Dictionary) -> void:
	var config: Dictionary = s.afterimages
	var update := mirrors.step(age, targets, world, screen_fits)
	anchor = {"pos":update.anchor, "initial":update.initial_anchor, "frozen":update.frozen, "reason":update.freeze_reason}
	_face(Vector3(anchor.pos) - root, 0.15)
	shadow = update.source
	for e in update.emits:
		emit(str(e.event), e)
		if e.event == "AfterimageEnd" and int(e.slot) == int(config.get("reveal_after", 3)):
			if Space.landing_safe(world, root, targets):
				_reveal()
			else:
				var destination := _safe_reveal_point()
				if destination != Vector3.INF:
					space.start({"kind":"Relocate", "ticks":7, "destination":destination}, root, heading)
					emit("BodyRecoverPosition", {"from":root, "to":destination})
				else:
					emit("BodyRevealBlocked", {"position":root})
	if age > int(config.get("reveal_after", 3)) * int(config.get("span_ticks", 8)) and not body_visible:
		if Space.landing_safe(world, root, targets):
			_reveal()
		elif bool(update.complete):
			last_stop = "reveal_occupied"
			next_stage = str(s.get("interrupt", "$end"))
	if not shadow.get("show", false):
		return
	var w: Dictionary = config.strike
	var spec: Dictionary = w.weapon.duplicate(true)
	spec.enabled = shadow.strike_active
	var shot := Trajectory.sample(spec, shadow.pos, shadow.facing, float(shadow.phase))
	shadow_weapon = _wall_clip(shot)
	shadow_weapon["source"] = shadow.key
	traces.append(shadow_weapon)
	var local := (age - 1) % int(config.get("span_ticks", 8)) + 1
	for marker in [["ContactOpen",int(config.get("contact_open",3))],["ContactPeak",int(config.get("contact_peak",5))],
			["ContactClose",int(config.get("contact_close",6))]]:
		if local == int(marker[1]):
			emit(str(marker[0]), {"strike":shadow.key, "source":shadow.key})
	if shadow.strike_active:
		_strike(str(shadow.key), str(shadow.key), shadow_weapon, w, str(shadow.key), false)

func _safe_reveal_point() -> Vector3:
	var side := heading.cross(Vector3.UP)
	for d in [0.18, 0.32, 0.49, 0.66, 0.85]:
		for axis in [-heading, side, -side, heading]:
			var candidate := root + Vector3(axis) * float(d)
			if Space.landing_safe(world, candidate, targets) and _line_clear(root, candidate):
				return candidate
	return Vector3.INF

func _reveal() -> void:
	body_visible = true
	emit("BodyReappear", {"position":root, "facing":heading, "anchor":anchor.pos,
		"target":first_hit.get("id", ""), "selectable":true, "invulnerable":false, "armored":false})

func _sample(spec: Dictionary, at: Vector3, f: Vector3, u: float) -> Dictionary:
	if str(spec.get("module", "")) == "VaultArc" and plan.get("vault_ready", false):
		spec = spec.duplicate()
		spec.plant_point = plan.vault_anchor
		var plant_steps := int(recipe.stages[index].get("space", {}).get("plant", 5))
		spec.plant_weight = 1.0 - smoothstep(float(plant_steps), float(plant_steps + 5), float(age))
	if str(spec.get("module", "")) == "OrbitSweep":
		spec = spec.duplicate()
		spec.center = plan.get("center", root)
		spec.orbit_radius = plan.get("radius", 1.0)
		var radial := flat(root - Vector3(spec.center)).normalized()
		spec.angle_from = atan2(radial.dot(f.cross(Vector3.UP)), radial.dot(f))
		spec.angle_to = spec.angle_from
	var sample := Trajectory.sample(spec, at + Vector3.UP * height, f, u)
	return _wall_clip(sample)

func _wall_clip(sample: Dictionary) -> Dictionary:
	var a: Vector3 = sample.from
	var b: Vector3 = sample.to
	# Height never permits routing through a whitebox environment wall.
	var p := Vector3(a.x, 0.65, a.z)
	var q := Vector3(b.x, 0.65, b.z)
	if p.distance_squared_to(q) > 0.000001:
		var ray := PhysicsRayQueryParameters3D.create(p, q, 1)
		ray.hit_from_inside = true
		var block := world.get_world_3d().direct_space_state.intersect_ray(ray)
		if not block.is_empty():
			var fraction := clampf(p.distance_to(block.position) / p.distance_to(q) - 0.008, 0.0, 1.0)
			sample = Trajectory.clipped(sample, a.lerp(b, fraction))
			sample["blocked"] = true
	return sample

func _strike(key: String, group: String, sample: Dictionary, w: Dictionary, source := "body", draw := true) -> void:
	if draw:
		traces.append(sample)
	var prev: Dictionary = previous_samples.get(key, sample)
	previous_samples[key] = sample
	if not sample.get("harmful", false) or not sample.get("enabled", false):
		return
	var candidates: Array[Dictionary] = []
	for id in targets:
		var target: Variant = targets[id]
		var p: Vector3 = target.get("pos", Vector3.ZERO) if target is Dictionary else target
		var radius := float(target.get("radius", 0.23)) if target is Dictionary else 0.23
		if target is Dictionary and not target.get("alive", true):
			continue
		if target is Dictionary and w.has("height_mode"):
			var target_height := float(target.get("height", 0.0))
			if w.height_mode == "ground" and target_height >= 0.30:
				continue
			if w.height_mode == "air" and target_height < 0.30:
				continue
			if w.height_mode == "volume" and (target_height > float(sample.height_max) or target_height + float(target.get("hurt_height", 1.1)) < float(sample.height_min)):
				continue
		if hits.has(key + "/" + str(id)) or not _line_clear(sample.from, p):
			continue
		var hit_u := Trajectory.hit_fraction(prev, sample, p, radius)
		if hit_u >= 0.0:
			candidates.append({"id":str(id), "pos":p, "u":hit_u, "distance":flat(p - Vector3(sample.from)).length_squared()})
	candidates.sort_custom(_before)
	for c in candidates:
		hits[key + "/" + c.id] = true
		if first_hit.is_empty():
			first_hit = c.duplicate()
			emit("FirstHit", c)
		var result := _apply_target_hit(c.id, sample, w)
		result.merge({"target":c.id, "strike":key, "group":group, "source":source}, true)
		emit("Hit", result)
		var duration := clampi(int(w.get("hold", 2)), 0, 5)
		if duration > 0 and not feedback_seen.has(group):
			feedback_seen[group] = true
			if hold.is_empty():
				hold = {"group":group, "until":tick + duration, "tick":tick, "root":root,
					"weapon":sample.duplicate(true), "pose":pose.duplicate(true), "source":source}
				impact = hold.duplicate()
				impact.strength = float(w.get("impact", 0.52))
				emit("HoldStart", {"group":group, "until":hold.until})
			else:
				emit("HoldDropped", {"group":group})

func _apply_target_hit(id: String, sample: Dictionary, w: Dictionary) -> Dictionary:
	var target: Variant = targets.get(id)
	var damage := float(w.get("damage", 0.0))
	var knockback := float(w.get("knockback_m", 0.0))
	var stagger := int(w.get("stagger_ticks", 0))
	if not target is Dictionary:
		return {"damage":damage, "stagger":stagger, "knockback_m":knockback}
	if target.has("health"):
		target.health = maxf(0.0, float(target.health) - damage)
		if target.health <= 0.0:
			target.alive = false
	target.stagger_until = maxi(int(target.get("stagger_until", tick)), tick + stagger)
	var direction := flat(Vector3(target.pos) - Vector3(sample.from)).normalized()
	var old: Vector3 = target.pos
	if knockback > 0.0 and not direction.is_zero_approx():
		# Enemies use bounded impulses over several simulation steps.
		target.knock_v = direction * knockback * 9.0
	return {"damage":damage, "stagger_until":target.stagger_until, "knockback_m":knockback, "target_pos":old}

func advance_targets(dt: float) -> void:
	for id in targets:
		var target: Variant = targets[id]
		if not target is Dictionary or not target.has("knock_v") or not target.get("alive", true):
			continue
		var v: Vector3 = target.knock_v
		var p: Vector3 = target.pos
		var q := p + v * dt
		if Space.landing_safe(world, q, {}, float(target.get("radius", 0.23))) and _line_clear(p, q):
			target.pos = q
			target.knock_v = v * 0.85
		else:
			target.knock_v = Vector3.ZERO

func _incoming(incoming: Array) -> void:
	var contact_order: Array = incoming.duplicate(true)
	for e in contact_order:
		e.u = e.get("u", 0.0)
		e.distance = e.get("distance", 0.0)
	contact_order.sort_custom(_before)
	var s: Dictionary = recipe.stages[index]
	var rule: Dictionary = s.get("reaction", {})
	var parried := false
	for e in contact_order:
		var id := str(e.get("id", ""))
		if seen_incoming.has(id):
			continue
		seen_incoming[id] = true
		var rejection: String = Space.hit_rejection(e, plan)
		if not rejection.is_empty():
			emit("IncomingRejected", {"id":id, "reason":rejection})
			continue
		if not rule.is_empty():
			var refused := Reaction.rejection(e, rule, root, heading, age, height, reaction_used)
			if refused.is_empty():
				reaction_used = true
				parried = true
				emit("Deflect", {"id":id, "toi":e.u})
				continue
			emit("DeflectPass", {"id":id, "reason":refused})
		health -= float(e.get("damage", 1.0))
		emit("IncomingHit", {"id":id, "health":health})
		if e.get("stagger", false) and s.has("interrupt") and next_stage.is_empty() and interrupt_branch.is_empty():
			last_stop = "stagger"
			emit("Interrupt", {"id":id})
			if bool(plan.get("phase_enemies", false)) and not Space.landing_safe(world, root, targets):
				interrupt_branch = str(s.interrupt)
				space.interrupt()
			else:
				next_stage = str(s.interrupt)
			hold.clear()
			body_visible = true
			shadow.clear()
			shadow_weapon.clear()
	if parried and next_stage.is_empty() and interrupt_branch.is_empty():
		next_stage = str(rule.on_success)

func _incoming_idle() -> void:
	for e in _pending_incoming:
		var id := str(e.get("id", ""))
		if seen_incoming.has(id):
			continue
		seen_incoming[id] = true
		health -= float(e.get("damage",1.0))
		emit("IncomingHit", {"id":id, "health":health})

func _line_clear(a: Vector3, b: Vector3) -> bool:
	var p := Vector3(a.x, 0.65, a.z)
	var q := Vector3(b.x, 0.65, b.z)
	if p.distance_squared_to(q) < 0.000001:
		return true
	var ray := PhysicsRayQueryParameters3D.create(p, q, 1)
	ray.hit_from_inside = true
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

static func _before(a: Dictionary, b: Dictionary) -> bool:
	if not is_equal_approx(a.u, b.u):
		return a.u < b.u
	if not is_equal_approx(a.distance, b.distance):
		return a.distance < b.distance
	return a.id < b.id
