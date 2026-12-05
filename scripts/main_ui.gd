extends "res://scripts/main_events.gd"
## The interface: camp screen, resource bar, panels and buttons, tips, lenses, knowledge screen, overview and help.

# ================================================================ camp screen

func _open_camp() -> void:
	var h := player.hearth()
	if h == null or not h.camped or game_over:
		return
	selected = h
	camp_open = true
	camp_layer.visible = true
	_refresh()


func _close_camp() -> void:
	camp_open = false
	if camp_layer:
		camp_layer.visible = false
	cv_drag = {}
	cv_dragging = false
	_refresh()


func _build_camp_screen() -> void:
	camp_layer = CanvasLayer.new()
	camp_layer.layer = 15
	camp_layer.visible = false
	add_child(camp_layer)
	var theme := _make_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.075, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	camp_layer.add_child(bg)
	var root := HBoxContainer.new()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_top = 44
	root.add_theme_constant_override("separation", 0)
	camp_layer.add_child(root)
	# left: development
	var lp := PanelContainer.new()
	lp.custom_minimum_size = Vector2(330, 0)
	root.add_child(lp)
	var lm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		lm.add_theme_constant_override("margin_" + side, 12)
	lp.add_child(lm)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lm.add_child(ls)
	camp_left = VBoxContainer.new()
	camp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_left.add_theme_constant_override("separation", 6)
	ls.add_child(camp_left)
	# center: the camp scene
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(center)
	camp_view = Control.new()
	camp_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	camp_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_view.mouse_filter = Control.MOUSE_FILTER_STOP
	camp_view.draw.connect(_draw_camp_view)
	camp_view.gui_input.connect(_camp_view_input)
	center.add_child(camp_view)
	var back := Button.new()
	back.text = "Back to map [Esc]"
	back.custom_minimum_size = Vector2(0, 40)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_close_camp)
	center.add_child(back)
	# right: build and upgrade
	var rp := PanelContainer.new()
	rp.custom_minimum_size = Vector2(380, 0)
	root.add_child(rp)
	var rm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		rm.add_theme_constant_override("margin_" + side, 10)
	rp.add_child(rm)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rm.add_child(rs)
	camp_right = VBoxContainer.new()
	camp_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.add_child(camp_right)


## Where each structure stands on the camp screen.
## Where each built structure stands on the camp screen. The ring fills up as the camp grows.
func _cv_positions() -> Dictionary:
	var sz := camp_view.size
	var c := Vector2(sz.x / 2.0, sz.y * 0.5)
	var out := {"fire_pit": c, "wonder": c + Vector2(-sz.x * 0.17, sz.y * 0.03)}
	var built: Array = GameData.STRUCTURE_ORDER.slice(1).filter(func(id): return player.camp_structures.has(id))
	var n := maxi(built.size(), 6)
	var lvl := _camp_look(player)
	var spread: float = [0.78, 0.9, 1.0][lvl]
	var rx := sz.x * 0.36 * spread
	var ry := sz.y * 0.28 * spread
	for i in built.size():
		var a := -PI / 2.0 + TAU * i / n
		out[built[i]] = c + Vector2(cos(a) * rx, sin(a) * ry)
	return out


func _cv_slot_pos(base: Vector2, i: int, n: int) -> Vector2:
	return base + Vector2((i - (n - 1) / 2.0) * 28.0, 46.0)


func _cv_pool_rect() -> Rect2:
	var sz := camp_view.size
	return Rect2(Vector2(20, sz.y - 96), Vector2(sz.x - 40, 86))


func _cv_pool_count() -> int:
	var h := player.hearth()
	return 0 if h == null else h.population - _struct_workers(player)


## What is under the mouse on the camp screen.
func _cv_hit(p: Vector2) -> Dictionary:
	var t := player
	var pos := _cv_positions()
	if not t.wonder.is_empty():
		var wb: Vector2 = pos["wonder"]
		for i in 3:
			if p.distance_to(_cv_slot_pos(wb, i, 3)) < 13.0:
				return {"type": "slot", "id": "wonder", "i": i, "filled": i < t.wonder_workers}
	for id in pos:
		if id == "wonder":
			continue
		var base: Vector2 = pos[id]
		if t.camp_structures.has(id):
			var n := t.slots(id)
			for i in n:
				if p.distance_to(_cv_slot_pos(base, i, n)) < 13.0:
					return {"type": "slot", "id": id, "i": i, "filled": i < t.camp_structures[id]}
		if p.distance_to(base + Vector2(0, -12)) < 38.0:
			return {"type": "struct", "id": id}
	if _cv_pool_rect().has_point(p):
		return {"type": "pool"}
	return {}


func _camp_view_input(event: InputEvent) -> void:
	var t := player
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if mm:
		cv_hover = _cv_hit(mm.position)
		if not cv_drag.is_empty() and mm.position.distance_to(cv_press) > 5.0:
			cv_dragging = true
		_cv_hover_info()
		return
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		cv_press = mb.position
		cv_dragging = false
		var hit := _cv_hit(mb.position)
		if hit.get("type", "") == "slot" and hit.filled:
			cv_drag = {"from": hit.id}
		elif hit.get("type", "") == "pool" and _cv_pool_count() > 0:
			cv_drag = {"from": "pool"}
		else:
			cv_drag = {}
		return
	# released
	var target := _cv_hit(mb.position)
	if cv_dragging and not cv_drag.is_empty():
		var src: String = cv_drag.from
		if target.get("type", "") == "slot" and not target.filled and target.id != src:
			if src == "wonder":
				t.wonder_workers -= 1
			elif src != "pool":
				t.camp_structures[src] -= 1
			if target.id == "wonder":
				if _struct_workers(t) < t.hearth().population and t.wonder_workers < 3:
					t.wonder_workers += 1
			elif _struct_workers(t) < t.hearth().population and t.camp_structures[target.id] < t.slots(target.id):
				t.camp_structures[target.id] += 1
			t.custom_workers = true
		elif target.get("type", "") in ["pool", ""] and src != "pool":
			if src == "wonder":
				t.wonder_workers -= 1
			else:
				t.camp_structures[src] -= 1
			t.custom_workers = true
		_refresh()
	elif not cv_dragging:
		match target.get("type", ""):
			"slot":
				_change_workers(target.id, -1 if target.filled else 1)
			"struct":
				if not t.camp_structures.has(target.id):
					_build_structure(target.id)
	cv_drag = {}
	cv_dragging = false


func _cv_hover_info() -> void:
	pass


func _draw_camp_view() -> void:
	var t := player
	var h := t.hearth()
	var ci := camp_view
	var sz := camp_view.size
	var time := Time.get_ticks_msec() / 1000.0
	# ground: the trodden camp area grows with the camp level
	ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.2, 0.26, 0.14))
	var gc := Vector2(sz.x / 2.0, sz.y * 0.5)
	var lvl0 := _camp_look(t)
	var area: float = [0.62, 0.8, 1.0][lvl0]
	for i in 5:
		var r := (1.0 - i * 0.16) * area
		var pts := PackedVector2Array()
		for k in 40:
			var a := TAU * k / 40.0
			pts.append(gc + Vector2(cos(a) * sz.x * 0.46 * r, sin(a) * sz.y * 0.36 * r))
		ci.draw_colored_polygon(pts, Color(0.32, 0.27, 0.17, 0.25))
	if lvl0 >= 1:
		# a trodden path ring
		ci.draw_arc(gc, sz.x * 0.25 * area, 0, TAU, 64, Color(0.45, 0.38, 0.25, 0.5), 6.0)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 7
	for i in 60:
		var p := Vector2(rng2.randf() * sz.x, rng2.randf() * (sz.y - 110))
		ci.draw_line(p, p + Vector2(-3, -6), Color(0.3, 0.42, 0.2), 1.5)
		ci.draw_line(p, p + Vector2(2, -7), Color(0.3, 0.42, 0.2), 1.5)
	if h == null or not h.camped:
		return
	_draw_camp_progress(ci, sz)
	_draw_camp_tents(ci, gc, sz, lvl0, h.population)
	var pos := _cv_positions()
	# wonder site
	var wb: Vector2 = pos["wonder"]
	if not t.wonder.is_empty():
		var wd: Dictionary = GameData.WONDERS[t.wonder.id]
		Art.wonder(ci, wb + Vector2(0, -10), t.wonder.id, 1.6, time, t.wonder.progress / float(wd.work))
		var nm2 := "%s (%d/%d)" % [wd.name, int(t.wonder.progress), wd.work]
		var w2 := font.get_string_size(nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		ci.draw_string_outline(font, wb + Vector2(-w2 / 2.0, 30), nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		ci.draw_string(font, wb + Vector2(-w2 / 2.0, 30), nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.5))
		for i in 3:
			var sp := _cv_slot_pos(wb, i, 3)
			var hov: bool = cv_hover.get("type", "") == "slot" and cv_hover.get("id", "") == "wonder" and cv_hover.i == i
			if i < t.wonder_workers:
				ci.draw_circle(sp, 12.0, Color(0.15, 0.12, 0.1, 0.9))
				Art.person(ci, sp + Vector2(0, 8), 1.3, t.color)
				ci.draw_arc(sp, 12.0, 0, TAU, 20, Color(1, 0.85, 0.4, 0.9 if hov else 0.6), 2.0)
			else:
				ci.draw_circle(sp, 12.0, Color(0, 0, 0, 0.35))
				for k in 10:
					var a0 := TAU * k / 10.0
					ci.draw_arc(sp, 12.0, a0, a0 + TAU / 20.0, 3, Color(1, 0.9, 0.5, 0.8 if hov else 0.5), 1.5)
	else:
		for wid in t.wonders:
			if wonder_sites.has(wid) and Hex.distance(wonder_sites[wid].pos, h.pos) <= 1:
				Art.wonder(ci, wb + Vector2(0, -10), wid, 1.6, time, 1.0)
				var nm3: String = GameData.WONDERS[wid].name
				var w3 := font.get_string_size(nm3, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				ci.draw_string(font, wb + Vector2(-w3 / 2.0, 30), nm3, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.5))
				break
	for id in GameData.STRUCTURE_ORDER:
		if not pos.has(id):
			continue
		var base: Vector2 = pos[id]
		var built := t.camp_structures.has(id)
		var hovered: bool = cv_hover.get("id", "") == id and cv_hover.get("type", "") == "struct"
		if hovered:
			ci.draw_circle(base + Vector2(0, -12), 44.0, Color(1, 0.9, 0.5, 0.08))
		Art.structure(ci, base, id, t.tier(id), time, not built)
		if cv_flash.get(id, 0.0) > 0.0:
			var k: float = cv_flash[id] / 1.4
			for j in 10:
				var a := TAU * j / 10.0 + time * 2.0
				ci.draw_circle(base + Vector2(cos(a), sin(a) * 0.6) * (30.0 + 30.0 * (1.0 - k)) + Vector2(0, -16), 3.0 * k + 1.0, Color(1, 0.9, 0.4, k))
		# name
		var nm: String = GameData.STRUCTURE_TIERS[id][t.tier(id) - 1] if built else GameData.STRUCTURES[id].name
		var col := Color(1, 0.92, 0.7) if built else Color(1, 1, 1, 0.35)
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		ci.draw_string_outline(font, base + Vector2(-w / 2.0, 30), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		ci.draw_string(font, base + Vector2(-w / 2.0, 30), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		if not built:
			var cost := _cost_text(_structure_cost(t, id))
			var cw := font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			ci.draw_string(font, base + Vector2(-cw / 2.0, 44), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.85, 0.5, 0.8 if _afford(t, _structure_cost(t, id)) else 0.35))
			continue
		# slots
		var n := t.slots(id)
		for i in n:
			var sp := _cv_slot_pos(base, i, n)
			var filled: bool = i < t.camp_structures[id]
			var hov: bool = cv_hover.get("type", "") == "slot" and cv_hover.id == id and cv_hover.i == i
			if filled and not (cv_dragging and cv_drag.get("from", "") == id and i == t.camp_structures[id] - 1):
				ci.draw_circle(sp, 12.0, Color(0.15, 0.12, 0.1, 0.9))
				Art.person(ci, sp + Vector2(0, 8), 1.3, t.color)
				ci.draw_arc(sp, 12.0, 0, TAU, 20, Color(1, 0.85, 0.4, 0.9 if hov else 0.6), 2.0)
			else:
				ci.draw_circle(sp, 12.0, Color(0, 0, 0, 0.35))
				ci.draw_dashed_line(sp + Vector2(-12, 0), sp + Vector2(12, 0), Color(1, 1, 1, 0.0), 1.0)
				for k in 10:
					var a0 := TAU * k / 10.0
					ci.draw_arc(sp, 12.0, a0, a0 + TAU / 20.0, 3, Color(1, 1, 1, 0.8 if hov else 0.45), 1.5)
	# pool: people not in structures
	var pr := _cv_pool_rect()
	ci.draw_rect(pr, Color(0, 0, 0, 0.35))
	ci.draw_rect(pr, Color(0.78, 0.62, 0.35, 0.5), false, 1.5)
	var pool := _cv_pool_count()
	var land := mini(pool, _land_slots(h.pos))
	var idle := pool - land
	if cv_dragging and cv_drag.get("from", "") == "pool":
		pool -= 1
	ci.draw_string(font, pr.position + Vector2(10, 18), "Working the land: %d    Idle: %d    (click an empty slot, or drag people into it)" % [land, idle], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.87, 0.78))
	for i in pool:
		var p := pr.position + Vector2(24 + i * 30, 70)
		var is_idle := i >= land
		Art.person(ci, p, 1.6, t.color if not is_idle else t.color.darkened(0.4))
		if is_idle:
			ci.draw_string(font, p + Vector2(-4, -22), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.5, 0.45))
	# the person being dragged
	if cv_dragging and not cv_drag.is_empty():
		var mp := camp_view.get_local_mouse_position()
		Art.person(ci, mp + Vector2(0, 10), 1.7, t.color)


## How grown the camp looks (0-2): by the equipment set up. Only for the camp screen's drawing.
func _camp_look(t: Tribe) -> int:
	var n := _equipment_count(t)
	return 0 if n < 2 else (1 if n < 5 else 2)


## Across the top of the camp screen: what the village still needs — the six Paleolithic technologies,
## the people and the turns in camp.
func _draw_camp_progress(ci: Control, sz: Vector2) -> void:
	var t := player
	var h := t.hearth()
	var items: Array = []   # [label, fraction, colour]
	for id in GameData.PALEO_TECHS:
		var td: Dictionary = GameData.TECHS[id]
		items.append([td.name, clampf(t.tech.get(id, 0.0) / GameData.TECH_COST, 0.0, 1.0), GameData.TECH_BRANCH_COLORS[td.branch]])
	items.append(["%d / %d people" % [t.population(), FOUND_POP], clampf(float(t.population()) / FOUND_POP, 0.0, 1.0), Color(0.45, 0.8, 1.0)])
	items.append(["%d / %d turns here" % [mini(t.camp_turns, FOUND_CAMP_TURNS), FOUND_CAMP_TURNS], clampf(float(t.camp_turns) / FOUND_CAMP_TURNS, 0.0, 1.0), Color(0.95, 0.75, 0.35)])
	var x0 := sz.x * 0.08
	var x1 := sz.x * 0.92
	var y := 30.0
	ci.draw_rect(Rect2(Vector2(x0 - 40, 4), Vector2(x1 - x0 + 80, 94)), Color(0, 0, 0, 0.35))
	var n := items.size()
	for i in n:
		var px := lerpf(x0, x1, i / float(n - 1))
		var f: float = items[i][1]
		var col: Color = items[i][2]
		var done := f >= 0.999
		ci.draw_circle(Vector2(px, y), 13.0, col if done else Color(0.18, 0.16, 0.13))
		if not done and f > 0.0:
			ci.draw_arc(Vector2(px, y), 11.0, -PI / 2.0, -PI / 2.0 + TAU * f, 24, col, 4.0)
		ci.draw_arc(Vector2(px, y), 13.0, 0, TAU, 24, Color(1, 0.92, 0.65) if done else Color(0.5, 0.45, 0.36), 2.0)
		if done:
			ci.draw_string(font, Vector2(px - 5, y + 5), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.1, 0.08, 0.05))
		var nm: String = items[i][0]
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var ly := y + (28.0 if i % 2 == 0 else 42.0)  # every other label one line lower, so long names don't collide
		ci.draw_string(font, Vector2(px - w / 2.0, ly), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.92, 0.7) if done else Color(0.7, 0.65, 0.56))
	var why := _can_found_now(h) if h != null else ""
	var need := "Ready: found the settlement [F]" if why == "" else "Permanent village — " + why
	var nw := font.get_string_size(need, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	ci.draw_string(font, Vector2(sz.x / 2.0 - nw / 2.0, 90), need, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 1.0, 0.55) if why == "" else Color(0.85, 0.8, 0.7))


## Tents for the people: more people, more tents; they get bigger as the camp level rises.
func _draw_camp_tents(ci: Control, gc: Vector2, sz: Vector2, lvl: int, people: int) -> void:
	var n := clampi(int(ceil(people / 2.0)), 1, 14)
	var s: float = [2.2, 2.6, 3.0][lvl]
	var rr: float = sz.x * 0.17 * [0.85, 1.0, 1.1][lvl]
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 99
	var spots: Array = []
	for i in n:
		var a := PI * 0.15 + TAU * i / maxf(n, 6.0) + rng2.randf_range(-0.12, 0.12)
		spots.append(gc + Vector2(cos(a) * rr * rng2.randf_range(0.85, 1.1), sin(a) * rr * 0.62 + 10))
	spots.sort_custom(func(a, b): return a.y < b.y)
	for p in spots:
		ci.draw_set_transform(p, 0.0, Vector2(s, s))
		Art.tent(ci, Vector2.ZERO, 1.0, player.color)
		ci.draw_set_transform(Vector2.ZERO)


