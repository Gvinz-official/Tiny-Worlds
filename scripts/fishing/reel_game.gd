class_name ReelGame
extends RefCounted
## The reeling minigame, as pure logic (FishingController draws it).
## A fish darts along a bar; the player holds a key to push a catch zone
## right, and it sinks back left when released. While the fish is inside
## the zone the catch meter fills, otherwise it drains. Full = caught,
## empty = it swims off. Never losing ground makes a perfect catch.
## Sometimes a sparkling chest drifts in: keep the zone on it as well for
## a bonus. All positions are 0..1 along the bar.

enum Result { GOING, CAUGHT, ESCAPED }

const PUSH := 3.2            # zone acceleration while held, bars / s²
const SINK := 2.6            # pull back to the left when released
const MAX_SPEED := 1.4
const BOUNCE := 0.35
const FILL := 0.17           # meter per second with the fish in the zone
const DRAIN := 0.15          # meter per second without (plus difficulty)
const START := 0.3
const BONUS_CHANCE := 0.3
const BONUS_LIFE := 6.0
const BONUS_FILL := 0.55

var difficulty := 0.0
var zone := 0.5              # centre of the catch zone
var zone_vel := 0.0
var width := 0.3
var fish := 0.5
var meter := START
var perfect := true
var bonus := -1.0            # position of the chest, < 0 = none
var bonus_meter := 0.0
var bonus_got := false
var rng: RandomNumberGenerator

var _target := 0.5
var _retarget := 0.0
var _bonus_in := -1.0        # seconds until the chest appears
var _bonus_left := 0.0


func _init(fish_difficulty: float, random: RandomNumberGenerator) -> void:
	difficulty = clampf(fish_difficulty, 0.0, 1.0)
	rng = random
	width = lerpf(0.42, 0.22, difficulty)
	zone = width * 0.5
	fish = rng.randf_range(0.3, 0.8)
	_target = fish
	if rng.randf() < BONUS_CHANCE:
		_bonus_in = rng.randf_range(1.0, 3.0)


func fish_speed() -> float:
	return lerpf(0.22, 0.85, difficulty)


func in_zone(x: float) -> bool:
	return absf(x - zone) <= width * 0.5


func step(delta: float, holding: bool) -> Result:
	_move_zone(delta, holding)
	_move_fish(delta)
	_tick_bonus(delta)
	if in_zone(fish):
		meter += FILL * delta
	else:
		meter -= (DRAIN + difficulty * 0.10) * delta
		perfect = false
	meter = clampf(meter, 0.0, 1.0)
	if meter >= 1.0:
		return Result.CAUGHT
	if meter <= 0.0:
		return Result.ESCAPED
	return Result.GOING


func _move_zone(delta: float, holding: bool) -> void:
	zone_vel += (PUSH if holding else -SINK) * delta
	zone_vel = clampf(zone_vel, -MAX_SPEED, MAX_SPEED)
	zone += zone_vel * delta
	var half := width * 0.5
	if zone < half:
		zone = half
		zone_vel = -zone_vel * BOUNCE
	elif zone > 1.0 - half:
		zone = 1.0 - half
		zone_vel = -zone_vel * BOUNCE


func _move_fish(delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0:
		# calm fish wander, hard ones dart across the bar
		var reach := lerpf(0.25, 0.8, difficulty)
		_target = clampf(fish + rng.randf_range(-reach, reach), 0.04, 0.96)
		_retarget = rng.randf_range(lerpf(1.2, 0.4, difficulty), lerpf(2.2, 1.0, difficulty))
	fish = move_toward(fish, _target, fish_speed() * delta)


func _tick_bonus(delta: float) -> void:
	if _bonus_in > 0.0:
		_bonus_in -= delta
		if _bonus_in <= 0.0:
			bonus = rng.randf_range(0.1, 0.9)
			_bonus_left = BONUS_LIFE
		return
	if bonus < 0.0:
		return
	_bonus_left -= delta
	if in_zone(bonus):
		bonus_meter += BONUS_FILL * delta
		if bonus_meter >= 1.0:
			bonus_got = true
			bonus = -1.0
			return
	if _bonus_left <= 0.0:
		bonus = -1.0
