class_name Weather
extends RefCounted
## The island's weather: a spell of one kind lasts a few minutes of play,
## then the next is rolled from weights that depend on the season (and,
## later, on the sky region). After rain clears by day a rainbow shows for a
## minute. Pure state: WeatherView draws it, IslandWorld applies its effects.

enum Kind { CLEAR, RAIN, STORM, SNOW, FOG }

const NAME_KEYS := [&"WEATHER_CLEAR", &"WEATHER_RAIN", &"WEATHER_STORM", &"WEATHER_SNOW", &"WEATHER_FOG"]
const SPELL_MIN := 180.0
const SPELL_MAX := 420.0
const RAINBOW_SECONDS := 75.0
## How much faster crops grow in rain and storm.
const RAIN_GROWTH := 1.5
## Rare colourings are this much likelier under a rainbow.
const RAINBOW_RARE := 3.0
## Weights per season: CLEAR, RAIN, STORM, SNOW, FOG.
const WEIGHTS := {
	Season.Kind.SPRING: [50, 30, 6, 0, 14],
	Season.Kind.SUMMER: [62, 20, 12, 0, 6],
	Season.Kind.AUTUMN: [42, 28, 8, 0, 22],
	Season.Kind.WINTER: [40, 6, 0, 40, 14],
}

signal changed(kind: Kind)
signal rainbow_started()

var kind: Kind = Kind.CLEAR
var time_left := 240.0
var rainbow_left := 0.0
## Extra multipliers on the weights, by kind (sky regions set these).
var bias: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


func is_wet() -> bool:
	return kind == Kind.RAIN or kind == Kind.STORM


func has_rainbow() -> bool:
	return rainbow_left > 0.0


## Advances the weather by [param delta] seconds of play. [param daylight]
## decides whether clearing rain leaves a rainbow.
func step(delta: float, daylight := true) -> void:
	if rainbow_left > 0.0:
		rainbow_left = maxf(0.0, rainbow_left - delta)
	time_left -= delta
	if time_left > 0.0:
		return
	var was_wet := is_wet()
	set_kind(roll(Season.current()))
	if was_wet and not is_wet() and daylight:
		rainbow_left = RAINBOW_SECONDS
		rainbow_started.emit()


func set_kind(new_kind: Kind, seconds := -1.0) -> void:
	kind = new_kind
	time_left = seconds if seconds > 0.0 else rng.randf_range(SPELL_MIN, SPELL_MAX)
	changed.emit(kind)


func roll(season: Season.Kind) -> Kind:
	var w: Array = WEIGHTS[season]
	var total := 0.0
	var weights: Array[float] = []
	for k in w.size():
		var v := float(w[k]) * float(bias.get(k, 1.0))
		weights.append(v)
		total += v
	var r := rng.randf() * total
	for k in weights.size():
		r -= weights[k]
		if r < 0.0:
			return k as Kind
	return Kind.CLEAR


func to_dict() -> Dictionary:
	return {"kind": int(kind), "left": time_left, "rainbow": rainbow_left}


func load_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	kind = clampi(int(d.get("kind", 0)), 0, Kind.FOG) as Kind
	time_left = clampf(float(d.get("left", 240.0)), 1.0, SPELL_MAX)
	rainbow_left = clampf(float(d.get("rainbow", 0.0)), 0.0, RAINBOW_SECONDS)
	# Snow out of season melts into a clear sky.
	if kind == Kind.SNOW and Season.current() != Season.Kind.WINTER:
		kind = Kind.CLEAR
