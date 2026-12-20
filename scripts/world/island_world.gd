class_name IslandWorld
extends Node2D
## Root of the playable island scene. Owns the IslandState and keeps the
## visual representation (rendered island, floating rocks, camera bounds)
## in sync with it. Also owns the play mode: walking (camera follows the
## player) or building (free camera, player stands still).

enum Mode { WALK, BUILD }

const BOOT_SCENE := "res://scenes/main/boot.tscn"
## Room around the island for the camera: one plot, so the plots that can be
## opened next are in view in build mode.
const CAMERA_MARGIN := float(IslandState.PLOT_SIZE * IslandRenderer.TILE + 16)
const FLOAT_ROCK_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/world/float_rock_0.png"),
	preload("res://assets/sprites/world/float_rock_1.png"),
]
const FLOAT_ROCK_COUNT := 5
## Points around the feet that must all be on land for a step to be allowed.
const FOOT_PROBES: Array[Vector2] = [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -2), Vector2(0, 2)]

@onready var _island_sprite: Sprite2D = %IslandSprite
@onready var _float_rocks: Node2D = %FloatRocks
@onready var _camera: CameraRig = %Camera
@onready var _clock: HudClock = %HudClock
@onready var _day_night: DayNightCycle = %DayNightCycle
@onready var _player: Player = %Player
@onready var _mode_label: Label = %ModeLabel
@onready var _entities: Node2D = %Entities
@onready var _placement: PlacementController = %Placement
@onready var _catalog: BuildCatalog = %Catalog
@onready var _hint: Label = %Hint
@onready var _toast: HudToast = %Toast
@onready var _terrain_view: TerrainView = %Terrain
@onready var _clearer: ObstacleClearer = %Clearer
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _harvest: HarvestController = %Harvest
@onready var _bag: InventoryWindow = %InventoryWindow
@onready var _confirm: ConfirmBox = %ConfirmBox
@onready var _director: CreatureDirector = %Creatures
@onready var _card: CreatureCard = %CreatureCard

var state: IslandState
var mode: Mode = Mode.WALK
var objects: ObjectLayer
var terrain: TerrainLayer
var eco: EcologyMap
var _objects_view: ObjectsView
var _renderer := IslandRenderer.new()
var _rock_phases: PackedFloat32Array = []
var _rock_base: PackedVector2Array = []
var _time := 0.0
var _prompt := ""
var _prompts := {&"clear": "", &"harvest": "", &"trader": "", &"board": "", &"treasure": "", &"gift": "", &"fish": ""}
var _treasure := TreasureHunt.new()
var _gifts := HomeGifts.new()
var _fx := WorldFx.new()
var _life := IslandLife.new()
var weather := Weather.new()
var _weather_view := WeatherView.new()
## Crops grow on this clock: it runs faster in rain.
var _grow_time := 0.0
## The sky region the island floats in (SkyRegions id).
var region: StringName = SkyRegions.HOME
var _sky_map := SkyMapWindow.new()
var _archipelago: Dictionary = {}
var _sea := ArchipelagoWindow.new()
var _fishing := FishingController.new()
var _playtime := 0.0
var _lures := LureKeeper.new()
var _album := AlbumWindow.new()
var _progress := ProgressionDirector.new()
var _level_up := LevelUpWindow.new()
var _harmony_hud := HarmonyHud.new()
var _expander := PlotExpander.new()
var _goals := GoalsDirector.new()
var _traders := TraderDirector.new()
var _tutorial := TutorialDirector.new()
var _wardrobe := CharacterEditor.new()


func _ready() -> void:
	_fade_in()
	var data := SaveManager.take_pending()
	state = IslandSave.island_from(data)
	var is_new := state == null
	# A save with a session but no island: a new island of the archipelago.
	var founding := is_new and data.has("session")
	if is_new and not founding:
		data = {}
	if is_new:
		state = IslandState.create_new(randi())
	_archipelago = Archipelago.of(data)
	_clock.cycle = _day_night
	rebuild()
	_setup_building()
	_player.walkable = is_walkable
	if founding:
		_found_island(data)
	elif is_new:
		_start_new_game()
	else:
		_load_game(data)
	_update_stars()
	_harvest.track_untracked()
	_setup_ecology(IslandSave.array_of(data, "creatures"), IslandSave.array_of(data, "lures"), is_new,
		IslandSave.dict_of(data, "traders"))
	_treasure.load_dict(IslandSave.dict_of(data, "treasure"))
	weather.load_dict(IslandSave.dict_of(data, "weather"))
	var saved_region := StringName(str(data.get("region", "")))
	region = saved_region if SkyRegions.is_valid(saved_region) else SkyRegions.HOME
	apply_region()
	_weather_view._reset_drops()
	_gifts.load_array(IslandSave.array_of(data, "home_gifts"))
	Events.rewards_dropped.connect(_on_rewards_dropped)
	GameSession.rewards_granted.connect(_on_rewards_granted)
	_camera.center_on(_player.position)
	_camera.set_zoom_level(1.5)
	Events.locale_changed.connect(_on_locale_changed)
	SaveManager.provider = collect_save_data
	SaveManager.saved.connect(_on_saved)
	SaveManager.save_failed.connect(_on_save_failed)
	set_mode(Mode.WALK)
	if is_new and SaveManager.current_slot != 0:
		SaveManager.save_now()
	_check_holiday()
	if SaveManager.restored_backup:
		SaveManager.restored_backup = false
		_toast.show_message(tr(&"SAVE_RESTORED"))


