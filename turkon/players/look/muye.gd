extends "performer.gd"
## 木叶：以风御器。拳和掌先到，武器随风而至；出手时手永远朝着武器发力。

func can() -> Array:
	return ["swing", "thrust", "slam", "spin", "fire", "lob", "vault", "draw", "rise"]


func _arms() -> void:
	if fighter.state == Fighter.State.DOWN:
		for i in 2:
			reach_to(i, pose.shoulder[i] + forward * 0.24 + Vector3.DOWN * 0.30, -forward)
		return
	var chest := pose.chest
	var guard := func(i: int) -> void:
		reach_to(i, chest * Vector3(_side(i) * 0.15, -0.02, -0.24), Vector3.DOWN + chest.basis.x * _side(i) * 0.8)
	if fighter.state == Fighter.State.CHARGE:
		# 右拳收在腰侧聚风，左掌前伸定住方向。
		var ratio := fighter.charge_ratio()
		reach_to(1, chest * Vector3(0.24, -0.16 - 0.05 * ratio, 0.10 + 0.08 * ratio), chest.basis.z + Vector3.UP * 0.2)
		reach_to(0, pose.shoulder[0] + forward * 0.33 + Vector3.DOWN * 0.05, Vector3.DOWN)
		return
	if fighter.state != Fighter.State.ATTACK:
		hang(0, 0.0)
		# 惯用手微微托着，让风托住武器。
		hang(1, 0.06 if speed < 3.4 else 0.0)
		return
	var run := fighter.run
	var index := weapon.current_strike()
	var strike := run.def.strikes[index]
	var middle := grounded(weapon.hub).lerp(grounded(weapon.tip), 0.35)
	var drive := weapon.drive(index)
	match gesture():
		"swing":
			# 勾拳：从哪边扫就用哪边的手，发力前收在肋下。
			var lead := 1 if strike.side > 0 else 0
			_punch(lead, middle, drive)
			guard.call(1 - lead)
		"thrust":
			var lead := 1 if index % 2 == 0 else 0
			_punch(lead, weapon.tip, drive)
			guard.call(1 - lead)
		"slam":
			# 御风腾空，双拳合力下砸。
			for i in 2:
				_punch(i, middle + pose.chest.basis.x * _side(i) * 0.12, drive)
		"spin":
			for i in 2:
				var out := (weapon.tip - fighter.global_position) * Vector3(1, 0, 1) * -_side(i)
				reach_to(i, pose.shoulder[i] + out.normalized() * 0.38, Vector3.DOWN)
		"fire", "lob":
			reach_to(1, weapon.hub + Vector3.DOWN * 0.03, Vector3.DOWN + chest.basis.x)
			reach_to(0, weapon.hub.lerp(weapon.tip, 0.3) + Vector3.DOWN * 0.08, Vector3.DOWN - chest.basis.x * 0.5)
		"vault":
			_vault()
		"draw":
			_draw()
		"rise":
			_rise(drive)
		_:
			plain(gesture())


## 腾跃：双掌隔空往武器上一压，借风翻起来；空中先收成一团，快落地时双拳举过头顶。
func _vault() -> void:
	var chest := pose.chest
	if lofted == 0.0:
		var over := grounded(weapon.hub) + Vector3.UP * 0.13
		for i in 2:
			reach_to(i, over + chest.basis.x * _side(i) * 0.13 - forward * 0.04, chest.basis.x * _side(i) + Vector3.UP * 0.3)
		return
	var u := float(fighter.run.segment_clock()) / fighter.run.segment_ticks()
	for i in 2:
		var wing := Vector3(_side(i) * 0.42, 0.02, 0.06)
		var ball := Vector3(_side(i) * 0.17, -0.24, -0.26)
		var high := Vector3(_side(i) * 0.12, 0.46, 0.04)
		reach_to(i, chest * wing.lerp(ball, smoothstep(0.05, 0.40, u)).lerp(high, smoothstep(0.62, 1.0, u)), chest.basis.x * _side(i) + Vector3.DOWN * 0.3 * (1.0 - u))


## 拔刀：右手并指从左腰抹向武器出去的那一边，然后定住；左手一直按在腰侧。
func _draw() -> void:
	var chest := pose.chest
	var hip := chest * Vector3(-0.15, -0.20, -0.18)
	# 只在抹出去的那一段伸手；收势时回到腰侧等着。
	var out := smoothstep(0.0, 5.0, fighter.run.segment_clock()) if fighter.run.segment().weapon == "draw" else 0.0
	var bearing := weapon.bearing()
	var pointing := pose.shoulder[1] + forward.rotated(Vector3.UP, clampf(bearing, -1.3, 1.3)) * arm_length() * 0.96 + Vector3.UP * 0.05
	reach_to(1, hip.lerp(pointing, out), Vector3.DOWN + chest.basis.x * 0.6)
	reach_to(0, chest * Vector3(-0.21, -0.23, -0.04), chest.basis.z - chest.basis.x * 0.8)


## 上挑：右掌由低处托着风往上推，左手护在胸前。
func _rise(drive: float) -> void:
	var chest := pose.chest
	var low := chest * Vector3(0.24, -0.34, 0.02)
	var high := pose.shoulder[1] + (forward * 0.55 + Vector3.UP).normalized() * arm_length() * 0.97
	# 收势时随武器一起放下来。
	var up := pow(drive, 2.0) * smoothstep(0.05, 0.75, weapon.effort() if drive >= 1.0 else 1.0)
	reach_to(1, low.lerp(high, up), chest.basis.x + Vector3.DOWN * 0.3)
	reach_to(0, chest * Vector3(-0.15, -0.02, -0.24), Vector3.DOWN - chest.basis.x * 0.8)


func _punch(i: int, target: Vector3, drive: float) -> void:
	var tucked := pose.chest * Vector3(_side(i) * 0.22, -0.12, 0.06)
	var out := pose.shoulder[i] + (target - pose.shoulder[i]).normalized() * arm_length() * 0.97
	reach_to(i, tucked.lerp(out, pow(drive, 3.0)), Vector3.DOWN * 0.7 + pose.chest.basis.x * _side(i) + pose.chest.basis.z * 0.6)
