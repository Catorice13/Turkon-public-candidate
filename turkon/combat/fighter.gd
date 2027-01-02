extends CharacterBody3D
## 追画人的规则状态。每个物理步吃一份 InputFrame；
## 这里没有任何动画或模型引用，换角色外观不会改变结果。

enum State { FREE, CHARGE, ATTACK, DODGE, DOWN }

const FighterDef = preload("data/fighter_def.gd")
const ActionDef = preload("data/action_def.gd")
const InputFrame = preload("input_frame.gd")
const AttackRun = preload("attack_run.gd")
const WeaponInstance = preload("weapon_instance.gd")
const DodgeTrail = preload("dodge_trail.gd")
const Tether = preload("tether.gd")
const Boons = preload("boons.gd")
const Shields = preload("shields.gd")
const Statuses = preload("statuses.gd")
const Growth = preload("growth.gd")
const TalentDef = preload("data/talent_def.gd")
const DT := 1.0 / 60.0
const TURN_RATE := deg_to_rad(1080.0)
const STEER := 40.0
const PUSH_FADE := 18.0
const LOOK_TICKS := 50

var slot := 0
var team: StringName = &"crew"
var def: FighterDef
var weapon: WeaponInstance
var battle: Node
var input := InputFrame.new()

var state := State.FREE
var state_ticks := 0
var hp := 0.0
## 现在的生命上限：基础的，加上天赋给的，减去换成护盾的。读玩家上限一律问它，不要直接读 def.max_hp。
var max_hp: float:
	get:
		return maxf(def.max_hp + (battle.talents.now.life if battle != null else 0.0) - shields.price(), 1.0)
## 上一次对过的生命上限，用来看它是变小了还是变大了。
var _top := 0.0
## 先于生命承受伤害，全部挡住时不算受伤。这里是合计，各来源分开记在 shields 里。
var shield: float:
	get:
		return shields.total()
	set(amount):
		shields.set_total(amount)
var shields := Shields.new()
## 身上的冻伤、燃烧这些，见 statuses.gd。倒下、站起、换房、换层、重开都清空。
var statuses := Statuses.new()
## 还要冻几步。
var frozen: int:
	get:
		return statuses.left(Statuses.FREEZE)
var gold := 0
## 伤害、暴击之类的加成。
var boons := Boons.new()
## 哪件东西的复活次数已经用掉几次。用掉就没了，重开一局才回来。
var spent := {}
## 攒着等下一次武器出手的弹幕加成：来源 → (穿透, 反弹)。
var primed := {}
var safe := 0
var facing := Vector3.FORWARD
var aim := Vector3.FORWARD
var run: AttackRun
var hold := 0
var charge_ticks := 0
var steer := Vector3.ZERO
var push := Vector3.ZERO
var move_ticks := 0
var travel_ticks := 0
var run_mix := 0.0
## 踩在粘脚的东西上时，身后拖着的那根丝。
var tether := Tether.new()
var dodge_dir := Vector3.FORWARD
var dodge_cool := 0
var trail := DodgeTrail.new()
var look := 0
var rescue_target: Node3D
var rescue_ticks := 0
var last_motion := Vector3.ZERO
## 这一步自己走出去多远，不含攻击自带的位移、被击退和场景机关。
var stride := 0.0
## 多少步没受伤了。扣血、扣盾都算受伤，自己烧血不算。
var unhurt := 0
## 天赋“休”正在回血。
var recovering := false

var _attack_wait := 0
var _skill_wait := 0
var _dodge_wait := 0
var _asked: ActionDef
var _asked_kind: StringName
var _asked_wait := 0
var _press_alive := false
var _rescue_locked := false
var _charge_part := 0.0
## 护盾上次对过的那份持有清单。
var _hub: RefCounted
var _changes := -1


func setup(index: int, definition: FighterDef, held: WeaponInstance) -> void:
	slot = index
	def = definition
	weapon = held
	hp = max_hp
	_top = max_hp
	name = "Fighter%d" % (index + 1)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = def.radius
	shape.height = 1.5
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.8
	add_child(collider)


func radius() -> float:
	return def.radius


func alive() -> bool:
	return state != State.DOWN


func walking() -> bool:
	return alive() and (state == State.DODGE or input.move != Vector3.ZERO)


## 站立只看“谁让我动的”：自己走、闪避、被击退才打断。
## 攻击自带的位移和场景机关带动都不算，它们不经过这三项。
func standing() -> bool:
	return alive() and not walking() and push.length() < 0.05


