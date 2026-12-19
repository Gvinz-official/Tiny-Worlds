class_name CreatureDirector
extends Node
## Decides which animals live on the island.
## Every TICK seconds: if the island changed, recompute each species' zones;
## animals standing outside every zone of their species leave; zones that
## have fewer animals than they attract on their own get a new one after a
## short, random wait (so the island "reacts" 5-20 s after a change).
## The first animal of a species is a discovery (reward + toast); so is the
## first meeting with its rare colouring. Animals whose home is gone go into
## the bag (GameSession.box) instead of vanishing.

signal creature_boxed(species: CreatureData, rare: bool)
signal discovered(species: CreatureData)
signal rare_discovered(species: CreatureData)

## Can an animal be called (lure) or let out (from the bag) at a tile?
enum Place { OK, NO_HOME, FULL }

const TICK := 1.0
## Homes: how far (tiles) they reach, how much faster a housed animal makes
## its product and how many more animals a zone with a home holds.
const HOME_RADIUS := 5
const HOME_PRODUCT := 1.5
const HOME_EXTRA := 2
const MAX_CREATURES := 50
const SPAWN_DELAY := Vector2(5.0, 15.0)
## How far (tiles) a flier looks for a flower or bush to sleep on.
const ROOST_REACH := 6

var eco: EcologyMap
var island: IslandState
## (Vector2) -> bool: may a ground animal stand here?
var walkable: Callable
## (Vector2i) -> bool: is this tile free land for ground animals?
var tile_free: Callable
## (Vector2) -> bool / (Vector2i) -> bool: water for swimmers (ducks, fish).
var swimmable: Callable
var tile_water: Callable
var player: Player
## Placed objects and their definitions: fliers sleep on them.
var objects: ObjectLayer
var def_lookup: Callable
## Where creature nodes go (the y-sorted entities node).
var parent: Node2D
var night := false: set = set_night
## Rain brings out snails and frogs; fog lets night animals out by day;
## a rainbow makes rare colourings likelier.
var weather: Weather
## The sky region the island floats in (SkyRegions id; &"" = home sky).
var region: StringName = &""
const RAIN_LOVERS: Array[StringName] = [&"snail", &"frog", &"duck", &"turtle"]

var _species: Array[CreatureData] = []
var _habitats: Dictionary = {}      # species id -> Habitat
var _spawn_at: Dictionary = {}      # species id -> seconds until next spawn (-1 = not planned)
var _land: Array[Vector2i] = []
var _dirty := true
var _tick := 0.0
var _rng := RandomNumberGenerator.new()


func setup(map: EcologyMap, state: IslandState, species: Array[CreatureData], into: Node2D) -> void:
	eco = map
	island = state
	_species = species
	parent = into
	_rng.randomize()
	eco.changed.connect(mark_dirty)
	GameSession.level_reached.connect(func(_l: LevelData) -> void: mark_dirty())
	refresh_land()


func mark_dirty() -> void:
	_dirty = true


## Call after the island grew.
func refresh_land() -> void:
	_land.clear()
	var size := island.size_in_tiles()
	for y in size.y:
		for x in size.x:
			if island.is_land(Vector2i(x, y)):
				_land.append(Vector2i(x, y))
	_dirty = true


func set_night(value: bool) -> void:
	night = value
	refresh_activity()


## Wakes or rests every animal for the current time of day and weather.
func refresh_activity() -> void:
	for c in creatures():
		c.resting = not active_now(c.data)


func _process(delta: float) -> void:
	_tick -= delta
	for id: StringName in _spawn_at:
		if float(_spawn_at[id]) > 0.0:
			# Stop at 0: below 0 means "nothing planned".
			_spawn_at[id] = maxf(0.0, float(_spawn_at[id]) - delta)
	if _tick > 0.0:
		return
	_tick = TICK
	step()


## One decision round (public for tests).
func step() -> void:
	_refresh_habitats()
	_box_homeless()
	_check_roosts()
	for c in creatures():
		c.housed = c.data.home != &"" and home_near(c.data.home, _tile_of(c.position)) != null
		c.grow_product(TICK * (HOME_PRODUCT if c.housed else 1.0))
	for s in _species:
		_maybe_spawn(s)


## Recomputes zones if the island changed since the last time.
func _refresh_habitats() -> void:
	if not _dirty:
		return
	_dirty = false
	for s in _species:
		if GameSession.unlock_level() < s.min_level or (s.region != &"" and s.region != region):
			_habitats[s.id] = Habitat.new()       # not yet, or not in this sky
			continue
		_habitats[s.id] = Habitat.find(s, eco, _land, _tile_rule(s))


