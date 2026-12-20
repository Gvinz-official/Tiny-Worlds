class_name TutorialDirector
extends Node
## Runs the island spirit: watches the game for the current tutorial step,
## shows its line in the bubble, sends the spirit to what it talks about and
## pays a little for every step. After the tutorial the spirit drops by now
## and then with a hint about a creature not met yet.

signal message(text: String)

const TICK := 0.25
## Seconds of play between creature hints after the tutorial.
const HINT_EVERY := 240.0
const HINT_FIRST := 90.0
const HINT_LINGER := 9.0
## Key names shown in each step's goal line (they follow rebinding).
const STEP_KEYS := {
	&"walk": [&"move_up", &"move_left", &"move_down", &"move_right"],
	&"clear": [&"interact"],
	&"build": [&"toggle_build_mode"],
	&"butterfly": [&"toggle_build_mode"],
	&"board": [&"interact", &"quests"],
}

var objects: ObjectLayer
var player: Player
## Returns the island's creatures (the spirit flies to one for "pet").
var creatures: Callable
var spirit := Spirit.new()
var bubble: SpiritBubble
var building := false
var rng := RandomNumberGenerator.new()

var _tick := 0.0
var _moved := 0.0
var _last_pos := Vector2(NAN, NAN)
var _board_opened := 0
var _hint_left := HINT_FIRST
var _shown_step: StringName = &""


func _ready() -> void:
	rng.randomize()
	Events.play_mode_changed.connect(func(m: int) -> void: building = m == 1)
	Events.locale_changed.connect(func(_l: String) -> void: _refresh_text(true))


## [param hud] receives the bubble; [param world_parent] the spirit.
func setup(object_layer: ObjectLayer, the_player: Player, hud: Node, world_parent: Node) -> void:
	objects = object_layer
	player = the_player
	bubble = SpiritBubble.new()
	bubble.name = &"SpiritBubble"
	hud.add_child(bubble)
	bubble.skip_requested.connect(skip)
	spirit.name = &"Spirit"
	spirit.player = player
	world_parent.add_child(spirit)
	spirit.snap()
	_refresh_text(true)


## The notice board window was opened (the tutorial's last step).
func board_opened() -> void:
	_board_opened += 1


func tutorial() -> Tutorial:
	return GameSession.tutorial


func skip() -> void:
	if not tutorial().is_active():
		return
	tutorial().skip()
	bubble.say(tr(&"TUT_SKIPPED"), "", "", 4.0)
	spirit.target = Vector2(NAN, NAN)
	_shown_step = &""


## What the tutorial looks at right now.
func facts() -> Dictionary:
	var flowers := 0
	var trees := 0
	if objects:
		for obj in objects.objects():
			var def := Database.placeable(obj.id)
			if def == null or def is ObstacleData:
				continue
			if def.category == &"flowers" or def.eco_tags.has("flowers"):
				flowers += 1
			if def.eco_tags.has("shade") or def.eco_tags.has("forest"):
				trees += 1
	return {
		&"moved": _moved,
		&"cleared": GameSession.stat(&"cleared"),
		&"building": 1 if building else 0,
		&"flowers": flowers,
		&"trees": trees,
		&"species": GameSession.discovered.size(),
		&"petted": GameSession.stat(&"petted"),
		&"board": _board_opened,
	}


func _process(delta: float) -> void:
	if get_tree().paused or player == null:
		return
	if not is_nan(_last_pos.x):
		_moved += minf(player.position.distance_to(_last_pos), 8.0)
	_last_pos = player.position
	_tick -= delta
	if _tick > 0.0:
		return
	var step_time := TICK - _tick
	_tick = TICK
	if tutorial().is_active():
		if tutorial().check(facts(), step_time):
			_on_step_done()
		else:
			_refresh_text(false)  # keys may have been rebound
		spirit.target = _target_for(tutorial().current())
		spirit.shown = tutorial().is_active() or bubble.visible
	else:
		if _shown_step != &"":
			# The tutorial ended some other way: drop its leftover line.
			_shown_step = &""
			bubble.close()
		spirit.target = Vector2(NAN, NAN)
		spirit.shown = bubble.visible
		_hints(step_time)


func _on_step_done() -> void:
	GameSession.wallet.add(&"leaves", Tutorial.STEP_LEAVES)
	if tutorial().finished:
		GameSession.grant(Tutorial.DONE_REWARDS)
		bubble.say(tr(&"TUT_DONE_SAY"), tr(&"TUT_DONE_GOAL") % GoalsWindow.rewards_text(Tutorial.DONE_REWARDS), "", HINT_LINGER)
		_shown_step = &""
		_hint_left = HINT_EVERY
		return
	message.emit(tr(&"TUT_STEP_DONE") % Tutorial.STEP_LEAVES)
	_refresh_text(true)


