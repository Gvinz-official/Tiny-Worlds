class_name IslandLife
extends Node2D
## Small things that make the island feel alive: chimney smoke, creatures
## that hop and chirp when you pass, and sky surprises every few minutes:
## shooting stars you can pick up at night, flocks of birds and petal breezes
## by day.

const SMOKE_EVERY := 0.35
## Chimney position relative to a building's anchor (bottom centre), px.
const CHIMNEYS := {&"house": Vector2(10, -58), &"windmill": Vector2(-6, -40)}
const GREET_RANGE := 26.0
const GREET_COOLDOWN := 25.0
const SURPRISE_MIN := 150.0
const SURPRISE_MAX := 330.0
const STAR_REACH := 12.0
const STAR_LIFE := 240.0

var objects: ObjectLayer
var view: ObjectsView
var director: CreatureDirector
var player: Player
var day_night: DayNightCycle
## Callable(cell: Vector2i) -> bool: free land a star may land on.
var walkable: Callable
var active := true
## For sparkles over secret combinations (ProgressionDirector.combo_spots).
var progress: ProgressionDirector
var _sparkle_t := 0.0

var stars: Array[Dictionary] = []       # {"pos", "life"} fallen stars to pick up
var _streaks: Array[Dictionary] = []    # {"from", "to", "t"} falling animation
var _flocks: Array[Dictionary] = []     # {"pos", "vel", "birds": Array[Vector2], "t"}
var _smoke_t := 0.0
var _greet_t := 0.0
var _greeted: Dictionary = {}           # uid -> time
var _surprise_in := 0.0
var _time := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	z_index = 39
	_surprise_in = rng.randf_range(60.0, SURPRISE_MIN)


func _process(delta: float) -> void:
	_time += delta
	_smoke(delta)
	_greet(delta)
	_sparkle(delta)
	_surprises(delta)
	_animate(delta)
	queue_redraw()


func _smoke(delta: float) -> void:
	_smoke_t += delta
	if _smoke_t < SMOKE_EVERY or objects == null:
		return
	_smoke_t = 0.0
	for obj in objects.objects():
		if CHIMNEYS.has(obj.id) and rng.randf() < 0.5:
			var def := Database.placeable(obj.id)
			if def:
				var at: Vector2 = ObjectsView.anchor_of(def, obj.cell, obj.rotation) + CHIMNEYS[obj.id]
				WorldFx.burst(at, WorldFx.Kind.SMOKE, 1)


func _sparkle(delta: float) -> void:
	_sparkle_t += delta
	if _sparkle_t < 1.2 or progress == null:
		return
	_sparkle_t = 0.0
	for id: StringName in progress.combo_spots:
		var at: Vector2 = progress.combo_spots[id]
		WorldFx.burst(at + Vector2(rng.randf_range(-20, 20), rng.randf_range(-24, 8)), WorldFx.Kind.SPARKLE, 2)


func _greet(delta: float) -> void:
	_greet_t += delta
	if _greet_t < 0.4 or director == null or player == null:
		return
	_greet_t = 0.0
	for c in director.creatures():
		if c.state == Creature.State.SLEEP or c.is_hidden() or c.is_leaving():
			continue
		if c.position.distance_to(player.position) > GREET_RANGE:
			continue
		var uid := c.get_instance_id()
		if _time - float(_greeted.get(uid, -999.0)) < GREET_COOLDOWN:
			continue
		_greeted[uid] = _time
		WorldFx.pop(c, 0.5)
		if rng.randf() < 0.4:
			WorldFx.burst(c.body_center(), WorldFx.Kind.HEART, 1)
		if rng.randf() < 0.6:
			CreatureVoice.speak(c.data.id, -8.0)


func _surprises(delta: float) -> void:
	if not active:
		return
	_surprise_in -= delta
	if _surprise_in > 0.0:
		return
	_surprise_in = rng.randf_range(SURPRISE_MIN, SURPRISE_MAX)
	if day_night and day_night.is_night():
		shooting_star()
	elif rng.randf() < 0.6:
		bird_flock()
	else:
		petal_breeze()


## A star streaks across the sky and lands near the player.
func shooting_star() -> void:
	if player == null:
		return
	var land := _landing_spot()
	if land == Vector2.INF:
		return
	var from := land + Vector2(rng.randf_range(-110, -60), rng.randf_range(-110, -80))
	_streaks.append({"from": from, "to": land, "t": 0.0})
	Audio.sfx(&"star_fall", 1.0, -4.0)


func bird_flock() -> void:
	var view_rect := _view_rect()
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	var start := Vector2(view_rect.position.x - 30 if dir > 0 else view_rect.end.x + 30,
		view_rect.position.y + rng.randf_range(20, view_rect.size.y * 0.4))
	var birds: Array[Vector2] = []
	var n := rng.randi_range(4, 7)
	for i in n:
		var row := (i + 1) / 2
		var side := 1 if i % 2 == 0 else -1
		birds.append(Vector2(-row * 8.0 * dir, row * 5.0 * side))
	_flocks.append({"pos": start, "vel": Vector2(38.0 * dir, rng.randf_range(-4, 4)), "birds": birds, "t": 0.0})
	Audio.sfx(&"voice_chirp", 0.9, -10.0)


