class_name Creature
extends Node2D
## One animal on the island. A small state machine:
##   ARRIVE (fade in) -> IDLE <-> MOVE, SLEEP when its species rests
##   (day fliers first ROOST: fly to a flower or bush and settle on it),
##   HAPPY after petting, FLEE from a running player (skittish species),
##   LEAVE (fade out, then freed).
## Movement is simple: walk straight to a target inside its zone; ground
## animals ask [member walkable] before each step, fliers ignore obstacles.
## Origin = feet (ground) or shadow point (air), so y-sorting works.

enum State { ARRIVE, IDLE, MOVE, SLEEP, HAPPY, FLEE, LEAVE, ROOST }

const ROW_IDLE := 0
const ROW_MOVE := 1
const ROW_SLEEP := 2
const ROW_HAPPY := 3
const FADE_SECONDS := 0.8
const FLEE_RADIUS := 44.0
const FLIGHT_HEIGHT := 9.0
const LEGEND_FLIGHT_HEIGHT := 26.0
## Pixels per second fliers sink onto a perch / rise from it.
const SETTLE_SPEED := 7.0
const RISE_SPEED := 10.0

var data: CreatureData
## Rare colouring (own sheet, own name in the card and album).
var rare := false
## A name the player gave this very animal ("" = none).
var nickname := ""
## True while a home of its kind stands nearby (set by the director).
var housed := false
## (Vector2) -> bool for ground animals.
var walkable: Callable
## () -> Vector2: a random point in this creature's zone.
var pick_target: Callable
## () -> Vector3 for fliers going to sleep: x, y = where to settle (ground
## point), z = height of the perch above it. Vector3.INF = no perch nearby.
var pick_roost: Callable
## uid of the object it sleeps on (0 = none); the director keeps perches
## to one sleeper each and drops this when the object goes away.
var roost_uid := 0
## () -> Player (for fleeing). Optional.
var player: Player
var state: State = State.ARRIVE
var resting := false: set = set_resting
## Play-clock second until which petting gives nothing.
var pet_ready_at := 0.0
## Seconds of play until its product is ready (0 = ready to collect).
var product_left := -1.0

var _sprite: Sprite2D
var _light: PointLight2D
var _target := Vector2.ZERO
var _timer := 0.0
var _anim_time := 0.0
var _rng := RandomNumberGenerator.new()
var _exact := Vector2.ZERO
## Fliers: current height above the ground point, and where they rest.
var _height := 0.0
var _rest_height := 0.0
var _perched := false


func setup(species: CreatureData, at: Vector2, is_rare: bool = false) -> void:
	data = species
	rare = is_rare and species.rare_texture != null
	position = at.round()
	_exact = at


func _ready() -> void:
	_rng.randomize()
	_sprite = Sprite2D.new()
	ArtScale.apply(_sprite, data.rare_texture if rare else data.texture)
	_sprite.hframes = CreatureData.FRAMES
	_sprite.vframes = CreatureData.ROWS
	_sprite.centered = false
	_sprite.offset = Vector2(-data.frame_size.x * 0.5, -data.frame_size.y)
	_height = _flight_height() if _flies() else 0.0
	add_child(_sprite)
	SunShadow.attach(_sprite, self)
	if data.glows:
		_light = PointLight2D.new()
		_light.texture = _glow_texture()
		_light.color = Palette.LIGHT_WATER if rare else Palette.FLOWER_YELLOW
		_light.energy = 0.9
		_light.texture_scale = ArtScale.DENSITY
		_light.position = Vector2(0, _sprite.offset.y + data.frame_size.y * 0.6)
		_sprite.add_child(_light)
	modulate.a = 0.0
	_anim_time = _rng.randf() * 2.0
	if product_left < 0.0 and data.product != &"":
		product_left = data.product_seconds * _rng.randf_range(0.5, 1.0)
	_enter(State.ARRIVE)


