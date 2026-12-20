extends Node
## Save slots, autosave and save-on-quit.
##
## The island scene registers [member provider] (a Callable returning the
## game data Dictionary) while it is running; SaveManager decides when to
## save. Loading: the menu calls [method start_game] and the island scene
## asks [method take_pending] in its _ready().

signal saved(slot: int)
signal save_failed(slot: int, error: int)
## A slot was loaded from a backup because newer files were damaged.
signal restored_from_backup(slot: int, source: String)

const SLOT_COUNT := 3
const AUTOSAVE_SECONDS := 120.0
const SAVE_ROOT := "user://saves"

## Slot of the running game (1..SLOT_COUNT), 0 when none.
var current_slot := 0
## () -> Dictionary. Set by the island scene, cleared when it leaves.
var provider: Callable
## Overridable for tests.
var save_root := SAVE_ROOT

## True when the last loaded slot came from a backup file (the island scene
## tells the player once and clears it).
var restored_backup := false

var _pending: Dictionary = {}
## Choices from the character editor for the next new island:
## {"appearance": CharacterAppearance, "name": String}. Taken once.
var new_island: Dictionary = {}
var _autosave_left := AUTOSAVE_SECONDS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Close requests are handled here so the game can save first.
	get_tree().set_auto_accept_quit(false)


func _process(delta: float) -> void:
	if current_slot == 0 or not provider.is_valid() or get_tree().paused:
		return
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	elif what == NOTIFICATION_APPLICATION_PAUSED and current_slot != 0:
		# A phone may close a backgrounded app without warning: save now.
		save_now()


func slot_dir(slot: int) -> String:
	return save_root.path_join("slot_%d" % slot)


func slot_exists(slot: int) -> bool:
	return SaveFile.exists(slot_dir(slot))


## What the menu shows for a slot: {} when empty, otherwise
## {"saved_at_unix", "summary" (Dictionary), "damaged" (bool), "from_backup" (bool)}.
func slot_info(slot: int) -> Dictionary:
	if not slot_exists(slot):
		return {}
	var result := SaveFile.read(slot_dir(slot))
	if not result.ok():
		return {"damaged": true}
	var summary: Variant = result.data.get("summary", {})
	if summary is Dictionary and not (summary as Dictionary).has("name"):
		var session: Variant = result.data.get("session", {})
		if session is Dictionary and (session as Dictionary).get("island_name") is String:
			(summary as Dictionary)["name"] = session["island_name"]
	return {
		"saved_at_unix": int(result.header.get("saved_at_unix", 0)),
		"summary": summary if summary is Dictionary else {},
		"damaged": false,
		"from_backup": result.from_backup(),
	}


## Prepares [param slot] for the island scene: loads its data, or marks a new
## game when the slot is empty (or [param fresh] is true). Returns false if
## the slot has files but none of them can be read.
func start_game(slot: int, fresh: bool = false) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		return false
	_pending = {}
	restored_backup = false
	if not fresh and slot_exists(slot):
		var result := SaveFile.read(slot_dir(slot))
		if not result.ok():
			return false
		_pending = result.data
		if result.from_backup():
			restored_backup = true
			restored_from_backup.emit(slot, result.source)
	elif fresh:
		SaveFile.delete(slot_dir(slot))
	current_slot = slot
	_autosave_left = AUTOSAVE_SECONDS
	return true


## Data to start the island with ({} = new game). Can be taken once.
func take_pending() -> Dictionary:
	var data := _pending
	_pending = {}
	return data


## Saves the running game now. Returns OK or an error.
func save_now() -> Error:
	_autosave_left = AUTOSAVE_SECONDS
	if current_slot == 0 or not provider.is_valid():
		return ERR_UNCONFIGURED
	var data: Variant = provider.call()
	if not data is Dictionary:
		return ERR_INVALID_DATA
	var err := SaveFile.write(slot_dir(current_slot), data)
	if err == OK:
		saved.emit(current_slot)
	else:
		push_error("SaveManager: saving slot %d failed (%s)" % [current_slot, error_string(err)])
		save_failed.emit(current_slot, err)
	return err


## Saves [param data] as the current slot and makes it the data the island
## scene starts with next (travelling between islands of the archipelago).
func save_and_reload(data: Dictionary, world_scene: String) -> Error:
	var err := OK
	if current_slot != 0:
		err = SaveFile.write(slot_dir(current_slot), data)
		if err != OK:
			save_failed.emit(current_slot, err)
			return err
	_pending = data
	provider = Callable()
	get_tree().paused = false
	get_tree().change_scene_to_file(world_scene)
	return err


func delete_slot(slot: int) -> void:
	SaveFile.delete(slot_dir(slot))
	if slot == current_slot:
		current_slot = 0


## Saves (if a game runs) and leaves the game to the title screen.
func leave_to_title(title_scene: String) -> void:
	if current_slot != 0:
		save_now()
	provider = Callable()
	current_slot = 0
	get_tree().paused = false
	get_tree().change_scene_to_file(title_scene)


## Saves (if a game runs) and quits the application.
func quit_game() -> void:
	if current_slot != 0:
		save_now()
	Settings.save_to()
	get_tree().quit()
