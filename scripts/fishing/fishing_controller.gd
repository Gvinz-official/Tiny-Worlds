class_name FishingController
extends Node2D
## Walk-mode fishing. Face the water and press E: the float flies out and
## bobs; after a few seconds a fish bites (the float dips, "!" pops up) and
## E must be pressed quickly. Then the reeling minigame (ReelGame) opens
## over the player: hold E to keep the green zone on the darting fish until
## the catch meter is full. Never losing ground is a perfect catch (one
## extra fish); a sparkling chest sometimes drifts by for a bonus. No
## penalties ever: an escaped fish just swims off. What bites depends on
## the pond (FishPond).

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
const BAR := Vector2(72, 9)

## Fish bite sooner in the rain.
var weather: Weather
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
var reel: ReelGame
var _bonus_paid := false
var _fish: FishData
var _fish_icon: Texture2D
var _fish_known := false
var _prompt := ""
var _time := 0.0
var _ripples: Array[Vector3] = []   # x, y, age


## Rod, line and float. Facing away from the camera the rod is held in
## front of the body, so they are drawn under the character (only the rod
## tip shows above the head); otherwise over it.
var _gear := Node2D.new()


func _ready() -> void:
	z_index = 92
	rng.randomize()
	_gear.z_as_relative = false
	_gear.draw.connect(_draw_gear)
	add_child(_gear)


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
				_timer = rng.randf_range(WAIT_MIN, WAIT_MAX) * (0.6 if weather and weather.is_wet() else 1.0)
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
			_reel_step(delta, Input.is_action_pressed(&"interact"))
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
			pass                 # holding is read every frame in _process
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
	reel = ReelGame.new(_fish.difficulty, rng)
	_bonus_paid = false
	var item := Database.item(_fish.item)
	_fish_icon = item.icon if item else null
	_fish_known = GameSession.fish_caught.has(_fish.item)
	_set_prompt(tr(&"FISH_REEL") % _key())


## One frame of the minigame. Public so tests can drive it.
func _reel_step(delta: float, holding: bool) -> void:
	var result := reel.step(delta, holding)
	if reel.bonus_got and not _bonus_paid:
		_bonus_paid = true
		_pay_bonus()
	if result == ReelGame.Result.CAUGHT:
		_land(reel.perfect)
	elif result == ReelGame.Result.ESCAPED:
		Audio.sfx(&"error")
		message.emit(tr(&"FISH_ESCAPED"))
		cancel()


func _pay_bonus() -> void:
	var rewards: Array[Dictionary] = [{"reward": &"leaves", "amount": rng.randi_range(10, 25)}]
	if rng.randf() < 0.35:
		rewards.append({"reward": &"stardust", "amount": 2})
	if rng.randf() < 0.15:
		rewards.append({"reward": &"old_coin", "amount": 1})
	var at := player.position + Vector2(0, -44)
	Events.rewards_dropped.emit(rewards, at)
	DropPopup.spawn(self, rewards, at)
	Audio.sfx(&"coins", 1.3)
	message.emit(tr(&"FISH_BONUS"))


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
	WorldFx.burst(at, WorldFx.Kind.SPLASH, 16)
	if first or perfect:
		WorldFx.burst(at, WorldFx.Kind.SPARKLE, 12)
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
		# flying out in a little arc from the rod tip
		var t := 1.0 - clampf(_timer / CAST_SECONDS, 0.0, 1.0)
		var from := _rod_tip()
		return from.lerp(base, t) + Vector2(0, -sin(t * PI) * 10.0)
	var bob := sin(_time * 3.0) * 0.6
	if state == State.BITE:
		bob = 1.5 + sin(_time * 30.0) * 0.8     # pulled under, twitching
	if state == State.REEL and reel:
		# the float is dragged around by the fish below
		return base + Vector2((reel.fish - 0.5) * 10.0, 1.0 + sin(_time * 18.0) * 0.5)
	return base + Vector2(0, bob)


## Where the hands hold the rod (world units from the feet; the character
## is about 41 units tall).
func _hand() -> Vector2:
	match player.facing:
		CharacterVisual.Facing.UP:
			return player.position + Vector2(4, -15)
		CharacterVisual.Facing.LEFT:
			return player.position + Vector2(-4, -14)
		CharacterVisual.Facing.RIGHT:
			return player.position + Vector2(4, -14)
	return player.position + Vector2(5, -13)


## The rod's tip: angled out past the body toward the water. Facing up it
## rises beside the head, so the line hangs from above the character.
func _rod_tip() -> Vector2:
	match player.facing:
		CharacterVisual.Facing.UP:
			return player.position + Vector2(13, -48)
		CharacterVisual.Facing.LEFT:
			return player.position + Vector2(-17, -27)
		CharacterVisual.Facing.RIGHT:
			return player.position + Vector2(17, -27)
	return player.position + Vector2(10, -2)


