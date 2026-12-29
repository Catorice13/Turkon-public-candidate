extends RefCounted
## Trial packs, not final balance. Only replace ordinary fights on the new sheet.
const Blueprint = preload("res://floors/floor_blueprint.gd")
const Encounter = preload("res://floors/data/encounter_def.gd")
const Wave = preload("res://floors/data/wave_def.gd")
const BUN = preload("res://combat/content/bun.tres")
const JIAO = preload("res://combat/content/jiao.tres")
const SOY = preload("res://combat/content/soy.tres")
const STICK = preload("res://combat/content/stick.tres")
const MILK = preload("res://combat/content/milk.tres")
const CHOCOLATE = preload("res://combat/content/chocolate.tres")
const ICE = preload("res://combat/content/ice.tres")
const TEA = preload("res://combat/content/tea.tres")
const LASAGNA = preload("res://combat/content/lasagna.tres")
const PACKS := {
	&"morning": [
		[[BUN, SOY], [STICK, JIAO]],
		[[BUN, BUN, MILK]],
		[[JIAO, BUN], [STICK, SOY]],
		[[STICK, BUN], [MILK, JIAO]],
	],
	&"mall": [
		[[CHOCOLATE, TEA], [ICE]],
		[[ICE, CHOCOLATE], [TEA]],
		[[TEA], [LASAGNA]],
		[[CHOCOLATE], [ICE, TEA]],
	],
}


static func populate(sheet: Blueprint, themes: Array[StringName]) -> void:
	# Independent of combat RNG and of which exits the player visits first.
	var drawn := [0, 0]
	for room in sheet.plan.rooms:
		if room.kind != Blueprint.Plan.Kind.FIGHT:
			continue
		var theme := themes[room.plot]
		if not PACKS.has(theme):
			continue
		var choices: Array = PACKS[theme]
		var start := hash([sheet.plan.seed_used, theme, "packs"])
		var index := posmod(start + drawn[room.plot], choices.size())
		drawn[room.plot] += 1
		var pack := Encounter.new()
		for row: Array in choices[index]:
			var wave := Wave.new()
			wave.foes.assign(row)
			pack.waves.append(wave)
		sheet.fittings[room.index].encounter = pack