func _exit_tree() -> void:
	if SaveManager.provider == Callable(self, &"collect_save_data"):
		SaveManager.provider = Callable()


func _start_new_game() -> void:
	# The look and name come from the character editor (random if skipped).
	var setup := SaveManager.new_island
	SaveManager.new_island = {}
	var look: Variant = setup.get("appearance")
	if not look is CharacterAppearance:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		look = CharacterAppearance.random(rng)
	(look as CharacterAppearance).hat = ""
	_player.set_appearance(look)
	_player.place_at(_land_center())
	_populate_obstacles(state.unlocked_plots())
	GameSession.new_game()
	GameSession.island_name = str(setup.get("name", ""))


func _load_game(data: Dictionary) -> void:
	# Terrain before objects: lilies need their water.
	var skipped := terrain.load_array(IslandSave.array_of(data, "terrain"))
	skipped += objects.load_array(IslandSave.array_of(data, "objects"))
	if skipped > 0:
		push_warning("IslandWorld: %d saved entries could not be restored" % skipped)
	var p := IslandSave.dict_of(data, "player")
	_player.set_appearance(CharacterAppearance.from_dict(IslandSave.dict_of(p, "appearance")))
	var saved_pos := Vector2(IslandSave.number_of(p, "x", NAN), IslandSave.number_of(p, "y", NAN))
	_player.place_at(_safe_spawn(saved_pos))
	_player.facing = clampi(int(IslandSave.number_of(p, "facing", 0)), 0, 3) as CharacterVisual.Facing
	var t := IslandSave.dict_of(data, "time")
	_day_night.set_time(int(IslandSave.number_of(t, "day", 1)), IslandSave.number_of(t, "seconds", 90.0))
	_playtime = maxf(0.0, IslandSave.number_of(data, "playtime", 0.0))
	GameSession.load_dict(IslandSave.dict_of(data, "session"))
	if data.has("island_meta"):
		GameSession.apply_island_meta(IslandSave.dict_of(data, "island_meta"))
	_grow_time = _playtime
	_harvest.tracker.load_dict(IslandSave.dict_of(data, "harvest"), _grow_time)


## A brand-new island of the archipelago: fresh land, the shared session.
func _found_island(data: Dictionary) -> void:
	var p := IslandSave.dict_of(data, "player")
	_player.set_appearance(CharacterAppearance.from_dict(IslandSave.dict_of(p, "appearance")))
	_player.place_at(_land_center())
	_populate_obstacles(state.unlocked_plots())
	GameSession.load_dict(IslandSave.dict_of(data, "session"))
	GameSession.apply_island_meta(IslandSave.dict_of(data, "island_meta"))
	GameSession.count(&"islands_founded")


func _update_stars() -> void:
	GameSession.archipelago_stars = Archipelago.stars(_archipelago, GameSession.island_level, Database.max_level())
	GameSession.check_achievements()


## Sails to island [param index] of the archipelago (saves, then reloads).
func travel_to(index: int) -> void:
	var next := Archipelago.travel(collect_save_data(), index, GameSession.island_meta())
	SaveManager.save_and_reload(next, scene_file_path)


## Founds a new island for its price in leaves. False if not allowed.
func found_island(island_name: String) -> bool:
	var price := Archipelago.found_price(_archipelago)
	if price < 0 or GameSession.best_level < Archipelago.FOUND_LEVEL:
		return false
	if not GameSession.wallet.spend({&"leaves": price}):
		return false
	var next := Archipelago.found(collect_save_data(), island_name, GameSession.island_meta())
	SaveManager.save_and_reload(next, scene_file_path)
	return true


func archipelago() -> Dictionary:
	return _archipelago


## Everything needed to restore this island (SaveManager.provider).
func collect_save_data() -> Dictionary:
	return IslandSave.collect(state, terrain, objects, _player, _day_night, _playtime, {
		"session": GameSession.to_dict(),
		"harvest": _harvest.tracker.to_dict(_grow_time),
		"weather": weather.to_dict(),
		"region": String(region),
		"creatures": _director.to_array(),
		"lures": _lures.to_array(),
		"traders": _traders.to_dict(),
		"treasure": _treasure.to_dict(),
		"home_gifts": _gifts.to_array(),
		"archipelago": _archipelago,
	})


