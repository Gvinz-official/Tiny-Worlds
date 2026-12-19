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


const SCENE_PATH := "res://scenes/world/drop_popup.tscn"


## Shows one popup per reward, stacked upwards from [param at].
static func spawn(parent: Node, rewards: Array, at: Vector2) -> void:
	var scene := load(SCENE_PATH) as PackedScene
	for i in rewards.size():
		var popup: DropPopup = scene.instantiate()
		popup.position = at + Vector2(0, -6 - i * 11)
		parent.add_child(popup)
		popup.show_reward(rewards[i]["reward"], rewards[i]["amount"], i * 0.06)


static func icon_for(reward: StringName) -> Texture2D:
	if ICONS.has(reward):
		return ICONS[reward]
	var item := Database.item(reward)
	return item.icon if item else null


func show_reward(reward: StringName, amount: int, delay: float = 0.0) -> void:
	_icon.texture = icon_for(reward)
	_label.text = "+%d" % amount
	if reward == &"diamonds":
		_label.add_theme_color_override(&"font_color", Palette.LIGHT_WATER)
	elif reward == &"stardust":
		_label.add_theme_color_override(&"font_color", Palette.FLOWER_YELLOW)
	else:
		var item := Database.item(reward)
		if item and item.rarity > ItemData.Rarity.COMMON:
			_label.add_theme_color_override(&"font_color", ItemData.rarity_color(item.rarity))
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
