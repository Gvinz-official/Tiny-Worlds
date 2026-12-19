class_name GoalsWindow
extends CanvasLayer
## The notice board window (J, or E at the board): tab "Orders" with three
## order cards (hand in / replace / skip, refresh timer) and tab
## "Achievements" (secret ones read "???" until earned). Built in code;
## pauses the island while open.

const CARD := Vector2(172, 196)
const LIST_SIZE := Vector2(536, 214)
const DIM := Color("#283B42")

var _tab_quests: Button
var _tab_ach: Button
var _quests_box: HBoxContainer
var _ach_scroll: ScrollContainer
var _ach_list: VBoxContainer
var _ach_count: Label
var _timer: Label
var _status: Label
var _cards: Array[Dictionary] = []   # per slot: {panel, rare, icon, text, progress, reward, turn_in, replace, skip, empty}
var _showing_quests := true


func _ready() -> void:
	add_to_group(&"ui_window")
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	GameSession.quests.changed.connect(_refresh)
	GameSession.inventory_changed.connect(_refresh)
	GameSession.stats_changed.connect(func(_k: StringName) -> void: _refresh())
	GameSession.wallet_changed.connect(func(_c: StringName, _a: int, _d: int) -> void: _refresh())
	Events.locale_changed.connect(func(_l: String) -> void: _refresh())


func open(quests_tab: bool = true) -> void:
	Audio.sfx(&"ui_open")
	visible = true
	get_tree().paused = true
	_status.text = ""
	show_tab(quests_tab)


func close() -> void:
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return visible


func show_tab(quests_tab: bool) -> void:
	_showing_quests = quests_tab
	_tab_quests.button_pressed = quests_tab
	_tab_ach.button_pressed = not quests_tab
	_quests_box.visible = quests_tab
	_ach_scroll.visible = not quests_tab
	_refresh()


func _process(_delta: float) -> void:
	if visible:
		GameSession.quests.update(GameSession.now())
		_timer.text = tr(&"QUEST_REFRESH_IN") % clock_text(GameSession.quests.seconds_left(GameSession.now()))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"quests"):
		close()
		get_viewport().set_input_as_handled()


## "12:05" for seconds.
static func clock_text(seconds: float) -> String:
	var s := ceili(seconds)
	return "%d:%02d" % [s / 60, s % 60]


## "Leaves +100, Stardust +5" (each part kept on one line).
static func rewards_text(rewards: Array) -> String:
	var parts: PackedStringArray = []
	for r: Dictionary in rewards:
		var id := String(r["reward"])
		var key := StringName("CUR_" + id.to_upper()) if Wallet.is_currency(StringName(id)) else Database.item(StringName(id)).name_key
		parts.append(TranslationServer.translate(key).replace(" ", "\u00a0") + "\u00a0+%d" % int(r["amount"]))
	return ", ".join(parts)


## What order [param s] asks for, in words.
static func quest_text(s: Dictionary) -> String:
	var q := _template(s["id"])
	if q == null:
		return ""
	if s["kind"] == &"deliver":
		var item := Database.item(s["target"])
		return TranslationServer.translate(q.text_key) % [TranslationServer.translate(item.name_key) if item else String(s["target"]), int(s["amount"])]
	return TranslationServer.translate(q.text_key) % int(s["amount"])


static func _template(id: StringName) -> QuestData:
	for q in Database.quests():
		if q.id == id:
			return q
	return null


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(DIM, 0.45)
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
	header.add_theme_constant_override(&"separation", 4)
	rows.add_child(header)
	var title := _label(&"GOALS_TITLE")
	title.theme_type_variation = &"TitleLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(title)
	_tab_quests = _tab(&"GOALS_TAB_QUESTS", true)
	header.add_child(_tab_quests)
	_tab_ach = _tab(&"GOALS_TAB_ACH", false)
	header.add_child(_tab_ach)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_timer = _label(&"")
	header.add_child(_timer)
	_ach_count = _label(&"")
	header.add_child(_ach_count)
	var close_button := Button.new()
	close_button.text = &"BAG_CLOSE"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)

	_quests_box = HBoxContainer.new()
	_quests_box.add_theme_constant_override(&"separation", 6)
	rows.add_child(_quests_box)
	for i in QuestBoard.SLOTS:
		_cards.append(_build_card(i))

	_ach_scroll = ScrollContainer.new()
	_ach_scroll.custom_minimum_size = LIST_SIZE
	_ach_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_ach_scroll)
	_ach_list = VBoxContainer.new()
	_ach_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ach_list.add_theme_constant_override(&"separation", 2)
	_ach_scroll.add_child(_ach_list)

	_status = _label(&"")
	rows.add_child(_status)


func _tab(key: StringName, quests_tab: bool) -> Button:
	var b := Button.new()
	b.text = key
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(show_tab.bind(quests_tab))
	return UiSkin.tab(b, "scroll" if quests_tab else "trophy")


