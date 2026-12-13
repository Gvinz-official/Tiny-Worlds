class_name BuildCatalog
extends PanelContainer
## Bottom build panel: category tabs, item buttons and the object counter.
## Items are PlaceableData, or TerrainBrushData in the "Land" tab.

signal item_chosen(def: Resource)

const TERRAIN_TAB := &"terrain"

const ITEM_BUTTON_SIZE := Vector2(26, 26)

var layer: ObjectLayer: set = set_layer

var _category: StringName = PlaceableData.CATEGORIES[0]
var _selected_id: StringName = &""
var _tab_group := ButtonGroup.new()
var _item_buttons: Dictionary = {}    # StringName -> Button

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
		_tabs.add_child(tab)
	Events.locale_changed.connect(_on_locale_changed)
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


func _show_category(cat: StringName) -> void:
	_category = cat
	for child in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	_item_buttons.clear()
	if cat == TERRAIN_TAB:
		for brush in Database.terrain_brushes():
			_add_item(brush, brush.icon, tr(brush.name_key),
				tr(&"BUILD_COST_TILE") % brush.cost if brush.cost > 0 else "")
	else:
		for def in Database.placeables_in(cat):
			_add_item(def, def.icon, tr(def.name_key), tr(&"BUILD_COST") % def.cost)


func _add_item(def: Resource, icon: Texture2D, title: String, cost_text: String) -> void:
	var id := _id_of(def)
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = ITEM_BUTTON_SIZE
	b.icon = icon
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = title if cost_text.is_empty() else "%s\n%s" % [title, cost_text]
	b.button_pressed = id == _selected_id
	b.pressed.connect(_on_item_pressed.bind(def))
	_items.add_child(b)
	_item_buttons[id] = b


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
