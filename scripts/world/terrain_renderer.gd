class_name TerrainRenderer
extends RefCounted
## Draws painted terrain (water, sand, paths) for one chunk of CHUNK x CHUNK
## tiles, at ArtScale.DENSITY texels per world unit (show the image with
## ArtScale.SPRITE_SCALE at [code]chunk * CHUNK_PX[/code]).
##
## Shapes use the same trick as the island: a bilinear field over tile
## centres, threshold 0.5, so single tiles become round puddles and lines get
## soft corners. Each texel takes the type whose field is strongest; loose
## paths fray into the grass and dither into each other.
##
## Speed: a dual-grid cell whose four corner tiles are the same is filled in
## one blit from a cached, seamless material texture (cobbles, planks, dirt,
## sand) or one fill (water). Only mixed cells are classified per texel; their
## classification is cached by corner types (and position, for the frayed
## edge noise, which repeats every 8 tiles). A margin around the chunk is
## classified too, so edge details are seamless across chunks; textures and
## noise are keyed to world texel coordinates for the same reason.
##
## Water keeps blue colours only (bank soil and foam are not blue), so the
## water shader (assets/shaders/water.gdshader) can animate it by colour.

const TILE := IslandRenderer.TILE
const DENSITY := ArtScale.DENSITY
const TILE_TX := TILE * DENSITY
const CHUNK := 8
## Chunk size in world units, and in texels.
const CHUNK_PX := CHUNK * TILE
const CHUNK_TX := CHUNK_PX * DENSITY
## Texels classified around the chunk for edge effects.
const MARGIN := 6
const WINDOW := CHUNK_TX + MARGIN * 2
## Material textures are TEX x TEX texels, sampled at world texel - TEX_SHIFT
## so a dual-grid cell never straddles the texture's wrap.
const TEX := 128
const TEX_SHIFT := TILE_TX / 2
## Edge noise repeats every NOISE_PERIOD texels (one chunk).
const NOISE_PERIOD := CHUNK_TX
const NOISE_LATTICE := 8

const NONE := TerrainLayer.Type.NONE
const WATER := TerrainLayer.Type.WATER
const DIRT := TerrainLayer.Type.PATH_DIRT
const STONE := TerrainLayer.Type.PATH_STONE
const PLANKS := TerrainLayer.Type.PATH_WOOD
const SAND := TerrainLayer.Type.SAND
## Grass 2x2 texel blocks next to loose paths that get a pebble (%).
const SCATTER_CHANCE := 9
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
const CACHE_MAX := 6000

const G := preload("res://scripts/art/ground_palette.gd")

static var _tex: Dictionary = {}          # type -> Image (TEX x TEX)
static var _cell_cache: Dictionary = {}   # key -> [PackedByteArray types, {type: Image mask}]
static var _regions: Dictionary = {}      # type * 16 + offset -> Image (one cell of a texture)
static var _water_cells: Dictionary = {}  # corner depths -> Image (one cell of water bands)
static var _scatter := PackedByteArray()  # 64x64 blocks: 1 = pebble candidate
static var _noise := PackedFloat32Array() # _edge_noise over one period


