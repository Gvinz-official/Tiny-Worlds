class_name PlacementController
extends Node2D
## Build-mode input and overlays.
##
## - Item selected in the catalog: a ghost follows the mouse (green = fits,
##   red = doesn't). LMB places; holding LMB "paints" along the way.
##   R rotates / cycles the look. RMB or Esc deselects.
## - Nothing selected: hover highlights an object. Hold LMB and drag to move
##   it, R rotates it in place, hold Del or RMB to remove it (ring fills up).
## - Terrain brush selected: LMB paints water/paths (drag to draw); the whole
##   stroke is one undo step. Pond stamps paint a square at once.
## - Ctrl+Z / Ctrl+Y undo and redo.
## All changes go through CommandHistory -> ObjectLayer/TerrainLayer, which
## validate them. Obstacles can't be touched here: they are cleared on foot.

signal selection_changed(def: Resource)
signal hint_changed(text: String)
signal message(text: String)
## A rare object wants to be removed: ask the player, then call
## [method confirm_remove] with the uid.
signal confirm_requested(uid: int, object_name: String)

const TILE := IslandRenderer.TILE
const HOLD_DELETE_SECONDS := 0.5
const DRAG_START_SECONDS := 0.18
const DRAG_START_PIXELS := 4.0
const CELL_OK := Color(Palette.LIGHT_GREEN, 0.4)
const CELL_BAD := Color(Palette.FLOWER_RED, 0.45)
const CELL_EDGE_OK := Color(Palette.DEEP_GREEN, 0.9)
const CELL_EDGE_BAD := Color(Palette.UI_DARK, 0.9)
const HOVER_EDGE := Color(Palette.UI_LIGHT_CREAM, 0.9)
const GHOST_OK := Color(1, 1, 1, 0.8)
const GHOST_BAD := Color(1, 0.6, 0.6, 0.65)

var layer: ObjectLayer
var view: ObjectsView
var history := CommandHistory.new()
## () -> Wallet. Invalid = building is free.
var wallet: Callable
var active := false: set = set_active

var _selected: PlaceableData
var _brush: TerrainBrushData
var _brush_cells: Array[Vector2i] = []
var _brush_result: ObjectLayer.Result = ObjectLayer.Result.OK
var _stroke: TerrainStroke
var _hover_obstacle := false
var _look := 0
var _painting := false
var _last_paint_cell := Vector2i(-9999, -9999)

var _ghost: Sprite2D
var _ghost_def: PlaceableData
var _ghost_cell := Vector2i.ZERO
var _ghost_rotation := 0
var _ghost_result: ObjectLayer.Result = ObjectLayer.Result.OK
var _ghost_shown := false

var _hover_uid := 0
var _press_uid := 0
var _press_mouse := Vector2.ZERO
var _press_time := 0.0
var _drag: PlacedObject            # original data of the object being moved
var _drag_look := 0
var _drag_offset := Vector2i.ZERO
var _delete_uid := 0
var _delete_time := 0.0
var _hint := ""


func setup(object_layer: ObjectLayer, objects_view: ObjectsView) -> void:
	layer = object_layer
	view = objects_view


func _ready() -> void:
	z_index = 100
	_ghost = Sprite2D.new()
	_ghost.visible = false
	add_child(_ghost)
	visible = false


func set_active(value: bool) -> void:
	active = value
	if not active:
		cancel()
	visible = active
	_refresh_hint()


## Drops any selection, drag or pending delete.
func cancel() -> void:
	if _drag:
		_cancel_drag()
	_press_uid = 0
	_delete_uid = 0
	_painting = false
	_end_stroke()
	if _selected or _brush:
		select(null)


## Selects a PlaceableData, a TerrainBrushData, or nothing (null).
func select(def: Resource) -> void:
	if def and not GameSession.is_unlocked(def):
		return
	if _drag:
		_cancel_drag()
	_end_stroke()
	_selected = def as PlaceableData
	_brush = def as TerrainBrushData
	_look = 0
	selection_changed.emit(def)
	_refresh_hint()


## The hint for the current situation (the last one sent by hint_changed).
func current_hint() -> String:
	return _hint


func selected() -> Resource:
	return _brush if _brush else _selected


## True while an object is being moved.
func is_dragging() -> bool:
	return _drag != null


## The placed object the pointer rests on (touch: the last one tapped), or 0.
func focus_uid() -> int:
	return _hover_uid if _selected == null and _brush == null and _drag == null else 0


