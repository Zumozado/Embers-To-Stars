class_name Achievements
extends RefCounted
## Achievements are saved between games.

const PATH := "user://achievements.cfg"


static func load_all() -> Dictionary:
	var cf := ConfigFile.new()
	var out := {}
	if cf.load(PATH) == OK:
		for k in cf.get_section_keys("unlocked") if cf.has_section("unlocked") else []:
			out[k] = cf.get_value("unlocked", k, "")
	return out


static func save_unlock(id: String, note: String) -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	cf.set_value("unlocked", id, note)
	cf.save(PATH)
