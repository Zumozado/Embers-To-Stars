class_name GameSettings
extends RefCounted
## Player settings, saved between games.

const PATH := "user://settings.cfg"
const DEFAULTS := {"anim_speed": 1.0, "edge_scroll": true, "ui_scale": 1.0, "fullscreen": false, "tips": true, "food_numbers": true, "tips_seen": [], "art_pack": ""}

static var values: Dictionary = {}


static func load_all() -> void:
	values = DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in DEFAULTS:
			values[k] = cf.get_value("settings", k, DEFAULTS[k])


static func save_all() -> void:
	var cf := ConfigFile.new()
	for k in values:
		cf.set_value("settings", k, values[k])
	cf.save(PATH)


static func get_value(k: String):
	if values.is_empty():
		load_all()
	return values.get(k, DEFAULTS.get(k))


static func set_value(k: String, v) -> void:
	if values.is_empty():
		load_all()
	values[k] = v
	save_all()
	apply()


## Apply window settings (UI scale, fullscreen).
static func apply() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.root.content_scale_factor = float(get_value("ui_scale"))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if get_value("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)


## Settings controls, shared by the in-game menu and the start screen.
static func build_controls(vb: VBoxContainer, on_change: Callable) -> void:
	var speeds := [["Slow", 0.5], ["Normal", 1.0], ["Fast", 2.0], ["Very fast", 4.0]]
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = "Animation speed"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var o := OptionButton.new()
	for i in speeds.size():
		o.add_item(speeds[i][0])
		if is_equal_approx(float(GameSettings.get_value("anim_speed")), speeds[i][1]):
			o.selected = i
	o.item_selected.connect(func(i): GameSettings.set_value("anim_speed", speeds[i][1]))
	row.add_child(o)
	vb.add_child(row)
	var scales := [["85%", 0.85], ["100%", 1.0], ["115%", 1.15], ["130%", 1.3]]
	var row2 := HBoxContainer.new()
	var l2 := Label.new()
	l2.text = "Interface size"
	l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(l2)
	var o2 := OptionButton.new()
	for i in scales.size():
		o2.add_item(scales[i][0])
		if is_equal_approx(float(GameSettings.get_value("ui_scale")), scales[i][1]):
			o2.selected = i
	o2.item_selected.connect(func(i): GameSettings.set_value("ui_scale", scales[i][1]))
	row2.add_child(o2)
	vb.add_child(row2)
	# graphics pack: folders in user://packs/ or res://art/packs/ that replace any of the base art
	var packs := Assets.available_packs()
	var row3 := HBoxContainer.new()
	var l3 := Label.new()
	l3.text = "Graphics pack"
	l3.tooltip_text = "Put replacement files in a folder under %s (same file names as in art/)." % ProjectSettings.globalize_path("user://packs")
	l3.mouse_filter = Control.MOUSE_FILTER_PASS
	l3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3.add_child(l3)
	var o3 := OptionButton.new()
	o3.add_item("Standard")
	for i in packs.size():
		o3.add_item(packs[i])
		if packs[i] == str(GameSettings.get_value("art_pack")):
			o3.selected = i + 1
	o3.item_selected.connect(func(i):
		GameSettings.set_value("art_pack", "" if i == 0 else packs[i - 1])
		Assets.refresh()
		on_change.call())
	row3.add_child(o3)
	vb.add_child(row3)
	for opt in [["edge_scroll", "Scroll the map at the screen edge"], ["fullscreen", "Fullscreen"], ["tips", "Show tips"], ["food_numbers", "Show food numbers on hexes"]]:
		var cb := CheckBox.new()
		cb.text = opt[1]
		cb.button_pressed = bool(GameSettings.get_value(opt[0]))
		var key: String = opt[0]
		cb.toggled.connect(func(on):
			GameSettings.set_value(key, on)
			on_change.call())
		vb.add_child(cb)
