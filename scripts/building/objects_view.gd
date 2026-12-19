class_name ObjectsView
extends RefCounted
## Keeps one Sprite2D per placed object in sync with an ObjectLayer.
## Sprites live under a y-sorted parent so characters walk behind/in front.

const TILE := IslandRenderer.TILE
## Objects lower than this (world units) lie flat and cast no shadow.
const SHADOW_MIN_HEIGHT := 6
## Warm lamp light (yellow light on green grass would turn green).
const LAMP_COLOR := Color(1.0, 0.78, 0.45)

static var _halo_material: CanvasItemMaterial
static var _pane_material: CanvasItemMaterial


## Additive, unshaded: halos glow on top of the night.
static func halo_material() -> CanvasItemMaterial:
	if _halo_material == null:
		_halo_material = CanvasItemMaterial.new()
		_halo_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_halo_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _halo_material

var _layer: ObjectLayer
var _parent: Node2D
var _lookup: Callable
var _sprites: Dictionary = {}     # uid -> Sprite2D
var _cells: Dictionary = {}       # uid -> cell, for objects that connect
var _lights: Dictionary = {}      # uid -> PointLight2D (lanterns, beacons...)
var _windows: Dictionary = {}     # uid -> Sprite2D, lit window panes at night
static var _glow_cache: Dictionary = {}   # texture path -> Texture2D or null
var _night := false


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


## Lanterns, beacons and glowing mushrooms shine only at night.
func set_night(night: bool) -> void:
	_night = night
	for uid: int in _lights:
		var light := _lights[uid] as PointLight2D
		light.enabled = night
		light.visible = night
	for uid: int in _windows:
		_set_window_lit(_windows[uid] as Sprite2D, night)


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
		if s.get_rect().has_point((world_pos - s.position) / s.scale) and s.position.y > best_y:
			best = uid
			best_y = s.position.y
	return best


## Positions/configures [param sprite] to show [param def] at a footprint.
## [param mask] is the neighbour mask of connecting objects (fences).
static func configure(sprite: Sprite2D, def: PlaceableData, cell: Vector2i, rotation: int, variant: int, mask: int = 0) -> void:
	ArtScale.apply(sprite, def.texture)
	sprite.hframes = def.frames
	sprite.frame = clampi(mask, 0, def.frames - 1) if def.connects else def.frame_for(rotation, variant)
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
	configure(sprite, def, obj.cell, obj.rotation, obj.variant, _mask_of(def, obj.cell))
	sprite.material = SeasonTint.material()
	_parent.add_child(sprite)
	_sprites[obj.uid] = sprite
	if def.visible_height() >= SHADOW_MIN_HEIGHT:
		SunShadow.attach(sprite)
	var glow := float(def.eco_tags.get("light", 0.0))
	if glow > 0.0:
		var light := PointLight2D.new()
		light.texture = Creature._glow_texture()
		light.color = LAMP_COLOR
		light.texture_scale = (1.2 + glow * 0.8) * ArtScale.DENSITY
		light.energy = 0.9
		light.enabled = _night
		light.visible = _night
		var frame := def.frame_size()
		light.position = Vector2(0, -frame.y * 0.7)
		sprite.add_child(light)
		# A soft additive halo on the lamp itself reads as bloom.
		var halo := Sprite2D.new()
		halo.texture = Creature._glow_texture()
		halo.material = halo_material()
		halo.modulate = Color(LAMP_COLOR, 0.55)
		halo.scale = Vector2.ONE * (0.35 + glow * 0.15) * ArtScale.DENSITY
		light.add_child(halo)
		_lights[obj.uid] = light
	var panes := window_glow_of(def)
	if panes:
		_windows[obj.uid] = _add_window_glow(sprite, panes, def)
	if def.connects:
		_cells[obj.uid] = obj.cell
		_refresh_around(obj.cell)


## `<sprite>_glow.png` (tools/art/window_glow.py): only the window glass,
## in warm lamplight. Null for objects without windows.
static func window_glow_of(def: PlaceableData) -> Texture2D:
	if def.texture == null:
		return null
	var path := def.texture.resource_path.get_basename() + "_glow.png"
	if not _glow_cache.has(path):
		_glow_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _glow_cache[path] as Texture2D


## Lit panes drawn on top of the house (unshaded, so they stay bright at
## night) and a small warm light that spills onto the ground in front.
func _add_window_glow(sprite: Sprite2D, panes: Texture2D, def: PlaceableData) -> Sprite2D:
	var g := Sprite2D.new()
	g.name = &"WindowGlow"
	g.texture = panes
	if _pane_material == null:
		_pane_material = CanvasItemMaterial.new()
		_pane_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	g.material = _pane_material
	g.centered = false
	_sync_window_glow(sprite, g)
	var spill := PointLight2D.new()
	spill.texture = Creature._glow_texture()
	spill.color = LAMP_COLOR
	spill.energy = 0.8
	spill.texture_scale = 1.1 * ArtScale.DENSITY
	spill.position = Vector2(0, -def.frame_size().y * 0.25)
	g.add_child(spill)
	sprite.add_child(g)
	_set_window_lit(g, _night)
	return g


static func _sync_window_glow(sprite: Sprite2D, g: Sprite2D) -> void:
	g.hframes = sprite.hframes
	g.frame = sprite.frame
	g.offset = sprite.offset


static func _set_window_lit(g: Sprite2D, lit: bool) -> void:
	g.visible = lit
	for child in g.get_children():
		if child is PointLight2D:
			(child as PointLight2D).enabled = lit


func _on_removed(obj: PlacedObject) -> void:
	var sprite := sprite_of(obj.uid)
	if sprite:
		_sprites.erase(obj.uid)
		_lights.erase(obj.uid)
		_windows.erase(obj.uid)
		sprite.queue_free()
	if _cells.has(obj.uid):
		_cells.erase(obj.uid)
		_refresh_around(obj.cell)


func _on_changed(obj: PlacedObject) -> void:
	var sprite := sprite_of(obj.uid)
	var def := _lookup.call(obj.id) as PlaceableData
	if sprite and def:
		configure(sprite, def, obj.cell, obj.rotation, obj.variant, _mask_of(def, obj.cell))
		if _windows.has(obj.uid):
			_sync_window_glow(sprite, _windows[obj.uid] as Sprite2D)
	if _cells.has(obj.uid):
		var old: Vector2i = _cells[obj.uid]
		_cells[obj.uid] = obj.cell
		_refresh_around(old)
		_refresh_around(obj.cell)


func _mask_of(def: PlaceableData, cell: Vector2i) -> int:
	return _layer.connection_mask(def.id, cell) if def.connects else 0


## Re-picks the frames of connecting objects next to [param cell].
func _refresh_around(cell: Vector2i) -> void:
	for offset in ObjectLayer.NEIGHBOURS:
		var uid := _layer.uid_at(cell + offset)
		if not _cells.has(uid):
			continue
		var sprite := sprite_of(uid)
		var def := _lookup.call(_layer.id_at(cell + offset)) as PlaceableData
		if sprite and def:
			sprite.frame = _mask_of(def, _cells[uid])
