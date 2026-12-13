class_name IslandWorld
extends Node2D
## Root of the playable island scene. Owns the IslandState and keeps the
## visual representation (rendered island, floating rocks, camera bounds)
## in sync with it. Also owns the play mode: walking (camera follows the
## player) or building (free camera, player stands still).

enum Mode { WALK, BUILD }

const BOOT_SCENE := "res://scenes/main/boot.tscn"
const CAMERA_MARGIN := 48.0
const FLOAT_ROCK_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/world/float_rock_0.png"),
	preload("res://assets/sprites/world/float_rock_1.png"),
]
const FLOAT_ROCK_COUNT := 5
## Points around the feet that must all be on land for a step to be allowed.
const FOOT_PROBES: Array[Vector2] = [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -2), Vector2(0, 2)]

@onready var _island_sprite: Sprite2D = %IslandSprite
@onready var _float_rocks: Node2D = %FloatRocks
@onready var _camera: CameraRig = %Camera
@onready var _clock: HudClock = %HudClock
@onready var _day_night: DayNightCycle = %DayNightCycle
@onready var _player: Player = %Player
@onready var _mode_label: Label = %ModeLabel
@onready var _entities: Node2D = %Entities
@onready var _placement: PlacementController = %Placement
@onready var _catalog: BuildCatalog = %Catalog
@onready var _hint: Label = %Hint
@onready var _toast: HudToast = %Toast
@onready var _terrain_view: TerrainView = %Terrain
@onready var _clearer: ObstacleClearer = %Clearer

var state: IslandState
var mode: Mode = Mode.WALK
var objects: ObjectLayer
var terrain: TerrainLayer
var _objects_view: ObjectsView
var _renderer := IslandRenderer.new()
var _rock_phases: PackedFloat32Array = []
var _rock_base: PackedVector2Array = []
var _time := 0.0
var _prompt := ""


func _ready() -> void:
	# Saves arrive in milestone 5; until then every visit is a fresh island.
	state = IslandState.create_new(randi())
	_clock.cycle = _day_night
	rebuild()
	_setup_building()
	# The character editor arrives in milestone 12; until then, a random look.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_player.set_appearance(CharacterAppearance.random(rng))
	_player.walkable = is_walkable
	_player.place_at(_land_center())
	_populate_obstacles(state.unlocked_plots())
	_camera.center_on(_land_center())
	_camera.set_zoom_level(2)
	Events.locale_changed.connect(_on_locale_changed)
	set_mode(Mode.WALK)


func _process(delta: float) -> void:
	_time += delta
	for i in _float_rocks.get_child_count():
		var rock := _float_rocks.get_child(i) as Sprite2D
		rock.position = _rock_base[i] + Vector2(0, roundf(sin(_time * 0.9 + _rock_phases[i]) * 2.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_build_mode"):
		set_mode(Mode.BUILD if mode == Mode.WALK else Mode.WALK)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().change_scene_to_file(BOOT_SCENE)
		get_viewport().set_input_as_handled()
	elif OS.is_debug_build() and event.is_action_pressed(&"debug_unlock_plot"):
		_debug_unlock_random_plot()
		get_viewport().set_input_as_handled()


func _setup_building() -> void:
	objects = ObjectLayer.new(state, Database.placeable)
	objects.blocked_cells = player_cells
	terrain = TerrainLayer.new(state)
	terrain.objects = objects
	terrain.player_cells = player_cells
	objects.terrain = terrain
	_terrain_view.setup(terrain, _is_island_top)
	_clearer.setup(objects, _player)
	_clearer.prompt_changed.connect(_on_prompt_changed)
	_objects_view = ObjectsView.new(objects, _entities, Database.placeable)
	_placement.setup(objects, _objects_view)
	_placement.message.connect(_toast.show_message)
	_placement.hint_changed.connect(_on_hint_changed)
	_placement.selection_changed.connect(_catalog.set_selected)
	_catalog.item_chosen.connect(_placement.select)
	_catalog.layer = objects


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	var building := mode == Mode.BUILD
	_player.controls_enabled = not building
	_camera.follow_target = null if building else _player
	_placement.active = building
	_clearer.active = not building
	_catalog.visible = building
	_hint.text = _placement.current_hint() if building else _prompt
	_hint.visible = building or not _prompt.is_empty()
	_update_mode_label()
	Events.play_mode_changed.emit(mode)


## True if the player's feet may stand at [param feet] (world pixels):
## on land, not in water and not inside a movement-blocking object.
func is_walkable(feet: Vector2) -> bool:
	for probe in FOOT_PROBES:
		var p := feet + probe
		if _renderer.kind_at(Vector2i(floori(p.x), floori(p.y))) != IslandRenderer.Kind.LAND:
			return false
		var tile := _tile_of(p)
		if objects and objects.is_blocking(tile):
			return false
		if terrain and terrain.is_water(tile):
			return false
	return true


## Tiles the player's feet touch; blocking objects can't be placed there.
func player_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for probe in FOOT_PROBES:
		var c := _tile_of(_player.position + probe)
		if not cells.has(c):
			cells.append(c)
	return cells


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))


