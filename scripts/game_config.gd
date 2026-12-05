class_name GameConfig
extends RefCounted
## Settings chosen on the start screen, read by the game when it starts.

static var settings: Dictionary = {}
## Set before loading Main.tscn to restore a saved game instead of starting a new one.
static var load_data: Dictionary = {}

const SAVE_AUTO := "user://autosave.sav"
const SAVE_SLOTS := ["user://save1.sav", "user://save2.sav", "user://save3.sav"]


static func read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	f.get_line()  # meta line
	var rest := f.get_buffer(f.get_length() - f.get_position()).get_string_from_utf8()
	var v = str_to_var(rest)
	return v if v is Dictionary else {}


static func save_meta(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var v = JSON.parse_string(f.get_line())
	return v if v is Dictionary else {}


static func get_settings() -> Dictionary:
	var d := {
		"civ": "egypt", "leader": 0,
		"opponents": ["random", "random"],
		"difficulty": "hunter", "map_type": "continents", "map_size": "medium",
	}
	for k in settings:
		d[k] = settings[k]
	return d
