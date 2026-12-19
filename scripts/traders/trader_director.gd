class_name TraderDirector
extends Node
## Traders come rarely but count: each new day, if nobody is visiting, a
## trader whose conditions the island meets may arrive (the chance grows with
## every day without a visit; the very first one comes for sure). They stand
## next to the notice board for one day and leave the next morning.

signal arrived(trader: TraderData)
signal left(trader: TraderData)
signal prompt_changed(text: String)

const BASE_CHANCE := 0.3
const CHANCE_PER_DAY := 0.15
## After this many days without a visit, an eligible trader comes for sure.
const PITY_DAYS := 4
const STAY_DAYS := 1
const TALK_REACH := 18.0

## The sky region the island is in (the sky wanderer only visits far skies).
var region: StringName = &""
var objects: ObjectLayer
var terrain: TerrainLayer
var player: Player
var parent: Node2D
## (Vector2) -> bool: may the trader stand here.
var walkable: Callable
var walking := true: set = set_walking
var rng := RandomNumberGenerator.new()
var shop := ShopWindow.new()

## Who is here: {"id", "days_left", "stock": [{"item", "currency", "price", "count"}]}, or {}.
var visitor: Dictionary = {}
var days_without := 0
var _npc: TraderNpc
var _near := false


func _ready() -> void:
	rng.randomize()
	shop.name = &"Shop"
	add_child(shop)
	shop.closed.connect(func() -> void:
		if _npc:
			_npc.fresh = false)
	Events.day_started.connect(func(_d: int) -> void: new_day())


func set_walking(value: bool) -> void:
	walking = value
	_set_near(false)


## Traders whose conditions the island meets right now.
func eligible() -> Array[TraderData]:
	var result: Array[TraderData] = []
	for t in Database.traders():
		if conditions_met(t):
			result.append(t)
	return result


func conditions_met(t: TraderData) -> bool:
	if GameSession.unlock_level() < t.min_level:
		return false
	for k: Variant in t.requires:
		var need: Variant = t.requires[k]
		match String(k):
			"biome":
				var list: Variant = GameSession.harmony_parts.get("biome_list", [])
				if not (list is Array and (list as Array).has(StringName(str(need)))):
					return false
			"water":
				if terrain == null or terrain.count(TerrainLayer.Type.WATER) < int(need):
					return false
			"bridge":
				if bridge_tiles() < int(need):
					return false
			"species":
				if GameSession.stat(&"species") < int(need):
					return false
			"far_sky":
				if region == SkyRegions.HOME:
					return false
	return true


## Plank tiles touching water: little bridges and piers.
func bridge_tiles() -> int:
	if terrain == null:
		return 0
	var n := 0
	var cells := terrain.cells()
	for cell: Vector2i in cells:
		if cells[cell] != TerrainLayer.Type.PATH_WOOD:
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if terrain.is_water(cell + d):
				n += 1
				break
	return n


## Morning: the visitor's day passes; or maybe someone new arrives.
func new_day() -> void:
	if not visitor.is_empty():
		visitor["days_left"] = int(visitor["days_left"]) - 1
		if int(visitor["days_left"]) <= 0:
			send_away()
		return
	days_without += 1
	var pool := eligible()
	if pool.is_empty():
		return
	var first := GameSession.traders_met.is_empty()
	var chance := BASE_CHANCE + CHANCE_PER_DAY * (days_without - 1)
	if first or days_without >= PITY_DAYS or rng.randf() < chance:
		# Prefer someone who hasn't come yet.
		var unmet := pool.filter(func(t: TraderData) -> bool: return not GameSession.traders_met.has(t.id))
		var from: Array = unmet if not unmet.is_empty() else pool
		arrive(from[rng.randi_range(0, from.size() - 1)])


## Brings [param t] to the island with a fresh stock.
func arrive(t: TraderData) -> void:
	if not visitor.is_empty():
		send_away()
	visitor = {"id": t.id, "days_left": STAY_DAYS, "stock": roll_stock(t)}
	days_without = 0
	GameSession.meet_trader(t.id)
	_spawn(t, true)
	arrived.emit(t)


func send_away() -> void:
	var t := Database.trader(visitor.get("id", &""))
	visitor = {}
	if shop.is_open():
		shop.close()
	if _npc:
		_npc.queue_free()
		_npc = null
	_set_near(false)
	if t:
		left.emit(t)