## Influence map and animals. Runs after the island's objects are in place.
func _setup_ecology(saved_creatures: Array, saved_lures: Array, is_new: bool, saved_traders: Dictionary) -> void:
	eco = EcologyMap.new(Database.placeable)
	eco.attach(objects, terrain)
	_setup_fishing()
	_setup_treasure()
	_setup_life()
	_director.walkable = is_walkable
	_director.tile_free = func(cell: Vector2i) -> bool:
		return is_walkable(Vector2(cell * IslandRenderer.TILE) + Vector2(8, 10))
	_director.tile_water = terrain.is_water
	_director.swimmable = func(p: Vector2) -> bool:
		return terrain.is_water(Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE)))
	_director.player = _player
	_director.objects = objects
	_director.def_lookup = Database.placeable
	_director.setup(eco, state, Database.all_creatures(), _entities)
	_director.night = _day_night.is_night()
	_director.load_array(saved_creatures)
	_setup_gifts()
	_director.discovered.connect(func(s: CreatureData) -> void:
		_toast.show_message(tr(&"DISCOVERY") % [tr(s.name_key), s.discover_reward]))
	_director.creature_boxed.connect(func(s: CreatureData, rare: bool) -> void:
		_toast.show_message(tr(&"CREATURE_BOXED") % s.display_name(rare)))
	GameSession.friend_level_up.connect(_on_friend_level_up)
	_director.rare_discovered.connect(func(s: CreatureData) -> void:
		_toast.show_message(tr(&"RARE_DISCOVERY") % [s.display_name(true), s.rare_reward]))
	_setup_collection(saved_lures)
	_setup_progression()
	_setup_goals(is_new)
	_setup_traders(saved_traders)
	_setup_tutorial()
	_setup_wardrobe()
	_setup_archipelago()
	_objects_view.set_night(_day_night.is_night())
	_update_soundtrack()
	Events.time_phase_changed.connect(func(_p: int) -> void:
		_director.night = _day_night.is_night()
		_objects_view.set_night(_day_night.is_night())
		_update_soundtrack())
	_card.clock = play_clock
	_card.message.connect(_toast.show_message)


## Lures, the album and the bag's "use here" / "let out here" buttons.
func _setup_collection(saved_lures: Array) -> void:
	_lures.name = &"Lures"
	_lures.director = _director
	_lures.parent = _entities
	add_child(_lures)
	_lures.load_array(saved_lures)
	_lures.lure_placed.connect(func(_s: CreatureData) -> void:
		_toast.show_message(tr(&"LURE_PLACED")))
	_lures.lure_arrived.connect(func(c: Creature) -> void:
		_toast.show_message(tr(&"LURE_ARRIVED") % c.display_name()))
	_lures.lure_returned.connect(func(item: StringName) -> void:
		_toast.show_message(tr(&"LURE_RETURNED") % tr(Database.item(item).name_key)))
	_lures.released.connect(func(c: Creature) -> void:
		_toast.show_message(tr(&"RELEASED") % c.display_name()))
	_album.name = &"Album"
	_album.count_on_island = _director.count_of
	add_child(_album)
	_bag.use_requested.connect(_on_use_lure)
	_bag.release_requested.connect(_on_release)


## Harmony, levels, the level-up window and opening new plots.
func _setup_progression() -> void:
	_harmony_hud.name = &"HarmonyHud"
	_harmony_hud.position = Vector2(4, 24)
	$HUD.add_child(_harmony_hud)
	_level_up.name = &"LevelUp"
	add_child(_level_up)
	if DevMode.enabled():
		# Developer mode (F12): debug builds, or unlocked with the secret phrase.
		var dev := DevTools.new()
		dev.name = &"DevTools"
		dev.world = self
		add_child(dev)
	GameSession.level_reached.connect(_on_level_reached)
	_progress.name = &"Progression"
	add_child(_progress)
	_progress.setup(objects, terrain, eco, _director)
	_progress.combo_found.connect(_on_combo_found)
	_life.progress = _progress
	_expander.name = &"PlotExpander"
	_expander.state = state
	_expander.can_act = func() -> bool: return mode == Mode.BUILD and _placement.is_idle()
	_expander.unlock_requested.connect(_on_plot_requested)
	add_child(_expander)
	_expander.active = mode == Mode.BUILD


## Notice board, orders, achievements, passive and offline income.
func _setup_goals(is_new: bool) -> void:
	_goals.name = &"Goals"
	add_child(_goals)
	_goals.setup(objects, _player)
	_goals.ensure_board(_tile_of(_player.position) + Vector2i(0, -3))
	_goals.prompt_changed.connect(_on_prompt_changed.bind(&"board"))
	_goals.message.connect(_toast.show_message)
	_progress.refresh()
	if not is_new:
		_goals.hand_out_offline()


## Day or night music and ambience (cross-faded by Audio).
func _update_soundtrack() -> void:
	var id: StringName = &"night" if _day_night.is_night() else &"day"
	Audio.play_music(id)
	Audio.play_ambience(id)