## Renders chunk [param chunk] (in chunk coordinates). [param land_at] is a
## Callable (Vector2i world px) -> bool limiting terrain to the island top.
## Returns null when the chunk has no terrain at all.
func render_chunk(terrain: TerrainLayer, chunk: Vector2i, land_at: Callable) -> Image:
	var cells := terrain.cells()
	var first_tile := chunk * CHUNK
	# Corner tiles: first_tile - 1 .. first_tile + CHUNK.
	const N := CHUNK + 2
	var types := PackedByteArray()
	types.resize(N * N)
	var any := false
	for j in N:
		for i in N:
			var t: int = cells.get(first_tile + Vector2i(i - 1, j - 1), NONE)
			types[j * N + i] = t
			if t != NONE:
				any = true
	if not any:
		return null
	_build_textures()

	var wo := first_tile * TILE_TX - Vector2i(MARGIN, MARGIN)   # window origin (world texels)
	var depth := PackedByteArray()
	depth.resize(N * N)
	for j in N:
		for i in N:
			if types[j * N + i] == WATER:
				depth[j * N + i] = _water_depth(cells, first_tile + Vector2i(i - 1, j - 1))

	# 1. Type of every texel of the window: uniform cells by fill, mixed
	#    cells from the classification cache.
	var grid_img := Image.create(WINDOW, WINDOW, false, Image.FORMAT_R8)
	var mixed: Array[Vector2i] = []
	for j in N - 1:
		for i in N - 1:
			var a := types[j * N + i]
			var b := types[j * N + i + 1]
			var c := types[(j + 1) * N + i]
			var d := types[(j + 1) * N + i + 1]
			if a == b and a == c and a == d:
				if a != NONE:
					grid_img.fill_rect(_cell_rect(i, j), Color(a / 255.0, 0, 0))
			else:
				mixed.append(Vector2i(i, j))
	var cell_masks := {}
	var clipped: Array[Vector2i] = []
	for q in mixed:
		var entry := _cell_entry(q, types, first_tile)
		if _clipped(q, first_tile, land_at):
			clipped.append(q)
			cell_masks[q] = {}
		else:
			grid_img.blit_rect(entry[2], Rect2i(0, 0, TILE_TX, TILE_TX), _cell_rect(q.x, q.y).position)
			cell_masks[q] = entry[1]
	var grid := grid_img.get_data()
	for q in clipped:
		_write_clipped(grid, q, _cell_entry(q, types, first_tile)[0], first_tile, land_at)

	# 2. Colour.
	var image := Image.create(CHUNK_TX, CHUNK_TX, false, Image.FORMAT_RGBA8)
	var bounds := Rect2i(0, 0, CHUNK_TX, CHUNK_TX)
	for j in N - 1:
		for i in N - 1:
			var r := _cell_rect(i, j)
			r.position -= Vector2i(MARGIN, MARGIN)
			r = r.intersection(bounds)
			if not r.has_area():
				continue
			var a := types[j * N + i]
			var corners := PackedByteArray([depth[j * N + i], depth[j * N + i + 1],
				depth[(j + 1) * N + i], depth[(j + 1) * N + i + 1]])
			var uniform := a == types[j * N + i + 1] and a == types[(j + 1) * N + i] \
				and a == types[(j + 1) * N + i + 1]
			if uniform and a == NONE:
				continue
			var src_rect := Rect2i(r.position - (_cell_rect(i, j).position - Vector2i(MARGIN, MARGIN)), r.size)
			if uniform and a == WATER:
				if corners.count(corners[0]) == 4:
					image.fill_rect(r, _water_band(corners[0]))
				else:
					image.blit_rect(_water_cell(corners), src_rect, r.position)
				continue
			if uniform and a != WATER:
				var src := Rect2i(posmod(wo.x + MARGIN + r.position.x - TEX_SHIFT, TEX),
					posmod(wo.y + MARGIN + r.position.y - TEX_SHIFT, TEX), r.size.x, r.size.y)
				image.blit_rect(_tex[a], src, r.position)
				continue
			# Mixed cell: materials through the cached type masks, then the
			# edge texels one by one. Cells clipped by the coast go texel by texel.
			var cell_w := (first_tile + Vector2i(i - 1, j - 1)) * TILE_TX + Vector2i(TEX_SHIFT, TEX_SHIFT)
			var masks: Dictionary = cell_masks[Vector2i(i, j)]
			for t: int in masks:
				var src := _water_cell(corners) if t == WATER else _region(t, cell_w)
				image.blit_rect_mask(src, masks[t], src_rect, r.position)
			_color_cell(image, grid, r, wo, cell_w, corners, masks.is_empty())
	return image


## One cell of material [param t] at world texel [param cell_w] (cached).
static func _region(t: int, cell_w: Vector2i) -> Image:
	var ox := posmod(cell_w.x - TEX_SHIFT, TEX) / TILE_TX
	var oy := posmod(cell_w.y - TEX_SHIFT, TEX) / TILE_TX
	var key := t * 16 + oy * 4 + ox
	var img: Image = _regions.get(key)
	if img == null:
		img = (_tex[t] as Image).get_region(Rect2i(ox * TILE_TX, oy * TILE_TX, TILE_TX, TILE_TX))
		_regions[key] = img
	return img


## One cell of open water with depth bands for corner depths a b c d.
static func _water_cell(depths: PackedByteArray) -> Image:
	var key := depths[0] | depths[1] << 2 | depths[2] << 4 | depths[3] << 6
	var img: Image = _water_cells.get(key)
	if img == null:
		img = Image.create(TILE_TX, TILE_TX, false, Image.FORMAT_RGBA8)
		for y in TILE_TX:
			var v := (y + 0.5) / TILE_TX
			for x in TILE_TX:
				var u := (x + 0.5) / TILE_TX
				var dep := lerpf(lerpf(depths[0], depths[1], u), lerpf(depths[2], depths[3], u), v)
				img.set_pixel(x, y, _deep_color(dep, x + TEX_SHIFT, y + TEX_SHIFT))
		_water_cells[key] = img
	return img