## Today's goods: every offer rolls its chance; at least one line always.
func roll_stock(t: TraderData) -> Array:
	var stock: Array = []
	for o in t.offers:
		if Database.item(o.item) != null and rng.randf() < o.chance:
			stock.append({"item": o.item, "currency": o.currency, "price": o.price,
				"count": rng.randi_range(o.count_min, o.count_max)})
	if stock.is_empty():
		var o: TraderOffer = t.offers[0]
		stock.append({"item": o.item, "currency": o.currency, "price": o.price, "count": o.count_min})
	return stock


## Buys one of stock line [param i]. False if sold out, too dear or no room.
func buy(i: int) -> bool:
	var stock: Array = visitor.get("stock", [])
	if i < 0 or i >= stock.size() or int(stock[i]["count"]) <= 0:
		return false
	var line: Dictionary = stock[i]
	if not GameSession.buy_from_trader(line["item"], {line["currency"]: int(line["price"])}):
		return false
	line["count"] = int(line["count"]) - 1
	Audio.sfx(&"coins")
	return true


func open_shop() -> void:
	var t := Database.trader(visitor.get("id", &""))
	if t:
		shop.open_for(t, self)


func npc() -> TraderNpc:
	return _npc


func _process(_delta: float) -> void:
	if walking and _npc and player:
		_set_near(player.position.distance_to(_npc.position) <= TALK_REACH)


func _unhandled_input(event: InputEvent) -> void:
	if _npc == null:
		return
	if walking and _near and event.is_action_pressed(&"interact"):
		open_shop()
		get_viewport().set_input_as_handled()
	elif walking and event.is_action_pressed(&"build_primary") and _npc.hit(_npc.get_global_mouse_position()):
		open_shop()
		get_viewport().set_input_as_handled()


func _set_near(value: bool) -> void:
	if value == _near:
		return
	_near = value
	var t := Database.trader(visitor.get("id", &""))
	prompt_changed.emit(tr(&"TRADER_PROMPT") % tr(t.name_key) if value and t else "")


## Stands the trader next to the notice board (or near the island centre).
func _spawn(t: TraderData, fresh: bool) -> void:
	if parent == null:
		return
	if _npc:
		_npc.queue_free()
	_npc = TraderNpc.new()
	_npc.data = t
	_npc.fresh = fresh
	_npc.position = _stand_point()
	parent.add_child(_npc)


func _stand_point() -> Vector2:
	var anchor := player.position if player else Vector2.ZERO
	if objects:
		for obj in objects.objects():
			if obj.id == GoalsDirector.BOARD_ID:
				anchor = Vector2(obj.cell * IslandRenderer.TILE) + Vector2(48, 14)
				break
	var start := Vector2i(floori(anchor.x / IslandRenderer.TILE), floori(anchor.y / IslandRenderer.TILE))
	for r in range(0, 10):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var p := Vector2((start + Vector2i(dx, dy)) * IslandRenderer.TILE) + Vector2(8, 12)
				if not walkable.is_valid() or bool(walkable.call(p)):
					return p
	return anchor


func to_dict() -> Dictionary:
	var out := {"days_without": days_without}
	if not visitor.is_empty():
		var stock: Array = []
		for line: Dictionary in visitor["stock"]:
			stock.append({"item": String(line["item"]), "currency": String(line["currency"]),
				"price": line["price"], "count": line["count"]})
		out["visitor"] = {"id": String(visitor["id"]), "days_left": visitor["days_left"], "stock": stock}
	return out


func load_dict(data: Dictionary) -> void:
	var d: Variant = data.get("days_without", 0)
	days_without = clampi(int(d) if (d is int or d is float) else 0, 0, 999)
	visitor = {}
	var v: Variant = data.get("visitor")
	if not v is Dictionary:
		return
	var t := Database.trader(StringName(str((v as Dictionary).get("id", ""))))
	if t == null:
		return
	var stock: Array = []
	var raw: Variant = (v as Dictionary).get("stock", [])
	if raw is Array:
		for line: Variant in raw:
			if not line is Dictionary:
				continue
			var item := StringName(str(line.get("item", "")))
			var cur := StringName(str(line.get("currency", "")))
			var price: Variant = line.get("price", 0)
			var count: Variant = line.get("count", 0)
			if Database.item(item) == null or not Wallet.is_currency(cur) \
					or not (price is int or price is float) or not (count is int or count is float):
				continue
			stock.append({"item": item, "currency": cur, "price": maxi(1, int(price)), "count": clampi(int(count), 0, 99)})
	var left_days: Variant = (v as Dictionary).get("days_left", 1)
	visitor = {"id": t.id, "days_left": clampi(int(left_days) if (left_days is int or left_days is float) else 1, 1, 9), "stock": stock}
	_spawn(t, false)
