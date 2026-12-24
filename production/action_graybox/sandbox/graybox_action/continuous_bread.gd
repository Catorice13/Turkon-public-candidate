extends RefCounted
## Presentation only. Recipe semantics select one right-hand route for the
## entire action. No collision query, route search or root/foot write.
const CUTS = preload("trajectory.gd")
const ARM_OFFSET := 0.035
const TAIL_OFFSET := 0.041
const TAIL_INSET := 0.034

static func supports(p: Dictionary) -> bool:
	return str(p.get("module", "")) in ["LineThrust", "Arc", "WideArc"]

static func _bump(a: float, b: float, c: float, d: float, t: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))

static func yield_weight(p: Dictionary, t: float) -> float:
	if t < 0.0 or not supports(p):
		return 0.0
	var open: float = p.markers.ContactOpen
	var close: float = p.markers.ContactClose
	var end: float = p.markers.RecoverControl
	return _bump(0.0, open * 0.78, close, end, t)

static func sample(s: Dictionary, f: Vector3, rendered_tip: Vector3, span: float, wrist: Vector3, stage: int) -> Dictionary:
	var p: Dictionary = s.recipe
	var poke: bool = p.module == "LineThrust"
	var charge: bool = p.id == "charge_slash"
	var root: Vector3 = s.pos
	var right := f.cross(Vector3.UP)
	var t: float = s.t
	var marks: Dictionary = p.markers
	var op: float = marks.ContactOpen
	var close: float = marks.ContactClose
	var release: float = marks.Release
	var settle := close + maxf(0.132, (float(marks.RecoverControl) - close) * 0.92)
	var recover := smoothstep(close, settle, t)
	var load := smoothstep(0.0, maxf(0.03, release * 0.72), t)
	var weight := yield_weight(p, t)
	var contact: bool = s.effective and t >= 0.0
	var normal := (Vector3.UP + right * 0.205).normalized() if charge else Vector3.UP
	var correction := ARM_OFFSET * weight if stage >= 2 else 0.0
	var guide := root + right * 0.52 + f * 0.08 + Vector3.UP * (0.82 if charge else 1.00)
	# A single persistent guide ID. The hands gesture toward it; they are
	# not an alternate parent for the rail. Only blend a bounded residue.
	var guide_ray := (wrist - guide).dot(right)
	var guide_shift := (0.55 + 0.45 * smoothstep(-0.15, 0.15, guide_ray)) * correction
	guide += right * guide_shift
	var carry := f * 1.02 + right * 0.66
	var path: Vector3 = root + carry
	if t >= 0.0 and poke:
		var out := 1.0 - smoothstep(release - 0.032, op, t)
		var back := smoothstep(close, settle, t)
		var r: Vector3 = (rendered_tip - root) * Vector3(1.0, 0.0, 1.0)
		var retracted := f * (1.02 - 0.20 * load) + right * (0.64 + 0.08 * load)
		path = root + r.lerp(retracted, maxf(out, back))
		if p.has("strike_windows"):
			var a: Array = p.strike_windows[0]
			var b: Array = p.strike_windows[1]
			if t >= float(a[2]) and t < float(b[0]) and not contact:
				var withdrawal := smoothstep(float(a[2]), float(b[0]), t)
				var travel_m := lerpf(float(p.reach) + float(p.get("tip_tolerance_m", 0.0)), float(p.reach) * 0.37, withdrawal)
				path = root + f * travel_m + right * (0.39 * sin(PI * withdrawal))
		if recover > 0.0:
			path = path.lerp(root + carry, recover)
	elif t >= 0.0:
		var nominal: Vector3 = CUTS.point(Vector3.ZERO, f, p, CUTS.phase_at(t, p))
		var arc_yaw := f.signed_angle_to(nominal.normalized(), Vector3.UP)
		var carry_yaw := f.signed_angle_to(carry.normalized(), Vector3.UP)
		var direction := f.rotated(Vector3.UP, lerpf(carry_yaw, arc_yaw, load))
		var reach := lerpf(carry.length(), float(p.reach), load)
		if charge and t < op:
			# Low right perch at full charge. Sweep into the first
			# contact sample on the same sloped plane after Release.
			var drive := smoothstep(release, op, t)
			var cock := f.signed_angle_to((right + f * 0.20).normalized(), Vector3.UP)
			direction = f.rotated(Vector3.UP, lerpf(lerpf(carry_yaw, cock, load), arc_yaw, drive))
			reach = lerpf(lerpf(carry.length(), 1.57, load), float(p.reach), drive)
		var flat := direction * reach
		if contact:
			# EXACT active XZ sample, including the old wall crop.
			flat = (rendered_tip - root) * Vector3(1.0, 0.0, 1.0)
		if recover > 0.0:
			# Follow the authored arc back to carry; never take the
			# chord through the chest from left to right.
			var return_yaw := lerpf(arc_yaw, carry_yaw, recover)
			flat = f.rotated(Vector3.UP, return_yaw) * lerpf(float(p.reach), carry.length(), recover)
		path = root + flat
	var flat_delta := path - root
	path.y = root.y + (1.01 - 0.205 * flat_delta.dot(right) if charge else (1.035 if poke else 0.96))
	var joints: Array[Vector3] = [path]
	var tail := 0.0
	var inset := 0.0
	if stage >= 3 and t >= 0.0:
		tail = TAIL_OFFSET * weight
		inset = TAIL_INSET * weight
	if poke:
		# Keep a real straight leading section even at the short reach
		# beat. The remaining two sections follow a single right rail.
		var forward := flat_delta.dot(f)
		var front := minf(span * 0.33, lerpf(0.20, 0.65, smoothstep(0.70, 1.95, forward)))
		var rear := maxf(0.0, span - front)
		var missing_side := maxf(0.0, 0.67 - flat_delta.dot(right))
		var first := path - f * front
		joints.append(first)
		joints.append(first - f * (rear * 0.37) + right * (missing_side * 0.53 + guide_shift * 0.53 + tail * 0.37))
		joints.append(first - f * (rear * 0.73 - inset) + right * (missing_side + guide_shift + tail))
	else:
		# Bend the shaft behind the tip in the plane of the sweep. The
		# handedness is set by the recipe, never by a nearest-point test.
		var radial := flat_delta.slide(Vector3.UP)
		if radial.length_squared() < 0.001:
			radial = f
		var tangent := radial.normalized().cross(Vector3.UP)
		var sweep_mix := _bump(0.0, op, lerpf(close, settle, 0.54), settle, t)
		var axis := (f + right * 0.12).normalized().lerp(radial.normalized(), sweep_mix).normalized()
		for i in range(1, 4):
			var u := float(i) / 3.0
			var offset := -axis * (span * u * 0.86 - inset * u * u * u)
			offset += (right * (0.36 * (1.0 - sweep_mix) + guide_shift + tail) + tangent * (0.91 * sweep_mix)) * u * u
			var joint := path + offset
			joint.y = path.y - (0.205 * offset.dot(right) if charge else 0.0)
			joints.append(joint)
	return {"joints":joints, "plane":normal, "plane_offset_m":1.01 if charge else (1.035 if poke else 0.96),
		"anchor_id":"right_low_pair" if charge else "right_guide", "anchor":guide, "anchor_shift_m":guide_shift,
		"tail_shift_m":tail, "tail_inset_m":inset, "side":1, "yield":weight}

static func frame(s: Dictionary, heading: Vector3) -> Dictionary:
	var last: Dictionary = s.get("bread_exit_sample", {})
	if last.is_empty() or float(s.t) >= 0.0 or s.phase == "Dodge":
		return {"snapshot":s,"facing":heading}
	var dt := float(int(s.tick) - int(last.tick)) / 60.0
	if int(s.attack_id) != int(last.attack_id) or dt > 0.24 or not supports(last.recipe):
		return {"snapshot":s,"facing":heading}
	var closed: float = last.recipe.markers.ContactClose
	# This only completes a non-damaging arc after a move cancel.
	# Never replay Contact, re-attach a hand or extend logic windows.
	if float(last.t) < closed - 0.018:
		return {"snapshot":s,"facing":heading}
	var view := s.duplicate()
	view.recipe = last.recipe
	view.t = maxf(closed, float(last.t)) + dt
	view.effective = false
	var direction: Vector3 = last.facing
	return {"snapshot":view,"facing":direction.slerp(heading, smoothstep(0.035, 0.20, dt))}
