class_name HomeGifts
extends Node2D
## Morning gifts at creature homes. Each morning every home with a resident
## nearby may get a little wrapped present; walk up and press E to take it:
## leaves, sometimes the resident's product or favourite food, rarely a
## coin, and a bit of friendship with that species. Saved with the island.

signal prompt_changed(text: String)
signal message(text: String)

const CHANCE := 0.5
const REACH := 16.0
const FRIENDSHIP := 2

var objects: ObjectLayer
var director: CreatureDirector
var player: Player
var def_lookup: Callable
## () -> bool: another walk action has the E key.
var blocked: Callable
var active := true: set = set_active
var rng := RandomNumberGenerator.new()

## Home object uid -> species id of the resident who left it.
var gifts: Dictionary = {}
var _prompt := ""
var _time := 0.0


func _ready() -> void:
	z_index = 91
	rng.randomize()


func set_active(value: bool) -> void:
	active = value
	if not active:
		_set_prompt("")


## Morning: homes with residents may get a gift. Returns how many appeared.
func roll_morning() -> int:
	var made := 0
	if objects == null or director == null:
		return 0
	for o in objects.objects():
		if gifts.has(o.uid) or not _is_home(o.id):
			continue
		var residents := director.residents_of(o)
		if residents.is_empty() or rng.randf() >= CHANCE:
			continue
		var who: Creature = residents[rng.randi_range(0, residents.size() - 1)]
		gifts[o.uid] = who.data.id
		made += 1
	if made > 0:
		message.emit(tr(&"HOME_GIFTS_MORNING"))
	queue_redraw()
	return made


## Takes the gift at home [param uid]. Returns the rewards ([] if none).
func take(uid: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not gifts.has(uid):
		return out
	var species := Database.creature(StringName(gifts[uid]))
	gifts.erase(uid)
	out.append({"reward": &"leaves", "amount": rng.randi_range(15, 35)})
	if species:
		var extra := species.product if species.product != &"" else species.favorite_food
		if extra != &"" and rng.randf() < 0.45:
			out.append({"reward": extra, "amount": rng.randi_range(1, 2)})
		GameSession.add_friendship(species.id, FRIENDSHIP)
	if rng.randf() < 0.06:
		out.append({"reward": &"old_coin", "amount": 1})
	GameSession.count(&"home_gifts")
	var o := objects.get_object(uid) if objects else null
	var at := _top_of(o) if o else Vector2.ZERO
	Events.rewards_dropped.emit(out, at)
	if is_inside_tree():
		DropPopup.spawn(self, out, at)
		Audio.sfx(&"harvest", 1.2)
	var name := tr(species.name_key) if species else ""
	message.emit(tr(&"HOME_GIFT_TAKEN") % name)
	queue_redraw()
	return out


func to_array() -> Array:
	var out: Array = []
	for uid: int in gifts:
		out.append([uid, String(gifts[uid])])
	return out


func load_array(data: Array) -> void:
	gifts.clear()
	for e: Variant in data:
		if e is Array and (e as Array).size() == 2 and (e[0] is int or e[0] is float) and e[1] is String:
			gifts[int(e[0])] = StringName(e[1])


func _process(delta: float) -> void:
	_time += delta
	_drop_missing()
	if not active or player == null:
		queue_redraw()
		return
	var uid := _gift_near()
	var free := not (blocked.is_valid() and bool(blocked.call()))
	_set_prompt(tr(&"HOME_GIFT_PROMPT") % _key() if uid != 0 and free else "")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or player == null or not event.is_action_pressed(&"interact") or event.is_echo():
		return
	if blocked.is_valid() and bool(blocked.call()):
		return
	var uid := _gift_near()
	if uid != 0:
		take(uid)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if objects == null:
		return
	for uid: int in gifts:
		var o := objects.get_object(uid)
		if o == null:
			continue
		var hop := roundf(absf(sin(_time * 3.0 + uid)) * 2.0)
		var p := (_top_of(o) + Vector2(-3, -9 - hop)).round()
		draw_rect(Rect2(p + Vector2(-1, -1), Vector2(8, 8)), Palette.UI_DARK)
		draw_rect(Rect2(p, Vector2(6, 6)), Palette.FLOWER_RED)
		draw_rect(Rect2(p + Vector2(2, 0), Vector2(2, 6)), Palette.FLOWER_YELLOW)
		draw_rect(Rect2(p + Vector2(0, 2), Vector2(6, 1)), Palette.FLOWER_YELLOW)
		draw_rect(Rect2(p + Vector2(1, -2), Vector2(4, 2)), Palette.FLOWER_YELLOW)


func _gift_near() -> int:
	for uid: int in gifts:
		var o := objects.get_object(uid)
		if o and player.position.distance_to(_centre(o)) <= REACH:
			return uid
	return 0


func _drop_missing() -> void:
	for uid: int in gifts.keys():
		if objects == null or objects.get_object(uid) == null:
			gifts.erase(uid)


func _is_home(id: StringName) -> bool:
	for s in Database.all_creatures():
		if s.home == id:
			return true
	return false


func _centre(o: PlacedObject) -> Vector2:
	return Vector2(o.cell * IslandRenderer.TILE) + Vector2(8, 8)


func _top_of(o: PlacedObject) -> Vector2:
	var def: PlaceableData = def_lookup.call(o.id) if def_lookup.is_valid() else null
	var h := ArtScale.world(def.frame_size().y) if def else 16.0
	return Vector2(o.cell * IslandRenderer.TILE) + Vector2(8, 16 - h)


func _set_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


func _key() -> String:
	return SettingsWindow.key_name(Settings.key_for(&"interact"))
