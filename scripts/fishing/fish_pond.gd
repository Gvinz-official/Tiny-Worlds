class_name FishPond
extends RefCounted
## Pure rules of fishing: how big a pond is, which fish can bite at a spot,
## which one does, and how hard it is to land. No nodes: tested directly.

const MAX_POND := 64
## The timing bar: zone width (fraction of the bar) and needle speed
## (bar widths per second) for difficulty 0 and 1.
const ZONE_EASY := 0.42
const ZONE_HARD := 0.12
const SPEED_EASY := 0.7
const SPEED_HARD := 1.9


## Water tiles connected to [param cell] (4-way), up to MAX_POND.
static func pond_size(is_water: Callable, cell: Vector2i) -> int:
	if not bool(is_water.call(cell)):
		return 0
	var seen := {cell: true}
	var todo: Array[Vector2i] = [cell]
	while not todo.is_empty() and seen.size() < MAX_POND:
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if not seen.has(n) and bool(is_water.call(n)):
				seen[n] = true
				todo.append(n)
	return seen.size()


## The fish that can bite here. [param near] is tag -> value around the spot.
static func candidates(all: Array, pond: int, night: bool, near: Callable, level: int) -> Array[FishData]:
	var out: Array[FishData] = []
	for f: FishData in all:
		if pond < f.min_pond or level < f.min_level:
			continue
		if f.when == FishData.When.DAY and night or f.when == FishData.When.NIGHT and not night:
			continue
		if f.near_tag != &"" and float(near.call(f.near_tag)) < f.near_amount - 0.001:
			continue
		out.append(f)
	return out


static func roll(rng: RandomNumberGenerator, options: Array[FishData]) -> FishData:
	var total := 0
	for f in options:
		total += f.weight
	if total <= 0:
		return null
	var pick := rng.randi_range(1, total)
	for f in options:
		pick -= f.weight
		if pick <= 0:
			return f
	return options.back()


static func zone_width(difficulty: float) -> float:
	return lerpf(ZONE_EASY, ZONE_HARD, clampf(difficulty, 0.0, 1.0))


static func needle_speed(difficulty: float) -> float:
	return lerpf(SPEED_EASY, SPEED_HARD, clampf(difficulty, 0.0, 1.0))


## Needle position 0..1 after [param t] seconds (ping-pong).
static func needle_at(t: float, speed: float) -> float:
	var x := fmod(t * speed, 2.0)
	return x if x <= 1.0 else 2.0 - x


## True when the needle is inside the zone centred at [param centre].
static func in_zone(needle: float, centre: float, width: float) -> bool:
	return absf(needle - centre) <= width * 0.5
