extends CanvasLayer
## Cheat console for testing. Open and close with § (the key left of 1), ` or F12.
## Type a command and press Enter; "help" lists them all. Up/Down recalls earlier commands.
## Cheats only change the player's tribe. Nothing here is saved separately: the game saves
## what the cheats changed, like any other change.

const HELP := """[b]Cheat console[/b]  (§, ` or F12 to close · Up/Down = earlier commands)
[color=#fd8]Map[/color]
  [b]map[/b]  toggle: see the whole map live (fog of war off)
  [b]explore[/b]  mark every hex as explored (remembered, not live)
[color=#fd8]Resources[/color]
  [b]rich[/b]  999 of every material, 999 food
  [b]free[/b]  toggle: materials are refilled to 999 all the time (everything is free)
  [b]mat <id|all> <n>[/b]  add materials, e.g. mat flint 20 · ids: flint bone hide wood fiber ochre clay
  [b]food <n>[/b]  add food   ·   [b]morale <n>[/b]  set morale (0-100)
  [b]pop <n>[/b]  add people to the Clan
[color=#fd8]Units[/color]
  [b]hunter [n][/b]  n Hunters at once, next to the Clan (or the selected unit)
  [b]unit <band|scout|warrior|leader> [n][/b]  spawn any unit type
  [b]xp <n>[/b]  XP to the selected unit (or all units with "xp <n> all")
  [b]level[/b]  selected unit to its top level: 3 stars, a Leader 6 levels with 6 skills to choose ("level all" for every unit)
  [b]move[/b]  toggle: unlimited movement for your units
  [b]heal[/b]  all your units to full health
[color=#fd8]Camp and progress[/color]
  [b]build [id|all][/b]  build structures for free and at once; makes camp first if needed ("build" lists ids)
  [b]tier [id|all] [1-3][/b]  set structure tiers (default all to 3)
  [b]learn [id|all|paleo][/b]  fill technology meters ("learn" lists ids; Neolithic ones only to the nomad cap)
  [b]heritage [key|all] <n>[/b]  add heritage · keys: martial pastoral agrarian wayfinding spiritual craft
  [b]tech <warbands|trailcraft>[/b]  unlock a technology (Warrior / Scout)
  [b]village[/b]  found the village where the Clan stands now, ignoring the requirements
  [b]turn [n][/b]  end n turns in a row (default 1)
  [b]event [id][/b]  show an event now ("event" lists ids)
  [b]clear[/b]  clear this console
"""

var main: Node
var panel: PanelContainer
var out: RichTextLabel
var input: LineEdit
var history: Array[String] = []
var hist_i := 0
var see_all := false
var free := false
var endless_move := false
var _tick := 0.0


func _init(m: Node) -> void:
	main = m
	layer = 50


func _ready() -> void:
	panel = PanelContainer.new()
	panel.theme = UITheme.make()
	panel.visible = false
	panel.anchor_right = 1.0
	panel.offset_left = 12
	panel.offset_right = -12
	panel.offset_top = 46
	panel.offset_bottom = 46 + 420
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	out = RichTextLabel.new()
	out.bbcode_enabled = true
	out.scroll_following = true
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	out.add_theme_font_size_override("normal_font_size", 15)
	out.add_theme_font_size_override("bold_font_size", 15)
	box.add_child(out)
	input = LineEdit.new()
	input.placeholder_text = "Type a cheat, e.g. map, rich, hunter 3, level, build all … (help)"
	input.text_submitted.connect(_on_submit)
	input.gui_input.connect(_on_input_key)
	box.add_child(input)
	out.append_text(HELP)


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and _is_toggle(k):
		toggle()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	# the toggle key also closes the console while the text field has focus
	var k := event as InputEventKey
	if panel and panel.visible and k and k.pressed and not k.echo and (_is_toggle(k) or k.keycode == KEY_ESCAPE):
		toggle()
		get_viewport().set_input_as_handled()


## § on a Swedish keyboard, ` on an English one (same physical key, left of 1), or F12.
func _is_toggle(k: InputEventKey) -> bool:
	return k.keycode in [KEY_SECTION, KEY_QUOTELEFT, KEY_F12] or k.physical_keycode == KEY_QUOTELEFT


func toggle() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		input.clear()
		input.grab_focus()
	else:
		input.release_focus()


