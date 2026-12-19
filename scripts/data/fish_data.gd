class_name FishData
extends Resource
## One kind of catch from the island's ponds. One .tres per fish in
## res://data/fish/. The caught thing itself is an ItemData ([member item]),
## so it goes to the bag, sells, and can be asked for on the notice board.

enum When { ANY, DAY, NIGHT }

@export var item: StringName
## Water tiles connected to the spot where the line lands.
@export_range(1, 99) var min_pond := 1
@export var when: When = When.ANY
## Something that must be near the water (an EcologyMap tag), if any.
@export var near_tag: StringName
@export var near_amount := 0.0
@export_range(1, 10) var min_level := 1
## Relative chance among the fish that can bite here.
@export_range(1, 100) var weight := 10
## 0 = easy (wide zone, slow needle) .. 1 = very hard.
@export_range(0.0, 1.0) var difficulty := 0.2
## Not a fish: shows no album entry (a soggy branch, ...).
@export var junk := false
@export var hint_key: StringName


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if item == &"":
		problems.append("fish without item")
	if near_tag != &"" and near_amount <= 0.0:
		problems.append("%s: near_tag needs near_amount" % item)
	return problems
