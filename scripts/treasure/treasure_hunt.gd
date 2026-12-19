class_name TreasureHunt
extends Node2D
## Message bottles wash up on the island's edge every few minutes of play.
## Open one (E) and its map marks an X somewhere on the island; hold E on
## the X to dig up a chest (TreasureLoot). One bottle or one X at a time,
## so it is a small surprise, never a chore. Saved with the island.

## A letter of the story was in the bottle (its number).
signal letter_found(number: int)
signal prompt_changed(text: String)
signal message(text: String)
signal treasure_found(rewards: Array[Dictionary])

const FIRST_MIN := 150.0
const FIRST_MAX := 300.0
const NEXT_MIN := 360.0
const NEXT_MAX := 600.0
const REACH := 14.0
const DIG_SECONDS := 1.6
const CHEST_SECONDS := 2.5
const NONE := Vector2i(-1, -1)
const BAR_SIZE := Vector2(14, 2)

var state: IslandState
var objects: ObjectLayer
var terrain: TerrainLayer
var player: Player
## Node the sprites go into (y-sorted with the player).
var parent: Node2D
## (feet: Vector2) -> bool
var walkable: Callable
## () -> int
var level: Callable
## () -> bool: another walk action has the E key.
var blocked: Callable
var active := true: set = set_active
var rng := RandomNumberGenerator.new()

var bottle_cell := NONE
var spot_cell := NONE
var timer := 0.0
var _progress := 0.0
var _prompt := ""
var _time := 0.0
var _bottle: Sprite2D
var _spot: Sprite2D
var _chest: Sprite2D
var _chest_time := 0.0
var _specks: Array[Dictionary] = []


func _ready() -> void:
	z_index = 92
	rng.randomize()
	if timer <= 0.0 and bottle_cell == NONE and spot_cell == NONE:
		timer = rng.randf_range(FIRST_MIN, FIRST_MAX)


func set_active(value: bool) -> void:
	active = value
	if not active:
		_progress = 0.0
		_set_prompt("")


func _process(delta: float) -> void:
	_time += delta
	_update_specks(delta)
	_update_chest(delta)
	if _bottle:
		_bottle.frame = 1 if fmod(_time, 2.4) < 0.25 else 0
	if bottle_cell == NONE and spot_cell == NONE:
		timer -= delta
		if timer <= 0.0:
			if not spawn_bottle():
				timer = 60.0
	if not active or player == null:
		queue_redraw()
		return
	var free := not (blocked.is_valid() and bool(blocked.call()))
	if free and _near(bottle_cell):
		_set_prompt(tr(&"TREASURE_BOTTLE_PROMPT") % _key())
	elif free and _near(spot_cell):
		_set_prompt(tr(&"TREASURE_DIG_PROMPT") % _key())
		if Input.is_action_pressed(&"interact"):
			_dig(delta)
		elif _progress > 0.0:
			_progress = 0.0
			player.working = false
	else:
		if _progress > 0.0:
			_progress = 0.0
			player.working = false
		_set_prompt("")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or player == null or not event.is_action_pressed(&"interact") or event.is_echo():
		return
	if _near(bottle_cell) and not (blocked.is_valid() and bool(blocked.call())):
		open_bottle()
		get_viewport().set_input_as_handled()


## Puts a bottle on a free tile at the island's edge. False if none fits.
func spawn_bottle() -> bool:
	var cells := edge_cells()
	if cells.is_empty():
		return false
	set_bottle(cells[rng.randi_range(0, cells.size() - 1)])
	Audio.sfx(&"discover", 1.5, -6.0)
	message.emit(tr(&"TREASURE_BOTTLE_ARRIVED"))
	return true


func open_bottle() -> void:
	var at := _centre(bottle_cell)
	set_bottle(NONE)
	var cells := free_cells()
	if cells.is_empty():
		_reward(at)
		return
	# Somewhere not right next to the player: a little walk is the fun.
	var far := cells.filter(func(c: Vector2i) -> bool: return _centre(c).distance_to(at) > 64.0)
	var pool: Array = far if not far.is_empty() else cells
	set_spot(pool[rng.randi_range(0, pool.size() - 1)])
	Audio.sfx(&"ui_open", 0.9)
	message.emit(tr(&"TREASURE_MAP"))
	var n := GameSession.next_letter()
	if n > 0:
		letter_found.emit(n)


func dig_up() -> void:
	var at := _centre(spot_cell)
	set_spot(NONE)
	_progress = 0.0
	if player:
		player.working = false
	_show_chest(at)
	WorldFx.burst(at, WorldFx.Kind.DUST, 12)
	WorldFx.burst(at, WorldFx.Kind.SPARKLE, 18)
	_reward(at)


func set_bottle(cell: Vector2i) -> void:
	bottle_cell = cell
	_bottle = _sprite_for(_bottle, cell, "treasure_bottle", 2)


func set_spot(cell: Vector2i) -> void:
	spot_cell = cell
	_spot = _sprite_for(_spot, cell, "treasure_spot", 1)


## Free, walkable land tiles that touch the island's edge.
func edge_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in free_cells():
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not state.is_land(c + d * 2):
				out.append(c)
				break
	return out


