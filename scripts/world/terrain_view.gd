class_name TerrainView
extends Node2D
## Shows TerrainLayer as one sprite per chunk. Changed cells mark their chunk
## (and neighbouring chunks, for seamless edges) dirty; dirty chunks are
## redrawn a few per frame within a time budget, so a long stroke never stalls.

## Milliseconds per frame spent redrawing (at least one chunk is always drawn).
const FRAME_BUDGET_MS := 8.0

var terrain: TerrainLayer
## (Vector2i world px) -> bool: where terrain may be drawn (island top).
var land_at: Callable

var _renderer := TerrainRenderer.new()
var _sprites: Dictionary = {}   # Vector2i chunk -> Sprite2D
var _dirty: Dictionary = {}     # Vector2i chunk -> true


func setup(layer: TerrainLayer, land_check: Callable) -> void:
	terrain = layer
	land_at = land_check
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


func _process(_delta: float) -> void:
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
