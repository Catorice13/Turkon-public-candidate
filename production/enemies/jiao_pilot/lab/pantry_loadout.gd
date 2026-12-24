extends RefCounted

const SAUCE := "tomato_toast"
const RECIPE_BY_PATTERN := {
	'["","",""]': "plain",
	'["tomato_toast","",""]': SAUCE,
	'["","tomato_toast",""]': SAUCE,
	'["","","tomato_toast"]': SAUCE,
}
const PROFILES := [
	{"sweet":0,"sour":0,"hot":0,"bitter":0},
	{"sweet":3,"sour":3,"hot":0,"bitter":0},
	{"sweet":0,"sour":0,"hot":4,"bitter":0}
]

static func recipe_key(slots:Array)->String:
	return JSON.stringify(slots)

static func recipe_for(slots: Array) -> String:
	return RECIPE_BY_PATTERN.get(recipe_key(slots), "")

# IDs 0–5 retain the existing trial's recorded food presets.
static func food_group(tomato:bool, egg:bool, taste:Dictionary)->int:
	var sweet_sour:bool=tomato and taste.sweet>=3 and taste.sour>=3
	var spicy:bool=egg and taste.hot>=4 and taste.bitter==0
	if tomato and egg:
		if sweet_sour and spicy:return 8
		if sweet_sour:return 6
		if spicy:return 7
		return 4
	if tomato:return 5 if sweet_sour else 1
	if egg:return 3 if spicy else 2
	return 0
