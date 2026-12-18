extends SceneTree
## Balance bot (milestone 16): plays a new island on the real game systems,
## like an experienced player who knows the recipes, and logs how long each
## island level takes.
##
##   godot --headless --fixed-fps 60 --path . -s res://tools/balance/balance_bot.gd -- [seed] [hours]
##
## The world runs at TIME_SCALE; every player action (placing, clearing,
## harvesting, petting, handing in orders...) costs the time a person would
## spend on it (ACTION_COST), and the bot waits that long before its next
## decision. Animals, growth, day and night, orders and income all run for
## real. A first-time player is slower: read the result as a lower bound.
##
## Uses no autoload names at compile time (scripts run with -s can't).

const TIME_SCALE := 12.0
const FPS := 60.0
const SLOT := 3
## Seconds a person needs per action (walk there, click, read).
const ACTION_COST := {
	"place": 3.0, "paint": 1.0, "clear_walk": 5.0, "harvest": 2.5, "collect": 2.5,
	"pet": 3.0, "quest": 8.0, "replace": 3.0, "sell": 6.0, "plot": 8.0, "idle": 4.0,
}
## How often the bot makes a round of petting (people don't pet nonstop).
const PET_ROUND := 240.0
const SITE_RADIUS := 2
const SITE_GAP := 6
## A site whose needs are met but where nobody came for this long gets more.
const ENLARGE_AFTER := 45.0
## Copies of each kind the bot puts up for Harmony (people decorate more).
const VARIETY_COPIES := 3

var gs
var db
var w
var CH
var PO
var TS_SCRIPT
var sim := 0.0
var busy_until := 0.0
var active := 0.0
var rng := RandomNumberGenerator.new()
var start_tile := Vector2i.ZERO
var sites := {}              # target key -> centre tile
var waiting_since := {}      # target key -> sim time its needs were met
var enlarged := {}           # target key -> times enlarged
var blocked := {}            # target key -> true (can't be done now)
var last_pet_round := -1000.0
var petted := {}
var level_log: Array = []
var last_level := 1
var earned := {}             # source -> leaves
var counts := {}             # action -> n
var hours := 5.0
var need_money := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	rng.seed = int(args[0]) if args.size() > 0 else 1
	hours = float(args[1]) if args.size() > 1 else 5.0
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	gs = root.get_node("GameSession")
	db = root.get_node("Database")
	var sm = root.get_node("SaveManager")
	CH = load("res://scripts/building/command_history.gd")
	PO = load("res://scripts/building/placed_object.gd")
	TS_SCRIPT = load("res://scripts/building/terrain_stroke.gd")
	sm.delete_slot(SLOT)
	sm.start_game(SLOT)
	change_scene_to_file("res://scenes/world/island_world.tscn")
	for i in 10:
		await process_frame
	w = current_scene
	sm.set_process(false)     # no autosaves: several bots may run at once
	gs.clock = func() -> float: return 1.9e9 + sim
	gs.quests.refresh(gs.now())
	# The tutorial would hand out its rewards along the way.
	gs.tutorial.skip()
	gs.wallet.add(&"leaves", 120)
	gs.wallet.add(&"stardust", 5)
	start_tile = _tile_of(w.get_node("%Player").position)
	Engine.time_scale = TIME_SCALE
	_log_level()
	while sim < hours * 3600.0:
		await process_frame
		sim += TIME_SCALE / FPS
		if paused:
			w._level_up.visible = false
			paused = false
		if gs.island_level != last_level:
			last_level = gs.island_level
			blocked.clear()
			_log_level()
		if sim >= busy_until:
			_decide()
		if gs.island_level >= 10 and _undiscovered().is_empty():
			break
	_report()
	quit()


# --- decisions ----------------------------------------------------------------

func _decide() -> void:
	need_money = false
	if _quests():
		return
	if _creatures():
		return
	if _harvest():
		return
	if _plots():
		return
	if gs.wallet.amount(&"leaves") < 40 and _clear_one():
		return
	if _build_species():
		return
	if _build_variety():
		return
	if _clear_one():
		return
	if need_money and _sell():
		return
	if need_money and gs.wallet.amount(&"stardust") > 60:
		var before: int = gs.wallet.amount(&"leaves")
		gs.wallet.convert_down(&"stardust", gs.wallet.amount(&"stardust") - 60)
		_earn("stardust_exchange", before)
		_spend("sell", ACTION_COST["sell"])
		return
	_spend("idle", ACTION_COST["idle"], false)