## The island spirit: first lessons, then creature hints.
func _setup_tutorial() -> void:
	_tutorial.name = &"Tutorial"
	add_child(_tutorial)
	_tutorial.creatures = _director.creatures
	_tutorial.setup(objects, _player, $HUD, self)
	_tutorial.spirit.set_phase(_day_night.phase())
	_tutorial.message.connect(_toast.show_message)
	_goals.opened.connect(_tutorial.board_opened)


## Esc -> Wardrobe: change the look; hats from the bag.
func _setup_archipelago() -> void:
	_sea.name = &"Archipelago"
	_sea.source = archipelago
	add_child(_sea)
	_sea.travel_requested.connect(travel_to)
	_sea.found_requested.connect(func(n: String) -> void:
		if not found_island(n):
			_toast.show_message(tr(&"ARCH_CANT_FOUND")))
	_pause_menu.archipelago_requested.connect(_sea.open)
	_sky_map.name = &"SkyMap"
	_sky_map.current = func() -> StringName: return region
	add_child(_sky_map)
	_sky_map.fly_requested.connect(fly_to)
	_pause_menu.sky_map_requested.connect(_sky_map.open)


func _setup_wardrobe() -> void:
	_wardrobe.name = &"Wardrobe"
	_wardrobe.hat_allowed = GameSession.owns_hat
	add_child(_wardrobe)
	_pause_menu.wardrobe_requested.connect(func() -> void:
		_wardrobe.open(CharacterEditor.Mode.WARDROBE, _player.appearance))
	_wardrobe.finished.connect(func(look: CharacterAppearance, _n: String) -> void:
		_player.set_appearance(look))


## Visiting traders: arrive on new days, stand by the notice board.
func _setup_traders(saved: Dictionary) -> void:
	_traders.name = &"Traders"
	_traders.objects = objects
	_traders.terrain = terrain
	_traders.player = _player
	_traders.parent = _entities
	_traders.walkable = is_walkable
	add_child(_traders)
	_traders.load_dict(saved)
	_traders.prompt_changed.connect(_on_prompt_changed.bind(&"trader"))
	_traders.arrived.connect(func(t: TraderData) -> void:
		_toast.show_message(tr(&"TRADER_ARRIVED") % tr(t.name_key)))
	_traders.left.connect(func(t: TraderData) -> void:
		_toast.show_message(tr(&"TRADER_LEFT") % tr(t.name_key)))


func _on_level_reached(l: LevelData) -> void:
	_update_stars()
	_spirit_memory(l.level)
	_toast.show_message(tr(&"LEVEL_UP_TOAST") % l.level)
	_level_up.show_level(l)
	_clearer.refresh_prompt()


func _on_plot_requested(plot: Vector2i) -> void:
	if GameSession.plot_tokens > 0:
		_confirm.ask(tr(&"PLOT_ASK_TOKEN") % GameSession.plot_tokens, _buy_plot.bind(plot), &"PLOT_OPEN", &"PLOT_CANCEL")
	elif GameSession.wallet.amount(&"leaves") >= GameSession.plot_price():
		_confirm.ask(tr(&"PLOT_ASK_LEAVES") % GameSession.plot_price(), _buy_plot.bind(plot), &"PLOT_OPEN", &"PLOT_CANCEL")
	else:
		_toast.show_message(tr(&"PLOT_TOO_EXPENSIVE") % GameSession.plot_price())


func _buy_plot(plot: Vector2i) -> void:
	if not plot in state.expandable_plots() or GameSession.pay_for_plot() == &"":
		return
	open_plot(plot)
	GameSession.count(&"plots_opened")
	_toast.show_message(tr(&"PLOT_OPENED"))


## Adds a plot to the island: land, obstacles on it, new space for animals.
func open_plot(plot: Vector2i) -> void:
	if not state.unlock_plot(plot):
		return
	rebuild()
	_director.refresh_land()
	_populate_obstacles([plot])
	_progress.refresh()


## The tile the player faces: lures go there, animals come out there.
func _action_tile() -> Vector2i:
	return _tile_of(_player.front_point(10.0))


func _on_use_lure(item_id: StringName) -> void:
	var r := _lures.use_lure(item_id, _action_tile())
	if r["place"] == CreatureDirector.Place.OK:
		GameSession.count(&"lures_used")
	_after_place(r)


func _on_release(species_id: StringName, rare: bool) -> void:
	_after_place(_lures.release(species_id, rare, _action_tile()))


## OK: close the bag so the player sees it happen; else explain in the bag.
func _after_place(r: Dictionary) -> void:
	if r["place"] == CreatureDirector.Place.OK:
		_bag.close()
		return
	_bag.show_status(place_text(r))


