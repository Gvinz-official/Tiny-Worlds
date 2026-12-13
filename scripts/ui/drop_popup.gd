class_name DropPopup
extends Node2D
## "+N" with a currency icon that floats up from where a reward dropped,
## then fades out and frees itself.

const ICONS := {
	&"leaves": preload("res://assets/sprites/ui/currency_leaves.png"),
	&"stardust": preload("res://assets/sprites/ui/currency_stardust.png"),
	&"diamonds": preload("res://assets/sprites/ui/currency_diamonds.png"),
}
const RISE := 14.0
const DURATION := 1.3

@onready var _icon: Sprite2D = $Icon
@onready var _label: Label = $Amount


func show_reward(reward: StringName, amount: int, delay: float = 0.0) -> void:
	_icon.texture = ICONS.get(reward)
	_label.text = "+%d" % amount
	if reward == &"diamonds":
		_label.add_theme_color_override(&"font_color", Palette.LIGHT_WATER)
	elif reward == &"stardust":
		_label.add_theme_color_override(&"font_color", Palette.FLOWER_YELLOW)
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, ^"modulate:a", 1.0, 0.12)
	tween.parallel().tween_property(self, ^"position:y", position.y - RISE, DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)


func _process(_delta: float) -> void:
	# Keep the text on whole pixels while it floats.
	global_position = global_position.round()