## Extra per-tile rule of a species' zone by how it moves.
func _tile_rule(s: CreatureData) -> Callable:
	match s.movement:
		CreatureData.Movement.AIR:
			return Callable()
		CreatureData.Movement.SWIM:
			return tile_water
	return tile_free


func _move_rule(s: CreatureData) -> Callable:
	match s.movement:
		CreatureData.Movement.AIR:
			return Callable()
		CreatureData.Movement.SWIM:
			return swimmable
	return walkable


## Land tiles of the island (refreshed when it grows).
func land() -> Array[Vector2i]:
	return _land


func habitat(species_id: StringName) -> Habitat:
	return _habitats.get(species_id)


func creatures() -> Array[Creature]:
	var result: Array[Creature] = []
	if parent == null:
		return result
	for child in parent.get_children():
		if child is Creature and not (child as Creature).is_leaving():
			result.append(child)
	return result


func count_of(species_id: StringName) -> int:
	var n := 0
	for c in creatures():
		if c.data.id == species_id:
			n += 1
	return n


## The creature under [param world_pos] (visible ones only), or null.
func pick(world_pos: Vector2) -> Creature:
	var best: Creature = null
	var best_d := 9.0
	for c in creatures():
		if c.is_hidden():
			continue
		var d := c.body_center().distance_to(world_pos)
		if d < best_d:
			best = c
			best_d = d
	return best


func _box_homeless() -> void:
	for c in creatures():
		var h: Habitat = _habitats.get(c.data.id)
		if h == null or _nearest_zone(h, _tile_of(c.position)) < 0:
			c.leave()
			GameSession.box(c.data.id, c.rare)
			creature_boxed.emit(c.data, c.rare)


## Whether one more [param s] fits at [param tile]: its zone must be there
## (or within a tile) with room below capacity, counting [param extra]
## arrivals already on their way. Result: {"place": Place, "zone": int,
## "missing": [{"tag", "have", "need"}]} (missing only for NO_HOME).
func check_place(s: CreatureData, tile: Vector2i, extra: int = 0) -> Dictionary:
	_refresh_habitats()
	var h: Habitat = _habitats.get(s.id)
	var zone := _nearest_zone(h, tile, 1) if h else -1
	if zone < 0:
		return {"place": Place.NO_HOME, "zone": -1, "missing": missing_at(s, tile)}
	var cap := zone_capacity(s, h, zone)
	if count_in_zone(s, zone) + extra >= cap:
		return {"place": Place.FULL, "zone": zone, "missing": []}
	return {"place": Place.OK, "zone": zone, "missing": []}


## Tags whose strength at [param tile] is below what [param s] needs
## (a too-young island shows as the tag "level").
func missing_at(s: CreatureData, tile: Vector2i) -> Array:
	var result: Array = []
	if GameSession.unlock_level() < s.min_level:
		result.append({"tag": &"level", "have": float(GameSession.unlock_level()), "need": float(s.min_level)})
	if s.region != &"" and s.region != region:
		result.append({"tag": &"region", "have": 0.0, "need": 1.0})
	for tag: Variant in s.requires:
		var need := float(s.requires[tag])
		var have := eco.value(StringName(tag), tile)
		if have < need - 0.001:
			result.append({"tag": StringName(tag), "have": have, "need": need})
	return result


## Animals of [param s] living in zone [param zone].
func count_in_zone(s: CreatureData, zone: int) -> int:
	var h: Habitat = _habitats.get(s.id)
	if h == null:
		return 0
	var n := 0
	for c in creatures():
		if c.data == s and _nearest_zone(h, _tile_of(c.position)) == zone:
			n += 1
	return n


## A free tile of [param s]'s zone nearest to [param tile] (world px of a
## spot to stand on), for lures and animals let out of the bag.
func spot_near(s: CreatureData, tile: Vector2i) -> Vector2:
	var h: Habitat = _habitats.get(s.id)
	var zone := _nearest_zone(h, tile, 1) if h else -1
	if zone < 0:
		return Vector2(tile * IslandRenderer.TILE) + Vector2(8, 12)
	var best: Vector2i = h.zones[zone][0]
	for t: Vector2i in h.zones[zone]:
		if (t - tile).length_squared() < (best - tile).length_squared():
			best = t
	return Vector2(best * IslandRenderer.TILE) + Vector2(8, 12)


## Rolls the rare colouring for one arrival (lures raise the chance).
func roll_rare(s: CreatureData, lured: bool) -> bool:
	if s.rare_texture == null:
		return false
	var chance := s.rare_chance * (CreatureData.LURE_RARE_MULTIPLIER if lured else 1.0)
	if weather and weather.has_rainbow():
		chance *= Weather.RAINBOW_RARE
	return _rng.randf() < chance