## Open-water colour for depth [param dep] (1..3), dithered between bands.
static func _deep_color(dep: float, wx: int, wy: int) -> Color:
	var d := dep + (BAYER[posmod(wy, 4) * 4 + posmod(wx, 4)] - 0.5) * 0.3
	if d < 1.75:
		return Palette.WATER
	if d < 2.5:
		return G.WATER_MID
	return Palette.DEEP_WATER


static func _scatter_roll(wx: int, wy: int) -> bool:
	return _scatter[((wy >> 1) & 63) * 64 + ((wx >> 1) & 63)] != 0


## Window rect (window texels) of dual-grid cell (i, j).
static func _cell_rect(i: int, j: int) -> Rect2i:
	return Rect2i(i * TILE_TX - TEX_SHIFT + MARGIN, j * TILE_TX - TEX_SHIFT + MARGIN, TILE_TX, TILE_TX)


## Distance of a water tile to the nearest non-water tile: 1, 2 or 3 (deep).
static func _water_depth(cells: Dictionary, tile: Vector2i) -> int:
	for r in [1, 2]:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and cells.get(tile + Vector2i(dx, dy), NONE) != WATER:
					return r
	return 3


static func _water_band(d: int) -> Color:
	if d >= 3:
		return Palette.DEEP_WATER
	if d == 2:
		return G.WATER_MID
	return Palette.WATER


## Cached classification of mixed cell [param q]: [types, {type: mask},
## types as an R8 image].
func _cell_entry(q: Vector2i, types: PackedByteArray, first_tile: Vector2i) -> Array:
	const N := CHUNK + 2
	var a := types[q.y * N + q.x]
	var b := types[q.y * N + q.x + 1]
	var c := types[(q.y + 1) * N + q.x]
	var d := types[(q.y + 1) * N + q.x + 1]
	var tile := first_tile + Vector2i(q.x - 1, q.y - 1)    # corner a
	var key := a | b << 3 | c << 6 | d << 9
	for t: int in [a, b, c, d]:
		if t == DIRT or t == STONE or t == SAND:
			# The frayed edge noise depends on where the cell is.
			key |= posmod(tile.x, CHUNK) << 12 | posmod(tile.y, CHUNK) << 15
			break
	var entry: Array = _cell_cache.get(key, [])
	if entry.is_empty():
		var cls := PackedByteArray()
		cls.resize(TILE_TX * TILE_TX)
		_classify_fast(cls, a, b, c, d, tile.x * TILE_TX + TEX_SHIFT, tile.y * TILE_TX + TEX_SHIFT)
		var masks := {}
		for t: int in [a, b, c, d]:
			if t != NONE and not masks.has(t):
				masks[t] = Image.create(TILE_TX, TILE_TX, false, Image.FORMAT_RGBA8)
		for k in cls.size():
			var t := cls[k]
			if t != NONE:
				(masks[t] as Image).set_pixel(k % TILE_TX, k / TILE_TX, Color.WHITE)
		if _cell_cache.size() >= CACHE_MAX:
			_cell_cache.clear()
		entry = [cls, masks, Image.create_from_data(TILE_TX, TILE_TX, false, Image.FORMAT_R8, cls)]
		_cell_cache[key] = entry
	return entry


## True when a corner tile of cell [param q] is not land (the coast cuts it).
static func _clipped(q: Vector2i, first_tile: Vector2i, land_at: Callable) -> bool:
	var tile := first_tile + Vector2i(q.x - 1, q.y - 1)
	for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if not land_at.call((tile + o) * TILE + Vector2i(TILE / 2, TILE / 2)):
			return true
	return false


## Writes cell [param q]'s types into [param grid], dropping texels off the
## island top.
func _write_clipped(grid: PackedByteArray, q: Vector2i, cls: PackedByteArray, first_tile: Vector2i, land_at: Callable) -> void:
	var tile := first_tile + Vector2i(q.x - 1, q.y - 1)
	var cell_wx := tile.x * TILE_TX + TEX_SHIFT
	var cell_wy := tile.y * TILE_TX + TEX_SHIFT
	var r := _cell_rect(q.x, q.y)
	for y in range(maxi(r.position.y, 0), mini(r.end.y, WINDOW)):
		var ky := y - r.position.y
		for x in range(maxi(r.position.x, 0), mini(r.end.x, WINDOW)):
			var t := cls[ky * TILE_TX + x - r.position.x]
			if t != NONE:
				var wx := cell_wx + x - r.position.x
				if not land_at.call(Vector2i(floori(wx / float(DENSITY)), floori((cell_wy + ky) / float(DENSITY)))):
					t = NONE
			grid[y * WINDOW + x] = t


