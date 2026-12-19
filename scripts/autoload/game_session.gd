extends Node
## State of the running game that isn't the island itself: the wallet and the
## bag (later: album, Harmony, quests...). Data only, no nodes. Saved with the
## island through IslandSave. Its signals stay valid across new games and
## loads, so the HUD connects once.

signal wallet_changed(currency: StringName, amount: int, delta: int)
signal inventory_changed()
## Rewards were granted: list of {"reward", "amount"} that went in, and
## {"reward", "amount", "leaves"} that didn't fit and were sold instead.
signal rewards_granted(granted: Array, auto_sold: Array)
## Album / creature box / revealed recipes changed.
signal collection_changed()
## Harmony, level or plot tokens changed.
signal progress_changed()
## The island reached [param level] (rewards already granted).
signal level_reached(level: LevelData)
## A counter in [member stats] went up.
signal stats_changed(key: StringName)
## An achievement was earned (its rewards are already granted).
signal achievement_earned(a: AchievementData)
## A species reached a new friendship level (2..5); its gift was granted.
signal friend_level_up(species_id: StringName, level: int, rewards: Array)

const START_LEAVES := 200
## A bulb reveals one species' exact conditions in the album.
const BULB_PRICE := {&"diamonds": 2}
## Leaves for a plot bought without a token: base + step per plot bought.
const PLOT_PRICE_BASE := 300
const PLOT_PRICE_STEP := 200

var wallet: Wallet
var inventory: Inventory
## Species seen at least once (id -> true).
var discovered: Dictionary = {}
## Friendship points per species (id -> int).
var friendship: Dictionary = {}
## Rare colourings met at least once (species id -> true).
var rare_found: Dictionary = {}
## Species whose conditions were revealed with a bulb (id -> true).
var revealed: Dictionary = {}
## Animals waiting in the bag: species id -> [normal count, rare count].
var boxed: Dictionary = {}
## Island level reached (never goes down).
var island_level := 1
## Highest level any island of the archipelago has reached: what is open in
## the catalog, which tools and animals there are (shared by all islands).
## The real date (YYYY-MM-DD) the last holiday gift was given.
## Secret combinations found so far (id -> true). Shared by all islands.
var combos_found: Dictionary = {}
## Letters of the sky-keeper's story found in bottles (0..LETTERS).
const LETTERS := 10
var letters := 0
## Far sky regions this save has flown to (id -> true).
var regions_visited: Dictionary = {}
var holiday_gift_day := ""
var best_level := 1
## Islands of the archipelago that reached the top level: +10% income each.
var archipelago_stars := 0
## Free plot unlocks earned with levels and not used yet.
var plot_tokens := 0
## Plots bought for leaves (raises the next price).
var plots_bought := 0
## Last computed Harmony and its breakdown (not saved: recomputed).
var harmony := 0
var harmony_parts: Dictionary = {}
## Counters for quests and achievements: StringName -> int.
var stats: Dictionary = {}
var quests := QuestBoard.new()
var achievements := Achievements.new()
## Wall clock (unix seconds). Tests replace it.
var clock: Callable
## Unix time the island was last seen (saved), for offline income.
var seen := 0.0
## Offline income found on load, waiting for the island to hand it out.
var offline_pending := 0.0
## Traders who have visited this island at least once: StringName -> true.
var traders_met: Dictionary = {}
## The island's name from the character editor.
var island_name := ""
## The spirit's first lessons. Old saves (made before it existed) skip it.
var tutorial := Tutorial.new()
## Fish caught so far: item id -> how many (the album's Fish page).
var fish_caught: Dictionary = {}


func _ready() -> void:
	quests.stat = stat
	quests.level = func() -> int: return island_level
	quests.item_lookup = Database.item
	quests.templates = Database.quests()
	achievements.list = Database.achievements()
	stats_changed.connect(func(_k: StringName) -> void: check_achievements())
	Events.obstacle_cleared.connect(func(_id: StringName, _c: Vector2i) -> void: count(&"cleared"))
	collection_changed.connect(check_achievements)
	progress_changed.connect(check_achievements)
	new_game()


