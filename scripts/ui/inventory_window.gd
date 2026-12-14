class_name InventoryWindow
extends CanvasLayer
## The bag (I / Tab): slot grid, item card with selling, currency exchange and
## bag upgrades. Pauses the island while open.

const COLUMNS := 8

@onready var _grid: GridContainer = %Grid
@onready var _slots_label: Label = %SlotsLabel
@onready var _name: Label = %ItemName
@onready var _rarity: Label = %ItemRarity
@onready var _desc: Label = %ItemDesc
@onready var _price: Label = %ItemPrice
@onready var _sell_one: Button = %SellOne
@onready var _sell_all: Button = %SellAll
@onready var _expand: Button = %Expand
@onready var _diamond: Button = %ExchangeDiamond
@onready var _stardust: Button = %ExchangeStardust
@onready var _status: Label = %Status
@onready var _close: Button = %Close

var _selected := -1
var _buttons: Array[ItemSlotButton] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_grid.columns = COLUMNS
	_sell_one.pressed.connect(_sell.bind(false))
	_sell_all.pressed.connect(_sell.bind(true))
	_expand.pressed.connect(_on_expand)
	_diamond.pressed.connect(_exchange.bind(&"diamonds"))
	_stardust.pressed.connect(_exchange.bind(&"stardust"))
	_close.pressed.connect(close)
	GameSession.inventory_changed.connect(_refresh)
	GameSession.wallet_changed.connect(func(_c: StringName, _a: int, _d: int) -> void: _refresh_buttons())
	Events.locale_changed.connect(func(_l: String) -> void: _refresh())


func open() -> void:
	visible = true
	get_tree().paused = true
	_status.text = ""
	_refresh()


func close() -> void:
	visible = false
	get_tree().paused = false


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"inventory"):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if not is_node_ready():
		return
	var inv := GameSession.inventory
	while _buttons.size() < inv.size():
		var b := ItemSlotButton.new()
		b.pressed.connect(_select.bind(_buttons.size()))
		_grid.add_child(b)
		_buttons.append(b)
	while _buttons.size() > inv.size():
		var b: ItemSlotButton = _buttons.pop_back()
		_grid.remove_child(b)
		b.queue_free()
	for i in inv.size():
		var s: Variant = inv.slot(i)
		_buttons[i].show_item(Database.item(s["id"]) if s != null else null, int(s["count"]) if s != null else 0)
		_buttons[i].selected = i == _selected
	if _selected >= inv.size() or (_selected >= 0 and inv.slot(_selected) == null):
		_selected = -1
	_slots_label.text = tr(&"BAG_SLOTS") % [inv.used_slots(), inv.size()]
	_diamond.text = tr(&"EXCHANGE_DIAMOND") % Wallet.STARDUST_PER_DIAMOND
	_stardust.text = tr(&"EXCHANGE_STARDUST") % Wallet.LEAVES_PER_STARDUST
	_refresh_card()
	_refresh_buttons()


func _refresh_card() -> void:
	var s: Variant = GameSession.inventory.slot(_selected) if _selected >= 0 else null
	var item: ItemData = Database.item(s["id"]) if s != null else null
	if item == null:
		_name.text = tr(&"BAG_EMPTY_HINT")
		_name.remove_theme_color_override(&"font_color")
		_rarity.text = ""
		_desc.text = ""
		_price.text = ""
		return
	_name.text = "%s ×%d" % [tr(item.name_key), int(s["count"])]
	_rarity.text = tr(ItemData.RARITY_KEYS[item.rarity])
	_rarity.add_theme_color_override(&"font_color", ItemData.rarity_color(item.rarity).darkened(0.35))
	_desc.text = tr(item.desc_key)
	_price.text = tr(&"BAG_PRICE") % item.sell_price if item.sell_price > 0 else tr(&"BAG_NO_SALE")


func _refresh_buttons() -> void:
	if not is_node_ready():
		return
	var s: Variant = GameSession.inventory.slot(_selected) if _selected >= 0 else null
	var item: ItemData = Database.item(s["id"]) if s != null else null
	var can_sell := item != null and item.sell_price > 0
	_sell_one.disabled = not can_sell
	_sell_all.disabled = not can_sell
	var price := GameSession.inventory.next_upgrade_price()
	if price.is_empty():
		_expand.text = tr(&"BAG_EXPAND_MAX")
		_expand.disabled = true
	else:
		_expand.text = tr(&"BAG_EXPAND") % [Inventory.SLOTS_PER_UPGRADE, price_text(price)]
		_expand.disabled = not GameSession.wallet.can_afford(price)
	_diamond.disabled = GameSession.wallet.amount(&"diamonds") < 1
	_stardust.disabled = GameSession.wallet.amount(&"stardust") < 1


static func price_text(price: Dictionary) -> String:
	var parts: PackedStringArray = []
	for c: StringName in price:
		var key := &"PRICE_LEAVES" if c == &"leaves" else &"PRICE_STARDUST"
		parts.append(TranslationServer.translate(key) % int(price[c]))
	return ", ".join(parts)


func _select(i: int) -> void:
	_selected = i if GameSession.inventory.slot(i) != null else -1
	for b in _buttons.size():
		_buttons[b].selected = b == _selected
	_refresh_card()
	_refresh_buttons()


func _sell(all: bool) -> void:
	if _selected < 0:
		return
	var s: Variant = GameSession.inventory.slot(_selected)
	if s == null:
		return
	var earned := GameSession.sell_from_slot(_selected, int(s["count"]) if all else 1)
	if earned > 0:
		_status.text = tr(&"BAG_SOLD") % earned


func _on_expand() -> void:
	if GameSession.buy_bag_upgrade():
		_status.text = tr(&"BAG_EXPANDED")


func _exchange(from: StringName) -> void:
	GameSession.wallet.convert_down(from, 1)
