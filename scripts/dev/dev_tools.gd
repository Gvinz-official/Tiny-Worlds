class_name DevTools
extends CanvasLayer
## Developer mode (GDD 2): F12 opens a panel with endless currency, island
## levels, all plots, time control, any animal and any trader. The world only
## creates it when DevMode is on: debug builds, or a release build after the
## secret phrase (see DevMode). Labels are Russian only: it is a tool for the
## author, not part of the game.

const TOGGLE_KEY := KEY_F12

var _season_btn: Button
var world: Node
var _panel: PanelContainer
var _speed: Button
var _species_label: Label
var _species_index := 0


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.position = Vector2(436, 30)    # under the clock, right side
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	_panel.add_child(box)
	var title := Label.new()
	title.theme_type_variation = &"PanelLabel"
	title.text = "Режим разработчика (F12)"
	box.add_child(title)
	_button(box, "+1000 листочков", func() -> void: GameSession.wallet.add(&"leaves", 1000))
	_button(box, "+100 звёздной пыли", func() -> void: GameSession.wallet.add(&"stardust", 100))
	_button(box, "+10 алмазов", func() -> void: GameSession.wallet.add(&"diamonds", 10))
	_button(box, "Уровень острова +1", level_up)
	_button(box, "Открыть все участки", open_all_plots)
	_speed = _button(box, "", cycle_speed)
	_button(box, "День ↔ ночь", toggle_night)
	var row := HBoxContainer.new()
	box.add_child(row)
	_button(row, "<", func() -> void: _pick_species(-1))
	_species_label = Label.new()
	_species_label.theme_type_variation = &"PanelLabel"
	_species_label.custom_minimum_size = Vector2(90, 0)
	_species_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_species_label)
	_button(row, ">", func() -> void: _pick_species(1))
	_button(box, "Призвать существо", summon)
	_button(box, "Позвать торговца", call_trader)
	_button(box, "Следующая погода", next_weather)
	_season_btn = _button(box, "", next_season)
	_button(box, "Небесный сюрприз", func() -> void: world._life.shooting_star() if world._day_night.is_night() else world._life.bird_flock())
	_refresh_season()
	_pick_species(0)
	_refresh_speed()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == TOGGLE_KEY:
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _panel.visible:
		_refresh_speed()        # F3 changes the speed too


func is_open() -> bool:
	return _panel.visible


## Reaches the next island level now (with its rewards and plot token).
func level_up() -> void:
	var next := Database.level(GameSession.island_level + 1)
	if next:
		GameSession.apply_harmony(maxi(GameSession.harmony, next.harmony), GameSession.harmony_parts)


func open_all_plots() -> void:
	var options: Array[Vector2i] = world.state.expandable_plots()
	while not options.is_empty():
		world.open_plot(options[0])
		options = world.state.expandable_plots()


func cycle_speed() -> void:
	var cycle: DayNightCycle = world._day_night
	var speeds := DayNightCycle.DEBUG_SPEEDS
	cycle.time_scale = speeds[(speeds.find(cycle.time_scale) + 1) % speeds.size()]
	_refresh_speed()


## Jumps to the start of the next night, or of the next morning.
func next_weather() -> void:
	var w: Weather = world.weather
	w.set_kind(((int(w.kind) + 1) % 5) as Weather.Kind)


func next_season() -> void:
	Season.forced = (int(Season.current()) + 1) % 4
	SeasonTint.refresh()
	_refresh_season()


func _refresh_season() -> void:
	if _season_btn:
		_season_btn.text = "Сезон: " + tr(Season.NAME_KEYS[Season.current()])


func toggle_night() -> void:
	var cycle: DayNightCycle = world._day_night
	var was_night := cycle.is_night()
	var guard := 0
	while cycle.is_night() == was_night and guard < 200:
		cycle.advance(10.0)
		guard += 1


## The chosen animal, next to the character.
func summon() -> void:
	var s := _species()
	if s:
		var player: Node2D = world._player
		world._director.spawn(s, player.position + Vector2(20, 0))


func call_trader() -> void:
	var all := Database.traders()
	if not all.is_empty():
		world._traders.arrive(all[randi() % all.size()])


func _species() -> CreatureData:
	var all := Database.all_creatures()
	return all[_species_index] if not all.is_empty() else null


func _pick_species(step: int) -> void:
	var all := Database.all_creatures()
	if all.is_empty():
		return
	_species_index = posmod(_species_index + step, all.size())
	_species_label.text = tr(all[_species_index].name_key)


func _refresh_speed() -> void:
	if world:
		_speed.text = "Время: ×%d" % int(world._day_night.time_scale)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b