## Fresh wallet and bag for a new island.
func new_game() -> void:
	holiday_gift_day = ""
	regions_visited = {}
	letters = 0
	combos_found = {}
	var w := Wallet.new()
	w.add(&"leaves", START_LEAVES)
	discovered = {}
	friendship = {}
	rare_found = {}
	revealed = {}
	boxed = {}
	island_level = 1
	best_level = 1
	archipelago_stars = 0
	plot_tokens = 0
	plots_bought = 0
	harmony = 0
	harmony_parts = {}
	stats = {}
	traders_met = {}
	fish_caught = {}
	island_name = ""
	tutorial = Tutorial.new()
	achievements.earned.clear()
	seen = now()
	offline_pending = 0.0
	_set_state(w, Inventory.new(Database.item))
	quests.slots.assign([{}, {}, {}])
	quests.refresh(now())


func load_dict(data: Dictionary) -> void:
	var w: Variant = data.get("wallet")
	var inv: Variant = data.get("inventory")
	discovered = {}
	friendship = {}
	island_level = clampi(_int_of(data.get("level"), 1), 1, maxi(1, Database.max_level()))
	best_level = clampi(_int_of(data.get("best_level"), island_level), island_level, maxi(1, Database.max_level()))
	holiday_gift_day = str(data.get("holiday_gift", ""))
	letters = clampi(_int_of(data.get("letters"), 0), 0, LETTERS)
	regions_visited = {}
	var rl: Variant = data.get("regions", [])
	if rl is Array:
		for r: Variant in rl:
			regions_visited[StringName(str(r))] = true
	combos_found = {}
	var combo_list: Variant = data.get("combos", [])
	if combo_list is Array:
		for c: Variant in combo_list:
			if Combos.ids().has(StringName(str(c))):
				combos_found[StringName(str(c))] = true
	plot_tokens = clampi(_int_of(data.get("plot_tokens"), 0), 0, 99)
	plots_bought = clampi(_int_of(data.get("plots_bought"), 0), 0, 99)
	harmony = 0
	harmony_parts = {}
	rare_found = _species_set(data.get("rare_found", []))
	revealed = _species_set(data.get("revealed", []))
	boxed = {}
	var bx: Variant = data.get("boxed", {})
	if bx is Dictionary:
		for id: Variant in bx:
			var v: Variant = bx[id]
			if id is String and v is Array and v.size() == 2 and Database.creature(StringName(id)) != null:
				var n := clampi(int(v[0]) if (v[0] is int or v[0] is float) else 0, 0, 999)
				var r := clampi(int(v[1]) if (v[1] is int or v[1] is float) else 0, 0, 999)
				if n + r > 0:
					boxed[StringName(id)] = [n, r]
	var disc: Variant = data.get("discovered", [])
	if disc is Array:
		for id: Variant in disc:
			if id is String and Database.creature(StringName(id)) != null:
				discovered[StringName(id)] = true
	var fr: Variant = data.get("friendship", {})
	if fr is Dictionary:
		for id: Variant in fr:
			var v: Variant = fr[id]
			if id is String and (v is int or v is float) and Database.creature(StringName(id)) != null:
				friendship[StringName(id)] = maxi(0, int(v))
	stats = {}
	var st: Variant = data.get("stats", {})
	if st is Dictionary:
		for k: Variant in st:
			var v: Variant = st[k]
			if k is String and (v is int or v is float):
				stats[StringName(k)] = clampi(int(v), 0, 100000000)
	var nm: Variant = data.get("island_name", "")
	island_name = (nm as String).strip_edges().left(CharacterEditor.NAME_MAX) if nm is String else ""
	var tut: Variant = data.get("tutorial")
	if tut is Dictionary:
		tutorial = Tutorial.from_dict(tut)
	else:
		# Saved before the spirit existed: that player already knows the ropes.
		tutorial = Tutorial.new()
		tutorial.finished = true
	traders_met = {}
	var met: Variant = data.get("traders_met", [])
	if met is Array:
		for id: Variant in met:
			if id is String and Database.trader(StringName(id)) != null:
				traders_met[StringName(id)] = true
	fish_caught = {}
	var fc: Variant = data.get("fish_caught", {})
	if fc is Dictionary:
		for id: Variant in fc:
			var v: Variant = fc[id]
			if id is String and (v is int or v is float) and Database.fish(StringName(id)) != null:
				fish_caught[StringName(id)] = clampi(int(v), 0, 1000000)
	achievements.load_array(data.get("achievements", []))
	_set_state(Wallet.from_dict(w if w is Dictionary else {}),
		Inventory.from_dict(inv if inv is Dictionary else {}, Database.item))
	var q: Variant = data.get("quests", {})
	quests.load_dict(q if q is Dictionary else {})
	var sn: Variant = data.get("seen", 0.0)
	var saved_seen := float(sn) if (sn is float or sn is int) else 0.0
	offline_pending = Income.offline_seconds(saved_seen, now())
	seen = now()
	quests.update(now())


