class_name SaveFile
extends RefCounted
## Reading and writing one save slot directory. No game knowledge here:
## it stores a Dictionary safely and gives it back.
##
## File layout (UTF-8 text, two parts separated by the first newline):
##   line 1: header JSON {format_version, game_version, saved_at_unix, checksum}
##   rest:   the data JSON, exactly as hashed
## The checksum is the SHA-256 of the data text. It detects damaged files;
## it is not an anti-cheat.
##
## Writing is atomic: the new save goes to save.tmp and is read back; only
## then the backups rotate (bak1 -> bak2, save -> bak1) and tmp becomes the
## save. A crash at any point leaves at least one readable file.
## Reading tries save, then bak1, then bak2.

const FORMAT_VERSION := 1
const MAIN := "save.json"
const BAK1 := "save.bak1.json"
const BAK2 := "save.bak2.json"
const TMP := "save.tmp"
const SOURCES: Array[String] = [MAIN, BAK1, BAK2]

## Upgrades for old saves: format_version -> Callable(data: Dictionary) -> Dictionary
## that returns the data in format_version + 1. Add one entry per format bump.
const MIGRATIONS := {}


class ReadResult:
	extends RefCounted
	## The game data, or empty when nothing could be read.
	var data: Dictionary = {}
	## Header of the file that was used.
	var header: Dictionary = {}
	## Which file was used: "save.json", a backup name, or "" if none.
	var source := ""
	## Files that exist but were damaged (skipped).
	var damaged: Array[String] = []

	func ok() -> bool:
		return source != ""

	func from_backup() -> bool:
		return ok() and source != MAIN


## Saves [param data] into [param dir]. Returns OK or an error code; on error
## the previous save and backups are untouched.
static func write(dir: String, data: Dictionary, migrations: Dictionary = MIGRATIONS) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	var body := JSON.stringify(data)
	var header := {
		"format_version": FORMAT_VERSION,
		"game_version": str(ProjectSettings.get_setting("application/config/version", "0.0.0")),
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"checksum": body.sha256_text(),
	}
	var tmp := dir.path_join(TMP)
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(header) + "\n" + body)
	file.close()
	# Read back before touching the real save.
	var check := _read_one(tmp, migrations)
	if check.is_empty():
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT
	var main := dir.path_join(MAIN)
	var bak1 := dir.path_join(BAK1)
	var bak2 := dir.path_join(BAK2)
	if FileAccess.file_exists(bak1):
		if FileAccess.file_exists(bak2):
			DirAccess.remove_absolute(bak2)
		DirAccess.rename_absolute(bak1, bak2)
	if FileAccess.file_exists(main):
		DirAccess.rename_absolute(main, bak1)
	return DirAccess.rename_absolute(tmp, main)


## Reads the newest usable file of [param dir].
static func read(dir: String, migrations: Dictionary = MIGRATIONS) -> ReadResult:
	var result := ReadResult.new()
	for name in SOURCES:
		var path := dir.path_join(name)
		if not FileAccess.file_exists(path):
			continue
		var parsed := _read_one(path, migrations)
		if parsed.is_empty():
			result.damaged.append(name)
			continue
		result.header = parsed["header"]
		result.data = parsed["data"]
		result.source = name
		return result
	return result


## Header only (for slot cards), or {} if the main file is missing/damaged.
static func read_header(dir: String) -> Dictionary:
	var result := read(dir)
	return result.header if result.ok() else {}


static func exists(dir: String) -> bool:
	for name in SOURCES:
		if FileAccess.file_exists(dir.path_join(name)):
			return true
	return false


## Removes the save and its backups.
static func delete(dir: String) -> void:
	for name in SOURCES + [TMP]:
		var path := dir.path_join(name)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Applies migrations from [param from_version] up to FORMAT_VERSION.
## Returns {} if a step is missing or fails.
static func migrate(data: Dictionary, from_version: int, migrations: Dictionary = MIGRATIONS,
		target_version: int = FORMAT_VERSION) -> Dictionary:
	var version := from_version
	var current := data
	while version < target_version:
		if not migrations.has(version):
			push_warning("SaveFile: no migration from format %d" % version)
			return {}
		var next: Variant = (migrations[version] as Callable).call(current)
		if not next is Dictionary:
			return {}
		current = next
		version += 1
	return current


## {"header": {...}, "data": {...}} or {} when the file is unusable.
static func _read_one(path: String, migrations: Dictionary) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var split := text.find("\n")
	if split <= 0:
		return {}
	var header: Variant = JSON.parse_string(text.substr(0, split))
	var body := text.substr(split + 1)
	if not header is Dictionary:
		return {}
	var h: Dictionary = header
	if h.get("checksum") != body.sha256_text():
		return {}
	var version_v: Variant = h.get("format_version")
	if not (version_v is int or version_v is float):
		return {}
	var version := int(version_v)
	if version > FORMAT_VERSION:
		# Made by a newer game: refuse rather than damage it.
		return {}
	var data: Variant = JSON.parse_string(body)
	if not data is Dictionary:
		return {}
	var migrated := migrate(data, version, migrations)
	if migrated.is_empty() and not (data as Dictionary).is_empty():
		return {}
	return {"header": h, "data": migrated}
