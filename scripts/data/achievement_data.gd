class_name AchievementData
extends Resource
## One achievement: reach [member goal] in a GameSession stat. One .tres per
## achievement in res://data/achievements/. Achievements are the main source
## of diamonds.

@export var id: StringName
@export var name_key: StringName
## Text with %d for the goal.
@export var desc_key: StringName
@export var stat: StringName
@export_range(1, 100000) var goal := 1
@export_range(0, 10) var diamonds := 0
@export_range(0, 100) var stardust := 0
## Hidden (name and text show "???") until earned.
@export var secret := false
## Display order inside the list.
@export var order := 0


func rewards() -> Array:
	var result: Array = []
	if stardust > 0:
		result.append({"reward": &"stardust", "amount": stardust})
	if diamonds > 0:
		result.append({"reward": &"diamonds", "amount": diamonds})
	return result


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or stat == &"" or name_key == &"" or desc_key == &"":
		errors.append("achievement '%s': id, stat, name_key and desc_key are required" % id)
	if diamonds + stardust <= 0:
		errors.append("%s: gives no reward" % id)
	return errors
