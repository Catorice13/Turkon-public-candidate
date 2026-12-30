extends SceneTree
## 透明护盾的无画面测试，一分钟内跑完。
##   睡着时和换阶段时都罩着；两把武器配每一种酱都打不穿，罩子里没有弹丸和光束；
##   打它不锁门、不掉血、不给好处；锁门后和二阶段开打时撤掉，撤掉以后打得动

const Kit = preload("../../whitebox_room/tests/kit.gd")
const Arena = preload("../arena.gd")
const Ward = preload("../ward.gd")
const Foe = preload("res://combat/foe.gd")
const Fighter = preload("res://combat/fighter.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const WeaponInstance = preload("res://combat/weapon_instance.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const Snow = preload("res://combat/content/items/snow.tres")
const Pilot = preload("../../whitebox_room/pilot.gd")

var kit := Kit.new(self)


class Fitted:
	extends "../room.gd"

	func _options() -> PackedStringArray:
		return PackedStringArray(["foe=qingtuan", "seed=5"])


class Idle:
	extends Pilot
	var walk := Vector3.ZERO

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.move = walk
		return frame


func _initialize() -> void:
	await process_frame
	await _asleep()
	await _changing()
	kit.finish("透明护盾")


func _open() -> Node3D:
	Arena.seen = true
	var room := Fitted.new()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	room.pilots.assign([Idle.new()])
	return room


## 每一步：规则走一步，再看罩子里有没有漏进来的东西。返回漏了几次。
func _leaks(battle: Object, ward: Node3D) -> int:
	var out := 0
	for shot: RefCounted in battle.shots:
		if shot.team == &"crew" and not shot.over and (shot.at + Vector3.UP * shot.height()).distance_to(ward.middle()) < ward.reach - 0.35:
			out += 1
	for beam: Dictionary in battle.beams:
		if beam.run.owner is Fighter and Vector2(beam.to.x - ward.global_position.x, beam.to.z - ward.global_position.z).length() < ward.reach - 0.35:
			out += 1
	return out


func _asleep() -> void:
	var room := _open()
	var arena: Arena = room.arena()
	var battle: Object = room.session.battle
	for t in 4:
		room.advance()
	kit.expect(arena.wards.has(&"boss") and arena.wards[&"boss"] in battle.foes and battle.enemies_left() == 0, "睡着时罩着护盾，不算要清掉的敌人")
	var fighter: Fighter = battle.fighters[0]
	for weapon: Resource in room.WEAPONS:
		for kind: int in Sauces.ALL.size() * 2 + 1:
			# 同一种酱装在开头和装在末尾，打出来的不是一回事，两处都试。
			var sauce: Resource = Sauces.ALL[(kind - 1) / 2] if kind > 0 else null
			var tail := kind > 0 and kind % 2 == 0
			battle.pantry.arm(fighter, WeaponInstance.new(weapon))
			var wrong: String = battle.pantry.fit(fighter, [null, null, sauce] if tail else [sauce, null, null])
			if wrong != "":
				print("    %s 装不了%s：%s" % [weapon.label, sauce.label, wrong])
				continue
			var ranged: bool = weapon.attack_source == "ranged"
			fighter.relocate(Vector3(0.0, 0, 5.4 if ranged else 2.75), 0)
			battle.shots.clear()
			var leaks := 0
			var blocked := 0
			var hurt := 0
			var beams := 0
			for t in 330:
				if t % 8 == 0:
					await physics_frame
				var frame := InputFrame.new()
				frame.aim = Vector3.FORWARD
				# 先连点打完整套连招，再按住蓄力放一次。
				frame.attack = (t % 9 == 0 and t < 150) or t == 170
				frame.attack_held = t % 9 < 3 if t < 150 else t >= 170 and t < 260
				# 直接走战斗，不走进房判定，好贴着打。
				arena.guard(battle)
				battle.step([frame])
				arena.wards[&"boss"].clear_out()
				beams += battle.beams.size()
				var slipped := _leaks(battle, arena.wards[&"boss"])
				if slipped > 0 and leaks == 0:
					for shot: RefCounted in battle.shots:
						print("      %d 步 %s 在 %s 半径 %s 罩心 %s" % [t, shot.def.id, shot.at, shot.def.radius, arena.wards[&"boss"].global_position])
				leaks += slipped
				blocked += arena.wards[&"boss"].blows.size()
				arena.wards[&"boss"].blows.clear()
				for e: Dictionary in battle.events:
					hurt += int(e.kind == &"hit" and e.dealt)
			kit.expect(blocked > 0 and leaks == 0 and hurt == 0, "%s＋%s%s：挡下 %d 下%s，漏进去 %d，打出伤害 %d" % [weapon.label, sauce.label if sauce != null else "没装酱", "（尾）" if tail else "", blocked, "，含光束" if beams > 0 else "", leaks, hurt])
	# 贴着盾面掀起来的麻酱波浪：又宽又穿透，还会推着人走。
	var wave: Resource = preload("res://combat/content/sauces/sesame_baguette.tres").rules[0].shot
	battle.shots.clear()
	arena.wards[&"boss"].blows.clear()
	battle._launch(wave, &"crew", Vector3(0, 0, 1.2), Vector3.FORWARD, fighter)
	battle._launch(wave, &"crew", Vector3(0, 0, 4.5), Vector3.FORWARD, fighter)
	var through := 0
	for t in 40:
		arena.wards[&"boss"].clear_out()
		through += _leaks(battle, arena.wards[&"boss"])
		battle.step([null])
	kit.expect(arena.wards[&"boss"].blows.size() == 2 and through == 0, "麻酱波浪贴着放、远处放都停在盾面上（%d 下，漏 %d）" % [arena.wards[&"boss"].blows.size(), through])
	# 从上面落下来的雪球。
	battle.triggers.hold(0, Snow)
	var ball: RefCounted = battle._launch(Snow.shot, &"crew", Vector3(0, 0, 6), Vector3.FORWARD, fighter)
	ball.start = Vector3(0, 0, 6)
	ball.landing = Vector3.ZERO
	ball.locked = arena.wards[&"boss"]
	arena.wards[&"boss"].blows.clear()
	var leaked := 0
	for t in 45:
		battle.step([null])
		leaked += _leaks(battle, arena.wards[&"boss"])
	kit.expect(arena.wards[&"boss"].blows.size() == 1 and arena.wards[&"boss"].blows[0].at.y > 0.4 and leaked == 0 and arena.wards[&"boss"].frozen == 0, "高抛的雪球在罩子顶上就挡住了，也冻不住它")
	kit.expect(arena.phase == Arena.Phase.IDLE and fighter.gold == 0, "打护盾不锁门，也不给好处")
	# 走近，锁门，护盾撤掉。
	battle.pantry.arm(fighter, WeaponInstance.new(room.WEAPONS[0]))
	fighter.relocate(Vector3(0, 0, 8.4), 0)
	room.pilots[0].walk = Vector3.FORWARD
	var gone := -1
	for t in 500:
		if t % 8 == 0:
			await physics_frame
		room.advance()
		if gone < 0 and arena.clock >= 0 and not arena.wards.has(&"boss"):
			gone = arena.clock
	kit.expect(gone == Arena.WARD_ENDS + 1, "锁门后第 %d 步撤掉（要 %d）" % [gone, Arena.WARD_ENDS + 1])
	room.session.restart()
	for t in 3:
		room.advance()
	kit.expect(arena.wards.has(&"boss") and arena.phase == Arena.Phase.IDLE, "R 重来以后又罩上了")
	room.free()
	await process_frame


func _changing() -> void:
	var room := _open()
	var arena: Arena = room.arena()
	var battle: Object = room.session.battle
	var fighter: Fighter = battle.fighters[0]
	fighter.relocate(Vector3(0, 0, 5.4), 0)
	var boss: Foe
	var safe := 0
	var shielded := 0
	var leaks := 0
	var blocked := 0
	var dealt := 0
	var after := false
	var hearts := 0
	var hearted := 0
	var ended := -1
	battle.pantry.arm(fighter, WeaponInstance.new(room.WEAPONS[1]))
	for t in 1400:
		fighter.hp = 1e5
		if t % 8 == 0:
			await physics_frame
		for foe: Foe in battle.foes:
			if foe.def.id == &"qingtuan" and foe.state == Foe.State.ROAM:
				foe.hp = 1.0
				battle.deal(foe, fighter.global_position, 5.0, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": fighter.weapon.id, "source": &"melee", "owner": fighter, "deed": null})
		if safe > 0 and ended < 0 and t % 7 == 0:
			for shot: RefCounted in battle.fan(fighter, _any_shot(), 0.75, 1, 0.0, fighter.global_position.direction_to(Vector3.ZERO)):
				shot.weapon_id = fighter.weapon.id
		room.advance()
		boss = null
		var heart: Foe
		for foe: Foe in battle.foes:
			if foe.def.rank == Foe.FoeDef.Rank.BOSS and foe.vitals.leads(foe):
				boss = foe
			elif foe.def.look == &"peanut_heart" and foe.state == Foe.State.OPENING:
				heart = foe
		var immune := boss != null and (boss.state == Foe.State.CHANGING or boss.state == Foe.State.OPENING)
		if heart != null and boss != null and heart.global_position.distance_to(boss.global_position) > Arena.WARD_CHANGE + 0.3:
			hearts += 1
			hearted += int(arena.wards.has(&"heart") and arena.wards[&"heart"].global_position.distance_to(heart.global_position) < 0.1)
		if immune:
			safe += 1
			if arena.wards.has(&"boss") and arena.wards[&"boss"] in battle.foes:
				shielded += 1
				leaks += _leaks(battle, arena.wards[&"boss"])
			for e: Dictionary in battle.events:
				if e.kind == &"hit" and e.target == arena.wards[&"boss"]:
					blocked += 1
				elif e.kind == &"hit" and e.dealt and e.target is Foe and safe > 1:
					dealt += 1
		elif safe > 0 and ended < 0:
			ended = t
		if ended >= 0 and t == ended + 2:
			after = arena.wards.is_empty()
			battle.deal(boss, fighter.global_position, 5.0, 0.0, 0.0, {"action": 9, "strike": 0, "weapon": fighter.weapon.id, "source": &"melee", "owner": fighter, "deed": null})
			after = after and battle.events[-1].dealt
			break
	kit.expect(safe >= 320 and shielded >= safe - 1, "换阶段打不动的 %d 步里，%d 步罩着护盾" % [safe, shielded])
	kit.expect(blocked > 5 and leaks == 0 and dealt == 0, "换阶段时挡下 %d 下，漏进去 %d，打出伤害 %d" % [blocked, leaks, dealt])
	kit.expect(hearts > 100 and hearted >= hearts - 1, "花生之心打不动的 %d 步里，%d 步也罩着" % [hearts, hearted])
	kit.expect(after, "二阶段一开打护盾就撤掉，打得动了")
	room.free()
	await process_frame


func _any_shot() -> Resource:
	return preload("res://combat/content/sauces/cola_corn.tres").action.strikes[0].shot
