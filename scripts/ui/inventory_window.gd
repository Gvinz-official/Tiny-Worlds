class_name InventoryWindow
extends CanvasLayer
## The bag (I / Tab): slot grid, item card with selling, currency exchange and
## bag upgrades; a second tab lists animals waiting in the bag. Pauses the
## island while open. Using a lure or letting an animal out happens where the
## player stands: the window only asks the island to do it.

signal use_requested(item_id: StringName)
signal release_requested(species_id: StringName, rare: bool)

enum Tab { ITEMS, CREATURES }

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
var _tab: Tab = Tab.ITEMS
var _tab_buttons: Array[Button] = []
var _use: Button
var _sort: Button
var _creatures: ScrollContainer
var _creature_list: VBoxContainer


func _ready() -> void:
	add_to_group(&"ui_window")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_grid.columns = COLUMNS
	_sell_one.pressed.connect(_sell.bind(false))
	_sell_all.pressed.connect(_sell.bind(true))
	_expand.pressed.connect(_on_expand)
	_diamond.pressed.connect(_exchange.bind(&"diamonds"))
	_stardust.pressed.connect(_exchange.bind(&"stardust"))
	_close.pressed.connect(close)
	_build_extras()
	GameSession.inventory_changed.connect(_refresh)
	GameSession.collection_changed.connect(_refresh)
	GameSession.wallet_changed.connect(func(_c: StringName, _a: int, _d: int) -> void: _refresh_buttons())
	Events.locale_changed.connect(func(_l: String) -> void: _refresh())


## Tabs, the "use here" button and the animals list (built in code).
func _build_extras() -> void:
	var header := _close.get_parent()
	for t in [Tab.ITEMS, Tab.CREATURES]:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_tab.bind(t))
		UiSkin.tab(b, "bag" if t == Tab.ITEMS else "paw")
		header.add_child(b)
		header.move_child(b, _close.get_index())
		_tab_buttons.append(b)
	_use = Button.new()
	_use.pressed.connect(_on_use)
	var card := _sell_one.get_parent().get_parent()
	card.add_child(_use)
	card.move_child(_use, _sell_one.get_parent().get_index() + 1)
	_creatures = ScrollContainer.new()
	_creatures.custom_minimum_size = Vector2(380, 150)
	_creatures.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_creature_list = VBoxContainer.new()
	_creature_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_creature_list.add_theme_constant_override(&"separation", 2)
	_creatures.add_child(_creature_list)
	_grid.get_parent().get_parent().add_child(_creatures)
	_grid.get_parent().get_parent().move_child(_creatures, _grid.get_parent().get_index() + 1)
	_creatures.visible = false
	_sort = Button.new()
	_sort.focus_mode = Control.FOCUS_NONE
	_sort.pressed.connect(_on_sort)
	_expand.get_parent().add_child(_sort)
	_expand.get_parent().move_child(_sort, 0)


func open(tab: Tab = Tab.ITEMS) -> void:
	Audio.sfx(&"ui_open")
	_tab = tab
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


func _set_tab(t: Tab) -> void:
	_tab = t
	_status.text = ""
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	var titles := [&"BAG_TAB_ITEMS", &"BAG_TAB_CREATURES"]
	for i in _tab_buttons.size():
		_tab_buttons[i].text = tr(titles[i])
		_tab_buttons[i].button_pressed = i == _tab
	var items_tab := _tab == Tab.ITEMS
	_sort.text = tr(&"BAG_SORT")
	_sort.visible = items_tab
	_grid.get_parent().visible = items_tab
	_creatures.visible = not items_tab
	if not items_tab:
		_refresh_creatures()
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
	_desc.text = tr(item.desc_key) + ("\n" + tr(&"ITEM_PLACES_HINT") if item.places != &"" else "") + ("\n" + tr(&"ITEM_HAT_HINT") if item.hat != &"" else "")
	_price.text = tr(&"BAG_PRICE") % item.sell_price if item.sell_price > 0 else tr(&"BAG_NO_SALE")


func _refresh_buttons() -> void:
	if not is_node_ready():
		return
	var s: Variant = GameSession.inventory.slot(_selected) if _selected >= 0 else null
	var item: ItemData = Database.item(s["id"]) if s != null else null
	var can_sell := item != null and item.sell_price > 0
	_use.visible = item != null and item.is_lure
	_use.text = tr(&"BAG_USE_HERE")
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
		Audio.sfx(&"coins")
		_status.text = tr(&"BAG_SOLD") % earned


func _on_use() -> void:
	var s: Variant = GameSession.inventory.slot(_selected) if _selected >= 0 else null
	if s != null:
		use_requested.emit(s["id"])


## Shows a result line from the island (what happened / what is missing).
func show_status(text: String) -> void:
	_status.text = text


func _refresh_creatures() -> void:
	for child in _creature_list.get_children():
		child.queue_free()
	var any := false
	for species in Database.all_creatures():
		for rare in [false, true]:
			var n := GameSession.boxed_count(species.id, rare)
			if n <= 0:
				continue
			any = true
			var row := HBoxContainer.new()
			row.add_theme_constant_override(&"separation", 6)
			var icon := TextureRect.new()
			icon.texture = species.icon(rare)
			icon.custom_minimum_size = Vector2(18, 18)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(icon)
			var label := Label.new()
			label.theme_type_variation = &"PanelLabel"
			label.text = "%s ×%d" % [species.display_name(rare), n]
			if rare:
				label.add_theme_color_override(&"font_color", ItemData.rarity_color(ItemData.Rarity.RARE).darkened(0.35))
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			var out := Button.new()
			out.text = tr(&"BAG_RELEASE_HERE")
			out.focus_mode = Control.FOCUS_NONE
			out.pressed.connect(func() -> void: release_requested.emit(species.id, rare))
			row.add_child(out)
			_creature_list.add_child(row)
	if not any:
		var empty := Label.new()
		empty.theme_type_variation = &"PanelLabel"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(300, 0)
		empty.text = tr(&"BAG_NO_CREATURES")
		_creature_list.add_child(empty)


func _on_expand() -> void:
	if GameSession.buy_bag_upgrade():
		_status.text = tr(&"BAG_EXPANDED")


func _exchange(from: StringName) -> void:
	GameSession.wallet.convert_down(from, 1)


func _on_sort() -> void:
	_selected = -1
	GameSession.inventory.sort()
	_refresh()
