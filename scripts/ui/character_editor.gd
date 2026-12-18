class_name CharacterEditor
extends CanvasLayer
## Character editor. NEW mode opens before a new island (look + island
## name); WARDROBE mode opens from the pause menu (look only; hats the bag
## holds). Built in code; the preview turns with the arrows under it.

signal finished(appearance: CharacterAppearance, island_name: String)
signal cancelled()

enum Mode { NEW, WARDROBE }

const PREVIEW_SCALE := 4
const NAME_MAX := 20
const FPS := 4.0

var mode := Mode.NEW
## (hat id) -> bool: may this hat be worn. Invalid = every hat.
var hat_allowed: Callable

var look := CharacterAppearance.new()
var _title: Label
var _name_row: Control
var _name_edit: LineEdit
var _values: Dictionary = {}    # option -> Label
var _swatches: Dictionary = {}  # option -> ColorRect
var _ok: Button
var _preview: CharacterVisual
var _facing := CharacterVisual.Facing.DOWN
var _time := 0.0
var _rng := RandomNumberGenerator.new()

const OPTIONS: Array[StringName] = [&"gender", &"skin", &"hair_style", &"hair_color", &"outfit_style", &"outfit_color", &"hat"]


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_rng.randomize()
	_build()
	Events.locale_changed.connect(func(_l: String) -> void: _refresh())


## Opens with [param start] (a copy is edited).
func open(new_mode: Mode, start: CharacterAppearance = null) -> void:
	mode = new_mode
	look = start.duplicate_look() if start else CharacterAppearance.random(_rng)
	if not _hat_ok(look.hat):
		look.hat = ""
	_title.text = tr(&"EDITOR_TITLE_NEW") if mode == Mode.NEW else tr(&"EDITOR_TITLE_WARDROBE")
	_ok.text = tr(&"EDITOR_START") if mode == Mode.NEW else tr(&"EDITOR_DONE")
	_name_row.visible = mode == Mode.NEW
	_name_edit.text = ""
	visible = true
	if is_inside_tree() and mode == Mode.WARDROBE:
		get_tree().paused = true
	_refresh()


func close() -> void:
	visible = false
	if mode == Mode.WARDROBE:
		get_tree().paused = false


func is_open() -> bool:
	return visible


## Values option [param option] can take, in order.
func choices(option: StringName) -> Array[String]:
	match option:
		&"gender":
			return CharacterAppearance.GENDERS
		&"skin":
			return CharacterAppearance.ramp_names("skin")
		&"hair_style":
			return CharacterAppearance.HAIR_STYLES
		&"hair_color":
			return CharacterAppearance.ramp_names("hair")
		&"outfit_style":
			return CharacterAppearance.OUTFIT_STYLES
		&"outfit_color":
			return CharacterAppearance.ramp_names("outfit")
		&"hat":
			var hats: Array[String] = [""]
			for h in CharacterAppearance.HATS:
				if _hat_ok(h):
					hats.append(h)
			return hats
	return []


## Moves [param option] one step (+1 / -1), wrapping around.
func step(option: StringName, direction: int) -> void:
	var list := choices(option)
	if list.is_empty():
		return
	var i := list.find(String(look.get(option)))
	look.set(option, list[posmod(i + direction, list.size())])
	_refresh()


func randomize_look() -> void:
	var hat := look.hat
	look = CharacterAppearance.random(_rng)
	look.hat = hat
	_refresh()


func island_name() -> String:
	var n := _name_edit.text.strip_edges()
	return n if not n.is_empty() else tr(&"EDITOR_NAME_DEFAULT")