func _refresh_camp_screen() -> void:
	if camp_layer == null or not camp_open:
		return
	var t := player
	var h := t.hearth()
	if h == null or not h.camped:
		_close_camp()
		return
	_clear(camp_left)
	camp_left.add_child(_small_label("THE CLAN'S CAMP", 13, Color(0.85, 0.68, 0.38)))
	camp_left.add_child(_small_label("Camp  ·  %d people" % h.population, 20, Color(1.0, 0.88, 0.55)))
	# what the village needs
	camp_left.add_child(_small_label("Ready to settle: %d / %d technologies" % [t.paleo_known(), GameData.PALEO_TECHS.size()], 13))
	camp_left.add_child(_bar(t.paleo_known(), GameData.PALEO_TECHS.size(), Color(0.85, 0.65, 0.3), "Learned: %s" % (", ".join(GameData.PALEO_TECHS.filter(func(id): return t.knows(id)).map(func(id): return GameData.TECHS[id].name)) if t.paleo_known() > 0 else "none yet")))
	var nxt := _next_to_learn(t)
	if nxt != "":
		camp_left.add_child(_small_label(nxt, 11, Color(0.7, 0.85, 1.0)))
	camp_left.add_child(HSeparator.new())
	camp_left.add_child(_small_label("Growth", 13))
	var has_camp := true
	camp_left.add_child(_bar(t.growth, t.growth_needed(), Color(0.45, 0.8, 1.0), "%d / %d — next person" % [int(t.growth), int(t.growth_needed())]))
	camp_left.add_child(_small_label("Morale", 13))
	var mt: Dictionary = GameData.MORALE_TIERS[_morale_tier(t)]
	camp_left.add_child(_bar(t.morale, 100.0, mt.color, "%s (%d) — %s" % [mt.name, int(t.morale), mt.desc]))
	camp_left.add_child(HSeparator.new())
	camp_left.add_child(_small_label("Food last turn", 13))
	var fb := ""
	var total := 0.0
	for k in t.src:
		if t.src[k] >= 0.05:
			fb += "+%.1f  %s\n" % [t.src[k], k]
			total += t.src[k]
	fb += "−%d  Eating\n" % t.population()
	var lup := _leader_upkeep(t)
	if lup > 0.0:
		fb += "−%d  War Chiefs (upkeep)\n" % int(lup)
	camp_left.add_child(_small_label(fb, 12))
	var spend := t.population() + lup
	camp_left.add_child(_small_label("Net: %+.1f   Store: %d / %d" % [total - spend, int(t.food), int(t.food_cap())], 13, Color(0.6, 1.0, 0.5) if total >= spend else Color(1.0, 0.5, 0.45)))
	camp_left.add_child(HSeparator.new())
	camp_left.add_child(_small_label("This camp teaches (knowledge per turn; hover for where it comes from)", 13))
	var teach := _camp_teaches(t, h.pos, h.herds) if h != null else {}
	if teach.is_empty():
		camp_left.add_child(_small_label("Nothing: this land teaches nothing new. Look for resources, rivers and places (Knowledge lens: 4).", 12, Color(0.65, 0.82, 1.0)))
	else:
		camp_left.add_child(_teaches_flow(t, h.pos, h.herds, 12, 8))
	camp_left.add_child(HSeparator.new())
	camp_left.add_child(_small_label("Land around the camp", 13))
	var lv := Control.new()
	lv.custom_minimum_size = Vector2(300, 250)
	lv.mouse_filter = Control.MOUSE_FILTER_STOP
	lv.draw.connect(func(): _draw_land_view(lv))
	lv.gui_input.connect(func(ev): _land_view_input(lv, ev))
	camp_left.add_child(lv)
	camp_left.add_child(_small_label("Each hex: food per turn from the people working it, materials and what it teaches. People go where they get the most food; click a hex to lock it (🔒 = worked first), click again to free it. Hover for details.", 11, Color(0.7, 0.66, 0.58)))
	camp_left.add_child(_small_label(_land_materials_text(t, h), 11, Color(0.85, 0.8, 0.7)))
	var fr := HBoxContainer.new()
	var fl := _small_label("Focus:")
	fl.autowrap_mode = TextServer.AUTOWRAP_OFF
	fr.add_child(fl)
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i := 0
	for f in GameData.FOCUSES:
		opt.add_item(GameData.FOCUSES[f])
		opt.set_item_metadata(i, f)
		if f == t.focus:
			opt.selected = i
		i += 1
	if t.custom_workers:
		opt.add_item("Custom")
		opt.set_item_metadata(i, "custom")
		opt.selected = i
	opt.item_selected.connect(func(idx):
		var f: String = opt.get_item_metadata(idx)
		if f != "custom":
			_set_focus(f))
	fr.add_child(opt)
	camp_left.add_child(fr)

	_clear(camp_right)
	var head_col := Color(0.85, 0.68, 0.38)
	var note_col := Color(0.7, 0.66, 0.58)
	# --- units
	camp_right.add_child(_small_label("TRAIN", 16, head_col))
	var tbox := VBoxContainer.new()
	tbox.add_child(_small_label("Hunter", 14, Color(1.0, 0.92, 0.65)))
	tbox.add_child(_small_label("One person from the Clan becomes a Hunter: scouts, hunts, escorts the Clan and gains levels.", 11, note_col))
	var tbtn := Button.new()
	tbtn.focus_mode = Control.FOCUS_NONE
	tbtn.add_theme_font_size_override("font_size", 12)
	var tw := _hunter_block(t)
	if t.hunter_training > 0:
		tbtn.text = "Training… %d turn%s left" % [t.hunter_training, "" if t.hunter_training == 1 else "s"]
		tbtn.disabled = true
	else:
		tbtn.text = "Train Hunter (%s, %d turns)" % [_cost_text(HUNTER_COST), HUNTER_TURNS]
		tbtn.disabled = tw != ""
		tbtn.tooltip_text = tw
	tbtn.pressed.connect(_train_hunter)
	tbox.add_child(tbtn)
	tbox.add_child(_small_label("War Chief", 14, Color(1.0, 0.92, 0.65)))
	tbox.add_child(_small_label(GameData.UNITS.leader.desc, 11, note_col))
	var lbtn := Button.new()
	lbtn.focus_mode = Control.FOCUS_NONE
	lbtn.add_theme_font_size_override("font_size", 12)
	var lwhy := _leader_block(t)
	var lturns := int(ceil((_build_work(GameData.UNITS.leader.cost) + _queue_left(t)) / _build_rate(t)))
	lbtn.text = "Train War Chief (%s · %d turns)" % [_cost_text(GameData.UNITS.leader.cost), lturns]
	lbtn.disabled = lwhy != ""
	lbtn.tooltip_text = lwhy
	lbtn.pressed.connect(_build_leader)
	tbox.add_child(lbtn)
	if t.lv("riverfolk") >= 4:
		tbox.add_child(_small_label("Canoe", 14, Color(1.0, 0.92, 0.65)))
		tbox.add_child(_small_label(GameData.UNITS.canoe.desc, 11, note_col))
		var cbtn := Button.new()
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.add_theme_font_size_override("font_size", 12)
		var cwhy := _canoe_block(t)
		var cturns := int(ceil((_build_work(GameData.UNITS.canoe.cost) + _queue_left(t)) / _build_rate(t)))
		cbtn.text = "Build Canoe (%s · %d turns)" % [_cost_text(GameData.UNITS.canoe.cost), cturns]
		cbtn.disabled = cwhy != ""
		cbtn.tooltip_text = cwhy
		cbtn.pressed.connect(_build_canoe)
		tbox.add_child(cbtn)
	camp_right.add_child(tbox)
	camp_right.add_child(HSeparator.new())
	# --- the build queue
	camp_right.add_child(_small_label("UNDER CONSTRUCTION", 16, head_col))
	if t.build_queue.is_empty():
		camp_right.add_child(_small_label("Nothing. Building takes turns: the materials are paid when you start, and you get them back if you stop.", 11, note_col))
	else:
		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 6)
		var bl := _small_label("Builders %d/%d" % [t.builders, MAX_BUILDERS], 13, Color(1.0, 0.92, 0.65))
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF  # wrapping labels in a row shrink to one letter wide
		brow.add_child(bl)
		for d in [-1, 1]:
			var bb := Button.new()
			bb.text = "−" if d < 0 else "+"
			bb.focus_mode = Control.FOCUS_NONE
			bb.custom_minimum_size = Vector2(28, 26)
			bb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bb.tooltip_text = "Builders are taken from the land (less food). Each adds %.1f work a turn." % BUILD_PER_BUILDER
			bb.pressed.connect(func(): _set_builders(d))
			brow.add_child(bb)
		var wl := _small_label("%.1f work a turn" % _build_rate(t), 11, note_col)
		wl.autowrap_mode = TextServer.AUTOWRAP_OFF
		brow.add_child(wl)
		camp_right.add_child(brow)
		for qi in t.build_queue.size():
			var q: Dictionary = t.build_queue[qi]
			var qrow := HBoxContainer.new()
			qrow.add_theme_constant_override("separation", 6)
			var qname := _queue_name(q)
			var qcol := VBoxContainer.new()
			qcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tl := _queue_turns(t, qi)
			qcol.add_child(_small_label("%d. %s — %d turn%s" % [qi + 1, qname, tl, "" if tl == 1 else "s"], 13, Color(1.0, 0.92, 0.65) if qi == 0 else Color(0.85, 0.8, 0.7)))
			var pb := ProgressBar.new()
			pb.max_value = q.work
			pb.value = q.done
			pb.show_percentage = false
			pb.custom_minimum_size = Vector2(0, 6)
			qcol.add_child(pb)
			qrow.add_child(qcol)
			var xb := Button.new()
			xb.text = "✕"
			xb.focus_mode = Control.FOCUS_NONE
			xb.tooltip_text = "Stop building: all materials back."
			xb.pressed.connect(func(): _cancel_build(qi))
			qrow.add_child(xb)
			camp_right.add_child(qrow)
	camp_right.add_child(HSeparator.new())
	# --- new structures
	camp_right.add_child(_small_label("BUILD", 16, head_col))
	var avail: Array = GameData.STRUCTURE_ORDER.filter(func(id): return not t.camp_structures.has(id) and not _queued(t, id) and _structure_unlocked(t, id))
	if avail.is_empty():
		camp_right.add_child(_small_label("Nothing new to build right now. See below what your technologies will unlock next.", 11, note_col))
	for id in avail:
		var sd: Dictionary = GameData.STRUCTURES[id]
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		box.add_child(_small_label(sd.name, 14, Color(1.0, 0.92, 0.65)))
		var d: String = sd.base
		if sd.slots > 0:
			d += " · %s: %s" % [sd.role, sd.worker]
		box.add_child(_small_label(d, 11, note_col))
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		var bturns := int(ceil((_build_work(_structure_cost(t, id)) + _queue_left(t)) / _build_rate(t)))
		btn.text = "%s (%s · %d turn%s)" % ["Rebuild" if t.built_before.has(id) else "Build", _cost_text(_structure_cost(t, id)), bturns, "" if bturns == 1 else "s"]
		btn.disabled = not _afford(t, _structure_cost(t, id))
		if t.built_before.has(id):
			btn.tooltip_text = "Built at an earlier camp: the Clan remembers how, half price."
		btn.pressed.connect(func(): _build_structure(id))
		box.add_child(btn)
		camp_right.add_child(box)
		camp_right.add_child(HSeparator.new())
	# --- upgrades of what stands
	var ups: Array = GameData.STRUCTURE_ORDER.filter(func(id): return t.camp_structures.has(id) and t.tier(id) < GameData.MAX_CAMP_TIER)
	if not ups.is_empty():
		camp_right.add_child(_small_label("UPGRADE", 16, head_col))
		camp_right.add_child(_small_label("Tier 2 needs level 2 in the heritage that goes with it (the Stone Hearth needs Fire Mastery). It adds a slot and makes effects 50% stronger. Tier 3 comes with the village.", 11, note_col))
		for id in ups:
			var tr := t.tier(id)
			var row := VBoxContainer.new()
			row.add_child(_small_label("%s  %s" % [GameData.STRUCTURE_TIERS[id][tr - 1], "★".repeat(tr)], 13, Color(1.0, 0.9, 0.6)))
			var why := _upgrade_block(t, id)
			var ub := Button.new()
			ub.focus_mode = Control.FOCUS_NONE
			ub.add_theme_font_size_override("font_size", 12)
			var uturns := int(ceil((_build_work(_tier_cost(id, tr + 1)) + _queue_left(t)) / _build_rate(t)))
			ub.text = "Upgrade to %s (%s · %d turn%s)" % [GameData.STRUCTURE_TIERS[id][tr], _cost_text(_tier_cost(id, tr + 1)), uturns, "" if uturns == 1 else "s"]
			ub.disabled = why != ""
			ub.tooltip_text = why
			if why != "":
				ub.text += "  — " + why
			ub.pressed.connect(func(): _upgrade_structure(id))
			row.add_child(ub)
			camp_right.add_child(row)
		camp_right.add_child(HSeparator.new())
	# --- wonders that have come within reach
	var seen: Array = GameData.WONDER_ORDER.filter(func(w): return _wonder_visible(w))
	camp_right.add_child(_small_label("WONDERS", 16, head_col))
	if seen.is_empty():
		camp_right.add_child(_small_label("Wonders appear here once your tribe has the knowledge and heritage for them.", 11, note_col))
	for wid in seen:
		var wd: Dictionary = GameData.WONDERS[wid]
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		var owner := _wonder_owner(wid)
		var pic := Assets.texture("wonder", wid)
		if pic:
			var tr := TextureRect.new()
			tr.texture = pic
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.custom_minimum_size = Vector2(0, 190)
			tr.clip_contents = true
			box.add_child(tr)
		box.add_child(_small_label(wd.name, 14, Color(1.0, 0.9, 0.55) if owner == player else (Color(0.6, 0.55, 0.5) if owner else Color(0.95, 0.85, 0.65))))
		box.add_child(_small_label(wd.history, 11, Color(0.65, 0.62, 0.56)))
		box.add_child(_small_label("Bonus: " + wd.bonus, 11, Color(0.75, 0.85, 0.65)))
		if owner:
			box.add_child(_small_label("✓ Built by you" if owner == player else "✗ Built by the %s" % owner.tribe_name, 12, Color(0.6, 1.0, 0.5) if owner == player else Color(1.0, 0.5, 0.45)))
		elif not t.wonder.is_empty() and t.wonder.id == wid:
			box.add_child(_small_label("Under construction: %d / %d work (1 + %d workers per turn)" % [int(t.wonder.progress), wd.work, t.wonder_workers], 12, Color(1.0, 0.85, 0.4)))
		else:
			var reqs := _wonder_reqs(wid)
			var left := ""
			for r in reqs.slice(reqs.size() - 2):
				left += ("✓ " if r[1] else "✗ ") + r[0] + "\n"
			box.add_child(_small_label(left.strip_edges(), 11, Color(0.8, 0.76, 0.68)))
			var wbtn := Button.new()
			wbtn.text = "Begin construction (%s)" % _cost_text(wd.cost)
			wbtn.focus_mode = Control.FOCUS_NONE
			wbtn.add_theme_font_size_override("font_size", 12)
			var why := _wonder_block(wid)
			wbtn.disabled = why != ""
			wbtn.tooltip_text = why
			wbtn.pressed.connect(func(): _start_wonder(wid))
			box.add_child(wbtn)
		camp_right.add_child(box)
		camp_right.add_child(HSeparator.new())
	var hidden := GameData.WONDER_ORDER.size() - seen.size()
	if hidden > 0:
		camp_right.add_child(_small_label("%d more wonder%s of this age still to be discovered." % [hidden, "" if hidden == 1 else "s"], 11, note_col))
		camp_right.add_child(HSeparator.new())
	# --- what progress will unlock
	var locked: Array = GameData.STRUCTURE_ORDER.filter(func(id): return not t.camp_structures.has(id) and not _structure_unlocked(t, id))
	if not locked.is_empty():
		camp_right.add_child(_small_label("UNLOCKS LATER", 16, head_col))
		for id in locked:
			var missing: Array = _structure_reqs(t, id).filter(func(x): return not x[1]).map(func(x): return x[0])
			camp_right.add_child(_small_label("%s — needs %s" % [GameData.STRUCTURES[id].name, ", ".join(missing)], 11, Color(0.58, 0.55, 0.5)))
	camp_view.queue_redraw()


func _bar(v: float, mx: float, col: Color, text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var pb := ProgressBar.new()
	pb.max_value = maxf(mx, 0.001)
	pb.value = v
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 12)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fill)
	box.add_child(pb)
	box.add_child(_small_label(text, 11, Color(0.75, 0.7, 0.62)))
	return box


## "Fire Mastery +2.2, Rituals +1.9 …" as separate labels; hovering one shows where its points come from.
func _teaches_flow(t: Tribe, pos: Vector2i, herds: int, size: int, limit: int) -> HFlowContainer:
	var parts := _camp_teaches_parts(t, pos, herds)
	var d := _camp_teaches(t, pos, herds)
	var ids: Array = d.keys()
	ids.sort_custom(func(a, b): return d[a] > d[b])
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 2)
	ids = ids.slice(0, limit)
	for i in ids.size():
		var id: String = ids[i]
		var l := _small_label("%s +%s%s" % [GameData.TECHS[id].name, str(snappedf(d[id], 0.1)).trim_suffix(".0"), "," if i < ids.size() - 1 else ""], size, GameData.TECH_BRANCH_COLORS[GameData.TECHS[id].branch].lightened(0.35))
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.mouse_default_cursor_shape = Control.CURSOR_HELP
		l.tooltip_text = _teach_source_tip(id, parts)
		fl.add_child(l)
	return fl


## The camp's land on the camp screen, Civ city-screen style: the 7 hexes with what each yields.
const LAND_VIEW_CENTER := Vector2(150, 122)


