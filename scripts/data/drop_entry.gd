class_name DropEntry
extends Resource
## One possible reward of a drop table: [member amount_min]..[member amount_max]
## of [member reward] with probability [member chance].

## Currencies: &"leaves", &"stardust", &"diamonds". Items arrive with the
## inventory (milestone 6).
@export var reward: StringName = &"leaves"
@export var amount_min := 1
@export var amount_max := 1
@export_range(0.0, 1.0, 0.00001) var chance := 1.0


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if reward == &"":
		problems.append("drop without reward")
	if amount_min < 1 or amount_max < amount_min:
		problems.append("bad drop amounts for '%s'" % reward)
	return problems