## [method _pick] for every texel of one cell, written into [param cls].
## Same decisions, but each type's bilinear weight is k0 + k1 u + k2 v + k3 uv
## with per-cell constants, so the inner loop is plain arithmetic.
static func _classify_fast(cls: PackedByteArray, a: int, b: int, c: int, d: int, cell_wx: int, cell_wy: int) -> void:
	var path_types := PackedInt32Array()
	for t: int in [DIRT, STONE, PLANKS, SAND]:
		if t == a or t == b or t == c or t == d:
			path_types.append(t)
	# Coefficients [k0, k1, k2, k3] for water, then for each path type.
	var coef := PackedFloat32Array()
	var all_types := PackedInt32Array([WATER])
	all_types.append_array(path_types)
	for t in all_types:
		var ia := 1.0 if a == t else 0.0
		var ib := 1.0 if b == t else 0.0
		var ic := 1.0 if c == t else 0.0
		var id := 1.0 if d == t else 0.0
		coef.append_array([ia, ib - ia, ic - ia, ia - ib - ic + id])
	var n := path_types.size()
	var pw := PackedFloat32Array()
	pw.resize(n)
	for ky in TILE_TX:
		var v := (ky + 0.5) / TILE_TX
		var wy := cell_wy + ky
		var nrow := posmod(wy, NOISE_PERIOD) * NOISE_PERIOD
		var brow := posmod(wy, 4) * 4
		for kx in TILE_TX:
			var u := (kx + 0.5) / TILE_TX
			var uv := u * v
			var water := coef[0] + coef[1] * u + coef[2] * v + coef[3] * uv
			var paths := 0.0
			for k in n:
				var o := 4 + k * 4
				var wk := coef[o] + coef[o + 1] * u + coef[o + 2] * v + coef[o + 3] * uv
				pw[k] = wk
				paths += wk
			var result := NONE
			if water >= 0.5 and water >= paths:
				result = WATER
			elif paths >= 0.5 - EDGE_SOFTNESS_MAX * 0.5:
				var fi := -1
				var si := -1
				for k in n:
					if pw[k] <= 0.0:
						continue
					if fi < 0 or pw[k] > pw[fi]:
						si = fi
						fi = k
					elif si < 0 or pw[k] > pw[si]:
						si = k
				var first := path_types[fi]
				var wx := cell_wx + kx
				if paths >= 0.5 + _noise[nrow + posmod(wx, NOISE_PERIOD)] * EDGE_SOFTNESS[first]:
					result = first
					if si >= 0:
						var second := path_types[si]
						if _blends(first) and _blends(second):
							var share := pw[fi] / (pw[fi] + pw[si])
							share = clampf((share - 0.5) * 2.5 + 0.5, 0.0, 1.0)
							if share <= BAYER[brow + posmod(wx, 4)]:
								result = second
			cls[ky * TILE_TX + kx] = result


## Type of one texel from the four surrounding tile corners (a b / c d) and
## its position (u, v) between them. [param wx], [param wy]: world texel.
static func _pick(a: int, b: int, c: int, d: int, u: float, v: float, wx: int, wy: int) -> int:
	var wa := (1.0 - u) * (1.0 - v)
	var wb := u * (1.0 - v)
	var wc := (1.0 - u) * v
	var wd := u * v
	# Weight per type (TerrainLayer.Type order), without allocating.
	var w0 := 0.0
	var w1 := 0.0
	var w2 := 0.0
	var w3 := 0.0
	var w4 := 0.0
	var w5 := 0.0
	for k in 4:
		var t: int = [a, b, c, d][k]
		var wk: float = [wa, wb, wc, wd][k]
		match t:
			WATER: w1 += wk
			DIRT: w2 += wk
			STONE: w3 += wk
			PLANKS: w4 += wk
			SAND: w5 += wk
			_: w0 += wk
	var w := PackedFloat32Array([w0, w1, w2, w3, w4, w5])
	var paths := w2 + w3 + w4 + w5
	if w1 >= 0.5 and w1 >= paths:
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
	# Ragged edge against grass: the threshold wobbles per texel, so dirt
	# frays into the grass (and grass into it) instead of a hard outline.
	var noise := _noise_at(wx, wy)
	if paths < 0.5 + noise * EDGE_SOFTNESS[first]:
		return NONE
	if second == NONE or not (_blends(first) and _blends(second)):
		return first
	# Dirt <-> stone: share of the leader, sharpened to a ~12 texel band,
	# against a 4x4 Bayer threshold.
	var share := w[first] / (w[first] + w[second])
	share = clampf((share - 0.5) * 2.5 + 0.5, 0.0, 1.0)
	return first if share > BAYER[posmod(wy, 4) * 4 + posmod(wx, 4)] else second