## Why a lure / animal can't go here, in words.
static func place_text(r: Dictionary) -> String:
	var s: CreatureData = r.get("species")
	match r["place"]:
		LureKeeper.NOTHING:
			return TranslationServer.translate(&"PLACE_NOTHING")
		CreatureDirector.Place.FULL:
			return TranslationServer.translate(&"PLACE_FULL") % _name_or_someone(s)
		CreatureDirector.Place.NO_HOME:
			var parts: PackedStringArray = []
			for m: Dictionary in r["missing"]:
				parts.append("%s %d/%d" % [TranslationServer.translate(AlbumWindow.tag_key(m["tag"])),
					floori(float(m["have"])), ceili(float(m["need"]))])
			return TranslationServer.translate(&"PLACE_MISSING") % ", ".join(parts)
	return ""


static func _name_or_someone(s: CreatureData) -> String:
	if s and GameSession.is_discovered(s.id):
		return s.display_name()
	return TranslationServer.translate(&"SOMEONE")


func play_clock() -> float:
	return _playtime


func grow_clock() -> float:
	return _grow_time


## [param wanted] if the player may stand there, else the nearest walkable
## tile centre (spiral search), else the island centre.
func _safe_spawn(wanted: Vector2) -> Vector2:
	if not is_nan(wanted.x) and not is_nan(wanted.y) and is_walkable(wanted):
		return wanted
	var origin := _land_center() if is_nan(wanted.x) or is_nan(wanted.y) else wanted
	var start := _tile_of(origin)
	for r in range(0, 40):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var p := Vector2((start + Vector2i(dx, dy)) * IslandRenderer.TILE) + Vector2(8, 8)
				if is_walkable(p):
					return p
	return _land_center()


func _process(delta: float) -> void:
	_time += delta
	_playtime += delta
	_grow_time += delta * (Weather.RAIN_GROWTH if weather.is_wet() else 1.0)
	weather.step(delta, not _day_night.is_night())
	for i in _float_rocks.get_child_count():
		var rock := _float_rocks.get_child(i) as Sprite2D
		rock.position = _rock_base[i] + Vector2(0, roundf(sin(_time * 0.9 + _rock_phases[i]) * 2.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_build_mode"):
		set_mode(Mode.BUILD if mode == Mode.WALK else Mode.WALK)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		_pause_menu.open()
		get_viewport().set_input_as_handled()
	elif mode == Mode.WALK and event.is_action_pressed(&"build_primary"):
		var c := _director.pick(get_global_mouse_position())
		if c:
			_card.show_for(c)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"inventory"):
		_bag.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"album"):
		_album.open()
		get_viewport().set_input_as_handled()
	elif DevMode.enabled() and event.is_action_pressed(&"debug_trader"):
		var all := Database.traders()
		_traders.arrive(all[randi() % all.size()])
		get_viewport().set_input_as_handled()
	elif DevMode.enabled() and event.is_action_pressed(&"debug_unlock_plot"):
		_debug_unlock_random_plot()
		get_viewport().set_input_as_handled()


func _setup_building() -> void:
	objects = ObjectLayer.new(state, Database.placeable)
	objects.blocked_cells = player_cells
	terrain = TerrainLayer.new(state)
	terrain.objects = objects
	terrain.player_cells = player_cells
	objects.terrain = terrain
	_terrain_view.setup(terrain, _is_island_top)
	_clearer.setup(objects, _player)
	_clearer.prompt_changed.connect(_on_prompt_changed.bind(&"clear"))
	_objects_view = ObjectsView.new(objects, _entities, Database.placeable)
	_placement.setup(objects, _objects_view)
	var wallet := func() -> Wallet: return GameSession.wallet
	_placement.wallet = wallet
	_placement.history.wallet = wallet
	_placement.history.bag = func() -> Inventory: return GameSession.inventory
	_placement.confirm_requested.connect(_on_confirm_requested)
	_harvest.setup(objects, _objects_view, _player, grow_clock)
	_harvest.prompt_changed.connect(_on_prompt_changed.bind(&"harvest"))
	_placement.message.connect(_toast.show_message)
	_placement.hint_changed.connect(_on_hint_changed)
	if Touch.enabled:
		var touch := TouchControls.new()
		touch.name = &"TouchControls"
		touch.world = self
		touch.camera = _camera
		touch.placement = _placement
		add_child(touch)
	_placement.selection_changed.connect(_catalog.set_selected)
	_catalog.item_chosen.connect(_placement.select)
	_catalog.layer = objects


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	var building := mode == Mode.BUILD
	_player.controls_enabled = not building
	_camera.follow_target = null if building else _player
	_placement.active = building
	_clearer.active = not building
	_harvest.active = not building
	_fishing.active = not building
	_treasure.active = not building
	_life.active = not building
	_gifts.active = not building
	_goals.walking = not building
	_traders.walking = not building
	_catalog.visible = building
	_expander.active = building
	_hint.text = _placement.current_hint() if building else _prompt
	_hint.visible = (building and _hints_on()) or (not building and not _prompt.is_empty())
	_update_mode_label()
	Events.play_mode_changed.emit(mode)


