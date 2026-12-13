class_name IslandState
extends RefCounted
## Pure data: the island's shape. No nodes, no rendering.
##
## The island is a grid of square plots (PLOT_SIZE tiles each). Unlocked plots
## are land; the outer border of the unlocked area is eroded with deterministic
## noise so the coast looks organic. Unlocking plots only ever adds land.

const PLOT_SIZE := 8
const PLOT_GRID := Vector2i(8, 8)          # max island = 64x64 tiles
const START_PLOTS := Rect2i(2, 2, 3, 3)    # 24x24 tiles to begin with

## How many tiles the coast may bite into an open plot edge.
const MAX_COAST_EROSION := 2
## Wavelength of the coastline noise, in tiles.
const COAST_WAVELENGTH := 3.5
## Convex plot corners are cut diagonally up to this many tiles.
const CORNER_CUT := 2

var island_seed: int = 0
var _unlocked: Dictionary = {}   # Vector2i -> true


static func create_new(new_seed: int) -> IslandState:
	var state := IslandState.new()
	state.island_seed = new_seed
	for y in range(START_PLOTS.position.y, START_PLOTS.end.y):
		for x in range(START_PLOTS.position.x, START_PLOTS.end.x):
			state._unlocked[Vector2i(x, y)] = true
	return state


func size_in_tiles() -> Vector2i:
	return PLOT_GRID * PLOT_SIZE


func is_plot_unlocked(plot: Vector2i) -> bool:
	return _unlocked.has(plot)


func is_plot_in_grid(plot: Vector2i) -> bool:
	return plot.x >= 0 and plot.y >= 0 and plot.x < PLOT_GRID.x and plot.y < PLOT_GRID.y


## Unlocks [param plot]. Returns false if outside the grid or already open.
func unlock_plot(plot: Vector2i) -> bool:
	if not is_plot_in_grid(plot) or is_plot_unlocked(plot):
		return false
	_unlocked[plot] = true
	return true


func unlocked_plots() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for p: Vector2i in _unlocked:
		result.append(p)
	return result


## Locked plots that share an edge with the unlocked area.
func expandable_plots() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for p: Vector2i in _unlocked:
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := p + d
			if is_plot_in_grid(n) and not is_plot_unlocked(n) and n not in result:
				result.append(n)
	return result


static func plot_of(tile: Vector2i) -> Vector2i:
	return Vector2i(floori(tile.x / float(PLOT_SIZE)), floori(tile.y / float(PLOT_SIZE)))


## True if [param tile] is solid ground the player can use.
func is_land(tile: Vector2i) -> bool:
	var plot := plot_of(tile)
	if not is_plot_unlocked(plot):
		return false
	var local := tile - plot * PLOT_SIZE
	var last := PLOT_SIZE - 1
	var open_left := not is_plot_unlocked(plot + Vector2i.LEFT)
	var open_right := not is_plot_unlocked(plot + Vector2i.RIGHT)
	var open_up := not is_plot_unlocked(plot + Vector2i.UP)
	var open_down := not is_plot_unlocked(plot + Vector2i.DOWN)

	# Round convex corners of the coastline.
	if open_left and open_up and local.x + local.y <= CORNER_CUT:
		return false
	if open_right and open_up and (last - local.x) + local.y <= CORNER_CUT:
		return false
	if open_left and open_down and local.x + (last - local.y) <= CORNER_CUT:
		return false
	if open_right and open_down and (last - local.x) + (last - local.y) <= CORNER_CUT:
		return false

	# Wavy coastline: each open side eats 0..MAX_COAST_EROSION tiles, following
	# smooth noise along the edge so bays and capes flow across plots.
	if open_left and local.x < _coast_depth(tile.y, 1):
		return false
	if open_right and last - local.x < _coast_depth(tile.y, 2):
		return false
	if open_up and local.y < _coast_depth(tile.x, 3):
		return false
	if open_down and last - local.y < _coast_depth(tile.x, 4):
		return false
	return true


## Bounding rectangle (in tiles) of all unlocked plots.
func land_rect() -> Rect2i:
	var rect := Rect2i()
	var first := true
	for p: Vector2i in _unlocked:
		var r := Rect2i(p * PLOT_SIZE, Vector2i(PLOT_SIZE, PLOT_SIZE))
		rect = r if first else rect.merge(r)
		first = false
	return rect


func count_land_tiles() -> int:
	var n := 0
	var rect := land_rect()
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if is_land(Vector2i(x, y)):
				n += 1
	return n


## Erosion depth (0..MAX_COAST_EROSION) at position [param coord] along a
## coast running on [param side]. Smooth 1D value noise.
func _coast_depth(coord: int, side: int) -> int:
	var p := coord / COAST_WAVELENGTH
	var i := floori(p)
	var f := p - i
	f = f * f * (3.0 - 2.0 * f)
	var a := float(hash_tile(i, side, island_seed) & 0xFFFF) / 65536.0
	var b := float(hash_tile(i + 1, side, island_seed) & 0xFFFF) / 65536.0
	var v := lerpf(a, b, f)
	if v < 0.4:
		return 0
	if v < 0.78:
		return 1
	return MAX_COAST_EROSION


static func hash_tile(x: int, y: int, s: int) -> int:
	var h := x * 374761393 + y * 668265263 + s * 1442695041
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


func to_dict() -> Dictionary:
	var plots: Array = []
	for p: Vector2i in _unlocked:
		plots.append([p.x, p.y])
	plots.sort()
	return {"seed": island_seed, "plots": plots}


## Restores from [method to_dict] output. Invalid entries are skipped;
## returns null if the data is unusable.
static func from_dict(data: Dictionary) -> IslandState:
	if not (data.get("seed") is int or data.get("seed") is float):
		return null
	if not data.get("plots") is Array:
		return null
	var plots: Array = data["plots"]
	var state := IslandState.new()
	state.island_seed = int(data["seed"])
	for entry: Variant in plots:
		if not entry is Array:
			continue
		var pair: Array = entry
		if pair.size() == 2 and _is_number(pair[0]) and _is_number(pair[1]):
			var p := Vector2i(int(pair[0]), int(pair[1]))
			if state.is_plot_in_grid(p):
				state._unlocked[p] = true
	if state._unlocked.is_empty():
		return null
	return state


static func _is_number(v: Variant) -> bool:
	return v is int or v is float