func _spend(kind: String, seconds: float, is_active := true) -> void:
	busy_until = sim + seconds
	if is_active:
		active += seconds
	counts[kind] = int(counts.get(kind, 0)) + 1


func _earn(source: String, before: int) -> void:
	earned[source] = int(earned.get(source, 0)) + gs.wallet.amount(&"leaves") - before


# --- orders -------------------------------------------------------------------

func _quests() -> bool:
	for i in gs.quests.slots.size():
		var s: Dictionary = gs.quests.slots[i]
		if s.is_empty():
			continue
		if gs.quests.is_ready(i):
			var before: int = gs.wallet.amount(&"leaves")
			gs.complete_quest(i)
			_earn("quests", before)
			_spend("quest", ACTION_COST["quest"])
			return true
		if s["kind"] == &"deliver" and not _obtainable(s["target"]):
			if gs.quests.replace_price() == 0:
				gs.replace_quest(i)
			else:
				gs.quests.skip(i)
			_spend("replace", ACTION_COST["replace"])
			return true
	return false


func _obtainable(item: StringName) -> bool:
	for obj in w.objects.objects():
		var def = db.placeable(obj.id)
		if def and def.is_harvestable():
			for d in def.harvest:
				if d.reward == item:
					return true
	for c in w._director.creatures():
		if c.data.product == item:
			return true
	if item in [&"wood", &"stone", &"fiber"]:
		return _obstacles(true).size() > 0
	return false


# --- animals ------------------------------------------------------------------

func _creatures() -> bool:
	var card = w._card
	for c in w._director.creatures():
		if c.is_leaving():
			continue
		if c.has_product():
			card.creature = c
			card.collect()
			_spend("collect", ACTION_COST["collect"])
			return true
	if sim - last_pet_round < PET_ROUND:
		return false
	for c in w._director.creatures():
		if c.is_leaving() or petted.has(c.get_instance_id()) or gs.now() < c.pet_ready_at:
			continue
		petted[c.get_instance_id()] = true
		card.creature = c
		var before: int = gs.wallet.amount(&"leaves")
		if card.pet() > 0:
			_earn("petting", before)
			_spend("pet", ACTION_COST["pet"])
			return true
	petted.clear()
	last_pet_round = sim
	return false


# --- harvest ------------------------------------------------------------------

func _harvest() -> bool:
	var h = w._harvest
	var ready: Array = []
	for uid in h.tracker.uids():
		if h.tracker.is_ready(uid, h.now()):
			ready.append(uid)
	if ready.size() < 3:
		return false
	var before: int = gs.wallet.amount(&"leaves")
	h.gather(ready[0], true)
	_earn("harvest_overflow", before)
	_spend("harvest", ACTION_COST["harvest"])
	return true


func _sell() -> bool:
	var keep := {}
	for s in gs.quests.slots:
		if not s.is_empty() and s["kind"] == &"deliver":
			keep[s["target"]] = int(s["amount"])
	var before: int = gs.wallet.amount(&"leaves")
	for i in gs.inventory.size():
		var s = gs.inventory.slot(i)
		if s == null:
			continue
		var item = db.item(s["id"])
		if item == null or item.sell_price <= 0 or item.is_lure or item.places != &"" or item.hat != &"":
			continue
		var spare: int = int(s["count"]) - int(keep.get(s["id"], 0))
		if spare > 0:
			gs.sell_from_slot(i, spare)
			keep[s["id"]] = 0
	if gs.wallet.amount(&"leaves") == before:
		return false
	_earn("selling", before)
	_spend("sell", ACTION_COST["sell"])
	return true


# --- obstacles and plots ------------------------------------------------------

func _obstacles(any_tool := false) -> Array:
	var result: Array = []
	for obj in w.objects.objects():
		var def = db.placeable(obj.id)
		if def and def.category == &"obstacle" and (any_tool or gs.has_tool(def.tool)):
			result.append(obj)
	return result


func _clear_one(near := Vector2i(-9999, -9999)) -> bool:
	var list := _obstacles()
	if list.is_empty():
		return false
	var origin := start_tile if near.x == -9999 else near
	list.sort_custom(func(a, b) -> bool: return a.cell.distance_squared_to(origin) < b.cell.distance_squared_to(origin))
	return _clear(list[0])


func _clear(obj) -> bool:
	var def = db.placeable(obj.id)
	if def == null or not gs.has_tool(def.tool):
		return false
	var before: int = gs.wallet.amount(&"leaves")
	w._clearer._finish(obj, def)
	_earn("clearing", before)
	_spend("clear", def.clear_seconds + ACTION_COST["clear_walk"])
	return true


