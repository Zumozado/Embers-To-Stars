extends Control
## Start screen: choose civilization and leader, opponents, difficulty and map.

var civ := "egypt"
var leader := 0
var civ_buttons := {}
var leader_box: HBoxContainer
var details: RichTextLabel
var opp_count: OptionButton
var opp_slots: Array[OptionButton] = []
var opp_box: VBoxContainer
var diff_opt: OptionButton
var diff_desc: Label
var map_opt: OptionButton
var map_desc: Label
var size_opt: OptionButton
var title_page: Control
var setup_page: Control
var shade: TextureRect


func _ready() -> void:
	UITheme.install_title_font(get_tree())
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("From Embers to Stars")
	GameSettings.load_all()
	GameSettings.apply()
	theme = UITheme.make()
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.065, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# title painting (art/brand/title.png via the asset registry)
	var art := Assets.texture("title_background")
	if art:
		var pic := TextureRect.new()
		pic.texture = art
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
	shade = TextureRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	title_page = _build_title_page()
	add_child(title_page)
	setup_page = _build_setup_page()
	add_child(setup_page)
	_show_page("title")
	_pick_civ("egypt")
	_update_desc()


## Vertical darkening for the painting: light on the title page so the picture shows, heavier behind the setup panels.
func _shade_texture(stops: Array, alphas: Array) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array(stops)
	var cols := PackedColorArray()
	for a in alphas:
		cols.append(Color(0.03, 0.025, 0.03, a))
	grad.colors = cols
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	return gt


func _show_page(which: String) -> void:
	title_page.visible = which == "title"
	setup_page.visible = which == "setup"
	if which == "title":
		shade.texture = _shade_texture([0.0, 0.3, 0.72, 1.0], [0.25, 0.0, 0.15, 0.8])
	else:
		shade.texture = _shade_texture([0.0, 1.0], [0.45, 0.7])


func _logo_and_title(parent: Control, size: int, logo_h: float, with_sub: bool) -> void:
	var logo_tex := Assets.texture("logo")
	if logo_tex:
		var logo := TextureRect.new()
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(0, logo_h)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(logo)
	var title := Label.new()
	title.text = "FROM EMBERS TO STARS"
	title.add_theme_font_size_override("font_size", size)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(title)
	if with_sub:
		var sub := Label.new()
		sub.text = "From the first fire to the stars"
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 17)
		sub.add_theme_color_override("font_color", Color(0.92, 0.85, 0.72))
		sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		sub.add_theme_constant_override("shadow_outline_size", 5)
		sub.set_meta("plain_font", true)
		parent.add_child(sub)


## Text-only menu entry in the title font: cream, gold on hover, no box (like the Civilization VI main menu).
func _menu_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.82, 0.42))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.7, 0.3))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0, 0, 0, 0)
	hover.border_color = Color(1.0, 0.8, 0.4, 0.9)
	hover.border_width_bottom = 2
	hover.content_margin_left = 14
	hover.content_margin_right = 14
	var normal := StyleBoxEmpty.new()
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	for st in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.pressed.connect(cb)
	return b


func _build_title_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 34
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(top)
	_logo_and_title(top, 64, 150, true)
	var menu := HBoxContainer.new()
	menu.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	menu.offset_top = -86
	menu.offset_bottom = -34
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation", 10)
	page.add_child(menu)
	var entries := []
	if not GameConfig.save_meta(GameConfig.SAVE_AUTO).is_empty():
		entries.append(["Continue", func(): _load_path(GameConfig.SAVE_AUTO)])
	entries.append(["New Game", func(): _show_page("setup")])
	entries.append(["Load Game", _show_load])
	entries.append(["Settings", _show_settings])
	var got := Achievements.load_all()
	entries.append(["Achievements %d/%d" % [got.size(), GameData.ACHIEVEMENT_ORDER.size()], _show_achievements])
	entries.append(["Quit", func(): get_tree().quit()])
	for i in entries.size():
		if i > 0:
			var dot := Label.new()
			dot.text = "◆"
			dot.add_theme_font_size_override("font_size", 10)
			dot.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38, 0.7))
			dot.set_meta("plain_font", true)
			menu.add_child(dot)
		menu.add_child(_menu_button(entries[i][0], entries[i][1]))
	var ver := Label.new()
	ver.text = "The Nomad Age · proof of concept"
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -300
	ver.offset_top = -26
	ver.offset_right = -14
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.add_theme_font_size_override("font_size", 12)
	ver.add_theme_color_override("font_color", Color(0.8, 0.75, 0.65, 0.6))
	page.add_child(ver)
	return page