## How many of the camp's people work the hexes now (after the equipment and the herders).
func _land_workers(t: Tribe, h: Band) -> int:
	var herders := int(ceil(h.herds / 3.0)) if h.herds > 0 else 0
	var land := mini(_cv_pool_count(), _land_slots(h.pos))
	return maxi(0, land - mini(land, herders))


## Materials and knowledge one hex of the camp's land gives (for the land view).
func _hex_gives(t: Tribe, hx: Vector2i) -> Dictionary:
	var tile: Dictionary = tiles[hx]
	var mats := {}
	var r: String = tile.get("res", "")
	if r != "" and _res_known(t, r) and GameData.RESOURCES[r].get("mat", "") != "":
		mats[GameData.RESOURCES[r].mat] = int(GameData.RESOURCES[r].get("amount", 1))
	match tile.poi:
		"quarry":
			mats["flint"] = mats.get("flint", 0) + 1
		"cave":
			mats["ochre"] = mats.get("ochre", 0) + 1
	var teach := _tile_teaches(t, hx)
	var td: Dictionary = GameData.TECH_LAND_TERRAIN.get(tile.terrain, {})
	for id in td:
		teach[id] = teach.get(id, 0.0) + td[id]
	return {"mats": mats, "teach": teach}


func _draw_land_view(ci: Control) -> void:
	var t := player
	var h := t.hearth()
	if h == null:
		return
	var plan := _land_plan(h, _land_workers(t, h))
	for dh in Hex.in_range(Vector2i.ZERO, 1):
		var hx: Vector2i = h.pos + dh
		var c := LAND_VIEW_CENTER + Hex.to_pixel(dh)
		var pts := Hex.corners(c)
		if not tiles.has(hx) or not _passable(hx):
			ci.draw_colored_polygon(pts, Color(0.12, 0.24, 0.36) if tiles.has(hx) else Color(0.1, 0.1, 0.1))
			pts.append(pts[0])
			ci.draw_polyline(pts, Color(0, 0, 0, 0.5), 1.0)
			continue
		var tile: Dictionary = tiles[hx]
		var gt := Art.ground_tex(tile.terrain)
		if gt:
			Art.textured_hex(ci, c, gt, Color(0.8, 0.8, 0.8), 1.0)
		else:
			ci.draw_colored_polygon(pts, GameData.TERRAIN[tile.terrain].color.darkened(0.15))
		var worked: Array = plan.get(hx, [])
		var locked := t.locked_land.has(hx)
		var edge := pts.duplicate()
		edge.append(edge[0])
		ci.draw_polyline(edge, Color(1.0, 0.85, 0.4) if locked else (Color(1, 1, 1, 0.45) if not worked.is_empty() else Color(0, 0, 0, 0.45)), 2.5 if locked else 1.2)
		var r: String = tile.get("res", "")
		if r != "" and _res_known(t, r):
			Art.resource(ci, c + Vector2(-2, 4), r, false)
		elif tile.poi != "":
			ci.draw_circle(c + Vector2(15, -14), 5, Color(1.0, 0.85, 0.45, 0.9))
		# food per turn from the people working this hex
		var food := 0.0
		var game_food := 0.0
		for w in worked:
			food += w[2]
			if w[0] == "game":
				game_food += w[2]
		if food > 0.0:
			var icon := Assets.texture("icon", "yields/" + ("food_game" if game_food >= food / 2.0 else "food_plants"))
			var ip := c + Vector2(-12, -4)
			if icon:
				ci.draw_texture_rect(icon, Rect2(ip - Vector2(8, 8), Vector2(16, 16)), false)
			else:
				ci.draw_circle(ip, 6, Color(0.95, 0.55, 0.3))
			var txt := str(snappedf(food, 0.1)).trim_suffix(".0")
			ci.draw_string_outline(font, ip + Vector2(10, 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0, 0, 0, 0.9))
			ci.draw_string(font, ip + Vector2(10, 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.8))
		var gives := _hex_gives(t, hx)
		var mx := -14.0
		for m in gives.mats:
			Art.art(ci, "icon", "materials/" + m, c + Vector2(mx, -22), 13, false)
			ci.draw_string_outline(font, c + Vector2(mx + 6, -17), str(gives.mats[m]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(0, 0, 0, 0.9))
			ci.draw_string(font, c + Vector2(mx + 6, -17), str(gives.mats[m]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
			mx += 16.0
		# worker places: a figure where someone works, an empty ring where someone could, a cross where the land is spent
		var cap := _hex_slots(hx)
		for k in 2:
			var sp := c + Vector2(-8 + k * 16, 20)
			if k < worked.size():
				ci.draw_circle(sp, 6.5, Color(0.1, 0.08, 0.06, 0.9))
				Art.person(ci, sp + Vector2(0, 5), 0.8, t.color)
			elif k < cap:
				ci.draw_arc(sp, 6.5, 0, TAU, 14, Color(1, 1, 1, 0.7), 1.5)
			else:
				ci.draw_circle(sp, 6.5, Color(0, 0, 0, 0.35))
				ci.draw_line(sp + Vector2(-4, -4), sp + Vector2(4, 4), Color(0.75, 0.35, 0.3), 1.5)
		if locked:
			var lp := c + Vector2(19, 6)
			ci.draw_rect(Rect2(lp + Vector2(-4, -1), Vector2(8, 7)), Color(1.0, 0.85, 0.4))
			ci.draw_arc(lp + Vector2(0, -1), 3.0, PI, TAU, 8, Color(1.0, 0.85, 0.4), 1.5)


## Which hex of the land view is under a point (or a hex far away when none).
func _land_view_hex(pos: Vector2) -> Vector2i:
	var h := player.hearth()
	if h == null:
		return Vector2i(-9999, -9999)
	var dh := Hex.from_pixel(pos - LAND_VIEW_CENTER)
	if Hex.distance(dh, Vector2i.ZERO) > 1:
		return Vector2i(-9999, -9999)
	return h.pos + dh


func _land_view_input(ci: Control, ev: InputEvent) -> void:
	var hx := _land_view_hex(ev.position) if ev is InputEventMouse else Vector2i(-9999, -9999)
	if ev is InputEventMouseMotion:
		ci.tooltip_text = _land_hex_tip(hx)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if tiles.has(hx) and _passable(hx) and _hex_slots(hx) > 0:
			_toggle_land_lock(hx)
			_refresh_camp_screen()
		elif player.locked_land.has(hx):
			player.locked_land.erase(hx)
			_refresh_camp_screen()


## Hover text for a hex of the land view.
func _land_hex_tip(hx: Vector2i) -> String:
	var t := player
	var h := t.hearth()
	if h == null or not tiles.has(hx):
		return ""
	var tile: Dictionary = tiles[hx]
	if not _passable(hx):
		return "%s — can't be worked." % GameData.TERRAIN[tile.terrain].name
	var lines: Array[String] = [GameData.TERRAIN[tile.terrain].name]
	var r: String = tile.get("res", "")
	if r != "" and _res_known(t, r):
		lines[0] += " · " + GameData.RESOURCES[r].name
	if tile.poi != "":
		lines[0] += " · " + GameData.POI[tile.poi].name if GameData.POI.has(tile.poi) else ""
	lines.append("Game %.1f · plants %.1f left (regrows over time)" % [tile.game, tile.plants])
	var plan := _land_plan(h, _land_workers(t, h))
	var worked: Array = plan.get(hx, [])
	var cap := _hex_slots(hx)
	if cap == 0:
		lines.append("Spent: no food left to work here until it regrows.")
	else:
		var food := 0.0
		for w in worked:
			food += w[2]
		lines.append("People here: %d of %d places · food %s a turn" % [worked.size(), cap, str(snappedf(food, 0.1)).trim_suffix(".0")])
	var gives := _hex_gives(t, hx)
	if not gives.mats.is_empty():
		lines.append("Materials every turn: " + ", ".join(gives.mats.keys().map(func(m): return "%d %s" % [gives.mats[m], GameData.MATERIALS[m].name.to_lower()])))
	if not gives.teach.is_empty():
		lines.append("Teaches: " + _teaches_text(gives.teach, 4))
	lines.append("Locked: worked first. Click to free it." if t.locked_land.has(hx) else "Click to lock: people work here first.")
	return "\n".join(lines)


## The materials the camp's land as a whole gives now and then (forest, grassland, river).
func _land_materials_text(t: Tribe, h: Band) -> String:
	if h == null:
		return ""
	var terr := {}
	for a in _camp_area(h.pos):
		terr[tiles[a].terrain] = true
	var parts: Array[String] = []
	if terr.has("forest"):
		parts.append("wood (forest, most turns)")
	if terr.has("grassland") or terr.has("plains"):
		parts.append("fiber (grass, while people gather)")
	if _near_river(h.pos):
		parts.append("clay (river, every other turn)")
	return "The land as a whole also gives: " + (", ".join(parts) if not parts.is_empty() else "nothing more") + "."


# ================================================================ resource bar

func _build_resource_bar() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 16
	add_child(layer)
	ui_top = CanvasLayer.new()
	ui_top.layer = 19
	add_child(ui_top)
	var panel := PanelContainer.new()
	panel.theme = _make_theme()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.065, 0.05, 0.92)
	sb.border_color = Color(0.78, 0.62, 0.35, 0.6)
	sb.border_width_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_bottom = 40
	layer.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	res_bar = HBoxContainer.new()
	res_bar.add_theme_constant_override("separation", 14)
	res_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(res_bar)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(6, 0)
	res_bar.add_child(pad)
	for k in ["people", "food", "growth", "morale", "mats"] + GameData.MATERIAL_ORDER + ["fame", "season", "turn"]:
		if k == "mats":
			mats_btn = Button.new()
			mats_btn.focus_mode = Control.FOCUS_NONE
			mats_btn.add_theme_font_size_override("font_size", 13)
			mats_btn.tooltip_text = "Show or hide your materials."
			mats_btn.pressed.connect(func():
				mats_open = not mats_open
				_refresh_resource_bar())
			res_bar.add_child(mats_btn)
			continue
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 3)
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(24, 24)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var key: String = k
		icon.draw.connect(func(): _draw_res_icon(icon, key))
		item.add_child(icon)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 14)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(l)
		res_bar.add_child(item)
		res_items[k] = {"box": item, "label": l}
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 4)
	row.add_child(btns)
	for bdef in [["Civilization [T]", _toggle_drawer], ["Knowledge [K]", _open_tech], ["Overview [O]", _open_overview], ["Timeline [L]", _toggle_timeline], ["Help [F1]", _open_help], ["Menu", _toggle_menu]]:
		var tb := Button.new()
		tb.text = bdef[0]
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 13)
		tb.pressed.connect(bdef[1])
		btns.add_child(tb)


func _draw_res_icon(ci: Control, k: String) -> void:
	var c := Vector2(12, 13)
	match k:
		"people":
			Art.person(ci, c + Vector2(0, 8), 1.4, player.color)
		"food":
			ci.draw_circle(c + Vector2(-2, -1), 6, Color(0.85, 0.35, 0.25))
			ci.draw_line(c + Vector2(2, 3), c + Vector2(8, 8), Color(0.95, 0.92, 0.85), 2.5)
		"growth":
			ci.draw_line(c + Vector2(0, 8), c + Vector2(0, -4), Color(0.4, 0.75, 0.3), 2.0)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2), c + Vector2(-8, -6), c + Vector2(-2, 2)]), Color(0.45, 0.85, 0.35))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(8, -9), c + Vector2(2, 0)]), Color(0.45, 0.85, 0.35))
		"morale":
			var col := Color(0.5, 0.85, 0.4) if player.morale >= 60 else (Color(0.95, 0.8, 0.3) if player.morale >= 35 else Color(0.95, 0.35, 0.3))
			ci.draw_circle(c, 9, col)
			ci.draw_circle(c + Vector2(-3, -2), 1.5, Color.BLACK)
			ci.draw_circle(c + Vector2(3, -2), 1.5, Color.BLACK)
			var smile := 1.0 if player.morale >= 60 else (0.0 if player.morale >= 35 else -1.0)
			if smile == 0.0:
				ci.draw_line(c + Vector2(-4, 4), c + Vector2(4, 4), Color.BLACK, 1.5)
			else:
				ci.draw_arc(c + Vector2(0, 4 - 3 * smile), 4, 0.3 if smile > 0 else PI + 0.3, PI - 0.3 if smile > 0 else TAU - 0.3, 8, Color.BLACK, 1.5)
		"fame":
			var pts := PackedVector2Array()
			for i in 10:
				var r := 9.0 if i % 2 == 0 else 4.0
				var a := -PI / 2.0 + TAU * i / 10.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			ci.draw_colored_polygon(pts, Color(1.0, 0.85, 0.3))
		"season":
			var sc: Color = GameData.SEASONS[_season()].color
			ci.draw_circle(c, 8, sc)
			if _season() == 3:
				for i in 3:
					var a := TAU * i / 3.0
					ci.draw_line(c - Vector2(cos(a), sin(a)) * 6, c + Vector2(cos(a), sin(a)) * 6, Color.WHITE, 1.5)
		"turn":
			ci.draw_arc(c, 8, 0, TAU, 20, Color(0.9, 0.85, 0.7), 1.5)
			ci.draw_line(c, c + Vector2(0, -6), Color(0.9, 0.85, 0.7), 1.5)
			ci.draw_line(c, c + Vector2(4, 2), Color(0.9, 0.85, 0.7), 1.5)
		_:
			Art.material(ci, c + Vector2(15, 14), k, false)


func _fame_tooltip() -> String:
	var s := "Fame is your score: technologies learned (%d each), new ages (%d), wonders (%d) and founding a city (%d).\n" % [GameData.FAME_PER_TECH, GameData.FAME_AGE, GameData.FAME_WONDER, GameData.FAME_CITY]
	var ranked: Array = tribes.filter(func(x): return not x.minor)
	ranked.sort_custom(func(a, b): return a.fame > b.fame)
	for t in ranked:
		s += "\n%s: %d Fame, %d technologies%s" % [t.tribe_name, t.fame, t.known_count(), ", %d wonder%s" % [t.wonders.size(), "" if t.wonders.size() == 1 else "s"] if not t.wonders.is_empty() else ""]
	return s


func _refresh_resource_bar() -> void:
	_refresh_turn_counter()
	if res_bar == null:
		return
	var t := player
	var vals := {
		"people": "%d/%d" % [t.population(), FOUND_POP],
		"food": "%d/%d (%+.0f)" % [int(t.food), int(t.food_cap()), t.last_income - t.population()],
		"growth": "%d/%d" % [int(t.growth), int(t.growth_needed())],
		"morale": "%d" % int(t.morale),
		"turn": "%s  (turn %d)" % [GameData.year_text(turn), turn],
		"fame": "%d" % t.fame,
		"season": GameData.SEASONS[_season()].name,
	}
	var nums := {"people": t.population(), "food": int(t.food), "growth": int(t.growth), "morale": int(t.morale), "fame": t.fame}
	for m in GameData.MATERIAL_ORDER:
		vals[m] = str(t.materials[m])
		nums[m] = t.materials[m]
	var tips := {
		"people": "People in your tribe. %d needed to found the settlement (your first village)." % FOUND_POP,
		"growth": "Growth toward the next person. Births only happen while you have a camp.",
		"morale": "Morale: %s\n%s\n\nDrops with unemployment, hunger and deaths; rises with surplus food, drummers and keepers." % [GameData.MORALE_TIERS[_morale_tier(t)].name, GameData.MORALE_TIERS[_morale_tier(t)].desc],
		"turn": "This turn covers %d years. The nomad age begins in %s; early turns cover centuries, later ones single years." % [GameData.years_per_turn_at(GameData.year_of(turn)), GameData.year_text(1)],
		"season": "%s: %s\nNext: %s" % [GameData.SEASONS[_season()].name, GameData.SEASONS[_season()].desc, GameData.SEASONS[(_season() + 1) % 4].name],
		"fame": _fame_tooltip(),
	}
	var fb := "Food store / capacity (net change last turn)\n"
	for k in t.src:
		if t.src[k] >= 0.05:
			fb += "\n+%.1f %s" % [t.src[k], k]
	fb += "\n−%d Eating" % t.population()
	if _leader_upkeep(t) > 0.0:
		fb += "\n−%d War Chiefs (upkeep)" % int(_leader_upkeep(t))
	tips["food"] = fb
	for m in GameData.MATERIAL_ORDER:
		tips[m] = GameData.MATERIALS[m].name
	var mat_total := 0
	for m in GameData.MATERIAL_ORDER:
		mat_total += t.materials[m]
		res_items[m].box.visible = mats_open
	mats_btn.text = ("Materials %d  −" if mats_open else "Materials %d  +") % mat_total
	for k in res_items:
		var it: Dictionary = res_items[k]
		it.label.text = vals[k]
		it.box.tooltip_text = tips[k]
		it.box.get_child(0).queue_redraw()
		if nums.has(k) and res_last.has(k) and nums[k] != res_last[k]:
			var up: bool = nums[k] > res_last[k]
			it.label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.45) if up else Color(1.0, 0.45, 0.4))
			var tw := create_tween()
			tw.tween_interval(1.2)
			tw.tween_callback(func(): it.label.remove_theme_color_override("font_color"))
		if nums.has(k):
			res_last[k] = nums[k]


## Brief summary of what changed over the turn.
func _turn_summary(before: Dictionary) -> void:
	var t := player
	var parts: Array[String] = []
	var df := int(round(t.food - before.food))
	if df != 0:
		parts.append("%+d food" % df)
	for m in GameData.MATERIAL_ORDER:
		var d: int = t.materials[m] - before.mats[m]
		if d != 0:
			parts.append("%+d %s" % [d, GameData.MATERIALS[m].name.to_lower()])
	var dp: int = t.population() - before.pop
	if dp != 0:
		parts.append("%+d %s" % [dp, "person" if absi(dp) == 1 else "people"])
	if not parts.is_empty():
		_toast("%s:  %s" % [GameData.year_text(turn), "  ·  ".join(parts)])