## True if the player's feet may stand at [param feet] (world pixels):
## on land, not in water and not inside a movement-blocking object.
func is_walkable(feet: Vector2) -> bool:
	for probe in FOOT_PROBES:
		var p := feet + probe
		if _renderer.kind_at(Vector2i(floori(p.x), floori(p.y))) != IslandRenderer.Kind.LAND:
			return false
		var tile := _tile_of(p)
		if objects and objects.is_blocking(tile):
			return false
		if terrain and terrain.is_water(tile):
			return false
	return true


## Tiles the player's feet touch; blocking objects can't be placed there.
func player_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for probe in FOOT_PROBES:
		var c := _tile_of(_player.position + probe)
		if not cells.has(c):
			cells.append(c)
	return cells


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))


## Re-renders the island after its shape changed.
func rebuild() -> void:
	var result := _renderer.render(state)
	_island_sprite.texture = ImageTexture.create_from_image(result.image)
	_island_sprite.scale = ArtScale.SPRITE_SCALE
	_island_sprite.material = SeasonTint.material()
	_island_sprite.position = Vector2(result.origin)
	# Let the camera reach a bit past the coast, and down to the underside.
	var bounds := _land_pixel_rect().grow(CAMERA_MARGIN)
	bounds.end.y = maxf(bounds.end.y, result.origin.y + result.world_size().y * 0.8)
	_camera.set_bounds(bounds)
	_place_float_rocks(Rect2(Vector2(result.origin), result.world_size()))
	if terrain:
		_terrain_view.redraw_all()
	Events.island_shape_changed.emit()


func _land_pixel_rect() -> Rect2:
	var rect := state.land_rect()
	return Rect2(Vector2(rect.position * IslandRenderer.TILE), Vector2(rect.size * IslandRenderer.TILE))


func _land_center() -> Vector2:
	return _land_pixel_rect().get_center()


## Scatters a few tiny islets around (not on) the main island.
func _place_float_rocks(island_px: Rect2) -> void:
	for child in _float_rocks.get_children():
		_float_rocks.remove_child(child)
		child.queue_free()
	_rock_base.clear()
	_rock_phases.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = state.island_seed
	var area := island_px.grow(56.0)
	var placed := 0
	var attempts := 0
	while placed < FLOAT_ROCK_COUNT and attempts < 200:
		attempts += 1
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if island_px.grow(10.0).has_point(p):
			continue
		var rock := Sprite2D.new()
		ArtScale.apply(rock, FLOAT_ROCK_TEXTURES[rng.randi() % FLOAT_ROCK_TEXTURES.size()])
		rock.position = p.round()
		_float_rocks.add_child(rock)
		_rock_base.append(rock.position)
		_rock_phases.append(rng.randf() * TAU)
		placed += 1


func _debug_unlock_random_plot() -> void:
	var options := state.expandable_plots()
	if options.is_empty():
		return
	open_plot(options[randi() % options.size()])


func _on_rewards_dropped(rewards: Array, _at: Vector2) -> void:
	GameSession.grant(rewards)


func _on_rewards_granted(_granted: Array, auto_sold: Array) -> void:
	for s: Dictionary in auto_sold:
		var item := Database.item(s["reward"])
		_toast.show_message(tr(&"BAG_FULL_SOLD") % [tr(item.name_key) if item else "?", int(s["leaves"])])


func _on_confirm_requested(uid: int, object_name: String) -> void:
	_confirm.ask(tr(&"CONFIRM_DELETE") % object_name, _placement.confirm_remove.bind(uid))


func _on_saved(_slot: int) -> void:
	_toast.show_message(tr(&"SAVE_DONE"))


func _on_save_failed(_slot: int, _error: int) -> void:
	_toast.show_message(tr(&"SAVE_FAILED"))


func _on_hint_changed(text: String) -> void:
	if mode == Mode.BUILD:
		_hint.text = text
		_hint.visible = _hints_on()


## Build-mode control hints can be turned off in the settings.
static func _hints_on() -> bool:
	return bool(Settings.get_value(&"show_hints"))


func _on_prompt_changed(text: String, source: StringName) -> void:
	_prompts[source] = Touch.strip_key_tag(text)
	text = ""
	for key: StringName in [&"clear", &"harvest", &"trader", &"board", &"treasure", &"gift", &"fish"]:   # first one wins
		if not String(_prompts[key]).is_empty():
			text = _prompts[key]
			break
	_prompt = text
	if mode == Mode.WALK:
		_hint.text = text
		_hint.visible = not text.is_empty()


## Scatters obstacles on new plots, keeping the area around the start free.
func _populate_obstacles(plots: Array[Vector2i]) -> void:
	var centre := _tile_of(_land_center())
	var keep_clear := Rect2i(centre - Vector2i(3, 3), Vector2i(7, 7))
	var obstacles := Database.obstacles()
	for plot in plots:
		ObstacleSpawner.populate_plot(objects, obstacles, plot, keep_clear)


