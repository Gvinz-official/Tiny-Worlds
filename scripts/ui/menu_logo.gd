class_name MenuLogo
extends Control
## The game title drawn letter by letter: each letter bobs on its own beat
## (a slow wave), with a dark outline, a drop shadow and a gold rim on top.
## Every few seconds a glint of light sweeps across the letters. The
## subtitle sits underneath on the green title ribbon.

const SIZE := 36            # 3x the 12 px pixel font: stays crisp
const OUTLINE := 6
const WAVE_HEIGHT := 2.0
const WAVE_SPEED := 2.2
const LETTER_DELAY := 0.35  # phase step between neighbouring letters
const FILL := Color("#F7EBCF")
const RIM := Color("#D9B875")
const SHINE_EVERY := 5.0     # seconds between glints
const SHINE_SPEED := 14.0    # letters per second

var _time := 0.0
var _subtitle := Label.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle.theme_type_variation = &"TitleLabel"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_subtitle)
	refresh()


func refresh() -> void:
	_subtitle.text = tr(&"GAME_SUBTITLE")
	_subtitle.reset_size()
	_subtitle.position = Vector2(roundf((size.x - _subtitle.size.x) * 0.5), SIZE + 8)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var text := tr(&"GAME_TITLE")
	var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	var x := roundf((size.x - total) * 0.5)
	var base := float(SIZE)
	var sweep := (fmod(_time, SHINE_EVERY) - 0.6) * SHINE_SPEED
	for i in text.length():
		var ch := text.substr(i, 1)
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		var y := base + roundf(sin(_time * WAVE_SPEED - i * LETTER_DELAY) * WAVE_HEIGHT)
		var p := Vector2(x, y)
		draw_string_outline(font, p + Vector2(0, 3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, OUTLINE, Color(Palette.UI_DARK, 0.35))
		draw_string_outline(font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, OUTLINE, Palette.UI_DARK)
		draw_string(font, p + Vector2(0, 1), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, RIM)
		draw_string(font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, FILL)
		var glint := 1.0 - absf(float(i) - sweep) / 1.5
		if glint > 0.0 and ch != " ":
			draw_string(font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(1, 1, 1, glint * 0.85))
		x += w
