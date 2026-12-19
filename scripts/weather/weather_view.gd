class_name WeatherView
extends Node2D
## Draws the weather over the island: rain streaks and splashes, snowflakes,
## drifting fog, lightning flashes and the rainbow. Rain and snow live in the
## camera's view, so their cost doesn't grow with the island.

const RAIN_DROPS := 180
const STORM_DROPS := 320
const SNOW_FLAKES := 140
const FOG_PUFFS := 9

var weather: Weather
var day_night: DayNightCycle

var _drops: Array[Vector3] = []     # x, y, speed (view-relative, 0..1 space)
var _puffs: Array[Vector3] = []     # x, y, radius in view space
var _overlay_layer := CanvasLayer.new()
var _tint := ColorRect.new()
var _flash := ColorRect.new()
var _thunder_in := 6.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _soft: Texture2D


func _ready() -> void:
	z_index = 38
	_soft = Creature._glow_texture()
	_rng.randomize()
	_overlay_layer.layer = 6
	add_child(_overlay_layer)
	for r: ColorRect in [_tint, _flash]:
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay_layer.add_child(r)
	_tint.color = Color(0, 0, 0, 0)
	_flash.color = Color(1, 1, 1, 0)
	for i in FOG_PUFFS:
		_puffs.append(Vector3(_rng.randf(), _rng.randf(), _rng.randf_range(0.18, 0.32)))
	if weather:
		weather.changed.connect(func(_k: Weather.Kind) -> void: _reset_drops())
	_reset_drops()


func _reset_drops() -> void:
	_drops.clear()
	if weather == null:
		return
	var n := 0
	match weather.kind:
		Weather.Kind.RAIN:
			n = RAIN_DROPS
		Weather.Kind.STORM:
			n = STORM_DROPS
		Weather.Kind.SNOW:
			n = SNOW_FLAKES
	for i in n:
		_drops.append(Vector3(_rng.randf(), _rng.randf(), _rng.randf_range(0.7, 1.3)))
	_sync_audio()


func _sync_audio() -> void:
	if weather == null:
		return
	match weather.kind:
		Weather.Kind.RAIN, Weather.Kind.STORM:
			Audio.play_weather(&"rain")
		Weather.Kind.SNOW, Weather.Kind.FOG:
			Audio.play_weather(&"wind")
		_:
			Audio.play_weather(&"")


func _exit_tree() -> void:
	Audio.play_weather(&"")


func _process(delta: float) -> void:
	if weather == null:
		return
	_time += delta
	var view := _view_rect()
	var wet := weather.is_wet()
	var snow := weather.kind == Weather.Kind.SNOW
	for i in _drops.size():
		var d := _drops[i]
		if snow:
			d.y += delta * 0.07 * d.z
			d.x += sin(_time * 1.3 + float(i)) * delta * 0.01
		else:
			d.y += delta * (1.6 if weather.kind == Weather.Kind.STORM else 1.25) * d.z
			d.x -= delta * 0.18 * d.z
		if d.y > 1.0:
			if wet and _rng.randf() < 0.25:
				WorldFx.burst(view.position + Vector2(fposmod(d.x, 1.0), _rng.randf_range(0.2, 1.0)) * view.size,
					WorldFx.Kind.RAIN_HIT, 2)
			d.y -= 1.0
			d.x = _rng.randf()
		_drops[i] = d
	for i in _puffs.size():
		var p := _puffs[i]
		p.x = fposmod(p.x + delta * 0.008, 1.3)
		_puffs[i] = p
	_update_overlay(delta)
	queue_redraw()


func _update_overlay(delta: float) -> void:
	var target := Color(0, 0, 0, 0)
	match weather.kind:
		Weather.Kind.RAIN:
			target = Color(0.15, 0.2, 0.3, 0.16)
		Weather.Kind.STORM:
			target = Color(0.1, 0.12, 0.22, 0.28)
		Weather.Kind.SNOW:
			target = Color(0.85, 0.9, 1.0, 0.08)
		Weather.Kind.FOG:
			target = Color(0.8, 0.84, 0.88, 0.14)
	_tint.color = _tint.color.lerp(target, clampf(delta * 0.8, 0.0, 1.0))
	_flash.color.a = maxf(0.0, _flash.color.a - delta * 2.5)
	if weather.kind == Weather.Kind.STORM:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			_thunder_in = _rng.randf_range(9.0, 22.0)
			flash()


## A lightning flash, then thunder a moment later.
func flash() -> void:
	_flash.color.a = 0.55
	get_tree().create_timer(_rng.randf_range(0.4, 1.2)).timeout.connect(func() -> void:
		Audio.sfx(&"thunder", _rng.randf_range(0.9, 1.1), -2.0))


func _view_rect() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2(0, 0, 320, 180)
	var inv := get_canvas_transform().affine_inverse()
	return Rect2(inv * Vector2.ZERO, inv.basis_xform(vp.get_visible_rect().size))


func _draw() -> void:
	if weather == null:
		return
	var view := _view_rect().grow(8)
	if weather.has_rainbow():
		_draw_rainbow(view)
	match weather.kind:
		Weather.Kind.RAIN, Weather.Kind.STORM:
			var c := Color(0.82, 0.9, 0.97, 0.55)
			var len := 7.0 if weather.kind == Weather.Kind.STORM else 5.0
			for d in _drops:
				var p := view.position + Vector2(fposmod(d.x, 1.0), d.y) * view.size
				draw_line(p.round(), (p + Vector2(-1.2, len) * d.z).round(), c, 1.0)
		Weather.Kind.SNOW:
			for d in _drops:
				var p := (view.position + Vector2(fposmod(d.x, 1.0), d.y) * view.size).round()
				var s := 1.0 if d.z < 1.0 else 2.0
				draw_rect(Rect2(p, Vector2(s, s)), Color(1, 0.99, 0.96, 0.9))
		Weather.Kind.FOG:
			for p3 in _puffs:
				var c := view.position + Vector2(p3.x - 0.15, p3.y) * view.size
				var r := p3.z * view.size.x
				draw_texture_rect(_soft, Rect2(c - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), false, Color(0.95, 0.96, 0.98, 0.55))


func _draw_rainbow(view: Rect2) -> void:
	var a := clampf(weather.rainbow_left / 10.0, 0.0, 1.0) * clampf((Weather.RAINBOW_SECONDS - weather.rainbow_left) / 4.0, 0.0, 1.0)
	var center := view.position + Vector2(view.size.x * 0.5, view.size.y * 0.95)
	var r := view.size.x * 0.55
	var colors := [Color("#E86A6A"), Color("#F0A35A"), Color("#F3D27A"), Color("#8CCB6E"), Color("#64B9D5"), Color("#A88BC9")]
	for i in colors.size():
		draw_arc(center, r - i * 3.0, PI * 1.08, PI * 1.92, 64, Color(colors[i], 0.33 * a), 3.0)