## Whether R would do something now (turn what is in hand, dragged or tapped).
func can_rotate() -> bool:
	if _selected:
		return _selected.look_count() > 1
	if _drag:
		return _def(_drag.id).look_count() > 1
	var def := _hover_def() if focus_uid() != 0 else null
	return def != null and def.look_count() > 1


## 0..1 while removing by holding, else 0.
func remove_progress() -> float:
	if _delete_uid == 0:
		return 0.0
	return clampf(_delete_time / HOLD_DELETE_SECONDS, 0.0, 1.0)


## Whether a finger pressing at [param world_pos] may pan the camera:
## nothing in hand and no object there.
func can_pan_from(world_pos: Vector2) -> bool:
	return _selected == null and _brush == null and _drag == null and _pick(world_pos) == 0


## Nothing in hand, nothing dragged, no object under the mouse.
func is_idle() -> bool:
	return _selected == null and _brush == null and _drag == null and _hover_uid == 0


func _process(delta: float) -> void:
	if not active or layer == null:
		return
	var mouse := get_global_mouse_position()
	var over_ui := get_viewport().gui_get_hovered_control() != null

	if _press_uid != 0 and _drag == null:
		_press_time += delta
		if _press_time >= DRAG_START_SECONDS or mouse.distance_to(_press_mouse) >= DRAG_START_PIXELS:
			_begin_drag(_press_uid, mouse)

	if _delete_uid != 0:
		if _delete_uid != _hover_uid or not _delete_input_held():
			_delete_uid = 0
		else:
			_delete_time += delta
			if _delete_time >= HOLD_DELETE_SECONDS:
				_request_remove(_delete_uid)
				_delete_uid = 0

	_refresh_pointer(mouse, over_ui)
	if _painting and not over_ui:
		if _brush:
			var cell := _cell_of(mouse)
			if cell != _last_paint_cell:
				_paint_brush(cell, false)
		elif _selected and _ghost_cell != _last_paint_cell:
			_place_at_ghost(false)
	_refresh_hint()
	queue_redraw()


## Ghost, brush cells and hover for the pointer at [param mouse]. Also run
## on a press: a finger jumps, so the ghost must be where the tap is.
func _refresh_pointer(mouse: Vector2, over_ui: bool) -> void:
	_ghost_shown = false
	_brush_cells.clear()
	_hover_obstacle = false
	if _brush:
		_ghost.visible = false
		if not over_ui:
			var cell := _cell_of(mouse)
			_brush_cells = _brush.cells_at(cell)
			_brush_result = TerrainStroke.check(layer.terrain, _brush, _brush_cells)
			if _brush_result == ObjectLayer.Result.OK and not _can_pay(_brush.cost * _brush_cells.size()):
				_brush_result = ObjectLayer.Result.NO_MONEY
	elif _selected:
		_update_ghost(_selected, _cell_under(mouse, _selected, _rotation_of(_selected, _look)),
			_look, 0, not over_ui)
	elif _drag:
		var def := _def(_drag.id)
		_update_ghost(def, _cell_of(mouse) - _drag_offset, _drag_look, _drag.uid, true)
	else:
		_ghost.visible = false
		_hover_uid = 0 if over_ui else _pick(mouse)
		_hover_obstacle = not over_ui and layer.obstacle_at(_cell_of(mouse)) != 0


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed(&"build_primary"):
		_refresh_pointer(get_global_mouse_position(), false)
		if _brush:
			_painting = true
			_paint_brush(_cell_of(get_global_mouse_position()), true)
		elif _selected:
			_painting = true
			_place_at_ghost(true)
		elif _hover_uid != 0:
			_press_uid = _hover_uid
			_press_mouse = get_global_mouse_position()
			_press_time = 0.0
	elif event.is_action_released(&"build_primary"):
		_painting = false
		_end_stroke()
		if _drag:
			_finish_drag()
		_press_uid = 0
	elif event.is_action_pressed(&"build_secondary"):
		if _drag:
			_cancel_drag()
		elif _selected or _brush:
			select(null)
		elif _hover_uid != 0:
			_start_delete(_hover_uid)
	elif event.is_action_pressed(&"build_delete"):
		if _hover_uid != 0 and not _drag and not _selected:
			_start_delete(_hover_uid)
	elif event.is_action_pressed(&"build_rotate"):
		if _selected:
			_look = (_look + 1) % _selected.look_count()
		elif _drag:
			_drag_look = (_drag_look + 1) % _def(_drag.id).look_count()
		elif _hover_uid != 0:
			_cycle_object(_hover_uid)
	elif (event.is_action_pressed(&"redo") or event.is_action_pressed(&"undo")) and _painting:
		pass    # finish the stroke first
	elif event.is_action_pressed(&"redo"):
		# Checked before undo: Ctrl+Shift+Z also matches the Ctrl+Z binding.
		_report_history(history.redo(layer), &"BUILD_REDO_EMPTY")
	elif event.is_action_pressed(&"undo"):
		_report_history(history.undo(layer), &"BUILD_UNDO_EMPTY")
	elif event.is_action_pressed(&"ui_cancel") and (_selected or _brush or _drag):
		cancel()
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	if not _brush_cells.is_empty():
		var ok := _brush_result == ObjectLayer.Result.OK or _brush_result == ObjectLayer.Result.NOTHING_TO_DO
		for c in _brush_cells:
			var r := Rect2(Vector2(c * TILE), Vector2(TILE, TILE))
			draw_rect(r, CELL_OK if ok else CELL_BAD)
			draw_rect(r, CELL_EDGE_OK if ok else CELL_EDGE_BAD, false, 1.0)
	if _ghost_shown and _ghost_def:
		var ok := _ghost_result == ObjectLayer.Result.OK
		for c in ObjectLayer.cells_for(_ghost_def, _ghost_cell, _ghost_rotation):
			var r := Rect2(Vector2(c * TILE), Vector2(TILE, TILE))
			draw_rect(r, CELL_OK if ok else CELL_BAD)
			draw_rect(r, CELL_EDGE_OK if ok else CELL_EDGE_BAD, false, 1.0)
	if _hover_uid != 0 and not _selected and not _drag:
		var obj := layer.get_object(_hover_uid)
		var def: PlaceableData = _def(obj.id) if obj else null
		if def:
			var size := def.footprint_for(obj.rotation)
			draw_rect(Rect2(Vector2(obj.cell * TILE), Vector2(size * TILE)), HOVER_EDGE, false, 1.0)
			if _delete_uid == _hover_uid:
				var centre := ObjectsView.anchor_of(def, obj.cell, obj.rotation) - Vector2(0, TILE * 0.5)
				var progress := clampf(_delete_time / HOLD_DELETE_SECONDS, 0.0, 1.0)
				draw_arc(centre, 9.0, 0.0, TAU, 24, Color(Palette.UI_DARK, 0.6), 3.0)
				draw_arc(centre, 9.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 24, Palette.FLOWER_RED, 3.0)