# ================================================================ UI

func _make_theme() -> Theme:
	return UITheme.make()  # one shared look for the whole game


func _header(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38))
	l.add_theme_font_size_override("font_size", 13)
	parent.add_child(l)
	var line := ColorRect.new()
	line.color = Color(0.78, 0.62, 0.35, 0.4)
	line.custom_minimum_size = Vector2(0, 1)
	parent.add_child(line)


func _rich(parent: Control) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.custom_minimum_size = Vector2(320, 0)
	parent.add_child(r)
	return r


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var theme := _make_theme()
	minimap = Control.new()
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = 12
	minimap.offset_right = 12 + 240
	minimap.offset_top = -12 - 170
	minimap.offset_bottom = -12
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.draw.connect(_draw_minimap)
	minimap.gui_input.connect(_minimap_input)
	ui.add_child(minimap)
	_build_lens_bar(ui, theme)

	# Toasts sit just above the unit panel (historic banners use the top of the screen)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_box.offset_left = -330
	toast_box.offset_right = 330
	toast_box.offset_bottom = -134
	toast_box.offset_top = -134
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(toast_box)

	# ---- Tribe drawer (T): status, heritage, camp, knowledge, chronicle
	drawer = PanelContainer.new()
	drawer.theme = theme
	drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	drawer.offset_left = -360
	drawer.offset_right = 0
	drawer.offset_top = 44
	drawer.offset_bottom = -108
	drawer.visible = false
	ui.add_child(drawer)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	drawer.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	margin.add_child(vb)
	var hrow := HBoxContainer.new()
	vb.add_child(hrow)
	var hl := Label.new()
	hl.text = "YOUR CIVILIZATION"
	drawer_title = hl
	hl.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38))
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(hl)
	var xb := Button.new()
	xb.text = "Close [T]"
	xb.focus_mode = Control.FOCUS_NONE
	xb.pressed.connect(_toggle_drawer)
	hrow.add_child(xb)
	status_label = _rich(vb)

	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 300)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tabs)
	var hs := ScrollContainer.new()
	hs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hs.name = "Heritage"
	tabs.add_child(hs)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hs.add_child(hv)
	for k in GameData.HERITAGE_ORDER:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		var top := HBoxContainer.new()
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		top.add_child(l)
		var v := Label.new()
		v.add_theme_font_size_override("font_size", 12)
		v.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
		top.add_child(v)
		row.add_child(top)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		var fill := StyleBoxFlat.new()
		fill.bg_color = GameData.HERITAGE[k].color
		fill.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		var nb := Label.new()
		nb.add_theme_font_size_override("font_size", 11)
		nb.add_theme_color_override("font_color", Color(0.7, 0.66, 0.58))
		row.add_child(nb)
		hv.add_child(row)
		heritage_rows[k] = {"label": l, "value": v, "bar": bar, "next": nb}
	var cs := ScrollContainer.new()
	cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cs.name = "Camp"
	tabs.add_child(cs)
	camp_box = VBoxContainer.new()
	camp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cs.add_child(camp_box)
	var ks := ScrollContainer.new()
	ks.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ks.name = "Knowledge"
	tabs.add_child(ks)
	crafts_box = VBoxContainer.new()
	crafts_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ks.add_child(crafts_box)
	log_label = RichTextLabel.new()
	log_label.name = "Chronicle"
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 12)
	log_label.add_theme_font_size_override("bold_font_size", 12)
	tabs.add_child(log_label)

	# ---- Unit panel at the bottom: portrait, info and only the actions that apply
	unit_panel = PanelContainer.new()
	unit_panel.theme = theme
	unit_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	unit_panel.offset_left = 264
	unit_panel.offset_right = -284
	unit_panel.offset_top = -122
	unit_panel.offset_bottom = -10
	unit_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN  # more text pushes it up, never off the screen
	ui.add_child(unit_panel)
	var um := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		um.add_theme_constant_override("margin_" + side, 8)
	unit_panel.add_child(um)
	var uh := HBoxContainer.new()
	uh.add_theme_constant_override("separation", 10)
	um.add_child(uh)
	unit_portrait = Control.new()
	unit_portrait.custom_minimum_size = Vector2(96, 96)
	unit_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unit_portrait.draw.connect(_draw_portrait)
	uh.add_child(unit_portrait)
	var uv := VBoxContainer.new()
	uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uv.add_theme_constant_override("separation", 4)
	uh.add_child(uv)
	band_label = RichTextLabel.new()
	band_label.bbcode_enabled = true
	band_label.fit_content = true
	band_label.scroll_active = false
	band_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	band_label.add_theme_font_size_override("normal_font_size", 13)
	band_label.add_theme_font_size_override("bold_font_size", 14)
	uv.add_child(band_label)
	action_row = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	uv.add_child(action_row)
	for a in ACTIONS:
		var id: String = a[0]
		if id == "end":
			continue
		var btn := Button.new()
		btn.text = a[1]
		btn.tooltip_text = a[2]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(func(): _on_action(id))
		action_row.add_child(btn)
		buttons[id] = btn

	# ---- Big End Turn button
	end_btn = Button.new()
	end_btn.theme = theme
	end_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	end_btn.offset_left = -272
	end_btn.offset_right = -12
	end_btn.offset_top = -100
	end_btn.offset_bottom = -12
	end_btn.focus_mode = Control.FOCUS_NONE
	end_btn.add_theme_font_size_override("font_size", 20)
	end_btn.tooltip_text = ACTIONS[ACTIONS.size() - 1][2]
	end_btn.pressed.connect(func(): _on_action("end"))
	ui.add_child(end_btn)
	buttons["end"] = end_btn
	_build_turn_counter(ui, theme)

	# ---- Notifications along the right edge
	notif_box = VBoxContainer.new()
	notif_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	notif_box.offset_left = -302
	notif_box.offset_right = -12
	notif_box.offset_top = 56
	notif_box.add_theme_constant_override("separation", 6)
	ui.add_child(notif_box)

	# ---- Suggested camp sites (Make Camp picker)
	sug_panel = PanelContainer.new()
	sug_panel.theme = theme
	sug_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sug_panel.offset_left = 12
	sug_panel.offset_top = 54
	sug_panel.custom_minimum_size = Vector2(400, 0)
	sug_panel.visible = false
	ui.add_child(sug_panel)
	var sm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		sm.add_theme_constant_override("margin_" + side, 10)
	sug_panel.add_child(sm)
	sug_box = VBoxContainer.new()
	sug_box.add_theme_constant_override("separation", 6)
	sm.add_child(sug_box)

	# ---- First-turn tips
	tip_panel = PanelContainer.new()
	tip_panel.theme = theme
	tip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tip_panel.offset_left = 12
	tip_panel.offset_top = 54
	tip_panel.custom_minimum_size = Vector2(340, 0)
	tip_panel.visible = false
	ui.add_child(tip_panel)
	var tm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		tm.add_theme_constant_override("margin_" + side, 10)
	tip_panel.add_child(tm)
	var tv := VBoxContainer.new()
	tm.add_child(tv)
	tip_label = RichTextLabel.new()
	tip_label.bbcode_enabled = true
	tip_label.fit_content = true
	tip_label.custom_minimum_size = Vector2(320, 0)
	tip_label.add_theme_font_size_override("normal_font_size", 13)
	tip_label.add_theme_font_size_override("bold_font_size", 14)
	tv.add_child(tip_label)
	var tb := HBoxContainer.new()
	tv.add_child(tb)
	var ok := Button.new()
	ok.text = "Got it"
	ok.focus_mode = Control.FOCUS_NONE
	ok.pressed.connect(_dismiss_tip)
	tb.add_child(ok)
	var off := Button.new()
	off.text = "Hide all tips"
	off.focus_mode = Control.FOCUS_NONE
	off.pressed.connect(func():
		GameSettings.set_value("tips", false)
		tip_panel.visible = false)
	tb.add_child(off)

	# ---- Cursor tooltip for the hovered hex
	var tip_layer := CanvasLayer.new()
	tip_layer.layer = 18
	add_child(tip_layer)
	hex_panel = PanelContainer.new()
	hex_panel.theme = theme
	hex_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hex_panel.visible = false
	tip_layer.add_child(hex_panel)
	var hm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		hm.add_theme_constant_override("margin_" + side, 8)
	hm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hex_panel.add_child(hm)
	tile_label = RichTextLabel.new()
	tile_label.bbcode_enabled = true
	tile_label.fit_content = true
	tile_label.scroll_active = false
	tile_label.custom_minimum_size = Vector2(290, 0)
	tile_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_label.add_theme_font_size_override("normal_font_size", 13)
	tile_label.add_theme_font_size_override("bold_font_size", 13)
	hm.add_child(tile_label)

	popup_layer = CanvasLayer.new()
	popup_layer.layer = 22
	popup_layer.visible = false
	add_child(popup_layer)


func _right_inset() -> float:
	return 360.0 if drawer_open else 0.0


func _toggle_drawer() -> void:
	drawer_open = not drawer_open
	drawer.visible = drawer_open
	notif_box.offset_left = -302 - _right_inset()
	notif_box.offset_right = -12 - _right_inset()
	if turn_box:
		turn_box.offset_left = -232 - _right_inset()
		turn_box.offset_right = -52 - _right_inset()
	_place_bottom_bars()


func _draw_portrait() -> void:
	var ci := unit_portrait
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.11, 0.09)
	bg.border_color = Color(0.78, 0.62, 0.35, 0.8)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	ci.draw_style_box(bg, Rect2(Vector2.ZERO, ci.size))
	if selected == null:
		return
	ci.draw_set_transform(Vector2(48, 44), 0.0, Vector2(0.95, 0.95))
	Art.band(ci, Vector2.ZERO, selected, selected.tribe.color, font, Time.get_ticks_msec() / 1000.0, "", false)
	ci.draw_set_transform(Vector2.ZERO)
	# health bar along the bottom
	var w := ci.size.x - 16
	ci.draw_rect(Rect2(8, ci.size.y - 12, w, 5), Color(0, 0, 0, 0.6))
	var hc := Color(0.45, 0.85, 0.35) if selected.health >= 70 else (Color(0.95, 0.8, 0.3) if selected.health >= 40 else Color(0.95, 0.35, 0.3))
	ci.draw_rect(Rect2(8, ci.size.y - 12, w * selected.health / 100.0, 5), hc)
	if not selected.hearth:
		ci.draw_rect(Rect2(8, ci.size.y - 6, w, 3), Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(8, ci.size.y - 6, w * _xp_frac(selected), 3), Color(0.5, 0.75, 1.0))


func _expire_notifs() -> void:
	for e in notifs.duplicate():
		if turn - int(e.turn) > 4:
			notifs.erase(e)
			e.btn.queue_free()


func _update_cursor_tip(delta: float) -> void:
	if hex_panel == null:
		return
	hover_time += delta
	var mpos := get_viewport().get_mouse_position()
	var show := hover_time > 0.4 and tiles.has(hover) and drag_button == 0 and not camp_open and not menu_open and not tl_open and not event_open and not popup_layer.visible and get_viewport().gui_get_hovered_control() == null
	if show and not tiles[hover].explored:
		show = false
	hex_panel.visible = show
	if show:
		var vs := get_viewport().get_visible_rect().size
		var sz := hex_panel.size
		var p := mpos + Vector2(22, 22)
		if p.x + sz.x > vs.x - 8:
			p.x = mpos.x - sz.x - 14
		if p.y + sz.y > vs.y - 8:
			p.y = vs.y - sz.y - 8
		hex_panel.position = p


func _tip_ready(id: String) -> bool:
	match id:
		"move", "endturn":
			return true
		"camp":
			return turn >= 2 and _find_band(func(b): return b.camped) == null
		"campscreen":
			return _find_band(func(b): return b.camped and b.hearth) != null
		"drawer":
			return turn >= 3
		"lenses":
			return turn >= 5
		"split":
			return player.population() >= 6
	return false


func _check_tips() -> void:
	if tip_panel == null:
		return
	if not bool(GameSettings.get_value("tips")) or game_over:
		tip_panel.visible = false
		return
	if tip_id != "":
		return
	var seen: Array = GameSettings.get_value("tips_seen")
	for tp in TIPS:
		if not seen.has(tp[0]) and _tip_ready(tp[0]):
			tip_id = tp[0]
			tip_label.text = tp[1]
			tip_panel.visible = true
			tip_panel.reset_size()
			return


func _dismiss_tip() -> void:
	var seen: Array = GameSettings.get_value("tips_seen").duplicate()
	if tip_id != "" and not seen.has(tip_id):
		seen.append(tip_id)
	GameSettings.set_value("tips_seen", seen)
	tip_id = ""
	tip_panel.visible = false
	_check_tips()


# ---------------------------------------------------------------- lenses

func _set_lens(id: String) -> void:
	lens = id
	lens_cache.clear()
	_sync_lens_menu()
	queue_redraw()
	if minimap:
		minimap.queue_redraw()


## Lens buttons sit on top of the minimap, as in Civ 6: "Lenses" opens the list above it.
## The active lens colours both the map and the minimap.
func _build_lens_bar(ui: CanvasLayer, theme: Theme) -> void:
	lens_btn = Button.new()
	lens_btn.theme = theme
	lens_btn.toggle_mode = true
	lens_btn.focus_mode = Control.FOCUS_NONE
	lens_btn.add_theme_font_size_override("font_size", 13)
	lens_btn.tooltip_text = "Map lenses colour the map and the minimap with extra information. [M]"
	lens_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lens_btn.offset_left = 12
	lens_btn.offset_right = 12 + 240
	lens_btn.offset_top = -12 - 170 - 32
	lens_btn.offset_bottom = -12 - 170 - 2
	lens_btn.toggled.connect(func(on):
		lens_panel.visible = on
		_sync_lens_menu())
	ui.add_child(lens_btn)
	lens_panel = PanelContainer.new()
	lens_panel.theme = theme
	lens_panel.visible = false
	lens_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lens_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lens_panel.offset_left = 12
	lens_panel.offset_right = 12 + 240
	lens_panel.offset_bottom = -12 - 170 - 36
	lens_panel.offset_top = lens_panel.offset_bottom
	ui.add_child(lens_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	lens_panel.add_child(vb)
	var head := Label.new()
	head.text = "LENSES"
	head.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38))
	head.add_theme_font_size_override("font_size", 12)
	vb.add_child(head)
	var group := ButtonGroup.new()
	for i in LENSES.size():
		var l: Array = LENSES[i]
		var b := CheckBox.new()
		b.text = ("%s  [%d]" % [l[1], i]) if i > 0 else l[1]
		b.tooltip_text = l[2]
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 13)
		var id: String = l[0]
		b.pressed.connect(func(): _set_lens(id))
		vb.add_child(b)
		lens_checks[id] = b
	vb.add_child(HSeparator.new())
	var food := CheckBox.new()
	food.text = "Food numbers on hexes"
	food.tooltip_text = "Show game and plants as numbers on every hex."
	food.focus_mode = Control.FOCUS_NONE
	food.add_theme_font_size_override("font_size", 13)
	food.pressed.connect(func():
		GameSettings.set_value("food_numbers", food.button_pressed)
		queue_redraw())
	vb.add_child(food)
	lens_checks["food"] = food
	_sync_lens_menu()


func _sync_lens_menu() -> void:
	if lens_btn == null:
		return
	for l in LENSES:
		lens_checks[l[0]].set_pressed_no_signal(lens == l[0])
	lens_checks["food"].set_pressed_no_signal(bool(GameSettings.get_value("food_numbers")))
	var nm := "Off"
	for l in LENSES:
		if l[0] == lens and l[0] != "":
			nm = l[1]
	lens_btn.text = ("Lenses ▾  ·  %s" if lens_btn.button_pressed else "Lenses ▴  ·  %s") % nm
	lens_btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if lens != "" else Color(0.92, 0.88, 0.78))


func _toggle_lens_panel() -> void:
	lens_btn.button_pressed = not lens_btn.button_pressed


## Lens values per hex, worked out once and shared by the map and the minimap.
func _ensure_lens_cache() -> void:
	if not lens_cache.is_empty():
		return
	match lens:
		"site":
			var best := 0.01
			for h in tiles:
				if tiles[h].explored and GameData.TERRAIN[tiles[h].terrain].passable:
					var sc: float = maxf(0.0, _settle_rating(player, h, "settlement").raw)
					lens_cache[h] = sc
					best = maxf(best, sc)
			for h in lens_cache:
				lens_cache[h] = lens_cache[h] / best
		"movement":
			var b := selected
			if b != null and not b.camped and b.tribe == player:
				lens_cache = _movement_turns(b)
		"diplomacy":
			lens_cache = _diplomacy_areas()
		"knowledge":
			for h in tiles:
				if not tiles[h].explored or not GameData.TERRAIN[tiles[h].terrain].passable:
					continue
				var d := _tile_teaches(player, h)
				if tiles[h].river:
					for id in GameData.TECH_LAND_RIVER:
						d[id] = d.get(id, 0.0) + GameData.TECH_LAND_RIVER[id]
				if _coastal(h):
					for id in GameData.TECH_LAND_WATER:
						d[id] = d.get(id, 0.0) + GameData.TECH_LAND_WATER[id]
				if d.is_empty():
					continue
				var by := []
				by.resize(GameData.TECH_BRANCHES.size())
				by.fill(0.0)
				var total := 0.0
				for id in d:
					by[GameData.TECHS[id].branch] += d[id]
					total += d[id]
				var best := 0
				for i in by.size():
					if by[i] > by[best]:
						best = i
				lens_cache[h] = [best, total]


func _site_col(v: float) -> Color:
	return Color(0.9, 0.25, 0.2).lerp(Color(0.95, 0.85, 0.25), clampf(v * 2.0, 0, 1)) if v < 0.5 else Color(0.95, 0.85, 0.25).lerp(Color(0.3, 0.9, 0.35), (v - 0.5) * 2.0)


