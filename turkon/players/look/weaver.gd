extends "performer.gd"
## 织丝者：以丝牵器。手与武器反向运动，向后一拽，武器才飞出去。

func _init() -> void:
	twist_share = -0.32


## 腾跃、拔刀、上挑的正式动作还没做，先用普通版。
func can() -> Array:
	return ["swing", "thrust", "slam", "spin", "fire", "lob"]


func _arms() -> void:
	if fighter.state == Fighter.State.DOWN:
		for i in 2:
			reach_to(i, pose.shoulder[i] + forward * 0.20 + Vector3.DOWN * 0.32, -forward)
		return
	var chest := pose.chest
	var tip := grounded(weapon.tip)
	var away := tip - chest.origin
	var across := clampf(away.dot(chest.basis.x), -1.0, 1.0)
	var over := clampf((tip.y - 0.9) * 0.5, -0.3, 0.5)
	if fighter.state == Fighter.State.CHARGE:
		# 双手缓缓拉开，丝线绷紧。
		var ratio := fighter.charge_ratio()
		for i in 2:
			reach_to(i, chest * Vector3(_side(i) * (0.10 + 0.24 * ratio), 0.02 + 0.05 * _side(i), -0.27 + 0.05 * ratio), Vector3.DOWN)
		return
	if fighter.state != Fighter.State.ATTACK:
		# 平时一手虚提着线，一手自然垂下。
		hang(0, 0.0)
		reach_to(1, chest * Vector3(0.20, -0.05 + 0.02 * sin(clock * 2.1), -0.20), Vector3.DOWN + chest.basis.x * 0.4)
		return
	var run := fighter.run
	var index := weapon.current_strike()
	var drive := weapon.drive(index)
	match gesture():
		"swing":
			for i in 2:
				reach_to(i, chest * Vector3(_side(i) * 0.11 - across * 0.24, 0.05 + over * 0.3 + 0.05 * _side(i), -0.27), Vector3.DOWN + chest.basis.x * _side(i) * 0.5)
		"thrust":
			for i in 2:
				var pulling := (i == index % 2)
				var back := lerpf(-0.36, 0.10 if pulling else -0.16, pow(drive, 2.0))
				reach_to(i, chest * Vector3(_side(i) * 0.17, -0.04, back), Vector3.DOWN + chest.basis.x * _side(i))
		"slam":
			for i in 2:
				reach_to(i, chest * Vector3(_side(i) * 0.12, lerpf(0.34, -0.24, clampf((run.clock - 3.0) / 8.0, 0.0, 1.0) if run.def.segments.is_empty() else drive), -0.24), chest.basis.x * _side(i) + Vector3.DOWN)
		"spin":
			# 一手高举转线，一手向反方向展开保持平衡。
			var orbit := (weapon.tip - chest.origin) * Vector3(1, 0, 1)
			orbit = orbit.normalized()
			reach_to(1, pose.shoulder[1] + Vector3.UP * 0.40 + orbit * 0.12 + chest.basis.x * 0.06, chest.basis.x)
			reach_to(0, pose.shoulder[0] - orbit * 0.22 - chest.basis.x * 0.26 + Vector3.DOWN * 0.08, Vector3.DOWN)
		"fire", "lob":
			reach_to(0, pose.shoulder[0] + (weapon.tip - pose.shoulder[0]).normalized() * 0.40, Vector3.DOWN)
			reach_to(1, chest * Vector3(0.20, 0.03, lerpf(-0.24, 0.06, 1.0 - weapon.effort() * 0.6)), Vector3.DOWN + chest.basis.x)
		_:
			plain(gesture())
