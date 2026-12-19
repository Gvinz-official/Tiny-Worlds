class_name DayNightCycle
extends Node
## In-game time of day. One cycle = 16 real minutes: 11 min of day
## (morning, day, evening) + 5 min of night.
##
## Time is stored as seconds into the cycle; the 24h clock shown to the player
## is a piecewise mapping (daylight hours pass slower than night hours).

enum Phase { MORNING, DAY, EVENING, NIGHT }

const CYCLE_SECONDS := 960.0
## Phase start times, seconds into the cycle.
const PHASE_STARTS: Array[float] = [0.0, 150.0, 510.0, 660.0]
## [cycle seconds, minutes since midnight]. 0 s = 06:00 sunrise.
const CLOCK_KEYS: Array[Vector2] = [
	Vector2(0.0, 360.0),     # 06:00
	Vector2(150.0, 540.0),   # 09:00
	Vector2(510.0, 1080.0),  # 18:00
	Vector2(660.0, 1260.0),  # 21:00
	Vector2(960.0, 1800.0),  # 06:00 next day
]
## World tint (CanvasModulate) through the cycle.
const TINT_KEYS: Array = [
	[0.0, Color(0.82, 0.76, 0.88)],
	[70.0, Color(1.0, 0.92, 0.82)],
	[150.0, Color(1.0, 1.0, 1.0)],
	[480.0, Color(1.0, 1.0, 1.0)],
	[560.0, Color(1.0, 0.88, 0.76)],
	[630.0, Color(0.96, 0.75, 0.74)],
	[685.0, Color(0.66, 0.62, 0.84)],
	[740.0, Color(0.50, 0.54, 0.80)],
	[900.0, Color(0.50, 0.54, 0.80)],
	[960.0, Color(0.82, 0.76, 0.88)],
]
## Sky background colour through the cycle.
const SKY_KEYS: Array = [
	[0.0, Color("#F2C3A8")],
	[70.0, Color("#F2D5A0")],
	[150.0, Color("#A4E2E9")],
	[480.0, Color("#A4E2E9")],
	[560.0, Color("#F2D5A0")],
	[630.0, Color("#E99B91")],
	[685.0, Color("#A88BC9")],
	[740.0, Color("#2E3D5E")],
	[900.0, Color("#2E3D5E")],
	[960.0, Color("#F2C3A8")],
]
const DEBUG_SPEEDS: Array[float] = [1.0, 10.0, 60.0]

@export var tint_target: CanvasModulate
@export var sky_target: CanvasItem

## Multiplies the sky colour (the sky region the island floats in).
var sky_tint := Color(1, 1, 1)
## Far sky regions also tint the light on the island itself, softly.
var world_tint := Color(1, 1, 1)
var day := 1
var time_seconds := 90.0
var time_scale := 1.0
## Multiplies the world tint; WorldLighting lowers it by day so the sun has room.
var ambient_scale := 1.0
var _phase: Phase = Phase.MORNING


func _ready() -> void:
	_phase = phase_at(time_seconds)
	_apply_colors()


func _process(delta: float) -> void:
	advance(delta * time_scale)


func _unhandled_input(event: InputEvent) -> void:
	if DevMode.enabled() and event.is_action_pressed(&"debug_time_speed"):
		var i := DEBUG_SPEEDS.find(time_scale)
		time_scale = DEBUG_SPEEDS[(i + 1) % DEBUG_SPEEDS.size()]
		get_viewport().set_input_as_handled()


## Moves time forward by [param seconds] (cycle seconds), handling day wraps.
func advance(seconds: float) -> void:
	if seconds <= 0.0:
		return
	time_seconds += seconds
	while time_seconds >= CYCLE_SECONDS:
		time_seconds -= CYCLE_SECONDS
		day += 1
		Events.day_started.emit(day)
	var phase := phase_at(time_seconds)
	if phase != _phase:
		_phase = phase
		Events.time_phase_changed.emit(phase)
	_apply_colors()


## Jumps to [param new_day] at [param seconds] (loading a save).
func set_time(new_day: int, seconds: float) -> void:
	day = maxi(1, new_day)
	time_seconds = clampf(seconds, 0.0, CYCLE_SECONDS - 0.001)
	var phase := phase_at(time_seconds)
	if phase != _phase:
		_phase = phase
		Events.time_phase_changed.emit(phase)
	_apply_colors()


func phase() -> Phase:
	return _phase


func is_night() -> bool:
	return _phase == Phase.NIGHT


## "HH:MM" on the in-game 24h clock.
func clock_text() -> String:
	var minutes := clock_minutes(time_seconds)
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


static func phase_at(t: float) -> Phase:
	t = fposmod(t, CYCLE_SECONDS)
	for i in range(PHASE_STARTS.size() - 1, -1, -1):
		if t >= PHASE_STARTS[i]:
			return i as Phase
	return Phase.MORNING


## Minutes since midnight (0..1439) for cycle time [param t].
static func clock_minutes(t: float) -> int:
	t = fposmod(t, CYCLE_SECONDS)
	for i in CLOCK_KEYS.size() - 1:
		var a := CLOCK_KEYS[i]
		var b := CLOCK_KEYS[i + 1]
		if t <= b.x:
			var m := lerpf(a.y, b.y, (t - a.x) / (b.x - a.x))
			return floori(m) % 1440
	return 360


## Linear interpolation through [[seconds, Color], ...] keys.
static func sample_color(keys: Array, t: float) -> Color:
	t = fposmod(t, CYCLE_SECONDS)
	for i in keys.size() - 1:
		var ta: float = keys[i][0]
		var tb: float = keys[i + 1][0]
		if t <= tb:
			var ca: Color = keys[i][1]
			var cb: Color = keys[i + 1][1]
			return ca.lerp(cb, (t - ta) / (tb - ta))
	var last: Color = keys[keys.size() - 1][1]
	return last


func _apply_colors() -> void:
	if tint_target:
		var tint := sample_color(TINT_KEYS, time_seconds)
		tint_target.color = Color(tint.r * ambient_scale * world_tint.r, tint.g * ambient_scale * world_tint.g, tint.b * ambient_scale * world_tint.b, tint.a)
	if sky_target:
		sky_target.self_modulate = sample_color(SKY_KEYS, time_seconds) * sky_tint
