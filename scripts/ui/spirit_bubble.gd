class_name SpiritBubble
extends PanelContainer
## What the island spirit says: a small panel on the left that never blocks
## the game. The line types itself out (speed from the text_speed setting);
## a click shows it all at once. Under it: the current goal, and during the
## tutorial a "skip" button that asks once more before it acts.

signal skip_requested()

const WIDTH := 196.0
## Characters per second at text speed 1.0.
const CHARS_PER_SECOND := 40.0
const SURE_SECONDS := 3.0

var _portrait := TextureRect.new()
var _atlas := AtlasTexture.new()
var _say := Label.new()
var _goal := Label.new()
var _step := Label.new()
var _skip := Button.new()
var _typed := 0.0
var _time := 0.0
var _hide_in := 0.0
var _sure_left := 0.0


func _ready() -> void:
	position = Vector2(4, 52)
	custom_minimum_size.x = WIDTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	# Step aside while any window is open (also while the tree is paused).
	get_tree().process_frame.connect(_sync_cover)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 5)
	add_child(row)
	_atlas.atlas = Spirit.TEXTURE
	_atlas.region = Rect2(0, 0, Spirit.TEXTURE.get_width() / float(Spirit.FRAMES), Spirit.TEXTURE.get_height())
	_portrait.texture = _atlas
	_portrait.custom_minimum_size = _atlas.region.size * 2.0 / ArtScale.DENSITY
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 2)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rows)
	for l: Label in [_say, _goal]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = WIDTH - _portrait.custom_minimum_size.x - 14
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(l)
	_say.theme_type_variation = &"PanelLabel"
	# Lay out the whole line from the start, so the panel doesn't grow while typing.
	_say.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_goal.add_theme_color_override(&"font_color", Palette.GOLD.darkened(0.4))
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(bottom)
	_step.theme_type_variation = &"PanelLabel"
	_step.modulate = Color(1, 1, 1, 0.6)
	_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_step)
	_skip.flat = true
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(_on_skip)
	bottom.add_child(_skip)


## Shows a line. [param goal] may be empty; [param step_text] like "2 / 8"
## also turns on the skip button. [param linger] > 0 hides it after that
## many seconds once fully typed.
func say(text: String, goal: String = "", step_text: String = "", linger: float = 0.0) -> void:
	_say.text = text
	_say.visible_characters = 0
	_typed = 0.0
	_goal.text = goal
	_goal.visible = not goal.is_empty()
	_step.text = step_text
	_skip.visible = not step_text.is_empty()
	_sure_left = 0.0
	_skip.text = tr(&"TUT_SKIP")
	_hide_in = linger
	visible = true


## Updates only the goal line (e.g. after a key was rebound).
func set_goal(goal: String) -> void:
	_goal.text = goal
	_goal.visible = not goal.is_empty()


func close() -> void:
	visible = false


func is_typing() -> bool:
	return _say.visible_characters >= 0 and _say.visible_characters < _say.get_total_character_count()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_atlas.region.position.x = (int(_time * Spirit.FPS) % Spirit.FRAMES) * _atlas.region.size.x
	if is_typing():
		_typed += delta * CHARS_PER_SECOND * float(Settings.get_value(&"text_speed"))
		_say.visible_characters = mini(int(_typed), _say.get_total_character_count())
		if _say.visible_characters >= _say.get_total_character_count():
			_say.visible_characters = -1
		return
	if _sure_left > 0.0:
		_sure_left -= delta
		if _sure_left <= 0.0:
			_skip.text = tr(&"TUT_SKIP")
	if _hide_in > 0.0:
		_hide_in -= delta
		if _hide_in <= 0.0:
			close()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if is_typing():
			_say.visible_characters = -1
		elif _hide_in > 0.0:
			close()
		accept_event()


func _on_skip() -> void:
	if _sure_left > 0.0:
		_sure_left = 0.0
		skip_requested.emit()
		return
	_sure_left = SURE_SECONDS
	_skip.text = tr(&"TUT_SKIP_SURE")


## Fades the bubble out while a window (bag, album, pause...) is open.
func _sync_cover() -> void:
	if not is_inside_tree():
		return               # the island is being swapped out
	var covered := false
	for w: Node in get_tree().get_nodes_in_group(&"ui_window"):
		if UiFx.is_open(w):
			covered = true
			break
	var target := 0.0 if covered else 1.0
	modulate.a = move_toward(modulate.a, target, 0.15)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if covered else Control.MOUSE_FILTER_STOP
