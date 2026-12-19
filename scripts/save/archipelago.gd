class_name Archipelago
extends RefCounted
## Several islands in one save slot. The island being played lives at the
## top level of the save, exactly like a single-island save (so old saves
## just work); the others are packed under "archipelago":
##
##   {"current": 0, "islands": [{"meta": {...}, "data": {...}}, ...]}
##
## islands[current].data is empty (it is the top level). "meta" is what
## GameSession keeps per island (level, plot tokens, name); everything else
## in the session (wallet, bag, album, friendship...) is shared. Pure
## dictionary work: the island scene reloads with the result.

const MAX_ISLANDS := 5
## The best island must reach this level before another can be founded.
const FOUND_LEVEL := 6
## Leaves for the 2nd, 3rd, 4th and 5th island.
const FOUND_PRICES := [1500, 4000, 8000, 15000]
## Save keys that belong to one island.
const ISLAND_KEYS := ["island", "terrain", "objects", "player", "time", "playtime", "harvest", "weather", "region",
	"creatures", "lures", "traders", "treasure", "home_gifts", "summary"]


## The archipelago part of [param save], always well formed. A save from
## before the archipelago is one island.
static func of(save: Dictionary) -> Dictionary:
	var a: Variant = save.get("archipelago")
	var islands: Array = []
	var current := 0
	if a is Dictionary:
		var list: Variant = (a as Dictionary).get("islands")
		if list is Array:
			for e: Variant in list:
				if e is Dictionary:
					var meta: Variant = (e as Dictionary).get("meta", {})
					var data: Variant = (e as Dictionary).get("data", {})
					islands.append({"meta": meta if meta is Dictionary else {},
						"data": data if data is Dictionary else {}})
		var c: Variant = (a as Dictionary).get("current")
		if c is int or c is float:
			current = int(c)
	if islands.is_empty():
		islands.append({"meta": {}, "data": {}})
	current = clampi(current, 0, islands.size() - 1)
	return {"current": current, "islands": islands}


static func count(arch: Dictionary) -> int:
	return (arch["islands"] as Array).size()


## Leaves to found the next island, or -1 when the archipelago is full.
static func found_price(arch: Dictionary) -> int:
	var n := count(arch)
	if n >= MAX_ISLANDS:
		return -1
	return int(FOUND_PRICES[mini(n - 1, FOUND_PRICES.size() - 1)])


## Islands that reached [param top] level ([param current_level] is the
## live level of the island being played).
static func stars(arch: Dictionary, current_level: int, top: int) -> int:
	var n := 0
	var islands: Array = arch["islands"]
	for i in islands.size():
		var lvl := current_level if i == int(arch["current"]) else int((islands[i]["meta"] as Dictionary).get("level", 1))
		if lvl >= top:
			n += 1
	return n


## A new save where island [param target] is the one being played. The
## current island is packed away with [param current_meta].
static func travel(save: Dictionary, target: int, current_meta: Dictionary) -> Dictionary:
	var arch := of(save)
	var islands: Array = arch["islands"]
	var cur := int(arch["current"])
	if target < 0 or target >= islands.size() or target == cur:
		return save
	var packed := {}
	for k: String in ISLAND_KEYS:
		if save.has(k):
			packed[k] = save[k]
	islands[cur] = {"meta": current_meta.duplicate(), "data": packed}
	var dest: Dictionary = islands[target]
	var out: Dictionary = (dest["data"] as Dictionary).duplicate()
	# Everything shared travels along; the player keeps today's look.
	for k: String in save:
		if not ISLAND_KEYS.has(k) and k != "archipelago":
			out[k] = save[k]
	var player: Dictionary = (out.get("player", {}) as Dictionary).duplicate()
	var look: Variant = (save.get("player", {}) as Dictionary).get("appearance")
	if look != null:
		player["appearance"] = look
	out["player"] = player
	out["island_meta"] = (dest["meta"] as Dictionary).duplicate()
	islands[target] = {"meta": {}, "data": {}}
	out["archipelago"] = {"current": target, "islands": islands}
	return out


## Adds a new, empty island named [param name] and travels to it. It is
## built on load (a save with a session but no "island" is a new island).
static func found(save: Dictionary, name: String, current_meta: Dictionary) -> Dictionary:
	var arch := of(save)
	(arch["islands"] as Array).append({"meta": {"level": 1, "plot_tokens": 1, "name": name},
		"data": {"founded": true}})
	var with := save.duplicate()
	with["archipelago"] = arch
	return travel(with, count(arch) - 1, current_meta)


## Name and level of every island, for the archipelago window.
static func summaries(arch: Dictionary, current_meta: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var islands: Array = arch["islands"]
	for i in islands.size():
		var meta: Dictionary = current_meta if i == int(arch["current"]) else islands[i]["meta"]
		out.append({"name": str(meta.get("name", "")), "level": int(meta.get("level", 1)),
			"current": i == int(arch["current"])})
	return out
