class_name HudClock
extends PanelContainer
## Top-right clock: sun/moon icon, day counter and in-game time.

const ICON_SUN := preload("res://assets/sprites/ui/icon_sun.png")
const ICON_MOON := preload("res://assets/sprites/ui/icon_moon.png")
const REFRESH_SECONDS := 0.25

var cycle: DayNightCycle
var weather: Weather

@onready var _icon: TextureRect = %Icon
@onready var _label: Label = %Label

var _accum := REFRESH_SECONDS


func _ready() -> void:
	# Keeps showing the time while a window pauses the island.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_accum += delta
	if _accum < REFRESH_SECONDS or cycle == null:
		return
	_accum = 0.0
	_icon.texture = ICON_MOON if cycle.is_night() else ICON_SUN
	var text := "%s  %s" % [tr(&"HUD_DAY") % cycle.day, cycle.clock_text()]
	if cycle.time_scale != 1.0:
		text += "  ×%d" % roundi(cycle.time_scale)
	if weather and weather.kind != Weather.Kind.CLEAR:
		text += "  · " + tr(Weather.NAME_KEYS[weather.kind])
	elif weather and weather.has_rainbow():
		text += "  · " + tr(&"WEATHER_RAINBOW")
	_label.text = text
