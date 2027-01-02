extends RefCounted
## Draw ordinary fights after placing permanent terrain. Never advance Battle.rng.
const Blueprint = preload("res://floors/floor_blueprint.gd")
const Encounter = preload("res://floors/data/encounter_def.gd")
const Wave = preload("res://floors/data/wave_def.gd")
const Layout = preload("../room_layouts/layout.gd")
const Foe = Wave.FoeDef
const BUN = preload("res://combat/content/bun.tres")
const JIAO = preload("res://combat/content/jiao.tres")
const SOY = preload("res://combat/content/soy.tres")
const STICK = preload("res://combat/content/stick.tres")
const MILK = preload("res://combat/content/milk.tres")
const CHOCOLATE = preload("res://combat/content/chocolate.tres")
const ICE = preload("res://combat/content/ice.tres")
const TEA = preload("res://combat/content/tea.tres")
const LASAGNA = preload("res://combat/content/lasagna.tres")
const EGG = preload("res://combat/content/egg.tres")
const GUOKUI = preload("res://combat/content/guokui.tres")
## One seat, one threat share: the sweet bowl brings the salty one along through FoeDef.bodies.
const DOUHUA = preload("res://combat/content/douhua.tres")
const CHUNJUAN = preload("res://combat/content/chunjuan.tres")
const TANGSANJIAO = preload("res://combat/content/tangsanjiao.tres")
const ROUJIAMO = preload("res://combat/content/roujiamo.tres")
const POOLS := {
	&"morning": [[BUN, JIAO, STICK, EGG, CHUNJUAN, TANGSANJIAO], [SOY, MILK, GUOKUI, DOUHUA, ROUJIAMO]],
	&"mall": [[TEA, LASAGNA], [CHOCOLATE, ICE]],
}
const HP := [1., 1.5, 2.1, 2.8]
const GROWTH := 1.13
const CENTER := 6.18
const SPREAD := .5
const WAVE_LIMIT := 4
## Rolling and shield charges need a run-up. Narrow rooms still allow them, just less often.
const RUNNERS: Array[StringName] = [&"egg", &"guokui"]
## Never twice in one wave while anything else is left to pick.
const ALONE: Array[StringName] = [&"lasagna", &"sweet_douhua", &"roujiamo"]
enum Ground { OPEN = 1, NARROW = 2, ICE_TRACK = 4, BLADES = 8, SUCTION = 16 }


class Pack extends Encounter:
	var opening: Encounter
	var ground: int
	var base: float
	var target: float
	var quarters: int
	var count: int
	var density: StringName


var _players: int
var _scaled := {}


func _init(players := 1) -> void:
	assert(players in range(1, 5))
	_players = players


static func tier(id: StringName) -> int:
	for groups: Array in POOLS.values():
		for i in groups.size():
			for foe: Foe in groups[i]:
				if foe.id == id:
					return i + 1
	return 0


static func terrain(room: Blueprint.Plan.Room, fit: Blueprint.Fitting, hazards := 0) -> int:
	var flags := hazards
	if fit is Layout and not fit.ice.is_empty():
		flags |= Ground.ICE_TRACK
	# Approximate open fighting area, not a second walkability grid.
	var area := 0.
	for i in room.outline.size():
		area += room.outline[i-1].cross(room.outline[i])
	area = absf(area) * .5
	for prop in fit.props:
		if prop is Layout.Fragile:
			continue
		if prop.def.look in [&"channel", &"partition"]:
			flags |= Ground.NARROW
		area -= prop.def.size.x * prop.def.size.z
	if not flags and area >= 370.:
		flags |= Ground.OPEN
	return flags


static func populate(sheet: Blueprint, themes: Array[StringName], players := 1, depth := 1,
		hazards := {}) -> void:
	var director := new(players)
	for room in sheet.plan.rooms:
		if room.kind != Blueprint.Plan.Kind.FIGHT:
			continue
		var theme := themes[room.plot]
		if not POOLS.has(theme):
			continue
		var fit := sheet.fittings[room.index]
		var flags := terrain(room, fit, hazards.get(room.index, 0))
		var key := hash([sheet.plan.seed_used, depth, room.index, theme, &"threat"])
		var pack: Pack = director.draw(key, theme, flags)
		# The player's first fight may be on either branch. Warm both sets of definitions.
		if depth == 1:
			pack.opening = director.draw(key, theme, flags, true)
		fit.encounter = pack


