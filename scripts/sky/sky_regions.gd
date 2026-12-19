class_name SkyRegions
extends RefCounted
## The island can fly. From island level 5 the star map shows far sky
## regions; flying there costs stardust. Each region has its own sky colour,
## weather and two creatures of its own (CreatureData.region) that only come
## while the island floats there. Each island of the archipelago remembers
## where it is (save key "region").

const HOME := &""
const FLY_COST := 20

## id -> {level, sky (tint over the day colours), clouds, weather bias by
## Weather.Kind}. Order is the map order.
const LIST := [
	{"id": &"", "level": 1, "sky": Color(1, 1, 1), "clouds": Color(1, 1, 1), "bias": {}},
	{"id": &"cloud_sea", "level": 5, "sky": Color(0.92, 0.97, 1.08), "clouds": Color(1.05, 1.05, 1.08),
		"bias": {Weather.Kind.FOG: 2.5, Weather.Kind.RAIN: 1.3, Weather.Kind.STORM: 0.3}},
	{"id": &"storm_peaks", "level": 6, "sky": Color(0.82, 0.78, 0.98), "clouds": Color(0.82, 0.8, 0.95),
		"bias": {Weather.Kind.STORM: 5.0, Weather.Kind.RAIN: 2.0, Weather.Kind.CLEAR: 0.6}},
	{"id": &"aurora", "level": 7, "sky": Color(0.78, 1.02, 0.96), "clouds": Color(0.9, 1.05, 1.0),
		"bias": {Weather.Kind.SNOW: 1.5, Weather.Kind.FOG: 0.6, Weather.Kind.STORM: 0.2}},
	{"id": &"starry_night", "level": 8, "sky": Color(0.62, 0.62, 0.92), "clouds": Color(0.7, 0.72, 0.95),
		"bias": {Weather.Kind.CLEAR: 1.6, Weather.Kind.RAIN: 0.4, Weather.Kind.STORM: 0.2}},
]


static func get_region(id: StringName) -> Dictionary:
	for r: Dictionary in LIST:
		if r.id == id:
			return r
	return LIST[0]


static func name_key(id: StringName) -> StringName:
	return &"REGION_HOME" if id == HOME else StringName("REGION_" + String(id).to_upper())


static func is_valid(id: StringName) -> bool:
	for r: Dictionary in LIST:
		if r.id == id:
			return true
	return false


static func is_open(id: StringName) -> bool:
	return GameSession.unlock_level() >= int(get_region(id).level)


## Species that live only in [param id].
static func species_of(id: StringName) -> Array[CreatureData]:
	var out: Array[CreatureData] = []
	for s in Database.all_creatures():
		if s.region == id and id != HOME:
			out.append(s)
	return out


## Why the island can't fly to [param id] now (&"" = it can).
static func refusal(id: StringName, current: StringName) -> StringName:
	if id == current:
		return &"REGION_HERE"
	if not is_open(id):
		return &"REGION_LOCKED"
	if GameSession.wallet.amount(&"stardust") < FLY_COST:
		return &"REGION_NO_DUST"
	return &""
