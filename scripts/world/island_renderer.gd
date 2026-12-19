class_name IslandRenderer
extends RefCounted
## Draws the whole floating island into one texture from IslandState, at
## ArtScale.DENSITY texels per world unit (a 16-unit tile = 32x32 texels).
## Show the image with scale ArtScale.SPRITE_SCALE at [member Result.origin].
##
## Built for speed (an island can be 2000+ texels wide): big areas are made
## with Image fills and blits, GDScript only touches edge texels.
## 1. Land mask: bilinear field over tile centres, threshold 0.5, stamped
##    per dual-grid cell from 16 cached 32x32 masks (rounded corners).
## 2. Column runs of land; below each run a cliff face of CLIFF_DEPTH, then
##    a tapering rocky underside, deepest under the island's centre.
## 3. Grass top: base tone, soft tonal patches, tiled lit blade clusters,
##    flower and clover clumps, masked to the land.
## 4. Cliff strata and faceted rock are blitted column by column from cached
##    textures, draped along the coast.
## 5. Edges: lit north/west rim, shaded east rim, grass overhang over the
##    cliff, lit/shaded cliff sides, selective outline. Light from top-left.
## Re-run whenever the island shape changes (rare: plot unlocks).

const TILE := 16
const HALF_TILE := 8
## Texels per world unit and per tile edge.
const DENSITY := ArtScale.DENSITY
const TILE_TX := TILE * DENSITY
## World units around the land rect.
const MARGIN := 2
## Cliff face and underside, in world units.
const CLIFF_DEPTH := 12
const UNDER_MAX := 104
const UNDER_MIN := 5
const CLIFF_TX := CLIFF_DEPTH * DENSITY
const UNDER_TX := UNDER_MAX * DENSITY
## Width of the tiled strata / rock / blade textures (texels).
const STRIP := 256
## The rock texture follows a smoothed coast line (not every step of it),
## so facets stay unskewed: SKEW rows of slack above and below.
const SKEW := 48
const ROCK_H := UNDER_TX + SKEW * 2
const SMOOTH := 40
const BLADES := 256
const PATCH_CELL := 88
const DETAIL_CELL := 44

enum Kind { EMPTY, LAND, CLIFF, UNDER, OUTLINE }

const G := preload("res://scripts/art/ground_palette.gd")


class Result:
	var image: Image
	## World-space position of the image's top-left corner.
	var origin: Vector2i

	## Image size in world units.
	func world_size() -> Vector2:
		return Vector2(image.get_size()) / float(ArtScale.DENSITY)


# Cached art (shared by every render).
static var _stamps: Array[Image] = []
static var _stamp_cols: Array = []          # cfg -> Array[PackedInt32Array]
static var _cliff_tex: Image
static var _rock_tex: Image
static var _blades_tex: Image
static var _patches: Array[Image] = []      # light ones first, then dark
static var _details: Array[Image] = []

var _w := 0              # texels
var _h := 0
var _htop := 0           # rows that can hold land
var _origin := Vector2i.ZERO   # world units
var _land := PackedByteArray()          # _w * _htop, 255 = land
var _runs: Array[PackedInt32Array] = []  # per column: land [top, end) pairs
var _ext: Array[PackedInt32Array] = []   # per column: [cliff, under, end] triples
var _solid: Array[PackedInt32Array] = [] # per column: solid [top, end) pairs
var _seed := 0


func render(state: IslandState) -> Result:
	_build_cache()
	var rect := state.land_rect()
	_seed = state.island_seed
	_origin = rect.position * TILE - Vector2i(MARGIN, MARGIN)
	_w = (rect.size.x * TILE + MARGIN * 2) * DENSITY
	_htop = (rect.size.y * TILE + MARGIN * 2) * DENSITY
	_h = _htop + CLIFF_TX + UNDER_TX + 8 * DENSITY

	var mask := _rasterize_land(state, rect)
	_extrude(rect)
	var image := Image.create(_w, _h, false, Image.FORMAT_RGBA8)
	image.blit_rect_mask(_grass_layer(), mask, Rect2i(0, 0, _w, _htop), Vector2i.ZERO)
	_draw_cliffs(image)
	_draw_land_edges(image)
	_draw_sides_and_outline(image)
	var result := Result.new()
	result.origin = _origin
	result.image = image
	return result


