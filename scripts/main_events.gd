extends "res://scripts/main_ai.gd"
## Events, seasons, wonders, fame, experience and promotions, beliefs, historic moments, timeline and achievements.

# ---------------------------------------------------------------- events

func _maybe_event() -> void:
	if game_over or event_open:
		return
	var t := player
	if t.belief == "" and (t.lv("spiritual") >= 1 or turn >= 8):
		_show_event(_belief_event())
		return
	if not t.flags.has("elder") and t.population() >= 8:
		t.flags["elder"] = true
		_show_event(_elder_event())
		return
	if turn < next_event_turn:
		return
	# each event happens at most once per people (kept in that tribe's own flags, so it is saved with the game)
	var seen: Dictionary = t.flags.get("events_seen", {})
	var pool: Array = []
	for ev in _event_defs():
		if not seen.has(ev.id) and ev.cond.call():
			pool.append(ev)
	if pool.is_empty():
		next_event_turn = turn + 1
		return
	next_event_turn = turn + rng.randi_range(4, 6)
	var pick: Dictionary = pool[rng.randi() % pool.size()]
	seen[pick.id] = turn
	t.flags["events_seen"] = seen
	_show_event(pick)


func _find_band(cond: Callable) -> Band:
	for b in player.bands:
		if cond.call(b):
			return b
	return null


