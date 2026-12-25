extends "performer.gd"
## 木叶：以风御器。拳和掌先到，武器随风而至；出手时手永远朝着武器发力。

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
	var middle := weapon.hub.lerp(weapon.tip, 0.35)
	var drive := clampf(float(run.clock) / maxi(strike.open_tick, 1), 0.0, 1.0)
	match run.def.gesture:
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
		_:
			reach_to(1, weapon.hub + Vector3.DOWN * 0.03, Vector3.DOWN + chest.basis.x)
			reach_to(0, weapon.hub.lerp(weapon.tip, 0.3) + Vector3.DOWN * 0.08, Vector3.DOWN - chest.basis.x * 0.5)


func _punch(i: int, target: Vector3, drive: float) -> void:
	var tucked := pose.chest * Vector3(_side(i) * 0.22, -0.12, 0.06)
	var out := pose.shoulder[i] + (target - pose.shoulder[i]).normalized() * arm_length() * 0.97
	reach_to(i, tucked.lerp(out, pow(drive, 3.0)), Vector3.DOWN * 0.7 + pose.chest.basis.x * _side(i) + pose.chest.basis.z * 0.6)