## Re-renders the island after its shape changed.
func rebuild() -> void:
	var result := _renderer.render(state)
	_island_sprite.texture = ImageTexture.create_from_image(result.image)
	_island_sprite.position = Vector2(result.origin)
	# Let the camera reach a bit past the coast, and down to the underside.
	var bounds := _land_pixel_rect().grow(CAMERA_MARGIN)
	bounds.end.y = maxf(bounds.end.y, result.origin.y + result.image.get_height() * 0.8)
	_camera.set_bounds(bounds)
	_place_float_rocks(Rect2(Vector2(result.origin), Vector2(result.image.get_size())))
	if terrain:
		_terrain_view.redraw_all()
	Events.island_shape_changed.emit()


func _land_pixel_rect() -> Rect2:
	var rect := state.land_rect()
	return Rect2(Vector2(rect.position * IslandRenderer.TILE), Vector2(rect.size * IslandRenderer.TILE))


func _land_center() -> Vector2:
	return _land_pixel_rect().get_center()


## Scatters a few tiny islets around (not on) the main island.
func _place_float_rocks(island_px: Rect2) -> void:
	for child in _float_rocks.get_children():
		_float_rocks.remove_child(child)
		child.queue_free()
	_rock_base.clear()
	_rock_phases.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = state.island_seed
	var area := island_px.grow(56.0)
	var placed := 0
	var attempts := 0
	while placed < FLOAT_ROCK_COUNT and attempts < 200:
		attempts += 1
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if island_px.grow(10.0).has_point(p):
			continue
		var rock := Sprite2D.new()
		rock.texture = FLOAT_ROCK_TEXTURES[rng.randi() % FLOAT_ROCK_TEXTURES.size()]
		rock.position = p.round()
		_float_rocks.add_child(rock)
		_rock_base.append(rock.position)
		_rock_phases.append(rng.randf() * TAU)
		placed += 1


func _debug_unlock_random_plot() -> void:
	var options := state.expandable_plots()
	if options.is_empty():
		return
	var plot := options[randi() % options.size()]
	state.unlock_plot(plot)
	rebuild()
	_populate_obstacles([plot])


func _on_hint_changed(text: String) -> void:
	if mode == Mode.BUILD:
		_hint.text = text


func _on_prompt_changed(text: String) -> void:
	_prompt = text
	if mode == Mode.WALK:
		_hint.text = text
		_hint.visible = not text.is_empty()


## Scatters obstacles on new plots, keeping the area around the start free.
func _populate_obstacles(plots: Array[Vector2i]) -> void:
	var centre := _tile_of(_land_center())
	var keep_clear := Rect2i(centre - Vector2i(3, 3), Vector2i(7, 7))
	var obstacles := Database.obstacles()
	for plot in plots:
		ObstacleSpawner.populate_plot(objects, obstacles, plot, keep_clear)


## Pixel test for terrain drawing: only on the flat top of the island.
func _is_island_top(world_px: Vector2i) -> bool:
	return _renderer.kind_at(world_px) == IslandRenderer.Kind.LAND


func _on_locale_changed(_locale: String) -> void:
	_update_mode_label()


func _update_mode_label() -> void:
	var name_key := &"HUD_MODE_WALK" if mode == Mode.WALK else &"HUD_MODE_BUILD"
	_mode_label.text = tr(&"HUD_MODE_FORMAT") % tr(name_key)
