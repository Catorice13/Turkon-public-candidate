extends "res://combat/fighter.gd"
## A damageable decoy for the existing typed foe targeting API. Never occupies a
## party seat. An inactive shell is still visible, but cannot intercept a shot.
var keeper: Node3D
var resting := false
var wind := 0
var cool := 0
var fuses := 0
var flash := 0
var hop := 0.0
var quarry: Node3D
const BLAST_RADIUS := 1.55


func bind(player: Node3D) -> void:
	keeper = player
	battle = player.battle
	facing = -battle.PartyFrame.ahead()
	var shell := FighterDef.new()
	shell.max_hp = 38
	shell.radius = 0.29
	setup(player.slot,shell,null)
	name = "PocketBomb%d" % slot
	collision_layer = 0


func alive() -> bool:
	return not resting and keeper.alive()


func hurt(amount: float, _away: Vector3, _knockback: float, _poise: float, _info: Dictionary) -> bool:
	if not alive() or safe > 0 or amount <= 0:
		return false
	hp = maxf(1.0,hp-amount)
	safe = 18
	flash = 9
	if hp <= def.max_hp*0.15:
		resting = true
		wind = 0
	battle.note(&"pet_hit",{"at":global_position})
	return true


func follow() -> void:
	safe = maxi(0,safe-1)
	flash = maxi(0,flash-1)
	cool = maxi(0,cool-1)
	var before := global_position
	var home: Vector3 = keeper.global_position
	var nest: Vector3 = home + battle.PartyFrame.right()*0.77 - battle.PartyFrame.ahead()*0.22
	if not battle.clear_line(home,nest):
		nest = home
	if not alive():
		wind = 0
		quarry = null
		global_position = before.move_toward(nest,0.145)
		if before.distance_to(nest) > 0.31:
			facing = before.direction_to(nest)
		else:
			facing = -battle.PartyFrame.ahead()
		if resting and global_position.distance_to(home) < 1.1:
			hp = minf(def.max_hp,hp+def.max_hp/300.0)
			if hp >= def.max_hp:
				resting = false
				battle.note(&"relit",{"at":global_position})
	elif wind > 0:
		if is_instance_valid(quarry) and quarry.alive() and before.distance_to(quarry.global_position)>0.01:
			facing = before.direction_to(quarry.global_position)
		wind -= 1
		if wind == 0:
			battle.note(&"puff",{"at":before,"way":facing,"slot":slot})
			# Transferred damage credits kills, never a weapon hit or attack chain.
			battle.blast(&"crew",before,BLAST_RADIUS,14.0+3.0*fuses,0.25,1.0,{
				"owner":keeper,"source":&"pet","weapon":0,"action":0,"strike":-1,"transferred":true})
			cool = 76
	elif cool <= 60:
		# Hold the detonation point while the shell reassembles. A committed
		# melee swing can still connect; retreat above always takes priority.
		var goal := nest
		var best := 6.5
		quarry = null
		if before.distance_to(home) < 7.0:
			for foe in battle.foes:
				var at: Vector3 = foe.global_position
				var distance := before.distance_to(at)
				if foe.vulnerable() and distance < best and home.distance_to(at) < 6.5 and battle.clear_line(before,at):
					best = distance
					goal = at
					quarry = foe
		if before.distance_to(goal)>0.07:
			facing = before.direction_to(goal)
		elif quarry == null:
			facing = -battle.PartyFrame.ahead()
		if quarry != null and best < 1.03:
			if cool == 0:
				wind = 21
		else:
			battle.travel(self,(goal-before).limit_length(0.093))
			if quarry == null and before.distance_to(home) > 2.0 and global_position.distance_to(before) < 0.003:
				global_position = nest
	last_motion = global_position-before
	hop += last_motion.length()*8.4