func _event_defs() -> Array:
	var t := player
	var defs: Array = []
	var band_near_kind := func(kind: String, r: int) -> Band:
		for b in t.bands:
			if b.kind == "scout" or b.kind == "leader":
				continue
			for a in animals:
				if a.kind == kind and Hex.distance(a.pos, b.pos) <= r and visible_tiles.has(a.pos):
					return b
		return null
	var rival_near := func() -> Band:
		for b in t.bands:
			for o in _all_bands():
				if o.tribe != t and Hex.distance(o.pos, b.pos) <= 3:
					return b
		return null

	defs.append({"id": "mammoth", "title": "The Wounded Mammoth",
		"text": "Your hunters have found the tracks of a limping mammoth. Wounded, it is slower — but also angrier.",
		"cond": func(): return band_near_kind.call("mammoth", 3) != null,
		"choices": [
			{"label": "Attack now", "desc": "Hunt it at once (high risk, huge reward).", "fn": func():
				var b: Band = band_near_kind.call("mammoth", 3)
				if b == null:
					return
				for i in animals.size():
					if animals[i].kind == "mammoth" and Hex.distance(animals[i].pos, b.pos) <= 3:
						_hunt(b, i)
						break},
			{"label": "Track it", "desc": "+6 Wayfinding. The mammoth won't move for 3 turns.", "fn": func():
				t.heritage["wayfinding"] += 6.0
				for a in animals:
					if a.kind == "mammoth":
						a["calm"] = 3},
			{"label": "Leave it", "desc": "Nothing happens.", "fn": func(): pass}]})
	defs.append({"id": "strangers", "title": "Strangers at the Fire",
		"text": "Members of another tribe approach your fire at dusk, spears lowered.",
		"cond": func(): return rival_near.call() != null,
		"choices": [
			{"label": "Share food", "desc": "-10 food, +8 Spiritual, +5 morale.", "fn": func():
				t.food = maxf(0.0, t.food - 10.0); t.heritage["spiritual"] += 8.0; t.morale += 5.0},
			{"label": "Trade", "desc": "-5 food, +3 of two random materials, +4 Barter knowledge.", "fn": func():
				_tech_gain_map(t, GameData.TECH_TRADE, "Trade")
				t.food = maxf(0.0, t.food - 5.0)
				for i in 2:
					var m: String = GameData.MATERIAL_ORDER[rng.randi() % GameData.MATERIAL_ORDER.size()]
					t.materials[m] += 3},
			{"label": "Drive them off", "desc": "+8 Martial. Risk of wounds.", "fn": func():
				t.heritage["martial"] += 8.0
				var b: Band = rival_near.call()
				if b and rng.randf() < 0.5:
					b.health = maxf(10.0, b.health - 15.0)
					_log("The strangers fought back: -15 health.")}]})
	defs.append({"id": "child", "title": "A Lost Child",
		"text": "A child has wandered from the camp and has not returned by nightfall.",
		"cond": func(): return _find_band(func(b): return b.camped and b.population > 2) != null and rng.randf() < 0.5,
		"choices": [
			{"label": "Search", "desc": "The camp's band rests this turn. Likely the child is found (+1 person).", "fn": func():
				var b := _find_band(func(x): return x.camped)
				if b == null:
					return
				b.resting = true
				if rng.randf() < 0.7:
					b.population += 1
					_log("The child was found — and brought a stray orphan along. +1 person.")
				else:
					_log("The child could not be found.")},
			{"label": "Move on", "desc": "+5 Wayfinding, -1 person, -5 morale.", "fn": func():
				var b := _find_band(func(x): return x.camped)
				if b == null:
					return
				t.heritage["wayfinding"] += 5.0
				if b.population > 1:
					b.population -= 1
				t.morale -= 5.0}]})
	defs.append({"id": "winter", "title": "The Harsh Winter",
		"text": "Snow comes early. The cold bites through hides and the game has gone quiet.",
		"cond": func(): return _find_band(func(b): return tiles[b.pos].terrain == "tundra") != null or (turn >= 20 and rng.randf() < 0.3),
		"choices": [
			{"label": "Huddle together", "desc": "All bands rest this turn. No losses.", "fn": func():
				for b in t.bands:
					b.resting = true
					b.path.clear()},
			{"label": "March on", "desc": "-1 person from your largest band, +5 Wayfinding.", "fn": func():
				var b := _biggest_band(t)
				if b and b.population > 1:
					_lose_people(b, 1)
				t.heritage["wayfinding"] += 5.0}]})
	defs.append({"id": "dreams", "title": "Strange Dreams",
		"text": "Near the sacred place, the shaman dreams of a distant land the spirits wish you to see.",
		"cond": func(): return _find_band(func(b):
			if not b.camped:
				return false
			for h in Hex.in_range(b.pos, 1):
				if tiles.has(h) and tiles[h].poi in ["grove", "cave"]:
					return true
			return false) != null,
		"choices": [
			{"label": "Follow the vision", "desc": "+10 Spiritual and an unexplored sacred place is revealed.", "fn": func():
				t.heritage["spiritual"] += 10.0
				for h in tiles:
					if tiles[h].poi != "" and not tiles[h].explored:
						for r in Hex.in_range(h, 2):
							if tiles.has(r):
								tiles[r].explored = true
						_log("The vision showed the way to the %s." % _poi_def(tiles[h].poi).name)
						break},
			{"label": "Ignore it", "desc": "Nothing happens.", "fn": func(): pass}]})
	defs.append({"id": "flood", "title": "The Flood",
		"text": "The river swells after days of rain and creeps towards the camp.",
		"cond": func(): return _find_band(func(b): return b.camped and tiles[b.pos].river) != null,
		"choices": [
			{"label": "Move to high ground", "desc": "-5 food from the stores. Safe.", "fn": func(): t.food = maxf(0.0, t.food - 5.0)},
			{"label": "Stay", "desc": "Risk losing herds and food — or fertile land afterwards.", "fn": func():
				var b := _find_band(func(x): return x.camped and tiles[x.pos].river)
				if b == null:
					return
				if rng.randf() < 0.5:
					b.herds = maxi(0, b.herds - 1)
					t.food = maxf(0.0, t.food - 10.0)
					_log("The flood took food and animals.")
				else:
					for h in _camp_area(b.pos):
						tiles[h].plants_max *= 1.2
					t.heritage["agrarian"] += 5.0
					t.heritage["riverfolk"] += 5.0
					_log("The waters left rich, fertile soil behind, and your people learned the river's moods.")}]})
	defs.append({"id": "fish_run", "title": "The Great Fish Run",
		"text": "The river boils with fish swimming upstream to spawn. Children wade in and catch them with bare hands.",
		"cond": func(): return _find_band(func(b): return b.hearth and b.camped and _near_river(b.pos)) != null,
		"choices": [
			{"label": "Everyone to the river", "desc": "+20 food and +8 Riverfolk, but the camp's other work waits: -5 morale.", "fn": func():
				t.food += 20.0; t.heritage["riverfolk"] += 8.0; t.morale -= 5.0},
			{"label": "Weirs of stakes", "desc": "Build fish weirs: costs 4 wood, +12 Riverfolk and +3 Craft.", "fn": func():
				if t.materials["wood"] >= 4:
					t.materials["wood"] -= 4
					t.heritage["riverfolk"] += 12.0
					t.heritage["craft"] += 3.0
				else:
					t.heritage["riverfolk"] += 4.0
					_log("Without wood the weirs stay a plan, but the people watched and learned.")}]})
	defs.append({"id": "whale", "title": "A Whale on the Shore",
		"text": "A great whale has stranded on the beach near the camp. Gulls already circle above it.",
		"cond": func(): return _find_band(func(b): return b.hearth and b.camped and _camp_area(b.pos).any(func(c): return Hex.neighbors(c).any(func(n): return tiles.has(n) and tiles[n].terrain == "water" and not tiles[n].get("lake", false)))) != null,
		"choices": [
			{"label": "Butcher it", "desc": "+30 food, +6 bone, +6 Riverfolk.", "fn": func():
				t.food += 30.0; t.materials["bone"] += 6; t.heritage["riverfolk"] += 6.0},
			{"label": "Honour the sea", "desc": "A feast and a ceremony on the shore: +10 food, +8 Riverfolk, +5 Spiritual, +5 morale.", "fn": func():
				t.food += 10.0; t.heritage["riverfolk"] += 8.0; t.heritage["spiritual"] += 5.0; t.morale += 5.0}]})
	defs.append({"id": "cubs", "title": "Wolf Cubs Found",
		"text": "In the den of the slain wolves, your hunters find cubs whining in the dark.",
		"cond": func(): return t.flags.get("wolves_killed", false) and not t.dogs,
		"choices": [
			{"label": "Raise them", "desc": "Your first dogs: +1 strength for all bands, +6 Pastoral.", "fn": func():
				t.dogs = true; t.heritage["pastoral"] += 6.0},
			{"label": "Leave them", "desc": "+3 Martial.", "fn": func(): t.heritage["martial"] += 3.0; t.flags["wolves_killed"] = false}]})
	defs.append({"id": "sickness", "title": "Sickness in the Band",
		"text": "A fever spreads through one of your bands.",
		"cond": func(): return _find_band(func(b): return b.population >= 6) != null,
		"choices": [
			{"label": "Rest and care", "desc": "The band rests this turn. No losses.", "fn": func():
				var b := _find_band(func(x): return x.population >= 6)
				if b:
					b.resting = true
					b.path.clear()},
			{"label": "Leave the sick behind", "desc": "-1 person, the band moves on.", "fn": func():
				var b := _find_band(func(x): return x.population >= 6)
				if b:
					_lose_people(b, 1)},
			{"label": "Herbal remedy", "desc": "Costs 5 fiber. +10 health, no losses.", "ok": func(): return t.materials["fiber"] >= 5, "fn": func():
				var b := _find_band(func(x): return x.population >= 6)
				t.materials["fiber"] -= 5
				if b:
					b.health = minf(100.0, b.health + 10.0)}]})
	defs.append({"id": "herd", "title": "The Great Herd",
		"text": "The plains tremble: a vast herd is on the move.",
		"cond": func(): return _find_band(func(b): return not b.camped and tiles[b.pos].terrain in ["plains", "grassland"]) != null,
		"choices": [
			{"label": "Follow the migration", "desc": "+10 food and +1 movement for all bands for 3 turns.", "fn": func():
				t.income += 10.0; t.flags["herd_mp"] = 3},
			{"label": "Ambush", "desc": "+30 food, +10 Martial. Risk of wounds.", "fn": func():
				t.income += 30.0; t.heritage["martial"] += 10.0
				var b := _find_band(func(x): return not x.camped and tiles[x.pos].terrain in ["plains", "grassland"])
				if b == null:
					return
				if b and rng.randf() < 0.4:
					b.health = maxf(10.0, b.health - 25.0)
					_log("The herd trampled some of your hunters: -25 health.")}]})
	defs.append({"id": "gift", "title": "A Stranger's Gift",
		"text": "A lone wanderer shares your fire and offers something in thanks.",
		"cond": func(): return rng.randf() < 0.4,
		"choices": [
			{"label": "Take the tools", "desc": "+3 flint, +2 bone.", "fn": func(): t.materials["flint"] += 3; t.materials["bone"] += 2},
			{"label": "Invite them to join", "desc": "+1 person.", "fn": func():
				var bb := _biggest_band(t)
				if bb:
					bb.population += 1}]})
	defs.append({"id": "fire", "title": "Fire on the Steppe",
		"text": "Dry grass has caught fire and the wind drives the flames your way.",
		"cond": func(): return _find_band(func(b): return tiles[b.pos].terrain in ["plains", "desert"]) != null,
		"choices": [
			{"label": "Flee", "desc": "The band loses its movement this turn.", "fn": func():
				var b := _find_band(func(x): return tiles[x.pos].terrain in ["plains", "desert"])
				if b:
					b.mp = 0
					b.path.clear()},
			{"label": "Use the fire to drive game", "desc": "+25 food, +8 Craft. The land around is burned.", "fn": func():
				var b := _find_band(func(x): return tiles[x.pos].terrain in ["plains", "desert"])
				if b == null:
					return
				t.income += 25.0; t.heritage["craft"] += 8.0
				for h in _camp_area(b.pos):
					tiles[h].game = 0.0
					tiles[h].plants = 0.0}]})
	return defs