## Choice buttons (civilization, leader): dark when not chosen, warm with a gold edge when chosen.
func _choice_style(b: Button) -> void:
	var off := StyleBoxFlat.new()
	off.bg_color = Color(0.12, 0.095, 0.07, 0.9)
	off.border_color = Color(0.85, 0.68, 0.38, 0.25)
	off.set_border_width_all(1)
	off.set_corner_radius_all(4)
	off.content_margin_left = 8
	off.content_margin_right = 8
	off.content_margin_top = 6
	off.content_margin_bottom = 6
	var hov := off.duplicate()
	hov.bg_color = Color(0.2, 0.15, 0.1, 0.95)
	hov.border_color = Color(0.85, 0.68, 0.38, 0.55)
	var on := off.duplicate()
	on.bg_color = Color(0.42, 0.29, 0.12, 0.95)
	on.border_color = Color(1.0, 0.82, 0.45)
	on.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.82, 0.77, 0.68))
	b.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.8))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.93, 0.78))
	b.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.93, 0.78))


## A dark translucent card with a thin gold edge, used for the setup columns.
func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.055, 0.045, 0.84)
	sb.border_color = Color(0.85, 0.68, 0.38, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 10
	p.add_theme_stylebox_override("panel", sb)
	return p


func _build_setup_page() -> Control:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 26)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	var head := Label.new()
	head.text = "NEW GAME"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 34)
	head.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	head.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	head.add_theme_constant_override("shadow_outline_size", 6)
	root.add_child(head)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	root.add_child(cols)

	# left card: civilization and leader
	var lcard := _card()
	lcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lcard.size_flags_stretch_ratio = 1.6
	cols.add_child(lcard)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	lcard.add_child(left)
	left.add_child(_head("Civilization"))
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	left.add_child(crow)
	for id in GameData.CIV_ORDER:
		var cd: Dictionary = GameData.CIVS[id]
		var b := Button.new()
		b.text = "%s\n%s" % [cd.name, cd.title]
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		_choice_style(b)
		var cid: String = id
		b.pressed.connect(func(): _pick_civ(cid))
		crow.add_child(b)
		civ_buttons[id] = b
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.fit_content = true
	details.add_theme_font_size_override("normal_font_size", 15)
	details.add_theme_font_size_override("bold_font_size", 15)
	left.add_child(details)
	left.add_child(_head("Leader"))
	leader_box = HBoxContainer.new()
	leader_box.add_theme_constant_override("separation", 8)
	left.add_child(leader_box)

	# right card: game settings
	var rcard := _card()
	rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rcard)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	rcard.add_child(right)
	right.add_child(_head("Opponents"))
	opp_count = OptionButton.new()
	for n in [1, 2, 3]:
		opp_count.add_item("%d rival civilization%s" % [n, "" if n == 1 else "s"])
	opp_count.selected = 1
	opp_count.item_selected.connect(func(_i): _rebuild_slots())
	right.add_child(opp_count)
	opp_box = VBoxContainer.new()
	right.add_child(opp_box)
	right.add_child(_head("Difficulty"))
	diff_opt = OptionButton.new()
	for id in GameData.DIFFICULTY_ORDER:
		diff_opt.add_item(GameData.DIFFICULTY[id].name)
	diff_opt.selected = 1
	diff_opt.item_selected.connect(func(_i): _update_desc())
	right.add_child(diff_opt)
	diff_desc = _note(right)
	right.add_child(_head("Map type"))
	map_opt = OptionButton.new()
	for id in GameData.MAP_TYPE_ORDER:
		map_opt.add_item(GameData.MAP_TYPES[id].name)
	map_opt.item_selected.connect(func(_i): _update_desc())
	right.add_child(map_opt)
	map_desc = _note(right)
	right.add_child(_head("Map size"))
	size_opt = OptionButton.new()
	for id in GameData.MAP_SIZE_ORDER:
		var md: Dictionary = GameData.MAP_SIZES[id]
		size_opt.add_item("%s (%d independent tribes)" % [md.name, md.minors])
	size_opt.selected = 1
	right.add_child(size_opt)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fill)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	root.add_child(bottom)
	var back := Button.new()
	back.text = "‹  Back"
	back.custom_minimum_size = Vector2(180, 56)
	back.pressed.connect(func(): _show_page("title"))
	bottom.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var start := Button.new()
	start.text = "Start Game"
	start.custom_minimum_size = Vector2(360, 56)
	start.add_theme_font_size_override("font_size", 22)
	var gold := StyleBoxFlat.new()
	gold.bg_color = Color(0.55, 0.38, 0.14)
	gold.border_color = Color(1.0, 0.82, 0.45)
	gold.set_border_width_all(1)
	gold.set_corner_radius_all(4)
	var gold_hi := gold.duplicate()
	gold_hi.bg_color = Color(0.68, 0.48, 0.18)
	start.add_theme_stylebox_override("normal", gold)
	start.add_theme_stylebox_override("hover", gold_hi)
	start.add_theme_stylebox_override("pressed", gold_hi)
	start.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
	start.pressed.connect(_start)
	bottom.add_child(start)
	return margin


