class_name HarvestController
extends Node2D
## Walk-mode gathering. Ripe plants show a little bubble with what they give.
## Click a ripe plant anywhere to gather it, or walk up and press E for a
## bonus. Gathered plants regrow on the play clock (HarvestTracker).

signal prompt_changed(text: String)

const REACH := 10.0
## Clicks count as "up close" within this distance of the feet.
const NEAR_DISTANCE := 28.0
const BUBBLE := Vector2(16, 14)

var layer: ObjectLayer
var view: ObjectsView
var player: Player
var tracker := HarvestTracker.new()
## () -> float: the play clock.
var clock: Callable
var active := true: set = set_active
var rng := RandomNumberGenerator.new()

var _target := 0
var _tops: Dictionary = {}   # def id -> px from the anchor up to the visible top
var _prompt := ""
var _time := 0.0


func _ready() -> void:
	z_index = 95
	rng.randomize()


func setup(object_layer: ObjectLayer, objects_view: ObjectsView, the_player: Player, play_clock: Callable) -> void:
	layer = object_layer
	view = objects_view
	player = the_player
	clock = play_clock
	layer.object_added.connect(_on_object_added)
	layer.object_removed.connect(func(obj: PlacedObject) -> void: tracker.forget(obj.uid))


## Starts growth for harvestable objects that have no timer (after loading).
func track_untracked() -> void:
	for obj in layer.objects():
		_on_object_added(obj)


func set_active(value: bool) -> void:
	active = value
	if not active:
		_set_target(0)


func now() -> float:
	return float(clock.call()) if clock.is_valid() else 0.0


func _process(delta: float) -> void:
	_time += delta
	if active and layer and player:
		_set_target(_find_target())
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or layer == null:
		return
	if event.is_action_pressed(&"interact") and _target != 0:
		gather(_target, true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"build_primary"):
		var mouse := get_global_mouse_position()
		var uid := layer.uid_at(_tile_of(mouse))
		if uid == 0 and view:
			uid = view.pick(mouse)
		if uid != 0 and tracker.is_ready(uid, now()):
			gather(uid, player.position.distance_to(mouse) <= NEAR_DISTANCE or uid == _target)
			get_viewport().set_input_as_handled()


## Gathers [param uid] if ripe. Returns the rewards (empty if not ripe).
func gather(uid: int, near: bool) -> Array[Dictionary]:
	var obj := layer.get_object(uid)
	var def := _def(obj)
	if def == null or not def.is_harvestable() or not tracker.is_ready(uid, now()):
		return []
	var rewards := def.roll_harvest(rng, near)
	tracker.start(uid, now(), def.harvest_seconds)
	var at := ObjectsView.anchor_of(def, obj.cell, obj.rotation) - Vector2(0, IslandRenderer.TILE)
	Events.rewards_dropped.emit(rewards, at)
	DropPopup.spawn(self, rewards, at)
	if near and player:
		player.face_toward(at)
	return rewards


func _find_target() -> int:
	for p: Vector2 in [player.front_point(REACH), player.front_point(REACH * 0.5), player.position]:
		var uid := layer.uid_at(_tile_of(p))
		if uid != 0 and tracker.is_ready(uid, now()):
			return uid
	return 0


func _set_target(uid: int) -> void:
	if uid == _target:
		return
	_target = uid
	var text := ""
	var def: PlaceableData = _def(layer.get_object(uid)) if uid != 0 else null
	if def:
		text = tr(&"HARVEST_PROMPT") % tr(def.name_key)
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


func _draw() -> void:
	if layer == null:
		return
	var t := now()
	var bob := roundf(sin(_time * 3.0) * 1.0)
	for uid: int in tracker.uids():
		if not tracker.is_ready(uid, t):
			continue
		var obj := layer.get_object(uid)
		var def := _def(obj)
		if def == null:
			continue
		var top := ObjectsView.anchor_of(def, obj.cell, obj.rotation) - Vector2(0, _visible_height(def))
		var rect := Rect2((top + Vector2(-BUBBLE.x * 0.5, -BUBBLE.y + bob)).round(), BUBBLE)
		draw_rect(rect.grow(1.0), Palette.UI_DARK)
		draw_rect(rect, Palette.UI_LIGHT_CREAM if uid != _target else Palette.GOLD)
		draw_rect(Rect2(rect.position + Vector2(BUBBLE.x * 0.5 - 1, BUBBLE.y), Vector2(2, 2)), Palette.UI_DARK)
		var icon := DropPopup.icon_for(def.harvest[0].reward)
		if icon:
			draw_texture(icon, (rect.get_center() - icon.get_size() * 0.5).round())


## Height of the drawn part of the sprite (frames have empty space on top).
func _visible_height(def: PlaceableData) -> int:
	if not _tops.has(def.id):
		var image := def.texture.get_image()
		var frame := def.frame_size()
		var used := image.get_region(Rect2i(Vector2i.ZERO, frame)).get_used_rect()
		_tops[def.id] = frame.y - used.position.y if used.size.y > 0 else frame.y
	return _tops[def.id]


func _on_object_added(obj: PlacedObject) -> void:
	var def := _def(obj)
	if def and def.is_harvestable() and not tracker.is_tracked(obj.uid):
		tracker.start(obj.uid, now(), def.harvest_seconds)


func _def(obj: PlacedObject) -> PlaceableData:
	if obj == null:
		return null
	return layer.lookup.call(obj.id) as PlaceableData


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))