func _plots() -> bool:
	if gs.plot_tokens <= 0:
		return false
	return _open_plot()


func _open_plot() -> bool:
	var options: Array = w.state.expandable_plots()
	if options.is_empty():
		return false
	var start_plot: Vector2i = options[0]
	for p in options:
		if Vector2(p).distance_to(Vector2(_plot_of(start_tile))) < Vector2(start_plot).distance_to(Vector2(_plot_of(start_tile))):
			start_plot = p
	var before: int = gs.wallet.amount(&"leaves")
	if gs.pay_for_plot() == &"":
		return false
	_earn("plots", before)
	w.open_plot(start_plot)
	gs.count(&"plots_opened")
	_spend("plot", ACTION_COST["plot"])
	return true


func _plot_of(tile: Vector2i) -> Vector2i:
	var size := 8
	return Vector2i(floori(tile.x / float(size)), floori(tile.y / float(size)))


# --- building for animals -----------------------------------------------------

func _undiscovered() -> Array:
	var result: Array = []
	for s in db.all_creatures():
		if not gs.is_discovered(s.id):
			result.append(s)
	return result


func _build_species() -> bool:
	var tried := 0
	for s in _undiscovered():
		if s.min_level > gs.island_level or blocked.has(s.id):
			continue
		tried += 1
		if tried > 3:
			break
		if _work_on(s):
			return true
	return false


## One action towards a home for [param s]. True if something was done.
func _work_on(s) -> bool:
	var key: StringName = s.id
	if not sites.has(key):
		var centre := _find_site()
		if centre.x == -9999:
			return _make_room()
		sites[key] = centre
		if s.movement == 2:   # swimmers live in the water
			return _paint_area(&"water", centre, 1)
		if s.requires.has(&"sand"):
			return _paint_area(&"sand", centre, 1)
	var centre: Vector2i = sites[key]
	var missing: Array = w._director.missing_at(s, centre)
	missing = missing.filter(func(m) -> bool: return m["tag"] != &"level")
	if missing.is_empty():
		if not waiting_since.has(key):
			waiting_since[key] = sim
		var place: int = w._director.check_place(s, centre)["place"]
		if place != 0 and int(enlarged.get(key, 0)) > 0 and s.movement == 2 and _paint_area(&"water", centre, 2):
			return true
		if place != 0 and sim - float(waiting_since[key]) > ENLARGE_AFTER and int(enlarged.get(key, 0)) < 4:
			# Needs met at the centre, but the zone is too small: more of the same.
			enlarged[key] = int(enlarged.get(key, 0)) + 1
			waiting_since[key] = sim
			if s.movement == 2 and _paint_area(&"water", centre, 2):
				return true
			if s.requires.has(&"sand") and _paint_area(&"sand", centre, 2):
				return true
			for tag in s.requires:
				if _add_provider(StringName(tag), centre, true):
					return true
		return false
	waiting_since.erase(key)
	for m in missing:
		var tag: StringName = m["tag"]
		if tag == &"water":
			return _paint_area(&"water", centre, 1)
		if tag == &"sand":
			return _paint_area(&"sand", centre, 1)
		if _add_provider(tag, centre, false):
			return true
		if need_money:
			return false
	blocked[key] = true
	return false


## Puts the best object (or water) giving [param tag] near [param centre].
func _add_provider(tag: StringName, centre: Vector2i, far: bool) -> bool:
	if tag == &"moisture":
		return _paint_ring(centre)
	var options: Array = []
	for def in db.all_placeables():
		if def.category in [&"obstacle", &"special", &"landmark"] or def.unlock_level > gs.island_level:
			continue
		if float(def.eco_tags.get(tag, 0.0)) > 0.0:
			options.append(def)
	# Cheapest per unit of the tag first; the next one if it can't go there.
	options.sort_custom(func(a, b) -> bool:
		return (a.cost + 1.0) / float(a.eco_tags[tag]) < (b.cost + 1.0) / float(b.eco_tags[tag]))
	for def in options:
		if gs.wallet.amount(&"leaves") < def.cost:
			need_money = true
			return false
		if _place_near(def, centre, far):
			return true
	return false