func _hat_ok(hat: String) -> bool:
	return hat.is_empty() or not hat_allowed.is_valid() or bool(hat_allowed.call(hat))


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_preview.show_frame(&"idle", _facing, int(_time * FPS) % CharacterVisual.frame_count(&"idle"))


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		_on_cancel()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(GoalsWindow.DIM, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	panel.add_child(rows)
	_title = _label("")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override(&"font_color", Palette.GOLD.darkened(0.35))
	rows.add_child(_title)

	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 10)
	rows.add_child(body)
	# Preview: the character at 4x on a little patch of grass.
	var left := VBoxContainer.new()
	body.add_child(left)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(120, 150)
	left.add_child(stage)
	var grass := ColorRect.new()
	grass.color = Palette.GRASS
	grass.position = Vector2(10, 118)
	grass.size = Vector2(100, 22)
	stage.add_child(grass)
	_preview = CharacterVisual.new()
	_preview.scale = Vector2(PREVIEW_SCALE, PREVIEW_SCALE)
	_preview.position = Vector2(60, 130)
	stage.add_child(_preview)
	var turn := HBoxContainer.new()
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(turn)
	turn.add_child(_small_button("<", func() -> void: _turn(1)))
	turn.add_child(_small_button(">", func() -> void: _turn(-1)))

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 4)
	grid.add_theme_constant_override(&"v_separation", 3)
	body.add_child(grid)
	for option in OPTIONS:
		grid.add_child(_label(tr(StringName("EDITOR_" + String(option).to_upper()))))
		grid.add_child(_small_button("<", step.bind(option, -1)))
		var value_box := HBoxContainer.new()
		value_box.custom_minimum_size = Vector2(128, 0)
		# A dark frame keeps light colours (cream = the panel) visible.
		var frame := ColorRect.new()
		frame.color = Palette.UI_DARK
		frame.custom_minimum_size = Vector2(12, 12)
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		value_box.add_child(frame)
		var swatch := ColorRect.new()
		swatch.position = Vector2.ONE
		swatch.size = Vector2(10, 10)
		frame.add_child(swatch)
		_swatches[option] = swatch
		var value := _label("")
		value_box.add_child(value)
		_values[option] = value
		grid.add_child(value_box)
		grid.add_child(_small_button(">", step.bind(option, 1)))

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override(&"separation", 6)
	name_row.add_child(_label(tr(&"EDITOR_NAME")))
	_name_edit = LineEdit.new()
	_name_edit.max_length = NAME_MAX
	_name_edit.custom_minimum_size = Vector2(180, 0)
	_name_edit.placeholder_text = tr(&"EDITOR_NAME_DEFAULT")
	name_row.add_child(_name_edit)
	_name_row = name_row
	rows.add_child(name_row)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 8)
	rows.add_child(buttons)
	var random := Button.new()
	random.text = &"EDITOR_RANDOM"
	random.pressed.connect(randomize_look)
	buttons.add_child(random)
	var cancel := Button.new()
	cancel.text = &"EDITOR_CANCEL"
	cancel.pressed.connect(_on_cancel)
	buttons.add_child(cancel)
	_ok = Button.new()
	_ok.pressed.connect(_on_ok)
	buttons.add_child(_ok)


func _label(text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.text = text
	return l


func _small_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(18, 0)
	b.pressed.connect(on_press)
	return b


func _turn(direction: int) -> void:
	var order: Array[CharacterVisual.Facing] = [CharacterVisual.Facing.DOWN, CharacterVisual.Facing.LEFT,
		CharacterVisual.Facing.UP, CharacterVisual.Facing.RIGHT]
	_facing = order[posmod(order.find(_facing) + direction, order.size())]


func _refresh() -> void:
	if _preview == null:
		return
	_preview.apply(look)
	for option in OPTIONS:
		var list := choices(option)
		var current := String(look.get(option))
		var label: Label = _values[option]
		var swatch: ColorRect = _swatches[option]
		var frame := swatch.get_parent() as ColorRect
		frame.visible = false
		match option:
			&"gender":
				label.text = tr(&"EDITOR_FEMALE") if current == "f" else tr(&"EDITOR_MALE")
			&"skin", &"hair_color", &"outfit_color":
				var group := "skin" if option == &"skin" else ("hair" if option == &"hair_color" else "outfit")
				frame.visible = true
				swatch.color = Color((Palette.RAMPS[group][current] as Array)[1])
				label.text = "%d / %d" % [list.find(current) + 1, list.size()]
			&"hat":
				label.text = tr(&"EDITOR_NO_HAT") if current.is_empty() else tr(StringName("HAT_" + current.to_upper()))
			_:
				label.text = tr(StringName(String(option).to_upper() + "_" + current.to_upper()))


func _on_ok() -> void:
	var result := look.duplicate_look()
	var n := island_name()
	close()
	finished.emit(result, n)


func _on_cancel() -> void:
	close()
	cancelled.emit()