func _maybe_spawn(s: CreatureData) -> void:
	var h: Habitat = _habitats.get(s.id)
	# A full island still lets in a species it doesn't have yet: the cap keeps
	# the crowd down, it must never block a discovery.
	var full := creatures().size() >= MAX_CREATURES and count_of(s.id) > 0
	if h == null or h.is_empty() or not active_now(s) or full:
		_spawn_at[s.id] = -1.0
		return
	var zone := _zone_needing(s, h)
	if zone < 0:
		_spawn_at[s.id] = -1.0
		return
	if float(_spawn_at.get(s.id, -1.0)) < 0.0:
		_spawn_at[s.id] = _rng.randf_range(SPAWN_DELAY.x, SPAWN_DELAY.y)
		return
	if float(_spawn_at[s.id]) > 0.0:
		return
	_spawn_at[s.id] = -1.0
	var tiles: Array = h.zones[zone]
	var tile: Vector2i = tiles[_rng.randi() % tiles.size()]
	spawn(s, Vector2(tile * IslandRenderer.TILE) + Vector2(8, 12), false, roll_rare(s, false))


## Whether [param s] may come out now (fog lets night animals out by day).
func active_now(s: CreatureData) -> bool:
	if s.is_active(night):
		return true
	return weather != null and weather.kind == Weather.Kind.FOG and s.activity == CreatureData.Activity.NIGHT


## A zone that has fewer animals than it attracts naturally, or -1.
func _zone_needing(s: CreatureData, h: Habitat) -> int:
	var counts: Dictionary = {}
	for c in creatures():
		if c.data.id == s.id:
			var z := _nearest_zone(h, _tile_of(c.position))
			counts[z] = int(counts.get(z, 0)) + 1
	for z in h.zones.size():
		var housed := 1 if _zone_has_home(s, h.zones[z]) else 0
		var wet := 1 if weather and weather.is_wet() and RAIN_LOVERS.has(s.id) else 0
		var want := mini(s.natural_per_zone + housed + wet, zone_capacity(s, h, z))
		if int(counts.get(z, 0)) < want:
			return z
	return -1


## The nearest home of kind [param home_id] within HOME_RADIUS of [param tile].
func home_near(home_id: StringName, tile: Vector2i) -> PlacedObject:
	if objects == null or home_id == &"":
		return null
	var best: PlacedObject = null
	var best_d := HOME_RADIUS + 1
	for o in objects.objects():
		if o.id != home_id:
			continue
		var d := maxi(absi(o.cell.x - tile.x), absi(o.cell.y - tile.y))
		if d < best_d:
			best_d = d
			best = o
	return best


## Animals of the species housed by the home [param home] (within reach).
func residents_of(home: PlacedObject) -> Array[Creature]:
	var out: Array[Creature] = []
	for c in creatures():
		if c.data.home == home.id:
			var t := _tile_of(c.position)
			if maxi(absi(home.cell.x - t.x), absi(home.cell.y - t.y)) <= HOME_RADIUS:
				out.append(c)
	return out


func zone_capacity(s: CreatureData, h: Habitat, zone: int) -> int:
	var tiles: Array = h.zones[zone]
	return s.capacity(tiles.size()) + (HOME_EXTRA if _zone_has_home(s, tiles) else 0)


func _zone_has_home(s: CreatureData, tiles: Array) -> bool:
	if s.home == &"" or objects == null:
		return false
	for o in objects.objects():
		if o.id != s.home:
			continue
		for t: Vector2i in tiles:
			if maxi(absi(o.cell.x - t.x), absi(o.cell.y - t.y)) <= HOME_RADIUS:
				return true
	return false


## Puts a creature at [param at] (world px). Discovery if it's the first.
func spawn(s: CreatureData, at: Vector2, quiet: bool = false, rare: bool = false) -> Creature:
	var c := Creature.new()
	c.setup(s, at, rare)
	c.walkable = _move_rule(s)
	c.player = player
	c.pick_target = _target_picker(c)
	c.pick_roost = _roost_picker(c)
	c.resting = not active_now(s)
	parent.add_child(c)
	if not quiet and not GameSession.is_discovered(s.id):
		GameSession.discover(s.id)
		GameSession.wallet.add(&"stardust", s.discover_reward)
		discovered.emit(s)
		Events.creature_discovered.emit(s.id)
	if not quiet and c.rare and GameSession.find_rare(s.id):
		GameSession.wallet.add(&"stardust", s.rare_reward)
		rare_discovered.emit(s)
	return c