func charge_ratio() -> float:
	if state != State.CHARGE:
		return 0.0
	return clampf(float(charge_ticks) / weapon.recipe().charge_full_ticks, 0.0, 1.0)


func step(frame: InputFrame) -> void:
	input = frame
	state_ticks += 1
	safe = maxi(safe - 1, 0)
	dodge_cool = maxi(dodge_cool - 1, 0)
	look = maxi(look - 1, 0)
	weapon.tick(state == State.ATTACK or state == State.CHARGE)
	_keep_shields()
	if battle.calm and alive() and shields.mend():
		battle.note(&"guard_full", {"fighter": self, "source": shields.filled.source})
	_rest()
	if state == State.DOWN:
		steer = Vector3.ZERO
		_travel(Vector3.ZERO)
		trail.fade(battle.ticks)
		return
	if frozen > 0:
		# 冻住：按什么都没用，攒着的输入也作废。
		input = InputFrame.new()
		_attack_wait = 0
		_skill_wait = 0
		_dodge_wait = 0
		_asked_wait = 0
		_travel(Vector3.ZERO)
		trail.fade(battle.ticks)
		return
	_read_buffers()
	_step_rescue()
	var extra := Vector3.ZERO
	match state:
		State.FREE:
			_try_start()
		State.CHARGE:
			_step_charge()
		State.ATTACK:
			extra = _step_attack()
		State.DODGE:
			extra = _step_dodge()
	if state == State.DODGE and state_ticks == 0:
		# 接受闪避的这一步就冲出去，不先原地停一步。
		state_ticks = 1
		extra = _step_dodge()
	_turn()
	_travel(extra)
	if state == State.DODGE:
		trail.add(global_position, battle.ticks)
	trail.fade(battle.ticks)


func _read_buffers() -> void:
	# 顿帧时攻击时钟停着，预输入也跟着停，否则打中敌人反而更容易吞键。
	var passed := 0 if hold > 0 else 1
	_attack_wait = def.attack_buffer_ticks if input.attack else maxi(_attack_wait - passed, 0)
	_skill_wait = def.attack_buffer_ticks if input.skill else maxi(_skill_wait - passed, 0)
	_dodge_wait = def.dodge_buffer_ticks if input.dodge else maxi(_dodge_wait - passed, 0)
	_asked_wait = maxi(_asked_wait - passed, 0)
	if not input.attack_held:
		_press_alive = false
	if input.aim != Vector3.ZERO:
		aim = input.aim
	elif input.move != Vector3.ZERO:
		aim = input.move.normalized()


# --- 出手 ---------------------------------------------------------------

## 直接要一招，不占攻击键和技能键。正忙时和预输入一样等一会儿。
func ask(action: ActionDef, kind: StringName) -> void:
	_asked = action
	_asked_kind = kind
	_asked_wait = def.attack_buffer_ticks


func _try_start() -> bool:
	if _try_dodge():
		return true
	if _asked_wait > 0:
		_asked_wait = 0
		_begin(_asked, _asked_kind)
		return true
	if _skill_wait > 0 and weapon.skill_wait == 0 and weapon.recipe().skill != null:
		_skill_wait = 0
		weapon.skill_span = cooldown(weapon.recipe().skill_cooldown_ticks)
		weapon.skill_wait = weapon.skill_span
		_begin(weapon.recipe().skill, &"skill")
		battle.note(&"weapon_skill", {"fighter": self, "weapon": weapon.id})
		return true
	if _attack_wait > 0:
		_attack_wait = 0
		_press_alive = input.attack_held
		_begin_combo()
		return true
	return false


## 出当前这一段连招。被酱换过的段用酱的招式和强度。
func _begin_combo() -> void:
	var step := weapon.combo_index
	var layers: int = battle.layers(self)
	_begin(weapon.step_action(step, layers), &"combo", weapon.step_power(step))
	run.sauce = weapon.step_sauce(step)
	run.spends = weapon.brims(step, layers)
	if weapon.finishing(step):
		run.deed.peak = true
		run.rate = weapon.rate(layers, true) * _haste(&"combo")


