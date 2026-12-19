class_name WalletHud
extends PanelContainer
## Top bar: leaves, stardust and diamonds. Numbers flash and pop when they
## change, and a little "+12" / "-30" floats up out of the panel.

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
		var t := get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t.tween_property(label, ^"modulate", Color.WHITE, 0.6)
		_hop(label)
		_float_delta(label, delta)


## The number pops a little bigger and settles back (scale, so the row's
## layout never moves).
func _hop(label: Label) -> void:
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * 1.3
	var t := get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(label, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## "+N" rises from under the number and fades (drawn above other HUD).
func _float_delta(label: Label, delta: int) -> void:
	var f := Label.new()
	f.text = ("+%d" if delta > 0 else "%d") % delta
	f.add_theme_color_override(&"font_color", Palette.LIGHT_GREEN if delta > 0 else Palette.FLOWER_PINK)
	f.top_level = true
	f.z_index = 10
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	var start := label.global_position + Vector2(0, size.y - 4)
	f.global_position = start
	var t := get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	t.tween_property(f, ^"global_position:y", start.y + 10.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(f, ^"modulate:a", 0.0, 0.9).set_delay(0.3)
	t.chain().tween_callback(f.queue_free)


func _show(currency: StringName, amount: int) -> void:
	(_labels[currency] as Label).text = str(amount)
