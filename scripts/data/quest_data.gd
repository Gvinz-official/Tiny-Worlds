class_name QuestData
extends Resource
## A quest template for the notice board. One .tres per template in
## res://data/quests/. The board rolls a concrete quest (amount, reward)
## from it when a slot is filled.

## &"deliver": hand in [member target] items from the bag.
## &"stat": do something [member target] times (a GameSession stat key)
## after the quest was posted.
@export var kind: StringName = &"deliver"
@export var id: StringName
@export var target: StringName
## Text with %d for the amount (and %s for the item name in deliver quests).
@export var text_key: StringName
@export_range(1, 99) var amount_min := 3
@export_range(1, 99) var amount_max := 8
## Extra amount per two island levels, so quests grow with the island.
@export_range(0, 10) var amount_per_level := 1
## The island level from which the board may post it.
@export_range(1, 10) var min_level := 1
## Relative chance to be picked.
@export_range(1, 100) var weight := 10
## Leaves per unit for stat quests (deliver quests pay by the item's price).
@export_range(0, 1000) var leaves_per_unit := 10


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"":
		errors.append("quest without id")
	if kind != &"deliver" and kind != &"stat":
		errors.append("%s: unknown kind '%s'" % [id, kind])
	if target == &"" or text_key == &"":
		errors.append("%s: target and text_key are required" % id)
	if amount_max < amount_min:
		errors.append("%s: amount_max < amount_min" % id)
	if kind == &"stat" and leaves_per_unit <= 0:
		errors.append("%s: stat quests need leaves_per_unit" % id)
	return errors
