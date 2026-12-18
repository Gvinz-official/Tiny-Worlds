class_name IslandSave
extends RefCounted
## Converts the running island to save data and back. The format of the
## "data" part of a save file (format_version 1):
##   island   IslandState.to_dict()
##   terrain  TerrainLayer.to_array()
##   objects  ObjectLayer.to_array() (obstacles included)
##   player   {appearance, x, y, facing}
##   time     {day, seconds}
##   playtime seconds played
##   session  GameSession.to_dict(): wallet and bag
##   harvest  HarvestTracker.to_dict(): seconds until each plant is ripe
##   summary  what the slot menu shows, without loading the whole island

## Everything the island needs to be rebuilt later.
static func collect(state: IslandState, terrain: TerrainLayer, objects: ObjectLayer,
		player: Player, cycle: DayNightCycle, playtime: float, extra: Dictionary = {}) -> Dictionary:
	var data := {
		"island": state.to_dict(),
		"terrain": terrain.to_array(),
		"objects": objects.to_array(),
		"player": {
			"appearance": player.appearance.to_dict(),
			"x": player.position.x,
			"y": player.position.y,
			"facing": int(player.facing),
		},
		"time": {"day": cycle.day, "seconds": cycle.time_seconds},
		"playtime": playtime,
		"summary": {
			"day": cycle.day,
			"objects": objects.count(),
			"plots": state.unlocked_plots().size(),
			"playtime": playtime,
			"leaves": int(extra.get("session", {}).get("wallet", {}).get("leaves", 0)),
			"name": str(extra.get("session", {}).get("island_name", "")),
		},
	}
	data.merge(extra)
	return data


## The island shape from save data, or null for a new game / unusable data.
static func island_from(data: Dictionary) -> IslandState:
	var island: Variant = data.get("island")
	return IslandState.from_dict(island) if island is Dictionary else null


static func array_of(data: Dictionary, key: String) -> Array:
	var v: Variant = data.get(key)
	return v if v is Array else []


static func dict_of(data: Dictionary, key: String) -> Dictionary:
	var v: Variant = data.get(key)
	return v if v is Dictionary else {}


static func number_of(data: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = data.get(key)
	return float(v) if (v is int or v is float) else fallback
