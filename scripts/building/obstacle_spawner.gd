class_name ObstacleSpawner
extends RefCounted
## Scatters obstacles over a plot when it becomes land. Deterministic: the
## same island seed and plot always give the same obstacles, so a fresh
## island looks the same on every machine (and saves stay small later).

## Share of a plot's land tiles that get an obstacle.
const DENSITY := 0.08
const ATTEMPTS_PER_OBSTACLE := 6


## Adds obstacles on [param plot]. Tiles in [param keep_clear] stay free
## (the start area around the player). Returns how many were placed.
static func populate_plot(layer: ObjectLayer, obstacles: Array[ObstacleData], plot: Vector2i,
		keep_clear: Rect2i = Rect2i()) -> int:
	if obstacles.is_empty():
		return 0
	var state := layer.island
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([state.island_seed, plot.x, plot.y, "obstacles"])
	var first := plot * IslandState.PLOT_SIZE
	var land_tiles: Array[Vector2i] = []
	for y in IslandState.PLOT_SIZE:
		for x in IslandState.PLOT_SIZE:
			var cell := first + Vector2i(x, y)
			if state.is_land(cell) and not keep_clear.has_point(cell):
				land_tiles.append(cell)
	var wanted := roundi(land_tiles.size() * DENSITY)
	var total_weight := 0.0
	for o in obstacles:
		total_weight += o.spawn_weight
	var placed := 0
	for i in wanted * ATTEMPTS_PER_OBSTACLE:
		if placed >= wanted or land_tiles.is_empty():
			break
		var def := _pick(obstacles, total_weight, rng)
		var cell := land_tiles[rng.randi() % land_tiles.size()]
		if not _fits(def, cell, keep_clear) or layer.check(def, cell, 0) != ObjectLayer.Result.OK:
			continue
		var obj := PlacedObject.create(layer.next_uid(), def.id, cell, 0, rng.randi() % def.frames)
		if layer.add(obj) == ObjectLayer.Result.OK:
			placed += 1
	return placed


static func _fits(def: ObstacleData, cell: Vector2i, keep_clear: Rect2i) -> bool:
	for c in ObjectLayer.cells_for(def, cell, 0):
		if keep_clear.has_point(c):
			return false
	return true


static func _pick(obstacles: Array[ObstacleData], total_weight: float, rng: RandomNumberGenerator) -> ObstacleData:
	var roll := rng.randf() * total_weight
	for o in obstacles:
		roll -= o.spawn_weight
		if roll <= 0.0:
			return o
	return obstacles.back()