func draw(room_seed: int, theme: StringName, flags: int, opening := false) -> Pack:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([room_seed, opening])
	var pack := Pack.new()
	pack.ground = flags
	var tight := (flags & ~Ground.OPEN) != 0
	if opening:
		pack.density = &"opening"
		pack.base = 5. if tight else 5.25
	else:
		pack.base = _budget(rng, pack)
		if flags & Ground.NARROW:
			pack.base -= .65
		for hazard in [Ground.ICE_TRACK, Ground.BLADES, Ground.SUCTION]:
			if flags & hazard:
				pack.base -= .5
		pack.base = maxf(4., pack.base)
	var solo := 5 if opening else clampi(ceili(pack.base - 1.), 4, 9)
	_choose_counts(pack, solo)
	var strong := pack.quarters - 4 * pack.count
	var sizes := _split(pack.count, strong, tight, rng)
	var used := {}
	for i in sizes.size():
		var wave := Wave.new()
		# Spread the second tier over the waves; introduce it late in the opening.
		var high := strong / sizes.size() + int(i >= sizes.size() - strong % sizes.size())
		for k in sizes[i]:
			var group: Array = POOLS[theme][int(k < high)]
			var base := _pick(group, wave, used, flags, rng)
			used[base.id] = used.get(base.id, 0) + 1
			wave.foes.append(_for_party(base))
		pack.waves.append(wave)
	return pack


static func _budget(rng: RandomNumberGenerator, pack: Pack) -> float:
	# The tails cannot fit inside 5.68..6.68 even with different tier mixes.
	var roll := rng.randi_range(0, 999)
	if roll < 80:
		pack.density = &"sparse"
		return 4.25 + rng.randi_range(0, 1) * .25
	if roll < 170:
		pack.density = &"dense"
		var count := 7 if roll < 150 else (8 if roll < 165 else 9)
		return count + rng.randi_range(1, 2) * .25
	pack.density = &"standard"
	var value := rng.randfn(CENTER, .25)
	while absf(value - CENTER) > SPREAD:
		value = rng.randfn(CENTER, .25)
	return value


func _choose_counts(pack: Pack, solo: int) -> void:
	var scale := pow(GROWTH, _players - 1)
	pack.target = pack.base * scale
	var best := INF
	var limit := solo if _players == 1 else floori(solo * 1.45)
	# Clamp the attainable quarter points, not just the continuous draw.
	var standard := pack.density == &"standard" and (pack.ground & ~Ground.OPEN) == 0
	var lower := ceili(4. * (CENTER - SPREAD) * scale)
	var upper := floori(4. * (CENTER + SPREAD) * scale)
	# Each candidate count has just one nearest legal number of 1.25-point enemies.
	for count in range(solo, limit + 1):
		var min_high := maxi(0, lower - 4 * count) if standard else 0
		var max_high := mini(count - 1, 6)
		if standard:
			max_high = mini(max_high, upper - 4 * count)
		if min_high > max_high:
			continue
		var high := clampi(roundi(4. * (pack.target - count)), min_high, max_high)
		var points := 4 * count + high
		var score := absf(points - 4. * pack.target) + .01 * absf(count - solo * scale)
		if score < best:
			best = score
			pack.count = count
			pack.quarters = points
	assert(pack.count > 0, "No legal encounter within the threat band")


static func _split(count: int, strong: int, tight: bool, rng: RandomNumberGenerator) -> Array[int]:
	var waves := maxi(ceili(float(count) / WAVE_LIMIT), ceili(strong / 2.))
	if count == 4 and (tight or rng.randf() < .55):
		waves = 2
	if count in [6, 7, 8] and waves == 2 and rng.randf() < .06:
		waves = 3
	if count == 9 and strong < 4 and rng.randf() < .12:
		return [4, 4, 1]
	var sizes: Array[int] = []
	sizes.resize(waves)
	sizes.fill(2)
	for k in count - 2 * waves:
		var index := rng.randi_range(0, waves - 1)
		while sizes[index] == WAVE_LIMIT:
			index = (index + 1) % waves
		sizes[index] += 1
	return sizes


static func _pick(group: Array, wave: Wave, used: Dictionary, flags: int, rng: RandomNumberGenerator) -> Foe:
	var chosen: Foe
	var best := INF
	for foe: Foe in group:
		var score: float = rng.randf() + .3 * used.get(foe.id, 0)
		if flags & Ground.OPEN and foe.role == "brawler":
			score -= .45
		if flags & Ground.ICE_TRACK and foe.id == &"ice":
			score += .7
		if flags & Ground.NARROW and foe.id in RUNNERS:
			score += .45
		for prior in wave.foes:
			if prior.id == foe.id:
				score += 10. if foe.id in ALONE else 5.
		if score < best:
			best = score
			chosen = foe
	return chosen


func _for_party(base: Foe) -> Foe:
	if _players == 1:
		return base
	if not _scaled.has(base):
		var scaled: Foe = base.duplicate()
		scaled.max_hp = base.max_hp * HP[_players - 1]
		# Companions with their own bar grow with the party too. Shared bars ignore this number.
		# A fresh array: the duplicate still shares the original one.
		var mates: Array[Foe] = []
		mates.assign(base.bodies.map(_for_party))
		scaled.bodies = mates
		_scaled[base] = scaled
	return _scaled[base]