func _elder_event() -> Dictionary:
	var t := player
	var names := ["Ukko", "Aino", "Tarvo", "Mielo", "Kaira", "Oran", "Seda", "Ilmo"]
	var nm: String = names[rng.randi() % names.size()]
	var pick := func(role: String, slot: String, tree: String, her: String):
		t.famous = {"name": nm, "role": role, "slot": slot, "tree": tree}
		t.heritage[her] += 10.0
		_log("[color=#ff9]%s the %s now guides the tribe.[/color]" % [nm, role])
		_milestone("%s the %s was chosen to guide the tribe" % [nm, role], "people")
		_historic("%s the %s guides the tribe" % [nm, role], "Your first famous person.")
	return {"id": "elder", "title": "The Elder's Choice",
		"text": "Your people have grown. The elders gather: who shall guide the tribe? %s is ready to lead — but in which way?" % nm,
		"choices": [
			{"label": "A great hunter", "desc": "+10 Martial. Becomes your first War Chief in the city.", "fn": func(): pick.call("Great Hunter", "War Chief", "Military", "martial")},
			{"label": "A wise gatherer", "desc": "+10 Agrarian. Becomes your first Overseer in the city.", "fn": func(): pick.call("Wise Gatherer", "Overseer", "Agriculture", "agrarian")},
			{"label": "A seer", "desc": "+10 Spiritual. Becomes your first Shaman in the city.", "fn": func(): pick.call("Seer", "Shaman", "Religion", "spiritual")}]}


func _fit_event_panel(panel: Control) -> void:
	# let text wrap at the final width, then shrink to the real height and centre over the map
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(panel):
			return
		panel.size = Vector2(panel.size.x, 0)
	var vs := get_viewport().get_visible_rect().size
	panel.position = Vector2((vs.x - _right_inset() - panel.size.x) / 2.0, maxf(48.0, (vs.y - panel.size.y) / 2.0 - 30.0))