func _move_col(n: int) -> Color:
	return [Color(0.4, 0.9, 0.4), Color(0.95, 0.85, 0.3), Color(0.95, 0.6, 0.25), Color(0.9, 0.35, 0.3), Color(0.7, 0.3, 0.6)][mini(n - 1, 4)]


## Diplomacy lens: hex -> colour of the tribe seen there (rivals in their colour,
## independent tribes by attitude).
func _diplomacy_areas() -> Dictionary:
	var out := {}
	for t in tribes:
		if t == player:
			continue
		var col: Color = t.color
		if t.minor:
			col = {"Hostile": Color(0.95, 0.3, 0.25), "Neutral": Color(0.95, 0.85, 0.3), "Friendly": Color(0.35, 0.9, 0.4)}[t.attitude()]
		var spots: Array = []
		for ob in t.bands:
			if visible_tiles.has(ob.pos):
				spots.append(ob.pos)
		if t.minor and tiles.has(t.home) and tiles[t.home].explored:
			spots.append(t.home)
		for sp in spots:
			for h in Hex.in_range(sp, 1):
				if tiles.has(h) and tiles[h].explored:
					out[h] = col
	return out


## The active lens's colour for one hex on the minimap (alpha 0 = nothing).
func _lens_minimap_col(h: Vector2i) -> Color:
	if not lens_cache.has(h):
		return Color(0, 0, 0, 0)
	match lens:
		"site":
			return Color(_site_col(lens_cache[h]), 0.75)
		"movement":
			return Color(_move_col(lens_cache[h]), 0.8)
		"diplomacy":
			return Color(lens_cache[h], 0.7)
		"knowledge":
			return Color(GameData.TECH_BRANCH_COLORS[lens_cache[h][0]], 0.75)
	return Color(0, 0, 0, 0)


func _movement_turns(b: Band) -> Dictionary:
	var out := {}
	var mx := maxi(1, b.max_mp())
	var limit := mx * 3 + b.mp
	var cost := {b.pos: 0}
	var frontier: Array = [b.pos]
	while not frontier.is_empty():
		frontier.sort_custom(func(x, y): return cost[x] < cost[y])
		var cur: Vector2i = frontier.pop_front()
		for n in Hex.neighbors(cur):
			if not tiles.has(n) or not tiles[n].explored or not GameData.TERRAIN[tiles[n].terrain].passable:
				continue
			var c: int = cost[cur] + _step_cost(b, cur, n)
			if c <= limit and (not cost.has(n) or c < cost[n]):
				cost[n] = c
				frontier.append(n)
	for h in cost:
		if h == b.pos:
			continue
		var extra: int = cost[h] - b.mp
		out[h] = 1 if extra <= 0 else 2 + int((extra - 1) / mx)
	return out


func _draw_lens(ci: Node2D) -> void:
	match lens:
		"knowledge":
			_ensure_lens_cache()
			for h in lens_cache:
				var v: Array = lens_cache[h]
				ci.draw_colored_polygon(Hex.corners(Hex.to_pixel(h)), Color(GameData.TECH_BRANCH_COLORS[v[0]], clampf(0.2 + 0.07 * v[1], 0.2, 0.5)))
			# the land a camp on the hovered hex would have, and the branch legend
			if tiles.has(hover) and tiles[hover].explored and GameData.TERRAIN[tiles[hover].terrain].passable:
				for a in _camp_area(hover):
					_outline(ci, a, Color(0.65, 0.85, 1.0, 0.6), 1.5)
				_outline(ci, hover, Color(0.65, 0.85, 1.0, 1.0), 3.0)
		"site":
			_ensure_lens_cache()
			var ranked: Array = lens_cache.keys()
			ranked.sort_custom(func(x, y): return lens_cache[x] > lens_cache[y])
			for h in lens_cache:
				var v: float = lens_cache[h]
				var col := _site_col(v)
				ci.draw_colored_polygon(Hex.corners(Hex.to_pixel(h)), Color(col, 0.38))
			for i in mini(5, ranked.size()):
				_outline(ci, ranked[i], Color(1, 1, 1, 0.9), 3.0)
			# preview the lands the village would get around the hovered hex
			if lens_cache.has(hover):
				for a in _village_area(hover):
					_outline(ci, a, Color(1.0, 0.9, 0.5, 0.55), 1.5)
				_outline(ci, hover, Color(1.0, 0.85, 0.3, 1.0), 3.5)
		"diplomacy":
			_ensure_lens_cache()
			for h in lens_cache:
				ci.draw_colored_polygon(Hex.corners(Hex.to_pixel(h)), Color(lens_cache[h], 0.3))
			for t in tribes:
				if t == player or not t.minor:
					continue
				var col: Color = {"Hostile": Color(0.95, 0.3, 0.25), "Neutral": Color(0.95, 0.85, 0.3), "Friendly": Color(0.35, 0.9, 0.4)}[t.attitude()]
				if t.minor and tiles.has(t.home) and tiles[t.home].explored:
					var p := Hex.to_pixel(t.home) + Vector2(0, -Hex.SIZE * 1.1)
					var txt := "%s · %s" % [t.tribe_name, t.attitude()]
					ci.draw_string_outline(font, p - Vector2(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / 2, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
					ci.draw_string(font, p - Vector2(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / 2, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		"movement":
			var b := selected
			if b == null or b.camped or b.tribe != player:
				return
			_ensure_lens_cache()
			for h in lens_cache:
				var n: int = lens_cache[h]
				var col: Color = _move_col(n)
				ci.draw_colored_polygon(Hex.corners(Hex.to_pixel(h)), Color(col, 0.22))
				var s := str(n)
				var p := Hex.to_pixel(h) + Vector2(-font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 2, 6)
				ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
				ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)


# ---------------------------------------------------------------- overview and help

func _close_popup() -> void:
	popup_layer.visible = false
	popup_kind = ""
	for c in popup_layer.get_children():
		c.queue_free()


func _popup_panel(title: String, size: Vector2) -> VBoxContainer:
	for c in popup_layer.get_children():
		c.queue_free()
	popup_layer.visible = true
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_close_popup())
	popup_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme = _make_theme()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = size
	panel.position = -size / 2.0
	popup_layer.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	m.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	var l := Label.new()
	l.text = title
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	top.add_child(l)
	var x := Button.new()
	x.text = "Close [Esc]"
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(_close_popup)
	top.add_child(x)
	return vb


func _grid_cell(g: GridContainer, text: String, col := Color(0.92, 0.88, 0.8), bold := false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", 15 if bold else 14)
	g.add_child(l)


## The knowledge screen [K]: every technology of the Neolithic with its meter, in five branches (rows) and
## the steps they build on (columns). Paleolithic first; Neolithic ones are learned in the village.
func _open_tech() -> void:
	if popup_kind == "tech":
		_close_popup()
		return
	popup_kind = "tech"
	var t := player
	var vb := _popup_panel("Knowledge", Vector2(1260, 700))
	vb.add_child(_small_label("Your people learn from the land around the camp and from what they do: hunting, fighting, taming, building, trading, finding places and meeting other peoples. There is no science yet — you can't choose what to learn. The six Paleolithic technologies can be learned now, and all six are needed to found the village. Neolithic technologies are learned in the village; your strongest heritage gives one of them free when you found it. Hover a technology to see where its knowledge came from and how to learn it.", 12, Color(0.85, 0.8, 0.7)))
	var nxt := _next_to_learn(t)
	if nxt != "":
		vb.add_child(_small_label(nxt, 12, Color(0.7, 0.85, 1.0)))
	var clan := t.hearth()
	if clan != null:
		var d := _camp_teaches(t, clan.pos, clan.herds)
		var row := HBoxContainer.new()
		var hl := _small_label("This camp teaches every turn:" if clan.camped else "A camp here would teach every turn:", 13, Color(0.68, 0.87, 1.0))
		hl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(hl)
		if d.is_empty():
			row.add_child(_small_label("nothing — move the camp to richer land (Knowledge lens: 4)." if clan.camped else "nothing.", 13))
		else:
			var fl := _teaches_flow(t, clan.pos, clan.herds, 13, 10)
			fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(fl)
		vb.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	const CARD := Vector2(262, 54)
	const COL_X := [110.0, 404.0, 682.0, 960.0]
	const SLOT := 62.0
	var tree := Control.new()
	scroll.add_child(tree)
	var rects := {}
	var y := 6.0
	var row_tops: Array = []
	for br in GameData.TECH_BRANCHES.size():
		var cols := [[], [], [], []]
		for id in GameData.TECH_ORDER:
			if GameData.TECHS[id].branch == br:
				var cx: int = 0 if GameData.TECHS[id].age == 0 else mini(3, 1 + _tech_depth(id))
				cols[cx].append(id)
		var slots := 1
		for c in cols:
			slots = maxi(slots, c.size())
		row_tops.append([y, slots])
		for ci in 4:
			for k in cols[ci].size():
				rects[cols[ci][k]] = Rect2(Vector2(COL_X[ci], y + k * SLOT), CARD)
		y += slots * SLOT + 14.0
	tree.custom_minimum_size = Vector2(COL_X[3] + CARD.x + 10, y + 24)
	for hdr in [["PALEOLITHIC — learned in the nomad age", COL_X[0]], ["NEOLITHIC — learned in the village" if not t.founded else "NEOLITHIC", COL_X[1]]]:
		var hl2 := _small_label(hdr[0], 12, Color(0.85, 0.68, 0.38))
		hl2.autowrap_mode = TextServer.AUTOWRAP_OFF
		hl2.position = Vector2(hdr[1], 0)
		tree.add_child(hl2)
	for id in rects:
		rects[id].position.y += 22
	for br in GameData.TECH_BRANCHES.size():
		var bl := _small_label(GameData.TECH_BRANCHES[br], 15, GameData.TECH_BRANCH_COLORS[br])
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF
		bl.position = Vector2(0, row_tops[br][0] + 36)
		tree.add_child(bl)
	tree.draw.connect(func():
		for br in GameData.TECH_BRANCHES.size():
			if br > 0:
				tree.draw_line(Vector2(0, row_tops[br][0] + 14), Vector2(tree.size.x, row_tops[br][0] + 14), Color(1, 1, 1, 0.08), 1.0)
		tree.draw_line(Vector2(COL_X[1] - 16, 20), Vector2(COL_X[1] - 16, tree.size.y), Color(0.85, 0.68, 0.38, 0.35), 1.5)
		for id in GameData.TECH_ORDER:
			for r in GameData.TECHS[id].requires:
				var a: Rect2 = rects[r]
				var z: Rect2 = rects[id]
				var p0 := Vector2(a.end.x, a.get_center().y)
				var p1 := Vector2(z.position.x, z.get_center().y)
				var same: bool = GameData.TECHS[r].branch == GameData.TECHS[id].branch
				var mx := (p0.x + p1.x) / 2.0
				tree.draw_polyline(PackedVector2Array([p0, Vector2(mx, p0.y), Vector2(mx, p1.y), p1]), Color(0.75, 0.65, 0.45, 0.55 if same else 0.25), 1.5)
		for id in GameData.TECH_ORDER:
			var rc: Rect2 = rects[id]
			var col: Color = GameData.TECH_BRANCH_COLORS[GameData.TECHS[id].branch]
			var fr := minf(1.0, _tech_frac(t, id))
			var learned := t.knows(id)
			var bg := StyleBoxFlat.new()
			bg.bg_color = Color(0.1, 0.09, 0.08) if fr <= 0.0 else (Color(0.2, 0.19, 0.12) if learned else Color(0.14, 0.13, 0.1))
			bg.border_color = (Color(1.0, 0.85, 0.45) if learned else col.darkened(0.3)) if fr > 0.0 else Color(0.32, 0.28, 0.24)
			bg.set_border_width_all(3 if learned else (2 if fr > 0.0 else 1))
			bg.set_corner_radius_all(6)
			tree.draw_style_box(bg, rc)
			tree.draw_string(font, rc.position + Vector2(10, 19), GameData.TECHS[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.95, 0.85) if fr > 0.0 else Color(0.6, 0.56, 0.5))
			tree.draw_string(font, rc.position + Vector2(rc.size.x - (84 if learned else 46), 19), "✓ Learned" if learned else "%d%%" % int(round(fr * 100)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.88, 0.5) if learned else (col.lightened(0.2) if fr > 0.0 else Color(0.5, 0.46, 0.42)))
			var bar := Rect2(rc.position + Vector2(10, 28), Vector2(rc.size.x - 20, 8))
			tree.draw_rect(bar, Color(0, 0, 0, 0.6))
			tree.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fr, bar.size.y)), col)
			if _tech_open(t, id) and _tech_cap(t, id) < GameData.TECH_COST:
				var cx := bar.position.x + bar.size.x * GameData.TECH_NOMAD_CAP
				tree.draw_line(Vector2(cx, bar.position.y - 3), Vector2(cx, bar.end.y + 3), Color(1, 1, 1, 0.7), 1.5)
			var sub: String = GameData.TECHS[id].get("effect", GameData.TECHS[id].unlocks)
			tree.draw_string(font, rc.position + Vector2(10, 49), sub, HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 20, 11, Color(0.7, 0.66, 0.58)))
	# invisible hover areas for the tooltips: where the knowledge came from
	for id in GameData.TECH_ORDER:
		var hov := Control.new()
		hov.position = rects[id].position
		hov.size = rects[id].size
		hov.mouse_filter = Control.MOUSE_FILTER_PASS
		var td: Dictionary = GameData.TECHS[id]
		var tip := "%s — %d%% · cost %d%s" % [td.name, int(t.tech.get(id, 0.0)), int(round(_tech_cost(t, id))), " (learned in the village; heritage gives some free at founding)" if td.age > 0 and not t.founded else ""]
		if td.has("effect"):
			tip += "\nEffect: %s" % td.effect
		if td.has("hint"):
			tip += "\nHow to learn: %s" % td.hint
		tip += "\n%s" % td.unlocks
		if not GameData.TECHS[id].requires.is_empty():
			tip += "\nBuilds on: " + ", ".join(GameData.TECHS[id].requires.map(func(r): return GameData.TECHS[r].name))
		var src: Dictionary = t.tech_src.get(id, {})
		if src.is_empty():
			tip += "\nNothing learned yet."
		else:
			tip += "\nLearned from:"
			for k in src:
				tip += "\n  %s: %s" % [k, str(snappedf(src[k], 0.1))]
		hov.tooltip_text = tip
		tree.add_child(hov)


func _open_overview() -> void:
	if popup_kind == "overview":
		_close_popup()
		return
	popup_kind = "overview"
	var vb := _popup_panel("Overview", Vector2(820, 560))
	var tc := TabContainer.new()
	tc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tc)
	# Units
	var us := ScrollContainer.new()
	us.name = "Units"
	tc.add_child(us)
	var ug := GridContainer.new()
	ug.columns = 6
	ug.add_theme_constant_override("h_separation", 22)
	ug.add_theme_constant_override("v_separation", 6)
	us.add_child(ug)
	var head := Color(0.85, 0.68, 0.38)
	for h in ["Unit", "People", "Health", "Experience", "Status", ""]:
		_grid_cell(ug, h, head, true)
	for b in player.bands:
		var name: String = ("Clan" if b.hearth else GameData.UNITS[b.kind].name)
		_grid_cell(ug, name)
		_grid_cell(ug, str(b.population))
		_grid_cell(ug, "%d" % int(b.health), Color(0.5, 0.9, 0.4) if b.health >= 70 else Color(0.95, 0.6, 0.3))
		_grid_cell(ug, "— (pooled)" if b.hearth else "Level %d, %d XP" % [b.level, int(b.xp)])
		var st := "Camped" if b.camped else ("Training" if b.training > 0 else ("Exploring" if b.exploring else ("En route" if not b.path.is_empty() else ("Healing" if b.heal_until else ("Fortified" if b.fortified else ("Resting" if b.resting else ("Done" if _band_done(b) else "Needs orders")))))))
		_grid_cell(ug, st, Color(1.0, 0.85, 0.4) if st == "Needs orders" else Color(0.8, 0.78, 0.7))
		var go := Button.new()
		go.text = "Go to"
		go.focus_mode = Control.FOCUS_NONE
		var bb: Band = b
		go.pressed.connect(func():
			selected = bb
			multi.clear()
			_focus(bb.pos)
			_close_popup()
			_refresh())
		ug.add_child(go)
	# Peoples
	var ps := ScrollContainer.new()
	ps.name = "Peoples"
	tc.add_child(ps)
	var pg := GridContainer.new()
	pg.columns = 6
	pg.add_theme_constant_override("h_separation", 26)
	pg.add_theme_constant_override("v_separation", 6)
	ps.add_child(pg)
	for h in ["People", "Kind", "Attitude", "Fame", "Wonders", "Their influence on you"]:
		_grid_cell(pg, h, head, true)
	for t in tribes:
		if t == player:
			continue
		var known: bool = t.met or not t.minor
		_grid_cell(pg, t.tribe_name if known else "Unknown tribe", t.color)
		_grid_cell(pg, "Independent tribe" if t.minor else "%s (%s)" % [GameData.CIVS[t.civ].name, GameData.CIVS[t.civ].leaders[t.leader].name])
		if t.minor:
			var at := t.attitude()
			_grid_cell(pg, "%s (%d)" % [at, int(t.relation)] if t.met else "Not met", {"Hostile": Color(0.95, 0.4, 0.35), "Neutral": Color(0.95, 0.85, 0.4), "Friendly": Color(0.45, 0.9, 0.45)}[at] if t.met else Color(0.6, 0.6, 0.6))
			_grid_cell(pg, "—")
			_grid_cell(pg, "—")
		else:
			_grid_cell(pg, "Rival")
			_grid_cell(pg, "%d (%d tech)" % [t.fame, t.known_count()])
			_grid_cell(pg, ", ".join(t.wonders.map(func(w): return GameData.WONDERS[w].name)) if not t.wonders.is_empty() else "—")
		if t.minor and t.flags.get("joined", false):
			_grid_cell(pg, "Joined another people")
		elif t.minor:
			_grid_cell(pg, "—")
		else:
			var lv := _pressure_level(t, player)
			_grid_cell(pg, PRESSURE_NAMES[lv].capitalize() if t.founded else "— (no settlement)", [Color(0.7, 0.7, 0.7), Color(0.95, 0.85, 0.4), Color(1.0, 0.65, 0.35), Color(1.0, 0.45, 0.35)][lv])