## Kind at world position [param world_px] after the last render.
func kind_at(world_px: Vector2i) -> int:
	var l := (world_px - _origin) * DENSITY + Vector2i(DENSITY / 2, DENSITY / 2)
	return _kind_local(l.x, l.y)


## Kind at texel [param texel] in world texel coordinates (world * DENSITY).
func kind_at_texel(texel: Vector2i) -> int:
	var l := texel - _origin * DENSITY
	return _kind_local(l.x, l.y)


func _kind_local(lx: int, ly: int) -> int:
	if lx < 0 or ly < 0 or lx >= _w or ly >= _h:
		return Kind.EMPTY
	if ly < _htop and _land[ly * _w + lx] != 0:
		return Kind.LAND
	var ext := _ext[lx]
	for i in range(0, ext.size(), 3):
		if ly >= ext[i] and ly < ext[i + 1]:
			return Kind.CLIFF
		if ly >= ext[i + 1] and ly < ext[i + 2]:
			return Kind.UNDER
	return Kind.EMPTY


# --- 1. land -----------------------------------------------------------------

func _rasterize_land(state: IslandState, rect: Rect2i) -> Image:
	var cw := rect.size.x + 2
	var ch := rect.size.y + 2
	var land := PackedByteArray()
	land.resize(cw * ch)
	for ty in ch:
		for tx in cw:
			if state.is_land(Vector2i(rect.position.x + tx - 1, rect.position.y + ty - 1)):
				land[ty * cw + tx] = 1
	# Dual grid: cell (i, j) spans the centres of tiles (i, j)..(i+1, j+1).
	var qw := cw - 1
	var qh := ch - 1
	var cfg := PackedByteArray()
	cfg.resize(qw * qh)
	for cj in qh:
		for ci in qw:
			cfg[cj * qw + ci] = land[cj * cw + ci] | land[cj * cw + ci + 1] << 1 \
				| land[(cj + 1) * cw + ci] << 2 | land[(cj + 1) * cw + ci + 1] << 3
	var qx0 := ((rect.position.x - 1) * TILE + HALF_TILE - _origin.x) * DENSITY
	var qy0 := ((rect.position.y - 1) * TILE + HALF_TILE - _origin.y) * DENSITY

	var mask := Image.create(_w, _htop, false, Image.FORMAT_RGBA8)
	for cj in qh:
		var y0 := qy0 + cj * TILE_TX
		var run_start := -1
		for ci in qw + 1:
			var c := cfg[cj * qw + ci] if ci < qw else 0
			if c == 15:
				if run_start < 0:
					run_start = ci
				continue
			if run_start >= 0:
				mask.fill_rect(Rect2i(qx0 + run_start * TILE_TX, y0, (ci - run_start) * TILE_TX, TILE_TX), Color.WHITE)
				run_start = -1
			if c != 0 and ci < qw:
				mask.blit_rect(_stamps[c], Rect2i(0, 0, TILE_TX, TILE_TX), Vector2i(qx0 + ci * TILE_TX, y0))
	var r8 := mask.duplicate() as Image
	r8.convert(Image.FORMAT_R8)
	_land = r8.get_data()

	# Land runs per texel column, from the cell configs.
	_runs.resize(_w)
	for lx in _w:
		_runs[lx] = PackedInt32Array()
	for ci in qw:
		for kx in TILE_TX:
			var lx := qx0 + ci * TILE_TX + kx
			if lx < 0 or lx >= _w:
				continue
			var runs := PackedInt32Array()
			var open := -1
			for cj in qh:
				var y0 := qy0 + cj * TILE_TX
				var c := cfg[cj * qw + ci]
				if c == 15:
					if open < 0:
						open = y0
					continue
				var segs: PackedInt32Array = _stamp_cols[c][kx] if c != 0 else PackedInt32Array()
				if segs.is_empty() or segs[0] != 0:
					if open >= 0:
						runs.append(open)
						runs.append(y0)
						open = -1
				for s in range(0, segs.size(), 2):
					if not (segs[s] == 0 and open >= 0):
						open = y0 + segs[s]
					if segs[s + 1] < TILE_TX:
						runs.append(open)
						runs.append(y0 + segs[s + 1])
						open = -1
			if open >= 0:
				runs.append(open)
				runs.append(qy0 + qh * TILE_TX)
			for i in runs.size():
				runs[i] = clampi(runs[i], 0, _htop)
			_runs[lx] = runs
	return mask


