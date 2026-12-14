class_name WalletHud
extends PanelContainer
## Top bar: leaves, stardust and diamonds. Numbers flash when they change.

const ICONS := {
	&"leaves": preload("res://assets/sprites/ui/currency_leaves.png"),
	&"stardust": preload("res://assets/sprites/ui/currency_stardust.png"),
	&"diamonds": preload("res://assets/sprites/ui/currency_diamonds.png"),
}

var _labels: Dictionary = {}   # StringName -> Label


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	add_child(row)
	for c in Wallet.CURRENCIES:
		var icon := TextureRect.new()
		icon.texture = ICONS[c]
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.tooltip_text = "CUR_" + String(c).to_upper()
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(icon)
		var label := Label.new()
		label.custom_minimum_size = Vector2(26, 0)
		row.add_child(label)
		_labels[c] = label
	GameSession.wallet_changed.connect(_on_changed)
	for c in Wallet.CURRENCIES:
		_show(c, GameSession.wallet.amount(c))


func _on_changed(currency: StringName, amount: int, delta: int) -> void:
	_show(currency, amount)
	if delta != 0 and is_inside_tree():
		var label: Label = _labels[currency]
		label.modulate = Palette.LIGHT_GREEN if delta > 0 else Palette.FLOWER_PINK
		var t := create_tween()
		t.tween_property(label, ^"modulate", Color.WHITE, 0.6)


func _show(currency: StringName, amount: int) -> void:
	(_labels[currency] as Label).text = str(amount)