func _help_topics() -> Dictionary:
	var d := {}
	d["Controls"] = "[b]Map[/b]\nLeft-click: select a unit, or send the selected unit to a hex.\nDrag with the left or middle mouse button, WASD or the screen edge: move the map. Minimap: jump. Mouse wheel: zoom. Shift: faster animations.\n\n[b]Keys[/b]\nSpace: next unit / end turn · Tab: next unit · Q: centre on unit · C: make camp · B: break camp · X: split · Z: wait · R: rest (Clan) / fortify (units) · Shift+R: fortify until healed · E: auto explore · Y: tame · V: train scout · N: train warrior · F: found settlement · Enter: camp screen · T: civilization panel · O: overview · L: timeline · F1/H: help · Backspace: cancel route · Esc: menu"
	var s := "Movement cost per hex. Crossing a river costs %d extra.\n" % RIVER_CROSSING
	for k in GameData.TERRAIN:
		var td: Dictionary = GameData.TERRAIN[k]
		s += "\n[b]%s[/b]: %s · game %.0f, plants %.0f" % [td.name, ("cost %d" % td.cost) if td.passable else "impassable", td.game, td.plants]
	d["Terrain"] = s
	s = "Hunting gives food, bone and hide but can wound your band.\n"
	for k in GameData.ANIMALS:
		var ad: Dictionary = GameData.ANIMALS[k]
		s += "\n[b]%s[/b]: strength %.0f, food %.0f, bone %d, hide %d" % [ad.name, ad.strength, ad.food, ad.bone, ad.hide]
	d["Animals"] = s
	s = "Heritage grows from what your tribe does. Each level gives a bonus; your strongest domains shape your city later.\nLevels at %s points.\n" % ", ".join(GameData.LEVELS.map(func(x): return str(x)))
	for k in GameData.HERITAGE_ORDER:
		var hd: Dictionary = GameData.HERITAGE[k]
		s += "\n[b]%s[/b] (from %s): %s" % [hd.name, hd.source.to_lower(), hd.trait]
	d["Heritage"] = s
	s = "The six Paleolithic technologies are learned by doing (no materials). Each works at once, and all six are needed to found the village.\n"
	for k in GameData.PALEO_TECHS:
		var td: Dictionary = GameData.TECHS[k]
		s += "\n[b]%s[/b]: %s\n   Learn by: %s. %s" % [td.name, td.effect, td.hint, td.unlocks]
	d["Paleolithic technologies"] = s
	s = "The Clan's equipment: portable gear built with materials in the camp. It travels with the Clan, gives an edge in the nomad age and is left behind when the village is founded. Tier 2 needs level 2 in its heritage; tier 3 comes with the village. The fire pit is always there.\n"
	for k in GameData.STRUCTURES:
		var sd: Dictionary = GameData.STRUCTURES[k]
		var rq: Dictionary = GameData.STRUCTURE_REQS.get(k, {})
		s += "\n[b]%s[/b]%s: %s%s" % [sd.name, " (needs %s)" % GameData.TECHS[rq.tech].name if rq.has("tech") else "", sd.base, ("; worker (%s): %s" % [sd.role, sd.worker]) if sd.role != "" else ""]
	d["Camp equipment"] = s
	s = "Units gain experience and up to 3 stars. Each star gives +5 % attack and defence and +10 % health (no promotion tree). Only the War Chief has a skill tree.\n"
	for k in GameData.UNITS:
		if GameData.UNITS[k].has("desc"):
			s += "\n[b]%s[/b]: %s" % [GameData.UNITS[k].name, GameData.UNITS[k].desc]
	s += "\n\n[b]Stack combat[/b]: every unit on the hex fights together and the wounds are spread over them; the losing stack falls back a hex. Against other tribes each own stack next to the fight gives +10 %, each enemy stack −10 %."
	s += "\n[b]Supply[/b]: −2 %% attack and defence per hex beyond %d from the Clan (at most −10 %%), −5 %% more and half healing in another tribe's land." % SUPPLY_RANGE
	s += "\n\n[b]War Chief[/b] (the Leader of the nomad age). 6 levels, one skill each:"
	for k in GameData.LEADER_SKILLS:
		var sk: Dictionary = GameData.LEADER_SKILLS[k]
		s += "\n%s (%s %d): %s" % [sk.name, GameData.LEADER_BRANCHES[int(sk.row)], int(sk.tier), sk.desc]
	s += "\n\n[b]Standing orders[/b] (last until you give the unit another order)\nFortify (R): +25 %% defence after 1 turn, +50 %% after 2, heals +%d a turn, doesn't ask for orders.\nFortify until healed (Shift+R): wakes up by itself at full health.\nAuto explore (E): explores by itself; stops when enemies or wolves come into sight, below 50 %% health, or when it finds a place, natural wonder, curiosity or rare resource.\nDisband: the unit's people go back to the Clan." % int(HEAL_REST)
	d["Units and leaders"] = s
	s = "A belief is chosen once, early on.\n"
	for k in GameData.BELIEF_ORDER:
		var bd: Dictionary = GameData.BELIEFS[k]
		s += "\n[b]%s[/b]: %s\n  %s" % [bd.name, bd.desc, bd.perk]
	d["Beliefs"] = s
	s = "Ancient wonders are built by placing workers at a site. Only one tribe can build each.\n"
	for k in GameData.WONDERS:
		var wd: Dictionary = GameData.WONDERS[k]
		s += "\n[b]%s[/b]: %s\n  Bonus: %s" % [wd.name, wd.history, wd.bonus]
	d["Wonders"] = s
	s = "Morale affects work and births.\n"
	for mt in GameData.MORALE_TIERS:
		s += "\n[b]%s[/b] (%d+): %s" % [mt.name, int(mt.min), mt.desc]
	d["Morale"] = s
	s = "A turn covers %d years now (the calendar follows history: early turns cover centuries, later ones single years); the seasons cycle every four turns.\n" % GameData.years_per_turn_at(GameData.year_of(turn))
	for sn in GameData.SEASONS:
		s += "\n[b]%s[/b]: %s" % [sn.name, sn.desc]
	d["Seasons"] = s
	s = "Fame is the score. Each technology learned gives %d Fame, entering a new age %d, a wonder %d and founding a city %d.\n\n[b]Ages[/b] work as in Civ: your age is the age of the most advanced technology you know (the Neolithic begins when you found the village). Nothing is locked by age.\n\n[b]Cost[/b]: the Paleolithic and Neolithic cost 100 a technology, the Bronze Age 250, the Iron Age 500, then about ×1.8 per age. Each technology you already know in the same branch makes the next one %d%% dearer (from the Neolithic); a people you have met who already knows it makes it %d%% cheaper. The meter shows how far along it is." % [GameData.FAME_PER_TECH, GameData.FAME_AGE, GameData.FAME_WONDER, GameData.FAME_CITY, int(GameData.TECH_FOCUS * 100), int(GameData.TECH_CATCHUP * 100)]
	d["Fame, ages and cost"] = s
	d["Resources & settlement sites"] = "The nomad age is a search for the best place to settle.\n\n[b]Resources[/b] lie in small clusters. Round badge = [b]food[/b] (more game or plants). Square = [b]material[/b]: a camp within 1 hex gathers it every turn. Diamond = [b]special[/b]: morale or healing while camped nearby, joy and trade in the village.\n\n[b]Hidden resources[/b] appear when your knowledge grows: Wild Wheat (Agrarian 2), Obsidian (Craft 2), Copper (Craft 3), Salt (Wayfinding 1), Healing Herbs (Spiritual 1), Horse Pasture (Pastoral 2).\n\n[b]Natural wonders[/b] (one of each per map): Great Waterfall, Hot Springs, Elder Oak.\n\n[b]The village lands[/b] are every hex within 2 of where you establish it. They become the village's own in the settled age, so look before you settle: the Settlement sites lens rates each hex with ★ and shows the lands around the hex under the mouse; Found Settlement [F] marks the best sites on the map.\n\nTo found the settlement (your first village) you need all six Paleolithic technologies, %d people and %d turns camped on the spot. [b]Outposts[/b] claim land so other peoples can't camp there. Equipment you built at an earlier camp costs half to rebuild.\n\n[b]Outposts[/b]: a military unit claims its hex and the land around it with Build Outpost [U] (%d turns, free, no limit). Other peoples can't camp on claimed land. The unit may leave; an enemy unit that walks into an empty outpost destroys it, and so does winning a fight against the units on it. A unit fortified on its own outpost gets +25%% defence." % [FOUND_POP, FOUND_CAMP_TURNS, OUTPOST_TURNS]
	d["Knowledge"] = "There is no science before Writing: you can't choose what to learn. Every technology has a meter (100) that fills by itself:\n\n[b]The land[/b] (every turn): resources, places, terrain, a river, a shore or lake and tamed herds in the camp's land (the camp and the 6 hexes around it), and life in camp itself (Fire Mastery). The camp screen and the hover info show what a camp teaches; the Knowledge lens (4) colours the land by branch.\n[b]Actions[/b]: hunting and fighting, taming, building equipment, moving the camp, trading, burying the dead.\n[b]Finds[/b]: places, natural wonders and curiosities; exploring new land.\n[b]Events[/b]: meeting a new people; new heritage levels.\n\n[b]Paleolithic[/b] (Foraging, Hide Working, Hunting & Tracking, Stone Tools, Fire Mastery, Rituals): learned in the nomad age, each works at once, and all six are needed to found the village.\n[b]Neolithic[/b]: learned in the village; your strongest heritage gives one free when the village is founded. Open the knowledge screen with K."
	d["Borders & influence"] = "[b]Land[/b] belongs to a people through its outposts and settlements. An outpost claims its hex and the six around it at once; a village claims every hex within 2. Nobody can camp, found a settlement or build an outpost on another people's land, and land never changes hands by claims.\n\n[b]Influence[/b]: every settlement makes influence each turn (%.0f, +%.1f per population, +%.0f per natural wonder in its land and per wonder its people built). With it the border takes the best free hex next to it, one at a time (the first costs %.0f, each further %.0f more), until it meets another border.\n\nOwn outposts that touch a settlement's border are attached to it: their land becomes the settlement's and stays even if the outpost falls.\n\n[b]Influence pressure[/b] radiates from every settlement, halving every %.0f hexes. It changes politics, not borders: a people that attacks someone whose influence it is under loses morale at home, and an independent tribe under strong pressure for %d turns joins that people. The Overview shows each people's influence on you." % [INFLUENCE_BASE, INFLUENCE_PER_POP, INFLUENCE_WONDER, BORDER_COST_BASE, BORDER_COST_STEP, PRESSURE_FADE, MINOR_JOIN_TURNS]
	d["Lenses"] = "Open the Lenses button on top of the minimap (bottom left) or press M; 1–4 pick a lens directly and the same key again turns it off. The active lens colours both the map and the minimap.\n\n[b]Settlement sites[/b]: how good each hex is for a settlement, judged over its 19 hexes with food, production, science, faith, defence, fresh water and harbour (green is best; the five best are outlined; the hovered hex shows its lands).\n[b]Diplomacy[/b]: who is around you; independent tribes are coloured by attitude.\n[b]Movement[/b]: on which turn the selected unit can reach each hex.\n[b]Knowledge[/b]: what the land teaches — each hex coloured by branch (green Food, brown Industry, gold Trade & Travel, red Military, blue Knowledge, purple Society & Faith); the hovered hex outlines a camp's land.\n[b]Food numbers[/b]: game and plants on each hex."
	return d


func _open_help() -> void:
	if popup_kind == "help":
		_close_popup()
		return
	popup_kind = "help"
	var vb := _popup_panel("Help", Vector2(940, 600))
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	var topics := _help_topics()
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(210, 0)
	list.focus_mode = Control.FOCUS_NONE
	hb.add_child(list)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 14)
	body.add_theme_font_size_override("bold_font_size", 14)
	hb.add_child(body)
	var keys: Array = topics.keys()
	for k in keys:
		list.add_item(k)
	list.item_selected.connect(func(i):
		body.text = "[font_size=20][color=#fd8]%s[/color][/font_size]\n\n%s" % [keys[i], topics[keys[i]]])
	list.select(0)
	body.text = "[font_size=20][color=#fd8]%s[/color][/font_size]\n\n%s" % [keys[0], topics[keys[0]]]


func _minimap_xform() -> Array:
	var size := minimap.size - Vector2(12, 12)
	var sc := minf(size.x / map_rect.size.x, size.y / map_rect.size.y)
	var off := Vector2(6, 6) + (size - map_rect.size * sc) / 2.0
	return [sc, off]


func _draw_minimap() -> void:
	var x := _minimap_xform()
	var sc: float = x[0]
	var off: Vector2 = x[1]
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.07, 0.06, 0.92)
	bg.border_color = Color(0.78, 0.62, 0.35, 0.8)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(4)
	minimap.draw_style_box(bg, Rect2(Vector2.ZERO, minimap.size))
	var cell := Vector2(Hex.SIZE * 1.8, Hex.SIZE * 1.6) * sc
	if lens != "":
		_ensure_lens_cache()
	for h in tiles:
		var t: Dictionary = tiles[h]
		if not t.explored:
			continue
		var col: Color = GameData.TERRAIN[t.terrain].color
		if t.get("deep", false):
			col = col.darkened(0.45)
		elif t.terrain == "water":
			col = col.lightened(0.12)
		if not visible_tiles.has(h):
			col = col.darkened(0.45)
		if lens != "":
			col = col.darkened(0.35)  # mute the terrain so the lens colours read
			var lc := _lens_minimap_col(h)
			if lc.a > 0.0:
				col = col.lerp(Color(lc.r, lc.g, lc.b), lc.a)
		var p := off + (Hex.to_pixel(h) - map_rect.position) * sc
		minimap.draw_rect(Rect2(p - cell / 2.0, cell), col)
	for seg in river_segments:
		if tiles[seg[0]].explored or tiles[seg[1]].explored:
			var pts := _edge_points(seg[0], seg[1])
			minimap.draw_line(off + (pts[0] - map_rect.position) * sc, off + (pts[1] - map_rect.position) * sc, Color(0.35, 0.65, 0.95), 1.5)
	for c in cities:
		if tiles[c.pos].explored:
			var p := off + (Hex.to_pixel(c.pos) - map_rect.position) * sc
			minimap.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), c.owner.color)
	for t in tribes:
		for b in t.bands:
			if t != player and not visible_tiles.has(b.pos):
				continue
			var p := off + (Hex.to_pixel(b.pos) - map_rect.position) * sc
			minimap.draw_circle(p, 4.0 if b == selected else 3.0, t.color)
			if b == selected:
				minimap.draw_arc(p, 5.5, 0, TAU, 12, Color(1, 0.85, 0.3), 1.5)
	# The part of the map currently on screen
	var vs := get_viewport().get_visible_rect().size
	var a := _screen_to_world(Vector2.ZERO)
	var bb := _screen_to_world(Vector2(vs.x - _right_inset(), vs.y))
	var r := Rect2(off + (a - map_rect.position) * sc, (bb - a) * sc).abs()
	r = r.intersection(Rect2(Vector2.ZERO, minimap.size))
	if r.size.x > 1.0 and r.size.y > 1.0:
		minimap.draw_rect(r, Color(1, 1, 1, 0.85), false, 1.5)


func _minimap_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	var pos := Vector2.ZERO
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		pos = mb.position
	elif mm and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		pos = mm.position
	else:
		return
	var x := _minimap_xform()
	var world: Vector2 = map_rect.position + (pos - x[1]) / x[0]
	_center_on(world, true)