# --- 2. cliff + underside ----------------------------------------------------

func _extrude(rect: Rect2i) -> void:
	var cx := (rect.position.x + rect.size.x * 0.5) * TILE * DENSITY
	var half_w := rect.size.x * TILE * DENSITY * 0.5
	var max_depth := minf(UNDER_TX, half_w * 0.55)
	var min_depth := UNDER_MIN * DENSITY
	_ext.resize(_w)
	_solid.resize(_w)
	for lx in _w:
		var wx := _origin.x * DENSITY + lx
		var nx := absf((wx + 0.5 - cx) / half_w)
		var profile := pow(maxf(0.0, 1.0 - pow(nx, 1.6)), 1.5)
		# Jagged bottom: small steps per 3-texel group plus a few deeper spikes.
		var jag := (_hash(floori(wx / 3.0), 77) % 5) - 2
		if _hash(floori(wx / 5.0), 78) % 9 == 0:
			jag += 4 + _hash(wx, 79) % 3
		var under_len := maxi(min_depth, int(min_depth + (max_depth - min_depth) * profile) + jag)
		var runs := _runs[lx]
		var ext := PackedInt32Array()
		var solid := PackedInt32Array()
		for i in range(0, runs.size(), 2):
			var bottom := runs[i + 1]
			var next_top := runs[i + 2] if i + 2 < runs.size() else _h
			var cliff_end := mini(bottom + CLIFF_TX, next_top)
			var end := cliff_end
			if cliff_end == bottom + CLIFF_TX:
				end = mini(cliff_end + under_len, mini(next_top, _h - 2))
			ext.append(bottom)
			ext.append(cliff_end)
			ext.append(end)
			if not solid.is_empty() and solid[solid.size() - 1] == runs[i]:
				solid[solid.size() - 1] = end
			else:
				solid.append(runs[i])
				solid.append(end)
		_ext[lx] = ext
		_solid[lx] = solid


# --- 3. grass ----------------------------------------------------------------

func _grass_layer() -> Image:
	var top := Image.create(_w, _htop, false, Image.FORMAT_RGBA8)
	top.fill(Palette.GRASS)
	var wx0 := _origin.x * DENSITY
	var wy0 := _origin.y * DENSITY
	# Soft tonal patches.
	_scatter(top, _patches, PATCH_CELL, 50, 101)
	# Lit blade clusters, tiled in world texel space.
	var ox := posmod(wx0, BLADES)
	var oy := posmod(wy0, BLADES)
	for by in range(-oy, _htop, BLADES):
		for bx in range(-ox, _w, BLADES):
			top.blit_rect_mask(_blades_tex, _blades_tex, Rect2i(0, 0, BLADES, BLADES), Vector2i(bx, by))
	# Flowers and clover.
	_scatter(top, _details, DETAIL_CELL, 30, 202)
	return top