func to_dict() -> Dictionary:
	var disc: Array = []
	for id: StringName in discovered:
		disc.append(String(id))
	disc.sort()
	var fr := {}
	for id: StringName in friendship:
		fr[String(id)] = friendship[id]
	var bx := {}
	for id: StringName in boxed:
		bx[String(id)] = (boxed[id] as Array).duplicate()
	return {"wallet": wallet.to_dict(), "inventory": inventory.to_dict(),
		"discovered": disc, "friendship": fr, "rare_found": _sorted_ids(rare_found),
		"revealed": _sorted_ids(revealed), "boxed": bx, "level": island_level, "best_level": best_level, "holiday_gift": holiday_gift_day, "combos": _sorted_ids(combos_found), "letters": letters, "regions": _sorted_ids(regions_visited),
		"plot_tokens": plot_tokens, "plots_bought": plots_bought,
		"stats": _stats_out(), "achievements": achievements.to_array(),
		"quests": quests.to_dict(), "seen": now(), "traders_met": _sorted_ids(traders_met),
		"island_name": island_name, "tutorial": tutorial.to_dict(), "fish_caught": _fish_out()}


func _fish_out() -> Dictionary:
	var out := {}
	for id: StringName in fish_caught:
		out[String(id)] = fish_caught[id]
	return out


## Notes a catch for the album. Returns true the first time this kind is
## landed. Junk (a soggy branch) counts as a catch but has no album entry.
func record_catch(item_id: StringName) -> bool:
	count(&"fish")
	var f := Database.fish(item_id)
	if f == null or f.junk:
		return false
	var first := not fish_caught.has(item_id)
	fish_caught[item_id] = int(fish_caught.get(item_id, 0)) + 1
	if first:
		collection_changed.emit()
		check_achievements()
	return first


func _stats_out() -> Dictionary:
	var out := {}
	for k: StringName in stats:
		out[String(k)] = stats[k]
	return out


func now() -> float:
	return float(clock.call()) if clock.is_valid() else Time.get_unix_time_from_system()


## Adds [param n] to a counter (cleared, harvested, petted, built, ...).
func count(key: StringName, n: int = 1) -> void:
	if n <= 0:
		return
	stats[key] = int(stats.get(key, 0)) + n
	stats_changed.emit(key)


## A counter, or a value derived from the island's state.
func stat(key: StringName) -> int:
	match key:
		&"species":
			return discovered.size()
		&"rares":
			return rare_found.size()
		&"level":
			return island_level
		&"traders":
			return traders_met.size()
		&"fish_kinds":
			return fish_caught.size()
		&"stars":
			return archipelago_stars
		&"legendaries":
			var n := 0
			for id: StringName in discovered:
				var s := Database.creature(id)
				if s and s.legendary:
					n += 1
			return n
		&"biomes":
			var b: Variant = harmony_parts.get("biome_list", [])
			return (b as Array).size() if b is Array else 0
	return int(stats.get(key, 0))


## Grants every achievement the stats now reach.
func check_achievements() -> void:
	for a in achievements.check(stat):
		grant(a.rewards())
		achievement_earned.emit(a)


## Hands in order [param i]; returns its rewards ([] if it wasn't ready).
func complete_quest(i: int) -> Array:
	var rare: bool = quests.slots[i].get("rare", false) if i >= 0 and i < quests.slots.size() else false
	var rewards := quests.complete(i)
	if rewards.is_empty():
		return []
	grant(rewards)
	count(&"quests_done")
	if rare:
		count(&"rare_quests_done")
	return rewards


## A trader came by (for achievements).
func meet_trader(id: StringName) -> void:
	if not traders_met.has(id):
		traders_met[id] = true
		check_achievements()


