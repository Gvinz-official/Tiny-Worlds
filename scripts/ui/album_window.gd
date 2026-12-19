class_name AlbumWindow
extends CanvasLayer
## The album (C): every species as a card. Undiscovered ones show only a
## silhouette and a riddle-like hint; a bulb (diamonds) reveals the exact
## conditions. Discovered ones show the full recipe, the rare colouring (once
## met), how many live on the island or wait in the bag, and sell their lure.
## A second tab lists the fish from the ponds: silhouettes and a hint until
## caught, then the description and how many were landed.
## Built in code; pauses the island while open.

const COLUMNS := 4
const CELL := Vector2(44, 40)
const CARD_WIDTH := 220.0
const GRID_HEIGHT := 236.0
const SILHOUETTE := Color("#283B42")

## (species id) -> int: how many live on the island right now.
var count_on_island: Callable

var _grid: GridContainer
var _cells: Array[Button] = []
var _pictures: Array[TextureRect] = []
var _rare_marks: Array[Control] = []
var _found_label: Label
var _name: Label
var _rare: Label
var _text: Label
var _recipe: Label
var _stats: Label
var _bulb: Button
var _buy: Button
var _status: Label
var _selected := 0
var _tab := 0                       # 0 = animals, 1 = fish
var _tab_buttons: Array[Button] = []
var _creature_body: HBoxContainer
var _fish_body: HBoxContainer
var _combo_body: VBoxContainer
var _combo_rows: Array[Label] = []
var _letter_body: ScrollContainer
var _letter_text: Label
var _fish_cells: Array[Button] = []
var _fish_pictures: Array[TextureRect] = []
var _fish_name: Label
var _fish_text: Label
var _fish_count: Label
var _fish_selected := 0


func _ready() -> void:
	add_to_group(&"ui_window")
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	GameSession.collection_changed.connect(_refresh)
	GameSession.inventory_changed.connect(_refresh)
	GameSession.wallet_changed.connect(func(_c: StringName, _a: int, _d: int) -> void: _refresh())
	Events.locale_changed.connect(func(_l: String) -> void: _refresh())


func open() -> void:
	Audio.sfx(&"ui_open")
	visible = true
	get_tree().paused = true
	_status.text = ""
	_refresh()


func close() -> void:
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"album"):
		close()
		get_viewport().set_input_as_handled()


func select(index: int) -> void:
	_selected = clampi(index, 0, maxi(0, _cells.size() - 1))
	_status.text = ""
	_refresh()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(SILHOUETTE, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	panel.add_child(rows)

	var header := HBoxContainer.new()
	rows.add_child(header)
	var title := _label(&"ALBUM_TITLE")
	title.theme_type_variation = &"TitleLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	for t in 4:
		var tb := Button.new()
		tb.toggle_mode = true
		tb.focus_mode = Control.FOCUS_NONE
		tb.pressed.connect(_set_tab.bind(t))
		UiSkin.tab(tb, ["paw", "fish", "sparkle", "letter"][t])
		header.add_child(tb)
		_tab_buttons.append(tb)
	_found_label = _label(&"")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_button := Button.new()
	close_button.text = &"BAG_CLOSE"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	rows.add_child(_found_label)     # "found N / M" under the tabs
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 8)
	rows.add_child(body)
	_creature_body = body
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 2)
	_grid.add_theme_constant_override(&"v_separation", 2)
	# 31 species no longer fit on screen: the grid scrolls.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(COLUMNS * (CELL.x + 2) + 8, GRID_HEIGHT)
	scroll.add_child(_grid)
	body.add_child(scroll)
	var species := Database.all_creatures()
	for i in species.size():
		var cell := Button.new()
		cell.theme_type_variation = &"SlotButton"
		cell.custom_minimum_size = CELL
		cell.toggle_mode = true
		cell.focus_mode = Control.FOCUS_NONE
		cell.pressed.connect(select.bind(i))
		# The animal at 2x (pixel art scales by whole numbers only).
		var picture := TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.position = (CELL - Vector2(32, 32)) * 0.5
		picture.size = Vector2(32, 32)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(picture)
		_pictures.append(picture)
		# Rare colouring met: a little gold gem in the corner.
		var mark := ColorRect.new()
		mark.color = SILHOUETTE
		mark.position = Vector2(CELL.x - 9, 3)
		mark.size = Vector2(6, 6)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gem := ColorRect.new()
		gem.color = Palette.GOLD
		gem.position = Vector2(1, 1)
		gem.size = Vector2(4, 4)
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_child(gem)
		cell.add_child(mark)
		if species[i].legendary:
			# Legends get a gold frame, seen or not: the album's final goals.
			var frame := ReferenceRect.new()
			frame.editor_only = false
			frame.border_color = Palette.FLOWER_YELLOW
			frame.border_width = 2.0
			frame.position = Vector2(4, 4)
			frame.size = CELL - Vector2(8, 8)
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(frame)
		_grid.add_child(cell)
		_cells.append(cell)
		_rare_marks.append(mark)

	var card := VBoxContainer.new()
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.add_theme_constant_override(&"separation", 3)
	body.add_child(card)
	_name = _label(&"")
	card.add_child(_name)
	_text = _label(&"")
	card.add_child(_text)
	_recipe = _label(&"")
	card.add_child(_recipe)
	_rare = _label(&"")
	card.add_child(_rare)
	_stats = _label(&"")
	card.add_child(_stats)
	_bulb = _wide_button(_on_bulb)
	card.add_child(_bulb)
	_buy = _wide_button(_on_buy)
	card.add_child(_buy)
	_build_fish_page(rows)
	_build_combo_page(rows)
	_build_letter_page(rows)
	_status = _label(&"")
	rows.add_child(_status)