func _show_event(ev: Dictionary) -> void:
	event_open = true
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme = _make_theme()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(540, 0)
	panel.position = Vector2(-270 - 170, -200)
	layer.add_child(panel)
	# keep the window centred on the map whatever its height (pictures make it taller)
	_fit_event_panel.call_deferred(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)
	var pic: Texture2D = Assets.texture("event", ev.get("id", "")) if ev.has("id") else null
	if pic:
		var tr := TextureRect.new()
		tr.texture = pic
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(0, 280)
		tr.clip_contents = true
		vb.add_child(tr)
	var title := Label.new()
	title.text = ev.title
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	vb.add_child(title)
	var txt := RichTextLabel.new()
	txt.bbcode_enabled = true
	txt.fit_content = true
	txt.text = "[i]%s[/i]" % ev.text
	vb.add_child(txt)
	for ch in ev.choices:
		var btn := Button.new()
		btn.text = "%s — %s" % [ch.label, ch.desc]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(500, 40)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if ch.has("ok") and not ch.ok.call():
			btn.disabled = true
		var fn: Callable = ch.fn
		btn.pressed.connect(func():
			fn.call()
			if not ev.get("silent", false):
				_log("[color=#fd8]%s:[/color] %s" % [ev.title, ch.label])
				_milestone("%s — %s" % [ev.title, ch.label.to_lower()], "event")
			else:
				_log("[color=#fd8]%s:[/color] %s" % [ev.title, ch.label])
			layer.visible = false
			layer.queue_free()
			event_open = false
			_refresh())
		vb.add_child(btn)


# ================================================================ seasons, wonders

func _season() -> int:
	return (turn - 1) % 4


func _wonder_owner(id: String) -> Tribe:
	for t in tribes:
		if t.wonders.has(id):
			return t
	return null


## Where the player's Clan could build this wonder (Vector2i(-9999,..) = nowhere).
func _wonder_site(id: String) -> Vector2i:
	var h := player.hearth()
	var none := Vector2i(-9999, -9999)
	if h == null or not h.camped:
		return none
	var wd: Dictionary = GameData.WONDERS[id]
	if wd.site == "cave":
		for a in _camp_area(h.pos):
			if tiles[a].poi == "cave":
				return a
		return none
	if not (tiles[h.pos].terrain in wd.terrains):
		if wd.has("near"):
			for a in _camp_area(h.pos):
				if tiles[a].terrain == wd.near:
					return h.pos
		return none
	return h.pos


## Requirements: [text, met] pairs.
func _wonder_reqs(id: String) -> Array:
	var t := player
	var wd: Dictionary = GameData.WONDERS[id]
	var out: Array = []
	if wd.tech != "":
		out.append(["Knowledge: %s" % GameData.TECHS[wd.tech].name, t.knows(wd.tech)])
	if wd.has("structure"):
		out.append(["Equipment: %s" % GameData.STRUCTURES[wd.structure].name, t.camp_structures.has(wd.structure) or t.packed.has(wd.structure)])
	if wd.has("structure_tier"):
		for sid in wd.structure_tier:
			out.append(["%s tier %d" % [GameData.STRUCTURES[sid].name, wd.structure_tier[sid]], t.camp_structures.has(sid) and t.tier(sid) >= wd.structure_tier[sid]])
	for k in wd.heritage:
		out.append(["%s level %d" % [GameData.HERITAGE[k].name, wd.heritage[k]], t.lv(k) >= wd.heritage[k]])
	if wd.mammoths > 0:
		out.append(["Mammoths brought down: %d / %d" % [mini(t.flags.get("mammoths", 0), wd.mammoths), wd.mammoths], t.flags.get("mammoths", 0) >= wd.mammoths])
	var site_txt := "A Painted Cave next to the Clan's camp" if wd.site == "cave" else "The Clan camped on %s" % " or ".join(wd.terrains) + (" (or next to %s)" % wd.near if wd.has("near") else "")
	out.append([site_txt, _wonder_site(id).x != -9999])
	out.append(["Materials: %s" % _cost_text(wd.cost), _afford(t, wd.cost)])
	return out


## A wonder shows up once everything but the site and the materials is in place (or someone has built it).
func _wonder_visible(id: String) -> bool:
	if _wonder_owner(id) != null or (not player.wonder.is_empty() and player.wonder.id == id):
		return true
	var reqs := _wonder_reqs(id)
	for i in reqs.size() - 2:
		if not reqs[i][1]:
			return false
	return true


func _wonder_block(id: String) -> String:
	var owner := _wonder_owner(id)
	if owner:
		return "Built by the %s." % owner.tribe_name
	if not player.wonder.is_empty():
		return "Already building %s." % GameData.WONDERS[player.wonder.id].name
	for r in _wonder_reqs(id):
		if not r[1]:
			return "Missing: " + r[0]
	return ""


func _start_wonder(id: String) -> void:
	if _wonder_block(id) != "":
		return
	var t := player
	var wd: Dictionary = GameData.WONDERS[id]
	for m in wd.cost:
		t.materials[m] -= wd.cost[m]
	t.wonder = {"id": id, "pos": _wonder_site(id), "progress": 0.0}
	_auto_assign(t)
	_log("[color=#ff9]Work begins on %s.[/color] Place people at the wonder site to build faster." % wd.name)
	_milestone("Work began on %s" % wd.name, "camp")
	_refresh()