func _process(delta: float) -> void:
	_anim_time += delta
	_timer -= delta
	match state:
		State.ARRIVE:
			modulate.a = minf(1.0, modulate.a + delta / FADE_SECONDS)
			if modulate.a >= 1.0:
				_enter(_rest_state() if resting else State.IDLE)
		State.IDLE:
			if _check_flee():
				pass
			elif _timer <= 0.0:
				_enter(State.MOVE)
		State.MOVE:
			if not _check_flee():
				_walk(delta, data.speed)
		State.FLEE:
			_walk(delta, data.speed * 2.2)
			if _timer <= 0.0:
				_enter(State.IDLE)
		State.ROOST:
			_walk(delta, data.speed)
		State.HAPPY:
			if _timer <= 0.0:
				_enter(_rest_state() if resting else State.IDLE)
		State.SLEEP:
			pass
		State.LEAVE:
			modulate.a -= delta / FADE_SECONDS
			if modulate.a <= 0.0:
				queue_free()
	if _flies():
		var goal := _rest_height if state == State.SLEEP and _perched else _flight_height()
		var speed := SETTLE_SPEED if goal < _height else RISE_SPEED
		_height = move_toward(_height, goal, speed * delta)
	_update_visual()


## Rests (sleeps, or hides for night animals by day) or wakes up.
func set_resting(value: bool) -> void:
	if resting == value:
		return
	resting = value
	if not resting:
		_perched = false
		roost_uid = 0
	if state in [State.IDLE, State.MOVE, State.FLEE, State.SLEEP, State.HAPPY, State.ROOST]:
		_enter(_rest_state() if resting else State.IDLE)


## Its perch went away (object removed): settle on the ground instead.
func lose_roost() -> void:
	roost_uid = 0
	_rest_height = 0.0


func is_perched() -> bool:
	return _perched and state == State.SLEEP


## Current height of a flier above its ground point (0 for walkers).
func height() -> float:
	return _height


## Hidden: night animals by day aren't drawn and can't be clicked.
func is_hidden() -> bool:
	return resting and data.activity == CreatureData.Activity.NIGHT


func is_leaving() -> bool:
	return state == State.LEAVE


func leave() -> void:
	if state != State.LEAVE:
		_enter(State.LEAVE)


## Petting / feeding feedback.
func cheer() -> void:
	if state != State.LEAVE:
		_enter(State.HAPPY)


## Counts down its product while awake (DIRECTOR calls this each tick).
func grow_product(seconds: float) -> void:
	if data.product == &"" or product_left <= 0.0 or resting:
		return
	product_left = maxf(0.0, product_left - seconds)
	if product_left <= 0.0:
		queue_redraw()


func has_product() -> bool:
	return data.product != &"" and product_left == 0.0


## Takes the ready product (the next one starts growing). Returns its item id.
func take_product() -> StringName:
	if not has_product():
		return &""
	product_left = data.product_seconds
	queue_redraw()
	return data.product


## Point to click on and to anchor popups (the body, not the feet).
func body_center() -> Vector2:
	return position + Vector2(0, ArtScale.world(_sprite.offset.y + data.frame_size.y * 0.5) - _height) if _sprite else position


func _enter(new_state: State) -> void:
	state = new_state
	match state:
		State.IDLE:
			_timer = _rng.randf_range(1.0, 3.5)
		State.MOVE:
			_target = pick_target.call() if pick_target.is_valid() else position
			_timer = 6.0
		State.HAPPY:
			_timer = 1.2
		State.FLEE:
			_timer = 1.4
			var away := (position - player.position).normalized() if player else Vector2.RIGHT
			_target = position + away * 48.0
		State.ROOST:
			_timer = 12.0
			var roost: Vector3 = pick_roost.call() if pick_roost.is_valid() else Vector3.INF
			if roost.is_finite():
				_target = Vector2(roost.x, roost.y)
				_rest_height = roost.z
			else:
				_target = _exact
				_rest_height = 0.0
		State.SLEEP:
			if _flies() and not _perched:
				# Got here without reaching a perch: settle where it is.
				_perched = true
				if _exact.distance_to(_target) > 3.0:
					roost_uid = 0
					_rest_height = 0.0


## Fliers that sleep in the open first fly to a perch; the rest just sleep.
func _rest_state() -> State:
	if _flies() and not _perched and not is_hidden():
		return State.ROOST
	return State.SLEEP


## Legends soar high above everything; small fliers flutter low.
func _flight_height() -> float:
	return LEGEND_FLIGHT_HEIGHT if data.legendary else FLIGHT_HEIGHT


