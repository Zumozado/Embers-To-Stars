extends "res://scripts/main_draw.gd"
## The game scene (Main.tscn): start-up, input and orders, saving and loading, the game menu.
## The game is split into a chain of scripts, each extending the one before:
## main_state → main_world → main_knowledge → main_units → main_camp → main_ai → main_events → main_ui → main_draw → main.

func _ready() -> void:
	rng.randomize()
	UITheme.install_title_font(get_tree())
	GameSettings.load_all()
	GameSettings.apply()
	var loading := GameConfig.load_data
	GameConfig.load_data = {}
	cfg = loading.cfg if not loading.is_empty() else GameConfig.get_settings()
	diff = GameData.DIFFICULTY[cfg.difficulty]
	map_w = GameData.MAP_SIZES[cfg.map_size].w
	map_h = GameData.MAP_SIZES[cfg.map_size].h
	font = ThemeDB.fallback_font
	RenderingServer.set_default_clear_color(Color(0.06, 0.055, 0.05))
	if loading.is_empty():
		_generate_map()
		_spawn_tribes()
		_spawn_minors()
		_spawn_initial_animals()
	else:
		_restore(loading)
	_build_ui()
	_build_camp_screen()
	_build_resource_bar()
	_build_stack_bar()
	_build_timeline_screen()
	achieved_ever = Achievements.load_all()
	_build_effects()
	overlay = Node2D.new()
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	camera = Camera2D.new()
	camera.zoom = Vector2(1.2, 1.2)
	add_child(camera)
	camera.make_current()
	_build_menu()
	add_child(load("res://scripts/cheats.gd").new(self))  # cheat console for testing: § / ` / F12
	if loading.is_empty():
		selected = player.bands[0]
		camera.position = Hex.to_pixel(selected.pos) + Vector2(170, 0) / camera.zoom.x
		camera_target = camera.position
		for t in tribes:
			for b in t.bands:
				_on_enter(b)
		_milestone("The %s, led by %s, set out into the wild" % [player.tribe_name, GameData.CIVS[player.civ].leaders[player.leader].name], "start")
		_log("Your tribe sets out into the wild in %s. Grow to %d people and choose where to settle." % [GameData.year_text(turn), FOUND_POP])
		_log("Right-click (or left-click) a hex to walk there. Rough terrain costs more movement.")
	else:
		var sel: Array = loading.selected
		if sel[0] >= 0 and sel[0] < tribes.size() and sel[1] >= 0 and sel[1] < tribes[sel[0]].bands.size():
			selected = tribes[sel[0]].bands[sel[1]]
		elif not player.bands.is_empty():
			selected = player.bands[0]
		camera.position = loading.camera
		camera.zoom = Vector2(loading.zoom, loading.zoom)
		camera_target = camera.position
		for line in loading.log:
			log_lines.append(line)
			log_label.append_text(line + "\n")
		_log("[color=#9cf]Game loaded.[/color]")
	_refresh()


# ================================================================ input

