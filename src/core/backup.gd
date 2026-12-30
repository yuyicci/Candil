class_name Backup
extends RefCounted
## Copies of everything on this device: one by itself before each new version, and a file the person can keep.

const FOLDER: String = "user://copias"
const MAX_COPIES: int = 6
const MAX_FILE: int = 60000000


static func get_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## 1, 0 or -1, comparing "0.10.0" and "0.9.2" number by number.
static func compare_versions(one: String, other: String) -> int:
	for part: int in 3:
		var difference: int = one.get_slice(".", part).to_int() - other.get_slice(".", part).to_int()
		if difference != 0:
			return signi(difference)
	return 0


## Puts the saved table aside, keeping the last few.
static func set_aside(path: String, reason: String) -> void:
	if not FileAccess.file_exists(path):
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute(path, "%s/%d-%s.json" % [FOLDER, int(Time.get_unix_time_from_system()), reason.validate_filename()])
	var copies: PackedStringArray = get_copies()
	for index: int in copies.size() - MAX_COPIES:
		DirAccess.remove_absolute(copies[index])


## Oldest first.
static func get_copies() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for name: String in DirAccess.get_files_at(FOLDER):
			result.append(FOLDER.path_join(name))
	result.sort()
	return result


static func clear_copies() -> void:
	for path: String in get_copies():
		DirAccess.remove_absolute(path)


## Everything needed to go on with another phone: the table, the photos and who this person is.
static func pack(table: Dictionary, token: String) -> String:
	var photos: Dictionary = {}
	for id: String in _photos_in(JSON.stringify(table)):
		photos[id] = Marshalls.raw_to_base64(Photos.read(id))
	return JSON.stringify({"la_mesa": 1, "version": get_version(), "token": token, "table": table, "photos": photos})


## {table, token}, or {} if the text is not a copy of this app.
static func unpack(text: String) -> Dictionary:
	var copy: Variant = JSON.parse_string(text)
	if not copy is Dictionary or not copy.has("la_mesa") or not copy.get("table") is Dictionary or not copy.table.get("characters") is Dictionary:
		return {}
	for bytes: Variant in copy.get("photos", {}).values():
		Photos.store(Marshalls.base64_to_raw(str(bytes)))
	return {"table": copy.table, "token": str(copy.get("token", ""))}


## Also those of the history, so that undoing still finds them.
static func _photos_in(text: String) -> Array:
	var found: Dictionary[String, bool] = {}
	for one: RegExMatch in RegEx.create_from_string("\"([0-9a-f]{64})\"").search_all(text):
		if Photos.has(one.get_string(1)):
			found[one.get_string(1)] = true
	return found.keys()
