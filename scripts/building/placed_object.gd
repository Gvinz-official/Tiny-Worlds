class_name PlacedObject
extends RefCounted
## One object standing on the island. Pure data.

var uid := 0
var id: StringName
## Top-left tile of the footprint.
var cell := Vector2i.ZERO
var rotation := 0
var variant := 0


static func create(new_uid: int, def_id: StringName, at: Vector2i, rot: int = 0, var_index: int = 0) -> PlacedObject:
	var o := PlacedObject.new()
	o.uid = new_uid
	o.id = def_id
	o.cell = at
	o.rotation = rot
	o.variant = var_index
	return o


func duplicate_object() -> PlacedObject:
	return PlacedObject.create(uid, id, cell, rotation, variant)


func to_dict() -> Dictionary:
	return {"uid": uid, "id": String(id), "x": cell.x, "y": cell.y, "r": rotation, "v": variant}


## Returns null if [param data] is malformed.
static func from_dict(data: Dictionary) -> PlacedObject:
	for key: String in ["uid", "x", "y", "r", "v"]:
		if not (data.get(key) is int or data.get(key) is float):
			return null
	if not data.get("id") is String:
		return null
	return PlacedObject.create(int(data["uid"]), StringName(data["id"]),
		Vector2i(int(data["x"]), int(data["y"])), int(data["r"]), int(data["v"]))