func _on_input_key(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not (k and k.pressed) or history.is_empty():
		return
	if k.keycode == KEY_UP:
		hist_i = maxi(0, hist_i - 1)
	elif k.keycode == KEY_DOWN:
		hist_i = mini(history.size(), hist_i + 1)
	else:
		return
	input.text = history[hist_i] if hist_i < history.size() else ""
	input.caret_column = input.text.length()
	input.accept_event()


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.3 or main.player == null:
		return
	_tick = 0.0
	var t = main.player
	if free:
		var changed := false
		for m in t.materials:
			if t.materials[m] < 999:
				t.materials[m] = 999
				changed = true
		if changed:
			main._refresh()
	if endless_move:
		for b in t.bands:
			b.mp = b.max_mp()


func _on_submit(text: String) -> void:
	var line := text.strip_edges()
	input.clear()
	if line == "":
		return
	history.append(line)
	hist_i = history.size()
	out.append_text("\n[color=#9cf]> %s[/color]\n" % line)
	var a := line.to_lower().split(" ", false)
	var res := run(a)
	if res != "":
		out.append_text(res + "\n")
	main._compute_visible()
	main._refresh()
	main.queue_redraw()


func _n(a: PackedStringArray, i: int, def: float) -> float:
	return a[i].to_float() if a.size() > i and a[i].is_valid_float() else def


func run(a: PackedStringArray) -> String:
	var t = main.player
	match a[0]:
		"help", "?":
			return HELP
		"clear":
			out.clear()
			return ""
		"map", "reveal":
			see_all = not see_all
			main.cheat_see_all = see_all
			return "Whole map visible: %s" % ("ON" if see_all else "OFF")
		"explore":
			for h in main.tiles:
				main.tiles[h].explored = true
			return "Every hex explored."
		"rich":
			for m in t.materials:
				t.materials[m] = 999
			t.food = 999.0
			return "999 of every material and 999 food."
		"free":
			free = not free
			return "Free materials: %s" % ("ON" if free else "OFF")
		"mat":
			if a.size() < 2:
				return "mat <id|all> <n>"
			var n := int(_n(a, 2, 10))
			for m in t.materials:
				if a[1] == "all" or a[1] == m:
					t.materials[m] = maxi(0, t.materials[m] + n)
			return "Materials: %s" % str(t.materials)
		"food":
			t.food += _n(a, 1, 50)
			return "Food: %d" % int(t.food)
		"morale":
			t.morale = clampf(_n(a, 1, 100), 0.0, 100.0)
			return "Morale: %d" % int(t.morale)
		"pop":
			var h = t.hearth()
			if h == null:
				return "No Clan."
			h.population += int(_n(a, 1, 5))
			main._auto_assign(t)
			return "The Clan has %d people." % h.population
		"hunter":
			return _spawn("band", int(_n(a, 1, 1)))
		"unit":
			if a.size() < 2 or not GameData.UNITS.has(a[1]):
				return "unit <%s> [n]" % "|".join(GameData.UNITS.keys())
			return _spawn(a[1], int(_n(a, 2, 1)))
		"xp":
			var amt := _n(a, 1, 10)
			var list := _targets(a.size() > 2 and a[2] == "all")
			if list.is_empty():
				return "Select a unit first (not the Clan), or use \"xp <n> all\"."
			for b in list:
				main._gain_xp(b, amt)
			return "+%d XP to %d unit(s)." % [int(amt), list.size()]
		"level":
			var list := _targets(a.size() > 1 and a[1] == "all")
			if list.is_empty():
				return "Select a unit first (not the Clan), or use \"level all\"."
			for b in list:
				var table: Array = main._xp_table(b)
				main._gain_xp(b, table[table.size() - 1] + 1.0)
			main._check_perk_popups()
			return "%d unit(s) at their top level." % list.size()
		"move":
			endless_move = not endless_move
			return "Unlimited movement: %s" % ("ON" if endless_move else "OFF")
		"heal":
			for b in t.bands:
				b.health = 100.0
			return "All units healed."
		"build":
			if a.size() < 2:
				return "Structures: " + ", ".join(GameData.STRUCTURES.keys()) + "\nbuild <id|all>"
			var h = t.hearth()
			if h == null:
				return "No Clan."
			if not h.camped:
				var why: String = main._camp_block(h)
				if why != "":
					return "The Clan can't make camp here: %s" % why
				main._make_camp(h)
			var done := []
			for id in GameData.STRUCTURES:
				if (a[1] == "all" or a[1] == id) and not t.camp_structures.has(id):
					t.camp_structures[id] = 0
					t.built_before[id] = true
					done.append(id)
			main._auto_assign(t)
			return "Built: %s" % (", ".join(done) if not done.is_empty() else "nothing new")
		"tier":
			var id: String = a[1] if a.size() > 1 else "all"
			var tr := clampi(int(_n(a, 2, 3)), 1, 3)
			var n := 0
			for s in t.camp_structures:
				if id == "all" or id == s:
					t.camp_tiers[s] = tr
					n += 1
			return "%d structure(s) at tier %d." % [n, tr] if n > 0 else "No such structure built (build it first)."
		"learn", "craft":
			if a.size() < 2:
				return "Technologies: " + ", ".join(GameData.TECH_ORDER) + "\nlearn <id|all|paleo>"
			var done := []
			for id in GameData.TECH_ORDER:
				if a[1] == "all" or a[1] == id or (a[1] == "paleo" and GameData.TECHS[id].age == 0):
					main._tech_gain(t, id, GameData.TECH_COST, "Cheat")
					done.append(id)
			return "Learned: %s" % (", ".join(done) if not done.is_empty() else "nothing")
		"heritage":
			var key: String = a[1] if a.size() > 1 and not a[1].is_valid_float() else "all"
			var amt := _n(a, a.size() - 1, 20)
			for k in t.heritage:
				if key == "all" or key == k:
					t.heritage[k] += amt
			main._check_reveals(t)
			return "Heritage: %s" % str(t.heritage)
		"tech":
			if a.size() < 2:
				return "tech <warbands|trailcraft>"
			t.flags["tech_" + a[1]] = true
			return "Technology unlocked: %s" % a[1]
		"village":
			var h = t.hearth()
			if h == null:
				return "No Clan."
			main._found_city(t, h)
			return "Village founded."
		"turn":
			var n := clampi(int(_n(a, 1, 1)), 1, 100)
			for i in n:
				if main.game_over:
					break
				main._end_turn()
			return "Ended %d turn(s). Now turn %d." % [n, main.turn]
		"event":
			var defs: Array = main._event_defs()
			if a.size() < 2:
				var ids := []
				for ev in defs:
					ids.append(ev.id)
				return "Events: " + ", ".join(ids) + ", elder, belief\nevent <id>"
			if a[1] == "elder":
				main._show_event(main._elder_event())
				_close_for_popup()
				return "Showing the event."
			if a[1] == "belief":
				main._show_event(main._belief_event())
				_close_for_popup()
				return "Showing the event."
			for ev in defs:
				if ev.id == a[1]:
					main._show_event(ev)
					_close_for_popup()
					return "Showing the event."
			return "No event called %s." % a[1]
	return "Unknown cheat \"%s\". Type help." % a[0]


func _close_for_popup() -> void:
	panel.visible = false
	input.release_focus()


## Units a unit cheat applies to: the selected unit, or all the player's units (never the Clan).
func _targets(all: bool) -> Array:
	var list := []
	for b in main.player.bands:
		if b.hearth:
			continue
		if all or b == main.selected:
			list.append(b)
	return list


## Spawns units of a kind beside the Clan (or the selected unit), on free passable hexes.
func _spawn(kind: String, count: int) -> String:
	var t = main.player
	var origin = main.selected if main.selected and main.selected.tribe == t else t.hearth()
	if origin == null and not t.bands.is_empty():
		origin = t.bands[0]
	if origin == null:
		return "No unit to spawn next to."
	var made := 0
	var spots: Array = [origin.pos] + Hex.neighbors(origin.pos)
	for r in range(2, 5):
		for h in Hex.in_range(origin.pos, r):
			if not spots.has(h):
				spots.append(h)
	for h in spots:
		if made >= count:
			break
		if not main._passable(h):
			continue
		if h != origin.pos and main._occupied(h):
			continue
		while made < count and main._stack_size(h, t) < main._stack_limit(t):
			var nb := Band.new(t, h, 1)
			nb.kind = kind
			nb.vis = Hex.to_pixel(h)
			nb.mp = nb.max_mp()
			t.bands.append(nb)
			main._on_enter(nb)
			made += 1
	return "Spawned %d %s(s)." % [made, GameData.UNITS[kind].name]