## Construction advances while the Clan stays at the site.
func _wonder_progress(t: Tribe) -> void:
	if t != player or t.wonder.is_empty():
		return
	var h := t.hearth()
	var wd: Dictionary = GameData.WONDERS[t.wonder.id]
	var at_site: bool = h != null and h.camped and (h.pos == t.wonder.pos or (wd.site == "cave" and Hex.distance(h.pos, t.wonder.pos) <= 1))
	if not at_site:
		return
	t.wonder.progress += 1.0 + t.wonder_workers
	if t.wonder.progress >= wd.work:
		var id: String = t.wonder.id
		var pos: Vector2i = t.wonder.pos
		t.wonder = {}
		t.wonder_workers = 0
		_complete_wonder(t, id, pos)


func _complete_wonder(t: Tribe, id: String, pos: Vector2i) -> void:
	var wd: Dictionary = GameData.WONDERS[id]
	t.wonders.append(id)
	wonder_sites[id] = {"pos": pos, "owner": t}
	t.fame += GameData.FAME_WONDER
	t.stats.built += 3
	var year := GameData.year_of(turn)
	if t == player:
		_milestone("Completed %s" % wd.name, "achievement")
		_historic("%s is completed!" % wd.name, wd.bonus)
		_log("[color=#ff9][b]%s is completed![/b] %s[/color]" % [wd.name, wd.bonus])
		_unlock("wonder")
		if year < wd.year:
			_unlock("ahead")
	else:
		_milestone("The %s completed %s" % [t.tribe_name, wd.name], "rival")
		_historic("The %s complete %s" % [t.tribe_name, wd.name], "The wonder is lost to you.")
		_log("[color=#fc8]The %s have completed %s.[/color]" % [t.tribe_name, wd.name])
		if not player.wonder.is_empty() and player.wonder.id == id:
			for m in wd.cost:
				player.materials[m] += wd.cost[m] / 2
			player.wonder = {}
			player.wonder_workers = 0
			_log("[color=#f99]Your work on %s is abandoned; half the materials are recovered.[/color]" % wd.name)


## Rivals race for the wonders too.
func _ai_wonders(t: Tribe) -> void:
	var h := t.hearth()
	if h == null or not h.camped:
		return
	for id in GameData.WONDER_ORDER:
		if _wonder_owner(id) != null:
			continue
		var wd: Dictionary = GameData.WONDERS[id]
		var ok := turn >= 6
		for k in wd.ai:
			if t.lv(k) < wd.ai[k]:
				ok = false
		if turn >= wd.ai_turn:
			ok = true  # rivals get there eventually, skilled or not
		if not ok:
			continue
		var key: String = "w_" + id
		t.flags[key] = t.flags.get(key, 0.0) + 1.5
		if t.flags[key] >= wd.work:
			_complete_wonder(t, id, h.pos)
		return  # one at a time


# ================================================================ experience, beliefs, historic moments

## Experience needed for each level: 3 stars for units, 6 levels for Leaders.
func _xp_table(b: Band) -> Array:
	return GameData.LEADER_XP_LEVELS if b.kind == "leader" else GameData.XP_LEVELS


## Only soldiers out on the map (and their Leaders) gain experience.
## Units: each star gives +5 % attack and defence and +10 % health, no choices.
## Leaders: each level gives one skill from the Leader's tree.
func _gain_xp(b: Band, amount: float) -> void:
	if b == null or b.tribe.minor or b.hearth:
		return
	var table := _xp_table(b)
	if b.level >= table.size():
		return
	if b.kind == "scout" and b.tribe.wonders.has("caves"):
		amount *= 1.5
	b.xp += amount
	while b.level < table.size() and b.xp >= table[b.level]:
		b.level += 1
		if b.kind == "leader":
			if b.tribe == player:
				b.pending_perks += 1
				_log("[color=#9cf][b]Your %s reached level %d![/b] Choose a skill.[/color]" % [_unit_name(b), b.level])
				_float_text(b.vis + Vector2(0, -50), "Level %d!" % b.level, Color(0.6, 0.9, 1.0))
			else:
				var opts := _perk_options(b)
				if not opts.is_empty():
					b.perks.append(opts[0])
		elif b.tribe == player:
			_log("[color=#9cf][b]%s reached level %d:[/b] +%d%% attack and defence, +%d%% health.[/color]" % [_unit_name(b), b.level,
				int(round(GameData.LEVEL_ATTACK * 100 * b.level)), int(round(GameData.LEVEL_HP * 100 * b.level))])
			_float_text(b.vis + Vector2(0, -50), "Level %d!" % b.level, Color(0.6, 0.9, 1.0))


## Skills a Leader can pick now: not taken yet, and the step before it in the branch is taken.
func _perk_options(b: Band) -> Array:
	var opts: Array = []
	if b.kind != "leader":
		return opts
	for k in GameData.LEADER_SKILLS:
		if not b.perks.has(k) and _perk_unlocked(b, k):
			opts.append(k)
	opts.shuffle()  # the AI takes the first one
	return opts


func _perk_unlocked(b: Band, k: String) -> bool:
	var req: Array = GameData.LEADER_SKILLS[k].requires
	return req.is_empty() or req.any(func(r): return b.perks.has(r))


func _check_perk_popups() -> void:
	if event_open or game_over or camp_open or tl_open:
		return
	for b in player.bands:
		if b.kind == "leader" and b.pending_perks > 0:
			_show_perk_choice(b)
			return