## Can the character wear [param hat] (an item granting it is in the bag)?
func owns_hat(hat: String) -> bool:
	for item in Database.all_items():
		if String(item.hat) == hat and inventory.count(item.id) > 0:
			return true
	return false


## Buys [param count] x [param item] for [param price] ({currency: amount}).
## False if it doesn't fit the bag or is too expensive; nothing changes then.
func buy_from_trader(item: StringName, price: Dictionary) -> bool:
	if inventory.space_for(item) < 1 or not wallet.spend(price):
		return false
	inventory.add(item, 1)
	if Database.item(item) and Database.item(item).rarity == ItemData.Rarity.SECRET:
		count(&"secret_items")
	count(&"bought")
	return true


func replace_quest(i: int) -> bool:
	return quests.replace(i, func(price: int) -> bool: return wallet.spend({&"leaves": price}))


## Grants the offline income found on load. Returns {"seconds", "rewards"},
## or {} when there was none (short break, new game, clock turned back).
func collect_offline(rng: RandomNumberGenerator) -> Dictionary:
	var secs := offline_pending
	offline_pending = 0.0
	if secs <= 0.0:
		return {}
	var rate := Income.rate_per_hour(harmony, island_level) * income_bonus()
	var rewards := Income.offline_rewards(secs, rate, rng, func(id: StringName) -> bool:
		return id != &"berries" or island_level >= 2)
	grant(rewards)
	count(&"returns")
	return {"seconds": secs, "rewards": rewards}


func is_discovered(species_id: StringName) -> bool:
	return discovered.has(species_id)


func discover(species_id: StringName) -> void:
	discovered[species_id] = true
	check_achievements()


# --- progression -------------------------------------------------------------

func level_data() -> LevelData:
	return Database.level(island_level)


func max_objects() -> int:
	var l := level_data()
	return l.max_objects if l else ObjectLayer.DEFAULT_MAX_OBJECTS


## Harmony needed for the next level, or -1 at the top.
func next_level_harmony() -> int:
	var next := Database.level(island_level + 1)
	return next.harmony if next else -1


## Level that opens catalog items, tools, animals and traders: the best
## island of the archipelago (a new island keeps everything already found).
func unlock_level() -> int:
	return maxi(island_level, best_level)


## Passive income multiplier from archipelago stars.
## Takes the next letter of the story out of a bottle: its number (1..),
## or 0 when all have been read.
func next_letter() -> int:
	if letters >= LETTERS:
		return 0
	letters += 1
	count(&"letters")
	return letters


func visit_region(id: StringName) -> void:
	if id == &"" or regions_visited.has(id):
		return
	regions_visited[id] = true
	stats[&"regions"] = regions_visited.size()
	check_achievements()


## Records a newly made secret combination and pays its reward.
func find_combo(id: StringName) -> void:
	if combos_found.has(id):
		return
	combos_found[id] = true
	count(&"combos")
	var c := Combos.get_combo(id)
	var rewards: Array = c.get("reward", [])
	if not rewards.is_empty():
		grant(rewards)


func income_bonus() -> float:
	return 1.0 + 0.1 * archipelago_stars


## What belongs to this island alone (the rest of the session is shared).
func island_meta() -> Dictionary:
	return {"level": island_level, "plot_tokens": plot_tokens, "plots_bought": plots_bought,
		"name": island_name}


func apply_island_meta(meta: Dictionary) -> void:
	island_level = clampi(_int_of(meta.get("level"), 1), 1, maxi(1, Database.max_level()))
	best_level = maxi(best_level, island_level)
	plot_tokens = clampi(_int_of(meta.get("plot_tokens"), 0), 0, 99)
	plots_bought = clampi(_int_of(meta.get("plots_bought"), 0), 0, 99)
	var n: Variant = meta.get("name")
	island_name = n if n is String else ""
	harmony = 0
	harmony_parts = {}
	progress_changed.emit()


## Whether a catalog object or brush (anything with unlock_level) is open.
func is_unlocked(def: Resource) -> bool:
	var need: Variant = def.get(&"unlock_level")
	if def.has_method(&"in_season") and not def.call(&"in_season"):
		return false
	return need == null or int(need) <= unlock_level()


## Tools come with levels (axe, pickaxe).
func has_tool(tool: StringName) -> bool:
	if tool == &"":
		return true
	return level_of_tool(tool) <= unlock_level()