## Loose paths mix into each other; planks are a deck with a clean edge.
static func _blends(type: int) -> bool:
	return type == DIRT or type == STONE or type == SAND


# --- colour ------------------------------------------------------------------

## Per-texel colour of the image rect [param r] (one dual-grid cell, clipped).
## [param cell_w]: world texel of the cell's top-left; [param depths]: water
## depth at its corners a b c d. With [param full] false the materials are
## already drawn: 4x4 blocks whose surroundings (sampled every 3-4 texels,
## 5 up, 4 down and sideways) are one type are skipped, and inside the other
## blocks texels whose neighbourhood is all the same are skipped.
func _color_cell(image: Image, grid: PackedByteArray, r: Rect2i, wo: Vector2i, cell_w: Vector2i, depths: PackedByteArray, full: bool) -> void:
	const S := WINDOW
	const OFFS: Array[int] = [-4, 0, 3, 7]
	const ROWS: Array[int] = [-5, -1, 3, 7]
	for by in range(r.position.y, r.end.y, 4):
		for bx in range(r.position.x, r.end.x, 4):
			if not full:
				var base := (by + MARGIN) * S + bx + MARGIN
				var t0 := grid[base]
				var same := true
				for oy in ROWS:
					var row := base + oy * S
					for ox in OFFS:
						if grid[row + ox] != t0:
							same = false
							break
					if not same:
						break
				if same:
					continue
			for y in range(by, mini(by + 4, r.end.y)):
				var wy := wo.y + MARGIN + y
				var v := (wy - cell_w.y + 0.5) / TILE_TX
				var row := (y + MARGIN) * S + MARGIN
				for x in range(bx, mini(bx + 4, r.end.x)):
					var wx := wo.x + MARGIN + x
					var i := row + x
					var t := grid[i]
					if not full and _is_plain(grid, i, t, wx, wy):
						continue
					var col: Color
					if t == WATER:
						var u := (wx - cell_w.x + 0.5) / TILE_TX
						var dep := lerpf(lerpf(depths[0], depths[1], u), lerpf(depths[2], depths[3], u), v)
						col = _water(grid, i, wx, wy, dep)
					elif t != NONE:
						col = _path(grid, i, t, wx, wy)
					else:
						col = _grass(grid, i, wx, wy)
						if col.a == 0.0:
							continue
					image.set_pixel(x, y, col)


## True when texel [param i] looks exactly like its material base layer.
static func _is_plain(grid: PackedByteArray, i: int, t: int, wx: int, wy: int) -> bool:
	const S := WINDOW
	if t == NONE:
		return grid[i - S] == NONE and grid[i + S] == NONE and grid[i - 1] == NONE \
			and grid[i + 1] == NONE and grid[i - 2 * S] != PLANKS and not _scatter_roll(wx, wy)
	if t == WATER:
		return grid[i - S] == WATER and grid[i - 3 * S] == WATER and grid[i - 5 * S] == WATER \
			and grid[i - 1] == WATER and grid[i - 3] == WATER and grid[i + 1] == WATER \
			and grid[i + 3] == WATER and grid[i + S] == WATER and grid[i + 3 * S] == WATER
	if grid[i - S] != t or grid[i + S] != t or grid[i - 1] != t or grid[i + 1] != t:
		return false
	if t == PLANKS:
		return grid[i + 2 * S] == PLANKS
	return t != SAND or (grid[i - 2 * S] != WATER and grid[i + 2 * S] != WATER
		and grid[i - 2] != WATER and grid[i + 2] != WATER)


