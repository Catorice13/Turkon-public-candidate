extends "res://room.gd"
## Ground response and dodge timing are shared by the soy and mixed trials.
const Soy = preload("res://soy/soy.gd")
const SoySkin = preload("res://soy/soy_skin.gd")
const DASH_RECHARGE := .84
var soy_fx := preload("res://soy/flight.gd").new()
var soy_skin := SoySkin.new()
var player_walk := Vector3.ZERO
var dash_recharge := 0.

func _ready() -> void:
	super()
	add_child(soy_fx)
	soy_fx.room = self
	soy_skin.room = self
	fact_created.connect(soy_skin.observe)

func begin_dodge() -> void:
	if dash_recharge > .00001: return
	var before := dash_ticks
	super()
	if before == 0 and dash_ticks > 0:
		dash_recharge = DASH_RECHARGE
		soy_skin.reset_dodge()

func locomote() -> void:
	if state == "Dodge":
		super()
		player_walk = dash_dir*.054
		return
	var input := heading_input
	heading_input = foot_heading(input)
	super()
	heading_input = input

func foot_heading(input: Vector3) -> Vector3:
	if soy_fx.on_stain(hero.position,false) and state != "Hit Reaction":
		player_walk = ground_step_toward(player_walk, input * .054)
		return player_walk / .054
	player_walk = input * .054
	return input

func ground_step_toward(previous: Vector3, desired: Vector3) -> Vector3:
	return previous.move_toward(desired, .0025 if desired.is_zero_approx() else .0044)

func after_hero_motion() -> void:
	super()
	soy_fx.advance(Soy.TICK_SECONDS)
	var rate := float(SoySkin.recipe.recharge_multiplier) if soy_fx.on_stain(hero.position,true) else 1.
	dash_recharge = maxf(0.,dash_recharge-Soy.TICK_SECONDS*rate)
