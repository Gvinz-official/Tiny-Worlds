class_name IslandRenderer
extends RefCounted
## Draws the whole floating island into one texture from IslandState.
##
## Pipeline (all on a per-pixel byte grid, no anti-aliasing):
## 1. Rasterize land: bilinear field over tile centres, threshold 0.5. This
##    gives rounded convex corners and soft concave ones for any tile shape.
## 2. Extrude: below every land column, a cliff face of CLIFF_DEPTH px, then a
##    tapering rocky underside, deepest under the island's centre.
## 3. Colourize from the master Palette, with deterministic per-pixel noise.
## 4. Outline the silhouette.
## Re-run whenever the island shape changes (rare: plot unlocks).

const TILE := 16
const HALF_TILE := 8
const MARGIN := 2
const CLIFF_DEPTH := 12
const UNDER_MAX := 104
const UNDER_MIN := 5
const TUFT_CELL := 10
const TUFT_CHANCE := 45   # percent of cells that get a tuft

enum Kind { EMPTY, LAND, CLIFF, UNDER, OUTLINE }


class Result:
	var image: Image
	## World-space pixel position of the image's top-left corner.
	var origin: Vector2i


var _w := 0
var _h := 0
var _origin := Vector2i.ZERO
var _kind := PackedByteArray()
var _depth := PackedInt32Array()
var _under_len := PackedInt32Array()
var _seed := 0


func render(state: IslandState) -> Result:
	var rect := state.land_rect()
	_seed = state.island_seed
	_origin = rect.position * TILE - Vector2i(MARGIN, MARGIN)
	_w = rect.size.x * TILE + MARGIN * 2
	_h = rect.size.y * TILE + MARGIN * 2 + CLIFF_DEPTH + UNDER_MAX + 8
	_kind = PackedByteArray()
	_kind.resize(_w * _h)
	_depth = PackedInt32Array()
	_depth.resize(_w * _h)
	_under_len = PackedInt32Array()
	_under_len.resize(_w)

	_rasterize_land(state, rect)
	_extrude(rect)
	var result := Result.new()
	result.origin = _origin
	result.image = Image.create_from_data(_w, _h, false, Image.FORMAT_RGBA8, _colorize())
	return result


## Kind of the pixel at world pixel [param world_px] after the last render.
func kind_at(world_px: Vector2i) -> int:
	var l := world_px - _origin
	if l.x < 0 or l.y < 0 or l.x >= _w or l.y >= _h:
		return Kind.EMPTY
	return _kind[l.y * _w + l.x]


# --- 1. land -----------------------------------------------------------------

func _rasterize_land(state: IslandState, rect: Rect2i) -> void:
	# Cache land flags for the rect plus a 1-tile border.
	var cw := rect.size.x + 2
	var ch := rect.size.y + 2
	var land := PackedByteArray()
	land.resize(cw * ch)
	for ty in ch:
		for tx in cw:
			if state.is_land(Vector2i(rect.position.x + tx - 1, rect.position.y + ty - 1)):
				land[ty * cw + tx] = 1

	# Dual grid: cell (i, j) spans the four tile centres (i,j)..(i+1,j+1).
	for cj in ch - 1:
		for ci in cw - 1:
			var a := land[cj * cw + ci]
			var b := land[cj * cw + ci + 1]
			var c := land[(cj + 1) * cw + ci]
			var d := land[(cj + 1) * cw + ci + 1]
			var total := a + b + c + d
			if total == 0:
				continue
			# Top-left world pixel of this cell = centre of tile (i, j).
			var wx0 := (rect.position.x + ci - 1) * TILE + HALF_TILE
			var wy0 := (rect.position.y + cj - 1) * TILE + HALF_TILE
			for ky in TILE:
				var ly := wy0 + ky - _origin.y
				if ly < 0 or ly >= _h:
					continue
				var fv := (ky + 0.5) / TILE
				for kx in TILE:
					var lx := wx0 + kx - _origin.x
					if lx < 0 or lx >= _w:
						continue
					if total < 4:
						var fu := (kx + 0.5) / TILE
						var f := a * (1.0 - fu) * (1.0 - fv) + b * fu * (1.0 - fv) \
							+ c * (1.0 - fu) * fv + d * fu * fv
						if f < 0.5:
							continue
					_kind[ly * _w + lx] = Kind.LAND


