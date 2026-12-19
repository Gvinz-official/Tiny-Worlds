class_name BuildCatalog
extends PanelContainer
## Bottom build panel: category tabs, item cards (icon + price) and the
## object counter. Items are PlaceableData, or TerrainBrushData in the
## "Land" tab. Keys 1-9 pick the cards of the open tab.

signal item_chosen(def: Resource)

const TERRAIN_TAB := &"terrain"

const HOTKEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]

var layer: ObjectLayer: set = set_layer

var _category: StringName = PlaceableData.CATEGORIES[0]
var _selected_id: StringName = &""
var _tab_group := ButtonGroup.new()
var _item_buttons: Dictionary = {}    # StringName -> CatalogCard
var _cards: Array[CatalogCard] = []
var _shown_level := 0

@onready var _tabs: HBoxContainer = %Tabs
@onready var _items: HBoxContainer = %Items
@onready var _counter: Label = %Counter


func _ready() -> void:
	for cat in PlaceableData.CATEGORIES + [TERRAIN_TAB]:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.focus_mode = Control.FOCUS_NONE
		tab.text = "CAT_" + String(cat).to_upper()
		tab.button_pressed = cat == _category
		tab.pressed.connect(_show_category.bind(cat))
		UiSkin.tab(tab, {&"nature": "tree", &"flowers": "flower", &"decor": "lantern",
			&"buildings": "house", &"special": "star", TERRAIN_TAB: "shovel"}.get(cat, "star"))
		_tabs.add_child(tab)
	Events.locale_changed.connect(_on_locale_changed)
	GameSession.progress_changed.connect(_on_progress_changed)
	GameSession.inventory_changed.connect(func() -> void:
		if _category == &"special":
			_show_category(_category))
	GameSession.wallet_changed.connect(_refresh_affordable.unbind(3))
	_show_category(_category)


func set_layer(value: ObjectLayer) -> void:
	layer = value
	layer.object_added.connect(_on_objects_changed)
	layer.object_removed.connect(_on_objects_changed)
	_update_counter()


## Highlights the button of [param def] (or none).
func set_selected(def: Resource) -> void:
	_selected_id = _id_of(def)
	for id: StringName in _item_buttons:
		var b: Button = _item_buttons[id]
		b.set_pressed_no_signal(id == _selected_id)


func _on_progress_changed() -> void:
	if GameSession.island_level != _shown_level:
		_show_category(_category)
	_update_counter()


func _show_category(cat: StringName) -> void:
	_category = cat
	_shown_level = GameSession.island_level
	for child in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	_item_buttons.clear()
	_cards.clear()
	if cat == TERRAIN_TAB:
		for brush in Database.terrain_brushes():
			_add_item(brush, brush.icon, tr(brush.name_key),
				tr(&"BUILD_COST_TILE") % brush.cost if brush.cost > 0 else "")
	elif cat == &"special":
		# Bought from traders: only what the bag holds, with how many.
		for def in Database.placeables_in(cat):
			var n := GameSession.inventory.count(def.id)
			if n > 0:
				_add_item(def, def.icon, tr(def.name_key), tr(&"BUILD_IN_BAG") % n)
				(_item_buttons[_id_of(def)] as CatalogCard).in_bag = n
		if _items.get_child_count() == 0:
			var empty := Label.new()
			empty.theme_type_variation = &"PanelLabel"
			empty.text = tr(&"BUILD_SPECIAL_EMPTY")
			_items.add_child(empty)
	else:
		for def in Database.placeables_in(cat):
			_add_item(def, def.icon, tr(def.name_key), tr(&"BUILD_COST") % def.cost)
	_refresh_affordable()


func _add_item(def: Resource, _icon: Texture2D, title: String, cost_text: String) -> void:
	var id := _id_of(def)
	var b := CatalogCard.new()
	b.def = def
	b.price = int(def.get(&"cost"))
	b.tooltip_text = title if cost_text.is_empty() else "%s\n%s" % [title, cost_text]
	b.button_pressed = id == _selected_id
	b.pressed.connect(_on_item_pressed.bind(def))
	if not GameSession.is_unlocked(def):
		var need := int(def.get(&"unlock_level"))
		b.disabled = true
		var season: Variant = def.get(&"season_only")
		if def.has_method(&"in_season") and not def.call(&"in_season"):
			b.lock_text = tr(&"SEASON_ONLY_SHORT")
			b.tooltip_text = "%s\n%s" % [title, tr(&"SEASON_ONLY_" + String(season).to_upper())]
		else:
			b.lock_level = need
			b.tooltip_text = "%s\n%s" % [title, tr(&"BUILD_LOCKED") % need]
	else:
		_cards.append(b)
		if _cards.size() <= HOTKEYS.size():
			b.hotkey = _cards.size()
	_items.add_child(b)
	_item_buttons[id] = b


## Prices you can't pay right now turn red (re-checked when leaves change).
func _refresh_affordable() -> void:
	var leaves := GameSession.wallet.amount(&"leaves") if GameSession.wallet else 0
	for c in _cards:
		c.affordable = c.price <= leaves
		c.queue_redraw()


## Keys 1-9 pick the matching card of the open tab (only while visible).
func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or not is_visible_in_tree():
		return
	var i := HOTKEYS.find(k.physical_keycode)
	if i < 0 or i >= _cards.size():
		return
	_on_item_pressed(_cards[i].def)
	get_viewport().set_input_as_handled()


func _on_item_pressed(def: Resource) -> void:
	# Clicking the selected item again deselects it.
	item_chosen.emit(null if _id_of(def) == _selected_id else def)


## Brush ids are prefixed so they never clash with object ids.
static func _id_of(def: Resource) -> StringName:
	if def is TerrainBrushData:
		return StringName("brush:" + String((def as TerrainBrushData).id))
	if def is PlaceableData:
		return (def as PlaceableData).id
	return &""


func _on_objects_changed(_obj: PlacedObject) -> void:
	_update_counter()


func _update_counter() -> void:
	if layer:
		_counter.text = tr(&"HUD_OBJECTS") % [layer.count(), layer.max_objects]


func _on_locale_changed(_locale: String) -> void:
	_show_category(_category)
	_update_counter()
