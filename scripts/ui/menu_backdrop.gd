class_name MenuBackdrop
extends Control
## Living main-menu background: a soft sky gradient, clouds drifting at two
## depths, the floating island bobbing with a waterfall, little rocks, birds
## and twinkling sparkles. Pure visuals: no game state is read or written.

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

const BOB_AMPLITUDE := 3.0
const BOB_SPEED := 1.2

var _time := 0.0
var _clouds: Array[Dictionary] = []
var _sparkles: Array[Vector3] = []   # x, y, phase
var _birds: Array[Vector3] = []      # x, y, speed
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
	draw_texture(ISLAND, ip)
	var frame := int(_time * 8.0) % FALL_FRAMES
	var fw := FALL.get_width() / FALL_FRAMES
	draw_texture_rect_region(FALL, Rect2(ip + FALL_OFFSET, Vector2(fw, FALL.get_height())),
			Rect2(fw * frame, 0, fw, FALL.get_height()))
	# Near clouds pass in front of everything else.
	for c: Dictionary in _clouds:
		if float(c["alpha"]) >= 0.8:
			_draw_cloud(c)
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
