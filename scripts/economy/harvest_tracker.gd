class_name HarvestTracker
extends RefCounted
## When each gatherable object is ripe again. Pure data. Time is the island's
## play clock (seconds played), so closing the game pauses growth; offline
## growth arrives with offline progress in milestone 10.

## uid -> play-clock second when it is ripe
var _ready_at: Dictionary = {}


## A new plant starts growing: ripe after [param seconds].
func start(uid: int, now: float, seconds: float) -> void:
	_ready_at[uid] = now + seconds


func forget(uid: int) -> void:
	_ready_at.erase(uid)


func is_tracked(uid: int) -> bool:
	return _ready_at.has(uid)


func is_ready(uid: int, now: float) -> bool:
	return _ready_at.has(uid) and now >= float(_ready_at[uid])


## Seconds until ripe (0 when ready, -1 when unknown).
func time_left(uid: int, now: float) -> float:
	if not _ready_at.has(uid):
		return -1.0
	return maxf(0.0, float(_ready_at[uid]) - now)


func uids() -> Array:
	return _ready_at.keys()


## Saved as seconds left, so the play clock's absolute value doesn't matter.
func to_dict(now: float) -> Dictionary:
	var d := {}
	for uid: int in _ready_at:
		d[str(uid)] = snappedf(time_left(uid, now), 0.1)
	return d


func load_dict(data: Dictionary, now: float, max_seconds: float = 3600.0) -> void:
	_ready_at.clear()
	for key: Variant in data:
		var v: Variant = data[key]
		if not (key is String and (key as String).is_valid_int() and (v is int or v is float)):
			continue
		_ready_at[int(key)] = now + clampf(float(v), 0.0, max_seconds)