func petal_breeze() -> void:
	var r := _view_rect()
	for i in 6:
		var at := Vector2(r.position.x + rng.randf_range(0, r.size.x * 0.3), r.position.y + rng.randf() * r.size.y)
		WorldFx.burst(at, WorldFx.Kind.PETALS, 5)


func _landing_spot() -> Vector2:
	var base := Vector2i((player.position / IslandRenderer.TILE).floor())
	for i in 30:
		var cell := base + Vector2i(rng.randi_range(-4, 4), rng.randi_range(-3, 3))
		if walkable.is_valid() and walkable.call(cell) and cell != base:
			return (Vector2(cell) + Vector2(0.5, 0.5)) * IslandRenderer.TILE
	return Vector2.INF


func _view_rect() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2(0, 0, 320, 180)
	var inv := get_canvas_transform().affine_inverse()
	var size := vp.get_visible_rect().size
	return Rect2(inv * Vector2.ZERO, inv.basis_xform(size))


func _animate(delta: float) -> void:
	for s in _streaks.duplicate():
		s.t += delta / 1.1
		if s.t >= 1.0:
			_streaks.erase(s)
			stars.append({"pos": s.to, "life": 0.0})
			WorldFx.burst(s.to, WorldFx.Kind.STAR, 10)
	for f in _flocks.duplicate():
		f.t += delta
		f.pos += f.vel * delta
		if f.t > 14.0:
			_flocks.erase(f)
	var morning := day_night != null and not day_night.is_night()
	for st in stars.duplicate():
		st.life += delta
		if st.life > STAR_LIFE or (morning and st.life > 5.0):
			stars.erase(st)
		elif player and player.position.distance_to(st.pos) < STAR_REACH:
			stars.erase(st)
			_collect(st.pos)


func _collect(at: Vector2) -> void:
	var rewards: Array[Dictionary] = [{"reward": &"stardust", "amount": rng.randi_range(2, 4)}]
	if rng.randf() < 0.04:
		rewards.append({"reward": &"star_shard", "amount": 1})
	GameSession.count(&"stars_caught")
	Audio.sfx(&"discover", 1.3, -4.0)
	WorldFx.burst(at, WorldFx.Kind.SPARKLE, 16)
	Events.rewards_dropped.emit(rewards, at)
	if is_inside_tree():
		DropPopup.spawn(self, rewards, at)


func _draw() -> void:
	for s in _streaks:
		var k := ease(s.t, 0.6)
		var head: Vector2 = (s.from as Vector2).lerp(s.to, k)
		for i in 6:
			var back: Vector2 = (s.from as Vector2).lerp(s.to, maxf(0.0, k - 0.06 * (i + 1)))
			var front: Vector2 = (s.from as Vector2).lerp(s.to, maxf(0.0, k - 0.06 * i))
			draw_line(back, front, Color(Palette.FLOWER_YELLOW, 0.9 - i * 0.14), 2.0 - i * 0.25)
		draw_circle(head, 4.0, Color(Palette.FLOWER_YELLOW, 0.35))
		draw_rect(Rect2(head - Vector2(1, 1), Vector2(2, 2)), Palette.WHITE)
	for st in stars:
		var p: Vector2 = (st.pos as Vector2).round() + Vector2(0, -3 + roundf(sin(_time * 3.0) * 1.0))
		var pulse := 0.7 + 0.3 * sin(_time * 5.0 + p.x)
		draw_circle(p, 7.0, Color(Palette.FLOWER_YELLOW, 0.18 * pulse))
		draw_circle(p, 4.0, Color(Palette.FLOWER_YELLOW, 0.3 * pulse))
		var c := Color(Palette.FLOWER_YELLOW, 1.0)
		draw_rect(Rect2(p + Vector2(-0.5, -4.5), Vector2(1, 9)), c)
		draw_rect(Rect2(p + Vector2(-4.5, -0.5), Vector2(9, 1)), c)
		draw_rect(Rect2(p + Vector2(-1.5, -1.5), Vector2(3, 3)), c)
		draw_rect(Rect2(p + Vector2(-0.5, -0.5), Vector2(1, 1)), Palette.WHITE)
	for f in _flocks:
		var flap := int(f.t * 5.0) % 2
		var c := Color(Palette.UI_DARK, 0.75)
		for b: Vector2 in f.birds:
			var p: Vector2 = (f.pos + b).round()
			var up := -1.0 if flap == 0 else 0.0
			draw_rect(Rect2(p + Vector2(-2, up), Vector2(1, 1)), c)
			draw_rect(Rect2(p + Vector2(-1, 0), Vector2(1, 1)), c)
			draw_rect(Rect2(p + Vector2(0, 0.5), Vector2(1, 1)), c)
			draw_rect(Rect2(p + Vector2(1, 0), Vector2(1, 1)), c)
			draw_rect(Rect2(p + Vector2(2, up), Vector2(1, 1)), c)