func _draw() -> void:
	for r in _ripples:
		var a := 1.0 - r.z / 0.9
		var w := 2.0 + r.z * 8.0
		draw_rect(Rect2(Vector2(r.x - w, r.y), Vector2(w * 2.0, 1)), Color(Palette.LIGHT_WATER, a * 0.8))
	_gear.z_index = -1 if player and player.facing == CharacterVisual.Facing.UP else 92
	_gear.queue_redraw()
	if state == State.IDLE or player == null:
		return
	var fp := _float_pos().round()
	if state == State.BITE:
		# a pixel "!" hopping over the float
		var hop := roundf(absf(sin(_time * 12.0)) * 2.0)
		var top := fp + Vector2(-1, -11 - hop)
		draw_rect(Rect2(top + Vector2(-1, -1), Vector2(4, 8)), Palette.UI_DARK)
		draw_rect(Rect2(top, Vector2(2, 4)), Palette.FLOWER_YELLOW)
		draw_rect(Rect2(top + Vector2(0, 5), Vector2(2, 1)), Palette.FLOWER_YELLOW)
	if state == State.REEL:
		_draw_bar()


func _draw_gear() -> void:
	if state == State.IDLE or player == null:
		return
	var hand := _hand()
	var tip := _rod_tip()
	var fp := _float_pos().round()
	# rod: dark wood, a lighter top half, a little reel at the grip
	_gear.draw_line(hand, tip, Palette.DARK_WOOD, 1.0)
	_gear.draw_line(hand.lerp(tip, 0.55), tip, Palette.WOOD, 1.0)
	_gear.draw_rect(Rect2(hand.round() + Vector2(-1, -1), Vector2(2, 2)), Palette.UI_DARK)
	# line: sags a little between the tip and the float
	var mid := tip.lerp(fp, 0.5) + Vector2(0, 2)
	var line := Color(Palette.UI_LIGHT_CREAM, 0.85)
	_gear.draw_polyline(PackedVector2Array([tip, mid, fp]), line, 0.5)
	# the float: red top, white bottom
	_gear.draw_rect(Rect2(fp + Vector2(-1, -2), Vector2(2, 2)), Palette.FLOWER_RED)
	_gear.draw_rect(Rect2(fp + Vector2(-1, 0), Vector2(2, 1)), Palette.WHITE)


func _draw_bar() -> void:
	if reel == null:
		return
	var top := (player.position + Vector2(-BAR.x * 0.5, -46)).round()
	var bar := Rect2(top, BAR)
	# frame and water
	draw_rect(bar.grow(2.0), Palette.UI_DARK)
	draw_rect(bar.grow(1.0), Palette.DARK_WOOD)
	draw_rect(bar, Palette.DEEP_WATER)
	draw_rect(Rect2(top, Vector2(BAR.x, 2)), Color(Palette.LIGHT_WATER, 0.35))
	# the catch zone
	var zx := roundf(top.x + (reel.zone - reel.width * 0.5) * BAR.x)
	var zw := roundf(reel.width * BAR.x)
	var zone_color := Palette.LIGHT_GREEN if reel.in_zone(reel.fish) else Palette.GRASS
	draw_rect(Rect2(Vector2(zx, top.y), Vector2(zw, BAR.y)), Color(zone_color, 0.55))
	draw_rect(Rect2(Vector2(zx, top.y), Vector2(zw, BAR.y)), zone_color, false, 1.0)
	# the bonus chest
	if reel.bonus >= 0.0:
		var bx := roundf(top.x + reel.bonus * BAR.x)
		var glint := 1.0 if fmod(_time, 0.5) < 0.25 else 0.7
		draw_rect(Rect2(Vector2(bx - 2, top.y + 3), Vector2(5, 4)), Color(Palette.GOLD, glint))
		draw_rect(Rect2(Vector2(bx - 2, top.y + 3), Vector2(5, 1)), Palette.DARK_WOOD)
		draw_rect(Rect2(Vector2(bx - 2, top.y + BAR.y + 1), Vector2(roundf(5 * reel.bonus_meter), 1)), Palette.FLOWER_YELLOW)
	# the fish: its icon (a dark shape until it is in the album)
	var fx := roundf(top.x + reel.fish * BAR.x)
	var wiggle := roundf(sin(_time * 14.0) * 0.6)
	var icon_rect := Rect2(Vector2(fx - 4, top.y + 0.5 + wiggle), Vector2(8, 8))
	if _fish_icon:
		var tint := Color.WHITE if _fish_known else Color(Palette.UI_DARK, 1.0)
		draw_texture_rect(_fish_icon, icon_rect, false, tint)
	else:
		draw_rect(Rect2(Vector2(fx - 2, top.y + 3), Vector2(4, 3)), Palette.UI_DARK)
	# the catch meter underneath
	var meter := Rect2(top + Vector2(0, BAR.y + 4), Vector2(BAR.x, 2))
	draw_rect(meter.grow(1.0), Palette.UI_DARK)
	draw_rect(meter, Palette.UI_SECONDARY)
	var fill := meter
	fill.size.x = roundf(BAR.x * reel.meter)
	draw_rect(fill, Palette.GOLD if reel.perfect else Palette.LIGHT_GREEN)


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