## Level that grants [param tool] (99 if none does).
func level_of_tool(tool: StringName) -> int:
	for l in Database.levels():
		if l.tool == tool:
			return l.level
	return 99


## New Harmony value: reaches every level it is enough for, granting their
## rewards and plot tokens. Returns the levels reached (often empty).
func apply_harmony(value: int, parts: Dictionary = {}) -> Array[LevelData]:
	harmony = maxi(0, value)
	harmony_parts = parts
	var reached: Array[LevelData] = []
	var next := Database.level(island_level + 1)
	while next and harmony >= next.harmony:
		island_level = next.level
		plot_tokens += next.plot_tokens
		grant(next.rewards())
		reached.append(next)
		next = Database.level(island_level + 1)
	best_level = maxi(best_level, island_level)
	for l in reached:
		level_reached.emit(l)
	progress_changed.emit()
	return reached


func plot_price() -> int:
	return PLOT_PRICE_BASE + PLOT_PRICE_STEP * plots_bought


## Pays for one plot: a token if there is one, else leaves. Returns &"token",
## &"leaves" or &"" (can't pay).
func pay_for_plot() -> StringName:
	if plot_tokens > 0:
		plot_tokens -= 1
		progress_changed.emit()
		return &"token"
	if wallet.spend({&"leaves": plot_price()}):
		plots_bought += 1
		progress_changed.emit()
		return &"leaves"
	return &""


static func _int_of(v: Variant, fallback: int) -> int:
	return int(v) if v is int or v is float else fallback


## Whether the album may show this species' exact conditions.
func knows_recipe(species_id: StringName) -> bool:
	return discovered.has(species_id) or revealed.has(species_id)


## Spends a bulb on [param species_id]. False if already known or no diamonds.
func reveal(species_id: StringName) -> bool:
	if knows_recipe(species_id) or not wallet.spend(BULB_PRICE):
		return false
	revealed[species_id] = true
	collection_changed.emit()
	count(&"bulbs")
	return true


## First meeting with a rare colouring? Marks it found and returns true once.
func find_rare(species_id: StringName) -> bool:
	if rare_found.has(species_id):
		return false
	rare_found[species_id] = true
	collection_changed.emit()
	return true


## An animal whose home disappeared goes into the bag.
func box(species_id: StringName, rare: bool) -> void:
	var entry: Array = boxed.get(species_id, [0, 0])
	entry[1 if rare else 0] = int(entry[1 if rare else 0]) + 1
	boxed[species_id] = entry
	collection_changed.emit()


func boxed_count(species_id: StringName, rare: bool) -> int:
	var entry: Array = boxed.get(species_id, [0, 0])
	return int(entry[1 if rare else 0])


## Takes one animal out of the bag. False if there is none of that kind.
func unbox(species_id: StringName, rare: bool) -> bool:
	if boxed_count(species_id, rare) <= 0:
		return false
	var entry: Array = boxed[species_id]
	entry[1 if rare else 0] = int(entry[1 if rare else 0]) - 1
	if int(entry[0]) + int(entry[1]) == 0:
		boxed.erase(species_id)
	collection_changed.emit()
	count(&"released")
	return true


## Buys [param count] of an item for leaves into the bag. False if it is not
## for sale, too expensive or doesn't fit.
func buy(item_id: StringName, count: int = 1) -> bool:
	var item := Database.item(item_id)
	if item == null or item.buy_price <= 0 or count <= 0:
		return false
	if inventory.space_for(item_id) < count:
		return false
	if not wallet.spend({&"leaves": item.buy_price * count}):
		return false
	inventory.add(item_id, count)
	return true


## Friendship points needed for levels 1..5.
const FRIEND_STEPS := [0, 5, 15, 30, 55]
## Gifts for reaching each level (granted once per species).
const FRIEND_REWARDS := {
	2: [{"reward": &"leaves", "amount": 25}],
	3: [{"reward": &"stardust", "amount": 8}],
	4: [{"reward": &"leaves", "amount": 60}, {"reward": &"old_coin", "amount": 1}],
	5: [{"reward": &"diamonds", "amount": 1}, {"reward": &"stardust", "amount": 15}],
}
const NAME_LEVEL := 3
const MAX_FRIEND_LEVEL := 5