func _flies() -> bool:
	return data.movement == CreatureData.Movement.AIR


func _check_flee() -> bool:
	if not data.skittish or player == null or resting:
		return false
	if Input.is_action_pressed(&"run") and player.velocity.length() > 60.0 \
			and player.position.distance_to(position) < FLEE_RADIUS:
		_enter(State.FLEE)
		return true
	return false


func _walk(delta: float, speed: float) -> void:
	var to := _target - _exact
	if to.length() < 1.5 or _timer <= 0.0:
		_enter(State.SLEEP if state == State.ROOST else State.IDLE)
		return
	var step := to.limit_length(speed * delta)
	var next := _exact + step
	if data.movement != CreatureData.Movement.AIR and walkable.is_valid() and not walkable.call(next):
		_enter(State.IDLE)
		return
	_exact = next
	position = _exact.round()
	if absf(step.x) > 0.01:
		_sprite.flip_h = step.x < 0.0


func _update_visual() -> void:
	visible = not is_hidden() or state == State.LEAVE
	var row := ROW_IDLE
	var fps := 4.0
	match state:
		State.MOVE, State.FLEE, State.ROOST:
			row = ROW_MOVE
			fps = 10.0 if data.movement == CreatureData.Movement.AIR else 8.0
		State.SLEEP:
			row = ROW_SLEEP
			fps = 1.5
		State.HAPPY:
			row = ROW_HAPPY
			fps = 8.0
	if data.movement == CreatureData.Movement.AIR and row == ROW_IDLE:
		fps = 7.0     # fliers keep flapping while hovering
	_sprite.frame = row * CreatureData.FRAMES + int(_anim_time * fps) % CreatureData.FRAMES
	var bob := 0.0
	if _flies() and state != State.SLEEP:
		bob = sin(_anim_time * 2.4) * 1.5 * clampf(_height / _flight_height(), 0.0, 1.0)
	_sprite.position.y = -roundf(_height - bob)
	if _light:
		_light.enabled = not resting
	queue_redraw()


func _draw() -> void:
	if data == null:
		return
	# Soft shadow under fliers, "z" over sleepers.
	if _flies() and not is_hidden() and not (is_perched() and _rest_height > 0.0):
		draw_rect(Rect2(Vector2(-2, -1), Vector2(4, 1)), Color(Palette.UI_DARK, 0.25))
	if has_product() and not is_hidden():
		# A small cream bubble with a gold dot: "something to collect".
		var top := Vector2(-2, _sprite.offset.y - _height - 6.0 + roundf(sin(_anim_time * 3.0))).round()
		draw_rect(Rect2(top - Vector2(1, 1), Vector2(6, 6)), Palette.UI_DARK)
		draw_rect(Rect2(top, Vector2(4, 4)), Palette.UI_LIGHT_CREAM)
		draw_rect(Rect2(top + Vector2(1, 1), Vector2(2, 2)), Palette.GOLD)
	if state == State.SLEEP and not is_hidden():
		var t := fmod(_anim_time, 2.0) / 2.0
		var c := Color(Palette.UI_LIGHT_CREAM, 1.0 - t)
		var p := Vector2(4.0 + t * 2.0, _sprite.offset.y - _height - 3.0 - t * 6.0).round()
		# A tiny 3x3 pixel "z".
		draw_rect(Rect2(p, Vector2(3, 1)), c)
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(1, 1)), c)
		draw_rect(Rect2(p + Vector2(0, 2), Vector2(3, 1)), c)


static func _glow_texture() -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = 48
	g.height = 48
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	g.gradient = grad
	return g


func to_dict() -> Dictionary:
	var d := {"id": String(data.id), "x": position.x, "y": position.y}
	if rare:
		d["rare"] = true
	if nickname != "":
		d["name"] = nickname
	if data.product != &"":
		d["product"] = snappedf(product_left, 0.1)
	return d


## Display name: the player's name for it, else the species (the rare
## colouring has its own).
func display_name() -> String:
	return nickname if nickname != "" else data.display_name(rare)


const NAME_MAX := 14


## Cleans up a typed name: trimmed, no control characters, short.
static func clean_name(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		if ch.unicode_at(0) >= 32:
			out += ch
	return out.substr(0, NAME_MAX).strip_edges()
