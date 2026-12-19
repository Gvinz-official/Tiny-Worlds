class_name Harmony
extends RefCounted
## Harmony: points for variety on the island (GDD 8.1). Pure calculation,
## recomputed every couple of seconds by ProgressionDirector.
##   species  - each species living on the island right now
##   rare     - each rare colouring living on the island right now
##   biomes   - woods, meadow, flower garden, hamlet (from the ecology map,
##              enough tiles at strength) and pond (water tiles)
##   variety  - each kind of catalog object: the first copy counts most,
##              every next one less (VARIETY_DECAY), so ten equal beds add
##              little and new kinds always pay
##   paths    - each kind of path used
## It may go down when things are removed; the island level never does.

const SPECIES_POINTS := 20
## A legendary species counts this much instead.
const LEGENDARY_POINTS := 50
const RARE_POINTS := 10
const BIOME_POINTS := 15
const PATH_POINTS := 5
const VARIETY_FIRST := 6.0
const VARIETY_DECAY := 0.5
## Biome -> [ecology tag, strength, tiles needed]. The pond is counted apart.
const BIOMES := {
	&"woods": [&"forest", 2.0, 6],
	&"meadow": [&"meadow", 1.5, 6],
	&"garden": [&"flowers", 2.0, 6],
	&"hamlet": [&"home", 1.0, 6],
	&"beach": [&"sand", 1.0, 6],
}
const POND_TILES := 4
const BIOME_ORDER: Array[StringName] = [&"woods", &"meadow", &"garden", &"pond", &"hamlet", &"beach"]
const PATH_TYPES: Array[int] = [TerrainLayer.Type.PATH_DIRT, TerrainLayer.Type.PATH_STONE, TerrainLayer.Type.PATH_WOOD]


## Points for [param copies] of one kind of object.
static func variety_points(copies: int) -> float:
	if copies <= 0:
		return 0.0
	return VARIETY_FIRST * (1.0 - pow(VARIETY_DECAY, copies)) / (1.0 - VARIETY_DECAY)


## Full breakdown: {"total", "species", "rare", "biomes", "variety", "paths",
## "biome_list": Array[StringName]} (all ints but the list).
static func compute(objects: ObjectLayer, terrain: TerrainLayer, eco: EcologyMap,
		creatures: Array[Creature], land: Array[Vector2i], lookup: Callable) -> Dictionary:
	var species := {}
	var rares := {}
	for c in creatures:
		species[c.data.id] = LEGENDARY_POINTS if c.data.legendary else SPECIES_POINTS
		if c.rare:
			rares[c.data.id] = true
	var copies := {}
	for o in objects.objects():
		var def := lookup.call(o.id) as PlaceableData
		if def and def.is_catalog_item():
			copies[o.id] = int(copies.get(o.id, 0)) + 1
	var variety := 0.0
	for id: StringName in copies:
		variety += variety_points(copies[id])
	var biome_list := biomes_present(eco, terrain, land)
	var path_kinds := {}
	var cells := terrain.cells()
	for cell: Vector2i in cells:
		if cells[cell] in PATH_TYPES:
			path_kinds[cells[cell]] = true
	var parts := {
		"species": _sum(species.values()),
		"rare": rares.size() * RARE_POINTS,
		"biomes": biome_list.size() * BIOME_POINTS,
		"variety": roundi(variety),
		"paths": path_kinds.size() * PATH_POINTS,
		"combos": 0,
	}
	var combo_spots := Combos.active(objects, terrain)
	parts["combos"] = combo_spots.size() * Combos.POINTS
	var total := 0
	for k: String in parts:
		total += int(parts[k])
	parts["total"] = total
	parts["biome_list"] = biome_list
	parts["combo_spots"] = combo_spots
	return parts


static func biomes_present(eco: EcologyMap, terrain: TerrainLayer, land: Array[Vector2i]) -> Array[StringName]:
	var counts := {}
	for tile in land:
		for b: StringName in BIOMES:
			var rule: Array = BIOMES[b]
			if eco.value(rule[0], tile) >= float(rule[1]) - 0.001:
				counts[b] = int(counts.get(b, 0)) + 1
	var water := 0
	var cells := terrain.cells()
	for cell: Vector2i in cells:
		if cells[cell] == TerrainLayer.Type.WATER:
			water += 1
	var result: Array[StringName] = []
	for b in BIOME_ORDER:
		if b == &"pond":
			if water >= POND_TILES:
				result.append(b)
		elif int(counts.get(b, 0)) >= int(BIOMES[b][2]):
			result.append(b)
	return result


static func _sum(values: Array) -> int:
	var total := 0
	for v: Variant in values:
		total += int(v)
	return total
