class_name WorldFx
extends Node2D
## Cheap pixel particles and "juice" for the island: petals when planting,
## splashes on water, sparkles on discoveries, chimney smoke and so on.
## One instance lives in the world (see [member current]); gameplay code
## calls the static helpers, which do nothing when no world is loaded
## (tests, menus), so they are always safe to call.

enum Kind { PETALS, SPLASH, DUST, SPARKLE, SMOKE, LEAVES, HEART, STAR, RAIN_HIT, SNOW }

const MAX_PARTICLES := 600
const GRAVITY := 60.0

static var current: WorldFx = null

var _p: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	current = self
	z_index = 40


func _exit_tree() -> void:
	if current == self:
		current = null


## Throws [param count] particles of [param kind] from [param at] (world px).
static func burst(at: Vector2, kind: Kind, count := 10) -> void:
	if current != null:
		current._spawn(at, kind, count)


## Gives a sprite a springy "pop": squash, stretch, settle.
static func pop(node: Node2D, strength := 1.0) -> void:
	if node == null or not node.is_inside_tree():
		return
	var base := node.scale
	var tw := node.create_tween()
	tw.tween_property(node, "scale", base * Vector2(1.0 + 0.25 * strength, 1.0 - 0.25 * strength), 0.06)
	tw.tween_property(node, "scale", base * Vector2(1.0 - 0.12 * strength, 1.0 + 0.15 * strength), 0.09)
	tw.tween_property(node, "scale", base, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func particle_count() -> int:
	return _p.size()


func _spawn(at: Vector2, kind: Kind, count: int) -> void:
	for i in count:
		if _p.size() >= MAX_PARTICLES:
			_p.pop_front()
		_p.append(_make(at, kind))


func _make(at: Vector2, kind: Kind) -> Dictionary:
	var a := _rng.randf_range(-PI, 0.0)
	var speed := _rng.randf_range(15.0, 40.0)
	var d := {"pos": at, "vel": Vector2(cos(a), sin(a)) * speed, "life": 0.0,
		"max": _rng.randf_range(0.5, 0.9), "size": 1.0, "grav": GRAVITY, "kind": kind,
		"color": Palette.CREAM}
	match kind:
		Kind.PETALS:
			d.color = [Palette.FLOWER_PINK, Palette.FLOWER_YELLOW, Palette.CREAM, Color("#E58B8B")][_rng.randi() % 4]
			d.grav = 25.0
			d.max = _rng.randf_range(0.7, 1.2)
		Kind.SPLASH:
			d.color = [Color("#9FD7E8"), Color("#D9F1F6"), Color("#6FB3CF")][_rng.randi() % 3]
			d.vel = Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-55, -25))
			d.grav = 160.0
		Kind.DUST:
			d.color = [Color("#C9A87A"), Color("#B08B5E"), Color("#DCC49A")][_rng.randi() % 3]
			d.vel *= 0.6
			d.grav = 10.0
			d.size = 1.5
		Kind.SPARKLE:
			d.color = [Palette.FLOWER_YELLOW, Palette.CREAM, Color("#FFE9A8")][_rng.randi() % 3]
			d.vel = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(10, 35)
			d.grav = -5.0
			d.max = _rng.randf_range(0.6, 1.1)
		Kind.SMOKE:
			d.color = Color(0.85, 0.85, 0.88, 0.7)
			d.vel = Vector2(_rng.randf_range(2, 8), _rng.randf_range(-14, -8))
			d.grav = 0.0
			d.max = _rng.randf_range(1.8, 2.6)
			d.size = 1.5
		Kind.LEAVES:
			d.color = [Color("#7DB45A"), Color("#5E9445"), Color("#A9CB6B")][_rng.randi() % 3]
			d.grav = 20.0
			d.max = _rng.randf_range(0.8, 1.3)
		Kind.HEART:
			d.color = Color("#E86A7F")
			d.vel = Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-22, -14))
			d.grav = 0.0
			d.max = 1.0
			d.size = 2.0
		Kind.STAR:
			d.color = Palette.FLOWER_YELLOW
			d.vel = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(25, 55)
			d.grav = 0.0
			d.size = 2.0
		Kind.RAIN_HIT:
			d.color = Color("#CFE6EF")
			d.vel = Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-18, -8))
			d.grav = 120.0
			d.max = 0.25
		Kind.SNOW:
			d.color = Palette.CREAM
			d.vel = Vector2(_rng.randf_range(-4, 4), _rng.randf_range(6, 12))
			d.grav = 0.0
			d.max = 3.0
	return d


func _process(delta: float) -> void:
	if _p.is_empty():
		return
	var keep: Array[Dictionary] = []
	for d in _p:
		d.life += delta
		if d.life >= d.max:
			continue
		var v: Vector2 = d.vel
		v.y += d.grav * delta
		if d.kind == Kind.PETALS or d.kind == Kind.LEAVES or d.kind == Kind.SNOW:
			v.x += sin(d.life * 7.0 + d.pos.y) * 20.0 * delta
			v *= 0.985
		d.vel = v
		d.pos += v * delta
		keep.append(d)
	_p = keep
	queue_redraw()


func _draw() -> void:
	for d in _p:
		var t: float = d.life / d.max
		var c: Color = d.color
		c.a *= 1.0 - t * t
		var s: float = d.size
		if d.kind == Kind.SMOKE:
			s = d.size + t * 3.0
		var p: Vector2 = (d.pos as Vector2).round()
		if d.kind == Kind.HEART:
			draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), c)
			draw_rect(Rect2(p + Vector2(1, -1), Vector2(1, 1)), c)
			draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), c)
			draw_rect(Rect2(p + Vector2(0, 1), Vector2(1, 1)), c)
		elif d.kind == Kind.STAR or d.kind == Kind.SPARKLE and t < 0.5:
			draw_rect(Rect2(p - Vector2(0.5, 1.5), Vector2(1, 3)), c)
			draw_rect(Rect2(p - Vector2(1.5, 0.5), Vector2(3, 1)), c)
		else:
			draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), c)