# --- 2. cliff + underside ----------------------------------------------------

func _extrude(rect: Rect2i) -> void:
	var cx := (rect.position.x + rect.size.x * 0.5) * TILE
	var half_w := rect.size.x * TILE * 0.5
	var max_depth := minf(UNDER_MAX, half_w * 0.55)
	for lx in _w:
		var wx := _origin.x + lx
		var nx := absf((wx + 0.5 - cx) / half_w)
		var profile := pow(maxf(0.0, 1.0 - pow(nx, 1.6)), 1.5)
		var jag := (_hash(floori(wx / 3.0), 77) % 5) - 2
		_under_len[lx] = maxi(UNDER_MIN, int(UNDER_MIN + (max_depth - UNDER_MIN) * profile) + jag)

		var since := -1
		for ly in _h:
			var idx := ly * _w + lx
			if _kind[idx] == Kind.LAND:
				since = 0
			elif since >= 0:
				since += 1
				if since <= CLIFF_DEPTH:
					_kind[idx] = Kind.CLIFF
					_depth[idx] = since
				elif since <= CLIFF_DEPTH + _under_len[lx]:
					_kind[idx] = Kind.UNDER
					_depth[idx] = since - CLIFF_DEPTH
				else:
					since = -1


# --- 3 + 4. colour -----------------------------------------------------------

func _colorize() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(_w * _h * 4)
	for ly in _h:
		for lx in _w:
			var idx := ly * _w + lx
			var k := _kind[idx]
			if k == Kind.EMPTY:
				continue
			var wx := _origin.x + lx
			var wy := _origin.y + ly
			var col: Color
			match k:
				Kind.LAND:
					col = _land_color(lx, ly, wx, wy)
				Kind.CLIFF:
					col = _cliff_color(lx, ly, wx, _depth[idx])
				_:
					col = _under_color(lx, wx, wy, _depth[idx])
			_put(data, idx, col)

	_draw_tufts(data)

	# Outline: transparent pixels touching the silhouette.
	for ly in _h:
		for lx in _w:
			var idx := ly * _w + lx
			if _kind[idx] != Kind.EMPTY:
				continue
			if _solid(lx - 1, ly) or _solid(lx + 1, ly) or _solid(lx, ly - 1) or _solid(lx, ly + 1):
				_kind[idx] = Kind.OUTLINE
				_put(data, idx, Palette.UI_DARK)
	return data


func _land_color(lx: int, ly: int, wx: int, wy: int) -> Color:
	if not _is_kind(lx, ly + 1, Kind.LAND):
		return Palette.DEEP_GREEN
	if not _is_kind(lx, ly + 2, Kind.LAND):
		return Palette.FOREST
	if not _is_kind(lx, ly - 1, Kind.LAND):
		return Palette.LIGHT_GREEN
	# Large soft patches, drawn as a sparse 1-in-8 staggered dither so they
	# read as gentle variation rather than shapes.
	if wx % 4 == 0 and wy % 4 == (wx >> 2) % 2 * 2:
		var patch := _value_noise(wx, wy, 32.0)
		if patch > 0.7:
			return Palette.LIGHT_GREEN
		if patch < 0.25:
			return Palette.FOREST
	var n := _hash(wx, wy) % 1000
	if n < 3:
		return Palette.LIGHT_GREEN
	if n < 6:
		return Palette.FOREST
	return Palette.GRASS


