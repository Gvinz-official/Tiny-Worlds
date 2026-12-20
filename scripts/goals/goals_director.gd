class_name GoalsDirector
extends Node
## Goals on the island: the notice board object (E next to it, or J anywhere)
## opens the orders / achievements window; the board refreshes on the wall
## clock; passive income trickles in while playing; offline income is handed
## out once on arrival; earned achievements are announced.

signal prompt_changed(text: String)
signal message(text: String)
## The orders window was opened (the tutorial waits for this).
signal opened()

const BOARD_ID := &"notice_board"
const BOARD_REACH := 14.0
## Passive income is paid out once per this many seconds of play.
const PAY_EVERY := 60.0
const TICK := 1.0

var objects: ObjectLayer
var player: Player
var walking := true: set = set_walking
var window := GoalsWindow.new()
var offline_window := OfflineWindow.new()
var rng := RandomNumberGenerator.new()

var _near_board := false
var _tick := 0.0
var _pay_left := PAY_EVERY
var _earned := 0.0
var _was_ready := false


func _ready() -> void:
	rng.randomize()
	window.name = &"GoalsWindow"
	add_child(window)
	offline_window.name = &"OfflineWindow"
	add_child(offline_window)
	GameSession.achievement_earned.connect(_on_achievement)


func setup(object_layer: ObjectLayer, the_player: Player) -> void:
	objects = object_layer
	player = the_player


func set_walking(value: bool) -> void:
	walking = value
	_set_near(false)


## Puts the board on the island if it has none (new games, old saves): a
## free 2x1 spot close to [param near_tile].
func ensure_board(near_tile: Vector2i) -> void:
	for obj in objects.objects():
		if obj.id == BOARD_ID:
			return
	var def := Database.placeable(BOARD_ID)
	if def == null:
		return
	for r in range(1, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var cell := near_tile + Vector2i(dx, dy)
				if objects.check(def, cell, 0) == ObjectLayer.Result.OK:
					objects.add(PlacedObject.create(objects.next_uid(), BOARD_ID, cell, 0, 0))
					return
	push_warning("GoalsDirector: no room for the notice board")


## Shows "while you were away" once, if the island earned something.
func hand_out_offline() -> void:
	var got := GameSession.collect_offline(rng)
	if not got.is_empty():
		offline_window.show_gifts(float(got["seconds"]), got["rewards"])


func open() -> void:
	window.open()
	opened.emit()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		GameSession.quests.update(GameSession.now())
		var ready := GameSession.quests.any_ready()
		if ready and not _was_ready:
			message.emit(Touch.strip_key_tag(tr(&"QUEST_READY_HINT")))
		_was_ready = ready
	_passive(delta)
	if walking and player and objects:
		_set_near(_board_in_reach())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"quests") or (walking and _near_board and event.is_action_pressed(&"interact")):
		open()
		get_viewport().set_input_as_handled()


func _passive(delta: float) -> void:
	_earned += Income.rate_per_hour(GameSession.harmony, GameSession.island_level) * GameSession.income_bonus() * delta / 3600.0
	_pay_left -= delta
	if _pay_left > 0.0:
		return
	_pay_left = PAY_EVERY
	var leaves := floori(_earned)
	if leaves > 0:
		_earned -= leaves
		GameSession.wallet.add(&"leaves", leaves)


func _board_in_reach() -> bool:
	var probes: Array[Vector2] = [player.front_point(BOARD_REACH), player.front_point(BOARD_REACH * 0.5), player.position]
	for p in probes:
		var cell := Vector2i(floori(p.x / IslandRenderer.TILE), floori(p.y / IslandRenderer.TILE))
		if objects.id_at(cell) == BOARD_ID:
			return true
	return false


func _set_near(value: bool) -> void:
	if value == _near_board:
		return
	_near_board = value
	prompt_changed.emit(tr(&"BOARD_PROMPT") if value else "")


func _on_achievement(a: AchievementData) -> void:
	message.emit(tr(&"ACH_EARNED") % [tr(a.name_key), GoalsWindow.rewards_text(a.rewards())])