func _begin(action: ActionDef, kind: StringName, power := 1.0) -> void:
	run = AttackRun.new(grown(action), self)
	run.kind = kind
	run.power = power
	run.weapon_id = weapon.id
	run.source = StringName(weapon.def.attack_source)
	run.rate = weapon.rate(battle.layers(self), false) * _haste(kind)
	run.open_deed()
	_enter(State.ATTACK)
	if input.soft_aim:
		aim = battle.soft_aim(self, aim)
	travel_ticks = 0
	run_mix = 0.0
	look = LOOK_TICKS


func _step_charge() -> void:
	# 脚下有果汁时蓄力也跟着慢，不然改按蓄力就绕过去了。
	_charge_part += attack_pace() * _haste(&"charge")
	while _charge_part >= 1.0:
		_charge_part -= 1.0
		charge_ticks += 1
	look = LOOK_TICKS
	if _dodge_wait > 0 and dodge_cool == 0:
		_try_dodge()
		return
	if input.attack_held:
		return
	var recipe := weapon.recipe()
	if charge_ticks >= recipe.charge_min_ticks:
		var ratio := inverse_lerp(recipe.charge_min_ticks, recipe.charge_full_ticks, charge_ticks)
		_begin(recipe.charge, &"charge", lerpf(1.0, recipe.charge_power, clampf(ratio, 0.0, 1.0)))
	else:
		# 蓄力不足就补完原来那一段轻击，不吞掉这次输入。
		_begin_combo()
		run.clock = mini(recipe.hold_tick, run.def.first_open() - 1)


func _step_attack() -> Vector3:
	look = LOOK_TICKS
	if hold > 0:
		hold -= 1
		return Vector3.ZERO
	var forward := Vector3.ZERO
	for beat in run.beats(attack_pace()):
		var on := run
		forward += _beat_attack()
		# 转成蓄力、闪避、接下一段、收招或顿帧以后，这一步剩下的格子不再走。
		if run != on or hold > 0:
			break
	return forward


## 动作时钟走一格。
func _beat_attack() -> Vector3:
	var recipe := weapon.recipe()
	if run.kind == &"combo" and _press_alive and not run.committed and recipe.charge != null and run.clock + 1 >= recipe.hold_tick:
		run = null
		charge_ticks = 0
		_charge_part = 0.0
		_enter(State.CHARGE)
		return Vector3.ZERO
	var was_committed := run.committed
	hold = run.advance(battle)
	if run.committed and not was_committed:
		weapon.actions_committed += 1
		if run.kind == &"combo":
			weapon.commit_combo()
	var forward := run.motion()
	# 提交前可以随时闪避；提交后要等取消窗口。
	if (not run.committed or run.clock >= run.def.cancel_tick) and _try_dodge():
		return Vector3.ZERO
	if run.clock >= run.def.chain_tick and (_attack_wait > 0 or _skill_wait > 0 or _asked_wait > 0):
		if _try_start():
			return forward
	if run.finished():
		run = null
		_enter(State.FREE)
	return forward


func _enter(next: State) -> void:
	state = next
	state_ticks = 0
	hold = 0


# --- 移动 ---------------------------------------------------------------

func _try_dodge() -> bool:
	if _dodge_wait <= 0 or dodge_cool > 0:
		return false
	_dodge_wait = 0
	run = null
	dodge_dir = input.move.normalized() if input.move != Vector3.ZERO else facing
	dodge_cool = roundi(def.dodge_cooldown_ticks * (1.0 - battle.talents.now.dodge_cut)) + def.dodge_ticks
	_enter(State.DODGE)
	trail.start(global_position, battle.ticks)
	battle.note(&"dodge", {"fighter": self})
	return true


func _step_dodge() -> Vector3:
	var a := float(state_ticks - 1) / def.dodge_ticks
	var b := float(state_ticks) / def.dodge_ticks
	var step := def.dodge_distance * (sin(b * PI * 0.5) - sin(a * PI * 0.5))
	if state_ticks >= def.dodge_ticks:
		if battle.triggers.granted(slot, "convert"):
			trail.keep_tail(battle.ticks)
		_enter(State.FREE)
		if input.move != Vector3.ZERO:
			# 按住方向完成闪避，直接接上奔跑。
			travel_ticks = def.run_after_ticks
			move_ticks = def.walk_ramp_ticks
			run_mix = 1.0
			steer = input.move * def.walk * (1.0 + def.run_bonus) * _fleet()
	return dodge_dir * step


func dodging() -> bool:
	return state == State.DODGE and state_ticks >= def.dodge_safe.x and state_ticks <= def.dodge_safe.y


