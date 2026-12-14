class_name CreatureDirector
extends Node
## Decides which animals live on the island.
## Every TICK seconds: if the island changed, recompute each species' zones;
## animals standing outside every zone of their species leave; zones that
## have fewer animals than they attract on their own get a new one after a
## short, random wait (so the island "reacts" 5-20 s after a change).
## The first animal of a species is a discovery (reward + toast).

signal creature_left(species: CreatureData)
signal discovered(species: CreatureData)

const TICK := 1.0
const MAX_CREATURES := 50
const SPAWN_DELAY := Vector2(5.0, 15.0)

var eco: EcologyMap
var island: IslandState
## (Vector2) -> bool: may a ground animal stand here?
var walkable: Callable
## (Vector2i) -> bool: is this tile free land for ground animals?
var tile_free: Callable
var player: Player
## Where creature nodes go (the y-sorted entities node).
var parent: Node2D
var night := false: set = set_night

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
	for c in creatures():
		c.resting = not c.data.is_active(night)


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
	if _dirty:
		_dirty = false
		for s in _species:
			_habitats[s.id] = Habitat.find(s, eco, _land,
				Callable() if s.movement == CreatureData.Movement.AIR else tile_free)
	_send_away_homeless()
	for s in _species:
		_maybe_spawn(s)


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


func _send_away_homeless() -> void:
	var gone: Dictionary = {}
	for c in creatures():
		var h: Habitat = _habitats.get(c.data.id)
		if h == null or _nearest_zone(h, _tile_of(c.position)) < 0:
			c.leave()
			gone[c.data.id] = c.data
	for id: StringName in gone:
		creature_left.emit(gone[id])


func _maybe_spawn(s: CreatureData) -> void:
	var h: Habitat = _habitats.get(s.id)
	if h == null or h.is_empty() or not s.is_active(night) or creatures().size() >= MAX_CREATURES:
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
	spawn(s, Vector2(tile * IslandRenderer.TILE) + Vector2(8, 12))


## A zone that has fewer animals than it attracts naturally, or -1.
func _zone_needing(s: CreatureData, h: Habitat) -> int:
	var counts: Dictionary = {}
	for c in creatures():
		if c.data.id == s.id:
			var z := _nearest_zone(h, _tile_of(c.position))
			counts[z] = int(counts.get(z, 0)) + 1
	for z in h.zones.size():
		var want := mini(s.natural_per_zone, s.capacity((h.zones[z] as Array).size()))
		if int(counts.get(z, 0)) < want:
			return z
	return -1


## Puts a creature at [param at] (world px). Discovery if it's the first.
func spawn(s: CreatureData, at: Vector2, quiet: bool = false) -> Creature:
	var c := Creature.new()
	c.setup(s, at)
	c.walkable = walkable
	c.player = player
	c.pick_target = _target_picker(c)
	c.resting = not s.is_active(night)
	parent.add_child(c)
	if not quiet and not GameSession.is_discovered(s.id):
		GameSession.discover(s.id)
		GameSession.wallet.add(&"stardust", s.discover_reward)
		discovered.emit(s)
		Events.creature_discovered.emit(s.id)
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
		spawn(s, Vector2(float(x), float(y)), true)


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