func _label(key: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.text = key
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD_WIDTH, 0) if key == &"" else Vector2.ZERO
	return l


## Card buttons keep the card's width and wrap long texts.
func _wide_button(on_press: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(on_press)
	return b


func _set_tab(t: int) -> void:
	_tab = t
	_status.text = ""
	_refresh()


func select_fish(index: int) -> void:
	_fish_selected = index
	_refresh()


func _build_fish_page(rows: VBoxContainer) -> void:
	_fish_body = HBoxContainer.new()
	_fish_body.add_theme_constant_override(&"separation", 8)
	rows.add_child(_fish_body)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 2)
	grid.add_theme_constant_override(&"v_separation", 2)
	_fish_body.add_child(grid)
	var all := Database.all_fish().filter(func(f: FishData) -> bool: return not f.junk)
	for i in all.size():
		var cell := Button.new()
		cell.theme_type_variation = &"SlotButton"
		cell.custom_minimum_size = CELL
		cell.toggle_mode = true
		cell.focus_mode = Control.FOCUS_NONE
		cell.pressed.connect(select_fish.bind(i))
		var picture := TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.position = (CELL - Vector2(28, 28)) * 0.5
		picture.size = Vector2(28, 28)       # the 14 px icon at 2x
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(picture)
		grid.add_child(cell)
		_fish_cells.append(cell)
		_fish_pictures.append(picture)
	var card := VBoxContainer.new()
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.add_theme_constant_override(&"separation", 3)
	_fish_body.add_child(card)
	_fish_name = _label(&"")
	card.add_child(_fish_name)
	_fish_text = _label(&"")
	card.add_child(_fish_text)
	_fish_count = _label(&"")
	card.add_child(_fish_count)


func _build_combo_page(rows: VBoxContainer) -> void:
	_combo_body = VBoxContainer.new()
	_combo_body.add_theme_constant_override(&"separation", 3)
	_combo_body.custom_minimum_size = Vector2(440, 0)
	rows.add_child(_combo_body)
	var intro := _label(&"ALBUM_COMBOS_INTRO")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combo_body.add_child(intro)
	for id in Combos.ids():
		var l := Label.new()
		l.theme_type_variation = &"PanelLabel"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(440, 0)
		_combo_body.add_child(l)
		_combo_rows.append(l)