## Stamps [param stamps] on [param img], at most one per [param cell] texels
## of world space, with [param chance] percent.
func _scatter(img: Image, stamps: Array[Image], cell: int, chance: int, salt: int) -> void:
	var wx0 := _origin.x * DENSITY
	var wy0 := _origin.y * DENSITY
	for cy in range(floori(wy0 / float(cell)) - 1, floori((wy0 + _htop) / float(cell)) + 1):
		for cx in range(floori(wx0 / float(cell)) - 1, floori((wx0 + _w) / float(cell)) + 1):
			var h := _hash(cx * 31 + salt, cy * 17 - salt)
			if h % 100 >= chance:
				continue
			var stamp := stamps[(h >> 8) % stamps.size()]
			var px := cx * cell + (h >> 12) % maxi(1, cell - stamp.get_width() / 2) - wx0
			var py := cy * cell + (h >> 18) % maxi(1, cell - stamp.get_height() / 2) - wy0
			img.blit_rect_mask(stamp, stamp, Rect2i(Vector2i.ZERO, stamp.get_size()), Vector2i(px, py))


# --- 4. cliff and rock -------------------------------------------------------

func _draw_cliffs(img: Image) -> void:
	var wx0 := _origin.x * DENSITY
	# Smoothed top of the underside (first run of each column).
	var tops := PackedFloat32Array()
	tops.resize(_w + 1)
	var last := float(_htop)
	for lx in _w:
		if _ext[lx].size() >= 3:
			last = _ext[lx][1]
		tops[lx + 1] = tops[lx] + last
	for lx in _w:
		var ext := _ext[lx]
		var wx := wx0 + lx
		var tx := posmod(wx, STRIP)
		var a := maxi(0, lx - SMOOTH)
		var b := mini(_w, lx + SMOOTH + 1)
		var base := roundi((tops[b] - tops[a]) / (b - a))
		for i in range(0, ext.size(), 3):
			var cliff := ext[i + 1] - ext[i]
			if cliff > 0:
				img.blit_rect(_cliff_tex, Rect2i(tx, 0, 1, cliff), Vector2i(lx, ext[i]))
			var under := ext[i + 2] - ext[i + 1]
			if under > 0:
				var row := clampi(ext[i + 1] - base + SKEW, 0, ROCK_H - under)
				img.blit_rect(_rock_tex, Rect2i(tx, row, 1, under), Vector2i(lx, ext[i + 1]))
				# Soil seam under the cliff, and the odd dangling root.
				var top := ext[i + 1]
				_put(img, lx, top, Palette.SOIL_DEEP)
				_put(img, lx, top + 1, Palette.SOIL_DEEP if wx % 2 == 0 else G.ROCK_DEEP)
				if under > 8 and (wx + top) % 2 == 0:
					_put(img, lx, top + 2, Palette.SOIL_DEEP)
				var h := _hash(wx, 13)
				if h % 19 == 0:
					var length := mini(4 + (h >> 8) % 12, under - 4)
					for k in length:
						_put(img, lx, top + 1 + k, Palette.DARK_WOOD if k < length - 2 else Palette.SOIL_DARK)
				# Darker rock toward the tip, deepest shade on the last rows.
				var end := ext[i + 2]
				_put(img, lx, end - 1, G.ROCK_DEEP)
				if under > 6:
					_put(img, lx, end - 2, G.ROCK_DEEP if (lx + end) % 2 == 0 else Palette.SOIL_DEEP)
					_put(img, lx, end - 3, Palette.SOIL_DEEP)


# --- 5. edges ----------------------------------------------------------------

