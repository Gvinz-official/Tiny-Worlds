class_name CreditsWindow
extends CanvasLayer
## Who made the game and the licences of what it uses.

var _text: Label


func _ready() -> void:
	add_to_group(&"ui_window")
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(GoalsWindow.DIM, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	panel.add_child(box)
	_text = Label.new()
	_text.theme_type_variation = &"PanelLabel"
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.custom_minimum_size = Vector2(340, 0)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_text)
	var ok := Button.new()
	ok.text = &"BAG_CLOSE"
	ok.pressed.connect(close)
	box.add_child(ok)


func open(author: String) -> void:
	Audio.sfx(&"ui_open")
	_text.text = tr(&"CREDITS_TEXT") % author
	visible = true


func close() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
