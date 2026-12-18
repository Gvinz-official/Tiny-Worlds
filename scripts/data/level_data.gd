class_name LevelData
extends Resource
## One island level. One .tres per level in res://data/levels/. Which items
## a level opens is stored on the items themselves (unlock_level), so adding
## content never means editing this table.

@export_range(1, 99) var level := 1
## Harmony needed to reach this level (level 1 needs 0).
@export var harmony := 0
## Object limit from this level on.
@export var max_objects := 80
## Free plot unlocks granted on reaching it.
@export var plot_tokens := 0
## Tool granted on reaching it (&"axe", &"pickaxe"; empty = none).
@export var tool: StringName
## One-time rewards on reaching it.
@export var leaves := 0
@export var stardust := 0
@export var diamonds := 0


func rewards() -> Array:
	var result: Array = []
	for pair in [[&"leaves", leaves], [&"stardust", stardust], [&"diamonds", diamonds]]:
		if int(pair[1]) > 0:
			result.append({"reward": pair[0], "amount": int(pair[1])})
	return result


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if level == 1 and harmony != 0:
		problems.append("level 1 must need 0 Harmony")
	if max_objects < 1:
		problems.append("max_objects must be positive")
	return problems