func _draw_land_edges(img: Image) -> void:
	var wx0 := _origin.x * DENSITY
	# North rim and south lip with grass overhang, per column.
	for lx in _w:
		var runs := _runs[lx]
		var ext := _ext[lx]
		var wx := wx0 + lx
		for i in range(0, runs.size(), 2):
			var top := runs[i]
			var bottom := runs[i + 1]
			if bottom - top < 4:
				continue
			_put(img, lx, top, Palette.SOFT_GREEN)
			_put(img, lx, top + 1, Palette.LIGHT_GREEN)
			if _hash(wx >> 1, 5) % 3 == 0:
				_put(img, lx, top + 2, G.GRASS_LIGHT)
			# Rounded lip catching the light, then grass hanging over the cliff.
			_put(img, lx, bottom - 3, G.GRASS_LIGHT)
			_put(img, lx, bottom - 2, Palette.GRASS)
			_put(img, lx, bottom - 1, G.GRASS_DARK)
			var room := ext[i / 2 * 3 + 1] - bottom
			var hang := mini(_overhang(wx), room - 1)
			for k in hang:
				var col := Palette.FOREST
				if k == hang - 1:
					col = Palette.DARKEST_GREEN
				elif k == hang - 2:
					col = Palette.DEEP_GREEN
				elif k == 0:
					col = G.GRASS_DARK
				_put(img, lx, bottom + k, col)
			# Shadow of the overhang on the soil.
			if room > hang + 2:
				_put(img, lx, bottom + hang, Palette.SOIL_DEEP)
				_put(img, lx, bottom + hang + 1, Palette.SOIL_DARK)
	# West rim lit, east rim shaded, per row.
	for ly in _htop:
		var row := ly * _w
		var pos := row
		var row_end := row + _w
		while pos < row_end:
			var s := _land.find(255, pos)
			if s < 0 or s >= row_end:
				break
			var e := _land.find(0, s)
			if e < 0 or e > row_end:
				e = row_end
			var x0 := s - row
			var x1 := e - row
			if x1 - x0 >= 4:
				_put_if_grass(img, x0, ly, Palette.LIGHT_GREEN)
				_put_if_grass(img, x0 + 1, ly, G.GRASS_LIGHT)
				_put_if_grass(img, x1 - 1, ly, Palette.FOREST)
				_put_if_grass(img, x1 - 2, ly, G.GRASS_DARK)
			pos = e


## Overhang length below the south lip at world texel column [param wx]:
## rounded tongues 4-7 texels wide.
func _overhang(wx: int) -> int:
	var seg := floori(wx / 6.0)
	var p := posmod(wx, 6)
	var amp := _hash(seg, 41) % 4
	var shape: int = [0, 1, 2, 2, 1, 0][p]
	return 2 + mini(shape, amp) + (1 if amp == 3 and (p == 2 or p == 3) else 0)


## Lit left sides and shaded right sides of cliff and rock, and the outline.
func _draw_sides_and_outline(img: Image) -> void:
	var empty := PackedInt32Array()
	for lx in _w:
		var solid := _solid[lx]
		if solid.is_empty():
			continue
		var left: PackedInt32Array = _solid[lx - 1] if lx > 0 else empty
		var right: PackedInt32Array = _solid[lx + 1] if lx + 1 < _w else empty
		var lit := _subtract(solid, left)
		for i in range(0, lit.size(), 2):
			for y in range(lit[i], lit[i + 1]):
				var k := _kind_local(lx, y)
				if k == Kind.CLIFF:
					_put(img, lx, y, G.SOIL_LIGHT)
				elif k == Kind.UNDER:
					_put(img, lx, y, G.ROCK_LIGHT)
				_put(img, lx - 1, y, _outline_for(k))
		var shade := _subtract(solid, right)
		for i in range(0, shade.size(), 2):
			for y in range(shade[i], shade[i + 1]):
				var k := _kind_local(lx, y)
				if k == Kind.CLIFF:
					_put(img, lx, y, Palette.SOIL_DARK)
				elif k == Kind.UNDER:
					_put(img, lx, y, G.ROCK_DEEP)
				_put(img, lx + 1, y, _outline_for(k))
		for i in range(0, solid.size(), 2):
			_put(img, lx, solid[i] - 1, _outline_for(Kind.LAND))
			_put(img, lx, solid[i + 1], _outline_for(_kind_local(lx, solid[i + 1] - 1)))


