class_name Assets
extends RefCounted
## Central registry for every swappable file: images now, sounds and fonts later.
##
## Code asks for a *logical* asset ("event", "mammoth") and never for a file path.
## art/assets.json maps each kind to a relative path pattern, e.g. "event": "ai/events/{id}.png".
## A file is looked up in this order, first hit wins:
##   1. the active pack in user://packs/<pack>/  (players and modders, no re-export needed)
##   2. the active pack in res://art/packs/<pack>/
##   3. the base art in res://art/
## A missing file returns null and the game falls back to its procedural drawing,
## so any asset can be removed, replaced or added one file at a time.

const REGISTRY := "res://art/assets.json"
const BASE := "res://art/"
const PACK_DIRS := ["user://packs/", "res://art/packs/"]

static var _reg := {}
static var _tex := {}


static func registry() -> Dictionary:
	if _reg.is_empty():
		var f := FileAccess.open(REGISTRY, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_reg = d
		if _reg.is_empty():
			_reg = {"paths": {}, "override": {}}
	return _reg


## Name of the active pack ("" = base art only).
static func pack() -> String:
	return str(GameSettings.get_value("art_pack"))


## All packs found in user://packs/ and res://art/packs/ (folder names).
static func available_packs() -> Array[String]:
	var out: Array[String] = []
	for root in PACK_DIRS:
		var d := DirAccess.open(root)
		if d == null:
			continue
		for n in d.get_directories():
			if not out.has(n):
				out.append(n)
	out.sort()
	return out


## Relative path of an asset, e.g. relative("event", "mammoth") -> "ai/events/mammoth.png".
static func relative(kind: String, id := "") -> String:
	var reg := registry()
	var key := kind + (":" + id if id != "" else "")
	if reg.get("override", {}).has(key):
		return reg.override[key]
	var pat: String = reg.get("paths", {}).get(kind, "")
	return pat.replace("{id}", id)


## Every existing file for an asset, base first and the active pack last (for merging data files).
static func layers(kind: String, id := "") -> Array[String]:
	var rel := relative(kind, id)
	var out: Array[String] = []
	if rel == "":
		return out
	if _exists((BASE + rel).simplify_path()):
		out.append((BASE + rel).simplify_path())
	var p := pack()
	if p != "":
		for i in range(PACK_DIRS.size() - 1, -1, -1):
			var full: String = (PACK_DIRS[i] + p + "/" + rel).simplify_path()
			if _exists(full):
				out.append(full)
	return out


## The file that wins for an asset, or "" if none exists.
static func path(kind: String, id := "") -> String:
	var l := layers(kind, id)
	return l[l.size() - 1] if not l.is_empty() else ""


## The texture for an asset, or null so the caller can fall back to drawing.
static func texture(kind: String, id := "") -> Texture2D:
	var key := kind + ":" + id
	if not _tex.has(key):
		_tex[key] = _load_tex(path(kind, id))
	return _tex[key]


## Data files (JSON) merged over all layers: the pack only needs to list what it changes.
static func json_merged(kind: String, id := "") -> Dictionary:
	var out := {}
	for full in layers(kind, id):
		var f := FileAccess.open(full, FileAccess.READ)
		if f == null:
			continue
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			out.merge(d, true)
	return out


## Forget everything loaded, e.g. after switching packs.
static func refresh() -> void:
	_reg.clear()
	_tex.clear()
	Art.clear_cache()


static func _exists(full: String) -> bool:
	if full.begins_with("res://"):
		return ResourceLoader.exists(full) or FileAccess.file_exists(full)
	return FileAccess.file_exists(full)


static func _load_tex(full: String) -> Texture2D:
	if full == "":
		return null
	if full.begins_with("res://") and ResourceLoader.exists(full):
		return load(full)
	# files outside the project (user://) are loaded directly, so packs work in an exported game too
	var img := Image.load_from_file(full)
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
