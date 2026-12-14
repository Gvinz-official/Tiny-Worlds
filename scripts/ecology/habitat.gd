class_name Habitat
extends RefCounted
## Finds where a species can live: connected zones of tiles that meet all of
## its requirements. Recomputed only when the island changes.

## Zone index per tile (Vector2i -> int) and the tiles of each zone.
var zone_of: Dictionary = {}
var zones: Array = []     # Array of Array[Vector2i]


## [param tile_ok]: (Vector2i) -> bool, extra per-tile rule (walkable land...).
static func find(species: CreatureData, eco: EcologyMap, land: Array[Vector2i], tile_ok: Callable) -> Habitat:
	var good := {}
	for cell in land:
		if _meets(species, eco, cell) and (not tile_ok.is_valid() or tile_ok.call(cell)):
			good[cell] = true
	var h := Habitat.new()
	for start: Vector2i in good:
		if h.zone_of.has(start):
			continue
		var zone: Array[Vector2i] = []
		var stack: Array[Vector2i] = [start]
		h.zone_of[start] = -1
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			zone.append(c)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n := c + d
				if good.has(n) and not h.zone_of.has(n):
					h.zone_of[n] = -1
					stack.append(n)
		if zone.size() >= species.min_zone_tiles:
			for c in zone:
				h.zone_of[c] = h.zones.size()
			h.zones.append(zone)
		else:
			for c in zone:
				h.zone_of[c] = -2       # seen, too small
	# Drop the bookkeeping marks so zone_of only lists real zones.
	for c: Vector2i in h.zone_of.keys():
		if int(h.zone_of[c]) < 0:
			h.zone_of.erase(c)
	return h


func zone_at(cell: Vector2i) -> int:
	return zone_of.get(cell, -1)


func is_empty() -> bool:
	return zones.is_empty()


static func _meets(species: CreatureData, eco: EcologyMap, cell: Vector2i) -> bool:
	for tag: Variant in species.requires:
		if eco.value(StringName(tag), cell) < float(species.requires[tag]) - 0.001:
			return false
	return true