func _head(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38))
	l.add_theme_font_size_override("font_size", 15)
	return l


func _note(parent: Control) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.75, 0.7, 0.62))
	parent.add_child(l)
	return l


func _pick_civ(id: String) -> void:
	civ = id
	leader = 0
	for k in civ_buttons:
		civ_buttons[k].button_pressed = k == id
	var cd: Dictionary = GameData.CIVS[id]
	var s := "[font_size=24][color=#%s][b]%s[/b][/color][/font_size] — [i]%s[/i]\n" % [cd.color.to_html(false), cd.name, cd.title]
	s += "[i]%s[/i]\n\n" % cd.history
	s += "[b]Nomad perk:[/b] %s\n" % cd.perk
	s += "[b]Civilization ability:[/b] %s\n" % cd.ability
	s += "[b]Starting heritage:[/b] %s +10\n" % GameData.HERITAGE[cd.heritage].name
	s += "[b]Unique unit:[/b] %s   ·   [b]Unique building:[/b] %s" % [cd.unit, cd.building]
	details.text = s
	_rebuild_leaders()
	_rebuild_slots()


func _rebuild_leaders() -> void:
	for c in leader_box.get_children():
		c.queue_free()
	var cd: Dictionary = GameData.CIVS[civ]
	for i in cd.leaders.size():
		var ld: Dictionary = cd.leaders[i]
		var b := Button.new()
		b.text = "%s, %s\n%s" % [ld.name, ld.title, ld.desc]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 124)
		var portrait := Assets.texture("leader", ld.id)
		if portrait:
			b.icon = portrait
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 108)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = i == leader
		b.focus_mode = Control.FOCUS_NONE
		_choice_style(b)
		var idx: int = i
		b.pressed.connect(func():
			leader = idx
			_rebuild_leaders())
		leader_box.add_child(b)


