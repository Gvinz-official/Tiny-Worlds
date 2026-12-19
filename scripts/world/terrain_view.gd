class_name TerrainView
extends Node2D
## Shows TerrainLayer as one sprite per chunk. Changed cells mark their chunk
## (and neighbouring chunks, for seamless edges) dirty; dirty chunks are
## redrawn a few per frame within a time budget, so a long stroke never stalls.
## Chunks are drawn at ArtScale.DENSITY and share the animated water shader;
## its glints follow the time of day.

## Milliseconds per frame spent redrawing (at least one chunk is always drawn).
const FRAME_BUDGET_MS := 6.0
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")
## Glint strength by DayNightCycle.Phase: morning, day, evening, night.
const GLINTS: Array[float] = [0.7, 1.0, 0.7, 0.22]

var terrain: TerrainLayer
## (Vector2i world px) -> bool: where terrain may be drawn (island top).
var land_at: Callable

var _renderer := TerrainRenderer.new()
var _sprites: Dictionary = {}   # Vector2i chunk -> Sprite2D
var _dirty: Dictionary = {}     # Vector2i chunk -> true
var _material := ShaderMaterial.new()
var _glint := 1.0
var _cycle: DayNightCycle


func _init() -> void:
	_material.shader = WATER_SHADER
	_material.set_shader_parameter(&"density", float(ArtScale.DENSITY))


func _ready() -> void:
	_cycle = get_node_or_null(^"%DayNightCycle") as DayNightCycle


func setup(layer: TerrainLayer, land_check: Callable) -> void:
	terrain = layer
	land_at = land_check
	TerrainRenderer.warm_up()
	terrain.cells_changed.connect(_on_cells_changed)
	redraw_all()


## Marks every chunk that has (or had) terrain dirty.
func redraw_all() -> void:
	for chunk: Vector2i in _sprites:
		_dirty[chunk] = true
	for cell: Vector2i in terrain.cells():
		_mark(cell)


## Redraws everything pending right now (tests and screenshots).
func flush() -> void:
	while not _dirty.is_empty():
		_redraw_some(_dirty.size())


func _process(delta: float) -> void:
	if _cycle:
		var target: float = GLINTS[_cycle.phase()]
		if not is_equal_approx(_glint, target):
			_glint = move_toward(_glint, target, delta * 0.2)
			_material.set_shader_parameter(&"glint_strength", _glint)
	if not _dirty.is_empty():
		_redraw_some(_dirty.size(), FRAME_BUDGET_MS)


func _redraw_some(limit: int, budget_ms: float = INF) -> void:
	var start := Time.get_ticks_usec()
	var done := 0
	for chunk: Vector2i in _dirty.keys():
		_dirty.erase(chunk)
		_redraw(chunk)
		done += 1
		if done >= limit or (Time.get_ticks_usec() - start) / 1000.0 >= budget_ms:
			break


func _redraw(chunk: Vector2i) -> void:
	var image := _renderer.render_chunk(terrain, chunk, land_at)
	var sprite: Sprite2D = _sprites.get(chunk)
	if image == null:
		if sprite:
			_sprites.erase(chunk)
			remove_child(sprite)
			sprite.queue_free()
		return
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.centered = false
		sprite.scale = ArtScale.SPRITE_SCALE
		sprite.material = _material
		sprite.position = Vector2(chunk * TerrainRenderer.CHUNK_PX)
		add_child(sprite)
		_sprites[chunk] = sprite
	sprite.texture = ImageTexture.create_from_image(image)


func _on_cells_changed(cells: Array[Vector2i]) -> void:
	for cell in cells:
		_mark(cell)


func _mark(cell: Vector2i) -> void:
	# A cell influences pixels up to one tile away: touch neighbour chunks
	# when the cell sits on a chunk border.
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			_dirty[TerrainRenderer.chunk_of(cell + Vector2i(dx, dy))] = true


func chunk_count() -> int:
	return _sprites.size()