# --- actions ------------------------------------------------------------------

func _place_at_ghost(report_failure: bool) -> void:
	_last_paint_cell = _ghost_cell
	if not _ghost_shown or _selected == null:
		return
	if _ghost_result != ObjectLayer.Result.OK:
		if report_failure:
			_fail(_fail_text(_ghost_result))
		return
	var rot := _rotation_of(_selected, _look)
	var variant := 0 if _selected.is_rotatable() else _look
	var obj := PlacedObject.create(layer.next_uid(), _selected.id, _ghost_cell, rot, variant)
	var command := CommandHistory.PlaceCommand.new(obj)
	command.leaves = -_selected.cost
	if _selected.is_special():
		command.item = _selected.id
		command.items = -1
	var result := history.run(command, layer)
	if result == ObjectLayer.Result.OK:
		GameSession.count(&"built")
		Audio.sfx(&"place")
		var at := ObjectsView.anchor_of(_selected, obj.cell, obj.rotation)
		var kind := WorldFx.Kind.DUST
		if _selected.category == &"flowers":
			kind = WorldFx.Kind.PETALS
		elif _selected.category == &"nature":
			kind = WorldFx.Kind.LEAVES
		WorldFx.burst(at, kind, 12)
		if view:
			WorldFx.pop(view.sprite_of(obj.uid))
	elif report_failure:
		_fail(_fail_text(result))


func _paint_brush(cell: Vector2i, report_failure: bool) -> void:
	_last_paint_cell = cell
	if _stroke == null:
		_stroke = TerrainStroke.new(layer.terrain, _brush, _wallet())
	var result := _stroke.paint(cell)
	if result == ObjectLayer.Result.OK:
		Audio.sfx(&"paint")
		var center := (Vector2(cell) + Vector2(0.5, 0.5)) * IslandRenderer.TILE
		var wet := String(_brush.id).contains("water")
		WorldFx.burst(center, WorldFx.Kind.SPLASH if wet else WorldFx.Kind.DUST, 6)
	if report_failure and result != ObjectLayer.Result.OK and result != ObjectLayer.Result.NOTHING_TO_DO:
		_fail(_fail_text(result))


