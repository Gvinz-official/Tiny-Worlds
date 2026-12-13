class_name HudToast
extends Label
## Short on-screen message that fades out by itself.

const SHOW_SECONDS := 1.6
const FADE_SECONDS := 0.4

var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0


func show_message(text: String) -> void:
	if text.is_empty():
		return
	self.text = text
	if _tween:
		_tween.kill()
	modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(SHOW_SECONDS)
	_tween.tween_property(self, ^"modulate:a", 0.0, FADE_SECONDS)
