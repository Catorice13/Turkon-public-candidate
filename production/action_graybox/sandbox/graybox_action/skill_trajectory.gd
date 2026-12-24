extends RefCounted
## Shared skill trajectory sample. Positions are world metres; positive angles
## turn toward heading.cross(UP). No presentation-only offset enters a Strike.

const MODULES := ["Arc", "WideArc", "LineThrust", "PierceLine", "OrbitSweep", "Flourish",
	"Slam", "AirArcDown", "VaultArc", "360Slam"]
const SOLID_SPAN := 1.848
const EPS := 0.00001


static func sample(spec: Dictionary, origin: Vector3, heading: Vector3, u: float) -> Dictionary:
	var kind := str(spec.get("module", spec.get("id", "Arc")))
	var f := heading.slide(Vector3.UP).normalized()
	if f.is_zero_approx():
		f = Vector3.FORWARD
	f = f.rotated(Vector3.UP, -deg_to_rad(float(spec.get("yaw_deg", 0.0))))
	var r := f.cross(Vector3.UP)
	var side := -1.0 if float(spec.get("side", 1.0)) < 0.0 else 1.0
	var t := clampf(u, 0.0, 1.0)
	var reach := maxf(0.01, float(spec.get("reach", 1.7)))
	var near := clampf(float(spec.get("inner", 0.16)), 0.0, reach)
	var radius := maxf(EPS, float(spec.get("radius", 0.18)))
	var span := clampf(float(spec.get("span", SOLID_SPAN)), 0.08, 3.0)
	var height := float(spec.get("height", 1.0))
	var pivot := origin + Vector3.UP * height
	var center: Vector3 = spec.get("center", origin)
	var collision_a: Vector3
	var nose: Vector3
	var axis: Vector3
	var plane := Vector3.UP
	var angle := 0.0
	var extension_m := 0.0
	var orbit_body := Vector3.ZERO
	match kind:
		"LineThrust", "PierceLine":
			var start_reach := clampf(float(spec.get("start_reach", reach * 0.37)), near, reach)
			var distance := lerpf(start_reach, reach, smoothstep(0.0, 1.0, t))
			var lanes := r * float(spec.get("axis_side_m", 0.0)) * side
			nose = pivot + lanes + f * distance
			collision_a = pivot + lanes + f * near
			# The tip is the shared contact point. Keep a straight weapon
			# driving from the selected flank instead of bending toward aim.
			var rear := pivot + lanes + r * float(spec.get("guide_side_m", 0.62)) * side
			axis = rear.direction_to(nose)
			if bool(spec.get("fade_outside_strike", true)):
				var lateral := absf(axis.dot(r))
				extension_m = maxf(0.0, span - minf(distance - near + radius,
					radius / maxf(lateral, 0.10) + 0.18))
		"OrbitSweep":
			# Caller supplies angles measured from the actual safe orbital
			# root travel and never feeds blocked / scheduled angle debt.
			var begin := float(spec.get("angle_from", deg_to_rad(float(spec.get("start_deg", 0.0)))))
			var finish := float(spec.get("angle_to", begin + deg_to_rad(float(spec.get("sweep_deg", 360.0)))))
			angle = lerpf(begin, finish, t)
			var radial := f * cos(angle) + r * sin(angle)
			var orbit_radius := maxf(0.05, float(spec.get("orbit_radius", 0.75)))
			var inboard := maxf(0.0, float(spec.get("inner_offset", 0.18)))
			pivot = center + Vector3.UP * height
			collision_a = pivot + radial * maxf(0.0, orbit_radius - inboard)
			nose = pivot + radial * (orbit_radius + reach)
			orbit_body = pivot + radial * orbit_radius
			# Fixed outboard lead follows the orbit plane instead of running
			# the full baguette radially back through the chest. The contact
			# tip and the swept radial capsule stay exactly where they were.
			var guide_yaw := deg_to_rad(clampf(float(spec.get("orbit_guide_yaw_deg", 42.0)), 36.0, 48.0))
			var tangent := Vector3.UP.cross(radial) * side
			axis = radial * cos(guide_yaw) + tangent * sin(guide_yaw)
			# Beyond the radial capsule, the rigid rear is an after-outline,
			# not an additional tangential slash.
			extension_m = maxf(0.0, span - radius / sin(guide_yaw))
		"Slam", "VaultArc":
			var drop := kind == "Slam"
			var a := deg_to_rad(float(spec.get("start_deg", 125.0 if drop else -110.0)))
			var b := deg_to_rad(float(spec.get("sweep_deg", -142.0 if drop else 205.0)))
			angle = a + b * t
			var tilt: Vector3 = f * cos(angle) + Vector3.UP * sin(angle)
			plane = r * side
			pivot += r * float(spec.get("guide_side_m", 0.44 if drop else 0.0)) * side
			collision_a = pivot + tilt * near
			nose = pivot + tilt * reach
			axis = tilt
			if not drop and spec.has("plant_point"):
				# Plant uses the same world contact checked by SkillSpace. Entry
				# and release blend along the authored shoulder/plant plane;
				# the planted point never gets solved again by WeaponView.
				var weight := clampf(float(spec.get("plant_weight", 1.0)), 0.0, 1.0)
				var planted: Vector3 = spec.plant_point
				nose = nose.lerp(planted, weight)
				axis = pivot.direction_to(nose)
				collision_a = pivot + axis * minf(near, pivot.distance_to(nose))
				var plant_normal := f.cross(nose - pivot).normalized()
				if not plant_normal.is_zero_approx():
					plane = plant_normal if plant_normal.dot(plane) >= 0.0 else -plant_normal
		_:
			# AirArcDown is a half-circle in one sloped plane. Flourish
			# uses the arc sampler but is always unable to produce damage.
			var pitch_deg := float(spec.get("pitch_deg", -22.0 if kind == "AirArcDown" else 0.0))
			var pitch := deg_to_rad(clampf(pitch_deg, -80.0, 80.0))
			var tilted := f * cos(pitch) + Vector3.UP * sin(pitch)
			plane = r.cross(tilted).normalized()
			var sweep_seed := 88.0
			match kind:
				"WideArc": sweep_seed = 146.0
				"AirArcDown": sweep_seed = 180.0
				"Flourish", "360Slam": sweep_seed = 360.0
			var sweep_deg := float(spec.get("sweep_deg", -sweep_seed * side))
			var start_deg := float(spec.get("start_deg", -sweep_deg * 0.5))
			angle = deg_to_rad(start_deg + sweep_deg * t)
			var radial := tilted * cos(angle) + r * sin(angle)
			collision_a = pivot + radial * near
			nose = pivot + radial * reach
			axis = radial
	if axis.is_zero_approx():
		axis = f
	var fade := clampf(float(spec.get("fade_m", extension_m)), 0.0, span)
	if kind == "OrbitSweep":
		fade = maxf(fade, extension_m)
	var output := {"module":kind, "tip":nose, "axis":axis.normalized(), "plane":plane,
		"pivot":pivot, "center":center, "from":collision_a, "to":nose, "radius":radius,
		"height_min":minf(collision_a.y, nose.y) - radius, "height_max":maxf(collision_a.y, nose.y) + radius,
		"angle":angle, "section_u":t, "side":side, "shape":"capsule",
		"span":span, "fade_m":fade, "alpha":clampf(float(spec.get("alpha", 1.0)), 0.0, 1.0),
		"enabled":bool(spec.get("enabled", true)) and kind in MODULES, "harmful":kind != "Flourish" and bool(spec.get("harmful", true)),
		"anchor_id":str(spec.get("anchor_id", "right_guide" if side > 0.0 else "left_guide")),
		"contact_age":float(spec.get("contact_age", -1.0)), "impact":clampf(float(spec.get("impact", 0.45)), 0.0, 1.0),
		"visible":bool(spec.get("visible", true))}
	if kind == "OrbitSweep":
		output.orbit_body = orbit_body
		_apply_orbit_shell_visibility(output)
	return output