## Records the finished stroke as one undo step.
func _end_stroke() -> void:
	if _stroke == null:
		return
	var command := _stroke.to_command()
	_stroke = null
	if command:
		history.push_applied(command)


func _begin_drag(uid: int, mouse: Vector2) -> void:
	_press_uid = 0
	_drag = layer.get_object(uid)
	if _drag == null:
		return
	var def := _def(_drag.id)
	_drag_look = _drag.rotation if def.is_rotatable() else _drag.variant
	_drag_offset = _cell_of(mouse) - _drag.cell
	_hover_uid = 0
	view.set_hidden(uid, true)


func _finish_drag() -> void:
	var def := _def(_drag.id)
	var moved := _drag.duplicate_object()
	moved.cell = _ghost_cell
	moved.rotation = _rotation_of(def, _drag_look)
	moved.variant = _drag.variant if def.is_rotatable() else _drag_look
	var changed := moved.cell != _drag.cell or moved.rotation != _drag.rotation or moved.variant != _drag.variant
	if changed:
		var result := history.run(CommandHistory.ChangeCommand.new(_drag, moved), layer)
		if result != ObjectLayer.Result.OK:
			_fail(_fail_text(result))
	view.set_hidden(_drag.uid, false)
	_drag = null


func _cancel_drag() -> void:
	view.set_hidden(_drag.uid, false)
	_drag = null


func _cycle_object(uid: int) -> void:
	var obj := layer.get_object(uid)
	var def := _def(obj.id)
	if def.look_count() < 2:
		return
	var changed := obj.duplicate_object()
	if def.is_rotatable():
		changed.rotation = (obj.rotation + 1) % def.rotations
	else:
		changed.variant = (obj.variant + 1) % def.frames
	var result := history.run(CommandHistory.ChangeCommand.new(obj, changed), layer)
	if result != ObjectLayer.Result.OK:
		_fail(_fail_text(result))


func _start_delete(uid: int) -> void:
	_delete_uid = uid
	_delete_time = 0.0


## Removes now, or asks first for rare objects.
func _request_remove(uid: int) -> void:
	var obj := layer.get_object(uid)
	var def: PlaceableData = _def(obj.id) if obj else null
	if def and def.needs_delete_confirm() and bool(Settings.get_value(&"confirm_delete")):
		confirm_requested.emit(uid, tr(def.name_key))
	else:
		confirm_remove(uid)


## Removes object [param uid] and refunds 75% of its price.
func confirm_remove(uid: int) -> void:
	var obj := layer.get_object(uid)
	if obj:
		var def := _def(obj.id)
		var command := CommandHistory.RemoveCommand.new(obj)
		command.leaves = def.refund()
		if def.is_special():
			command.leaves = 0
			command.item = def.id
			command.items = 1
		var removed := history.run(command, layer) == ObjectLayer.Result.OK
		if removed:
			Audio.sfx(&"remove")
			WorldFx.burst(ObjectsView.anchor_of(def, obj.cell, obj.rotation), WorldFx.Kind.DUST, 10)
		if removed and command.leaves > 0:
			message.emit(tr(&"BUILD_REFUND") % command.leaves)
	_hover_uid = 0


func _report_history(result: ObjectLayer.Result, empty_key: StringName) -> void:
	if result == ObjectLayer.Result.NOTHING_TO_DO:
		message.emit(tr(empty_key))
	elif result == ObjectLayer.Result.NO_MONEY:
		message.emit(tr(&"NOT_ENOUGH") % tr(&"CUR_LEAVES"))
	elif result == ObjectLayer.Result.NO_ITEM or result == ObjectLayer.Result.BAG_FULL:
		_fail(_fail_text(result))
	elif result != ObjectLayer.Result.OK:
		message.emit(tr(&"BUILD_UNDO_BLOCKED"))


# --- helpers -------------------------------------------------------------------

func _fail(text: String) -> void:
	Audio.sfx(&"error")
	message.emit(text)