func _place_near(def, centre: Vector2i, far: bool) -> bool:
	var r: int = maxi(1, def.eco_radius)
	var cells: Array = []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx == 0 and dy == 0:
				continue
			if dx * dx + dy * dy > (r + 0.5) * (r + 0.5):
				continue
			cells.append(centre + Vector2i(dx, dy))
	# Blocking things go to the edge so animals keep room in the middle.
	cells.sort_custom(func(a, b) -> bool:
		var da: int = a.distance_squared_to(centre)
		var db_: int = b.distance_squared_to(centre)
		return da > db_ if (def.blocks_movement or far) else da < db_)
	for cell in cells:
		if _in_other_site(cell, centre):
			continue
		if w.objects.check(def, cell, 0) == 0:
			return _place(def, cell)
	return false


func _place(def, cell: Vector2i) -> bool:
	var obj = PO.create(w.objects.next_uid(), def.id, cell, 0, 0)
	var command = CH.PlaceCommand.new(obj)
	command.leaves = -def.cost
	var before: int = gs.wallet.amount(&"leaves")
	if w._placement.history.run(command, w.objects) != 0:
		return false
	_earn("spent_building", before)
	gs.count(&"built")
	_spend("place", ACTION_COST["place"])
	return true


func _paint(brush_id: StringName, cell: Vector2i) -> bool:
	var brush = _brush(brush_id)
	if brush == null or brush.unlock_level > gs.island_level:
		return false
	if gs.wallet.amount(&"leaves") < brush.cost:
		need_money = true
		return false
	var before: int = gs.wallet.amount(&"leaves")
	var stroke = TS_SCRIPT.new(w.terrain, brush, gs.wallet)
	if stroke.paint(cell) != 0:
		return false
	_earn("spent_building", before)
	_spend("paint", ACTION_COST["paint"])
	return true


## Paints the next unpainted tile of a (2r+1)^2 square around [param centre].
func _paint_area(brush_id: StringName, centre: Vector2i, r: int) -> bool:
	var want: int = TerrainLayer.Type.WATER if brush_id == &"water" else TerrainLayer.Type.SAND
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell := centre + Vector2i(dx, dy)
			if w.terrain.type_at(cell) != want and _paint(brush_id, cell):
				return true
	return false


## Water two tiles from the centre: wet ground for the animals in the middle.
func _paint_ring(centre: Vector2i) -> bool:
	for off in [Vector2i(2, 0), Vector2i(2, 1), Vector2i(-2, 0), Vector2i(-2, 1), Vector2i(0, 2), Vector2i(1, 2)]:
		var cell: Vector2i = centre + off
		if w.terrain.type_at(cell) != TerrainLayer.Type.WATER and w.objects.uid_at(cell) == 0 and _paint(&"water", cell):
			return true
	return false


func _in_other_site(cell: Vector2i, own: Vector2i) -> bool:
	for k in sites:
		var c: Vector2i = sites[k]
		if c != own and absi(cell.x - c.x) <= 1 and absi(cell.y - c.y) <= 1:
			return true
	return false


## A free, all-land spot away from other sites, nearest to the start.
func _find_site() -> Vector2i:
	var best := Vector2i(-9999, -9999)
	var best_d := INF
	for t in w._director.land():
		if not _site_ok(t, false):
			continue
		var d: float = Vector2(t).distance_to(Vector2(start_tile))
		if d < best_d:
			best_d = d
			best = t
	return best


func _site_ok(t: Vector2i, allow_obstacles: bool) -> bool:
	for k in sites:
		var c: Vector2i = sites[k]
		if maxi(absi(t.x - c.x), absi(t.y - c.y)) < SITE_GAP:
			return false
	for dy in range(-SITE_RADIUS, SITE_RADIUS + 1):
		for dx in range(-SITE_RADIUS, SITE_RADIUS + 1):
			var c := t + Vector2i(dx, dy)
			if not w.state.is_land(c) or w.terrain.type_at(c) != TerrainLayer.Type.NONE:
				return false
			var uid: int = w.objects.uid_at(c)
			if uid != 0:
				if not allow_obstacles:
					return false
				var obj = w.objects.get_object(uid)
				var def = db.placeable(obj.id)
				if def == null or def.category != &"obstacle" or not gs.has_tool(def.tool):
					return false
	return true