func _unhandled_input(event: InputEvent) -> void:
	var ek := event as InputEventKey
	if ek and ek.pressed and not ek.echo and ek.keycode == KEY_ESCAPE and popup_layer.visible:
		_close_popup()
		return
	if ek and ek.pressed and not ek.echo and ek.keycode == KEY_ESCAPE and camp_pick and not camp_open and not event_open:
		_cancel_camp_pick()
		return
	if ek and ek.pressed and not ek.echo and ek.keycode == KEY_ESCAPE and not camp_open and not tl_open and not event_open:
		_toggle_menu()
		return
	if ek and ek.pressed and not ek.echo and not menu_open and not event_open and not camp_open and not tl_open:
		match ek.keycode:
			KEY_F1, KEY_H:
				_open_help()
				return
			KEY_O:
				_open_overview()
				return
			KEY_K:
				_open_tech()
				return
			KEY_T:
				if not popup_layer.visible:
					_toggle_drawer()
				return
	if popup_layer.visible:
		return
	if menu_open:
		return
	if event_open:
		return
	if tl_open:
		var kk := event as InputEventKey
		if kk and kk.pressed and not kk.echo and kk.keycode in [KEY_ESCAPE, KEY_L]:
			_toggle_timeline()
		return
	if camp_open:
		var k := event as InputEventKey
		if k and k.pressed and not k.echo and k.keycode in [KEY_ESCAPE, KEY_ENTER]:
			_close_camp()
		elif k and k.pressed and not k.echo and k.keycode == KEY_Y:
			camp_yields = not camp_yields
		return
	var motion := event as InputEventMouseMotion
	if motion:
		if drag_button != 0:
			if not dragging and motion.position.distance_to(drag_start) > 6.0:
				dragging = true
			if dragging:
				camera.position -= motion.relative / camera.zoom.x
				camera_target = camera.position
		var h := Hex.from_pixel(get_global_mouse_position())
		if h != hover:
			hover = h
			hover_time = 0.0
			_update_preview()
			_update_tile_info()
			hex_panel.reset_size()
		return
	var mb := event as InputEventMouseButton
	if mb:
		var h := Hex.from_pixel(get_global_mouse_position())
		if mb.pressed:
			match mb.button_index:
				MOUSE_BUTTON_LEFT:
					drag_button = MOUSE_BUTTON_LEFT
					drag_start = mb.position
					dragging = false
				MOUSE_BUTTON_MIDDLE:
					drag_button = MOUSE_BUTTON_MIDDLE
					dragging = true
				MOUSE_BUTTON_RIGHT:
					if camp_pick:
						_cancel_camp_pick()
					else:
						_on_move_click(h)
				MOUSE_BUTTON_WHEEL_UP:
					_zoom_at(1.12)
				MOUSE_BUTTON_WHEEL_DOWN:
					_zoom_at(1.0 / 1.12)
		elif mb.button_index == drag_button:
			if drag_button == MOUSE_BUTTON_LEFT and not dragging:
				_on_left_click(h)
			drag_button = 0
			dragging = false
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_SPACE:
				_on_action("end")
			KEY_ENTER:
				_open_camp()
			KEY_L:
				_toggle_timeline()
			KEY_M:
				_toggle_lens_panel()
			KEY_1, KEY_2, KEY_3, KEY_4:
				var lid: String = LENSES[key.keycode - KEY_0][0]
				_set_lens("" if lens == lid else lid)
			KEY_C:
				_on_action("camp")
			KEY_B:
				_on_action("break")
			KEY_V:
				_on_action("scout")
			KEY_N:
				_on_action("warrior")
			KEY_Y:
				_on_action("tame")
			KEY_Z:
				_on_action("skip")
			KEY_R:
				if key.shift_pressed:
					_on_action("heal")
				else:
					_on_action("rest" if selected and selected.hearth else "fortify")
			KEY_E:
				_on_action("explore")
			KEY_G:
				_on_action("ungroup" if key.shift_pressed else "group")
			KEY_F:
				_on_action("found")
			KEY_U:
				_on_action("outpost")
			KEY_TAB:
				_cycle_band()
			KEY_Q, KEY_HOME:
				if selected:
					_focus(selected.pos)
			KEY_BACKSPACE, KEY_DELETE:
				if selected:
					selected.path.clear()
					_refresh()


## Zoom towards the mouse pointer.
func _zoom_at(factor: float) -> void:
	var old := camera.zoom.x
	var nz := clampf(old * factor, 0.4, 2.5)
	var m := get_global_mouse_position()
	camera.position += (m - camera.position) * (1.0 - old / nz)
	camera.zoom = Vector2(nz, nz)
	camera_target = camera.position


