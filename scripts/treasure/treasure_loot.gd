class_name TreasureLoot
extends RefCounted
## What a dug-up chest holds. Pure functions so tests can roll it.
## Always leaves and a little stardust; one find from a weighted list;
## a small chance of a diamond. Grows with the island level.

const FINDS := [
	{"reward": &"old_coin", "weight": 40, "amount": 2},
	{"reward": &"amber", "weight": 25, "amount": 1},
	{"reward": &"golden_acorn", "weight": 12, "amount": 1},
	{"reward": &"star_shard", "weight": 3, "amount": 1, "min_level": 6},
]
const DIAMOND_CHANCE := 0.08


static func roll(rng: RandomNumberGenerator, level: int) -> Array[Dictionary]:
	var lvl := clampi(level, 1, 10)
	var out: Array[Dictionary] = [
		{"reward": &"leaves", "amount": 40 + 20 * lvl + rng.randi_range(0, 30)},
		{"reward": &"stardust", "amount": rng.randi_range(3, 6) + lvl / 2},
	]
	var options: Array = FINDS.filter(func(f: Dictionary) -> bool: return lvl >= int(f.get("min_level", 1)))
	var total := 0
	for f: Dictionary in options:
		total += int(f["weight"])
	var pick := rng.randi_range(1, total)
	for f: Dictionary in options:
		pick -= int(f["weight"])
		if pick <= 0:
			out.append({"reward": f["reward"], "amount": int(f["amount"])})
			break
	if rng.randf() < DIAMOND_CHANCE:
		out.append({"reward": &"diamonds", "amount": 1})
	return out