## No free site: clear obstacles from the best spot, else open a plot.
func _make_room() -> bool:
	var best := Vector2i(-9999, -9999)
	var best_d := INF
	for t in w._director.land():
		if _site_ok(t, true):
			var d: float = Vector2(t).distance_to(Vector2(start_tile))
			if d < best_d:
				best_d = d
				best = t
	if best.x != -9999:
		for dy in range(-SITE_RADIUS, SITE_RADIUS + 1):
			for dx in range(-SITE_RADIUS, SITE_RADIUS + 1):
				var uid: int = w.objects.uid_at(best + Vector2i(dx, dy))
				if uid != 0:
					return _clear(w.objects.get_object(uid))
	if gs.wallet.amount(&"leaves") >= gs.plot_price():
		return _open_plot()
	need_money = true
	return false


# --- variety (Harmony from many kinds of things) ------------------------------

func _build_variety() -> bool:
	var placed := {}
	for obj in w.objects.objects():
		placed[obj.id] = int(placed.get(obj.id, 0)) + 1
	var options: Array = []
	for def in db.all_placeables():
		if def.category in [&"obstacle", &"special", &"landmark"] or def.unlock_level > gs.island_level:
			continue
		if int(placed.get(def.id, 0)) < VARIETY_COPIES:
			options.append(def)
	options.sort_custom(func(a, b) -> bool: return a.cost < b.cost)
	for def in options:
		if gs.wallet.amount(&"leaves") < def.cost:
			need_money = true
			return false
		if def.id == &"lily":
			continue   # goes on water; ponds get them for ducks
		var cell := _free_cell_for(def)
		if cell.x != -9999:
			return _place(def, cell)
	# Every kind of path once.
	for brush in [&"path_dirt", &"path_stone", &"path_wood"]:
		if not _has_terrain(brush):
			var cell := start_tile + Vector2i(0, 3)
			for i in 6:
				var c := cell + Vector2i(i - 3, 0)
				if w.objects.uid_at(c) == 0 and w.terrain.type_at(c) == TerrainLayer.Type.NONE and _paint(brush, c):
					return true
	return false


func _brush(id: StringName):
	for b in db.terrain_brushes():
		if b.id == id:
			return b
	return null


func _has_terrain(brush_id: StringName) -> bool:
	var brush = _brush(brush_id)
	if brush == null or brush.unlock_level > gs.island_level:
		return true
	var cells: Dictionary = w.terrain.cells()
	for c in cells:
		if cells[c] == brush.terrain_type:
			return true
	return false


func _free_cell_for(def) -> Vector2i:
	for r in range(2, 24):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var cell := start_tile + Vector2i(dx, dy)
				if _in_other_site(cell, Vector2i(-9999, -9999)):
					continue
				if w.objects.check(def, cell, 0) == 0:
					return cell
	return Vector2i(-9999, -9999)


# --- report -------------------------------------------------------------------

func _log_level() -> void:
	level_log.append({"level": gs.island_level, "t": sim, "active": active,
		"harmony": gs.harmony, "species": _species_count(),
		"leaves": gs.wallet.amount(&"leaves"), "objects": w.objects.objects().size()})
	print("LEVEL %d at %s (active %s) harmony %d species %d leaves %d diamonds %d" % [gs.island_level,
		_hms(sim), _hms(active), gs.harmony, _species_count(), gs.wallet.amount(&"leaves"),
		gs.wallet.amount(&"diamonds")])


func _species_count() -> int:
	var n := 0
	for s in db.all_creatures():
		if gs.is_discovered(s.id):
			n += 1
	return n


func _report() -> void:
	print("--- END at %s (active %s), level %d, harmony %d, species %d/%d" % [_hms(sim), _hms(active),
		gs.island_level, gs.harmony, _species_count(), db.all_creatures().size()])
	print("animals on the island: ", w._director.creatures().size())
	print("game playtime %.0f s vs bot clock %.0f s" % [w._playtime, sim])
	print("harmony parts: ", gs.harmony_parts)
	print("leaves now: ", gs.wallet.amount(&"leaves"), " stardust: ", gs.wallet.amount(&"stardust"), " diamonds: ", gs.wallet.amount(&"diamonds"))
	print("earned: ", earned)
	print("actions: ", counts)
	print("blocked: ", blocked.keys())
	var missing: Array = []
	for s in _undiscovered():
		missing.append(s.id)
	print("not found: ", missing)
	for s in _undiscovered():
		if sites.has(s.id):
			var c: Vector2i = sites[s.id]
			print("  ", s.id, " site ", c, " missing ", w._director.missing_at(s, c), " place ", w._director.check_place(s, c)["place"])


static func _hms(t: float) -> String:
	return "%d:%02d:%02d" % [int(t) / 3600, (int(t) / 60) % 60, int(t) % 60]


func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