func _show_perk_choice(b: Band) -> void:
	if _perk_options(b).is_empty():
		b.pending_perks = 0
		return
	selected = b
	_focus(b.pos)
	_show_perk_tree(b, true)


## The Leader's skill tree, Civ style: four branches (rows), three steps each (columns), lines from each skill
## to the next. choosing = the Leader has a level to spend (click an unlocked skill); otherwise it only shows the tree.
func _show_perk_tree(b: Band, choosing: bool) -> void:
	if b.kind != "leader":
		return
	event_open = true
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme = _make_theme()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-480, -300)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)
	var title := Label.new()
	title.text = ("%s reached level %d" if choosing else "%s · level %d") % [_unit_name(b), b.level]
	title.text += "  ·  skills"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	vb.add_child(title)
	vb.add_child(_small_label(("Choose one skill. Each step needs the one before it in the same branch. A War Chief learns 6 of the 12 skills (one per level)." if choosing
		else "The War Chief's skills (gold) and what they lead to. A War Chief learns 6 of the 12 skills (one per level).")
		+ " Leads up to %d units." % _leader_capacity(b), 13, Color(0.85, 0.8, 0.7)))
	var close := func():
		layer.visible = false
		layer.queue_free()
		event_open = false
		_refresh()
	const NODE := Vector2(230, 54)
	const COL_X := [100.0, 390.0, 680.0]
	const ROW_H := 70.0
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	vb.add_child(gap)
	var tree := Control.new()
	tree.custom_minimum_size = Vector2(COL_X[2] + NODE.x, ROW_H * 3 + NODE.y + 10)
	vb.add_child(tree)
	var rects := {}
	for k in GameData.LEADER_SKILLS:
		var pd: Dictionary = GameData.LEADER_SKILLS[k]
		rects[k] = Rect2(Vector2(COL_X[int(pd.tier) - 1], float(pd.row) * ROW_H + 8), NODE)
	for i in 3:
		var hl := _small_label(["Step 1", "Step 2", "Step 3"][i], 12, Color(0.7, 0.6, 0.45))
		hl.autowrap_mode = TextServer.AUTOWRAP_OFF
		hl.position = Vector2(COL_X[i], -12)
		tree.add_child(hl)
	for r in GameData.LEADER_BRANCHES.size():
		var bl := _small_label(GameData.LEADER_BRANCHES[r], 14, Color(1.0, 0.85, 0.5))
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF
		bl.position = Vector2(0, r * ROW_H + 8 + NODE.y / 2.0 - 10)
		tree.add_child(bl)
	tree.draw.connect(func():
		for k in GameData.LEADER_SKILLS:
			for r in GameData.LEADER_SKILLS[k].requires:
				var a: Rect2 = rects[r]
				var z: Rect2 = rects[k]
				var p0 := Vector2(a.end.x, a.get_center().y)
				var p1 := Vector2(z.position.x, z.get_center().y)
				var lit: bool = b.perks.has(r)
				var col := Color(1.0, 0.82, 0.35, 0.9) if lit else Color(0.5, 0.45, 0.38, 0.6)
				var mx := (p0.x + p1.x) / 2.0
				tree.draw_polyline(PackedVector2Array([p0, Vector2(mx, p0.y), Vector2(mx, p1.y), p1]), col, 2.0 if lit else 1.5))
	for k in GameData.LEADER_SKILLS:
		var pd: Dictionary = GameData.LEADER_SKILLS[k]
		var taken: bool = b.perks.has(k)
		var open := not taken and _perk_unlocked(b, k)
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.position = rects[k].position
		btn.size = NODE
		btn.text = "%s\n%s" % [pd.name, pd.desc]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.clip_text = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 13)
		btn.tooltip_text = pd.desc
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 8
		if taken:
			sb.bg_color = Color(0.4, 0.3, 0.12)
			sb.border_color = Color(1.0, 0.82, 0.35)
			sb.set_border_width_all(2)
		elif open and choosing:
			sb.bg_color = Color(0.16, 0.2, 0.14)
			sb.border_color = Color(0.6, 0.9, 0.5)
			sb.set_border_width_all(2)
		else:
			sb.bg_color = Color(0.1, 0.09, 0.08)
			sb.border_color = Color(0.35, 0.3, 0.25)
			sb.set_border_width_all(1)
		for st in ["normal", "disabled", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		var hov: StyleBoxFlat = sb.duplicate()
		hov.bg_color = sb.bg_color.lightened(0.12)
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_color_override("font_color", Color(1, 0.95, 0.85) if taken or open else Color(0.55, 0.5, 0.45))
		btn.add_theme_color_override("font_disabled_color", Color(1, 0.95, 0.85) if taken else Color(0.5, 0.46, 0.42))
		if not (open and choosing):
			btn.disabled = true
			if not taken and not open:
				btn.tooltip_text = pd.desc + "\nNeeds " + " or ".join(pd.requires.map(func(r): return GameData.LEADER_SKILLS[r].name))
		var id: String = k
		btn.pressed.connect(func():
			b.perks.append(id)
			b.pending_perks -= 1
			_log("[color=#9cf]Your %s learned %s.[/color]" % [_unit_name(b), pd.name])
			close.call())
		tree.add_child(btn)
	if not choosing:
		var ok := Button.new()
		ok.text = "Close"
		ok.focus_mode = Control.FOCUS_NONE
		ok.pressed.connect(close)
		vb.add_child(ok)


func _belief_event() -> Dictionary:
	var t := player
	var choices: Array = []
	for id in GameData.BELIEF_ORDER:
		var bd: Dictionary = GameData.BELIEFS[id]
		var bid: String = id
		choices.append({"label": bd.name, "desc": "%s  Now: %s" % [bd.desc, bd.perk], "fn": func():
			t.belief = bid
			t.heritage["spiritual"] += 10.0
			_milestone("The tribe embraced %s" % bd.name, "event")
			_historic("Your people embrace %s" % bd.name, bd.perk)})
	return {"title": "The First Beliefs", "text": "Around the fire, the elders speak of what lies beyond the world we see. What will your people believe? (This belief becomes the root of your religion in the settled age.)", "choices": choices, "silent": true}


func _next_historic() -> void:
	if historic_queue.is_empty() or ui_top == null:
		historic_busy = false
		return
	historic_busy = true
	var item: Array = historic_queue.pop_front()
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.05, 0.94)
	sb.border_color = Color(1.0, 0.82, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 14
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 14
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_top = 120
	panel.offset_left = -440
	panel.offset_right = 80
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	var head := Label.new()
	head.text = "A HISTORIC MOMENT  ·  " + GameData.year_text(item[2])
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38))
	vb.add_child(head)
	var title := Label.new()
	title.text = item[0]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	vb.add_child(title)
	if item[1] != "":
		var d := Label.new()
		d.text = item[1]
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 15)
		d.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
		vb.add_child(d)
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.9, 0.9)
	ui_top.add_child(panel)
	panel.pivot_offset = Vector2(260, 50)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.35)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(3.2 if historic_queue.is_empty() else 1.6)
	tw.chain().tween_property(panel, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(func():
		panel.queue_free()
		_next_historic())


## Achievements that follow from the state of the game.
func _check_achievements() -> void:
	var t := player
	var explored := 0
	for h in tiles:
		if tiles[h].explored:
			explored += 1
	if explored >= 100:
		_unlock("explorer")
	if explored >= 250:
		_unlock("wanderer")
	var herds := 0
	for b in t.bands:
		herds += b.herds
	if herds >= 10:
		_unlock("herd")
	if t.camp_structures.size() > 1 or t.flags.get("built", false):
		_unlock("builder")
	if t.camp_tiers.values().filter(func(v): return v >= 2).size() >= 5:
		_unlock("master_builder")
	if t.paleo_known() >= 1:
		_unlock("toolmaker")
	if t.paleo_known() == GameData.PALEO_TECHS.size():
		_unlock("inventor")
	for k in GameData.HERITAGE_ORDER:
		if t.lv(k) >= 3:
			_unlock("heritage3")
		if t.lv(k) >= 4:
			_unlock("heritage4")
	if _morale_tier(t) == 4:
		_unlock("inspired")
	var friends := 0
	for m in minors:
		if m.met and m.attitude() == "Friendly":
			friends += 1
	if friends >= 2:
		_unlock("neighbours")
	# population milestones
	var pop := t.population()
	for n in [8, 10, 15]:
		if pop >= n and not t.flags.has("pop%d" % n):
			t.flags["pop%d" % n] = true
			_milestone("The tribe numbers %d people" % n, "people")


func _build_timeline_screen() -> void:
	tl_layer = CanvasLayer.new()
	tl_layer.layer = 17
	tl_layer.visible = false
	add_child(tl_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.05, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	tl_layer.add_child(bg)
	var margin := MarginContainer.new()
	margin.theme = _make_theme()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 52)
	tl_layer.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)
	var tabs2 := TabContainer.new()
	tabs2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tabs2)
	# Timeline tab
	var tbox := VBoxContainer.new()
	tbox.name = "Timeline"
	tabs2.add_child(tbox)
	tl_view = Control.new()
	tl_view.custom_minimum_size = Vector2(0, 230)
	tl_view.mouse_filter = Control.MOUSE_FILTER_PASS
	tl_view.draw.connect(_draw_timeline)
	tbox.add_child(tl_view)
	tl_list = RichTextLabel.new()
	tl_list.bbcode_enabled = true
	tl_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tl_list.add_theme_font_size_override("normal_font_size", 15)
	tl_list.add_theme_font_size_override("bold_font_size", 15)
	tbox.add_child(tl_list)
	# Fame tab
	var ssc := ScrollContainer.new()
	ssc.name = "Fame"
	ssc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs2.add_child(ssc)
	stars_box = VBoxContainer.new()
	stars_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ssc.add_child(stars_box)
	# Achievements tab
	var asc := ScrollContainer.new()
	asc.name = "Achievements"
	asc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs2.add_child(asc)
	tl_ach = VBoxContainer.new()
	tl_ach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	asc.add_child(tl_ach)
	var back := Button.new()
	back.text = "Back to map [L / Esc]"
	back.custom_minimum_size = Vector2(0, 40)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_toggle_timeline)
	vb.add_child(back)