## Pixel test for terrain drawing: only on the flat top of the island.
func _is_island_top(world_px: Vector2i) -> bool:
	return _renderer.kind_at(world_px) == IslandRenderer.Kind.LAND


func _on_locale_changed(_locale: String) -> void:
	_update_mode_label()


func _update_mode_label() -> void:
	var name_key := &"HUD_MODE_WALK" if mode == Mode.WALK else &"HUD_MODE_BUILD"
	_mode_label.text = tr(name_key) if Touch.enabled else tr(&"HUD_MODE_FORMAT") % tr(name_key)


## Arriving from the menu: lift the dark curtain the menu left down.
## Runs while paused too (the welcome-back window pauses the tree).
func _fade_in() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var curtain := ColorRect.new()
	curtain.color = Palette.UI_DARK
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(curtain)
	add_child(layer)
	var tw := get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(curtain, "color:a", 0.0, 0.6).set_delay(0.1)
	tw.tween_callback(layer.queue_free)


## Fishing at any water: E when facing a pond (see FishingController).
func _setup_fishing() -> void:
	_fishing.name = &"Fishing"
	_clearer.get_parent().add_child(_fishing)
	_fishing.setup(terrain, eco, _player)
	_fishing.fish = Database.all_fish()
	_fishing.is_night = _day_night.is_night
	_fishing.level = func() -> int: return GameSession.island_level
	# Other walk actions near the water keep the E key.
	_fishing.blocked = func() -> bool:
		for key: StringName in [&"clear", &"harvest", &"trader", &"board", &"treasure", &"gift"]:
			if not String(_prompts[key]).is_empty():
				return true
		return false
	_fishing.prompt_changed.connect(_on_prompt_changed.bind(&"fish"))
	_fishing.message.connect(_toast.show_message)
	_fishing.caught.connect(func(id: StringName, first: bool, perfect: bool) -> void:
		var item := Database.item(id)
		var name := tr(item.name_key) if item else String(id)
		var text := tr(&"FISH_NEW") % name if first else tr(&"FISH_CAUGHT") % name
		if perfect:
			text += " " + tr(&"FISH_PERFECT")
		_toast.show_message(text))


## Message bottles and buried chests (see TreasureHunt).
func _setup_life() -> void:
	_fx.name = &"Fx"
	_entities.get_parent().add_child(_fx)
	_life.name = &"Life"
	_life.objects = objects
	_life.view = _placement.view
	_life.director = _director
	_life.player = _player
	_life.day_night = _day_night
	_life.walkable = func(cell: Vector2i) -> bool:
		return is_walkable(Vector2(cell * IslandRenderer.TILE) + Vector2(8, 10))
	_entities.get_parent().add_child(_life)
	_weather_view.name = &"Weather"
	_weather_view.weather = weather
	_weather_view.day_night = _day_night
	_entities.get_parent().add_child(_weather_view)
	_director.weather = weather
	_fishing.weather = weather
	_clock.weather = weather
	weather.changed.connect(_on_weather_changed)
	weather.rainbow_started.connect(_on_rainbow)


func _on_weather_changed(kind: Weather.Kind) -> void:
	_director.mark_dirty()
	_director.refresh_activity()
	var key := [&"", &"WEATHER_TOAST_RAIN", &"WEATHER_TOAST_STORM", &"WEATHER_TOAST_SNOW", &"WEATHER_TOAST_FOG"][kind] as StringName
	if key != &"":
		_toast.show_message(tr(key))
	var stat := [&"", &"rains", &"storms", &"snows", &"fogs"][kind] as StringName
	if stat != &"":
		GameSession.count(stat)


const HOLIDAY_GIFTS := {
	&"new_year": [{"reward": &"leaves", "amount": 150}, {"reward": &"stardust", "amount": 20}],
	&"halloween": [{"reward": &"leaves", "amount": 113}, {"reward": &"stardust", "amount": 13}],
	&"spring_fest": [{"reward": &"leaves", "amount": 100}, {"reward": &"stardust", "amount": 15}],
}


## Once per real day of a holiday the island gives a present.
func _check_holiday() -> void:
	var h := Season.holiday()
	if h == &"" or not HOLIDAY_GIFTS.has(h):
		return
	var today := Time.get_date_string_from_system()
	if GameSession.holiday_gift_day == today:
		return
	GameSession.holiday_gift_day = today
	GameSession.count(&"holiday_gifts")
	var rewards: Array = HOLIDAY_GIFTS[h]
	Events.rewards_dropped.emit(rewards, _player.position)
	_toast.show_message(tr(&"HOLIDAY_GIFT_" + String(h).to_upper()))
	WorldFx.burst(_player.position + Vector2(0, -12), WorldFx.Kind.STAR, 14)


