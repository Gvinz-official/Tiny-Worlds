class_name MenuBackdrop
extends Control
## Living main-menu background: a soft sky gradient with a glowing sun and
## slow rays, clouds drifting at two depths, a sea of clouds rolling below,
## the floating island bobbing with a waterfall, smoke from its chimney and
## butterflies over its meadow, little rocks, birds, drifting petals and
## twinkling sparkles. Pure visuals: no game state is read or written.

const ISLAND: Texture2D = preload("res://assets/sprites/ui/menu_island.png")
const FALL: Texture2D = preload("res://assets/sprites/ui/menu_fall.png")
const FALL_FRAMES := 4
const CLOUDS: Array[Texture2D] = [
	preload("res://assets/sprites/fx/cloud_0.png"),
	preload("res://assets/sprites/fx/cloud_1.png"),
	preload("res://assets/sprites/fx/cloud_2.png"),
]
const ROCKS: Array[Texture2D] = [
	preload("res://assets/sprites/world/float_rock_0.png"),
	preload("res://assets/sprites/world/float_rock_1.png"),
]
const SKY_TOP := Color("#5FAFCF")
const SKY_BOTTOM := Color("#CDEFEA")
const HAZE := Color("#F7EBCF")

## Where the island sits (top-left), and where its stream leaves the rim.
const ISLAND_POS := Vector2(70, 112)
const FALL_OFFSET := Vector2(60, 74)
const ROCK_SPOTS: Array[Vector2] = [Vector2(40, 150), Vector2(262, 132), Vector2(236, 236), Vector2(64, 246)]

## Chimney top and meadow centre on the island texture.
const CHIMNEY := Vector2(137, 26)
const MEADOW := Vector2(86, 40)
const SUN := Vector2(318, 40)
const SUN_GLOW := Color("#FFF4C8")
const SEA_LAYERS: Array[Color] = [Color("#DDF3F0"), Color("#EEF8F4"), Color("#FBFDF8")]
const PETAL_COLORS: Array[Color] = [Color("#F2A7B5"), Color("#FFF9EC"), Color("#F7D27A")]

const BOB_AMPLITUDE := 3.0
const BOB_SPEED := 1.2

var _time := 0.0
var _clouds: Array[Dictionary] = []
var _sparkles: Array[Vector3] = []   # x, y, phase
var _birds: Array[Vector3] = []      # x, y, speed
var _petals: Array[Vector4] = []     # x, y, speed, phase
var _smoke: Array[Vector3] = []      # age, drift, size
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 7
	for i in 9:
		var far := i < 5
		_clouds.append({
			"tex": CLOUDS[i % CLOUDS.size()],
			"x": _rng.randf_range(-60.0, 640.0),
			"y": _rng.randf_range(8.0, 90.0) if far else _rng.randf_range(150.0, 320.0),
			"speed": _rng.randf_range(2.0, 4.0) if far else _rng.randf_range(6.0, 10.0),
			"alpha": 0.55 if far else 0.9,
		})
	for i in 22:
		_sparkles.append(Vector3(_rng.randf_range(10, 630), _rng.randf_range(10, 340), _rng.randf_range(0, TAU)))
	for i in 3:
		_birds.append(Vector3(_rng.randf_range(0, 640), _rng.randf_range(30, 110), _rng.randf_range(10, 16)))
	for i in 14:
		_petals.append(Vector4(_rng.randf_range(0, 640), _rng.randf_range(0, 360), _rng.randf_range(12, 24), _rng.randf_range(0, TAU)))
	for i in 6:
		_smoke.append(Vector3(i * 0.7, _rng.randf_range(-1, 1), _rng.randf_range(2, 4)))


