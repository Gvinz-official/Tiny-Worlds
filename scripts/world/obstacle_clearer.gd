class_name ObstacleClearer
extends Node2D
## Walk-mode clearing: finds the obstacle in front of the player, shows a
## prompt, and while the interact key is held plays the work animation and
## fills a progress bar. When it fills, the obstacle is removed (not undoable),
## its drop table is rolled and Events.obstacle_cleared / rewards_dropped fire.

signal prompt_changed(text: String)

## How far in front of the feet the player "reaches".
const REACH := 10.0
const CHIP_INTERVAL := 0.28
const BAR_SIZE := Vector2(18, 4)

var layer: ObjectLayer
var player: Player
var active := true: set = set_active
var rng := RandomNumberGenerator.new()

var _target := 0
var _progress := 0.0
var _chip_time := 0.0
var _chips: Array[Dictionary] = []   # {pos, vel, life, color}
var _prompt := ""


func _ready() -> void:
	z_index = 90
	rng.randomize()


func setup(object_layer: ObjectLayer, the_player: Player) -> void:
	layer = object_layer
	player = the_player


func set_active(value: bool) -> void:
	active = value
	if not active:
		_stop()
		_set_target(0)


func _process(delta: float) -> void:
	_update_chips(delta)
	if not active or layer == null or player == null:
		queue_redraw()
		return
	var held := Input.is_action_pressed(&"interact")
	if not player.working:
		_set_target(find_target())
	if _target != 0 and held:
		_work(delta)
	elif player.working or _progress > 0.0:
		_stop()
	queue_redraw()


## uid of the obstacle the player can reach right now, or 0.
func find_target() -> int:
	var front := player.front_point(REACH)
	for p: Vector2 in [front, player.front_point(REACH * 0.5), player.position]:
		var uid := layer.obstacle_at(_tile_of(p))
		if uid != 0:
			return uid
	return 0


func _work(delta: float) -> void:
	var obj := layer.get_object(_target)
	var def := _def_of(obj)
	if def == null or not GameSession.has_tool(def.tool):
		_stop()
		return
	if not player.working:
		player.working = true
		player.face_toward(_centre_of(obj, def))
	_progress += delta
	_chip_time += delta
	if _chip_time >= CHIP_INTERVAL:
		_chip_time = 0.0
		_spawn_chips(_centre_of(obj, def), def)
	if _progress >= def.clear_seconds:
		_finish(obj, def)


func _finish(obj: PlacedObject, def: ObstacleData) -> void:
	var centre := _centre_of(obj, def)
	_stop()
	layer.remove(obj.uid)
	_set_target(0)
	for i in 3:
		_spawn_chips(centre, def)
	var rewards := def.roll_drops(rng)
	Events.obstacle_cleared.emit(def.id, obj.cell)
	WorldFx.burst(centre, WorldFx.Kind.DUST, 14)
	WorldFx.burst(centre, WorldFx.Kind.LEAVES, 6)
	Events.rewards_dropped.emit(rewards, centre)
	DropPopup.spawn(self, rewards, centre)


static func tool_key(tool: StringName) -> StringName:
	return StringName("TOOL_" + String(tool).to_upper())


## Re-reads the prompt (after the island level changed: a tool may be new).
func refresh_prompt() -> void:
	var uid := _target
	_target = -1
	_set_target(uid)


func _stop() -> void:
	_progress = 0.0
	_chip_time = 0.0
	if player:
		player.working = false


func _set_target(uid: int) -> void:
	if uid == _target:
		return
	_target = uid
	_progress = 0.0
	var text := ""
	if uid != 0:
		var def := _def_of(layer.get_object(uid))
		if def and not GameSession.has_tool(def.tool):
			text = tr(&"CLEAR_NEEDS_TOOL") % [tr(def.name_key), tr(tool_key(def.tool)),
				GameSession.level_of_tool(def.tool)]
		elif def:
			text = tr(&"CLEAR_PROMPT") % tr(def.name_key)
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


func _draw() -> void:
	for chip in _chips:
		draw_rect(Rect2(chip["pos"], Vector2.ONE), chip["color"])
	if _target == 0 or layer == null:
		return
	var obj := layer.get_object(_target)
	var def := _def_of(obj)
	if def == null:
		return
	# Outline of the footprint so the player sees what will be cleared.
	var size := def.footprint_for(0) * IslandRenderer.TILE
	draw_rect(Rect2(Vector2(obj.cell * IslandRenderer.TILE), Vector2(size)), Color(Palette.UI_LIGHT_CREAM, 0.7), false, 1.0)
	if _progress > 0.0:
		var top := ObjectsView.anchor_of(def, obj.cell, 0) - Vector2(BAR_SIZE.x * 0.5, ArtScale.world(def.frame_size().y) + 4)
		var bar := Rect2(top.round(), BAR_SIZE)
		draw_rect(bar.grow(1.0), Palette.UI_DARK)
		draw_rect(bar, Palette.UI_SECONDARY)
		var fill := bar
		fill.size.x = roundf(BAR_SIZE.x * clampf(_progress / def.clear_seconds, 0.0, 1.0))
		draw_rect(fill, Palette.LIGHT_GREEN)


func _spawn_chips(at: Vector2, def: ObstacleData) -> void:
	var colors: Array[Color] = [Palette.DARK_WOOD, Palette.SAND]
	if def.id == &"boulder":
		colors = [Palette.STONE, Palette.STONE_DARK]
	elif def.id == &"thicket":
		colors = [Palette.FOREST, Palette.GRASS]
	for i in 4:
		_chips.append({
			"pos": at + Vector2(rng.randf_range(-4, 4), rng.randf_range(-6, 0)),
			"vel": Vector2(rng.randf_range(-30, 30), rng.randf_range(-50, -20)),
			"life": rng.randf_range(0.3, 0.5),
			"color": colors[i % colors.size()],
		})


func _update_chips(delta: float) -> void:
	for i in range(_chips.size() - 1, -1, -1):
		var chip := _chips[i]
		chip["life"] = float(chip["life"]) - delta
		if chip["life"] <= 0.0:
			_chips.remove_at(i)
			continue
		chip["vel"] = (chip["vel"] as Vector2) + Vector2(0, 160) * delta
		chip["pos"] = ((chip["pos"] as Vector2) + (chip["vel"] as Vector2) * delta)


func _def_of(obj: PlacedObject) -> ObstacleData:
	if obj == null:
		return null
	return layer.lookup.call(obj.id) as ObstacleData


static func _centre_of(obj: PlacedObject, def: PlaceableData) -> Vector2:
	return ObjectsView.anchor_of(def, obj.cell, 0) - Vector2(0, IslandRenderer.TILE * 0.5)


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))
