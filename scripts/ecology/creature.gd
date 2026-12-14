class_name Creature
extends Node2D
## One animal on the island. A small state machine:
##   ARRIVE (fade in) -> IDLE <-> MOVE, SLEEP when its species rests,
##   HAPPY after petting, FLEE from a running player (skittish species),
##   LEAVE (fade out, then freed).
## Movement is simple: walk straight to a target inside its zone; ground
## animals ask [member walkable] before each step, fliers ignore obstacles.
## Origin = feet (ground) or shadow point (air), so y-sorting works.

enum State { ARRIVE, IDLE, MOVE, SLEEP, HAPPY, FLEE, LEAVE }

const ROW_IDLE := 0
const ROW_MOVE := 1
const ROW_SLEEP := 2
const ROW_HAPPY := 3
const FADE_SECONDS := 0.8
const FLEE_RADIUS := 44.0
const FLIGHT_HEIGHT := 9.0

var data: CreatureData
## (Vector2) -> bool for ground animals.
var walkable: Callable
## () -> Vector2: a random point in this creature's zone.
var pick_target: Callable
## () -> Player (for fleeing). Optional.
var player: Player
var state: State = State.ARRIVE
var resting := false: set = set_resting
## Play-clock second until which petting gives nothing.
var pet_ready_at := 0.0

var _sprite: Sprite2D
var _light: PointLight2D
var _target := Vector2.ZERO
var _timer := 0.0
var _anim_time := 0.0
var _rng := RandomNumberGenerator.new()
var _exact := Vector2.ZERO


func setup(species: CreatureData, at: Vector2) -> void:
	data = species
	position = at.round()
	_exact = at


func _ready() -> void:
	_rng.randomize()
	_sprite = Sprite2D.new()
	_sprite.texture = data.texture
	_sprite.hframes = CreatureData.FRAMES
	_sprite.vframes = CreatureData.ROWS
	_sprite.centered = false
	_sprite.offset = Vector2(-data.frame_size.x * 0.5, -data.frame_size.y)
	if data.movement == CreatureData.Movement.AIR:
		_sprite.offset.y -= FLIGHT_HEIGHT
	add_child(_sprite)
	if data.glows:
		_light = PointLight2D.new()
		_light.texture = _glow_texture()
		_light.color = Palette.FLOWER_YELLOW
		_light.energy = 0.9
		_light.position = Vector2(0, _sprite.offset.y + data.frame_size.y * 0.6)
		add_child(_light)
	modulate.a = 0.0
	_anim_time = _rng.randf() * 2.0
	_enter(State.ARRIVE)


func _process(delta: float) -> void:
	_anim_time += delta
	_timer -= delta
	match state:
		State.ARRIVE:
			modulate.a = minf(1.0, modulate.a + delta / FADE_SECONDS)
			if modulate.a >= 1.0:
				_enter(State.SLEEP if resting else State.IDLE)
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
		State.HAPPY:
			if _timer <= 0.0:
				_enter(State.SLEEP if resting else State.IDLE)
		State.SLEEP:
			pass
		State.LEAVE:
			modulate.a -= delta / FADE_SECONDS
			if modulate.a <= 0.0:
				queue_free()
	_update_visual()


## Rests (sleeps, or hides for night animals by day) or wakes up.
func set_resting(value: bool) -> void:
	if resting == value:
		return
	resting = value
	if state in [State.IDLE, State.MOVE, State.FLEE, State.SLEEP, State.HAPPY]:
		_enter(State.SLEEP if resting else State.IDLE)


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


## Point to click on and to anchor popups (the body, not the feet).
func body_center() -> Vector2:
	return position + Vector2(0, _sprite.offset.y + data.frame_size.y * 0.5) if _sprite else position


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
		_enter(State.IDLE)
		return
	var step := to.limit_length(speed * delta)
	var next := _exact + step
	if data.movement == CreatureData.Movement.GROUND and walkable.is_valid() and not walkable.call(next):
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
		State.MOVE, State.FLEE:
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
	if data.movement == CreatureData.Movement.AIR and state != State.SLEEP:
		_sprite.position.y = roundf(sin(_anim_time * 2.4) * 1.5)
	if _light:
		_light.enabled = not resting
	queue_redraw()


func _draw() -> void:
	if data == null:
		return
	# Soft shadow under fliers, "z" over sleepers.
	if data.movement == CreatureData.Movement.AIR and not is_hidden():
		draw_rect(Rect2(Vector2(-2, -1), Vector2(4, 1)), Color(Palette.UI_DARK, 0.25))
	if state == State.SLEEP and not is_hidden():
		var t := fmod(_anim_time, 2.0) / 2.0
		var c := Color(Palette.UI_LIGHT_CREAM, 1.0 - t)
		var p := Vector2(4.0 + t * 2.0, _sprite.offset.y - 3.0 - t * 6.0).round()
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
	return {"id": String(data.id), "x": position.x, "y": position.y}
