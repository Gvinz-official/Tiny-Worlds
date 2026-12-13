class_name ObjectsView
extends RefCounted
## Keeps one Sprite2D per placed object in sync with an ObjectLayer.
## Sprites live under a y-sorted parent so characters walk behind/in front.

const TILE := IslandRenderer.TILE

var _layer: ObjectLayer
var _parent: Node2D
var _lookup: Callable
var _sprites: Dictionary = {}     # uid -> Sprite2D


func _init(layer: ObjectLayer, parent: Node2D, def_lookup: Callable) -> void:
	_layer = layer
	_parent = parent
	_lookup = def_lookup
	layer.object_added.connect(_on_added)
	layer.object_removed.connect(_on_removed)
	layer.object_changed.connect(_on_changed)
	for obj in layer.objects():
		_on_added(obj)


func sprite_of(uid: int) -> Sprite2D:
	return _sprites.get(uid) as Sprite2D


func set_hidden(uid: int, hidden: bool) -> void:
	var s := sprite_of(uid)
	if s:
		s.visible = not hidden


## Front-most object whose sprite covers [param world_pos], or 0.
func pick(world_pos: Vector2) -> int:
	var best := 0
	var best_y := -INF
	for uid: int in _sprites:
		var s: Sprite2D = _sprites[uid]
		if not s.visible:
			continue
		if s.get_rect().has_point(world_pos - s.position) and s.position.y > best_y:
			best = uid
			best_y = s.position.y
	return best


## Positions/configures [param sprite] to show [param def] at a footprint.
static func configure(sprite: Sprite2D, def: PlaceableData, cell: Vector2i, rotation: int, variant: int) -> void:
	sprite.texture = def.texture
	sprite.hframes = def.frames
	sprite.frame = def.frame_for(rotation, variant)
	sprite.centered = false
	var frame := def.frame_size()
	sprite.offset = Vector2(-frame.x / 2.0, -frame.y)
	sprite.position = anchor_of(def, cell, rotation)


## World position of the bottom-centre of a footprint (sprite anchor).
static func anchor_of(def: PlaceableData, cell: Vector2i, rotation: int) -> Vector2:
	var size := def.footprint_for(rotation)
	return Vector2(cell.x * TILE + size.x * TILE / 2.0, (cell.y + size.y) * TILE)


func _on_added(obj: PlacedObject) -> void:
	var def := _lookup.call(obj.id) as PlaceableData
	if def == null:
		return
	var sprite := Sprite2D.new()
	configure(sprite, def, obj.cell, obj.rotation, obj.variant)
	_parent.add_child(sprite)
	_sprites[obj.uid] = sprite


func _on_removed(obj: PlacedObject) -> void:
	var sprite := sprite_of(obj.uid)
	if sprite:
		_sprites.erase(obj.uid)
		sprite.queue_free()


func _on_changed(obj: PlacedObject) -> void:
	var sprite := sprite_of(obj.uid)
	var def := _lookup.call(obj.id) as PlaceableData
	if sprite and def:
		configure(sprite, def, obj.cell, obj.rotation, obj.variant)