static func clipped(source: Dictionary, wall_point: Vector3) -> Dictionary:
	# Use the fraction along the submitted planar segment for height as
	# well, so the endpoint stays in its original 3D attack plane.
	var output := source.duplicate()
	var a: Vector3 = source.from
	var b: Vector3 = source.to
	var span := (b - a).slide(Vector3.UP)
	var d := (wall_point - a).slide(Vector3.UP)
	var u := clampf(d.dot(span) / maxf(EPS, span.length_squared()), 0.0, 1.0)
	var tip := a.lerp(b, u)
	output.from = a
	output.to = tip
	output.tip = tip
	output.occluded = true
	output.enabled = bool(source.enabled) and span.length_squared() * u * u > EPS
	var radius := float(source.radius)
	output.height_min = minf(a.y, tip.y) - radius
	output.height_max = maxf(a.y, tip.y) + radius
	output.fade_m = maxf(float(source.fade_m), float(source.span) - tip.distance_to(a) - radius * 0.5)
	if output.has("orbit_body"):
		_apply_orbit_shell_visibility(output)
	return output


static func _apply_orbit_shell_visibility(sample: Dictionary) -> void:
	var tip: Vector3 = sample.tip
	var orbit_body: Vector3 = sample.orbit_body
	var rear := tip - Vector3(sample.axis) * float(sample.span)
	var closest := Geometry2D.get_closest_point_to_segment(_xz(orbit_body), _xz(tip), _xz(rear))
	var clearance := _xz(orbit_body).distance_to(closest)
	sample.orbit_shell_clearance_m = clearance
	# On a wall-cropped frame even the authored axis can put the shaft near
	# the body. Fade that shell instead of jumping to an alternative route.
	sample.alpha = float(sample.alpha) * smoothstep(0.16, 0.40, clearance)


static func hit_fraction(previous: Dictionary, current: Dictionary, target: Vector3, target_radius: float) -> float:
	# Earliest planar fraction of an affine segment sweep. The moving
	# capsule's distance is Lipschitz with rate at most the larger endpoint
	# displacement. A positive gap can advance by at most gap/rate.
	# Sub-sample authored curves into consecutive samples when their arc
	# spans significant angle inside a physical step.
	if not bool(current.get("enabled", false)) or not bool(current.get("harmful", false)):
		return -1.0
	var a := _xz(current.from)
	var b := _xz(current.to)
	var prev_a := _xz(previous.get("from", current.from))
	var prev_b := _xz(previous.get("to", current.to))
	var q := _xz(target)
	var radius: float = current.radius + maxf(0.0, target_radius)
	var bound := maxf(a.distance_to(prev_a), b.distance_to(prev_b))
	var p := 0.0
	for i in range(96):
		var segment_a := prev_a.lerp(a, p)
		var segment_b := prev_b.lerp(b, p)
		var gap := q.distance_to(Geometry2D.get_closest_point_to_segment(q, segment_a, segment_b)) - radius
		if gap <= EPS:
			return p
		if bound <= EPS or p >= 1.0:
			break
		p = minf(1.0, p + gap / bound)
	return -1.0


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