## Sets the sky colour, weather odds and who may come for [member region].
func apply_region() -> void:
	var r := SkyRegions.get_region(region)
	weather.bias = r.bias
	_day_night.sky_tint = r.sky
	_day_night.world_tint = Color(1, 1, 1).lerp(r.sky, 0.55)
	var clouds := get_node_or_null(^"Clouds") as CanvasItem
	if clouds:
		clouds.modulate = r.clouds
	_director.region = region
	_traders.region = region
	_director.mark_dirty()


## Flies the island to another sky region (costs stardust).
func fly_to(id: StringName) -> bool:
	var why := SkyRegions.refusal(id, region)
	if why != &"":
		_toast.show_message(tr(why) % SkyRegions.get_region(id).level if why == &"REGION_LOCKED" else tr(why))
		return false
	GameSession.wallet.spend({&"stardust": SkyRegions.FLY_COST})
	_fly_transition()
	region = id
	GameSession.visit_region(id)
	apply_region()
	weather.set_kind(weather.roll(Season.current()))
	_toast.show_message(tr(&"REGION_ARRIVED") % tr(SkyRegions.name_key(id)))
	Audio.sfx(&"star_fall", 0.7)
	SaveManager.save_now()
	return true


func _fly_transition() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 99
	var curtain := ColorRect.new()
	curtain.color = Color(1, 1, 1, 0.0)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(curtain)
	add_child(layer)
	var tw := get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(curtain, "color:a", 0.9, 0.35)
	tw.tween_property(curtain, "color:a", 0.0, 0.9)
	tw.tween_callback(layer.queue_free)


func _on_letter_found(n: int) -> void:
	_toast.show_message(tr(&"LETTER_FOUND") % n)
	if _tutorial and _tutorial.bubble:
		_tutorial.bubble.say(tr(&"LETTER_%d" % n), tr(&"LETTER_%d_TITLE" % n), "", 14.0)


## The spirit remembers a little more of its past at every island level.
func _spirit_memory(level: int) -> void:
	if level < 2 or level > 10 or _tutorial == null or _tutorial.bubble == null:
		return
	await get_tree().create_timer(3.0).timeout
	_tutorial.bubble.say(tr(&"SPIRIT_MEMORY_%d" % level), "", "", 12.0)


func _on_combo_found(id: StringName, at: Vector2) -> void:
	var key := String(id).to_upper()
	_toast.show_message(tr(&"COMBO_FOUND") % [tr(&"COMBO_" + key), tr(&"COMBO_" + key + "_DESC")])
	Audio.sfx(&"discover", 1.1)
	WorldFx.burst(at, WorldFx.Kind.STAR, 18)
	WorldFx.burst(at, WorldFx.Kind.SPARKLE, 24)


func _on_rainbow() -> void:
	GameSession.count(&"rainbows")
	_toast.show_message(tr(&"WEATHER_TOAST_RAINBOW"))
	Audio.sfx(&"discover", 0.8, -6.0)


func _setup_treasure() -> void:
	_treasure.name = &"Treasure"
	_treasure.state = state
	_treasure.objects = objects
	_treasure.terrain = terrain
	_treasure.player = _player
	_treasure.parent = _entities
	_treasure.walkable = is_walkable
	_treasure.level = func() -> int: return GameSession.island_level
	_treasure.blocked = func() -> bool:
		for key: StringName in [&"clear", &"harvest", &"trader", &"board"]:
			if not String(_prompts[key]).is_empty():
				return true
		return false
	_clearer.get_parent().add_child(_treasure)
	_treasure.prompt_changed.connect(_on_prompt_changed.bind(&"treasure"))
	_treasure.message.connect(_toast.show_message)
	_treasure.letter_found.connect(_on_letter_found)


func _on_friend_level_up(species_id: StringName, level: int, _rewards: Array) -> void:
	var s := Database.creature(species_id)
	var name := tr(s.name_key) if s else String(species_id)
	var text := tr(&"FRIEND_LEVEL_UP") % [name, level]
	if level == GameSession.NAME_LEVEL:
		text += " " + tr(&"FRIEND_CAN_NAME") % name
	_toast.show_message(text)
	Audio.sfx(&"level_up", 1.3, -4.0)


## Morning gifts by creature homes (see HomeGifts).
func _setup_gifts() -> void:
	_gifts.name = &"HomeGifts"
	_gifts.objects = objects
	_gifts.director = _director
	_gifts.player = _player
	_gifts.def_lookup = Database.placeable
	_gifts.blocked = func() -> bool:
		for key: StringName in [&"clear", &"harvest", &"trader", &"board", &"treasure"]:
			if not String(_prompts[key]).is_empty():
				return true
		return false
	_clearer.get_parent().add_child(_gifts)
	_gifts.prompt_changed.connect(_on_prompt_changed.bind(&"gift"))
	_gifts.message.connect(_toast.show_message)
	Events.time_phase_changed.connect(func(p: int) -> void:
		if p == DayNightCycle.Phase.MORNING:
			_gifts.roll_morning())