## Level 1..5 for [param points].
static func friend_level_of(points: int) -> int:
	var lvl := 1
	for i in FRIEND_STEPS.size():
		if points >= int(FRIEND_STEPS[i]):
			lvl = i + 1
	return lvl


func friend_level(species_id: StringName) -> int:
	return friend_level_of(int(friendship.get(species_id, 0)))


## Points still needed for the next level (0 at the top).
func friend_points_to_next(species_id: StringName) -> int:
	var lvl := friend_level(species_id)
	if lvl >= MAX_FRIEND_LEVEL:
		return 0
	return int(FRIEND_STEPS[lvl]) - int(friendship.get(species_id, 0))


## Adds points; every level crossed grants its gift and is announced.
func add_friendship(species_id: StringName, points: int) -> int:
	var before := friend_level(species_id)
	friendship[species_id] = int(friendship.get(species_id, 0)) + points
	var after := friend_level(species_id)
	for lvl in range(before + 1, after + 1):
		var rewards: Array = FRIEND_REWARDS.get(lvl, [])
		grant(rewards)
		if lvl == NAME_LEVEL:
			count(&"friends_3")
		if lvl == MAX_FRIEND_LEVEL:
			count(&"best_friends")
		friend_level_up.emit(species_id, lvl, rewards)
	return friendship[species_id]


## Puts rewards ([{"reward", "amount"}]) into the wallet or the bag. Items that
## don't fit are sold on the spot, so nothing is ever lost.
func grant(rewards: Array) -> void:
	var granted: Array = []
	var auto_sold: Array = []
	for r: Dictionary in rewards:
		var id: StringName = r["reward"]
		var amount := int(r["amount"])
		if amount <= 0:
			continue
		if Wallet.is_currency(id):
			wallet.add(id, amount)
			granted.append({"reward": id, "amount": amount})
			continue
		var item := Database.item(id)
		if item == null:
			push_warning("GameSession: unknown reward '%s'" % id)
			continue
		var left := inventory.add(id, amount)
		if item.rarity == ItemData.Rarity.SECRET:
			count(&"secret_items", amount)
		if left < amount:
			granted.append({"reward": id, "amount": amount - left})
		if left > 0:
			var leaves := left * item.sell_price
			wallet.add(&"leaves", leaves)
			auto_sold.append({"reward": id, "amount": left, "leaves": leaves})
	rewards_granted.emit(granted, auto_sold)
	if not auto_sold.is_empty():
		count(&"bag_overflow")


## Sells [param amount] from bag slot [param i]. Returns leaves earned (0 = no sale).
func sell_from_slot(i: int, amount: int) -> int:
	var s: Variant = inventory.slot(i)
	if s == null:
		return 0
	var item := Database.item(s["id"])
	if item == null or item.sell_price <= 0:
		return 0
	amount = mini(amount, int(s["count"]))
	if not inventory.remove_from_slot(i, amount):
		return 0
	var leaves := amount * item.sell_price
	wallet.add(&"leaves", leaves)
	count(&"items_sold", amount)
	return leaves


## Buys the next bag upgrade. False when maxed out or too expensive.
func buy_bag_upgrade() -> bool:
	var price := inventory.next_upgrade_price()
	if price.is_empty() or not wallet.spend(price):
		return false
	return inventory.expand()


static func _species_set(value: Variant) -> Dictionary:
	var result := {}
	if value is Array:
		for id: Variant in value:
			if id is String and Database.creature(StringName(id)) != null:
				result[StringName(id)] = true
	return result


static func _sorted_ids(id_set: Dictionary) -> Array:
	var ids: Array = []
	for id: StringName in id_set:
		ids.append(String(id))
	ids.sort()
	return ids


func _set_state(w: Wallet, inv: Inventory) -> void:
	wallet = w
	inventory = inv
	quests.inventory = inv
	wallet.changed.connect(func(c: StringName, a: int, d: int) -> void: wallet_changed.emit(c, a, d))
	inventory.changed.connect(func() -> void: inventory_changed.emit())
	for c in Wallet.CURRENCIES:
		wallet_changed.emit(c, wallet.amount(c), 0)
	inventory_changed.emit()
	collection_changed.emit()
	progress_changed.emit()
