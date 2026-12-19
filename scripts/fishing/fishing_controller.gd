class_name FishingController
extends Node2D
## Walk-mode fishing. Face the water and press E: the float flies out and
## bobs; after a few seconds a fish bites (the float dips, "!" pops up) and
## E must be pressed quickly. Then a timing bar appears over the player: a
## needle swings, press E while it is in the green zone (the gold middle is
## a perfect catch, one extra fish). Two tries, no penalties ever: a missed
## fish just swims off. What bites depends on the pond (FishPond).

signal prompt_changed(text: String)
## A catch for the toast line: the item and whether it is new to the album.
signal caught(item_id: StringName, first: bool, perfect: bool)
signal message(text: String)

enum State { IDLE, CAST, WAIT, BITE, REEL }

const REACH := 14.0
const CAST_SECONDS := 0.35
const WAIT_MIN := 2.5
const WAIT_MAX := 7.0
const BITE_WINDOW := 0.9
const TRIES := 2
const PERFECT_SHARE := 0.25     # the gold middle, as a share of the zone
const BAR := Vector2(44, 6)

var terrain: TerrainLayer
var eco: EcologyMap
var player: Player
var fish: Array = []
## () -> bool: night now?
var is_night: Callable
## () -> int: island level.
var level: Callable
## () -> bool: another walk action (clearing, gathering...) has the E key.
var blocked: Callable
var active := true: set = set_active
var rng := RandomNumberGenerator.new()

var state := State.IDLE
var _spot := Vector2i.ZERO          # the water tile the float lands on
var _timer := 0.0
var _reel_time := 0.0
var _tries := 0
var _zone := 0.5
var _width := 0.3
var _speed := 1.0
var _fish: FishData
var _prompt := ""
var _time := 0.0
var _ripples: Array[Vector3] = []   # x, y, age


func _ready() -> void:
	z_index = 92
	rng.randomize()


func setup(terrain_layer: TerrainLayer, eco_map: EcologyMap, the_player: Player) -> void:
	terrain = terrain_layer
	eco = eco_map
	player = the_player


func set_active(value: bool) -> void:
	active = value
	if not active:
		cancel()
		_set_prompt("")


## The water tile in front of the player, or (-1, -1).
func water_ahead() -> Vector2i:
	if terrain == null or player == null:
		return Vector2i(-1, -1)
	for d: float in [REACH, REACH * 0.6, REACH * 1.5]:
		var c := _tile_of(player.front_point(d))
		if terrain.is_water(c):
			return c
	return Vector2i(-1, -1)


func _process(delta: float) -> void:
	_time += delta
	_age_ripples(delta)
	if not active or player == null:
		queue_redraw()
		return
	match state:
		State.IDLE:
			var spot := water_ahead()
			var free := spot.x >= 0 and not (blocked.is_valid() and bool(blocked.call()))
			_set_prompt(tr(&"FISH_PROMPT") % _key() if free else "")
		State.CAST:
			_timer -= delta
			if _timer <= 0.0:
				state = State.WAIT
				_timer = rng.randf_range(WAIT_MIN, WAIT_MAX)
				_ripple(_float_pos())
				_set_prompt(tr(&"FISH_WAIT") % _key())
		State.WAIT:
			_timer -= delta
			if _moving():
				cancel()
			elif _timer <= 0.0:
				_bite()
		State.BITE:
			_timer -= delta
			if _timer <= 0.0:
				message.emit(tr(&"FISH_ESCAPED"))
				cancel()
		State.REEL:
			_reel_time += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or player == null or not event.is_action_pressed(&"interact") or event.is_echo():
		return
	match state:
		State.IDLE:
			var spot := water_ahead()
			if spot.x < 0 or (blocked.is_valid() and bool(blocked.call())):
				return
			cast(spot)
		State.WAIT:
			cancel()          # reel in early: nothing lost
		State.BITE:
			_hook()
		State.REEL:
			_strike()
		_:
			return
	get_viewport().set_input_as_handled()


func cast(spot: Vector2i) -> void:
	_spot = spot
	state = State.CAST
	_timer = CAST_SECONDS
	player.working = true
	player.face_toward(_tile_centre(spot))
	Audio.sfx(&"ui_click", 0.7)


func cancel() -> void:
	state = State.IDLE
	_fish = null
	if player:
		player.working = false


## Which fish takes the bait at the current spot (null = none can).
func pick_fish() -> FishData:
	var size := FishPond.pond_size(terrain.is_water, _spot)
	var night := bool(is_night.call()) if is_night.is_valid() else false
	var lvl := int(level.call()) if level.is_valid() else 1
	var near := func(tag: StringName) -> float: return eco.value(tag, _spot) if eco else 0.0
	return FishPond.roll(rng, FishPond.candidates(fish, size, night, near, lvl))


func _bite() -> void:
	_fish = pick_fish()
	if _fish == null:
		cancel()
		return
	state = State.BITE
	_timer = BITE_WINDOW
	_ripple(_float_pos())
	Audio.sfx(&"pet", 1.4)
	_set_prompt(tr(&"FISH_BITE") % _key())


func _hook() -> void:
	state = State.REEL
	_tries = TRIES
	_reel_time = rng.randf_range(0.0, 1.0)     # the needle starts anywhere
	_width = FishPond.zone_width(_fish.difficulty)
	_speed = FishPond.needle_speed(_fish.difficulty)
	_zone = rng.randf_range(_width * 0.5, 1.0 - _width * 0.5)
	_set_prompt(tr(&"FISH_REEL") % _key())