## Every land tile that is free, dry, walkable and away from the player.
func free_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if state == null:
		return out
	var r := state.land_rect()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			if not state.is_land(c) or (terrain and terrain.is_water(c)):
				continue
			if objects and objects.uid_at(c) != 0:
				continue
			if walkable.is_valid() and not bool(walkable.call(_centre(c) + Vector2(0, 2))):
				continue
			if player and _centre(c).distance_to(player.position) < 24.0:
				continue
			out.append(c)
	return out


func to_dict() -> Dictionary:
	return {
		"bottle": [bottle_cell.x, bottle_cell.y],
		"spot": [spot_cell.x, spot_cell.y],
		"timer": timer,
	}


func load_dict(data: Dictionary) -> void:
	var b := _cell_of(data.get("bottle"))
	var s := _cell_of(data.get("spot"))
	if b != NONE and state and state.is_land(b):
		set_bottle(b)
	if s != NONE and state and state.is_land(s):
		set_spot(s)
	var t: Variant = data.get("timer")
	if t is float or t is int:
		timer = clampf(float(t), 0.0, NEXT_MAX)


func _dig(delta: float) -> void:
	_progress += delta
	player.working = true
	player.face_toward(_centre(spot_cell))
	if rng.randf() < delta * 14.0:
		_speck(_centre(spot_cell))
	if _progress >= DIG_SECONDS:
		dig_up()


func _reward(at: Vector2) -> void:
	var lvl := int(level.call()) if level.is_valid() else 1
	var rewards := TreasureLoot.roll(rng, lvl)
	Events.rewards_dropped.emit(rewards, at)
	if is_inside_tree():
		DropPopup.spawn(self, rewards, at)
	GameSession.count(&"treasures")
	Audio.sfx(&"quest")
	timer = rng.randf_range(NEXT_MIN, NEXT_MAX)
	treasure_found.emit(rewards)
	message.emit(tr(&"TREASURE_FOUND"))


func _show_chest(at: Vector2) -> void:
	if _chest:
		_chest.queue_free()
	_chest = _sprite_for(null, _tile_of(at), "treasure_chest", 1)
	_chest_time = CHEST_SECONDS
	for i in 8:
		_speck(at)


func _update_chest(delta: float) -> void:
	if _chest == null:
		return
	_chest_time -= delta
	_chest.modulate.a = clampf(_chest_time / 0.6, 0.0, 1.0)
	if _chest_time <= 0.0:
		_chest.queue_free()
		_chest = null


func _sprite_for(old: Sprite2D, cell: Vector2i, art: String, frames: int) -> Sprite2D:
	if old:
		old.queue_free()
	if cell == NONE or parent == null:
		return null
	var s := Sprite2D.new()
	var tex := load("res://assets/sprites/objects/%s.png" % art) as Texture2D
	ArtScale.apply(s, tex)
	s.hframes = frames
	s.centered = false
	s.offset = Vector2(-tex.get_width() / float(frames) / 2.0, -tex.get_height() + 4.0)
	s.position = _centre(cell) + Vector2(0, 4)
	if art == "treasure_spot":
		s.z_index = -1           # a mark on the ground, under everyone's feet
	parent.add_child(s)
	return s


func _draw() -> void:
	for sp in _specks:
		draw_rect(Rect2(sp["pos"], Vector2.ONE), sp["color"])
	if _progress > 0.0 and spot_cell != NONE:
		var bar := Rect2((_centre(spot_cell) - Vector2(BAR_SIZE.x * 0.5, 8)).round(), BAR_SIZE)
		draw_rect(bar.grow(1.0), Palette.UI_DARK)
		draw_rect(bar, Palette.UI_SECONDARY)
		var fill := bar
		fill.size.x = roundf(BAR_SIZE.x * clampf(_progress / DIG_SECONDS, 0.0, 1.0))
		draw_rect(fill, Palette.LIGHT_GREEN)


func _speck(at: Vector2) -> void:
	_specks.append({
		"pos": at + Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 1)),
		"vel": Vector2(rng.randf_range(-30, 30), rng.randf_range(-50, -20)),
		"life": rng.randf_range(0.3, 0.5),
		"color": Palette.DARK_WOOD if rng.randf() < 0.5 else Palette.SAND,
	})


func _update_specks(delta: float) -> void:
	for i in range(_specks.size() - 1, -1, -1):
		var sp := _specks[i]
		sp["life"] = float(sp["life"]) - delta
		if float(sp["life"]) <= 0.0:
			_specks.remove_at(i)
			continue
		sp["vel"] = (sp["vel"] as Vector2) + Vector2(0, 160) * delta
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta


func _near(cell: Vector2i) -> bool:
	return cell != NONE and player != null and player.position.distance_to(_centre(cell)) <= REACH


func _set_prompt(text: String) -> void:
	if text == _prompt:
		return
	_prompt = text
	prompt_changed.emit(text)


func _key() -> String:
	return SettingsWindow.key_name(Settings.key_for(&"interact"))


static func _centre(cell: Vector2i) -> Vector2:
	return Vector2(cell * IslandRenderer.TILE) + Vector2(8, 8)


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))


static func _cell_of(v: Variant) -> Vector2i:
	if v is Array and (v as Array).size() == 2:
		var a := v as Array
		if (a[0] is int or a[0] is float) and (a[1] is int or a[1] is float):
			return Vector2i(int(a[0]), int(a[1]))
	return NONE