func _water(grid: PackedByteArray, i: int, wx: int, wy: int, dep: float) -> Color:
	const S := WINDOW
	# Far bank: the soil wall seen across the pond, then its shadow.
	if grid[i - S] != WATER:
		return G.SOIL_LIGHT
	if grid[i - 2 * S] != WATER:
		return Palette.SOIL
	if grid[i - 3 * S] != WATER:
		return Palette.SOIL_DARK
	if grid[i - 4 * S] != WATER:
		return Palette.DARK_WATER
	if grid[i - 5 * S] != WATER and (wx + wy) % 2 == 0:
		return Palette.DARK_WATER
	# Lit foam along the near shores.
	if grid[i - 1] != WATER or grid[i + 1] != WATER or grid[i + S] != WATER:
		return Palette.WHITE if _hash(wx >> 1, wy >> 1) % 5 < 2 else Palette.LIGHT_WATER
	if grid[i - 2] != WATER or grid[i + 2] != WATER or grid[i + 2 * S] != WATER:
		return Palette.LIGHT_WATER
	if grid[i - 3] != WATER or grid[i + 3] != WATER or grid[i + 3 * S] != WATER:
		if (wx + wy) % 2 == 0:
			return Palette.LIGHT_WATER
	return _deep_color(dep, wx, wy)


func _path(grid: PackedByteArray, i: int, t: int, wx: int, wy: int) -> Color:
	const S := WINDOW
	var up := grid[i - S]
	var down := grid[i + S]
	var left := grid[i - 1]
	var right := grid[i + 1]
	if t == PLANKS:
		if down != PLANKS:
			return Palette.SOIL_DARK          # front face of the deck
		if grid[i + 2 * S] != PLANKS:
			return Palette.DARK_WOOD
		if up != PLANKS or left != PLANKS or right != PLANKS:
			return Palette.DARK_WOOD
		return _tex_at(t, wx, wy)
	var edge := false
	for n: int in [up, down, left, right]:
		if n == NONE or n == WATER or n == PLANKS:
			edge = true
	if t == SAND:
		for n: int in [up, down, left, right, grid[i - 2 * S], grid[i + 2 * S], grid[i - 2], grid[i + 2]]:
			if n == WATER:
				return Palette.SAND            # wet sand at the shore
		if edge:
			return Palette.SAND if _hash(wx >> 1, wy) % 3 != 0 else G.SAND_SHADE
		return _tex_at(t, wx, wy)
	if edge:
		if t == STONE:
			return Palette.STONE_DARK
		# Dirt: shaded under the grass lip on the north side.
		return Palette.WOOD if up == NONE or left == NONE else G.DIRT_WORN
	return _tex_at(t, wx, wy)


## Grass texel: outline around water, shadow under the plank deck, pebbles
## kicked off loose paths. Transparent where the island grass shows.
func _grass(grid: PackedByteArray, i: int, wx: int, wy: int) -> Color:
	const S := WINDOW
	var up := grid[i - S]
	if up == WATER or grid[i + S] == WATER or grid[i - 1] == WATER or grid[i + 1] == WATER:
		return Palette.DEEP_GREEN
	if up == PLANKS:
		return Palette.DEEP_GREEN
	if grid[i - 2 * S] == PLANKS:
		return Palette.FOREST
	if not _scatter_roll(wx, wy):
		return Color(0, 0, 0, 0)
	var near := NONE
	for k in [1, 2, 3]:
		for n: int in [grid[i - k * S], grid[i + k * S], grid[i - k], grid[i + k]]:
			if n == DIRT or n == STONE or n == SAND:
				near = n
				break
		if near != NONE:
			break
	if near == NONE:
		return Color(0, 0, 0, 0)
	var corner := (wx & 1) + (wy & 1) * 2     # 0 = top-left of the 2x2 pebble
	if near == STONE:
		return [G.STONE_LIGHT, Palette.STONE, Palette.STONE, Palette.STONE_DARK][corner]
	if near == SAND:
		return [Palette.UI_LIGHT_CREAM, Palette.CREAM, Palette.CREAM, Palette.SAND][corner]
	return [Palette.CREAM, Palette.SAND, Palette.SAND, Palette.WOOD][corner]


static func _tex_at(t: int, wx: int, wy: int) -> Color:
	var img: Image = _tex[t]
	return img.get_pixel(posmod(wx - TEX_SHIFT, TEX), posmod(wy - TEX_SHIFT, TEX))


## [method _edge_noise] from a table built once.
static func _noise_at(wx: int, wy: int) -> float:
	if _noise.is_empty():
		_noise.resize(NOISE_PERIOD * NOISE_PERIOD)
		for y in NOISE_PERIOD:
			for x in NOISE_PERIOD:
				_noise[y * NOISE_PERIOD + x] = _edge_noise(x, y)
	return _noise[posmod(wy, NOISE_PERIOD) * NOISE_PERIOD + posmod(wx, NOISE_PERIOD)]


