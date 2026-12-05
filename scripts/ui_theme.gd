class_name UITheme
extends RefCounted
## Shared look for all menus and panels.


static func make() -> Theme:
	var th := Theme.new()
	var gold := Color(0.78, 0.62, 0.35)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.11, 0.095, 0.08, 0.96)
	panel.border_color = gold.darkened(0.3)
	panel.border_width_left = 3
	panel.shadow_color = Color(0, 0, 0, 0.5)
	panel.shadow_size = 8
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	th.set_stylebox("panel", "PanelContainer", panel)
	_tabs(th, gold)
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.07, 0.06, 0.05)
	le.border_color = gold.darkened(0.3)
	le.set_border_width_all(1)
	le.set_corner_radius_all(4)
	le.content_margin_left = 10
	le.content_margin_right = 10
	le.content_margin_top = 6
	le.content_margin_bottom = 6
	th.set_stylebox("normal", "LineEdit", le)
	var lf := le.duplicate()
	lf.border_color = gold
	th.set_stylebox("focus", "LineEdit", lf)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(5)
		sb.set_border_width_all(1)
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		match state:
			"normal":
				sb.bg_color = Color(0.25, 0.19, 0.12)
				sb.border_color = gold.darkened(0.2)
			"hover":
				sb.bg_color = Color(0.36, 0.27, 0.15)
				sb.border_color = gold
			"pressed":
				sb.bg_color = Color(0.45, 0.33, 0.16)
				sb.border_color = gold.lightened(0.2)
			"disabled":
				sb.bg_color = Color(0.15, 0.13, 0.11)
				sb.border_color = Color(0.25, 0.22, 0.2)
			"focus":
				sb.draw_center = false
				sb.border_color = gold
		th.set_stylebox(state, "Button", sb)
	th.set_color("font_color", "Button", Color(0.96, 0.9, 0.78))
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.42, 0.38))
	th.set_font_size("font_size", "Button", 15)
	th.set_color("font_color", "Label", Color(0.92, 0.87, 0.78))
	th.set_font_size("font_size", "Label", 16)
	th.set_color("default_color", "RichTextLabel", Color(0.92, 0.87, 0.78))
	th.set_font_size("normal_font_size", "RichTextLabel", 16)
	th.set_font_size("bold_font_size", "RichTextLabel", 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.05, 0.04)
	bg.set_corner_radius_all(4)
	th.set_stylebox("background", "ProgressBar", bg)
	th.set_font_size("font_size", "ProgressBar", 12)
	apply_body_fonts(th)
	return th


## Tabs (TabContainer): padded tab buttons in the game's colours and a padded page.
static func _tabs(th: Theme, gold: Color) -> void:
	for state in ["tab_selected", "tab_unselected", "tab_hovered", "tab_disabled", "tab_focus"]:
		var sb := StyleBoxFlat.new()
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		sb.corner_radius_top_left = 5
		sb.corner_radius_top_right = 5
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.border_width_top = 1
		match state:
			"tab_selected":
				sb.bg_color = Color(0.2, 0.16, 0.11)
				sb.border_color = gold
				sb.border_width_top = 2
			"tab_hovered":
				sb.bg_color = Color(0.17, 0.14, 0.1)
				sb.border_color = gold.darkened(0.2)
			"tab_disabled":
				sb.bg_color = Color(0.1, 0.09, 0.08)
				sb.border_color = Color(0.25, 0.22, 0.2)
			"tab_focus":
				sb.draw_center = false
				sb.border_color = gold
			_:
				sb.bg_color = Color(0.09, 0.08, 0.07)
				sb.border_color = gold.darkened(0.45)
		th.set_stylebox(state, "TabContainer", sb)
		th.set_stylebox(state, "TabBar", sb)
	var page := StyleBoxFlat.new()
	page.bg_color = Color(0.2, 0.16, 0.11, 0.35)
	page.border_color = gold.darkened(0.45)
	page.set_border_width_all(1)
	page.content_margin_left = 10
	page.content_margin_right = 10
	page.content_margin_top = 10
	page.content_margin_bottom = 10
	th.set_stylebox("panel", "TabContainer", page)
	th.set_color("font_selected_color", "TabContainer", Color(1.0, 0.88, 0.6))
	th.set_color("font_unselected_color", "TabContainer", Color(0.75, 0.7, 0.62))
	th.set_color("font_hovered_color", "TabContainer", Color(0.95, 0.88, 0.75))
	th.set_font_size("font_size", "TabContainer", 14)
	th.set_constant("side_margin", "TabContainer", 0)


# ---------------------------------------------------------------- body font (Alegreya via the asset registry)

static var _body := {}


static func _load_font(kind: String) -> Font:
	var p := Assets.path(kind)
	if p == "":
		return null
	if p.begins_with("res://"):
		return load(p)
	var ff := FontFile.new()
	return ff if ff.load_dynamic_font(p) == OK else null


## Body text fonts: regular, bold, italic, bold italic. Missing files fall back to Godot's default.
static func body_font(style := "regular") -> Font:
	if not _body.has(style):
		var f := _load_font({"regular": "font_body", "bold": "font_body_bold", "italic": "font_body_italic", "bold_italic": "font_body_bold_italic"}[style])
		_body[style] = f
	return _body[style]


## Puts the body fonts into a theme: default font, and bold and italic text in rich labels.
static func apply_body_fonts(th: Theme) -> void:
	var reg := body_font("regular")
	if reg == null:
		return
	th.default_font = reg
	th.default_font_size = 16
	th.set_font("normal_font", "RichTextLabel", reg)
	if body_font("bold"):
		th.set_font("bold_font", "RichTextLabel", body_font("bold"))
	if body_font("italic"):
		th.set_font("italics_font", "RichTextLabel", body_font("italic"))
	if body_font("bold_italic"):
		th.set_font("bold_italics_font", "RichTextLabel", body_font("bold_italic"))


# ---------------------------------------------------------------- title font

static var _title_font: Font
static var _installed := false


## The display font for titles and headings, or null if the font file is missing.
static func title_font() -> Font:
	if _title_font == null:
		var p := Assets.path("font_title")
		if p.begins_with("res://"):
			_title_font = load(p)
		elif p != "":
			var ff := FontFile.new()
			if ff.load_dynamic_font(p) == OK:
				_title_font = ff
	return _title_font


## Gives every title and heading the display font as it appears: labels and buttons
## with a large font size, and short all-caps headings.
static func install_title_font(tree: SceneTree) -> void:
	# text outside any themed panel uses the body font too
	if body_font("regular"):
		ThemeDB.fallback_font = body_font("regular")
	if _installed or title_font() == null:
		return
	_installed = true
	tree.node_added.connect(func(n: Node):
		if n is Label or n is Button:
			(func(): UITheme.maybe_title(n)).call_deferred())


static func maybe_title(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or n.has_meta("plain_font"):
		return
	var c := n as Control
	var size := c.get_theme_font_size("font_size")
	var text: String = c.get("text")
	var heading := n is Label and text.length() > 3 and text == text.to_upper() and text != text.to_lower() and not text.contains("\n")
	if (c.has_theme_font_size_override("font_size") and size >= 19) or heading:
		c.add_theme_font_override("font", title_font())