func _screen_to_world(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * p


## Smoothly centre the camera on a world point (in the map area left of the side panel).
func _center_on(world: Vector2, instant: bool) -> void:
	var vs := get_viewport().get_visible_rect().size
	var map_center := Vector2((vs.x - _right_inset()) / 2.0, vs.y / 2.0)
	camera_target = camera.position + (world - _screen_to_world(map_center))
	if instant:
		camera.position = camera_target


func _focus(h: Vector2i) -> void:
	_center_on(Hex.to_pixel(h), false)


# ---------------------------------------------------------------- orders

func _action_tip(id: String) -> String:
	for a in ACTIONS:
		if a[0] == id:
			return a[2]
	return ""


## A band is done for this turn when it has used its movement, is walking a route,
## has camped and worked, or was told to wait.
func _band_done(b: Band) -> bool:
	if b.skipped or b.resting or b.fortified or b.training > 0 or b.outpost_turns > 0 or b.camped:
		return true
	if b.mp <= 0 or not b.path.is_empty():
		return true
	# movement left but not enough for any step: nothing more to do this turn
	return b.mp < b.max_mp() and _reachable(b).size() <= 1


func _waiting_bands() -> Array[Band]:
	var out: Array[Band] = []
	var groups := {}
	for b in player.bands:
		if b.group != 0:
			if groups.has(b.group):
				continue  # a group asks for orders once
			if _group_of(b).all(func(u): return _band_done(u)):
				continue
			groups[b.group] = true
			out.append(b)
		elif not _band_done(b):
			out.append(b)
	return out


## After an order: if the selected band is done, jump to the next band still waiting for orders.
func _auto_next() -> void:
	if selected and player.bands.has(selected) and not _band_done(selected):
		return
	var waiting := _waiting_bands()
	if waiting.is_empty():
		return
	var start := player.bands.find(selected)
	for i in player.bands.size():
		var b: Band = player.bands[(start + 1 + i) % player.bands.size()]
		if waiting.has(b):
			_select_stack(b)
			_focus(b.pos)
			return


func _cycle_band() -> void:
	if player.bands.is_empty() or game_over:
		return
	var i := player.bands.find(selected)
	var nb: Band = player.bands[(i + 1) % player.bands.size()]
	var guard := 0
	while multi.has(nb) and guard < player.bands.size():
		guard += 1
		i += 1
		nb = player.bands[(i + 1) % player.bands.size()]
	_select_stack(nb)
	_focus(selected.pos)
	_refresh()


func _on_left_click(h: Vector2i) -> void:
	if game_over:
		return
	if camp_pick:
		if pick_band != null and tiles.has(h):
			_pick_camp_site(pick_band, h)
		else:
			_cancel_camp_pick()
		return
	var mine: Array[Band] = []
	for b in player.bands:
		if b.pos == h:
			mine.append(b)
	var others := mine.filter(func(u): return not u.hearth)
	var clan: Band = null
	for mb in mine:
		if mb.hearth:
			clan = mb
	if clan and clan.camped and (others.is_empty() or (selected != null and others.has(selected))):
		_open_camp()
		return
	var other := _band_at(h)
	if other and other.tribe != player and visible_tiles.has(h) and (other.tribe.met or not other.tribe.minor):
		_open_diplomacy(other.tribe)
		return
	if not mine.is_empty():
		# First click selects the military units, the next click the Clan, then the units again.
		if others.is_empty():
			selected = clan
			multi = [clan]
		elif clan and not clan.camped and selected != clan and others.has(selected) and multi.size() == others.size() and others.all(func(u): return multi.has(u)):
			selected = clan
			multi = [clan]
		else:
			selected = others[0]
			multi = others.duplicate()
		_refresh()
		return
	_on_move_click(h)


func _on_move_click(h: Vector2i) -> void:
	if game_over or selected == null:
		return
	var group: Array = [selected]
	for u in multi:
		if u != selected and player.bands.has(u) and not u.camped and u.training == 0 and u.pos == selected.pos:
			group.append(u)
	if group.size() > 1:
		_move_group(group, h)
	else:
		_set_route(selected, h)
	_auto_next()
	_refresh()


## Give a whole stack the same route and walk it together, at the pace of its slowest unit.
func _move_group(group: Array, target: Vector2i) -> void:
	var leader: Band = group[0]
	if leader.camped:
		_log("Break camp before moving.")
		return
	var path := _find_path(leader, target)
	if path.is_empty():
		return
	for u in group:
		_clear_orders(u)
		u.path = path.duplicate()
	_advance_group(group)
	_focus(leader.pos)


func _advance_group(group: Array) -> void:
	var leader: Band = group[0]  # the unit that walks first, hunts and raids (never a Leader, which doesn't fight)
	for u in group:
		if u.kind != "leader":
			leader = u
			break
	while not leader.path.is_empty():
		var nxt: Vector2i = leader.path[0]
		var final := leader.path.size() == 1
		var other := _band_at(nxt)
		var blocked: bool = _animal_at(nxt) >= 0 or (other != null and other.tribe != leader.tribe)
		if blocked:
			# hunting, raiding or being stopped is handled by the leader alone
			for u in group:
				if u != leader:
					u.path.clear()
			_advance(leader)
			return
		if final and other != null and other.tribe == leader.tribe:
			var units_moving: int = group.filter(func(u): return not u.hearth and u.kind != "leader").size()
			var already: int = _stack_size(nxt, leader.tribe)
			var room := _stack_limit_at(nxt, leader.tribe)
			if group.any(func(u): return u.kind == "leader" and u.perks.has("retinue")):
				room = STACK_LIMIT + 1
			if already + units_moving > room:
				if leader.tribe == player:
					_log("Not enough room: at most %d units on one hex." % room)
				for u in group:
					u.path.clear()
				return
			if group.any(func(u): return u.kind == "leader") and _has_leader_at(nxt, leader.tribe):
				if leader.tribe == player:
					_log("That stack already has a War Chief.")
				for u in group:
					u.path.clear()
				return
		var costs := []
		for u in group:
			var c: int = _step_cost(u, u.pos, nxt)
			if u.mp >= c:
				costs.append(c)
			elif u.mp == u.max_mp() and u.mp > 0:
				costs.append(u.mp)
			else:
				return  # someone is out of movement: the stack waits and goes on next turn
		for i in group.size():
			var u: Band = group[i]
			u.mp -= costs[i]
			var from := u.pos
			u.pos = nxt
			u.path.remove_at(0)
			_walk_band(u, from, nxt)
			_on_enter(u)
	for u in group:
		if u.path.is_empty() and u.camp_at == u.pos and not u.camped:
			_arrive_camp(u)


func _update_preview() -> void:
	preview.clear()
	if selected == null or selected.camped or game_over or hover == selected.pos:
		return
	if tiles.has(hover):
		preview = _find_path(selected, hover)


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1
	# Edge scrolling
	var mpos := get_viewport().get_mouse_position()
	var vs := get_viewport().get_visible_rect().size
	if bool(GameSettings.get_value("edge_scroll")) and get_window().has_focus() and drag_button == 0 and Rect2(Vector2.ZERO, vs).has_point(mpos):
		if mpos.x < 12:
			dir.x -= 1
		elif mpos.x > vs.x - 12:
			dir.x += 1
		if mpos.y < 12:
			dir.y -= 1
		elif mpos.y > vs.y - 12:
			dir.y += 1
	if camp_open:
		dir = Vector2.ZERO  # the camp screen keeps the camp in view
	if dir != Vector2.ZERO:
		camera.position += dir.normalized() * 700.0 * delta / camera.zoom.x
		camera_target = camera.position
	else:
		if selected and not selected.vq.is_empty():
			_center_on(selected.vis, false)
		camera.position = camera.position.lerp(camera_target, minf(1.0, delta * 6.0))
	_animate(delta)
	_update_cursor_tip(delta)
	for id in cv_flash.keys():
		cv_flash[id] -= delta
		if cv_flash[id] <= 0.0:
			cv_flash.erase(id)
	overlay.queue_redraw()
	if minimap:
		minimap.queue_redraw()


func _on_action(id: String) -> void:
	if game_over or event_open:
		return
	var b := selected
	if b and id in ["tame", "split", "scout", "warrior"]:
		_clear_orders(b)  # a new order replaces fortify and auto explore
	if b and b.group != 0 and id in ["skip", "fortify", "heal"]:
		for u in _group_of(b):
			if u != b:
				_order_one(id, u)  # a group takes the order as one unit
	match id:
		"group":
			if b and _group_block(b) == "":
				_make_group(b)
		"ungroup":
			if b and b.group != 0:
				_ungroup(b, true)
		"takeout":
			if b and b.group != 0:
				_ungroup(b, false)
		"camp":
			if camp_pick and pick_band != null and pick_kind == "camp":
				_start_camp_pick(pick_band)
			elif b:
				_start_camp_pick(b)
		"break":
			if b and b.camped:
				_break_camp(b)
		"scout", "warrior":
			if b:
				_train(b, id)
		"tame":
			if b and b.mp > 0 and _adjacent_tameable(b):
				_tame(b)
		"split":
			if b:
				_split(b)
		"skip":
			if b:
				b.skipped = true
		"outpost":
			if b:
				var why := _outpost_block(b)
				if why != "":
					_log(why)
				else:
					_start_outpost(b)
		"fortify", "heal":
			if b and not b.hearth and b.training == 0:
				_clear_orders(b)
				b.fortified = true
				b.heal_until = id == "heal"
				b.path.clear()
				b.mp = 0
				_log("The %s %s." % [GameData.UNITS[b.kind].name, "fortifies until healed" if b.heal_until else "fortifies"])
		"explore":
			if b and b.group != 0:
				_log("Split the group first: auto explore sends out one unit at a time.")
			elif b and not b.hearth and b.training == 0:
				_clear_orders(b)
				b.exploring = true
				b.explore_ignore.assign(_explore_sightings(b).keys())  # what is already in sight doesn't stop it
				_auto_explore(b)
		"disband":
			if b and not b.hearth:
				_ask_disband(b)
		"rest":
			if b and not b.resting:
				b.resting = true
				b.path.clear()
				b.mp = 0
				_log("The band rests and tends its wounded.")
		"abilities":
			if b and b.kind == "leader":
				_show_perk_tree(b, b.pending_perks > 0 and not _perk_options(b).is_empty())
		"found":
			if camp_pick and pick_band != null and pick_kind == "settlement":
				_start_camp_pick(pick_band, "settlement")
			elif b:
				_start_camp_pick(b, "settlement")
		"end":
			var waiting := _waiting_bands()
			if waiting.is_empty():
				_end_turn()
				return
			# Not everyone has orders yet: jump to the next band waiting.
			var nxt: Band = waiting[0]
			for w in waiting:
				if w != selected:
					nxt = w
					break
			selected = nxt
			_focus(selected.pos)
	_auto_next()
	_refresh()


# ---------------------------------------------------------------- units

func _train_block(b: Band, kind: String) -> String:
	var ud: Dictionary = GameData.UNITS[kind]
	if ud.has("tech") and not b.tribe.flags.has("tech_" + ud.tech):
		return "Needs the %s technology (Neolithic)." % ud.tech_name
	if b.kind != "band":
		return "Only a Hunter can be upgraded."
	if b.hearth:
		return "The Clan can't be retrained."
	if b.camped or b.training > 0:
		return "The unit is busy."
	var clan: Band = b.tribe.hearth()
	if clan == null or not clan.camped or Hex.distance(clan.pos, b.pos) > 1:
		return "Upgrades happen at the Clan's camp: move the Hunter next to it."
	if b.population > ud.max_pop:
		return "Too many people: a %s is at most %d (split the band first)." % [ud.name, ud.max_pop]
	if not _afford(b.tribe, ud.cost):
		return "Not enough materials."
	return ""


func _train(b: Band, kind: String) -> void:
	var why := _train_block(b, kind)
	if why != "":
		_log(why)
		return
	var ud: Dictionary = GameData.UNITS[kind]
	for m in ud.cost:
		b.tribe.materials[m] -= ud.cost[m]
	b.training = 1
	b.training_to = kind
	b.path.clear()
	b.mp = 0
	_log("The Hunter is upgraded to a %s next turn; it keeps its level and abilities." % ud.name)


# ================================================================ save and load

func _obj_to_dict(o: Object, skip: Array) -> Dictionary:
	var d := {}
	for p in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not skip.has(p.name):
			d[p.name] = o.get(p.name)
	return d


func _dict_to_obj(o: Object, d: Dictionary) -> void:
	for k in d:
		var cur = o.get(k)
		if cur is Array:
			cur.assign(d[k])
		elif cur is Dictionary and d[k] is Dictionary and not cur.is_empty():
			var src: Dictionary = d[k]
			var ordered := {}
			for key in cur:
				if src.has(key):
					ordered[key] = src[key]
			for key in src:
				if not ordered.has(key):
					ordered[key] = src[key]
			o.set(k, ordered)
		else:
			o.set(k, d[k])


func _serialize() -> Dictionary:
	var tlist := []
	for t in tribes:
		var td := _obj_to_dict(t, ["bands"])
		var bl := []
		for b in t.bands:
			bl.append(_obj_to_dict(b, ["tribe"]))
		td["_bands"] = bl
		tlist.append(td)
	var sel := [-1, -1]
	if selected and selected.tribe != null:
		sel = [tribes.find(selected.tribe), selected.tribe.bands.find(selected)]
	var cl := []
	for c in cities:
		var cd: Dictionary = c.duplicate()
		cd.owner = tribes.find(c.owner)
		cl.append(cd)
	var ws := {}
	for id in wonder_sites:
		ws[id] = {"pos": wonder_sites[id].pos, "owner": tribes.find(wonder_sites[id].owner)}
	return {"version": 1, "cfg": cfg, "turn": turn, "tiles": tiles, "river_edges": river_edges, "river_segments": river_segments,
		"map_rect": map_rect, "tribes": tlist, "animals": animals, "cities": cl, "timeline": timeline, "achieved": achieved,
		"wonder_sites": ws, "next_event_turn": next_event_turn, "selected": sel, "log": log_lines.slice(-150),
		"camera": camera.position, "zoom": camera.zoom.x}


func _restore(data: Dictionary) -> void:
	turn = data.turn
	tiles = data.tiles
	river_edges = data.river_edges
	river_segments = data.river_segments
	map_rect = data.map_rect
	animals = data.animals
	timeline = data.timeline
	achieved = data.achieved
	next_event_turn = data.next_event_turn
	tribes.clear()
	minors.clear()
	for td in data.tribes:
		var t := Tribe.new(td.tribe_name, td.color, td.is_ai)
		var bl: Array = td._bands
		var tdd: Dictionary = td.duplicate()
		tdd.erase("_bands")
		_dict_to_obj(t, tdd)
		for k in GameData.HERITAGE_ORDER:  # saves from before a heritage existed (Riverfolk, 28 nov)
			if not t.heritage.has(k):
				t.heritage[k] = 0.0
		for bd in bl:
			var b := Band.new(t, bd.pos, bd.population)
			_dict_to_obj(b, bd)
			var skills: Array[String] = []
			for pk in b.perks:
				if b.kind == "leader" and GameData.LEADER_SKILLS.has(pk) and not skills.has(pk):
					skills.append(pk)
			b.perks = skills
			if b.kind != "leader":
				b.pending_perks = 0
			b.vis = Hex.to_pixel(b.pos)
			b.vq.clear()
			t.bands.append(b)
		tribes.append(t)
		if t.minor:
			minors.append(t)
	player = tribes[0]
	cities.clear()
	for cd in data.cities:
		var c: Dictionary = cd.duplicate()
		c.owner = tribes[cd.owner]
		cities.append(c)
	wonder_sites.clear()
	for id in data.wonder_sites:
		wonder_sites[id] = {"pos": data.wonder_sites[id].pos, "owner": tribes[data.wonder_sites[id].owner]}


func _save_game(path: String) -> bool:
	if game_over:
		return false
	var meta := {"civ": GameData.CIVS[player.civ].name, "leader": GameData.CIVS[player.civ].leaders[player.leader].name,
		"year": GameData.year_text(turn), "turn": turn, "fame": player.fame, "people": player.population(),
		"saved": Time.get_datetime_string_from_system(false, true)}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_line(JSON.stringify(meta))
	f.store_string(var_to_str(_serialize()))
	return true


func _load_game(path: String) -> void:
	var data := GameConfig.read_save(path)
	if data.is_empty():
		_toast("Could not load that save.")
		return
	GameConfig.load_data = data
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


# ---------------------------------------------------------------- game menu and settings

func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 30
	menu_layer.visible = false
	add_child(menu_layer)


func _toggle_menu() -> void:
	menu_open = not menu_open
	menu_layer.visible = menu_open
	if menu_open:
		_show_menu_page("main")


func _menu_panel(title: String) -> VBoxContainer:
	for c in menu_layer.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme = _make_theme()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(440, 0)
	panel.position = Vector2(-220, -260)
	menu_layer.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	m.add_child(vb)
	var l := Label.new()
	l.text = title
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	vb.add_child(l)
	return vb


func _menu_button(vb: VBoxContainer, text: String, fn: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(fn)
	vb.add_child(b)
	return b


func _slot_text(path: String, label: String) -> String:
	var meta := GameConfig.save_meta(path)
	if meta.is_empty():
		return "%s — empty" % label
	return "%s — %s (%s), %s, %d people, %d Fame" % [label, meta.civ, meta.leader, meta.year, int(meta.people), int(meta.fame)]


func _show_menu_page(page: String) -> void:
	match page:
		"main":
			var vb := _menu_panel("Game Menu")
			_menu_button(vb, "Resume", _toggle_menu)
			_menu_button(vb, "Save game", func(): _show_menu_page("save"), game_over)
			_menu_button(vb, "Load game", func(): _show_menu_page("load"))
			_menu_button(vb, "Settings", func(): _show_menu_page("settings"))
			_menu_button(vb, "Exit to main menu", func(): get_tree().change_scene_to_file("res://scenes/Start.tscn"))
			_menu_button(vb, "Quit game", func(): get_tree().quit())
		"save":
			var vb := _menu_panel("Save Game")
			for i in GameConfig.SAVE_SLOTS.size():
				var path: String = GameConfig.SAVE_SLOTS[i]
				_menu_button(vb, _slot_text(path, "Slot %d" % (i + 1)), func():
					if _save_game(path):
						_toast("Game saved to slot %d." % (i + 1))
					_toggle_menu())
			_menu_button(vb, "Back", func(): _show_menu_page("main"))
		"load":
			var vb := _menu_panel("Load Game")
			_menu_button(vb, _slot_text(GameConfig.SAVE_AUTO, "Autosave"), func(): _load_game(GameConfig.SAVE_AUTO), GameConfig.save_meta(GameConfig.SAVE_AUTO).is_empty())
			for i in GameConfig.SAVE_SLOTS.size():
				var path: String = GameConfig.SAVE_SLOTS[i]
				_menu_button(vb, _slot_text(path, "Slot %d" % (i + 1)), func(): _load_game(path), GameConfig.save_meta(path).is_empty())
			_menu_button(vb, "Back", func(): _show_menu_page("main"))
		"settings":
			var vb := _menu_panel("Settings")
			_settings_controls(vb)
			_menu_button(vb, "Back", func(): _show_menu_page("main"))


func _settings_controls(vb: VBoxContainer) -> void:
	GameSettings.build_controls(vb, func():
		if is_instance_valid(coast_fx):
			_build_coast_textures()
		queue_redraw())