## Smooth-ish noise in -0.5..0.5: value noise on an 8-texel lattice (lumps a
## few texels wide) plus a little grain in 2x2 blocks. Repeats every
## NOISE_PERIOD texels so mixed cells can be cached.
static func _edge_noise(wx: int, wy: int) -> float:
	const L := NOISE_LATTICE
	const P := NOISE_PERIOD / NOISE_LATTICE
	var gx := floori(wx / float(L))
	var gy := floori(wy / float(L))
	var fx := (posmod(wx, L) + 0.5) / L
	var fy := (posmod(wy, L) + 0.5) / L
	var n00 := (_hash(posmod(gx, P), posmod(gy, P)) % 1024) / 1023.0
	var n10 := (_hash(posmod(gx + 1, P), posmod(gy, P)) % 1024) / 1023.0
	var n01 := (_hash(posmod(gx, P), posmod(gy + 1, P)) % 1024) / 1023.0
	var n11 := (_hash(posmod(gx + 1, P), posmod(gy + 1, P)) % 1024) / 1023.0
	var lump := lerpf(lerpf(n00, n10, fx), lerpf(n01, n11, fx), fy)
	var grain := (_hash(posmod(wx >> 1, 128) + 999, posmod(wy >> 1, 128)) % 1024) / 1023.0
	return lump * 0.85 + grain * 0.15 - 0.5


static func _hash(x: int, y: int) -> int:
	var h := x * 374761393 + y * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


static func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK)))


# --- material textures (seamless, TEX x TEX, generated once) -------------------

## Builds the material textures and noise table now (about 0.1 s, once), so
## the first brush stroke does not pay for it.
static func warm_up() -> void:
	_build_textures()


static func _build_textures() -> void:
	if not _tex.is_empty():
		return
	_noise_at(0, 0)
	_scatter.resize(64 * 64)
	for i in _scatter.size():
		_scatter[i] = 1 if _hash(i % 64 + 300, i / 64 - 300) % 100 < SCATTER_CHANCE else 0
	_tex[DIRT] = _make_dirt()
	_tex[STONE] = _make_cobbles()
	_tex[PLANKS] = _make_planks()
	_tex[SAND] = _make_sand()


static func _value(x: int, y: int, cell: int, salt: int) -> float:
	var p := TEX / cell
	var gx := x / cell
	var gy := y / cell
	var fx := (x % cell + 0.5) / cell
	var fy := (y % cell + 0.5) / cell
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := (_hash(gx % p + salt, gy % p) % 1000) / 1000.0
	var b := (_hash((gx + 1) % p + salt, gy % p) % 1000) / 1000.0
	var c := (_hash(gx % p + salt, (gy + 1) % p) % 1000) / 1000.0
	var d := (_hash((gx + 1) % p + salt, (gy + 1) % p) % 1000) / 1000.0
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _wrap_set(img: Image, x: int, y: int, col: Color) -> void:
	img.set_pixel(posmod(x, TEX), posmod(y, TEX), col)


## Packed dirt: worn darker tracks, clods and small lit pebbles.
static func _make_dirt() -> Image:
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	for y in TEX:
		for x in TEX:
			var n := _value(x, y, 32, 11) * 0.7 + _value(x, y, 16, 12) * 0.3
			var col := Palette.SAND
			if n > 0.62 or (n > 0.59 and (x + y) % 2 == 0):
				col = G.DIRT_WORN
			img.set_pixel(x, y, col)
	for i in 30:       # sunlit grains, 2x1
		var h := _hash(i, 504)
		_wrap_set(img, h % TEX, (h >> 8) % TEX, Palette.CREAM)
		_wrap_set(img, h % TEX + 1, (h >> 8) % TEX, Palette.CREAM)
	for i in 70:       # clods
		var h := _hash(i, 501)
		var x := h % TEX
		var y := (h >> 8) % TEX
		_wrap_set(img, x, y, Palette.WOOD)
		_wrap_set(img, x + 1, y, Palette.WOOD if (h >> 16) % 2 == 0 else G.DIRT_WORN)
	for i in 26:       # pebbles
		var h := _hash(i, 502)
		var x := h % TEX
		var y := (h >> 8) % TEX
		var big := (h >> 16) % 3 == 0
		var w := 3 if big else 2
		for dy in 2:
			for dx in w:
				var col := Palette.STONE
				if dy == 0 and dx < w - 1:
					col = Palette.UI_LIGHT_CREAM if dx == 0 else G.STONE_LIGHT
				elif dy == 1 and dx == w - 1:
					col = G.STONE_SHADE
				_wrap_set(img, x + dx, y + dy, col)
		for dx in range(1, w + 1):
			_wrap_set(img, x + dx, y + 2, Palette.WOOD)     # contact shadow
	return img