func _update_ghost(def: PlaceableData, cell: Vector2i, look: int, ignore_uid: int, show: bool) -> void:
	var rot := _rotation_of(def, look)
	var variant := 0 if def.is_rotatable() else look
	_ghost_def = def
	_ghost_cell = cell
	_ghost_rotation = rot
	_ghost_result = layer.check(def, cell, rot, ignore_uid)
	if _ghost_result == ObjectLayer.Result.OK and ignore_uid == 0 and not _can_pay(def.cost):
		_ghost_result = ObjectLayer.Result.NO_MONEY
	if _ghost_result == ObjectLayer.Result.OK and ignore_uid == 0 and def.is_special() \
			and GameSession.inventory.count(def.id) <= 0:
		_ghost_result = ObjectLayer.Result.NO_ITEM
	var mask := layer.connection_mask(def.id, cell, ignore_uid) if def.connects else 0
	ObjectsView.configure(_ghost, def, cell, rot, variant, mask)
	_ghost.modulate = GHOST_OK if _ghost_result == ObjectLayer.Result.OK else GHOST_BAD
	_ghost.visible = show
	_ghost_shown = show


static func _rotation_of(def: PlaceableData, look: int) -> int:
	return look if def.is_rotatable() else 0


static func _cell_of(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / TILE), floori(world_pos.y / TILE))


## Top-left cell so the footprint is centred under the mouse.
static func _cell_under(world_pos: Vector2, def: PlaceableData, rotation: int) -> Vector2i:
	var size := def.footprint_for(rotation)
	return _cell_of(world_pos) - Vector2i(floori((size.x - 1) / 2.0), floori((size.y - 1) / 2.0))


func _pick(mouse: Vector2) -> int:
	var uid := layer.uid_at(_cell_of(mouse))
	if uid == 0:
		uid = view.pick(mouse)
	# Obstacles are cleared on foot; landmarks (the notice board) stay put.
	if uid != 0:
		var def := _def(layer.get_object(uid).id)
		if def is ObstacleData or (def and not def.is_catalog_item()):
			return 0
	return uid


func _def(def_id: StringName) -> PlaceableData:
	return layer.lookup.call(def_id) as PlaceableData


func _delete_input_held() -> bool:
	return Input.is_action_pressed(&"build_delete") or Input.is_action_pressed(&"build_secondary")


func _wallet() -> Wallet:
	return wallet.call() as Wallet if wallet.is_valid() else null


func _can_pay(leaves: int) -> bool:
	var w := _wallet()
	return w == null or w.amount(&"leaves") >= leaves


func _fail_text(result: ObjectLayer.Result) -> String:
	match result:
		ObjectLayer.Result.NO_MONEY:
			var price := 0
			if _selected:
				price = _selected.cost
			elif _brush:
				price = _brush.cost
			return tr(&"BUILD_FAIL_MONEY") % price
		ObjectLayer.Result.NOT_LAND:
			return tr(&"BUILD_FAIL_NOT_LAND")
		ObjectLayer.Result.OCCUPIED:
			return tr(&"BUILD_FAIL_OCCUPIED")
		ObjectLayer.Result.LIMIT:
			return tr(&"BUILD_FAIL_LIMIT") % layer.max_objects
		ObjectLayer.Result.PLAYER_IN_WAY:
			return tr(&"BUILD_FAIL_PLAYER")
		ObjectLayer.Result.ON_WATER:
			return tr(&"BUILD_FAIL_ON_WATER")
		ObjectLayer.Result.NEEDS_WATER:
			return tr(&"BUILD_FAIL_NEEDS_WATER")
		ObjectLayer.Result.NO_ITEM:
			return tr(&"BUILD_FAIL_NO_ITEM")
		ObjectLayer.Result.BAG_FULL:
			return tr(&"BUILD_FAIL_BAG_FULL")
	return ""


func _hover_def() -> PlaceableData:
	var obj := layer.get_object(_hover_uid)
	return _def(obj.id) if obj else null


## Objects with a single look (lanterns, fences) get the hint without "R".
static func _with_r(key: StringName, def: PlaceableData) -> StringName:
	return key if def == null or def.look_count() > 1 else StringName(String(key) + "_FIXED")


func _refresh_hint() -> void:
	var key := &""
	if active:
		if _drag:
			key = _with_r(&"BUILD_HINT_MOVING", _def(_drag.id))
		elif _brush:
			key = &"BUILD_HINT_BRUSH"
		elif _selected:
			key = _with_r(&"BUILD_HINT_PLACING", _selected)
		elif _hover_obstacle:
			key = &"CLEAR_HINT_BUILD"
		elif _hover_uid != 0:
			key = _with_r(&"BUILD_HINT_OBJECT", _hover_def())
		else:
			key = &"BUILD_HINT_EMPTY"
	if key != &"" and Touch.enabled:
		var touch_key := StringName(String(key) + "_TOUCH")
		if tr(touch_key) != String(touch_key):
			key = touch_key
	var text := tr(key) if key != &"" else ""
	if text != _hint:
		_hint = text
		hint_changed.emit(text)