func _toggle_timeline() -> void:
	tl_open = not tl_open
	tl_layer.visible = tl_open
	if not tl_open and summary_layer:
		summary_layer.visible = true
	if tl_open:
		_refresh_timeline()


func _refresh_timeline() -> void:
	var s := ""
	var last := -1
	for e in timeline:
		var col: Color = GameData.TIMELINE_COLORS.get(e.cat, Color.WHITE)
		if e.turn != last:
			s += "\n[color=#c9a35a][b]%s[/b][/color]  [color=#777](turn %d)[/color]\n" % [GameData.year_text(e.turn), e.turn]
			last = e.turn
		s += "   [color=#%s]●[/color] %s\n" % [col.to_html(false), e.text]
	tl_list.text = s
	tl_view.queue_redraw()
	_clear(stars_box)
	var p := player
	stars_box.add_child(_small_label("%s · %d technologies · %d Fame" % [GameData.AGES[p.age].name, p.known_count(), p.fame], 18, Color(1.0, 0.9, 0.5)))
	stars_box.add_child(_small_label("Fame comes from technologies (%d each), new ages (%d), wonders (%d) and founding a city (%d)." % [GameData.FAME_PER_TECH, GameData.FAME_AGE, GameData.FAME_WONDER, GameData.FAME_CITY], 13, Color(0.72, 0.68, 0.6)))
	stars_box.add_child(HSeparator.new())
	stars_box.add_child(_small_label("Fame ranking", 16, Color(1.0, 0.9, 0.5)))
	var ranked: Array = tribes.filter(func(x): return not x.minor)
	ranked.sort_custom(func(a, b): return a.fame > b.fame)
	var rank := 1
	for t in ranked:
		var ws: String = ", ".join(t.wonders.map(func(w): return GameData.WONDERS[w].name))
		stars_box.add_child(_small_label("%d. %s — %d Fame, %s, %d technologies%s" % [rank, t.tribe_name + (" (you)" if t == p else ""), t.fame, GameData.AGES[t.age].name, t.known_count(), " · " + ws if ws != "" else ""], 14, t.color.lightened(0.35)))
		rank += 1
	_clear(tl_ach)
	var n := 0
	for id in GameData.ACHIEVEMENT_ORDER:
		if achieved_ever.has(id):
			n += 1
	tl_ach.add_child(_small_label("%d of %d achievements unlocked (saved between games)" % [n, GameData.ACHIEVEMENT_ORDER.size()], 16, Color(1.0, 0.9, 0.5)))
	for id in GameData.ACHIEVEMENT_ORDER:
		var a: Dictionary = GameData.ACHIEVEMENTS[id]
		var row := HBoxContainer.new()
		var star := _small_label("★" if achieved_ever.has(id) else "☆", 22, Color(1.0, 0.85, 0.3) if achieved_ever.has(id) else Color(0.4, 0.38, 0.35))
		star.autowrap_mode = TextServer.AUTOWRAP_OFF
		star.custom_minimum_size = Vector2(32, 0)
		row.add_child(star)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var got := achieved_ever.has(id)
		info.add_child(_small_label(a.name + ("   — this game" if achieved.has(id) else ""), 15, Color(1.0, 0.92, 0.7) if got else Color(0.6, 0.57, 0.52)))
		info.add_child(_small_label(a.desc, 12, Color(0.72, 0.68, 0.6)))
		row.add_child(info)
		tl_ach.add_child(row)