func _refresh() -> void:
	_compute_visible()
	reach = _reachable(selected) if selected and not game_over else {}
	_update_preview()
	var t := player
	var s := "[b]%s[/b] (turn %d)  ·  %d unit%s  ·  %s" % [GameData.year_text(turn), turn, t.bands.size(), "" if t.bands.size() == 1 else "s", _morale_text(t)]
	if t.belief != "":
		s += "\nBelief: [color=#c9f]%s[/color]" % GameData.BELIEFS[t.belief].name
	if _find_band(func(b): return b.camped) == null:
		s += "\n[color=#fd6]No camp: no births until you make camp.[/color]"
	var wcount := _waiting_bands().size()
	if wcount > 0 and not game_over:
		s += "\n[color=#fd6]%d unit%s waiting for orders[/color]" % [wcount, "" if wcount == 1 else "s"]
	status_label.text = s
	if drawer_title:
		drawer_title.text = GameData.CIVS[t.civ].people.to_upper()

	var b := selected
	if b:
		var hcol := "7d5" if b.health >= 70 else ("fd6" if b.health >= 40 else "f66")
		var bs := ""
		if b.hearth:
			bs = "[b]Clan[/b]: %d people · Herds %d · Strength %.1f\n" % [b.population, b.herds, _strength(b)]
		elif b.kind == "leader":
			bs = "[b]%s[/b] · leads up to %d units · stack strength %.1f · costs %d food a turn\n" % [_unit_name(b), _leader_capacity(b), _stack_strength(b), int(GameData.LEADER_UPKEEP)]
		elif b.population == 1:
			bs = "[b]%s[/b] · Strength %.1f (stack %.1f)\n" % [GameData.UNITS[b.kind].name, _strength(b), _stack_strength(b)]
		else:
			bs = "[b]%s[/b]: %d people · Strength %.1f\n" % [GameData.UNITS[b.kind].name, b.population, _strength(b)]
		if not b.hearth:
			var table := _xp_table(b)
			if b.level >= table.size():
				bs += "[color=#8cf]Level %d (max)[/color]" % b.level
			else:
				var lo: float = 0.0 if b.level == 0 else table[b.level - 1]
				bs += "[color=#8cf]Level %d · XP %d/%d to the next %s[/color]" % [b.level, int(b.xp - lo), int(table[b.level] - lo), "level" if b.kind == "leader" else "star"]
			if b.kind == "leader":
				if not b.perks.is_empty():
					bs += "  ·  " + ", ".join(b.perks.map(func(pk): return GameData.LEADER_SKILLS[pk].name))
			elif b.level > 0:
				bs += "  ·  +%d%% attack/defence, +%d%% health" % [int(round(GameData.LEVEL_ATTACK * 100 * b.level)), int(round(GameData.LEVEL_HP * 100 * b.level))]
			var sm := _supply_mult(b)
			if sm < 0.999:
				bs += "  ·  [color=#f96]out of supply −%d%%[/color]" % int(round((1.0 - sm) * 100))
			bs += "\n"
		bs += "Health: [color=#%s][b]%d[/b][/color]" % [hcol, int(b.health)]
		if b.training > 0:
			bs += "   ·   training as %s, %d turn%s left" % [GameData.UNITS[b.training_to].name, b.training, "" if b.training == 1 else "s"]
		elif b.camped:
			var r: Dictionary = b.roles
			if r.is_empty():
				bs += "   ·   Camped (works next turn)"
			else:
				bs += "   ·   Camped: %d hunt, %d gather, %d herd%s" % [r.hunters, r.gatherers, r.herders, ", [color=#f66]%d idle[/color]" % r.unemployed if r.unemployed > 0 else ""]
		else:
			bs += "   ·   Movement [b]%d / %d[/b]" % [b.mp, b.max_mp()]
			if b.packing > 0:
				bs += " (packing)"
			if not b.path.is_empty():
				var turns := _route_turns(b, b.path)
				bs += ", en route %d turn%s" % [turns[-1] + 1, "" if turns[-1] == 0 else "s"]
		var stack := _stack_at(b.pos, player)
		if stack.size() > 1:
			var parts: Array[String] = []
			for u in stack:
				var nm: String = "Clan (%d)" % u.population if u.hearth else "%s Lv%d" % [_unit_name(u), u.level]
				parts.append(("[b]%s[/b]" if multi.has(u) else "%s") % nm)
			bs += "\n[color=#bbb]Units %d/%d%s: %s · bold = selected[/color]" % [_stack_size(b.pos, player), _stack_limit_at(b.pos, player), " + Clan" if stack.any(func(u): return u.hearth) else "", ", ".join(parts)]
		band_label.text = bs
	else:
		band_label.text = "[i]None[/i]"
	unit_panel.visible = b != null and not game_over
	unit_portrait.queue_redraw()

	_refresh_heritage()
	_refresh_camp()
	_refresh_crafts()

	var has := b != null and not game_over
	var camp_why := _camp_pick_block(b) if has else "No band selected."
	buttons.camp.disabled = camp_why != ""
	buttons.camp.tooltip_text = ACTIONS[0][2] + ("" if camp_why == "" else "\n\nNot possible: " + camp_why)
	buttons["break"].disabled = not has or not b.camped
	buttons.tame.disabled = not has or b.mp <= 0 or b.kind == "leader" or not _adjacent_tameable(b)
	buttons.found.disabled = not has or not b.hearth
	buttons.found.tooltip_text = _action_tip("found") + ("" if not has or _can_found_now(b) == "" else "\n\nNot yet here: " + _can_found_now(b) + "\nPress it to see the best settlement sites on the map.")
	buttons.scout.disabled = not has or _train_block(b, "scout") != ""
	buttons.warrior.disabled = not has or _train_block(b, "warrior") != ""
	buttons.skip.disabled = not has or _band_done(b)
	buttons.rest.disabled = not has or not b.hearth or b.resting or b.health >= 100.0
	var mil: bool = has and not b.hearth and b.training == 0
	buttons.fortify.disabled = not mil or b.fortified
	buttons.heal.disabled = not mil or (b.fortified and b.heal_until) or b.health >= 100.0
	buttons.explore.disabled = not mil or b.exploring or b.group != 0
	buttons.outpost.disabled = not has or _outpost_block(b) != "" or b.mp <= 0
	buttons.group.disabled = not has or _group_block(b) != ""
	buttons.group.tooltip_text = _action_tip("group")
	buttons.ungroup.disabled = not has or b.group == 0
	buttons.takeout.disabled = not has or b.group == 0
	if has and b.group != 0:
		buttons.takeout.text = "Take out %s" % GameData.UNITS[b.kind].name
	buttons.disband.disabled = not mil
	buttons.abilities.disabled = not has or b.kind != "leader"
	buttons.abilities.text = "Skills!" if has and b.pending_perks > 0 else "Skills"
	# Only show the actions that make sense right now (Found Settlement stays visible on the Clan to show what's missing)
	for a in ACTIONS:
		var aid: String = a[0]
		if aid == "end":
			continue
		buttons[aid].visible = not buttons[aid].disabled or (aid == "found" and has and b.hearth)
	var waiting := _waiting_bands()
	end_btn.disabled = game_over
	var ready := waiting.is_empty()
	end_btn.text = "END TURN\n[Space]" if ready else "UNIT NEEDS ORDERS\n%d waiting · [Space]" % waiting.size()
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		var base := Color(0.62, 0.42, 0.12) if ready else Color(0.2, 0.32, 0.45)
		sb.bg_color = base.lightened(0.15) if st == "hover" else base
		sb.border_color = Color(1.0, 0.85, 0.45) if ready else Color(0.6, 0.78, 0.95)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		end_btn.add_theme_stylebox_override(st, sb)
	end_btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	lens_cache.clear()
	_check_tips()
	_announce()
	_check_achievements()
	call_deferred("_check_perk_popups")
	_update_tile_info()
	_refresh_resource_bar()
	_refresh_camp_screen()
	_refresh_stack_bar()
	toast_box.offset_bottom = -248.0 if stack_bar.visible else -134.0
	toast_box.offset_top = toast_box.offset_bottom
	queue_redraw()


func _morale_tier(t: Tribe) -> int:
	var tier := 0
	for i in GameData.MORALE_TIERS.size():
		if t.morale >= GameData.MORALE_TIERS[i].min:
			tier = i
	return tier


func _morale_text(t: Tribe) -> String:
	var md: Dictionary = GameData.MORALE_TIERS[_morale_tier(t)]
	return "[color=#%s]%s (%d)[/color]" % [md.color.to_html(false), md.name, int(t.morale)]


func _morale_text_old(t: Tribe) -> String:
	if t.morale >= 60.0:
		return "[color=#7d5]Content (%d)[/color]" % int(t.morale)
	if t.morale >= 35.0:
		return "[color=#fd6]Restless (%d)[/color]" % int(t.morale)
	return "[color=#f66]Unhappy (%d) — people may leave[/color]" % int(t.morale)


func _refresh_heritage() -> void:
	var t := player
	var top := t.top_heritage()
	for k in heritage_rows:
		var row: Dictionary = heritage_rows[k]
		var lvl := t.lv(k)
		var pts: float = t.heritage[k]
		var lo: float = 0.0 if lvl == 0 else GameData.LEVELS[lvl - 1]
		var hi: float = GameData.LEVELS[mini(lvl, 3)]
		row.label.text = "%s%s   Lv %d" % ["★ " if k == top and pts > 0.0 else "", GameData.HERITAGE[k].name, lvl]
		row.label.tooltip_text = "Earned by: %s\nPeople trait if highest: %s" % [GameData.HERITAGE[k].source, GameData.HERITAGE[k].trait]
		row.bar.min_value = lo
		row.bar.max_value = hi
		row.bar.value = minf(pts, hi)
		if lvl >= 4:
			row.value.text = "%d (max)" % int(pts)
			row.next.text = "All bonuses unlocked"
		else:
			row.value.text = "%d / %d" % [int(pts), int(hi)]
			row.next.text = "Next: " + GameData.LEVEL_BONUS[k][lvl]


func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _small_label(text: String, size: int = 13, col: Color = Color(0.92, 0.87, 0.78)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _cost_text(cost: Dictionary) -> String:
	if cost.is_empty():
		return "free"
	return ", ".join(cost.keys().map(func(m): return "%d %s" % [cost[m], GameData.MATERIALS[m].name.to_lower()]))


func _refresh_camp() -> void:
	_clear(camp_box)
	var t := player
	var h := t.hearth()
	if h == null:
		camp_box.add_child(_small_label("No Clan."))
		return
	if not h.camped:
		var txt := "The camp is packed and travels with the Clan."
		if not t.packed.is_empty():
			txt += "\nCarried equipment: " + ", ".join(t.packed.map(func(i): return "%s (tier %d)" % [GameData.STRUCTURES[i].name, t.packed_tiers.get(i, 1)]))
			if t.packed.size() >= 2 and not t.packed.has("travois"):
				txt += "\n(heavy load: -1 movement — a Travois fixes this)"
		txt += "\nMake camp with the Clan to unpack and build."
		camp_box.add_child(_small_label(txt))
		return
	camp_box.add_child(_small_label("Camp  ·  %d turn%s here  ·  %d equipment" % [t.camp_turns, "" if t.camp_turns == 1 else "s", _equipment_count(t)], 15, Color(1.0, 0.85, 0.5)))
	var land := _land_slots(h.pos)
	var sw := _struct_workers(t)
	var idle := maxi(0, h.population - sw - land)
	camp_box.add_child(_small_label("%d at the equipment, %d on the land%s" % [sw, mini(h.population - sw, land), ", %d idle" % idle if idle > 0 else ""], 13, Color(1, 0.5, 0.45) if idle > 0 else Color(0.92, 0.87, 0.78)))
	var open := Button.new()
	open.text = "Open Camp [Enter]"
	open.custom_minimum_size = Vector2(0, 44)
	open.focus_mode = Control.FOCUS_NONE
	open.pressed.connect(_open_camp)
	camp_box.add_child(open)
	camp_box.add_child(_small_label("Or click your camp on the map. Build, upgrade and place people on the camp screen.", 11, Color(0.7, 0.66, 0.58)))


## The drawer's Knowledge tab: the six Paleolithic technologies (all needed for the village) and materials.
func _refresh_crafts() -> void:
	_clear(crafts_box)
	var t := player
	crafts_box.add_child(_small_label("Learned by doing: %d / %d — all six are needed to found the village." % [t.paleo_known(), GameData.PALEO_TECHS.size()], 13, Color(1.0, 0.9, 0.65)))
	for id in GameData.PALEO_TECHS:
		var td: Dictionary = GameData.TECHS[id]
		var col: Color = GameData.TECH_BRANCH_COLORS[td.branch]
		var v: float = minf(GameData.TECH_COST, t.tech.get(id, 0.0))
		var done := t.knows(id)
		crafts_box.add_child(_small_label("%s  %s" % [td.name, "✓" if done else "%d%%" % int(v)], 13, Color(0.6, 1.0, 0.55) if done else Color(0.92, 0.87, 0.78)))
		crafts_box.add_child(_bar(v, GameData.TECH_COST, col, td.effect if done else "Learn by: " + td.hint))
	crafts_box.add_child(HSeparator.new())
	var mats := []
	for m in GameData.MATERIAL_ORDER:
		mats.append("%s %d" % [GameData.MATERIALS[m].name, t.materials[m]])
	crafts_box.add_child(_small_label("Materials (for equipment, units and wonders): " + "  ·  ".join(mats), 12, Color(0.85, 0.8, 0.7)))
	var kb := Button.new()
	kb.text = "All technologies [K]"
	kb.focus_mode = Control.FOCUS_NONE
	kb.pressed.connect(_open_tech)
	crafts_box.add_child(kb)


## Announce new heritage levels and newly affordable upgrades.
func _announce() -> void:
	var t := player
	for k in GameData.HERITAGE_ORDER:
		var l := t.lv(k)
		if l > t.levels.get(k, 0):
			t.levels[k] = l
			var bonus: String = GameData.LEVEL_BONUS[k][l - 1]
			_log("[color=#ff9][b]%s reached level %d:[/b] %s[/color]" % [GameData.HERITAGE[k].name, l, bonus])
			_milestone("%s heritage reached level %d" % [GameData.HERITAGE[k].name, l], "heritage")
			if l >= 3:
				_historic("%s heritage reaches level %d" % [GameData.HERITAGE[k].name, l], bonus)
			_toast("%s level %d — %s" % [GameData.HERITAGE[k].name, l, bonus])
	for id in GameData.STRUCTURE_ORDER:
		if not t.announced.has(id) and not t.camp_structures.has(id) and _structure_unlocked(t, id):
			t.announced[id] = true
			_log("[color=#ddf]New equipment can be built: %s (camp screen).[/color]" % GameData.STRUCTURES[id].name)


func _compute_visible() -> void:
	poi_list.clear()
	curio_list.clear()
	for h in tiles:
		if tiles[h].explored:
			if tiles[h].poi != "" and not tiles[h].poi_used:
				poi_list.append(h)
			if tiles[h].curio != "":
				curio_list.append(h)
	visible_tiles.clear()
	for b in player.bands:
		for h in Hex.in_range(b.pos, _vision(b)):
			visible_tiles[h] = true
			if tiles.has(h):
				tiles[h].explored = true
	for c in cities:
		if c.owner == player:
			for h in Hex.in_range(c.pos, 3):
				visible_tiles[h] = true
	if cheat_see_all:
		for h in tiles:
			visible_tiles[h] = true
			tiles[h].explored = true


## The panel of suggested sites while picking (camp or village): each with stars, its yields and advantages,
## Show (moves the view there) and Camp here / Settle here. Hovering a row previews the site on the map.
func _show_camp_suggestions() -> void:
	for c in sug_box.get_children():
		c.queue_free()
	var vil := pick_kind == "settlement"
	sug_box.add_child(_small_label("Best settlement sites" if vil else "Best camp sites", 16, Color(1.0, 0.85, 0.45)))
	sug_box.add_child(_small_label(("Rated over the 19 hexes a settlement uses, with the yields it would get." if vil else "Rated over the 7 hexes a camp works: food, materials, knowledge and faith for the Clan now.") + " All good sites on the map are marked.", 12, Color(0.72, 0.68, 0.6)))
	var here: Dictionary = pick_ratings.get(pick_band.pos, {}) if pick_band != null else {}
	if not here.is_empty():
		sug_box.add_child(_small_label("Where the Clan stands: %s" % ("★".repeat(here.stars) + "☆".repeat(5 - here.stars)), 13, Color(0.85, 0.85, 0.85)))
	if camp_sugs.is_empty():
		sug_box.add_child(_small_label("No good sites on the visible map yet — explore further.", 13, Color(0.8, 0.78, 0.7)))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(380, mini(380, 110 * camp_sugs.size()))
	sug_box.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for i in mini(camp_sugs.size(), 8):
		var r: Dictionary = camp_sugs[i]
		var h: Vector2i = r.hex
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		var head := HBoxContainer.new()
		var dist := Hex.distance(pick_band.pos, h) if pick_band != null else 0
		var hl := _small_label("#%d  %s  · %s" % [i + 1, "★".repeat(r.stars), "here" if dist == 0 else "%d hexes away" % dist], 14, Color(1.0, 0.82, 0.35))
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hl)
		var show := Button.new()
		show.text = "Show"
		show.pressed.connect(func():
			_focus(h)
			hover = h
			_update_preview()
			_update_tile_info()
			queue_redraw())
		head.add_child(show)
		var go := Button.new()
		go.text = "Settle here" if vil else "Camp here"
		go.pressed.connect(func():
			if pick_band != null and pick_band.hearth:
				_pick_camp_site(pick_band, h))
		head.add_child(go)
		row.add_child(head)
		var tl := RichTextLabel.new()
		tl.bbcode_enabled = true
		tl.fit_content = true
		tl.scroll_active = false
		tl.custom_minimum_size = Vector2(360, 0)
		tl.add_theme_font_size_override("normal_font_size", 12)
		tl.text = _rating_line(r)
		row.add_child(tl)
		row.mouse_entered.connect(func():
			hover = h
			_update_preview()
			_update_tile_info()
			queue_redraw())
		list.add_child(row)
		list.add_child(HSeparator.new())
	sug_box.add_child(_small_label("Click any hex to choose it · %s = where the Clan stands · right-click/Esc = cancel" % ("F" if vil else "C"), 12, Color(0.65, 0.62, 0.55)))
	sug_panel.visible = true
	if tip_panel:
		tip_panel.visible = false


func _hide_camp_suggestions() -> void:
	if sug_panel:
		sug_panel.visible = false