func _build_letter_page(rows: VBoxContainer) -> void:
	_letter_body = ScrollContainer.new()
	_letter_body.custom_minimum_size = Vector2(450, 230)
	_letter_body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_letter_body)
	_letter_text = Label.new()
	_letter_text.theme_type_variation = &"PanelLabel"
	_letter_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_text.custom_minimum_size = Vector2(436, 0)
	_letter_body.add_child(_letter_text)


func _refresh_letters() -> void:
	var parts: PackedStringArray = []
	for i in range(1, GameSession.LETTERS + 1):
		if i <= GameSession.letters:
			parts.append("%s\n%s" % [tr(&"LETTER_%d_TITLE" % i), tr(&"LETTER_%d" % i)])
		else:
			parts.append(tr(&"ALBUM_LETTER_UNKNOWN") % i)
	_letter_text.text = "\n\n".join(parts)
	_found_label.text = tr(&"ALBUM_FOUND") % [GameSession.letters, GameSession.LETTERS]


func _refresh_combos() -> void:
	var ids := Combos.ids()
	var found := 0
	for i in ids.size():
		var key := String(ids[i]).to_upper()
		if GameSession.combos_found.has(ids[i]):
			found += 1
			_combo_rows[i].text = "★ %s — %s" % [tr(&"COMBO_" + key), tr(&"COMBO_" + key + "_DESC")]
			_combo_rows[i].modulate = Color.WHITE
		else:
			_combo_rows[i].text = "? ??? — %s" % tr(&"COMBO_" + key + "_RIDDLE")
			_combo_rows[i].modulate = Color(1, 1, 1, 0.7)
	_found_label.text = tr(&"ALBUM_FOUND") % [found, ids.size()]


func _refresh_fish() -> void:
	var all := Database.all_fish().filter(func(f: FishData) -> bool: return not f.junk)
	var caught := 0
	for i in all.size():
		var f: FishData = all[i]
		var item := Database.item(f.item)
		var n := int(GameSession.fish_caught.get(f.item, 0))
		if n > 0:
			caught += 1
		_fish_pictures[i].texture = item.icon if item else null
		_fish_pictures[i].self_modulate = Color.WHITE if n > 0 else SILHOUETTE
		_fish_cells[i].button_pressed = i == _fish_selected
		_fish_cells[i].tooltip_text = tr(item.name_key) if n > 0 and item else "???"
	_found_label.text = tr(&"ALBUM_FOUND") % [caught, all.size()]
	if all.is_empty():
		return
	var f: FishData = all[clampi(_fish_selected, 0, all.size() - 1)]
	var item := Database.item(f.item)
	var n := int(GameSession.fish_caught.get(f.item, 0))
	_fish_name.text = tr(item.name_key) if n > 0 else tr(&"ALBUM_FISH_UNKNOWN")
	_fish_name.add_theme_color_override(&"font_color", ItemData.rarity_color(item.rarity).darkened(0.2) if n > 0 else Palette.UI_DARK)
	_fish_text.text = (tr(item.desc_key) + "\n") if n > 0 else ""
	_fish_text.text += tr(&"ALBUM_HINT") % tr(f.hint_key)
	_fish_count.text = tr(&"ALBUM_FISH_CAUGHT") % n if n > 0 else ""
	_fish_count.visible = n > 0


func _refresh() -> void:
	if not is_node_ready():
		return
	for t in _tab_buttons.size():
		_tab_buttons[t].text = tr([&"ALBUM_TAB_CREATURES", &"ALBUM_TAB_FISH", &"ALBUM_TAB_COMBOS", &"ALBUM_TAB_LETTERS"][t])
		_tab_buttons[t].button_pressed = t == _tab
	_creature_body.visible = _tab == 0
	_fish_body.visible = _tab == 1
	_combo_body.visible = _tab == 2
	_letter_body.visible = _tab == 3
	if _tab == 3:
		_refresh_letters()
		return
	if _tab == 2:
		_refresh_combos()
		return
	if _tab == 1:
		_refresh_fish()
		return
	var species := Database.all_creatures()
	var found := 0
	for i in species.size():
		var s := species[i]
		var known := GameSession.is_discovered(s.id)
		if known:
			found += 1
		var cell := _cells[i]
		_pictures[i].texture = s.icon()
		_pictures[i].self_modulate = Color.WHITE if known else SILHOUETTE
		cell.button_pressed = i == _selected
		cell.tooltip_text = s.display_name() if known else "???"
		_rare_marks[i].visible = GameSession.rare_found.has(s.id)
	_found_label.text = tr(&"ALBUM_FOUND") % [found, species.size()]
	if species.is_empty():
		return
	_show_card(species[_selected])