## Sparse grass tufts: small "v" blades, dark on normal grass and light in
## meadow patches. One candidate per TUFT_CELL px cell.
func _draw_tufts(data: PackedByteArray) -> void:
	var cell := TUFT_CELL
	var x0 := floori(_origin.x / float(cell))
	var y0 := floori(_origin.y / float(cell))
	var x1 := floori((_origin.x + _w) / float(cell))
	var y1 := floori((_origin.y + _h) / float(cell))
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var h := _hash(cx + 7919, cy - 7919)
			if h % 100 >= TUFT_CHANCE:
				continue
			var wx := cx * cell + 1 + (h >> 7) % (cell - 3)
			var wy := cy * cell + 2 + (h >> 14) % (cell - 3)
			var lx := wx - _origin.x
			var ly := wy - _origin.y
			# Every blade pixel, plus a row below, must be interior grass.
			if not (_is_kind(lx, ly - 1, Kind.LAND) and _is_kind(lx + 2, ly - 1, Kind.LAND)
					and _is_kind(lx + 1, ly + 3, Kind.LAND) and _is_kind(lx - 1, ly, Kind.LAND)
					and _is_kind(lx + 3, ly, Kind.LAND)):
				continue
			var light := _value_noise(wx, wy, 32.0) > 0.7
			var blade := Palette.FOREST if not light else Palette.LIGHT_GREEN
			_put(data, (ly - 1) * _w + lx, blade)
			_put(data, ly * _w + lx + 1, blade)
			_put(data, (ly - 1) * _w + lx + 2, blade)
			if (h >> 21) % 3 == 0:   # some tufts get a second, offset blade
				_put(data, (ly + 1) * _w + lx + 2, blade)
				_put(data, ly * _w + lx + 3, blade)


func _cliff_color(lx: int, ly: int, wx: int, s: int) -> Color:
	var drip := _hash(wx, 7) % 4
	if s <= drip:
		return Palette.DEEP_GREEN
	if s >= CLIFF_DEPTH - 1:
		return Palette.SOIL_DARK
	if not _solid(lx + 1, ly):
		return Palette.SOIL_DARK
	var band := (s + _hash(floori(wx / 4.0), 3) % 3) % 5 == 0
	if band and _hash(wx, 9) % 6 != 0:
		return Palette.SOIL_DARK
	if not _solid(lx - 1, ly):
		return Palette.WOOD
	return Palette.SOIL


func _under_color(lx: int, wx: int, wy: int, s: int) -> Color:
	if s <= 1:
		return Palette.SOIL_DEEP          # shadow under the cliff lip
	var root_len := 3 + _hash(wx, 13) % 7
	if _hash(wx, 11) % 23 == 0 and s <= root_len:
		return Palette.DARK_WOOD
	var t := float(s) / float(_under_len[lx])
	var n := _hash(wx, wy) % 211
	if t < 0.7 and n == 0:
		return Palette.STONE
	if t < 0.7 and n == 1:
		return Palette.STONE_DARK
	if t < 0.45:
		return Palette.SOIL_DARK
	if t < 0.6:
		return Palette.SOIL_DARK if (wx + wy) % 2 == 0 else Palette.SOIL_DEEP
	return Palette.SOIL_DEEP


# --- helpers -------------------------------------------------------------------

func _solid(lx: int, ly: int) -> bool:
	if lx < 0 or ly < 0 or lx >= _w or ly >= _h:
		return false
	var k := _kind[ly * _w + lx]
	return k != Kind.EMPTY and k != Kind.OUTLINE


func _is_kind(lx: int, ly: int, kind: int) -> bool:
	if lx < 0 or ly < 0 or lx >= _w or ly >= _h:
		return false
	return _kind[ly * _w + lx] == kind


## Smooth 2D value noise in [0, 1) with the given cell size (pixels).
func _value_noise(x: int, y: int, cell: float) -> float:
	var px := x / cell
	var py := y / cell
	var ix := floori(px)
	var iy := floori(py)
	var fx := px - ix
	var fy := py - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := _hash01(ix, iy)
	var b := _hash01(ix + 1, iy)
	var c := _hash01(ix, iy + 1)
	var d := _hash01(ix + 1, iy + 1)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


func _hash01(x: int, y: int) -> float:
	return float(IslandState.hash_tile(x, y, _seed + 991) & 0xFFFF) / 65536.0


func _hash(x: int, y: int) -> int:
	return IslandState.hash_tile(x, y, _seed)


static func _put(data: PackedByteArray, idx: int, col: Color) -> void:
	var o := idx * 4
	data[o] = col.r8
	data[o + 1] = col.g8
	data[o + 2] = col.b8
	data[o + 3] = 255
