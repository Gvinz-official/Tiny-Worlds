class_name CharacterAppearance
extends RefCounted
## What the player character looks like. Pure data; saved with the game.
## Style ids must match the sheets made by tools/art/gen_character.py.

const GENDERS: Array[String] = ["f", "m"]
const HAIR_STYLES: Array[String] = ["short", "spiky", "bob", "long", "ponytail", "curly"]
const OUTFIT_STYLES: Array[String] = ["tunic", "dress", "overalls", "hoodie"]
## Hats are cosmetics: worn only once owned (see GameSession.owns_hat).
const HATS: Array[String] = ["straw", "flower_crown", "beanie", "bow", "wizard", "dev_cap"]

var gender := "f"
var skin := "peach"
var hair_style := "long"
var hair_color := "ginger"
var outfit_style := "dress"
var outfit_color := "rose"
## "" = bare head.
var hat := ""


static func random(rng: RandomNumberGenerator) -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.gender = GENDERS[rng.randi() % GENDERS.size()]
	a.skin = _pick(rng, ramp_names("skin"))
	a.hair_style = _pick(rng, HAIR_STYLES)
	a.hair_color = _pick(rng, ramp_names("hair"))
	a.outfit_style = _pick(rng, OUTFIT_STYLES)
	a.outfit_color = _pick(rng, ramp_names("outfit"))
	return a


static func ramp_names(group: String) -> Array[String]:
	var names: Array[String] = []
	var ramps: Dictionary = Palette.RAMPS[group]
	for key: String in ramps:
		names.append(key)
	return names


## Four colours [highlight, base, shade, deep] for "skin", "hair" or "outfit".
func ramp(group: String) -> Array:
	var ramps: Dictionary = Palette.RAMPS[group]
	match group:
		"skin":
			return ramps[skin]
		"hair":
			return ramps[hair_color]
		_:
			return ramps[outfit_color]


func to_dict() -> Dictionary:
	return {
		"gender": gender, "skin": skin,
		"hair_style": hair_style, "hair_color": hair_color,
		"outfit_style": outfit_style, "outfit_color": outfit_color, "hat": hat,
	}


## Restores from [method to_dict]. Unknown or invalid values keep defaults,
## so an old or damaged save never produces an invisible character.
static func from_dict(data: Dictionary) -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.gender = _valid(data.get("gender"), GENDERS, a.gender)
	a.skin = _valid(data.get("skin"), ramp_names("skin"), a.skin)
	a.hair_style = _valid(data.get("hair_style"), HAIR_STYLES, a.hair_style)
	a.hair_color = _valid(data.get("hair_color"), ramp_names("hair"), a.hair_color)
	a.outfit_style = _valid(data.get("outfit_style"), OUTFIT_STYLES, a.outfit_style)
	a.outfit_color = _valid(data.get("outfit_color"), ramp_names("outfit"), a.outfit_color)
	a.hat = _valid(data.get("hat"), HATS, "")
	return a


func duplicate_look() -> CharacterAppearance:
	return from_dict(to_dict())


static func _valid(value: Variant, allowed: Array[String], fallback: String) -> String:
	if value is String and allowed.has(value):
		return value
	return fallback


static func _pick(rng: RandomNumberGenerator, options: Array[String]) -> String:
	return options[rng.randi() % options.size()]
