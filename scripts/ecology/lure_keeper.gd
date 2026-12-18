class_name LureKeeper
extends Node
## Calls animals on purpose: lures put on the ground and animals let out of
## the bag. A lure is taken from the bag at once and lies where it was put;
## after a wait (counted only while its species is awake) one more animal
## arrives there, with a much better chance of the rare colouring. Zones
## never take more than their capacity, lures on the way included. If the
## place stopped suiting the species meanwhile, the lure goes back to the bag.

signal lure_placed(species: CreatureData)
signal lure_arrived(creature: Creature)
signal lure_returned(item_id: StringName)
signal released(creature: Creature)

## Seconds until a lured animal arrives (GDD: 1-3 minutes).
const ARRIVE_SECONDS := Vector2(60.0, 150.0)
## Result when the bag holds no such lure / no such animal.
const NOTHING := -1

var director: CreatureDirector
## Where lure markers go (the y-sorted entities node).
var parent: Node2D

var _pending: Array[Dictionary] = []   # {species, tile, left, item, marker}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Species a lure item calls.
func species_for(item_id: StringName) -> Array[CreatureData]:
	var result: Array[CreatureData] = []
	for s in Database.all_creatures():
		if s.lure == item_id:
			result.append(s)
	return result


## Puts lure [param item_id] at [param tile]. Returns {"place", "species",
## "missing"}: place is CreatureDirector.Place, or NOTHING when the bag has
## no such lure. On OK the lure leaves the bag and an animal is on its way;
## otherwise "species"/"missing" say what the closest candidate lacks.
func use_lure(item_id: StringName, tile: Vector2i) -> Dictionary:
	var candidates := species_for(item_id)
	if candidates.is_empty() or GameSession.inventory.count(item_id) < 1:
		return {"place": NOTHING, "species": null, "missing": []}
	var fits: Array[CreatureData] = []
	var best := {}
	for s in candidates:
		var check := _check(s, tile)
		check["species"] = s
		if check["place"] == CreatureDirector.Place.OK:
			fits.append(s)
		elif best.is_empty() or _closer(check, best):
			best = check
	if fits.is_empty():
		return best
	var chosen: CreatureData = fits[_rng.randi() % fits.size()]
	GameSession.inventory.remove(item_id, 1)
	_add_pending(chosen, tile, _rng.randf_range(ARRIVE_SECONDS.x, ARRIVE_SECONDS.y), item_id)
	lure_placed.emit(chosen)
	return {"place": CreatureDirector.Place.OK, "species": chosen, "missing": []}


## Lets one animal of [param species_id] out of the bag at [param tile].
## Same result shape as use_lure.
func release(species_id: StringName, rare: bool, tile: Vector2i) -> Dictionary:
	var s := Database.creature(species_id)
	if s == null or GameSession.boxed_count(species_id, rare) < 1:
		return {"place": NOTHING, "species": s, "missing": []}
	var check := _check(s, tile)
	check["species"] = s
	if check["place"] != CreatureDirector.Place.OK:
		return check
	GameSession.unbox(species_id, rare)
	var c := director.spawn(s, director.spot_near(s, tile), true, rare)
	released.emit(c)
	return check


func pending_count() -> int:
	return _pending.size()


## Seconds left for each lure on the ground (for tests and the HUD).
func pending_left() -> Array[float]:
	var result: Array[float] = []
	for p in _pending:
		result.append(float(p["left"]))
	return result


func _process(delta: float) -> void:
	for p in _pending.duplicate():
		var s: CreatureData = p["species"]
		if not s.is_active(director.night):
			continue
		p["left"] = float(p["left"]) - delta
		if float(p["left"]) <= 0.0:
			_arrive(p)


func _arrive(p: Dictionary) -> void:
	_remove_pending(p)
	var s: CreatureData = p["species"]
	var tile: Vector2i = p["tile"]
	if _check(s, tile)["place"] == CreatureDirector.Place.OK:
		var c := director.spawn(s, director.spot_near(s, tile), false, director.roll_rare(s, true))
		lure_arrived.emit(c)
	else:
		GameSession.grant([{"reward": p["item"], "amount": 1}])
		lure_returned.emit(p["item"])


## Director's check, counting lures already waiting in the same zone.
func _check(s: CreatureData, tile: Vector2i) -> Dictionary:
	var first := director.check_place(s, tile)
	if first["place"] != CreatureDirector.Place.OK:
		return first
	var waiting := 0
	var h := director.habitat(s.id)
	if h == null:
		return first
	for p in _pending:
		if p["species"] == s and CreatureDirector._nearest_zone(h, p["tile"], 1) == first["zone"]:
			waiting += 1
	return director.check_place(s, tile, waiting)


## Which failed check is "closer" to working (shown to the player).
static func _closer(a: Dictionary, b: Dictionary) -> bool:
	if a["place"] != b["place"]:
		return a["place"] == CreatureDirector.Place.FULL
	return (a["missing"] as Array).size() < (b["missing"] as Array).size()


func _add_pending(s: CreatureData, tile: Vector2i, left: float, item_id: StringName) -> void:
	var marker: LureMarker = null
	if parent:
		marker = LureMarker.new()
		marker.setup(Database.item(item_id), Vector2(tile * IslandRenderer.TILE) + Vector2(8, 13))
		parent.add_child(marker)
	_pending.append({"species": s, "tile": tile, "left": left, "item": item_id, "marker": marker})


func _remove_pending(p: Dictionary) -> void:
	_pending.erase(p)
	var marker: Variant = p["marker"]
	if marker != null and is_instance_valid(marker):
		marker.queue_free()


func to_array() -> Array:
	var result: Array = []
	for p in _pending:
		var tile: Vector2i = p["tile"]
		result.append({"item": String(p["item"]), "species": String((p["species"] as CreatureData).id),
			"x": tile.x, "y": tile.y, "left": snappedf(float(p["left"]), 0.1)})
	return result


## Restores lures lying on the ground. Unknown or broken entries are skipped.
func load_array(data: Array) -> void:
	for e: Variant in data:
		if not e is Dictionary:
			continue
		var d: Dictionary = e
		var s := Database.creature(StringName(str(d.get("species", ""))))
		var item := StringName(str(d.get("item", "")))
		var x: Variant = d.get("x")
		var y: Variant = d.get("y")
		var left: Variant = d.get("left")
		if s == null or s.lure != item or not (x is int or x is float) or not (y is int or y is float) \
				or not (left is int or left is float):
			continue
		_add_pending(s, Vector2i(int(x), int(y)), clampf(float(left), 0.0, ARRIVE_SECONDS.y), item)