func _show_card(s: CreatureData) -> void:
	var known := GameSession.is_discovered(s.id)
	var recipe := GameSession.knows_recipe(s.id)
	_name.text = s.display_name() if known else tr(&"ALBUM_UNKNOWN")
	_text.text = tr(s.desc_key) if known else tr(&"ALBUM_HINT") % tr(s.hint_key)
	_recipe.text = recipe_text(s) if recipe else ""
	if known and s.rare_texture:
		var chance := roundi(s.rare_chance * 100.0)
		var lured := roundi(s.rare_chance * CreatureData.LURE_RARE_MULTIPLIER * 100.0)
		_rare.text = tr(&"ALBUM_RARE_FOUND") % s.display_name(true) if GameSession.rare_found.has(s.id) \
			else tr(&"ALBUM_RARE_UNSEEN") % [chance, lured]
	else:
		_rare.text = ""
	if known:
		var on_island := int(count_on_island.call(s.id)) if count_on_island.is_valid() else 0
		var boxed := GameSession.boxed_count(s.id, false) + GameSession.boxed_count(s.id, true)
		_stats.text = tr(&"ALBUM_STATS") % [on_island, boxed] + "\n" + CreatureCard.friendship_text(s.id)
	else:
		_stats.text = ""
	for l in [_rare, _recipe, _stats]:
		l.visible = l.text != ""
	_bulb.visible = not recipe
	_bulb.text = tr(&"ALBUM_BULB") % int(GameSession.BULB_PRICE[&"diamonds"])
	_bulb.disabled = not GameSession.wallet.can_afford(GameSession.BULB_PRICE)
	var lure := Database.item(s.lure)
	_buy.visible = known and lure != null and lure.buy_price > 0
	if _buy.visible:
		_buy.text = tr(&"ALBUM_BUY_LURE") % [tr(lure.name_key), lure.buy_price, GameSession.inventory.count(lure.id)]
		_buy.disabled = GameSession.wallet.amount(&"leaves") < lure.buy_price


## "Needs nearby: flowers ×2, cover ×1 · Active: by day" for the album.
static func recipe_text(s: CreatureData) -> String:
	var parts: PackedStringArray = []
	for tag: Variant in s.requires:
		parts.append(TranslationServer.translate(tag_key(StringName(tag))) + " ×" + str(int(ceilf(float(s.requires[tag])))))
	var when: StringName = [&"ALBUM_WHEN_DAY", &"ALBUM_WHEN_NIGHT", &"ALBUM_WHEN_ANY"][s.activity]
	var text := TranslationServer.translate(&"ALBUM_RECIPE") % [", ".join(parts), TranslationServer.translate(when)]
	if s.min_level > 1:
		text += TranslationServer.translate(&"ALBUM_MIN_LEVEL") % s.min_level
	return text


static func tag_key(tag: StringName) -> StringName:
	return StringName("TAG_" + String(tag).to_upper())


func _on_bulb() -> void:
	var s := Database.all_creatures()[_selected]
	if GameSession.reveal(s.id):
		_status.text = tr(&"ALBUM_REVEALED")
	else:
		_status.text = tr(&"NOT_ENOUGH") % tr(&"CUR_DIAMONDS")


func _on_buy() -> void:
	var s := Database.all_creatures()[_selected]
	if GameSession.buy(s.lure):
		Audio.sfx(&"coins")
		_status.text = tr(&"ALBUM_BOUGHT") % tr(Database.item(s.lure).name_key)
	elif GameSession.inventory.space_for(s.lure) < 1:
		_status.text = tr(&"BAG_FULL")
	else:
		_status.text = tr(&"NOT_ENOUGH") % tr(&"CUR_LEAVES")