## Cobbles 8 texels tall, 8-14 wide, in staggered rows with mortar.
static func _make_cobbles() -> Image:
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	img.fill(Palette.STONE_DARK)
	const RH := 8
	for row in TEX / RH:
		var x := (_hash(row, 601) % 8)
		var start := x
		var k := 0
		while x < start + TEX:
			var w := 8 + _hash(row * 31 + k, 602) % 7
			if start + TEX - (x + w) < 8:
				w = start + TEX - x
			var h := _hash(row * 31 + k, 603)
			var base := Palette.STONE if h % 3 != 0 else G.STONE_WARM
			for ly in RH - 1:
				for lx in w - 1:
					var top := ly == 0
					var bottom := ly == RH - 2
					var lft := lx == 0
					var rgt := lx == w - 2
					if (top or bottom) and (lft or rgt):
						continue                  # rounded corners
					var col := base
					if top or lft:
						col = G.STONE_LIGHT
					elif bottom or rgt:
						col = G.STONE_SHADE
					elif ly == 1 and (lx == 1 or lx == 2) and h % 2 == 0:
						col = Palette.UI_CREAM    # glint
					_wrap_set(img, x + lx, row * RH + ly, col)
			x += w
			k += 1
	return img


## Boards 8 texels tall with seams, staggered joints, nails, grain and knots.
static func _make_planks() -> Image:
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	const BH := 8
	const BL := 64
	for board in TEX / BH:
		var shift := (board * 37 + _hash(board, 701) % 9) % BL
		for ly in BH:
			for x in TEX:
				var jx := posmod(x - shift, BL)
				var col := Palette.WOOD
				if ly == BH - 1 or jx == 0:
					col = Palette.DARK_WOOD
				elif ly == 0 or jx == 1:
					col = G.WOOD_LIGHT
				elif jx == BL - 1:
					col = G.WOOD_GRAIN
				elif (jx == 3 or jx == BL - 3) and (ly == 2 or ly == 5):
					col = Palette.SOIL_DARK       # nail
				img.set_pixel(x, board * BH + ly, col)
		for s in 4:        # grain streaks
			var h := _hash(board * 7 + s, 702)
			var ly := 2 + h % 4
			var x0 := (h >> 8) % TEX
			var length := 6 + (h >> 16) % 16
			for dx in length:
				var x := posmod(x0 + dx, TEX)
				var jx := posmod(x - shift, BL)
				if jx > 1 and jx < BL - 4:
					img.set_pixel(x, board * BH + ly, G.WOOD_GRAIN)
		var hk := _hash(board, 703)
		if hk % 3 == 0:    # knot
			var kx := (hk >> 8) % TEX
			var ky := board * BH + 3
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var jx := posmod(kx + o.x - shift, BL)
				if jx > 2 and jx < BL - 4:
					img.set_pixel(posmod(kx + o.x, TEX), ky + o.y, Palette.DARK_WOOD if o.y == 1 else G.WOOD_GRAIN)
	return img


## Sand with wind ripples (lit crest, soft trough) and the odd shell.
static func _make_sand() -> Image:
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	img.fill(Palette.CREAM)
	for y in TEX:
		for x in TEX:
			var s := y + roundi(2.0 * sin(TAU * x / 64.0) + 1.2 * sin(TAU * x / 32.0 + 1.0))
			var band := posmod(s, 8)
			var ripple := posmod(floori(s / 8.0), TEX / 8)
			if _value(x, ripple * 8 % TEX, 16, 41) < 0.3:
				continue
			if band == 0:
				img.set_pixel(x, y, G.SAND_SHADE)
			elif band == 7:
				img.set_pixel(x, y, Palette.UI_LIGHT_CREAM)
	for i in 5:        # shells
		var h := _hash(i, 801)
		var x := h % TEX
		var y := (h >> 8) % TEX
		_wrap_set(img, x, y, Palette.UI_LIGHT_CREAM)
		_wrap_set(img, x + 1, y, Palette.FLOWER_PINK)
		_wrap_set(img, x, y + 1, Palette.FLOWER_PINK)
		_wrap_set(img, x + 1, y + 1, Palette.FLOWER_RED)
	return img