## 打不中：正在闪避，或招式的这一段写明了无敌。
func slipping() -> bool:
	return dodging() or (run != null and run.safe())


func _turn() -> void:
	var want := facing
	var limit := TURN_RATE * DT
	match state:
		State.FREE:
			if look > 0:
				want = aim
			elif input.move != Vector3.ZERO:
				want = input.move.normalized()
		State.CHARGE:
			want = aim
		State.ATTACK:
			# 前摇结束时必须正好对准瞄准方向，向身后出手也不会偏。
			var left := run.def.turn_tick() - run.clock
			var beam := run.beam()
			if left > 0:
				want = aim
				# 攻击加快后一步可能走两格，按最坏的情况提前转到位。
				limit = maxf(limit, facing.angle_to(aim) / maxf(ceilf(left / ceilf(run.rate)) - 1.0, 1.0))
			elif beam != null:
				want = aim
				limit = deg_to_rad(beam.beam.turn_deg) * DT
			elif run.way != Vector3.ZERO:
				want = run.way
		State.DODGE:
			want = dodge_dir
	var angle := facing.signed_angle_to(want, Vector3.UP)
	facing = facing.rotated(Vector3.UP, clampf(angle, -limit, limit)).normalized()


func _travel(extra: Vector3) -> void:
	var factor := 1.0
	match state:
		State.CHARGE:
			factor = weapon.recipe().charge_move
		State.ATTACK:
			factor = run.move_factor()
		State.DODGE, State.DOWN:
			factor = 0.0
	var moving := input.move != Vector3.ZERO and state != State.DOWN
	if moving:
		move_ticks += 1
		if state == State.FREE or state == State.DODGE:
			travel_ticks += 1
	else:
		move_ticks = 0
		travel_ticks = 0
	# 踩着粘脚的东西跑不起来，已经在跑的也掉回走路。闪避时完全不粘，冲完还停在上面才慢下来。
	var goo: Tether.GooDef = null if state == State.DODGE or state == State.DOWN else battle.goo_at(global_position)
	if goo == null:
		tether.loose()
	else:
		travel_ticks = 0
		run_mix = 0.0
	run_mix = move_toward(run_mix, 1.0 if travel_ticks > def.run_after_ticks else 0.0, 1.0 / def.run_ramp_ticks)
	var ramp := 1.0 - pow(1.0 - clampf(float(move_ticks) / def.walk_ramp_ticks, 0.0, 1.0), 3.0)
	var speed := def.walk * lerpf(def.start_fraction, 1.0, ramp) * (1.0 + def.run_bonus * run_mix) * statuses.pace(Statuses.CREW) * _fleet()
	if goo != null:
		speed *= tether.pace(goo)
	var want := input.move * speed * factor if moving else Vector3.ZERO
	if goo != null:
		# 粘住脚就不打滑：踩进去马上慢下来，起步、拐弯都费劲，松手当场停住再被扯回去一点。
		if moving:
			steer = steer.move_toward(want, (STEER if steer.length() > want.length() else goo.pull) * DT)
			tether.drag(steer * DT, goo)
		else:
			steer = Vector3.ZERO
			if state == State.FREE:
				extra += tether.snap_back(goo)
			else:
				tether.loose()
	else:
		var slide: float = battle.floor_speed(global_position)
		var grip := (STEER if moving else def.brake) if slide == 0.0 else (12.0 if moving else 5.0)
		steer = steer.move_toward(want * maxf(slide, 1.0), grip * DT)
	push = push.move_toward(Vector3.ZERO, PUSH_FADE * DT)
	var before := global_position
	battle.travel(self, (steer + push) * DT + extra)
	last_motion = global_position - before
	# 攻击自带的位移（以后的自动追击也在 extra 里）不算自己走的。
	var own := steer * DT + (extra if state == State.DODGE else Vector3.ZERO)
	stride = minf(own.length(), last_motion.length())


# --- 受伤、倒地与救援 ---------------------------------------------------