func _target_picker(c: Creature) -> Callable:
	return func() -> Vector2:
		var h: Habitat = _habitats.get(c.data.id)
		var here := _tile_of(c.position)
		var zone := _nearest_zone(h, here) if h else -1
		if zone < 0:
			return c.position
		var tiles: Array = h.zones[zone]
		# Prefer short trips: try a few tiles and take the closest.
		var best: Vector2i = tiles[_rng.randi() % tiles.size()]
		for i in 2:
			var t: Vector2i = tiles[_rng.randi() % tiles.size()]
			if (t - here).length_squared() < (best - here).length_squared():
				best = t
		var jitter := Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-3, 3))
		return Vector2(best * IslandRenderer.TILE) + Vector2(8, 10) + jitter


## Perch for a flier going to sleep: the nearest object within ROOST_REACH
## that carries one of the tags its species needs (bees and butterflies:
## flowers) and has no other sleeper. Returns x, y = ground point just in
## front of the object (so the sleeper is drawn over it), z = how high up
## the object's top is. Vector3.INF if there is none.
func _roost_picker(c: Creature) -> Callable:
	return func() -> Vector3:
		c.roost_uid = 0
		if objects == null or not def_lookup.is_valid():
			return Vector3.INF
		var taken := {}
		for other in creatures():
			if other != c and other.roost_uid != 0:
				taken[other.roost_uid] = true
		var here := _tile_of(c.position)
		var best_uid := 0
		var best_d := INF
		var best_def: PlaceableData = null
		var best_obj: PlacedObject = null
		for dy in range(-ROOST_REACH, ROOST_REACH + 1):
			for dx in range(-ROOST_REACH, ROOST_REACH + 1):
				var uid := objects.uid_at(here + Vector2i(dx, dy))
				if uid == 0 or taken.has(uid):
					continue
				var d := float(dx * dx + dy * dy)
				if d >= best_d:
					continue
				var obj := objects.get_object(uid)
				var def := def_lookup.call(obj.id) as PlaceableData
				if def and _is_perch_for(def, c.data):
					best_uid = uid
					best_d = d
					best_def = def
					best_obj = obj
		if best_uid == 0:
			return Vector3.INF
		c.roost_uid = best_uid
		var anchor := ObjectsView.anchor_of(best_def, best_obj.cell, best_obj.rotation)
		var x := anchor.x + _rng.randf_range(-3.0, 3.0)
		# Settle a little below the very top, in among the leaves / petals.
		var h := maxf(2.0, best_def.visible_height() - 5.0)
		return Vector3(roundf(x), anchor.y + 1.0, h)


static func _is_perch_for(def: PlaceableData, species: CreatureData) -> bool:
	for tag: Variant in species.requires:
		if def.eco_tags.has(tag):
			return true
	return false


## A sleeper whose perch was removed settles on the ground.
func _check_roosts() -> void:
	if objects == null:
		return
	for c in creatures():
		if c.roost_uid != 0 and objects.get_object(c.roost_uid) == null:
			c.lose_roost()


func to_array() -> Array:
	var result: Array = []
	for c in creatures():
		result.append(c.to_dict())
	return result


## Restores saved animals (no discovery rewards). Unknown species skipped.
func load_array(data: Array) -> void:
	for e: Variant in data:
		if not e is Dictionary:
			continue
		var d: Dictionary = e
		var s := _find(StringName(str(d.get("id", ""))))
		var x: Variant = d.get("x")
		var y: Variant = d.get("y")
		if s == null or not (x is float or x is int) or not (y is float or y is int):
			continue
		var c := spawn(s, Vector2(float(x), float(y)), true, d.get("rare", false) == true)
		var nick: Variant = d.get("name")
		if nick is String:
			c.nickname = Creature.clean_name(nick)
		var p: Variant = d.get("product")
		if (p is float or p is int) and s.product != &"":
			c.product_left = clampf(float(p), 0.0, s.product_seconds)


func _find(id: StringName) -> CreatureData:
	for s in _species:
		if s.id == id:
			return s
	return null


## Zone at [param tile] or within a few tiles of it (animals wander, flee and
## cut corners, so being just outside the zone doesn't count as homeless).
static func _nearest_zone(h: Habitat, tile: Vector2i, reach: int = 3) -> int:
	var z := h.zone_at(tile)
	if z >= 0:
		return z
	for r in range(1, reach + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r:
					z = h.zone_at(tile + Vector2i(dx, dy))
					if z >= 0:
						return z
	return -1


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))
