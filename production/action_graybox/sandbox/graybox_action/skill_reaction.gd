extends RefCounted
## A grounded, one-use deflection gate. It arbitrates confirmed incoming
## contacts and has no ability to erase the other entries in the same step.

static func contact(id: String, source: Vector3, point: Vector3, defender: Vector3, options := {}) -> Dictionary:
	var start := Vector2(source.x, source.z)
	var end := Vector2(point.x, point.z)
	var center := Vector2(defender.x, defender.z)
	var a := start - center
	var d := end - start
	var radius := float(options.get("radius", 0.34))
	var discr := a.dot(d) * a.dot(d) - d.length_squared() * (a.length_squared() - radius * radius)
	if discr < 0.0 or d.length_squared() <= 0.000001:
		return {}
	var toi := 0.0 if a.length() <= radius else (-a.dot(d) - sqrt(discr)) / d.length_squared()
	if toi < 0.0 or toi > 1.0:
		return {}
	var packet := {"id":id,"u":toi,"source":source,"distance":start.distance_squared_to(center),
		"from":source,"to":point,"deflectable":true,"confirmed":true,"height_mode":"any","damage":1.0}
	packet.merge(options, true)
	return packet

static func rejection(incoming: Dictionary, rule: Dictionary, at: Vector3, direction: Vector3, age: int, height: float, used: bool) -> String:
	if used:
		return "consumed"
	if age < int(rule.open) or age > int(rule.close):
		return "outside_window"
	if height > 0.04:
		return "airborne_defender"
	if not incoming.get("confirmed", false):
		return "no_contact"
	if not incoming.get("deflectable", false) or incoming.get("unavoidable",false):
		return "not_deflectable"
	var source: Vector3 = incoming.get("source", at)
	if incoming.get("aerial", false) or source.y - at.y > float(rule.get("max_source_y", 1.25)):
		return "airborne_source"
	var d := (source - at).slide(Vector3.UP).normalized()
	var f := direction.slide(Vector3.UP).normalized()
	if d.is_zero_approx() or f.dot(d) < cos(deg_to_rad(float(rule.half_angle_deg))):
		return "outside_front_cone"
	return ""