func _strike() -> void:
	var needle := FishPond.needle_at(_reel_time, _speed)
	if FishPond.in_zone(needle, _zone, _width):
		var perfect := FishPond.in_zone(needle, _zone, _width * PERFECT_SHARE)
		_land(perfect)
		return
	_tries -= 1
	Audio.sfx(&"error")
	if _tries <= 0:
		message.emit(tr(&"FISH_ESCAPED"))
		cancel()
	else:
		message.emit(tr(&"FISH_TRIES") % _tries)


func _land(perfect: bool) -> void:
	var f := _fish
	var at := _float_pos()
	cancel()
	var amount := 2 if perfect else 1
	var rewards := [{"reward": f.item, "amount": amount}]
	Events.rewards_dropped.emit(rewards, at)
	DropPopup.spawn(self, rewards, at)
	var first := GameSession.record_catch(f.item)
	if perfect:
		GameSession.count(&"fish_perfect")
	Audio.sfx(&"discover" if first else &"harvest")
	for i in 3:
		_ripple(at + Vector2(rng.randf_range(-3, 3), rng.randf_range(-2, 2)))
	caught.emit(f.item, first, perfect)


func _moving() -> bool:
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") != Vector2.ZERO


func _key() -> String:
	return SettingsWindow.key_name(Settings.key_for(&"interact"))


func _set_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


# --- drawing -------------------------------------------------------------------

func _float_pos() -> Vector2:
	var base := _tile_centre(_spot)
	if state == State.CAST:
		# flying out in a little arc from the hands
		var t := 1.0 - clampf(_timer / CAST_SECONDS, 0.0, 1.0)
		var from := _hand()
		return from.lerp(base, t) + Vector2(0, -sin(t * PI) * 10.0)
	var bob := sin(_time * 3.0) * 0.6
	if state == State.BITE:
		bob = 1.5 + sin(_time * 30.0) * 0.8     # pulled under, twitching
	return base + Vector2(0, bob)


func _hand() -> Vector2:
	return player.position + CharacterVisual.facing_vector(player.facing) * 5.0 + Vector2(0, -12)


func _draw() -> void:
	for r in _ripples:
		var a := 1.0 - r.z / 0.9
		var w := 2.0 + r.z * 8.0
		draw_rect(Rect2(Vector2(r.x - w, r.y), Vector2(w * 2.0, 1)), Color(Palette.LIGHT_WATER, a * 0.8))
	if state == State.IDLE or player == null:
		return
	var tip := _hand()
	var fp := _float_pos().round()
	# rod and line
	var rod_end := tip + CharacterVisual.facing_vector(player.facing) * 6.0 + Vector2(0, -6)
	draw_line(tip, rod_end, Palette.DARK_WOOD, 1.0)
	draw_line(rod_end, fp, Color(Palette.UI_LIGHT_CREAM, 0.8), 1.0)
	# the float: red top, white bottom
	draw_rect(Rect2(fp + Vector2(-1, -2), Vector2(2, 2)), Palette.FLOWER_RED)
	draw_rect(Rect2(fp + Vector2(-1, 0), Vector2(2, 1)), Palette.WHITE)
	if state == State.BITE:
		# a pixel "!" hopping over the float
		var hop := roundf(absf(sin(_time * 12.0)) * 2.0)
		var top := fp + Vector2(-1, -11 - hop)
		draw_rect(Rect2(top + Vector2(-1, -1), Vector2(4, 8)), Palette.UI_DARK)
		draw_rect(Rect2(top, Vector2(2, 4)), Palette.FLOWER_YELLOW)
		draw_rect(Rect2(top + Vector2(0, 5), Vector2(2, 1)), Palette.FLOWER_YELLOW)
	if state == State.REEL:
		_draw_bar()


func _draw_bar() -> void:
	var top := (player.position + Vector2(-BAR.x * 0.5, -40)).round()
	var bar := Rect2(top, BAR)
	draw_rect(bar.grow(1.0), Palette.UI_DARK)
	draw_rect(bar, Palette.UI_SECONDARY)
	var zone := Rect2(top + Vector2(roundf((_zone - _width * 0.5) * BAR.x), 0), Vector2(roundf(_width * BAR.x), BAR.y))
	draw_rect(zone, Palette.LIGHT_GREEN)
	var gold_w := maxf(2.0, roundf(_width * PERFECT_SHARE * BAR.x))
	draw_rect(Rect2(Vector2(roundf(top.x + _zone * BAR.x - gold_w * 0.5), top.y), Vector2(gold_w, BAR.y)), Palette.GOLD)
	var nx := roundf(top.x + FishPond.needle_at(_reel_time, _speed) * (BAR.x - 1))
	draw_rect(Rect2(Vector2(nx, top.y - 2), Vector2(1, BAR.y + 4)), Palette.WHITE)
	# tries left as little dots under the bar
	for i in _tries:
		draw_rect(Rect2(top + Vector2(BAR.x * 0.5 - 3 + i * 4, BAR.y + 2), Vector2(2, 2)), Palette.UI_LIGHT_CREAM)


func _ripple(p: Vector2) -> void:
	_ripples.append(Vector3(p.x, p.y + 1, 0.0))


func _age_ripples(delta: float) -> void:
	for i in range(_ripples.size() - 1, -1, -1):
		var r := _ripples[i]
		r.z += delta
		if r.z >= 0.9:
			_ripples.remove_at(i)
		else:
			_ripples[i] = r
	# a lazy ripple now and then around a float that waits
	if state == State.WAIT and rng.randf() < delta * 0.6:
		_ripple(_float_pos())


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))


static func _tile_centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * IslandRenderer.TILE
