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
const WATER := TerrainLayer.Type.WATER
const DIRT := TerrainLayer.Type.PATH_DIRT
const STONE := TerrainLayer.Type.PATH_STONE
const PLANKS := TerrainLayer.Type.PATH_WOOD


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
			if a == NONE and b == NONE and c == NONE and d == NONE:
				continue
			var best: int = NONE
			var best_value := 0.5
			for type: int in [a, b, c, d]:
				if type == NONE or type == best:
					continue
				var value := (1.0 - u) * (1.0 - v) * float(a == type) + u * (1.0 - v) * float(b == type) \
					+ (1.0 - u) * v * float(c == type) + u * v * float(d == type)
				if value >= best_value:
					best = type
					best_value = value
			if best != NONE and land_at.call(Vector2i(wx, wy)):
				grid[y * size + x] = best
	return grid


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
		var edge := up != t or down != t or left != t or right != t
		return _path(t, wx, wy, edge)
	# Grass pixel: outline around water, small shadow under raised paths.
	if up == WATER or down == WATER or left == WATER or right == WATER:
		return Palette.DEEP_GREEN
	if up == PLANKS or up == STONE:
		return Palette.FOREST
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
			return Palette.WOOD
		if h % 11 == 0:
			return Palette.CREAM
		if h % 13 == 0:
			return Palette.WOOD
		return Palette.SAND
	if t == STONE:
		if edge:
			return Palette.STONE_DARK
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


static func _hash(x: int, y: int) -> int:
	var h := x * 374761393 + y * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


static func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK)))
