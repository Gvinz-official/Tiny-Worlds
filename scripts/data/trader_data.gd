class_name TraderData
extends Resource
## A visiting trader. One .tres per trader in res://data/traders/. Comes
## rarely, only when the island meets its conditions, stays one day.

@export var id: StringName
@export var name_key: StringName
## What they say when the shop opens.
@export var greet_key: StringName
## Hint for the album / toast on what they like.
@export var hint_key: StringName
@export var texture: Texture2D
@export_range(1, 10) var min_level := 2
## Conditions on the island: "biome" (StringName of a Harmony biome),
## "water" (water tiles), "bridge" (plank tiles next to water), "species"
## (kinds of animals met). All must hold.
@export var requires: Dictionary = {}
@export var offers: Array[TraderOffer] = []


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or name_key == &"" or texture == null:
		errors.append("trader '%s': id, name_key and texture are required" % id)
	if offers.is_empty():
		errors.append("%s: sells nothing" % id)
	for o in offers:
		if o.count_max < o.count_min:
			errors.append("%s: %s count_max < count_min" % [id, o.item])
		if not Wallet.is_currency(o.currency):
			errors.append("%s: %s has unknown currency" % [id, o.item])
	for k: Variant in requires:
		if not k in ["biome", "water", "bridge", "species", "far_sky"]:
			errors.append("%s: unknown condition '%s'" % [id, k])
	return errors