func _rebuild_slots() -> void:
	for c in opp_box.get_children():
		c.queue_free()
	opp_slots.clear()
	for n in opp_count.selected + 1:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = "Rival %d:" % (n + 1)
		l.custom_minimum_size = Vector2(80, 0)
		row.add_child(l)
		var o := OptionButton.new()
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		o.add_item("Random")
		o.set_item_metadata(0, "random")
		var i := 1
		for id in GameData.CIV_ORDER:
			if id == civ:
				continue
			o.add_item(GameData.CIVS[id].name)
			o.set_item_metadata(i, id)
			i += 1
		row.add_child(o)
		opp_box.add_child(row)
		opp_slots.append(o)


func _update_desc() -> void:
	diff_desc.text = GameData.DIFFICULTY[GameData.DIFFICULTY_ORDER[diff_opt.selected]].desc
	map_desc.text = GameData.MAP_TYPES[GameData.MAP_TYPE_ORDER[map_opt.selected]].desc


func _start() -> void:
	var opps: Array = []
	for o in opp_slots:
		opps.append(o.get_item_metadata(o.selected))
	GameConfig.settings = {
		"civ": civ, "leader": leader, "opponents": opps,
		"difficulty": GameData.DIFFICULTY_ORDER[diff_opt.selected],
		"map_type": GameData.MAP_TYPE_ORDER[map_opt.selected],
		"map_size": GameData.MAP_SIZE_ORDER[size_opt.selected],
	}
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _popup(title_text: String, w: float) -> VBoxContainer:
	var layer := CanvasLayer.new()
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme = UITheme.make()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(w, 0)
	panel.position = Vector2(-w / 2, -220)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	vb.add_child(title)
	vb.set_meta("layer", layer)
	return vb


func _close_button(vb: VBoxContainer) -> void:
	var b := Button.new()
	b.text = "Close"
	b.custom_minimum_size = Vector2(0, 40)
	var layer: CanvasLayer = vb.get_meta("layer")
	b.pressed.connect(func(): layer.queue_free())
	vb.add_child(b)


func _show_load() -> void:
	var vb := _popup("Load Game", 560)
	var paths := [[GameConfig.SAVE_AUTO, "Autosave"]]
	for i in GameConfig.SAVE_SLOTS.size():
		paths.append([GameConfig.SAVE_SLOTS[i], "Slot %d" % (i + 1)])
	for entry in paths:
		var path: String = entry[0]
		var meta := GameConfig.save_meta(path)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 46)
		if meta.is_empty():
			b.text = "%s — empty" % entry[1]
			b.disabled = true
		else:
			b.text = "%s — %s (%s), %s, %d people · saved %s" % [entry[1], meta.civ, meta.leader, meta.year, int(meta.people), str(meta.saved).replace("T", " ").left(16)]
		b.pressed.connect(func(): _load_path(path))
		vb.add_child(b)
	_close_button(vb)


func _load_path(path: String) -> void:
	var data := GameConfig.read_save(path)
	if not data.is_empty():
		GameConfig.load_data = data
		get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and setup_page and setup_page.visible:
		_show_page("title")


func _show_settings() -> void:
	var vb := _popup("Settings", 460)
	GameSettings.build_controls(vb, func(): pass)
	_close_button(vb)


func _show_achievements() -> void:
	var got := Achievements.load_all()
	var layer := CanvasLayer.new()
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme = UITheme.make()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(640, 640)
	panel.position = Vector2(-320, -320)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	margin.add_child(vb)
	var title := Label.new()
	title.text = "Achievements — %d of %d" % [got.size(), GameData.ACHIEVEMENT_ORDER.size()]
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	vb.add_child(title)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var list := RichTextLabel.new()
	list.bbcode_enabled = true
	list.fit_content = true
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := ""
	for id in GameData.ACHIEVEMENT_ORDER:
		var a: Dictionary = GameData.ACHIEVEMENTS[id]
		if got.has(id):
			s += "[color=#ffd84d]★[/color] [b]%s[/b] — %s  [color=#888](%s)[/color]\n" % [a.name, a.desc, got[id]]
		else:
			s += "[color=#555]☆ %s — %s[/color]\n" % [a.name, a.desc]
	list.text = s
	sc.add_child(list)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(func(): layer.queue_free())
	vb.add_child(close)
