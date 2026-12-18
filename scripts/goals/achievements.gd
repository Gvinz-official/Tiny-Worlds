class_name Achievements
extends RefCounted
## Which achievements are earned. Checking is cheap (a few dozen stat
## lookups), so it simply runs whenever a stat or the collection changes.

var list: Array[AchievementData] = []
var earned: Dictionary = {}    # StringName -> true


func is_earned(id: StringName) -> bool:
	return earned.has(id)


func earned_count() -> int:
	return earned.size()


## Marks and returns achievements whose goal [param stat] now reaches.
func check(stat: Callable) -> Array[AchievementData]:
	var fresh: Array[AchievementData] = []
	for a in list:
		if not earned.has(a.id) and int(stat.call(a.stat)) >= a.goal:
			earned[a.id] = true
			fresh.append(a)
	return fresh


func to_array() -> Array:
	var ids: Array = []
	for id: StringName in earned:
		ids.append(String(id))
	ids.sort()
	return ids


func load_array(data: Variant) -> void:
	earned.clear()
	if not data is Array:
		return
	for id: Variant in data:
		if id is String:
			for a in list:
				if a.id == StringName(id):
					earned[a.id] = true