func _process(delta: float) -> void:
	_time += delta
	for c: Dictionary in _clouds:
		c["x"] = float(c["x"]) + float(c["speed"]) * delta
		if float(c["x"]) > 660.0:
			c["x"] = -80.0
	for i in _birds.size():
		var b := _birds[i]
		b.x += b.z * delta
		if b.x > 680.0:
			b = Vector3(-30.0, _rng.randf_range(30, 110), _rng.randf_range(10, 16))
		_birds[i] = b
	for i in _petals.size():
		var pt := _petals[i]
		pt.x += pt.z * delta
		pt.y += pt.z * 0.35 * delta
		if pt.x > 650.0 or pt.y > 370.0:
			pt = Vector4(_rng.randf_range(-40, 300), -10, _rng.randf_range(12, 24), _rng.randf_range(0, TAU))
		_petals[i] = pt
	for i in _smoke.size():
		var sm := _smoke[i]
		sm.x += delta
		if sm.x > 4.2:
			sm = Vector3(0.0, _rng.randf_range(-1, 1), _rng.randf_range(2, 4))
		_smoke[i] = sm
	queue_redraw()


## Vertical offset of the bobbing island (whole pixels: no sub-pixel blur).
func bob() -> float:
	return roundf(sin(_time * BOB_SPEED) * BOB_AMPLITUDE)


func _draw() -> void:
	var view := get_viewport_rect().size
	# Sky: banded gradient (pixel-art friendly steps instead of a smooth ramp).
	var bands := 18
	for i in bands:
		var t := float(i) / float(bands - 1)
		var y0 := floorf(view.y * float(i) / float(bands))
		var y1 := floorf(view.y * float(i + 1) / float(bands))
		draw_rect(Rect2(0, y0, view.x, y1 - y0), SKY_TOP.lerp(SKY_BOTTOM, t))
	_draw_sun()
	# Far clouds, then birds.
	for c: Dictionary in _clouds:
		if float(c["alpha"]) < 0.8:
			_draw_cloud(c)
	for b in _birds:
		_draw_bird(Vector2(roundf(b.x), roundf(b.y + sin(_time * 2.0 + b.x * 0.05) * 2.0)))
	# Little floating rocks drift on their own rhythm.
	for i in ROCK_SPOTS.size():
		var off := Vector2(roundf(sin(_time * 0.3 + i) * 3.0), roundf(sin(_time * 0.9 + i * 1.7) * 2.0))
		draw_texture(ROCKS[i % ROCKS.size()], ROCK_SPOTS[i] + off)
	# The island and its waterfall.
	var ip := ISLAND_POS + Vector2(0, bob())
	_draw_smoke(ip + CHIMNEY)
	draw_texture(ISLAND, ip)
	_draw_butterflies(ip + MEADOW)
	var frame := int(_time * 8.0) % FALL_FRAMES
	var fw := FALL.get_width() / FALL_FRAMES
	draw_texture_rect_region(FALL, Rect2(ip + FALL_OFFSET, Vector2(fw, FALL.get_height())),
			Rect2(fw * frame, 0, fw, FALL.get_height()))
	# The sea of clouds rolls below, then near clouds pass in front.
	_draw_cloud_sea(view)
	for c: Dictionary in _clouds:
		if float(c["alpha"]) >= 0.8:
			_draw_cloud(c)
	for pt in _petals:
		var pp := Vector2(roundf(pt.x + sin(_time * 1.3 + pt.w) * 6.0), roundf(pt.y))
		var col := PETAL_COLORS[int(pt.w * 10.0) % PETAL_COLORS.size()]
		var flat := sin(_time * 3.0 + pt.w) > 0.0
		draw_rect(Rect2(pp, Vector2(2, 1) if flat else Vector2(1, 2)), col)
	# Sparkles twinkle: a cross that grows and fades.
	for s in _sparkles:
		var k := sin(_time * 1.6 + s.z)
		if k <= 0.3:
			continue
		var col := Color(HAZE, (k - 0.3) / 0.7)
		var p := Vector2(s.x, s.y)
		draw_rect(Rect2(p, Vector2.ONE), col)
		if k > 0.75:
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_rect(Rect2(p + d, Vector2.ONE), Color(col, col.a * 0.6))


