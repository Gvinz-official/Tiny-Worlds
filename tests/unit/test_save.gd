extends TestCase

const DIR := "user://test_saves/slot_x"

var save_manager: Node


func before_each() -> void:
	SaveFile.delete(DIR)
	save_manager = Engine.get_main_loop().root.get_node("SaveManager")


func after_each() -> void:
	SaveFile.delete(DIR)


func _corrupt(name: String, how: String) -> void:
	var path := DIR.path_join(name)
	var text := FileAccess.get_file_as_string(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	match how:
		"truncate":
			f.store_string(text.substr(0, text.length() / 2))
		"flip":
			f.store_string(text.replace("\"v\":1", "\"v\":7"))
		_:
			f.store_string("garbage")
	f.close()


func test_roundtrip_and_header() -> void:
	assert_eq(SaveFile.write(DIR, {"a": 1, "b": [1, 2], "s": "привет"}), OK)
	var r := SaveFile.read(DIR)
	assert_true(r.ok())
	assert_eq(r.source, SaveFile.MAIN)
	assert_eq(r.data["s"], "привет")
	assert_eq(int(r.header["format_version"]), SaveFile.FORMAT_VERSION)
	assert_true(int(r.header["saved_at_unix"]) > 1_600_000_000)
	assert_false(FileAccess.file_exists(DIR.path_join(SaveFile.TMP)), "no temp file left")


func test_backups_rotate() -> void:
	for i in 4:
		SaveFile.write(DIR, {"n": i})
	var main := SaveFile.read(DIR)
	assert_eq(int(main.data["n"]), 3)
	_corrupt(SaveFile.MAIN, "garbage")
	var r := SaveFile.read(DIR)
	assert_eq(r.source, SaveFile.BAK1)
	assert_eq(int(r.data["n"]), 2)
	assert_true(r.from_backup())
	assert_eq(r.damaged, [SaveFile.MAIN] as Array[String])
	_corrupt(SaveFile.BAK1, "truncate")
	r = SaveFile.read(DIR)
	assert_eq(r.source, SaveFile.BAK2)
	assert_eq(int(r.data["n"]), 1)


func test_checksum_catches_edited_body() -> void:
	SaveFile.write(DIR, {"v": 1})
	SaveFile.write(DIR, {"v": 1})
	_corrupt(SaveFile.MAIN, "flip")
	var r := SaveFile.read(DIR)
	assert_eq(r.source, SaveFile.BAK1, "edited body is rejected")


func test_everything_damaged_reads_nothing() -> void:
	SaveFile.write(DIR, {"v": 1})
	_corrupt(SaveFile.MAIN, "garbage")
	var r := SaveFile.read(DIR)
	assert_false(r.ok())
	assert_true(SaveFile.exists(DIR))


func test_newer_format_is_refused() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var body := JSON.stringify({"x": 1})
	var header := {"format_version": SaveFile.FORMAT_VERSION + 1, "checksum": body.sha256_text()}
	var f := FileAccess.open(DIR.path_join(SaveFile.MAIN), FileAccess.WRITE)
	f.store_string(JSON.stringify(header) + "\n" + body)
	f.close()
	assert_false(SaveFile.read(DIR).ok())


func test_migration_chain() -> void:
	var steps := {
		1: func(d: Dictionary) -> Dictionary: d["coins"] = 0; return d,
		2: func(d: Dictionary) -> Dictionary: d["leaves"] = d["coins"]; d.erase("coins"); return d,
	}
	var out := SaveFile.migrate({"x": 1}, 1, steps, 3)
	assert_eq(out, {"x": 1, "leaves": 0})
	assert_eq(SaveFile.migrate({"x": 1}, 1, {1: steps[1]}, 3), {}, "missing step fails")
	assert_eq(SaveFile.migrate({"x": 1}, 3, steps, 3), {"x": 1}, "current version untouched")


func test_island_roundtrip_through_file() -> void:
	var island := IslandState.create_new(99)
	island.unlock_plot(Vector2i(5, 3))
	var objects := ObjectLayer.new(island, Database.placeable)
	var terrain := TerrainLayer.new(island)
	terrain.objects = objects
	objects.terrain = terrain
	terrain.paint(Vector2i(28, 28), TerrainLayer.Type.WATER)
	terrain.paint(Vector2i(29, 28), TerrainLayer.Type.PATH_STONE)
	objects.add(PlacedObject.create(objects.next_uid(), &"lily", Vector2i(28, 28), 0, 2))
	objects.add(PlacedObject.create(objects.next_uid(), &"bench", Vector2i(30, 30), 1, 0))
	objects.add(PlacedObject.create(objects.next_uid(), &"stump", Vector2i(24, 24), 0, 1))
	var player: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.position = Vector2(400, 410)
	var cycle := DayNightCycle.new()
	cycle.day = 4
	cycle.time_seconds = 700.0
	var data := IslandSave.collect(island, terrain, objects, player, cycle, 3725.0)
	assert_eq(SaveFile.write(DIR, data), OK)
	var back := SaveFile.read(DIR).data

	var island2 := IslandSave.island_from(back)
	assert_eq(island2.to_dict(), island.to_dict())
	var objects2 := ObjectLayer.new(island2, Database.placeable)
	var terrain2 := TerrainLayer.new(island2)
	terrain2.objects = objects2
	objects2.terrain = terrain2
	assert_eq(terrain2.load_array(IslandSave.array_of(back, "terrain")), 0)
	assert_eq(objects2.load_array(IslandSave.array_of(back, "objects")), 0)
	assert_eq(terrain2.cells(), terrain.cells())
	assert_eq(JSON.stringify(_sorted(objects2.to_array())), JSON.stringify(_sorted(objects.to_array())))
	assert_eq(objects2.count(), 2, "stump doesn't count toward the limit")
	var summary := IslandSave.dict_of(back, "summary")
	assert_eq(int(summary["day"]), 4)
	assert_eq(int(summary["plots"]), 10)
	assert_eq(IslandSave.number_of(back, "playtime", 0), 3725.0)
	player.free()
	cycle.free()


func test_save_manager_slots() -> void:
	var old_root: String = save_manager.save_root
	save_manager.save_root = "user://test_saves/manager"
	for s in range(1, 4):
		save_manager.delete_slot(s)
	assert_true(save_manager.slot_info(2).is_empty())
	assert_true(save_manager.start_game(2))
	assert_eq(save_manager.take_pending(), {}, "empty slot = new game")
	save_manager.provider = func() -> Dictionary: return {"summary": {"day": 3, "plots": 9, "objects": 5, "playtime": 125.0}}
	assert_eq(save_manager.save_now(), OK)
	var info: Dictionary = save_manager.slot_info(2)
	assert_eq(int(info["summary"]["day"]), 3)
	assert_false(info["damaged"])
	assert_true(save_manager.start_game(2))
	assert_eq(int(save_manager.take_pending()["summary"]["objects"]), 5)
	assert_eq(save_manager.take_pending(), {}, "pending is taken once")
	assert_false(save_manager.start_game(4), "no slot 4")
	save_manager.delete_slot(2)
	assert_false(save_manager.slot_exists(2))
	assert_eq(save_manager.current_slot, 0)
	save_manager.provider = Callable()
	save_manager.save_root = old_root


func test_slot_texts() -> void:
	TranslationServer.set_locale("en")
	assert_true(SlotMenu.slot_text(1, {}).contains("empty"))
	var t := SlotMenu.slot_text(2, {"saved_at_unix": 1_700_000_000, "summary": {"day": 5, "plots": 9, "objects": 12, "playtime": 3900.0}})
	assert_true(t.contains("Day 5"), t)
	assert_true(t.contains("1 h 5 min"), t)
	assert_true(SlotMenu.slot_text(3, {"damaged": true}).contains("damaged"))


static func _sorted(a: Array) -> Array:
	var c := a.duplicate()
	c.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["uid"]) < int(y["uid"]))
	return c
