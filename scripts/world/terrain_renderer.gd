class_name TerrainRenderer
extends RefCounted
## Draws painted terrain (water, paths) for one chunk of CHUNK x CHUNK tiles.
##
## Shapes use the same trick as the island: a bilinear field over tile
## centres, threshold 0.5, so single tiles become round puddles and lines get
## soft corners. Each pixel takes the type whose field is strongest. A margin
## of a few pixels around the chunk is classified too, so edge details
## (banks, outlines, shadows) are seamless across chunk borders.
## Pattern noise is hashed from world pixel coordinates for the same reason.

const TILE := IslandRenderer.TILE
const CHUNK := 8
const CHUNK_PX := CHUNK * TILE
const MARGIN := 3

const NONE := TerrainLayer.Type.NONE
## Grass pixels next to loose paths that get a grain of sand / a pebble (%).
const SCATTER_CHANCE := 9
const SCATTER_NEAR: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
const SCATTER_FAR: Array[Vector2i] = [Vector2i(0, -2), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(2, 0),
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
const WATER := TerrainLayer.Type.WATER
const DIRT := TerrainLayer.Type.PATH_DIRT
const STONE := TerrainLayer.Type.PATH_STONE
const PLANKS := TerrainLayer.Type.PATH_WOOD
const SAND := TerrainLayer.Type.SAND
## How ragged a path's edge against grass is (threshold wobble), per type:
## [none, water, dirt, stone, planks, sand]. Planks keep a straight edge.
const EDGE_SOFTNESS: Array[float] = [0.0, 0.0, 0.3, 0.14, 0.0, 0.25]
const EDGE_SOFTNESS_MAX := 0.3
## Ordered-dither thresholds (4x4 Bayer matrix, 0..1).
const BAYER: Array[float] = [
	0.03, 0.53, 0.16, 0.66,
	0.78, 0.28, 0.91, 0.41,
	0.22, 0.72, 0.09, 0.59,
	0.97, 0.47, 0.84, 0.34]


## Renders chunk [param chunk] (in chunk coordinates). [param land_at] is a
## Callable (Vector2i world px) -> bool limiting terrain to the island top.
## Returns null when the chunk has no terrain at all.
func render_chunk(terrain: TerrainLayer, chunk: Vector2i, land_at: Callable) -> Image:
	var cells := terrain.cells()
	var first_tile := chunk * CHUNK
	# Tiles near any terrain; everything else stays transparent.
	var any := false
	for ty in range(first_tile.y - 1, first_tile.y + CHUNK + 1):
		for tx in range(first_tile.x - 1, first_tile.x + CHUNK + 1):
			if cells.has(Vector2i(tx, ty)):
				any = true
				break
		if any:
			break
	if not any:
		return null

	var size := CHUNK_PX + MARGIN * 2
	var origin := first_tile * TILE - Vector2i(MARGIN, MARGIN)
	var grid := _classify(cells, origin, size, land_at)
	var image := Image.create(CHUNK_PX, CHUNK_PX, false, Image.FORMAT_RGBA8)
	for y in CHUNK_PX:
		for x in CHUNK_PX:
			var color := _color_at(grid, size, x + MARGIN, y + MARGIN, origin)
			if color.a > 0.0:
				image.set_pixel(x, y, color)
	return image


## Type of every pixel of the chunk plus margin.
##
## Water and paths are two separate shapes: water is its own bilinear field,
## paths are one field for all path types together, so a dirt road running
## into a stone one is one continuous shape with no grass gap. Inside the
## path shape each pixel takes the strongest path type; where dirt and stone
## meet, an ordered dither blends them over a few pixels.
func _classify(cells: Dictionary, origin: Vector2i, size: int, land_at: Callable) -> PackedByteArray:
	var grid := PackedByteArray()
	grid.resize(size * size)
	for y in size:
		var wy := origin.y + y
		var fy := (wy + 0.5) / TILE - 0.5
		var ty0 := floori(fy)
		var v := fy - ty0
		for x in size:
			var wx := origin.x + x
			var fx := (wx + 0.5) / TILE - 0.5
			var tx0 := floori(fx)
			var u := fx - tx0
			var a: int = cells.get(Vector2i(tx0, ty0), NONE)
			var b: int = cells.get(Vector2i(tx0 + 1, ty0), NONE)
			var c: int = cells.get(Vector2i(tx0, ty0 + 1), NONE)
			var d: int = cells.get(Vector2i(tx0 + 1, ty0 + 1), NONE)
			var type := a
			if a != b or a != c or a != d:
				type = _pick(a, b, c, d, u, v, wx, wy)
			if type != NONE and land_at.call(Vector2i(wx, wy)):
				grid[y * size + x] = type
	return grid


## Type of one pixel from the four surrounding tile corners (a b / c d) and
## its position (u, v) between them. Only called where the corners differ.
static func _pick(a: int, b: int, c: int, d: int, u: float, v: float, wx: int, wy: int) -> int:
	var wa := (1.0 - u) * (1.0 - v)
	var wb := u * (1.0 - v)
	var wc := (1.0 - u) * v
	var wd := u * v
	# Weight per type, indexed by TerrainLayer.Type.
	var w := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	w[a] += wa
	w[b] += wb
	w[c] += wc
	w[d] += wd
	var paths := w[DIRT] + w[STONE] + w[PLANKS] + w[SAND]
	if w[WATER] >= 0.5 and w[WATER] >= paths:
		return WATER
	if paths < 0.5 - EDGE_SOFTNESS_MAX * 0.5:
		return NONE
	# Strongest and runner-up path type (ties go to the lower type).
	var first := NONE
	var second := NONE
	for t: int in [DIRT, STONE, PLANKS, SAND]:
		if w[t] <= 0.0:
			continue
		if first == NONE or w[t] > w[first]:
			second = first
			first = t
		elif second == NONE or w[t] > w[second]:
			second = t
	# Ragged edge against grass: the threshold wobbles per pixel, so dirt
	# frays into the grass (and grass into it) instead of a hard outline.
	var noise := _edge_noise(wx, wy)
	if paths < 0.5 + noise * EDGE_SOFTNESS[first]:
		return NONE
	if second == NONE or not (_blends(first) and _blends(second)):
		return first
	# Dirt <-> stone: share of the leader, sharpened to a ~6 px wide band,
	# against a 4x4 Bayer threshold.
	var share := w[first] / (w[first] + w[second])
	share = clampf((share - 0.5) * 2.5 + 0.5, 0.0, 1.0)
	return first if share > BAYER[posmod(wy, 4) * 4 + posmod(wx, 4)] else second


## Loose paths mix into each other; planks are a deck with a clean edge.
static func _blends(type: int) -> bool:
	return type == DIRT or type == STONE or type == SAND


func _color_at(grid: PackedByteArray, size: int, x: int, y: int, origin: Vector2i) -> Color:
	var t := grid[y * size + x]
	var wx := origin.x + x
	var wy := origin.y + y
	var up := grid[(y - 1) * size + x]
	var down := grid[(y + 1) * size + x]
	var left := grid[y * size + x - 1]
	var right := grid[y * size + x + 1]
	if t == WATER:
		return _water(grid, size, x, y, wx, wy, up, down, left, right)
	if t != NONE:
		var edge := false
		for n: int in [up, down, left, right]:
			if n == NONE or n == WATER or (n != t and (t == PLANKS or n == PLANKS)):
				edge = true
		return _path(t, wx, wy, edge)
	# Grass pixel: outline around water, small shadow under the plank deck.
	if up == WATER or down == WATER or left == WATER or right == WATER:
		return Palette.DEEP_GREEN
	if up == PLANKS:
		return Palette.FOREST
	return _scatter(grid, size, x, y, wx, wy)


## Grass near a loose path: a few grains of sand or pebbles kicked off it,
## thinning out over two pixels.
func _scatter(grid: PackedByteArray, size: int, x: int, y: int, wx: int, wy: int) -> Color:
	# Roll first: most grass pixels never get a grain, so skip the look-around.
	var h := _hash(wx * 3 + 1, wy * 7 + 2) % 100
	if h >= SCATTER_CHANCE:
		return Color(0, 0, 0, 0)
	var near := NONE
	for o: Vector2i in SCATTER_NEAR:
		var n := grid[(y + o.y) * size + x + o.x]
		if n == DIRT or n == STONE:
			near = n
			break
	if near == DIRT:
		return Palette.SAND if h < 6 else Palette.CREAM
	if near == STONE:
		return Palette.STONE if h < 4 else Color(0, 0, 0, 0)
	if h >= 3:
		return Color(0, 0, 0, 0)
	for o: Vector2i in SCATTER_FAR:
		var n := grid[(y + o.y) * size + x + o.x]
		if n == DIRT:
			return Palette.SAND
		if n == STONE and h < 1:
			return Palette.STONE_DARK
	return Color(0, 0, 0, 0)


func _water(grid: PackedByteArray, size: int, x: int, y: int, wx: int, wy: int,
		up: int, down: int, left: int, right: int) -> Color:
	# Far bank: the soil wall seen across the pond, then its shadow.
	if up != WATER:
		return Palette.SOIL
	if grid[(y - 2) * size + x] != WATER:
		return Palette.DARK_WATER
	if down != WATER or left != WATER or right != WATER:
		return Palette.LIGHT_WATER
	var deep := true
	for o: Vector2i in [Vector2i(0, -3), Vector2i(0, 3), Vector2i(-3, 0), Vector2i(3, 0)]:
		if grid[(y + o.y) * size + x + o.x] != WATER:
			deep = false
			break
	if deep:
		var h := _hash(wx, wy)
		# Little horizontal glints, 2-3 px long.
		if h % 173 < 3 or _hash(wx - 1, wy) % 173 < 2:
			return Palette.LIGHT_WATER
		return Palette.DEEP_WATER
	return Palette.WATER


func _path(t: int, wx: int, wy: int, edge: bool) -> Color:
	var h := _hash(wx, wy)
	if t == DIRT:
		if edge:
			return Palette.WOOD if h % 3 == 0 else Palette.SAND
		if h % 11 == 0:
			return Palette.CREAM
		if h % 13 == 0:
			return Palette.WOOD
		return Palette.SAND
	if t == SAND:
		if edge:
			return Palette.SAND if h % 3 != 0 else Palette.CREAM
		if h % 97 == 0:
			return Palette.FLOWER_PINK    # a tiny shell
		if h % 7 == 0:
			return Palette.SAND
		if h % 11 == 0:
			return Palette.UI_LIGHT_CREAM
		return Palette.CREAM
	if t == STONE:
		if edge:
			return Palette.STONE_DARK if h % 4 != 0 else Palette.STONE
		var row := floori(wy / 5.0)
		var ly := posmod(wy, 5)
		var lx := posmod(wx + (3 if row % 2 == 0 else 0), 6)
		if ly == 0 or lx == 0:
			return Palette.STONE_DARK
		if ly == 1 and lx == 1:
			return Palette.UI_CREAM
		if h % 9 == 0:
			return Palette.STONE_DARK
		return Palette.STONE
	# Planks: horizontal boards 4 px tall with staggered joints and nails.
	if edge:
		return Palette.DARK_WOOD
	var board := floori(wy / 4.0)
	var ly := posmod(wy, 4)
	var lx := posmod(wx + board * 7, 16)
	if ly == 0 or lx == 0:
		return Palette.DARK_WOOD
	if ly == 2 and (lx == 2 or lx == 14):
		return Palette.SOIL_DARK
	if ly == 1 and h % 5 == 0:
		return Palette.SAND        # sunlit top edge of a board
	if h % 29 == 0:
		return Palette.DARK_WOOD   # knot
	return Palette.WOOD


## Smooth-ish noise in -0.5..0.5: value noise on a 4 px lattice (lumps a few
## pixels wide) plus a little per-pixel grain.
static func _edge_noise(wx: int, wy: int) -> float:
	var gx := floori(wx / 4.0)
	var gy := floori(wy / 4.0)
	var fx := (posmod(wx, 4) + 0.5) / 4.0
	var fy := (posmod(wy, 4) + 0.5) / 4.0
	var n00 := (_hash(gx, gy) % 1024) / 1023.0
	var n10 := (_hash(gx + 1, gy) % 1024) / 1023.0
	var n01 := (_hash(gx, gy + 1) % 1024) / 1023.0
	var n11 := (_hash(gx + 1, gy + 1) % 1024) / 1023.0
	var lump := lerpf(lerpf(n00, n10, fx), lerpf(n01, n11, fx), fy)
	var grain := (_hash(wx, wy) % 1024) / 1023.0
	return lump * 0.8 + grain * 0.2 - 0.5


static func _hash(x: int, y: int) -> int:
	var h := x * 374761393 + y * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


static func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK)))
