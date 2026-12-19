class_name ConfirmBox
extends CanvasLayer
## Small yes/no question over the game. Call [method ask]; the callback runs
## only on "yes".

@onready var _text: Label = %Text
@onready var _yes: Button = %Yes
@onready var _no: Button = %No

var _on_yes: Callable


func _ready() -> void:
	add_to_group(&"ui_window")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_yes.pressed.connect(func() -> void:
		_close()
		if _on_yes.is_valid():
			_on_yes.call())
	_no.pressed.connect(_close)


func ask(text: String, on_yes: Callable, yes_key: StringName = &"CONFIRM_YES", no_key: StringName = &"CONFIRM_NO") -> void:
	_text.text = text
	_yes.text = tr(yes_key)
	_no.text = tr(no_key)
	_on_yes = on_yes
	visible = true


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	visible = false