## 返回攻击是否打中。真正扣掉的生命写进 info.lost，护盾全挡时为 0。
func hurt(amount: float, away: Vector3, knockback: float, _poise: float, info: Dictionary) -> bool:
	if state == State.DOWN or safe > 0 or slipping():
		return false
	_keep_shields()
	disturb()
	var lost := shields.absorb(amount, battle.talents.now.guard_swallows)
	info["soaked"] = amount - lost
	if info.soaked > 0.0:
		_tell_guard(info.soaked, -away)
	if lost > 0.0:
		lost = battle.triggers.rewrite(&"lose_hp", slot, weapon.id, lost)
		lost = minf(lost, hp)
	info["lost"] = lost
	var protection: int = info.get("safe_ticks", -1)
	safe = def.hurt_safe_ticks if protection < 0 else protection
	if lost <= 0.0:
		return true
	hp -= lost
	push += away * sqrt(2.0 * PUSH_FADE * knockback)
	travel_ticks = 0
	run_mix = 0.0
	stop_rescue(true)
	if hp <= 0.0:
		_fall()
	return true


func _fall() -> void:
	run = null
	statuses.clear()
	_enter(State.DOWN)
	battle.note(&"down", {"fighter": self})


# --- 状态 ---------------------------------------------------------------

## 不会挂上哪种状态。
func resists(id: StringName) -> bool:
	return boons.status_immune(id)


## 出手有多快，1 是平常：脚下的果汁和身上的冻伤一起算。
func attack_pace() -> float:
	return battle.attack_pace(global_position) * statuses.pace(Statuses.CREW)


## 冻住的那一刻：手上的全停下。
func freeze() -> void:
	run = null
	steer = Vector3.ZERO
	push = Vector3.ZERO
	stop_rescue(true)
	_enter(State.FREE)


## 持续伤害：先扣护盾再扣血。不算受击：没有保护时间，不打断连续、救援和动作，也不转给别人；闪避躲不掉。
## 护盾扣了多少、血扣了多少写进 info。
func wither(amount: float, info := {}) -> bool:
	if not alive():
		return false
	_keep_shields()
	disturb()
	var lost := minf(shields.absorb(amount, battle.talents.now.guard_swallows), hp)
	info["soaked"] = amount - lost
	info["lost"] = lost
	info["bloom"] = _bloomed()
	if info.bloom:
		_tell_guard(info.soaked, facing)
	hp -= lost
	if hp <= 0.0:
		_fall()
	return true


## 护盾挨了一下。broken 是全没了；source 是哪一份挨的，gone 是那一份没了；bloom 是天赋“春”把打空的那一份整个换掉了这一击。
func _tell_guard(amount: float, way: Vector3) -> void:
	battle.note(&"guard_hit", {"fighter": self, "amount": amount, "way": way, "broken": shield <= 0.0, "source": shields.struck.source, "gone": shields.struck.left <= 0.0, "bloom": _bloomed()})


func _bloomed() -> bool:
	return battle.talents.now.guard_swallows and shields.burst != null


## 手上的道具变过了，护盾跟着对一遍。
func _keep_shields() -> void:
	var hub: RefCounted = battle.triggers
	if hub == _hub and hub.changes == _changes:
		return
	_hub = hub
	_changes = hub.changes
	shields.match_rules(hub.holdings(slot).map(func(held: RefCounted) -> Resource: return held.rule).filter(func(rule: Resource) -> bool: return rule.shield > 0.0))
	fit_hp()


## 生命上限变过以后：变小了，现在的血超过才往下压；变大了不补。
func fit_hp() -> void:
	if max_hp < _top:
		hp = minf(hp, max_hp)
	_top = max_hp


## 自己烧血：不算受击，不打断任何连续，也不会把自己烧死。
func burn(amount: float) -> void:
	var paid := minf(amount, hp - 1.0)
	if not alive() or paid <= 0.0:
		return
	hp -= paid
	battle.note(&"self_hurt", {"fighter": self, "amount": paid})


func heal(amount: float) -> void:
	var gained := minf(amount, max_hp - hp)
	if not alive() or gained <= 0.0:
		return
	hp += gained
	battle.note(&"healed", {"fighter": self, "amount": gained})


func revive(ratio: float, safe_ticks: int) -> void:
	hp = maxf(max_hp * ratio, 1.0)
	safe = safe_ticks
	unhurt = 0
	run = null
	statuses.clear()
	push = Vector3.ZERO
	_enter(State.FREE)
	battle.note(&"revive", {"fighter": self})


# --- 天赋 ---------------------------------------------------------------
# 名单和数值全队共用，见 talents.gd；血量、金币、冷却各看各的。

## 技能这次要冷却多久。天赋“醒”按减得多的那样减，减到头为止，本来就够短的不动。角色自己的技能也走这里。
func cooldown(ticks: int) -> int:
	var gift: TalentDef = battle.talents.now
	if ticks <= gift.cool_least:
		return ticks
	return maxi(ticks - maxi(roundi(ticks * gift.cool_cut), gift.cool_cut_ticks), gift.cool_least)


