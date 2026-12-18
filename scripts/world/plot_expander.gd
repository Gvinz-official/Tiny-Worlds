class_name PlotExpander
extends Node2D
## Build mode, nothing in hand: the plots next to the island are outlined
## over the sky with a "+" in the middle. Clicking one asks to open it for a
## level token (free) or for leaves; the island decides what happens next.

signal unlock_requested(plot: Vector2i)

const DASH := 4.0

var state: IslandState
## () -> bool: may it react now (build mode, nothing selected, no drag)?
var can_act: Callable
var active := false: set = set_active

var _hover := Vector2i(-1, -1)
var _time := 0.0


func set_active(value: bool) -> void:
	active = value
	_hover = Vector2i(-1, -1)
	queue_redraw()


## Expandable plot under [param world_pos], or (-1, -1).
func plot_at(world_pos: Vector2) -> Vector2i:
	if state == null:
		return Vector2i(-1, -1)
	var tile := Vector2i(floori(world_pos.x / IslandRenderer.TILE), floori(world_pos.y / IslandRenderer.TILE))
	var plot := IslandState.plot_of(tile)
	if plot in state.expandable_plots() and not state.is_land(tile):
		return plot
	return Vector2i(-1, -1)


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	var ready_now: bool = can_act.call() if can_act.is_valid() else true
	var over_ui := get_viewport().gui_get_hovered_control() != null
	var hover := plot_at(get_global_mouse_position()) if ready_now and not over_ui else Vector2i(-1, -1)
	if hover != _hover:
		_hover = hover
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or _hover == Vector2i(-1, -1):
		return
	if event.is_action_pressed(&"build_primary"):
		unlock_requested.emit(_hover)
		get_viewport().set_input_as_handled()


func hovered() -> Vector2i:
	return _hover


func _draw() -> void:
	if not active or state == null:
		return
	var size := float(IslandState.PLOT_SIZE * IslandRenderer.TILE)
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	for plot in state.expandable_plots():
		var rect := Rect2(Vector2(plot) * size, Vector2(size, size)).grow(-3.0)
		var hot := plot == _hover
		if hot:
			draw_rect(rect, Color(Palette.UI_LIGHT_CREAM, 0.18 + 0.08 * pulse))
		var c := Color(Palette.UI_LIGHT_CREAM, 0.9 if hot else 0.45)
		_dashed_rect(rect, c)
		var mid := rect.get_center().round()
		draw_rect(Rect2(mid + Vector2(-5, -1), Vector2(10, 2)), c)
		draw_rect(Rect2(mid + Vector2(-1, -5), Vector2(2, 10)), c)


func _dashed_rect(rect: Rect2, c: Color) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var t := 0.0
		while t < length:
			var p := (a + dir * t).round()
			var q := (p + dir * minf(DASH, length - t)).round()
			draw_rect(Rect2(Vector2(minf(p.x, q.x), minf(p.y, q.y)), (q - p).abs() + Vector2.ONE), c)
			t += DASH * 2.0