func _draw_cloud(c: Dictionary) -> void:
	draw_texture(c["tex"] as Texture2D, Vector2(roundf(float(c["x"])), roundf(float(c["y"]))), Color(1, 1, 1, float(c["alpha"])))


func _draw_bird(p: Vector2) -> void:
	# Two-frame "v": wing tips up, then down.
	var tip := -1.0 if int(_time * 6.0 + p.x) % 2 == 0 else 1.0
	for d: Vector2 in [Vector2.ZERO, Vector2(-1, 0), Vector2(1, 0), Vector2(-2, tip), Vector2(2, tip)]:
		draw_rect(Rect2(p + d, Vector2.ONE), Palette.UI_DARK)


func _draw_sun() -> void:
	# Soft stepped glow, then slow turning rays.
	for i in 4:
		var r := 46.0 - i * 10.0
		draw_circle(SUN, r, Color(SUN_GLOW, 0.08 + i * 0.05))
	for k in 8:
		var a := _time * 0.05 + k * TAU / 8.0
		var d := Vector2.from_angle(a)
		var n := Vector2(-d.y, d.x)
		var pts := PackedVector2Array([SUN + d * 20.0 + n * 3.0, SUN + d * 20.0 - n * 3.0,
				SUN + d * 120.0 - n * 12.0, SUN + d * 120.0 + n * 12.0])
		draw_colored_polygon(pts, Color(SUN_GLOW, 0.05))
	draw_circle(SUN, 13.0, Color("#FFE9A8"))
	draw_circle(SUN, 10.0, Color("#FFF6D6"))


func _draw_cloud_sea(view: Vector2) -> void:
	# Three rows of round puffs, each scrolling at its own speed.
	for layer in SEA_LAYERS.size():
		var top := view.y - 64.0 + layer * 18.0
		var speed := 4.0 + layer * 5.0
		var step := 34.0 - layer * 4.0
		var off := fmod(_time * speed, step)
		var x := -step + off
		var i := 0
		while x < view.x + step:
			var r := step * 0.62 + sin(i * 1.7 + layer) * 4.0
			var cy := top + sin(i * 2.3 + layer * 1.3) * 3.0
			draw_circle(Vector2(roundf(x), roundf(cy)), roundf(r), SEA_LAYERS[layer])
			x += step
			i += 1
		draw_rect(Rect2(0, top, view.x, view.y - top), SEA_LAYERS[layer])


func _draw_smoke(base: Vector2) -> void:
	for sm in _smoke:
		var t := sm.x / 4.2
		var p := base + Vector2(roundf(t * 18.0 + sin(sm.x * 2.0) * 2.0 + sm.y * 3.0), -roundf(t * 34.0))
		var r := roundf(sm.z * (0.6 + t))
		draw_circle(p, r, Color(HAZE, 0.75 * (1.0 - t)))


func _draw_butterflies(centre: Vector2) -> void:
	var cols: Array[Color] = [Color("#F2A7B5"), Color("#F7D27A"), Color("#B9A2E0")]
	for i in 3:
		var a := _time * (0.7 + i * 0.2) + i * 2.1
		var p := centre + Vector2(roundf(cos(a) * (26.0 + i * 8.0)), roundf(sin(a * 1.3) * 8.0 - 6.0 - i * 3.0))
		var open := int(_time * 10.0 + i) % 2 == 0
		var c := cols[i]
		draw_rect(Rect2(p, Vector2.ONE), Palette.UI_DARK)
		if open:
			draw_rect(Rect2(p + Vector2(-1, -1), Vector2.ONE), c)
			draw_rect(Rect2(p + Vector2(1, -1), Vector2.ONE), c)
		else:
			draw_rect(Rect2(p + Vector2(-1, 0), Vector2.ONE), c)
			draw_rect(Rect2(p + Vector2(1, 0), Vector2.ONE), c)