## 攻击速度只管普通攻击和蓄力。
func _haste(kind: StringName) -> float:
	return 1.0 + battle.talents.now.attack_speed if kind in [&"combo", &"charge"] else 1.0


## 走路要乘几倍。
func _fleet() -> float:
	var gift: TalentDef = battle.talents.now
	var out := 1.0 + gift.move_speed
	if gift.shallows_speed > 0.0 and battle.in_shallows(global_position):
		out *= 1.0 + gift.shallows_speed
	return out


## 武器和它打出的东西放大到几倍。开场预热的人偶不在战斗里，照原样。
func size() -> float:
	return 1.0 + (battle.talents.now.size if battle != null else 0.0)


## 这一招现在打出去是多大的。
func grown(action: ActionDef) -> ActionDef:
	return Growth.action(action, size())


## 天赋“添”现在有几层。看的是身上的金币。
func hoard() -> int:
	var gift: TalentDef = battle.talents.now
	@warning_ignore("integer_division")
	return clampi(gold / gift.hoard_step, 0, gift.hoard_most) if gift.hoard_step > 0 else 0


## 天赋“伤”现在有没有生效。只看血，不看护盾，正好等于不算低于。
func desperate() -> bool:
	return hp < max_hp * battle.talents.now.low_blood - 0.0001


## 天赋“休”：够久没受伤，就一点点回血，回到很低的一条线为止。不发 healed，碰不到“回血时”的道具。
func _rest() -> void:
	unhurt += 1
	var gift: TalentDef = battle.talents.now
	var goal := max_hp * gift.rest_to - 1.0
	recovering = gift.rest_rate > 0.0 and alive() and unhurt > gift.rest_ticks and hp < goal
	if recovering:
		hp = minf(hp + max_hp * gift.rest_rate * DT, goal)


## 受伤了，护盾挡下的也算。
func disturb() -> void:
	unhurt = 0
	if recovering:
		recovering = false
		battle.note(&"rest_broken", {"fighter": self})


## 现在倒下的话，哪件东西能让他自己站起来。没有就是空的。
func revive_rule() -> Resource:
	var best: Resource
	for held: RefCounted in battle.triggers.holdings(slot):
		var rule: Resource = held.rule
		if rule.revives <= spent.get(rule.id, 0):
			continue
		if best == null or [rule.revive_order, String(rule.id)] < [best.revive_order, String(best.id)]:
			best = rule
	return best


## 把攒着的弹幕加成全部领走。
func take_primed() -> Vector2i:
	var gift := Vector2i.ZERO
	for one: Vector2i in primed.values():
		gift += one
	primed.clear()
	return gift


## 新开一局：这一局里攒下来的全部清掉，道具还在手上。
func new_run() -> void:
	gold = 0
	shields.restart()
	boons.restart()
	spent.clear()
	primed.clear()
	statuses.clear()


func _step_rescue() -> void:
	if not input.interact_held:
		stop_rescue(false)
		_rescue_locked = false
		return
	if _rescue_locked:
		return
	var busy := state != State.FREE or input.move != Vector3.ZERO or input.attack or input.skill or input.dodge
	if busy:
		stop_rescue(true)
		return
	if rescue_target == null or rescue_target.alive() or global_position.distance_to(rescue_target.global_position) > def.rescue_radius:
		rescue_target = battle.nearest_downed(self, def.rescue_radius)
		rescue_ticks = 0
	if rescue_target == null:
		return
	rescue_ticks += 1
	if rescue_ticks >= def.rescue_ticks:
		var friend := rescue_target
		stop_rescue(false)
		friend.revive(def.rescue_hp, def.rescue_safe_ticks)


## 打断后必须松开再按，避免无意间立刻重新开始。
func stop_rescue(interrupted: bool) -> void:
	if interrupted and rescue_ticks > 0:
		_rescue_locked = true
		battle.note(&"rescue_broken", {"fighter": self})
	rescue_target = null
	rescue_ticks = 0


## 房间规则把人带到新位置：清掉惯性，保留连招与生命。
func relocate(to: Vector3, safe_ticks: int) -> void:
	global_position = to
	steer = Vector3.ZERO
	push = Vector3.ZERO
	safe = maxi(safe, safe_ticks)
	if state == State.DODGE:
		_enter(State.FREE)