static func _outline_for(kind: int) -> Color:
	match kind:
		Kind.LAND:
			return Palette.DARKEST_GREEN
		Kind.CLIFF:
			return Palette.SOIL_DEEP
	return G.ROCK_OUTLINE


## Intervals of [param a] not covered by [param b] (both sorted [s, e) pairs).
static func _subtract(a: PackedInt32Array, b: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var j := 0
	for i in range(0, a.size(), 2):
		var s := a[i]
		var e := a[i + 1]
		while j < b.size() and b[j + 1] <= s:
			j += 2
		var k := j
		while s < e:
			if k >= b.size() or b[k] >= e:
				out.append(s)
				out.append(e)
				break
			if b[k] > s:
				out.append(s)
				out.append(b[k])
			s = maxi(s, b[k + 1])
			k += 2
	return out


func _put(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < _w and y < _h:
		img.set_pixel(x, y, col)


func _put_if_grass(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and x < _w and _land[y * _w + x] != 0:
		img.set_pixel(x, y, col)


func _hash(x: int, y: int) -> int:
	return IslandState.hash_tile(x, y, _seed)


# --- cached art ----------------------------------------------------------------

static func _build_cache() -> void:
	if not _stamps.is_empty():
		return
	_build_stamps()
	_cliff_tex = _make_cliff()
	_rock_tex = _make_rock()
	_blades_tex = _make_blades()
	_make_patches()
	_make_details()


static func _build_stamps() -> void:
	for cfg in 16:
		var img := Image.create(TILE_TX, TILE_TX, false, Image.FORMAT_RGBA8)
		var cols: Array[PackedInt32Array] = []
		var a := cfg & 1
		var b := (cfg >> 1) & 1
		var c := (cfg >> 2) & 1
		var d := (cfg >> 3) & 1
		for kx in TILE_TX:
			var segs := PackedInt32Array()
			var open := -1
			var fu := (kx + 0.5) / TILE_TX
			for ky in TILE_TX:
				var fv := (ky + 0.5) / TILE_TX
				var f := a * (1.0 - fu) * (1.0 - fv) + b * fu * (1.0 - fv) + c * (1.0 - fu) * fv + d * fu * fv
				if f >= 0.5:
					img.set_pixel(kx, ky, Color.WHITE)
					if open < 0:
						open = ky
				elif open >= 0:
					segs.append(open)
					segs.append(ky)
					open = -1
			if open >= 0:
				segs.append(open)
				segs.append(TILE_TX)
			cols.append(segs)
		_stamps.append(img)
		_stamp_cols.append(cols)


static func _ah(x: int, y: int) -> int:
	return IslandState.hash_tile(x, y, 4242)


## Soil strata: wavy bands, embedded pebbles and hanging roots.
static func _make_cliff() -> Image:
	var img := Image.create(STRIP, CLIFF_TX, false, Image.FORMAT_RGBA8)
	for x in STRIP:
		var t := TAU * x / STRIP
		var wave := roundi(1.2 * sin(t * 3.0) + 0.8 * sin(t * 7.0 + 1.3))
		for y in CLIFF_TX:
			var s := y + wave
			var col := Palette.SOIL
			if s >= 6 and s < 11:
				col = G.SOIL_LIGHT
			elif s == 5 or s == 11:
				col = Palette.SOIL_DARK if (x + y) % 3 != 0 or s == 11 else Palette.SOIL
			elif s >= 16 and s < 19:
				col = Palette.SOIL_DARK
			elif s >= 19:
				col = Palette.SOIL_DARK if (x + y) % 2 == 0 and s < 21 else Palette.SOIL_DEEP
			if y >= CLIFF_TX - 2:
				col = Palette.SOIL_DEEP
			img.set_pixel(x, y, col)
	# Pebbles: lit top-left, shaded bottom-right.
	for i in 26:
		var h := _ah(i, 1)
		var px := h % STRIP
		var py := 3 + (h >> 9) % (CLIFF_TX - 8)
		var w := 2 + (h >> 15) % 3
		var ht := 2 + (h >> 18) % 2
		for dy in ht:
			for dx in w:
				var col := Palette.STONE
				if dx == 0 or dy == 0:
					col = G.STONE_LIGHT
				if dx == w - 1 or dy == ht - 1:
					col = Palette.STONE_DARK
				if (dx == 0 or dx == w - 1) and (dy == 0 or dy == ht - 1) and w > 2:
					continue
				img.set_pixel((px + dx) % STRIP, py + dy, col)
	# Roots hanging from the grass.
	for i in 14:
		var h := _ah(i, 2)
		var x := h % STRIP
		var length := 5 + (h >> 10) % 9
		for y in length:
			if y > 2 and (h >> (y % 16)) & 3 == 0:
				x = (x + (1 if (h >> 20) & 1 else STRIP - 1)) % STRIP
			img.set_pixel(x, 2 + y, Palette.DARK_WOOD if y < length - 2 else Palette.SOIL_DARK)
	return img


## Underside rock: facets with lit top-left and shaded bottom-right borders,
## darker with depth (rows SKEW .. SKEW + UNDER_TX are the nominal depth).
static func _make_rock() -> Image:
	var img := Image.create(STRIP, ROCK_H, false, Image.FORMAT_RGBA8)
	const CW := 16
	const CH := 14
	var gw := STRIP / CW
	var gh := ROCK_H / CH + 2
	var seeds := PackedVector2Array()
	seeds.resize(gw * gh)
	for gy in gh:
		for gx in gw:
			var h := _ah(gx, gy + 100)
			seeds[gy * gw + gx] = Vector2(gx * CW + 2 + h % (CW - 4), gy * CH + 2 + (h >> 8) % (CH - 4))
	var ramp: Array[Color] = [G.ROCK_LIGHT, G.ROCK_MID, G.ROCK_MID, Palette.SOIL_DEEP, G.ROCK_DEEP]
	for y in ROCK_H:
		var gy := y / CH
		for x in STRIP:
			var gx := x / CW
			var best := 1e9
			var second := 1e9
			var bi := 0
			for oy in range(-1, 2):
				var sy := gy + oy
				if sy < 0 or sy >= gh:
					continue
				for ox in range(-1, 2):
					var sx := posmod(gx + ox, gw)
					var sp := seeds[sy * gw + sx]
					var dx := x - sp.x
					if ox == -1 and gx == 0:
						dx += STRIP
					elif ox == 1 and gx == gw - 1:
						dx -= STRIP
					var dy := y - sp.y
					var d := dx * dx * 0.8 + dy * dy
					if d < best:
						second = best
						best = d
						bi = sy * gw + sx
					elif d < second:
						second = d
			var depth := clampf(float(y - SKEW) / UNDER_TX, 0.0, 1.0)
			var shade := clampi(int(depth * 3.0 + (_ah(bi, 7) % 100) / 100.0 * 1.1), 0, 4)
			var col := ramp[shade]
			var edge := sqrt(second) - sqrt(best)
			if edge < 1.1:
				var sp := seeds[bi]
				var dx := x - sp.x
				if dx > STRIP / 2.0:
					dx -= STRIP
				elif dx < -STRIP / 2.0:
					dx += STRIP
				var up_left := dx + (y - sp.y) * 1.3 < 0.0
				if not up_left:
					col = G.ROCK_OUTLINE if shade >= 3 else ramp[mini(4, shade + 1)]
				elif edge < 0.6:
					col = ramp[maxi(0, shade - 1)]
			img.set_pixel(x, y, col)
	return img


## Tiled blade clusters (transparent elsewhere): lit tips, dark bases.
static func _make_blades() -> Image:
	var img := Image.create(BLADES, BLADES, false, Image.FORMAT_RGBA8)
	var tufts: Array = [
		["L...L", "l.L.l", "dLl.d", ".dfd."],
		[".L.", "Ll.", "ldL", ".dd"],
		["L.L.L", "l.l.l", "dldld", ".fff."],
		["L.L", "dld"],
		["L..", "lL.", "dlL", ".dd"],
		["f..f", "d.fd", ".dd."],
		[".L..", "Ll.L", "dldl", ".fd."],
	]
	var colors := {"L": Palette.LIGHT_GREEN, "l": G.GRASS_LIGHT, "d": G.GRASS_DARK, "f": Palette.FOREST}
	var stamps: Array[Image] = []
	for t: Array in tufts:
		stamps.append(_stamp(t, colors))
	for i in 520:
		var h := _ah(i, 9)
		var s := stamps[(h >> 20) % stamps.size()]
		var px := h % BLADES
		var py := (h >> 9) % BLADES
		for y in s.get_height():
			for x in s.get_width():
				var c := s.get_pixel(x, y)
				if c.a > 0.0:
					img.set_pixel((px + x) % BLADES, (py + y) % BLADES, c)
	return img


## Organic blobs of lighter / darker grass with a dithered rim.
static func _make_patches() -> void:
	for i in 10:
		var light := i < 6
		var rx := 16 + (i * 7) % 14
		var ry := 9 + (i * 5) % 8
		var img := Image.create(rx * 2 + 1, ry * 2 + 1, false, Image.FORMAT_RGBA8)
		var col := G.GRASS_LIGHT if light else G.GRASS_DARK
		var p1 := i * 1.7
		var p2 := i * 2.9
		for y in ry * 2 + 1:
			for x in rx * 2 + 1:
				var dx := (x - rx) / float(rx)
				var dy := (y - ry) / float(ry)
				var ang := atan2(dy, dx)
				var r := 1.0 + 0.16 * sin(3.0 * ang + p1) + 0.08 * sin(5.0 * ang + p2) - 0.22
				var d := sqrt(dx * dx + dy * dy) / r
				if d > 1.0:
					continue
				if d > 0.82 and (x + y) % 2 != 0:
					continue
				if d > 0.66 and d <= 0.82 and (x % 2 != 0 or y % 2 != 0):
					continue
				img.set_pixel(x, y, col)
		_patches.append(img)


## Flower clumps in four colours and clover clumps.
static func _make_details() -> void:
	var flowers: Array = [
		["..p......", ".pcp..p..", "..p..pcp.", ".g.g..p..", "..gg.g.g.", "...g.gg.."],
		[".p...p.", "pcp.pcp", ".pg..p.", "..g.gg.", ".gg.g..", "..ggg.."],
		["...p...", "..pcp..", "...p.p.", "..g.pcp", ".g.g.p.", ".ggg.g."],
	]
	var petals: Array[Color] = [Palette.FLOWER_PINK, Palette.FLOWER_VIOLET, Palette.UI_LIGHT_CREAM, Palette.FLOWER_YELLOW]
	for petal in petals:
		var centre := Palette.FLOWER_YELLOW if petal != Palette.FLOWER_YELLOW else Palette.WOOD
		for f: Array in flowers:
			_details.append(_stamp(f, {"p": petal, "c": centre, "g": Palette.FOREST}))
	var clovers: Array = [
		[".LL.LL.", "LllLllL", ".lldll.", ".LLdLL.", "Lll.llL", ".dd.dd."],
		["..LL...", ".Llld..", "LL.dLL.", "lldLlld", ".dd.dd."],
	]
	for c: Array in clovers:
		_details.append(_stamp(c, {"L": Palette.LIGHT_GREEN, "l": G.GRASS_LIGHT, "d": Palette.FOREST}))


static func _stamp(rows: Array, colors: Dictionary) -> Image:
	var img := Image.create(String(rows[0]).length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if colors.has(ch):
				img.set_pixel(x, y, colors[ch])
	return img