func _update_tile_info() -> void:
	if tile_label == null:
		return
	if not tiles.has(hover):
		tile_label.text = "[i]Hover a hex for details.[/i]"
		return
	var t: Dictionary = tiles[hover]
	if not t.explored:
		tile_label.text = "[b]Unexplored[/b]"
		return
	var td: Dictionary = GameData.TERRAIN[t.terrain]
	var s := "[b]%s[/b]" % td.name
	if t.terrain == "water":
		s = "[b]%s[/b]" % ("Lake" if t.get("lake", false) else ("Ocean (deep water)" if t.get("deep", false) else "Coast (shallow water)"))
	if td.passable:
		s += "   (movement cost [b]%d[/b])\n" % td.cost
		s += "Game: %.1f / %.1f    Plants: %.1f / %.1f\n" % [t.game, t.game_max, t.plants, t.plants_max]
	else:
		s += "   (impassable)\n"
	var oo := _outpost_owner(hover)
	if oo != null:
		s += "[color=#%s]Outpost of the %s[/color] — claims this hex and the land around it.%s\n" % [oo.color.lightened(0.3).to_html(false), oo.tribe_name, " Other peoples can't camp on its land." if oo == player else " An enemy unit walking into an empty outpost destroys it."]
	if _territory_owner(hover) != null:
		var to := _territory_owner(hover)
		var cl: String = t.get("claim", "")
		s += "[color=#%s]Land of the %s[/color] (%s).\n" % [to.color.lightened(0.3).to_html(false), to.tribe_name, "settlement" if cl.begins_with("c:") else "outpost"]
	var pr := []
	for o in tribes:
		if not o.minor and o.founded and o != player:
			var pv := _pressure_at(o, hover)
			if pv >= PRESSURE_LEVELS[0]:
				pr.append("%s %.1f" % [o.tribe_name, pv])
	if not pr.is_empty():
		s += "Influence here: %s\n" % ", ".join(pr)
	if t.river:
		s += "[color=#7cf]River:[/color] fertile land, fresh water for a city. Crossing costs +%d movement.\n" % RIVER_CROSSING
	if t.poi != "":
		var p: Dictionary = _poi_def(t.poi)
		s += "[color=#ff9]%s[/color]%s — %s\n" % [p.name, " (claimed)" if t.poi_used else "", p.desc]
	if t.curio != "":
		var cd: Dictionary = GameData.CURIOS[t.curio]
		s += "[color=#9f9]%s[/color]: walk here for +%d food\n" % [cd.name, cd.food]
	if t.mat != "":
		s += "[color=#ddb]%s[/color]: walk here to collect 3\n" % GameData.MATERIALS[t.mat].name
	if t.get("res", "") != "" and _res_known(player, t.res):
		var rd: Dictionary = GameData.RESOURCES[t.res]
		s += "[color=#%s]%s[/color] — %s\n" % [rd.color.lightened(0.2).to_html(false), rd.name, rd.desc]
	elif t.get("res", "") != "":
		var ur: Dictionary = GameData.RESOURCES[t.res]
		s += "[color=#c9b98a]Unknown resource[/color] — your people sense something here but don't know what it is or how to use it. They need [b]%s %d[/b] knowledge.\n" % [GameData.HERITAGE[ur.reveal[0]].name, int(ur.reveal[1])]
	if td.passable and camp_pick and pick_band != null and pick_band.hearth:
		var vil := pick_kind == "settlement"
		var r: Dictionary = pick_ratings.get(hover, {})
		s += "[color=#ffd27a][b]%s[/b][/color]" % (("Found the settlement here" if vil else "Camp here") if hover == pick_band.pos else ("Walk here, camp and found the settlement" if vil else "Walk here and camp"))
		if r.is_empty():
			var why := _camp_spot_block(hover, pick_band)
			if why == "" and vil and not _can_found(hover, pick_band.tribe):
				why = "too close to another settlement"
			s += "\n[color=#f99]Not here: %s[/color]\n" % (why if why != "" else "no room for a camp")
		else:
			s += "  [color=#fd6]%s[/color]\n%s\n" % ["★".repeat(r.stars) + "☆".repeat(5 - r.stars), _rating_line(r)]
			for i in camp_sugs.size():
				if camp_sugs[i].hex == hover:
					s += "[color=#ffd27a]Suggested site #%d[/color]\n" % (i + 1)
			if not vil:
				var cp := _camp_site_preview(pick_band, hover)
				s += "[color=#adf]Teaches:[/color] %s\n" % (_teaches_text(cp.teach) if not cp.teach.is_empty() else "nothing new")
		s += "[i]Click to choose · %s = where the Clan stands · right-click/Esc = cancel[/i]\n\n" % ("F" if vil else "C")
	if td.passable and not (camp_pick and pick_kind == "settlement"):
		s += _site_text(hover) + "\n"
		var hb := player.hearth()
		if hb and not camp_pick:
			var teach := _camp_teaches(player, hover, hb.herds)
			s += "[color=#adf]A camp here teaches:[/color] %s\n" % (_teaches_text(teach) if not teach.is_empty() else "nothing new")
			var why := _camp_spot_block(hover, hb)
			if why != "":
				s += "[color=#f99]No camp here: %s[/color]\n" % why
	if visible_tiles.has(hover):
		var ai := _animal_at(hover)
		if ai >= 0:
			var ad: Dictionary = GameData.ANIMALS[animals[ai].kind]
			s += "[color=#fc8]%s[/color] — strength %.0f, %d food" % [ad.name, ad.strength, ad.food]
			if selected:
				var pv := _hunt_preview(selected, animals[ai].kind)
				var risk := "low" if pv[2] < 0.1 else ("moderate" if pv[2] < 0.35 else "HIGH")
				s += "\nHunt: [b]%d%%[/b] success · ~%d wounds · risk of losing someone: [b]%s[/b] (%d%%)" % [int(pv[0] * 100), int(pv[1]), risk, int(pv[2] * 100)]
				var share := _carry_share(player, hover)
				if share < 1.0:
					s += "\n[color=#fb8]Far from the Clan: only %d%% of the meat reaches it (%d food).[/color]" % [int(share * 100), int(ad.food * share)]
			if ad.has("tame"):
				s += ", tameable"
			if ad.has("hostile"):
				s += " — [color=#f66]dangerous[/color]"
			s += "\n"
		var b := _band_at(hover)
		if b:
			if b.tribe == player:
				s += "Your band: %d people\n" % b.population
			else:
				var att: String = b.tribe.attitude()
				var acol := "f66" if att == "Hostile" else ("7d5" if att == "Friendly" else "ddd")
				s += "[color=#%s]%s[/color]%s: %d people — [color=#%s]%s[/color]. Click to talk.\n" % [b.tribe.color.lightened(0.3).to_html(false), b.tribe.tribe_name, " (village)" if b.tribe.minor and b.hearth else "", b.population, acol, att]
	if selected and not preview.is_empty() and preview[-1] == hover:
		var turns := _route_turns(selected, preview)
		s += "Route: %d hexes, [b]%d turn%s[/b]" % [preview.size(), turns[-1] + 1, "" if turns[-1] == 0 else "s"]
	var c = _city_at(hover)
	if c:
		s += "Village of %s\n" % c.owner.tribe_name
	tile_label.text = s


## Settlement site rating for the hex info: stars and the category values (the same rating the picker uses).
func _site_text(h: Vector2i) -> String:
	var r := _settle_rating(player, h, "settlement")
	return "Settlement site: [color=#fd6]%s[/color] %s" % ["★".repeat(r.stars) + "☆".repeat(5 - r.stars), _rating_line(r)]


## One line of a site rating: the four yields, defence, water, harbour, then the pros and cons.
func _rating_line(r: Dictionary) -> String:
	var parts := []
	if r.kind == "camp":
		parts.append("[color=%s]Food %+.1f a turn[/color] (room for %d)" % ["#9f9" if r.surplus >= 0 else "#fb8", r.surplus, r.slots])
		parts.append("Materials %d" % int(r.production))
		parts.append("[color=#adf]Knowledge %.1f[/color]" % r.science)
		if r.faith > 0.0:
			parts.append("[color=#d9f]Faith %.1f[/color]" % r.faith)
	else:
		parts.append("Food %d · Production %d · [color=#adf]Science %d[/color] · [color=#d9f]Faith %d[/color]" % [int(r.food), int(r.production), int(r.science), int(r.faith)])
	if r.defence > 0:
		parts.append("Defence +%d" % r.defence)
	if r.water != "":
		parts.append("[color=#7cf]Fresh water[/color]")
	if r.harbour and r.kind == "settlement":
		parts.append("Harbour")
	var s := " · ".join(parts)
	if not r.pros.is_empty():
		s += "\n[color=#9e9]+ %s[/color]" % ", ".join(r.pros)
	if not r.cons.is_empty():
		s += "\n[color=#f99]− %s[/color]" % ", ".join(r.cons)
	return s


func _show_founding_summary() -> void:
	var p := player
	var order: Array = GameData.HERITAGE_ORDER.duplicate()
	order.sort_custom(func(a, b): return p.heritage[a] > p.heritage[b])
	var top: String = order[0]
	var city: Dictionary = cities[-1]
	var s := "[center][b][font_size=26]A People Takes Root[/font_size][/b][/center]\n\n"
	s += "In [b]%s[/b], after %d turns (%d years) of wandering, the Clan settles for good as a permanent village of %d people. The nomad age is over.\n\n" % [GameData.year_text(turn), turn, GameData.year_of(turn) - GameData.START_YEAR, city.pop]
	s += "[b]People trait: [color=#ff9]%s[/color][/b] (%s Lv %d)\nYour heritage gives the village a free technology: %s.\n\n" % [GameData.HERITAGE[top].trait, GameData.HERITAGE[top].name, p.lv(top), ", ".join(GameData.HERITAGE_TECH.keys().filter(func(k): return k == top or p.lv(k) >= 4).map(func(k): return GameData.TECHS[GameData.HERITAGE_TECH[k]].name))]
	var known: Array = GameData.TECH_ORDER.filter(func(id): return p.tech.get(id, 0.0) >= 1.0)
	known.sort_custom(func(a, b): return p.tech[a] > p.tech[b])
	if not known.is_empty():
		s += "[b][color=#adf]Knowledge carried into the village:[/color][/b] " + ", ".join(known.slice(0, 8).map(func(id): return "%s %d%%" % [GameData.TECHS[id].name, int(p.tech[id])])) + "\n\n"
	if tiles[city.pos].river:
		s += "[b][color=#7cf]Fresh water:[/color][/b] founded by a river — extra food and growth in the settled age.\n\n"
	var lr := {}
	for id in city.get("resources", []):
		lr[GameData.RESOURCES[id].name] = lr.get(GameData.RESOURCES[id].name, 0) + 1
	var lw := []
	for a in city.get("lands", []):
		if GameData.NATURAL_WONDERS.has(tiles[a].poi):
			lw.append(GameData.NATURAL_WONDERS[tiles[a].poi].name)
	var site_stars: int = city.get("site", 0)
	s += "[b]The village lands[/b] (%s): " % ("★".repeat(site_stars) + "☆".repeat(5 - site_stars))
	if lr.is_empty() and lw.is_empty():
		s += "no special resources — a humble start.\n\n"
	else:
		var bits := []
		for n in lr:
			bits.append(n + (" ×%d" % lr[n] if lr[n] > 1 else ""))
		for w in lw:
			bits.append("[color=#fd6]%s[/color]" % w)
		s += ", ".join(bits) + ". These hexes are the village's own in the settled age.\n\n"
	var minors := ""
	for k in order.slice(1):
		if p.lv(k) >= 2:
			minors += "• %s Lv %d: %s%s\n" % [GameData.HERITAGE[k].name, p.lv(k), GameData.HERITAGE[k].minor, " (stronger)" if p.lv(k) >= 3 else ""]
	if minors != "":
		s += "[b]Other heritage bonuses[/b]\n" + minors + "\n"
	if p.belief != "":
		s += "[b]Belief:[/b] [color=#c9f]%s[/color] — the root of your religion (%s)\n\n" % [GameData.BELIEFS[p.belief].name, GameData.BELIEFS[p.belief].future]
	if not p.famous.is_empty():
		s += "[b]First famous person:[/b] %s the %s — your first [color=#ff9]%s[/color] (%s slot open from the start)\n\n" % [p.famous.name, p.famous.role, p.famous.slot, p.famous.tree]
	if not p.wonders.is_empty():
		s += "[b]Wonders:[/b] " + ", ".join(p.wonders.map(func(w): return GameData.WONDERS[w].name)) + "\n\n"
	var ranked: Array = tribes.filter(func(x): return not x.minor)
	ranked.sort_custom(func(a, b): return a.fame > b.fame)
	s += "[b]Fame:[/b] %d — rank %d of %d\n\n" % [p.fame, ranked.find(p) + 1, ranked.size()]
	s += "[b]Heritage[/b]\n"
	for k in order:
		s += "%s: Lv %d (%d points)\n" % [GameData.HERITAGE[k].name, p.lv(k), int(p.heritage[k])]
	if not p.bands.is_empty():
		s += "\nYour other %d unit%s stay on the map, ready to scout, guard or settle later.\n" % [p.bands.size(), "" if p.bands.size() == 1 else "s"]
	s += "\n[b]Rivals[/b]\n"
	for t in tribes:
		if t == player or t.minor:
			continue
		var state := "settled on turn %d" % t.founded_turn if t.founded else "still wandering (%d people)" % t.population()
		s += "[color=#%s]%s[/color]: %s, leaning %s\n" % [t.color.to_html(false), t.tribe_name, state, GameData.HERITAGE[t.top_heritage()].name]

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var panel := PanelContainer.new()
	panel.theme = _make_theme()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(600, 0)
	panel.position = Vector2(-300 - 180, -380)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	margin.add_child(vb)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.text = s
	vb.add_child(rt)
	var row := HBoxContainer.new()
	vb.add_child(row)
	var tb := Button.new()
	tb.text = "View timeline & achievements"
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.pressed.connect(func():
		layer.visible = false
		_toggle_timeline()
		tl_layer.visible = true)
	row.add_child(tb)
	var btn := Button.new()
	btn.text = "Play again"
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Start.tscn"))
	row.add_child(btn)
	summary_layer = layer


# ---------------------------------------------------------------- turn counter and age screen
## A round badge above the End Turn button: the turn number, the year and the age.
func _build_turn_counter(ui: Node, theme: Theme) -> void:
	turn_box = PanelContainer.new()
	turn_box.theme = theme
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.06, 0.92)
	sb.border_color = Color(0.85, 0.68, 0.38)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(30)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	turn_box.add_theme_stylebox_override("panel", sb)
	turn_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	turn_box.offset_left = -232
	turn_box.offset_right = -52
	turn_box.offset_top = -160
	turn_box.offset_bottom = -108
	turn_box.mouse_filter = Control.MOUSE_FILTER_PASS
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	turn_box.add_child(vb)
	turn_num_label = Label.new()
	turn_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_num_label.add_theme_font_size_override("font_size", 18)
	turn_num_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	vb.add_child(turn_num_label)
	turn_year_label = Label.new()
	turn_year_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_year_label.add_theme_font_size_override("font_size", 11)
	turn_year_label.add_theme_color_override("font_color", Color(0.8, 0.74, 0.62))
	vb.add_child(turn_year_label)
	ui.add_child(turn_box)
	_refresh_turn_counter()


## The age the player is in: the Neolithic once the village is founded.
func _age_index() -> int:
	return player.age if player != null else 0


func _refresh_turn_counter() -> void:
	if turn_box == null:
		return
	var age: Dictionary = GameData.AGES[_age_index()]
	turn_num_label.text = "Turn %d" % turn
	turn_year_label.text = "%s · %s" % [GameData.year_text(turn), age.name]
	var hist := GameData.history_age(GameData.year_of(turn))
	var pace := "in step with history"
	if _age_index() > hist:
		pace = "ahead of history (the world is still in the %s)" % GameData.AGES[hist].name
	elif _age_index() < hist:
		pace = "behind history (the world has reached the %s)" % GameData.AGES[hist].name
	turn_box.tooltip_text = "%s (%s)\n%s\n\nThis turn covers %d years. Your people are %s." % [age.name, age.years, age.text, GameData.years_per_turn_at(GameData.year_of(turn)), pace]


## The age screen: shown when the player's people enter a new age. then = what to do after
## the player presses the button (for the Neolithic: the founding summary).
func _show_age_popup(idx: int, then: Callable = Callable()) -> void:
	var age: Dictionary = GameData.AGES[idx]
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_top.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.09, 0.07, 0.97)
	sb.border_color = Color(1.0, 0.82, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0, 0, 0, 0.7)
	sb.shadow_size = 18
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 22
	sb.content_margin_bottom = 24
	panel.theme = UITheme.make()
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -300
	panel.offset_right = 300
	panel.offset_top = -190
	panel.offset_bottom = 190
	dim.add_child(panel)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	# the ages as a row of medallions: done gold, the new one large, later ones grey
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	for i in GameData.AGES.size():
		var m := Label.new()
		m.text = ["0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"][i]
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var big := i == idx
		m.custom_minimum_size = Vector2(46, 46) if big else Vector2(28, 28)
		m.add_theme_font_size_override("font_size", 20 if big else 12)
		var ms := StyleBoxFlat.new()
		ms.set_corner_radius_all(30)
		ms.bg_color = Color(0.55, 0.4, 0.15) if i <= idx else Color(0.22, 0.2, 0.18)
		ms.border_color = Color(1.0, 0.85, 0.45) if i <= idx else Color(0.4, 0.37, 0.33)
		ms.set_border_width_all(2)
		m.add_theme_stylebox_override("normal", ms)
		m.add_theme_color_override("font_color", Color(1, 0.95, 0.8) if i <= idx else Color(0.55, 0.52, 0.48))
		m.tooltip_text = "%s (%s)" % [GameData.AGES[i].name, GameData.AGES[i].years]
		m.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(m)
	vb.add_child(row)
	var head := Label.new()
	head.text = "YOUR PEOPLE ENTER A NEW AGE  ·  " + GameData.year_text(turn)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38))
	vb.add_child(head)
	var title := Label.new()
	title.text = age.name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	vb.add_child(title)
	var yrs := Label.new()
	yrs.text = age.years
	yrs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	yrs.add_theme_font_size_override("font_size", 14)
	yrs.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
	vb.add_child(yrs)
	var d := Label.new()
	d.text = age.text
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(500, 0)
	d.add_theme_font_size_override("font_size", 16)
	d.add_theme_color_override("font_color", Color(0.9, 0.85, 0.75))
	vb.add_child(d)
	var btn := Button.new()
	btn.text = "Enter the %s" % age.name
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 16)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(240, 40)
	btn.pressed.connect(func():
		dim.queue_free()
		_refresh_turn_counter()
		if then.is_valid():
			then.call())
	vb.add_child(btn)
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.92, 0.92)
	panel.pivot_offset = Vector2(300, 190)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.4)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