func _build_card(i: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = CARD
	_quests_box.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 3)
	panel.add_child(box)
	var c := {"panel": panel}
	c["rare"] = _label(&"QUEST_RARE")
	c["rare"].add_theme_color_override(&"font_color", ItemData.rarity_color(ItemData.Rarity.LEGENDARY).darkened(0.25))
	box.add_child(c["rare"])
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(icon)
	c["icon"] = icon
	for k: String in ["text", "progress", "reward"]:
		c[k] = _wrapping_label()
		box.add_child(c[k])
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(fill)
	c["fill"] = fill
	c["turn_in"] = _button(_on_turn_in.bind(i), box)
	c["replace"] = _button(_on_replace.bind(i), box)
	c["skip"] = _button(_on_skip.bind(i), box)
	c["skip"].text = &"QUEST_SKIP"
	c["turn_in"].text = &"QUEST_TURN_IN"
	c["empty"] = _wrapping_label()
	c["empty"].text = &"QUEST_EMPTY"
	c["empty"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c["empty"].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c["empty"].size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(c["empty"])
	return c


func _button(on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _label(key: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.text = key
	return l


func _wrapping_label() -> Label:
	var l := _label(&"")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD.x - 12, 0)
	return l


func _refresh() -> void:
	if not visible:
		return
	_timer.visible = _showing_quests
	_ach_count.visible = not _showing_quests
	if _showing_quests:
		_refresh_quests()
	else:
		_refresh_achievements()


func _refresh_quests() -> void:
	var board := GameSession.quests
	for i in _cards.size():
		var c := _cards[i]
		var s: Dictionary = board.slots[i]
		var empty := s.is_empty()
		for k: String in ["rare", "icon", "text", "progress", "reward", "fill", "turn_in", "replace", "skip"]:
			(c[k] as Control).visible = not empty
		(c["empty"] as Control).visible = empty
		if empty:
			continue
		(c["rare"] as Control).visible = s["rare"]
		var item := Database.item(s["target"]) if s["kind"] == &"deliver" else null
		(c["icon"] as TextureRect).texture = item.icon if item else null
		(c["icon"] as Control).visible = item != null
		(c["text"] as Label).text = quest_text(s)
		(c["progress"] as Label).text = tr(&"QUEST_PROGRESS") % [board.progress(i), int(s["amount"])]
		(c["reward"] as Label).text = tr(&"QUEST_REWARD") % rewards_text(QuestBoard.rewards_of(s))
		(c["turn_in"] as Button).disabled = not board.is_ready(i)
		var price := board.replace_price()
		(c["replace"] as Button).text = tr(&"QUEST_REPLACE_FREE") if price == 0 else tr(&"QUEST_REPLACE_PAID") % price


func _refresh_achievements() -> void:
	for child in _ach_list.get_children():
		child.queue_free()
	var list := Database.achievements()
	# Earned first, then the rest in their order.
	var earned: Array[AchievementData] = []
	var open_ones: Array[AchievementData] = []
	for a in list:
		(earned if GameSession.achievements.is_earned(a.id) else open_ones).append(a)
	for a in earned + open_ones:
		_ach_list.add_child(_ach_row(a))
	_ach_count.text = tr(&"ACH_COUNT") % [GameSession.achievements.earned_count(), list.size()]


func _ach_row(a: AchievementData) -> Control:
	var done := GameSession.achievements.is_earned(a.id)
	var hidden := a.secret and not done
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var mark := ColorRect.new()
	mark.custom_minimum_size = Vector2(6, 6)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.color = Palette.GOLD if done else Color(DIM, 0.35)
	row.add_child(mark)
	var name_label := _label(&"")
	name_label.custom_minimum_size = Vector2(150, 0)
	name_label.text = tr(&"ACH_SECRET") if hidden else tr(a.name_key)
	if done:
		name_label.add_theme_color_override(&"font_color", Palette.GOLD.darkened(0.35))
	row.add_child(name_label)
	var desc := _label(&"")
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var text := tr(&"ACH_SECRET_DESC") if hidden else tr(a.desc_key)
	desc.text = text % a.goal if text.contains("%d") else text
	row.add_child(desc)
	var progress := _label(&"")
	progress.text = "" if hidden or done else "%d/%d" % [mini(GameSession.stat(a.stat), a.goal), a.goal]
	row.add_child(progress)
	var reward := _label(&"")
	reward.custom_minimum_size = Vector2(120, 0)
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	reward.text = rewards_text(a.rewards())
	row.add_child(reward)
	return row


func _on_turn_in(i: int) -> void:
	var rewards := GameSession.complete_quest(i)
	Audio.sfx(&"quest" if not rewards.is_empty() else &"error")
	_status.text = tr(&"QUEST_DONE") % rewards_text(rewards) if not rewards.is_empty() else tr(&"QUEST_NOT_ENOUGH")


func _on_replace(i: int) -> void:
	_status.text = "" if GameSession.replace_quest(i) else tr(&"QUEST_CANT_PAY")


func _on_skip(i: int) -> void:
	GameSession.quests.skip(i)
	_status.text = ""
