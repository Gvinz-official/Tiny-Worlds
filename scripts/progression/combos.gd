class_name Combos
extends RefCounted
## Secret biome combinations: certain things placed close together make a
## special spot ("a cherry tree and lilies by a pond = sakura pond"). Each is
## found once (a reward and an album entry) and, while it stands, adds
## Harmony and sparkles. The album shows only a riddle until it is found.

const RADIUS := 3
const POINTS := 25

## needs: object id -> how many within RADIUS tiles of the first one;
## water / sand: terrain tiles of that kind within RADIUS.
const LIST := [
	{"id": &"sakura_pond", "needs": {&"cherry_tree": 1, &"lily": 1}, "water": 4,
		"reward": [{"reward": &"stardust", "amount": 25}]},
	{"id": &"glow_glade", "needs": {&"glow_mushrooms": 1, &"stone_lantern": 1, &"mushrooms": 1},
		"reward": [{"reward": &"stardust", "amount": 30}]},
	{"id": &"bee_garden", "needs": {&"insect_hotel": 1, &"sunflower": 1, &"flowers": 2},
		"reward": [{"reward": &"leaves", "amount": 200}]},
	{"id": &"tea_corner", "needs": {&"gazebo": 1, &"bench": 1, &"tulips": 1},
		"reward": [{"reward": &"leaves", "amount": 250}]},
	{"id": &"fairy_ring", "needs": {&"mushrooms": 3, &"flowers": 1},
		"reward": [{"reward": &"stardust", "amount": 20}]},
	{"id": &"old_forest", "needs": {&"old_oak": 1, &"pine": 1, &"birch": 1, &"oak": 1},
		"reward": [{"reward": &"stardust", "amount": 30}]},
	{"id": &"seaside", "needs": {&"reeds": 1, &"rock": 1}, "sand": 4, "water": 2,
		"reward": [{"reward": &"leaves", "amount": 200}]},
	{"id": &"wishing_well", "needs": {&"well": 1, &"fountain": 1, &"statue": 1},
		"reward": [{"reward": &"diamonds", "amount": 2}]},
	{"id": &"farmstead", "needs": {&"coop": 1, &"garden_bed": 2, &"fence": 3},
		"reward": [{"reward": &"leaves", "amount": 250}]},
	{"id": &"winter_tale", "needs": {&"snowman": 1, &"festive_tree": 1, &"pine": 1},
		"reward": [{"reward": &"diamonds", "amount": 1}]},
]


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Dictionary in LIST:
		out.append(c.id)
	return out


static func get_combo(id: StringName) -> Dictionary:
	for c: Dictionary in LIST:
		if c.id == id:
			return c
	return {}


## Combos standing on the island now: id -> centre (world px).
static func active(objects: ObjectLayer, terrain: TerrainLayer) -> Dictionary:
	var found := {}
	if objects == null:
		return found
	var by_id := {}
	for o in objects.objects():
		if not by_id.has(o.id):
			by_id[o.id] = []
		by_id[o.id].append(o.cell)
	for c: Dictionary in LIST:
		var needs: Dictionary = c.needs
		var first: StringName = needs.keys()[0]
		for anchor: Vector2i in by_id.get(first, []):
			if _ok_at(c, anchor, by_id, terrain):
				found[c.id] = (Vector2(anchor) + Vector2(0.5, 0.5)) * IslandRenderer.TILE
				break
	return found


## What a combo still lacks around its best anchor: id -> how many more.
## Empty when complete; used for the spirit's riddles.
static func missing(c: Dictionary, objects: ObjectLayer, terrain: TerrainLayer) -> Dictionary:
	var by_id := {}
	for o in objects.objects():
		if not by_id.has(o.id):
			by_id[o.id] = []
		by_id[o.id].append(o.cell)
	var needs: Dictionary = c.needs
	var best := {}
	var best_n := 999
	for key: StringName in needs:
		for anchor: Vector2i in by_id.get(key, []):
			var lack := _lack_at(c, anchor, by_id, terrain)
			var n := 0
			for k: Variant in lack:
				n += int(lack[k])
			if n < best_n:
				best_n = n
				best = lack
	if best_n == 999:
		return {"_all": 1}
	return best


static func _ok_at(c: Dictionary, anchor: Vector2i, by_id: Dictionary, terrain: TerrainLayer) -> bool:
	return _lack_at(c, anchor, by_id, terrain).is_empty()


static func _lack_at(c: Dictionary, anchor: Vector2i, by_id: Dictionary, terrain: TerrainLayer) -> Dictionary:
	var lack := {}
	var needs: Dictionary = c.needs
	for id: StringName in needs:
		var n := 0
		for cell: Vector2i in by_id.get(id, []):
			if _near(cell, anchor):
				n += 1
		if n < int(needs[id]):
			lack[id] = int(needs[id]) - n
	for kind: String in ["water", "sand"]:
		if c.has(kind):
			var t := TerrainLayer.Type.WATER if kind == "water" else TerrainLayer.Type.SAND
			var n := _terrain_near(terrain, anchor, t)
			if n < int(c[kind]):
				lack[StringName(kind)] = int(c[kind]) - n
	return lack


static func _near(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) <= RADIUS and absi(a.y - b.y) <= RADIUS


static func _terrain_near(terrain: TerrainLayer, at: Vector2i, type: int) -> int:
	if terrain == null:
		return 0
	var n := 0
	for dy in range(-RADIUS, RADIUS + 1):
		for dx in range(-RADIUS, RADIUS + 1):
			if terrain.type_at(at + Vector2i(dx, dy)) == type:
				n += 1
	return n