## Shows the current step's line (typed out again only when the step changed).
func _refresh_text(retype: bool) -> void:
	if bubble == null or not tutorial().is_active():
		return
	var id := tutorial().current()
	var goal := _goal_text(id)
	if id == _shown_step and not retype:
		bubble.set_goal(goal)
		return
	_shown_step = id
	var step_text := "%d / %d" % [tutorial().step + 1, Tutorial.STEPS.size()]
	bubble.say(tr(StringName("TUT_%s_SAY" % String(id).to_upper())), goal, step_text)


func _goal_text(id: StringName) -> String:
	var goal_key := StringName("TUT_%s_GOAL" % String(id).to_upper())
	if Touch.enabled and tr(StringName(String(goal_key) + "_TOUCH")) != String(goal_key) + "_TOUCH":
		goal_key = StringName(String(goal_key) + "_TOUCH")
	var goal := tr(goal_key)
	var keys: Array = STEP_KEYS.get(id, [])
	if keys.is_empty():
		return "→ " + goal
	var names: Array = []
	for action: StringName in keys:
		names.append(Touch.key_label(action))
	if id == &"walk" and Touch.enabled:
		return "→ " + goal % names[0]
	if id == &"walk":
		return "→ " + goal % "".join(names)
	return "→ " + goal % names


## Where the spirit flies for a step (NAN: stays with the player).
func _target_for(id: StringName) -> Vector2:
	match id:
		&"clear":
			return _nearest(func(def: PlaceableData) -> bool:
				return def is ObstacleData and GameSession.has_tool((def as ObstacleData).tool))
		&"pet":
			return _nearest_creature()
		&"board":
			return _nearest(func(def: PlaceableData) -> bool: return def.id == GoalsDirector.BOARD_ID)
	return Vector2(NAN, NAN)


func _nearest(pick: Callable) -> Vector2:
	var best := Vector2(NAN, NAN)
	var best_d := INF
	for obj in objects.objects():
		var def := Database.placeable(obj.id)
		if def == null or not pick.call(def):
			continue
		var size := def.footprint_for(obj.rotation)
		var p := (Vector2(obj.cell) + Vector2(size) * 0.5) * IslandRenderer.TILE
		var d := p.distance_squared_to(player.position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _nearest_creature() -> Vector2:
	var best := Vector2(NAN, NAN)
	if not creatures.is_valid():
		return best
	var best_d := INF
	for c: Creature in creatures.call():
		if c.is_hidden():
			continue
		var d := c.position.distance_squared_to(player.position)
		if d < best_d:
			best_d = d
			best = c.body_center() + Vector2(0, 8)
	return best


## After the tutorial: now and then a hint about a creature not met yet.
func _hints(delta: float) -> void:
	if building or not bool(Settings.get_value(&"show_hints")):
		return
	_hint_left -= delta
	if _hint_left > 0.0:
		return
	_hint_left = HINT_EVERY
	var line := combo_line(rng, objects) if rng.randf() < 0.5 else ""
	if line.is_empty():
		line = hint_line(rng)
	if not line.is_empty():
		bubble.say(line, "", "", HINT_LINGER)


## A riddle about a secret combination not found yet; if one is a single
## piece away, the spirit says so. Empty when all are found.
static func combo_line(random: RandomNumberGenerator, layer: ObjectLayer) -> String:
	var unfound: Array[Dictionary] = []
	for c: Dictionary in Combos.LIST:
		if not GameSession.combos_found.has(c.id):
			unfound.append(c)
	if unfound.is_empty():
		return ""
	if layer:
		for c in unfound:
			var lack := Combos.missing(c, layer, null if c.has("water") or c.has("sand") else null)
			var n := 0
			for k: Variant in lack:
				n += int(lack[k])
			if n == 1 and not c.has("water") and not c.has("sand"):
				return TranslationServer.translate(&"SPIRIT_COMBO_CLOSE") % TranslationServer.translate(
					&"COMBO_" + String(c.id).to_upper() + "_RIDDLE")
	var pick: Dictionary = unfound[random.randi() % unfound.size()]
	return TranslationServer.translate(&"SPIRIT_COMBO") % TranslationServer.translate(
		&"COMBO_" + String(pick.id).to_upper() + "_RIDDLE")


## A hint about a random species the island hasn't seen (empty: met them all).
static func hint_line(random: RandomNumberGenerator) -> String:
	var unmet: Array[CreatureData] = []
	for s in Database.all_creatures():
		if not GameSession.is_discovered(s.id) and not String(s.hint_key).is_empty():
			unmet.append(s)
	if unmet.is_empty():
		return ""
	var s := unmet[random.randi() % unmet.size()]
	return TranslationServer.translate(&"SPIRIT_HINT") % TranslationServer.translate(s.hint_key)