## A horizontal time axis from the first year to now, with a marker per milestone.
func _draw_timeline() -> void:
	var ci := tl_view
	var sz := ci.size
	var x0 := 40.0
	var x1 := sz.x - 40.0
	var y := sz.y * 0.5
	var last_turn := maxi(turn, 2)
	ci.draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.78, 0.62, 0.35), 3.0)
	# year ticks
	var step := maxi(1, int(ceil(last_turn / 10.0)))
	for tt in range(1, last_turn + 1, step):
		var x := x0 + (x1 - x0) * (tt - 1) / float(last_turn - 1)
		ci.draw_line(Vector2(x, y - 6), Vector2(x, y + 6), Color(0.78, 0.62, 0.35), 2.0)
		var lbl := GameData.year_text(tt)
		var w := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		ci.draw_string(font, Vector2(x - w / 2.0, y + 22), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.65, 0.55))
	# markers: stack those on the same turn
	var per_turn := {}
	var flip := false
	for e in timeline:
		var x: float = x0 + (x1 - x0) * (e.turn - 1) / float(last_turn - 1)
		var k: int = per_turn.get(e.turn, 0)
		per_turn[e.turn] = k + 1
		var col: Color = GameData.TIMELINE_COLORS.get(e.cat, Color.WHITE)
		var up: bool = e.turn % 2 == 0
		var my: float = y + (-30.0 - k * 14.0 if up else 40.0 + k * 14.0)
		if k < 6:
			ci.draw_line(Vector2(x, y), Vector2(x, my), Color(col, 0.35), 1.0)
			ci.draw_circle(Vector2(x, my), 5.0 if e.cat != "achievement" else 6.5, col)
			if e.cat in ["city", "achievement", "start"]:
				ci.draw_arc(Vector2(x, my), 8.0, 0, TAU, 16, Color(col, 0.7), 1.5)
	# now marker
	ci.draw_circle(Vector2(x1, y), 7.0, Color(1, 1, 1))
	var now := "Now: " + GameData.year_text(turn)
	ci.draw_string(font, Vector2(x1 - font.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, y - 14), now, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
