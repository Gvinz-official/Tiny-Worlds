class_name OfflineWindow
extends CanvasLayer
## "While you were away…": how long the player was gone and what the island
## gathered meanwhile (already in the wallet / bag). Pauses the island.

const WIDTH := 250.0

var _away: Label
var _list: Label
var _ok: Button


func _ready() -> void:
	add_to_group(&"ui_window")
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func show_gifts(seconds: float, rewards: Array) -> void:
	_away.text = tr(&"OFFLINE_AWAY") % duration_text(seconds)
	_list.text = GoalsWindow.rewards_text(rewards)
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept")):
		close()
		get_viewport().set_input_as_handled()


## "2 h 15 min" / "40 min".
static func duration_text(seconds: float) -> String:
	var minutes := floori(seconds / 60.0)
	if minutes >= 60:
		return TranslationServer.translate(&"TIME_HM") % [minutes / 60, minutes % 60]
	return TranslationServer.translate(&"TIME_M") % maxi(1, minutes)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(GoalsWindow.DIM, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 5)
	panel.add_child(rows)
	var title := _label(&"OFFLINE_TITLE")
	title.theme_type_variation = &"TitleLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)
	_away = _label(&"")
	rows.add_child(_away)
	rows.add_child(_label(&"OFFLINE_CAP"))
	rows.add_child(_label(&"OFFLINE_GOT"))
	_list = _label(&"")
	rows.add_child(_list)
	_ok = Button.new()
	_ok.text = &"OFFLINE_OK"
	_ok.pressed.connect(close)
	rows.add_child(_ok)


func _label(key: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.text = key
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH, 0)
	return l
