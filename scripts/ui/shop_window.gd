class_name ShopWindow
extends CanvasLayer
## A trader's stall: greeting, today's goods with prices and how many are
## left. Rare lines are framed in their rarity colour. Pauses the island.

signal closed()

const WIDTH := 400.0
const ROW_ICON := Vector2(20, 20)

var _director: TraderDirector
var _trader: TraderData
var _title: Label
var _greet: Label
var _rows: VBoxContainer
var _status: Label


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	GameSession.wallet_changed.connect(func(_c: StringName, _a: int, _d: int) -> void: _refresh())
	GameSession.inventory_changed.connect(_refresh)


func open_for(t: TraderData, director: TraderDirector) -> void:
	_trader = t
	_director = director
	_status.text = ""
	visible = true
	get_tree().paused = true
	_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	closed.emit()


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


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
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	panel.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	_title = _label("")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_color_override(&"font_color", Palette.GOLD.darkened(0.35))
	header.add_child(_title)
	var close_button := Button.new()
	close_button.text = &"BAG_CLOSE"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_greet = _label("")
	_greet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_greet.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_child(_greet)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 2)
	box.add_child(_rows)
	_status = _label("")
	box.add_child(_status)


func _label(text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.text = text
	return l


func _refresh() -> void:
	if not visible or _trader == null or _director == null:
		return
	_title.text = tr(_trader.name_key) + " · " + tr(&"SHOP_LEAVES_AT")
	_greet.text = tr(_trader.greet_key)
	for child in _rows.get_children():
		child.queue_free()
	var stock: Array = _director.visitor.get("stock", [])
	var any := false
	for i in stock.size():
		var line: Dictionary = stock[i]
		if int(line["count"]) <= 0:
			continue
		any = true
		_rows.add_child(_row(i, line))
	if not any:
		_rows.add_child(_label(tr(&"SHOP_SOLD_OUT")))


func _row(i: int, line: Dictionary) -> Control:
	var item := Database.item(line["item"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_LIGHT_CREAM
	style.set_border_width_all(1)
	style.border_color = ItemData.rarity_color(item.rarity)
	frame.add_theme_stylebox_override(&"panel", style)
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.custom_minimum_size = ROW_ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(icon)
	row.add_child(frame)
	var name_label := _label(tr(item.name_key))
	name_label.custom_minimum_size = Vector2(140, 0)
	if item.rarity >= ItemData.Rarity.RARE:
		name_label.add_theme_color_override(&"font_color", ItemData.rarity_color(item.rarity).darkened(0.3))
		name_label.tooltip_text = tr(ItemData.RARITY_KEYS[item.rarity])
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)
	var stock_label := _label(tr(&"SHOP_STOCK") % int(line["count"]))
	stock_label.custom_minimum_size = Vector2(76, 0)
	row.add_child(stock_label)
	var price := _label(tr(&"SHOP_PRICE") % [tr(StringName("CUR_" + String(line["currency"]).to_upper())), int(line["price"])])
	price.custom_minimum_size = Vector2(118, 0)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(price)
	var buy := Button.new()
	buy.text = &"SHOP_BUY"
	buy.focus_mode = Control.FOCUS_NONE
	buy.disabled = not GameSession.wallet.can_afford({line["currency"]: int(line["price"])})
	buy.pressed.connect(_on_buy.bind(i))
	row.add_child(buy)
	return row


func _on_buy(i: int) -> void:
	var line: Dictionary = _director.visitor["stock"][i]
	var item := Database.item(line["item"])
	if _director.buy(i):
		_status.text = tr(&"SHOP_BOUGHT") % tr(item.name_key)
	else:
		_status.text = tr(&"SHOP_CANT")
	_refresh()
