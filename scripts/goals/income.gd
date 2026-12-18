class_name Income
extends RefCounted
## Passive income: the island earns leaves on its own, more with Harmony and
## level. While the game is closed it keeps earning for up to OFFLINE_CAP.
## The game is offline-only, so there is no true clock: a clock turned back
## gives nothing (and resets the mark), a clock turned forward gives at most
## OFFLINE_CAP worth of income.

const OFFLINE_CAP := 4.0 * 3600.0
## Shorter breaks are not worth a "welcome back" window.
const OFFLINE_MIN := 60.0
const BASE_PER_HOUR := 30.0
const PER_HARMONY := 0.6
const PER_LEVEL := 10.0
## Items gathered while away: one roll per this many seconds.
const GIFT_EVERY := 3600.0
const GIFTS: Array[StringName] = [&"petals", &"acorn", &"fiber", &"berries", &"pinecone"]


static func rate_per_hour(harmony: int, level: int) -> int:
	return int(BASE_PER_HOUR + maxi(0, harmony) * PER_HARMONY + maxi(1, level) * PER_LEVEL)


## Seconds of offline income since [param seen]: -1 if the clock went back,
## 0 for a short break, else up to OFFLINE_CAP.
static func offline_seconds(seen: float, now: float) -> float:
	if seen <= 0.0:
		return 0.0
	var away := now - seen
	if away < 0.0:
		return -1.0
	if away < OFFLINE_MIN:
		return 0.0
	return minf(away, OFFLINE_CAP)


## What the island gathered in [param seconds]: leaves plus an item gift per
## full hour (from items [param can_gift] allows).
static func offline_rewards(seconds: float, rate: int, rng: RandomNumberGenerator, can_gift: Callable) -> Array:
	var result: Array = []
	var leaves := floori(rate * seconds / 3600.0)
	if leaves > 0:
		result.append({"reward": &"leaves", "amount": leaves})
	var pool: Array[StringName] = []
	for id in GIFTS:
		if not can_gift.is_valid() or bool(can_gift.call(id)):
			pool.append(id)
	var gifts := {}
	if not pool.is_empty():
		for i in floori(seconds / GIFT_EVERY):
			var id: StringName = pool[rng.randi_range(0, pool.size() - 1)]
			gifts[id] = int(gifts.get(id, 0)) + rng.randi_range(2, 4)
	for id: StringName in gifts:
		result.append({"reward": id, "amount": gifts[id]})
	return result
