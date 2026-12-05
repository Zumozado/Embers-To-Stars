extends "res://scripts/main_units.gd"
## The Clan's camp: making and breaking camp, equipment, build queue, upkeep and the turn economy.

# ---------------------------------------------------------------- camps

## Why a band can't make camp here ("" = allowed). One camp per tribe in the nomad age,
## and no camp inside (or overlapping) the land of another camp.
func _camp_block(b: Band) -> String:
	if b.camped:
		return "Already camped."
	if b.kind != "band" or b.training > 0:
		return "Only a band can make camp."
	if not b.hearth:
		return "Only the Clan can make camp — one camp per tribe in the nomad age."
	return _camp_spot_block(b.pos, b)


## Whether the Clan can choose a camp site at all (Make Camp opens the picker even when this hex is taken).
func _camp_pick_block(b: Band) -> String:
	if b == null:
		return "No band selected."
	if b.camped:
		return "Already camped."
	if b.kind != "band" or b.training > 0:
		return "Only a band can make camp."
	if not b.hearth:
		return "Only the Clan can make camp — one camp per tribe in the nomad age."
	return ""


## Make Camp / Found Settlement pressed: open the site picker (suggestions over the whole visible map),
## or act where the Clan stands when the same picker is already open.
func _start_camp_pick(b: Band, kind := "camp") -> void:
	var why := _camp_pick_block(b) if kind == "camp" else ("" if b != null and b.hearth else "Only the Clan can found the settlement.")
	if why != "":
		_log(why)
		return
	if camp_pick and pick_kind == kind:
		_pick_camp_site(b, b.pos)
		return
	camp_pick = true
	pick_kind = kind
	pick_band = b
	var scan := _settle_scan(b.tribe, kind, b)
	pick_ratings = scan.ratings
	camp_sugs = scan.picks
	_show_camp_suggestions()
	_toast("Choose where to %s — the good sites are marked (C/F = here, right-click/Esc = cancel)" % ("camp" if kind == "camp" else "found the settlement"))
	_update_tile_info()
	queue_redraw()


func _cancel_camp_pick() -> void:
	camp_pick = false
	_hide_camp_suggestions()
	_update_tile_info()
	queue_redraw()


## The player picked a camp site: camp now if the Clan stands there, otherwise walk there and camp on arrival.
func _pick_camp_site(b: Band, h: Vector2i) -> void:
	var why := _camp_spot_block(h, b)
	if not tiles[h].explored or not _passable(h):
		why = "the Clan can only camp on explored land"
	if why != "":
		_log("[color=#f99]No camp there: %s[/color]" % why)
		return
	if pick_kind == "settlement" and not _can_found(h, b.tribe):
		_log("[color=#f99]Too close to another settlement for the village.[/color]")
		return
	if h == b.pos:
		if pick_kind == "settlement":
			var fwhy := _can_found_now(b)
			if fwhy != "":
				if not b.camped and fwhy.begins_with("Make camp"):
					camp_pick = false
					_hide_camp_suggestions()
					_make_camp(b)
					_log("The Clan camps here; the village can be founded after %d turns camped." % FOUND_CAMP_TURNS)
					_refresh()
				else:
					_log("[color=#f99]%s[/color]" % fwhy)
				return
			camp_pick = false
			_hide_camp_suggestions()
			_found_city(player, b)
			_refresh()
			return
		camp_pick = false
		_hide_camp_suggestions()
		_make_camp(b)
		_refresh()
		return
	if b.camped:
		_break_camp(b)
	var path := _find_path(b, h)
	if path.is_empty():
		_log("The Clan can't reach that hex.")
		return
	camp_pick = false
	_hide_camp_suggestions()
	_clear_orders(b)
	var start := b.pos
	b.camp_at = h
	b.path = path
	_advance(b)
	for w in b.tribe.bands:  # escorts on the Clan's hex follow, as with an ordinary move
		if w != b and w.kind == "warrior" and w.pos == start and w.path.is_empty() and w.mp > 0 and not w.camped and w.training == 0:
			w.path = path.duplicate()
			_advance(w)
	if b.camp_at == h and not b.camped and b.tribe == player:
		_log("The Clan walks to the new %s and makes camp when it arrives.%s" % ["camp site" if pick_kind == "camp" else "settlement site", "" if pick_kind == "camp" else " After %d turns camped there it can found the settlement." % FOUND_CAMP_TURNS])
	_refresh()


## The Clan reached the site it was sent to: make camp (unless the land was taken meanwhile).
func _arrive_camp(b: Band) -> void:
	b.camp_at = Vector2i(-9999, -9999)
	var why := _camp_spot_block(b.pos, b)
	if why != "":
		if b.tribe == player:
			_log("[color=#f99]The Clan reached the site but can't camp: %s[/color]" % why)
		return
	_make_camp(b)
	if b.tribe == player:
		_log("[color=#ffd27a]The Clan reached the site and made camp.[/color]")


## Settling advice (decided 4 Dec, Civ style): one rating for camp sites (kind "camp": the 7 hexes a camp
## works, judged by what the Clan gets now) and settlement sites (kind "settlement": the 19 hexes of a village, judged by
## preliminary settled yields). Categories: food, production, science, faith, defence, fresh water, harbour,
## nearness to others. Only explored hexes count. Returns the values, pros and cons in words, raw score and 0-5 stars.
func _settle_rating(t: Tribe, h: Vector2i, kind: String, b: Band = null) -> Dictionary:
	var r := {"hex": h, "kind": kind, "food": 0.0, "production": 0.0, "science": 0.0, "faith": 0.0, "defence": 0,
		"water": "", "harbour": false, "near": 99, "pros": [], "cons": [], "raw": 0.0, "stars": 0, "surplus": 0.0, "slots": 0, "turns": 0}
	var center: Dictionary = tiles[h]
	var mountain_adj := false
	var lake_adj := false
	for n in Hex.neighbors(h):
		if not tiles.has(n):
			continue
		if tiles[n].terrain == "mountain":
			mountain_adj = true
		elif tiles[n].terrain == "water":
			if tiles[n].get("lake", false):
				lake_adj = true
			else:
				r.harbour = true
	if center.river:
		r.water = "River"
	elif lake_adj:
		r.water = "Lake"
	if center.terrain == "hills":
		r.defence += 2
		r.pros.append("On a hill: +defence")
	if mountain_adj:
		r.defence += 1
		r.pros.append("Mountains guard a flank")
	if center.river:
		r.defence += 1
	for o in tribes:
		if o == t:
			continue
		for ob in o.bands:
			if ob.hearth:
				r.near = mini(r.near, Hex.distance(ob.pos, h))
	for c in cities:
		r.near = mini(r.near, Hex.distance(c.pos, h))
	var names := {}
	if kind == "settlement":
		for a in _village_area(h):
			var td: Dictionary = tiles[a]
			if not td.explored:
				continue
			var y: Dictionary = GameData.SITE_YIELDS.get(td.terrain, {})
			if td.terrain == "water" and Hex.distance(a, h) > 1:
				y = {}
			for k in y:
				r[k] += y[k]
			if td.river:
				r.food += 0.5
			var id: String = td.get("res", "")
			if id != "" and _res_known(t, id):
				var city: Dictionary = GameData.RESOURCES[id].get("city", {})
				for k in city:
					if r.has(k) and k in GameData.SITE_CATS:
						r[k] += city[k]
				names[GameData.RESOURCES[id].name] = names.get(GameData.RESOURCES[id].name, 0) + 1
			if td.poi != "":
				if GameData.NATURAL_WONDERS.has(td.poi):
					for k in GameData.SITE_WONDER:
						r[k] += GameData.SITE_WONDER[k]
					r.pros.append(GameData.NATURAL_WONDERS[td.poi].name)
				elif GameData.SITE_POI.has(td.poi):
					for k in GameData.SITE_POI[td.poi]:
						r[k] += GameData.SITE_POI[td.poi][k]
					r.pros.append(GameData.POI[td.poi].name)
		if r.water != "":
			r.pros.push_front("Fresh water (%s): more food and growth" % r.water.to_lower())
		else:
			r.cons.append("No fresh water")
		if r.harbour:
			r.pros.append("Coast: a harbour later")
	else:
		var cp := _camp_site_preview(b, h)
		r.food = cp.food
		r.surplus = cp.food - b.population
		r.slots = cp.slots
		for a in _camp_area(h):
			var td: Dictionary = tiles[a]
			var id: String = td.get("res", "")
			if id != "" and _res_known(t, id):
				var rd: Dictionary = GameData.RESOURCES[id]
				if rd.get("mat", "") != "":
					r.production += float(rd.get("amount", 1))
				names[rd.name] = names.get(rd.name, 0) + 1
			if td.poi != "" and td.explored:
				var pd: Dictionary = GameData.NATURAL_WONDERS.get(td.poi, GameData.POI.get(td.poi, {}))
				if pd.get("camp_heritage", "") == "spiritual":
					r.faith += pd.camp_amount
				if not pd.is_empty():
					r.pros.append(pd.name)
		var lag := _next_to_learn(t)
		var tl := []
		for id in cp.teach:
			if not t.knows(id):
				var w: float = cp.teach[id] * (1.5 if id == lag else 1.0)
				r.science += w
				tl.append([w, id, cp.teach[id]])
		tl.sort_custom(func(x, y): return x[0] > y[0])
		for i in mini(2, tl.size()):
			r.pros.push_front("Teaches %s +%.1f%s" % [GameData.TECHS[tl[i][1]].name, tl[i][2], " (furthest behind)" if tl[i][1] == lag else ""])
		if r.water == "River":
			r.pros.append("River: fish and fresh water")
		r.turns = int(ceil(Hex.distance(b.pos, h) / float(maxi(1, b.max_mp())))) if h != b.pos else 0
	for n in names:
		r.pros.append(n + (" ×%d" % names[n] if names[n] > 1 else ""))
	if r.near < 5:
		r.cons.append("Other peoples close by")
	if kind == "settlement":
		r.raw = r.food * 0.25 + r.production * 0.3 + r.science * 0.6 + r.faith * 0.4 + r.defence * 0.6 + (2.0 if r.water != "" else 0.0) + (1.0 if r.harbour else 0.0) - (2.0 if r.near < 5 else 0.0)
		r.stars = clampi(int(round((r.raw - SITE_STAR_BASE) / SITE_STAR_STEP)), 0, 5)
	else:
		r.raw = r.surplus + r.slots * 0.1 + r.production * 0.6 + r.science * 1.0 + r.faith * 0.8 + r.defence * 0.3 + (0.6 if r.water != "" else 0.0) - r.turns * 0.5 - (1.0 if r.near < 4 else 0.0)
		r.stars = clampi(int(round((r.raw - CAMP_STAR_BASE) / CAMP_STAR_STEP)), 0, 5)
	return r


## Whether hex h can be suggested: explored open land where a camp (or the village) may stand.
func _settle_valid(t: Tribe, h: Vector2i, kind: String, b: Band) -> bool:
	if not tiles[h].explored or not _passable(h):
		return false
	if _camp_spot_block(h, b) != "":
		return false
	if kind == "settlement" and not _can_found(h, t):
		return false
	return h == b.pos or _animal_at(h) < 0


## Rate every valid hex on the visible map and pick the good ones (3+ stars) as suggestions: the best first,
## none closer than 2 (camps) or 3 (villages) hexes to a better one. Returns {"ratings": {hex: rating}, "picks": [rating]}.
func _settle_scan(t: Tribe, kind: String, b: Band) -> Dictionary:
	var ratings := {}
	var all := []
	for h in tiles:
		if _settle_valid(t, h, kind, b):
			var r := _settle_rating(t, h, kind, b)
			ratings[h] = r
			all.append(r)
	all.sort_custom(func(x, y): return x.raw > y.raw)
	var gap := 2 if kind == "camp" else 3
	var picks := []
	for r in all:
		if r.stars < 3 or picks.size() >= 12:
			break
		var ok := true
		for p in picks:
			if Hex.distance(p.hex, r.hex) < gap:
				ok = false
				break
		if ok:
			picks.append(r)
	return {"ratings": ratings, "picks": picks}


## What a camp on hex h would give the Clan now: food per turn with its people on the land, worker places,
## materials from resources and what it teaches.
func _camp_site_preview(b: Band, h: Vector2i) -> Dictionary:
	var keep := b.pos
	b.pos = h
	var plan := _land_plan(b, b.population)
	b.pos = keep
	var food := 0.0
	var workers := 0
	for x in plan:
		for w in plan[x]:
			food += w[2]
			workers += 1
	var mats := []
	for x in _camp_area(h):
		var r: String = tiles[x].get("res", "")
		if r != "" and _res_known(b.tribe, r) and GameData.RESOURCES[r].get("mat", "") != "":
			var nm: String = GameData.MATERIALS[GameData.RESOURCES[r].mat].name
			if not mats.has(nm):
				mats.append(nm)
	return {"food": food, "workers": workers, "slots": _land_slots(h), "mats": mats, "teach": _camp_teaches(b.tribe, h, b.herds)}


func _camp_spot_block(pos: Vector2i, b: Band) -> String:
	var claim := _territory_owner(pos)
	if claim != null and (b == null or claim != b.tribe):
		return "This is the land of the %s." % claim.tribe_name
	for o in _all_bands():
		if o != b and o.camped and Hex.distance(o.pos, pos) < CAMP_MIN_DIST:
			if b != null and o.tribe == b.tribe:
				return "Too close to your own camp."
			return "Too close to the %s camp — its land is taken." % o.tribe.tribe_name
	return ""


func _make_camp(b: Band) -> void:
	b.camp_at = Vector2i(-9999, -9999)
	b.camped = true
	b.path.clear()
	b.mp = 0
	if b.hearth:
		var t: Tribe = b.tribe
		t.camp_turns = 0
		t.camp_structures = {"fire_pit": 0}
		t.camp_tiers = {}
		t.locked_land.clear()
		for id in t.packed:
			t.camp_structures[id] = 0
			t.camp_tiers[id] = t.packed_tiers.get(id, 1)
		if not t.packed.is_empty() and t == player:
			_log("The Clan is set up. Equipment unpacked: %s." % ", ".join(t.packed.map(func(i): return GameData.STRUCTURES[i].name)))
		t.packed.clear()
		_auto_assign(t)


func _break_camp(b: Band) -> void:
	var t: Tribe = b.tribe
	if b.hearth:
		var gear := _equipment_count(t)
		var refund := {}
		for id in t.camp_structures:
			var sd: Dictionary = GameData.STRUCTURES[id]
			if sd.portable:
				t.packed.append(id)
				t.packed_tiers[id] = t.tier(id)
			else:
				for m in sd.cost:
					var back: int = sd.cost[m] / 2
					t.materials[m] += back
					refund[m] = refund.get(m, 0) + back
		for q in t.build_queue:  # what was being built: all materials back
			for m in q.cost:
				t.materials[m] += q.cost[m]
				refund[m] = refund.get(m, 0) + q.cost[m]
		t.build_queue = []
		t.builders = 0
		t.camp_structures = {}
		t.camp_tiers = {}
		t.camp_turns = 0
		# a camp with a lot of gear takes a turn to pack (none with a Travois)
		var steps := (1 if gear >= 4 else 0) - (1 if t.packed.has("travois") else 0)
		_tech_gain_map(t, GameData.TECH_BREAK_CAMP, "Moving on")
		b.camped = false
		if steps <= 0:
			b.mp = b.mp / 2
		else:
			b.mp = 0
			b.packing = steps - 1
		var msg := "The Clan is packed up."
		if not refund.is_empty():
			msg += " Materials back for unfinished building: %s." % ", ".join(refund.keys().map(func(m): return "%d %s" % [refund[m], GameData.MATERIALS[m].name]))
		if steps > 0:
			msg += " Packing takes %d turn%s." % [steps, "" if steps == 1 else "s"]
		if t == player:
			_log(msg)
	else:
		b.camped = false
		b.mp = b.mp / 2


## Equipment set up in the camp, not counting the fire pit.
func _equipment_count(t: Tribe) -> int:
	return t.camp_structures.keys().filter(func(id): return id != "fire_pit").size()


func _struct_workers(t: Tribe) -> int:
	var n := t.wonder_workers + t.builders
	for id in t.camp_structures:
		n += t.camp_structures[id]
	return n


func _workers_at(t: Tribe, id: String) -> int:
	return t.camp_structures.get(id, 0)


## Land slots: each hex around the camp feeds up to 2 workers; depleted land feeds fewer.
func _land_slots(pos: Vector2i) -> int:
	var n := 0
	for h in _camp_area(pos):
		n += _hex_slots(h)
	return n


## A camp at pos touches water: a river in its area, or its area borders a lake or the sea.
func _by_water(pos: Vector2i) -> bool:
	if _near_river(pos):
		return true
	for h in _camp_area(pos):
		if _coastal(h):
			return true
	return false


func _near_river(pos: Vector2i) -> bool:
	for h in _camp_area(pos):
		if tiles[h].river:
			return true
	return false


## Place people in structures according to the strategy focus. Fixed until the focus changes
## or you move people yourself; new people go to the land.
func _auto_assign(t: Tribe) -> void:
	var h := t.hearth()
	if h == null or not h.camped or t.custom_workers:
		return
	for id in t.camp_structures:
		t.camp_structures[id] = 0
	var free := h.population
	var reserve := int(ceil(h.population * 0.5))
	t.wonder_workers = 0
	t.builders = 0
	# builders first while something is being built: up to 2, never below the land reserve
	if not t.build_queue.is_empty():
		while t.builders < 2 and free > reserve:
			t.builders += 1
			free -= 1
	if not t.wonder.is_empty() and t.focus in ["craft", "faith"]:
		while t.wonder_workers < 3 and free > reserve:
			t.wonder_workers += 1
			free -= 1
	for pass_i in 2:
		for id in GameData.STRUCTURE_ORDER:
			if not t.camp_structures.has(id):
				continue
			var sd: Dictionary = GameData.STRUCTURES[id]
			if t.slots(id) == 0:
				continue
			if pass_i == 0 and sd.focus != t.focus:
				continue
			if id == "nets" and not _by_water(h.pos):
				continue
			var limit := reserve if pass_i == 0 else _land_slots(h.pos)
			while t.camp_structures[id] < t.slots(id) and free > limit:
				t.camp_structures[id] += 1
				free -= 1


## Keep structure workers within the band's size.
func _fix_workers(t: Tribe) -> void:
	var h := t.hearth()
	if h == null or not h.camped:
		return
	var order: Array = GameData.STRUCTURE_ORDER.duplicate()
	order.reverse()
	while _struct_workers(t) > h.population and t.builders > 0:
		t.builders -= 1
	while _struct_workers(t) > h.population and t.wonder_workers > 0:
		t.wonder_workers -= 1
	while _struct_workers(t) > h.population:
		for id in order:
			if t.camp_structures.get(id, 0) > 0:
				t.camp_structures[id] -= 1
				break


func _change_workers(id: String, delta: int) -> void:
	var t := player
	var h := t.hearth()
	if id == "wonder":
		if h == null or not h.camped or t.wonder.is_empty():
			return
		if delta > 0 and (t.wonder_workers >= 3 or _struct_workers(t) >= h.population):
			return
		if delta < 0 and t.wonder_workers <= 0:
			return
		t.wonder_workers += delta
		t.custom_workers = true
		_refresh()
		return
	if h == null or not h.camped or not t.camp_structures.has(id):
		return
	var sd: Dictionary = GameData.STRUCTURES[id]
	var cur: int = t.camp_structures[id]
	if delta > 0 and (cur >= t.slots(id) or _struct_workers(t) >= h.population):
		return
	if delta < 0 and cur <= 0:
		return
	t.camp_structures[id] = cur + delta
	t.custom_workers = true
	_refresh()


func _set_focus(f: String) -> void:
	player.focus = f
	player.custom_workers = false
	_auto_assign(player)
	_refresh()


func _hunter_block(t: Tribe) -> String:
	var h := t.hearth()
	if h == null or not h.camped:
		return "Make camp first."
	if t.hunter_training > 0:
		return "A Hunter is already training (%d turn%s left)." % [t.hunter_training, "" if t.hunter_training == 1 else "s"]
	if h.population < 2:
		return "The Clan needs at least 2 people."
	if not _afford(t, HUNTER_COST):
		return "Needs %s." % _cost_text(HUNTER_COST)
	return ""


func _train_hunter() -> void:
	var t := player
	if _hunter_block(t) != "":
		return
	for m in HUNTER_COST:
		t.materials[m] -= HUNTER_COST[m]
	t.hunter_training = HUNTER_TURNS
	_log("A Hunter starts training in the camp (%d turns)." % HUNTER_TURNS)
	_refresh()


## Each camped turn the training goes on; when done, one person leaves the Clan as a Hunter.
func _hunter_training_turn(t: Tribe) -> void:
	var h := t.hearth()
	if t.hunter_training <= 0 or h == null or not h.camped:
		return
	t.hunter_training -= 1
	if t.hunter_training > 0:
		return
	if h.population < 2:
		_log("No one could be spared to become a Hunter.")
		return
	var spot := h.pos
	if _stack_size(h.pos, t) >= _stack_limit_at(h.pos, t):
		spot = Vector2i(-9999, -9999)
		for n in Hex.neighbors(h.pos):
			if _passable(n) and not _occupied(n):
				spot = n
				break
	if spot.x == -9999:
		t.hunter_training = 1  # no room around the camp yet: try again next turn
		return
	h.population -= 1
	var nb := Band.new(t, spot, 1)
	nb.vis = Hex.to_pixel(spot)
	t.bands.append(nb)
	_auto_assign(t)
	_on_enter(nb)
	if t == player:
		_log("[color=#9cf]A new Hunter is ready at the camp.[/color]")
		_float_text(nb.vis, "Hunter ready", Color(0.6, 0.85, 1.0))


func _structure_reqs(t: Tribe, id: String) -> Array:
	var r: Dictionary = GameData.STRUCTURE_REQS.get(id, {})
	var out: Array = []
	if r.has("tech"):
		out.append(["Knowledge: %s" % GameData.TECHS[r.tech].name, t.knows(r.tech)])
	for k in r.get("heritage", {}):
		out.append(["%s level %d" % [GameData.HERITAGE[k].name, r.heritage[k]], t.lv(k) >= r.heritage[k]])
	return out


## Rivals build the cheapest structure they have unlocked and can afford (about every other turn in camp).
func _ai_build(t: Tribe) -> void:
	if not t.build_queue.is_empty() or rng.randf() > 0.5:
		return
	var best := ""
	var best_c := INF
	for id in GameData.STRUCTURES:
		if t.camp_structures.has(id) or _queued(t, id) or not _structure_unlocked(t, id):
			continue
		var sc := _structure_cost(t, id)
		if not _afford(t, sc):
			continue
		var c := 0.0
		for m in sc:
			c += sc[m]
		if c < best_c:
			best_c = c
			best = id
	if best == "":
		return
	_enqueue(t, best, 0, _structure_cost(t, best))  # takes turns, like the player's


func _structure_unlocked(t: Tribe, id: String) -> bool:
	return _structure_reqs(t, id).all(func(x): return x[1])


## Put a new structure in the camp's build queue. The materials are paid now; the work takes
## turns (see _build_turn). Cancelling gives the materials back.
func _build_structure(id: String) -> void:
	var t := player
	var h := t.hearth()
	if h == null or not h.camped or t.camp_structures.has(id) or _queued(t, id) or not _structure_unlocked(t, id):
		return
	var cost := _structure_cost(t, id)  # (half price if built at an earlier camp)
	if not _afford(t, cost):
		return
	_enqueue(t, id, 0, cost)
	_log("Started building %s (%d turns)." % [GameData.STRUCTURES[id].name, _queue_turns(t, t.build_queue.size() - 1)])
	_refresh()


func _build_work(cost: Dictionary) -> float:
	var n := 0.0
	for m in cost:
		n += cost[m]
	return maxf(BUILD_MIN, n)


func _build_rate(t: Tribe) -> float:
	var b := t.builders
	if t.is_ai:
		var h := t.hearth()
		b = 0 if h == null else mini(2, h.population / 4)  # rivals put people on it by themselves
	return BUILD_BASE + BUILD_PER_BUILDER * b


func _queued(t: Tribe, id: String) -> bool:
	return t.build_queue.any(func(q): return q.id == id)


func _enqueue(t: Tribe, id: String, tier: int, cost: Dictionary) -> void:
	for m in cost:
		t.materials[m] -= cost[m]
	t.build_queue.append({"id": id, "tier": tier, "cost": cost.duplicate(), "work": _build_work(cost), "done": 0.0})
	if t == player:
		_auto_assign(t)  # builders are put on it unless the workers are set by hand


## Turns until queue item i is finished (everything before it is built first).
func _queue_turns(t: Tribe, i: int) -> int:
	var left := 0.0
	for k in range(0, mini(i + 1, t.build_queue.size())):
		left += t.build_queue[k].work - t.build_queue[k].done
	return maxi(1, int(ceil(left / maxf(0.1, _build_rate(t)))))


## Work left in the whole queue.
func _queue_left(t: Tribe) -> float:
	var left := 0.0
	for q in t.build_queue:
		left += q.work - q.done
	return left


func _cancel_build(i: int) -> void:
	var t := player
	if i < 0 or i >= t.build_queue.size():
		return
	var q: Dictionary = t.build_queue[i]
	for m in q.cost:
		t.materials[m] += q.cost[m]
	t.build_queue.remove_at(i)
	if t.build_queue.is_empty():
		t.builders = 0
	_log("Stopped building %s: the materials are back in store." % _queue_name(q))
	_auto_assign(t)
	_refresh()


func _set_builders(delta: int) -> void:
	var t := player
	var h := t.hearth()
	if h == null or not h.camped:
		return
	if delta > 0 and (t.builders >= MAX_BUILDERS or t.build_queue.is_empty() or _struct_workers(t) >= h.population):
		return
	if delta < 0 and t.builders <= 0:
		return
	t.builders += delta
	t.custom_workers = true
	_refresh()


## A turn of work on the first item of the queue; finishes it when its work is done.
func _build_turn(t: Tribe) -> void:
	var h := t.hearth()
	if h == null or not h.camped or t.build_queue.is_empty():
		return
	var q: Dictionary = t.build_queue[0]
	q.done += _build_rate(t)
	if q.done < q.work:
		return
	t.build_queue.pop_front()
	if q.tier < 0:
		if not _finish_unit(t, q):
			q.done = q.work  # nobody free or no water: it waits, finished, at the head of the queue
			t.build_queue.push_front(q)
			return
	elif q.tier == 0:
		_finish_structure(t, q.id)
	else:
		_finish_upgrade(t, q.id, q.tier)
	if t.build_queue.is_empty():
		t.builders = 0
	if t == player:
		_auto_assign(t)


## Name of a queue item for lists and the camp banner.
func _queue_name(q: Dictionary) -> String:
	if q.tier < 0:
		return GameData.UNITS[q.id].name
	if q.tier == 0:
		return GameData.STRUCTURES[q.id].name
	return "%s → %s" % [GameData.STRUCTURES[q.id].name, GameData.STRUCTURE_TIERS[q.id][q.tier - 1]]


## Shallow water next to the camp, where a canoe can be launched (none = Vector2i(-9999, -9999)).
func _launch_spot(h: Band) -> Vector2i:
	for c in [h.pos] + Hex.neighbors(h.pos):
		for n in Hex.neighbors(c):
			if tiles.has(n) and tiles[n].terrain == "water" and not tiles[n].get("deep", false) and not _occupied(n):
				return n
	return Vector2i(-9999, -9999)


## Why a canoe can't be ordered now ("" = it can).
func _canoe_block(t: Tribe) -> String:
	var h := t.hearth()
	if t.lv("riverfolk") < 4:
		return "Needs Riverfolk level 4."
	if h == null or not h.camped:
		return "Needs a camp."
	if _launch_spot(h).x == -9999:
		return "The camp must be by a lake or the coast."
	if h.population < 2:
		return "Needs 2 people: one paddles away, one stays."
	if _queued(t, "canoe"):
		return "Already being built."
	if not _afford(t, GameData.UNITS.canoe.cost):
		return "Not enough materials."
	return ""


func _build_canoe() -> void:
	if _canoe_block(player) != "":
		return
	_enqueue(player, "canoe", -1, GameData.UNITS.canoe.cost)
	_log("Started building a canoe (%d turns)." % _queue_turns(player, player.build_queue.size() - 1))
	_refresh()


## Why a Leader can't be trained now ("" = it can).
func _leader_block(t: Tribe) -> String:
	var h := t.hearth()
	if h == null or not h.camped:
		return "Needs a camp."
	if h.population < 2:
		return "Needs 2 people: one leads, one stays."
	if _queued(t, "leader"):
		return "A War Chief is already being trained."
	if not _afford(t, GameData.UNITS.leader.cost):
		return "Not enough materials."
	return ""


func _build_leader() -> void:
	if _leader_block(player) != "":
		return
	_enqueue(player, "leader", -1, GameData.UNITS.leader.cost)
	_log("A War Chief starts training in the camp (%d turns)." % _queue_turns(player, player.build_queue.size() - 1))
	_refresh()


## A Leader from the queue is ready: one person from the Clan steps forward at the camp. It takes no slot in the stack.
func _finish_leader(t: Tribe) -> bool:
	var h := t.hearth()
	if h == null or not h.camped or h.population < 2:
		return false
	var spot := h.pos
	if _has_leader_at(spot, t):
		spot = Vector2i(-9999, -9999)
		for n in Hex.neighbors(h.pos):
			if _passable(n) and not _occupied(n):
				spot = n
				break
		if spot.x == -9999:
			return false
	var nb := Band.new(t, spot, 1)
	nb.kind = "leader"
	nb.vis = Hex.to_pixel(spot)
	nb.mp = 0
	h.population -= 1
	t.bands.append(nb)
	_fix_workers(t)
	if t == player:
		_log("[color=#9cf]A %s is ready to lead.[/color] Move it onto a stack of units: it gives them +25%% experience and gains levels and skills with them." % _unit_name(nb))
		_toast("War Chief ready")
		_float_text(nb.vis, "War Chief ready", Color(0.6, 0.9, 1.0))
	return true


## A unit from the queue is ready: one person from the Clan takes it out on the water.
func _finish_unit(t: Tribe, q: Dictionary) -> bool:
	if q.id == "leader":
		return _finish_leader(t)
	var h := t.hearth()
	if h == null or not h.camped or h.population < 2:
		return false
	var spot := _launch_spot(h)
	if spot.x == -9999:
		return false
	var nb := Band.new(t, spot, 1)
	nb.kind = q.id
	nb.vis = Hex.to_pixel(spot)
	nb.mp = 0
	h.population -= 1
	t.bands.append(nb)
	_fix_workers(t)
	if t == player:
		_log("[color=#9cf]A canoe is launched.[/color] It travels coastal water and lakes.")
		_toast("Canoe ready")
		_float_text(nb.vis, "Canoe!", Color(0.6, 0.9, 1.0))
	return true


func _finish_structure(t: Tribe, id: String) -> void:
	var sd: Dictionary = GameData.STRUCTURES[id]
	t.camp_structures[id] = 0
	t.built_before[id] = true
	var hb := t.hearth()
	var at := hb.pos if hb != null else Vector2i(-9999, -9999)
	_tech_gain_map(t, GameData.TECH_BUILD_ANY, "Building", at)
	if GameData.TECH_BUILD.has(id):
		_tech_gain_map(t, GameData.TECH_BUILD[id], "Building", at)
	if t.is_ai:
		t.camp_tiers[id] = 1
		return
	_log("[color=#fd8]Built %s in the Clan's camp.[/color]" % sd.name)
	_milestone("Built %s" % sd.name, "camp")
	t.flags["built"] = true
	t.stats.built += 1
	_toast("Built: %s" % sd.name)
	var h := t.hearth()
	if h:
		_float_text(Hex.to_pixel(h.pos) + Vector2(0, -40), "Built " + sd.name, Color(1.0, 0.85, 0.5))


## What a structure costs this tribe: half price (rounded up) if it was built at an earlier camp.
## Stone Tools lowers each material to 4, a Tool Kit (set up or packed) to 3; the Sumerians' first piece costs 3.
func _structure_cost(t: Tribe, id: String) -> Dictionary:
	var base: Dictionary = GameData.STRUCTURES[id].cost
	var cap := 99
	if t.camp_structures.has("tool_kit") or t.packed.has("tool_kit"):
		cap = 3
	elif t.knows("stone_tools"):
		cap = 4
	if t.civ == "mesopotamia" and t.built_before.is_empty():
		cap = mini(cap, 3)
	var out := {}
	for m in base:
		var c: int = mini(base[m], cap)
		out[m] = int(ceil(c / 2.0)) if t.built_before.has(id) else c
	return out


func _afford(t: Tribe, cost: Dictionary) -> bool:
	for m in cost:
		if t.materials[m] < cost[m]:
			return false
	return true


## Worker places on one hex: up to 2; depleted land feeds fewer, empty land none.
func _hex_slots(h: Vector2i) -> int:
	var tile: Dictionary = tiles[h]
	var food: float = tile.game + tile.plants
	return 0 if food < 0.5 else clampi(int(ceil(food / 3.0)), 1, 2)


## Food a worker gets for a unit of game (hunting) and a unit of plants (gathering) at this camp.
func _land_mults(t: Tribe, b: Band) -> Array:
	var main := b.hearth and t == player
	var craft := 1.15 if t.lv("craft") >= 2 else 1.0
	var hunt_mult := 2.0 * craft * (1.15 if main and t.camp_structures.has("blind") else 1.0)
	var gath_mult := 1.5 * craft * (1.2 if t.lv("agrarian") >= 1 else 1.0) * (1.2 if t.belief == "earth_mother" else 1.0)
	gath_mult *= [1.0, 1.0, 1.2, 0.6][_season()]
	return [hunt_mult, gath_mult]


## Which hexes the land workers work: hexes the player locked come first (in the order they were locked),
## then each worker goes where the next worker gets the most food. A worker hunts or gathers, whichever
## gives more (weighted by the people's habits), and takes up to one unit of game or plants from the hex.
## Returns hex -> Array of [kind ("game"/"plants"), take, food]. Nothing is changed on the map.
func _land_plan(b: Band, workers: int) -> Dictionary:
	var t: Tribe = b.tribe
	var mults := _land_mults(t, b)
	var left := {}   # hex -> [game, plants, free slots]
	for h in _camp_area(b.pos):
		if tiles.has(h) and _passable(h):
			left[h] = [float(tiles[h].game), float(tiles[h].plants), _hex_slots(h)]
	var plan := {}
	var pick := func(h: Vector2i) -> Array:
		var g: float = left[h][0]
		var p: float = left[h][1]
		var hv: float = minf(1.0, g) * mults[0]
		var gv: float = minf(1.0, p) * mults[1]
		if hv * t.bias.hunt >= gv * t.bias.gather and g > 0.0:
			return ["game", minf(1.0, g), hv]
		return ["plants", minf(1.0, p), gv]
	var put := func(h: Vector2i) -> void:
		var w: Array = pick.call(h)
		left[h][0 if w[0] == "game" else 1] -= w[1]
		left[h][2] -= 1
		if not plan.has(h):
			plan[h] = []
		plan[h].append(w)
	var n := workers
	if t == player:
		for h in t.locked_land:
			while n > 0 and left.has(h) and left[h][2] > 0:
				put.call(h)
				n -= 1
	while n > 0:
		var best := Vector2i(-9999, -9999)
		var bv := -1.0
		for h in left:
			if left[h][2] <= 0:
				continue
			var v: float = pick.call(h)[2]
			if v > bv:
				bv = v
				best = h
		if bv < 0.0:
			break
		put.call(best)
		n -= 1
	return plan


## Lock or unlock a hex of the camp's land: locked hexes are worked first.
func _toggle_land_lock(h: Vector2i) -> void:
	var t := player
	if t.locked_land.has(h):
		t.locked_land.erase(h)
	else:
		t.locked_land.append(h)


## Work the land around a camp: people split between herding and the hexes of the land (see _land_plan);
## anyone beyond the land's places is unemployed. Returns the number unemployed.
func _camp_work(b: Band) -> int:
	var t: Tribe = b.tribe
	var main := b.hearth and t == player
	var area := _camp_area(b.pos)
	var workers := b.population - (_struct_workers(t) if main else 0)
	var slots := _land_slots(b.pos)
	var land := mini(workers, slots)
	var unemployed := workers - land
	var herders := mini(land, int(ceil(b.herds / 3.0))) if b.herds > 0 else 0
	var rest := land - herders
	var morale_mult: float = GameData.MORALE_TIERS[_morale_tier(t)].work
	var plan := _land_plan(b, rest)
	var hunters := 0
	var gatherers := 0
	var hfood := 0.0
	var gfood := 0.0
	var htake := 0.0
	var gtake := 0.0
	for h in plan:
		for w in plan[h]:
			tiles[h][w[0]] = maxf(0.0, tiles[h][w[0]] - w[1])
			if w[0] == "game":
				hunters += 1
				htake += w[1]
				hfood += w[2]
			else:
				gatherers += 1
				gtake += w[1]
				gfood += w[2]
	var food := hfood + gfood
	t.heritage["martial"] += htake * 0.8
	t.heritage["agrarian"] += gtake * 0.8
	if herders > 0:
		food += b.herds * 1.2
		t.heritage["pastoral"] += b.herds * 0.6
		var pl := _sum(area, "plants")
		var graze := minf(b.herds * 0.4, pl)
		_deplete(area, "plants", graze, pl)
		if graze >= b.herds * 0.3 and rng.randf() < (0.55 if t.lv("pastoral") >= 3 else 0.35) + (0.15 if t.belief == "totems" else 0.0):
			b.herds += 1
	# Materials from the land around the camp
	var terrains := {}
	for h in area:
		terrains[tiles[h].terrain] = true
		match tiles[h].poi:
			"quarry":
				t.materials["flint"] += 1
			"cave":
				t.materials["ochre"] += 1
	if gatherers > 0 and (terrains.has("grassland") or terrains.has("plains")) and rng.randf() < 0.6:
		t.materials["fiber"] += 1
	if terrains.has("forest") and rng.randf() < 0.6:
		t.materials["wood"] += 1
	if _near_river(b.pos) and rng.randf() < 0.5:
		t.materials["clay"] += 2 if t.civ == "mesopotamia" else 1
	if t.knows("foraging") and _near_river(b.pos):
		food += 2.0
	t.income += food * morale_mult
	t.src["Hunting"] = t.src.get("Hunting", 0.0) + hfood * morale_mult
	t.src["Gathering"] = t.src.get("Gathering", 0.0) + gfood * morale_mult
	if herders > 0:
		t.src["Herding"] = t.src.get("Herding", 0.0) + b.herds * 1.2 * morale_mult
	b.roles = {"hunters": hunters, "gatherers": gatherers, "herders": herders, "unemployed": unemployed, "slots": slots, "food": food * morale_mult}
	return unemployed


## Effects of the Clan's structures and the people working in them.
## Effects of the Clan's structures and the people working in them (stronger at higher tiers).
func _camp_structures_turn(t: Tribe, h: Band, quarrel: bool) -> void:
	t.camp_turns += 1
	var cs := t.camp_structures
	if quarrel:
		return
	if _workers_at(t, "fire_pit") > 0:
		t.heritage[t.top_heritage()] += 1.5 * _workers_at(t, "fire_pit") * t.tier_mult("fire_pit")
	t.materials["flint"] += _workers_at(t, "tool_kit")
	if cs.has("drum"):
		t.heritage["spiritual"] += (1.0 + 3.0 * _workers_at(t, "drum")) * t.tier_mult("drum")
		t.morale += 3.0 * _workers_at(t, "drum")
	var sfood := 0.0
	var water := _by_water(h.pos)
	if cs.has("nets") and water:
		var fish := (2.0 + 3.0 * _workers_at(t, "nets")) * t.tier_mult("nets")
		if t.lv("riverfolk") >= 1:
			fish *= 1.25
		sfood += fish
	if water and t.lv("riverfolk") >= 1:
		sfood += 1.0
	_riverfolk_turn(t, h, water)
	sfood += 3.0 * _workers_at(t, "blind") * t.tier_mult("blind")
	if cs.has("grinding"):
		# Grinding Stones: +1 food per Wild Wheat or Wild Grain in the camp's land, +2 per Grinder
		var grain := 0
		for a in _camp_area(h.pos):
			if (tiles[a].get("res", "") == "wild_wheat" and _res_known(t, "wild_wheat")) or tiles[a].poi == "grain":
				grain += 1
		sfood += (grain + 2.0 * _workers_at(t, "grinding")) * t.tier_mult("grinding")
	t.income += sfood
	t.src["Equipment"] = t.src.get("Equipment", 0.0) + sfood


func _riverfolk_turn(t: Tribe, h: Band, water: bool) -> void:
	var g := 0.0
	if water:
		g += RIVERFOLK_CAMP
	g += RIVERFOLK_FISHER * _workers_at(t, "nets")
	for c in _camp_area(h.pos):
		var r: String = tiles[c].get("res", "")
		if r in ["salmon_run", "shellfish"] and _res_known(t, r):
			g += RIVERFOLK_FISH_RES
	t.heritage["riverfolk"] = t.heritage.get("riverfolk", 0.0) + g


## Upgrade a Clan structure to its next tier.
func _upgrade_block(t: Tribe, id: String) -> String:
	if not t.camp_structures.has(id):
		return "Not built."
	var tr := t.tier(id)
	if tr >= GameData.MAX_CAMP_TIER:
		return "Tier 3 comes with the village."
	if _queued(t, id):
		return "Already in the build queue."
	if id == "fire_pit" and not t.knows(GameData.FIRE_PIT_TIER2_TECH):
		return "Needs %s." % GameData.TECHS[GameData.FIRE_PIT_TIER2_TECH].name
	var hk: String = GameData.TIER2_HERITAGE.get(id, "")
	if hk != "" and t.lv(hk) < 2:
		return "Needs %s level 2." % GameData.HERITAGE[hk].name
	if not _afford(t, _tier_cost(id, tr + 1)):
		return "Not enough materials."
	return ""


func _tier_cost(id: String, tier: int) -> Dictionary:
	var base: Dictionary = GameData.STRUCTURES[id].cost
	var out := {}
	if base.is_empty():
		return {"flint": 5} if tier == 2 else {"wood": 6, "clay": 4}
	for m in base:
		out[m] = 6 if tier == 2 else 8
	if tier == 3 and not out.has("clay"):
		out["clay"] = 4
	return out


func _upgrade_structure(id: String) -> void:
	var t := player
	if _upgrade_block(t, id) != "":
		return
	var nt := t.tier(id) + 1
	_enqueue(t, id, nt, _tier_cost(id, nt))
	_log("Started upgrading %s (%d turns)." % [GameData.STRUCTURES[id].name, _queue_turns(t, t.build_queue.size() - 1)])
	_refresh()


func _finish_upgrade(t: Tribe, id: String, nt: int) -> void:
	if not t.camp_structures.has(id):
		return  # left behind meanwhile
	t.camp_tiers[id] = nt
	_tech_gain_map(t, GameData.TECH_BUILD_ANY, "Building")
	if t.is_ai:
		return
	t.stats.built += 1
	var nm: String = GameData.STRUCTURE_TIERS[id][nt - 1]
	_log("[color=#ff9][b]%s upgraded to %s![/b][/color]" % [GameData.STRUCTURES[id].name, nm])
	_milestone("Upgraded to %s" % nm, "camp")
	_toast("Upgraded: %s (tier %d)" % [nm, nt])
	cv_flash[id] = 1.4


func _defense(b: Band) -> float:
	var d := 0.0
	var t: Tribe = b.tribe
	# every military unit on the same hex fights alongside (a Warrior counts double through its strength)
	for w in t.bands:
		if w != b and not w.hearth and w.pos == b.pos and w.training == 0:
			d += _strength(w)
	d += _strength(b) * _fortify_bonus(b)
	return d


## Defence from fortifying, as a share of the unit's strength: +25 % after 1 turn, +50 % after 2.
func _fortify_bonus(b: Band) -> float:
	if not b.fortified:
		return 0.0
	var bonus := 0.5 if b.fortify_turns >= 2 else (0.25 if b.fortify_turns >= 1 else 0.0)
	if _own_outpost(b.tribe, b.pos):
		bonus += OUTPOST_FORT_BONUS  # dug in on its own outpost
	return bonus


func _can_found(pos: Vector2i, t: Tribe = null) -> bool:
	if not _passable(pos):
		return false
	var own := _territory_owner(pos)
	if own != null and own != t and t != null:
		return false
	for c in cities:
		if Hex.distance(c.pos, pos) < CITY_MIN_DIST:
			return false
	return true


## Free Neolithic technologies from heritage when the village is founded. Returns the names learned free.
func _heritage_techs(t: Tribe) -> Array:
	var top := t.top_heritage()
	var free := []
	for k in GameData.HERITAGE_TECH:
		var id: String = GameData.HERITAGE_TECH[k]
		if k == top or t.lv(k) >= 4:
			_tech_gain(t, id, GameData.TECH_COST, "Heritage")
			free.append(GameData.TECHS[id].name)
		elif t.lv(k) >= 2:
			_tech_gain(t, id, GameData.HERITAGE_TECH_POINTS, "Heritage")
	if t == player and not free.is_empty():
		_log("[color=#ffd27a]Your heritage carries into the village: %s learned.[/color]" % ", ".join(free))
	return free


func _found_city(t: Tribe, b: Band) -> void:
	var lands := _village_area(b.pos)
	var lres := []
	for a in lands:
		if tiles[a].get("res", "") != "":
			lres.append(tiles[a].res)
	cities.append({"pos": b.pos, "owner": t, "pop": b.population if t == player else t.population(),
		"lands": lands, "resources": lres, "site": _settle_rating(t, b.pos, "settlement", b).stars,
		"structures": t.camp_structures.keys(), "tiers": t.camp_tiers.duplicate()})
	t.founded = true
	t.founded_turn = turn
	tiles[b.pos]["outpost"] = -1  # the outpost becomes the village
	_claim_city_land(cities.size() - 1)
	t.age = maxi(t.age, 1)
	_heritage_techs(t)
	if t == player:
		t.bands.erase(b)  # the hearth band becomes the city; other bands stay on the map
		_milestone("The %s established a permanent village" % t.tribe_name, "city")
		t.fame += GameData.FAME_CITY
		_unlock("founder")
		if GameData.year_of(turn) < -10000:
			_unlock("early")
		if tribes.all(func(o): return o == player or o.minor or not o.founded):
			_unlock("first")
		if cfg.difficulty == "legend":
			_unlock("legend")
		game_over = true
		selected = null
		_log("[color=#ff9][b]Your Clan has settled for good: a permanent village![/b][/color]")
		_show_age_popup(1, _show_founding_summary)  # the Neolithic begins, then the summary
	else:
		t.bands.clear()
		t.fame += GameData.FAME_CITY
		_log("[color=#fc8]Rumours spread: %s has settled down in a permanent village.[/color]" % t.tribe_name)
		_milestone("The %s established a permanent village" % t.tribe_name, "rival")
		_historic("The %s settle for good" % t.tribe_name, "A rival people has built a permanent village.")


## Names of the Paleolithic technologies the tribe has not learned yet (all are needed to found the village).
func _paleo_missing(t: Tribe) -> Array:
	return GameData.PALEO_TECHS.filter(func(id): return not t.knows(id)).map(func(id): return GameData.TECHS[id].name)


func _can_found_now(b: Band) -> String:
	if b == null:
		return "No band selected."
	if not b.hearth:
		return "Only the Clan can found the settlement."
	if not b.camped:
		return "Make camp here first."
	if player.population() < FOUND_POP:
		return "Your tribe needs %d people." % FOUND_POP
	var missing := _paleo_missing(player)
	if not missing.is_empty():
		return "Your people must first learn: %s." % ", ".join(missing)
	if player.camp_turns < FOUND_CAMP_TURNS:
		return "The Clan must stay here %d turns first (%d so far)." % [FOUND_CAMP_TURNS, player.camp_turns]
	if not _can_found(b.pos, player):
		return "Too close to another settlement."
	return ""


# ================================================================ turns

func _end_turn() -> void:
	if game_over:
		return
	camp_pick = false
	_hide_camp_suggestions()
	var before := {"food": player.food, "pop": player.population(), "mats": player.materials.duplicate()}
	for t in tribes.duplicate():
		if t.minor:
			_minor_turn(t)
		elif t.is_ai and not t.founded:
			_ai_turn(t)
	_animals_turn()
	for t in tribes:
		if not t.founded and not t.minor:
			_upkeep(t)
			_build_turn(t)
			_tech_heritage_turn(t)
		elif t.minor:
			for mb in t.bands:
				mb.health = minf(100.0, mb.health + 10.0)
	_borders_turn()
	_regen()
	_respawn()
	turn += 1
	for t in tribes:
		if t.flags.get("herd_mp", 0) > 0:
			t.flags["herd_mp"] -= 1
	for b in _all_bands():
		b.mp = b.max_mp()
		b.acted = false
		b.skipped = false
		b.resting = false
		if b.fortified:
			b.fortify_turns += 1
		if b.training > 0:
			b.mp = 0
			b.training -= 1
			if b.training == 0:
				b.kind = b.training_to  # level, experience and abilities carry over
				if b.tribe == player:
					_log("[color=#9cf]Upgraded to %s (level %d).[/color]" % [GameData.UNITS[b.kind].name, b.level])
					if not player.flags.has("first_" + b.kind):
						player.flags["first_" + b.kind] = true
						_milestone("The first %s" % GameData.UNITS[b.kind].name.to_lower(), "people")
					_float_text(b.vis, GameData.UNITS[b.kind].name + "!", Color(0.6, 0.85, 1.0))
		elif b.packing > 0:
			b.mp = 0
			b.packing -= 1
		elif b.outpost_turns > 0:
			if not b.path.is_empty():
				b.outpost_turns = 0  # given a move order: the outpost is abandoned
			else:
				b.mp = 0
				b.outpost_turns -= 1
				if b.outpost_turns == 0:
					_finish_outpost(b)
	var moved := {}
	for b in player.bands.duplicate():
		if b.exploring and b.path.is_empty() and b.training == 0:
			_auto_explore(b)
			moved[b] = true
	for b in player.bands.duplicate():
		if moved.has(b) or b.path.is_empty() or b.camped:
			continue
		var group: Array = player.bands.filter(func(u): return u.pos == b.pos and u.path == b.path and not u.camped)
		for u in group:
			moved[u] = true
		if group.size() > 1:
			_advance_group(group)
		else:
			_advance(b)
	selected = null
	var waiting := _waiting_bands()
	if not waiting.is_empty():
		_select_stack(waiting[0])
	elif not player.bands.is_empty():
		_select_stack(player.bands[0])
	if selected:
		_focus(selected.pos)
	_refresh()
	_turn_summary(before)
	_save_game(GameConfig.SAVE_AUTO)
	_expire_notifs()
	var sd: Dictionary = GameData.SEASONS[_season()]
	_toast("%s begins — %s" % [sd.name, sd.desc])
	if _season() == 3:
		_log("[color=#bdf]Winter begins.[/color] %s" % sd.desc)
	_maybe_event()


func _upkeep(t: Tribe) -> void:
	t.src = {}
	_check_reveals(t)
	if t.income > 0.0:
		t.src["Hunts & finds"] = t.income
	var unemployed := 0
	var any_camp := false
	var quarrel: bool = _morale_tier(t) == 2 and rng.randf() < 0.08
	if quarrel and t == player:
		_log("[color=#f99]Quarrels in the camp: the equipment stands idle this turn.[/color]")
	for b in t.bands:
		var still := b.resting or b.fortified
		var heal := HEAL_REST if still else (HEAL_CAMP if b.camped else HEAL_WALK)
		if t.lv("spiritual") >= 1:
			heal += 5.0
		if not b.camped and t.knows("hide_working"):
			heal += 5.0
		if b.supply_free > 0:
			b.supply_free -= 1
		if not b.hearth and not b.camped:
			var field := _leader_skill(b, "field_camp")
			if field and not _own_land(b.pos, t):
				heal += 10.0  # Leader skill Field Camp
			if not field and _enemy_land(b.pos, t) and heal > 0.0:
				heal *= 0.5  # little rest in another tribe's land
		if _season() == 3 and not b.camped and not t.knows("hide_working"):
			heal -= 3.0 + (HEAL_REST if still else HEAL_WALK)  # the cold: no healing on the move, -3 health
		if b.hearth and b.camped and t == player:
			heal += 5.0 * t.tier_mult("fire_pit")
			if t.camp_structures.has("medicine"):
				heal += (5.0 + 15.0 * _workers_at(t, "medicine")) * t.tier_mult("medicine")
		b.health = minf(100.0, b.health + heal)
		if b.heal_until and b.health >= 100.0:
			b.fortified = false
			b.heal_until = false
			b.fortify_turns = 0
			if t == player:
				_log("[color=#9cf]A %s is fully healed and awaits orders.[/color]" % GameData.UNITS[b.kind].name)
		if b.camped:
			any_camp = true
			unemployed += _camp_work(b)
			if b.hearth:
				_resource_camp_turn(t, b)
				_tech_land_turn(t, b)  # the land around the camp teaches the people
			if b.hearth and t == player:
				_camp_structures_turn(t, b, quarrel)
				_hunter_training_turn(t)
			elif b.hearth and t.is_ai and not t.minor:
				t.camp_turns += 1
				_ai_build(t)
			for h in _camp_area(b.pos):
				var poi: String = tiles[h].poi
				if poi != "" and _poi_def(poi).has("camp_heritage"):
					t.heritage[_poi_def(poi).camp_heritage] += _poi_def(poi).camp_amount
		else:
			# Foraging on the move: only the current hex, and less efficiently.
			var tile: Dictionary = tiles[b.pos]
			var avail: float = tile.game + tile.plants
			var take := minf(b.population * 0.5, avail)
			if avail > 0.0:
				tile.game -= take * tile.game / avail
				tile.plants -= take * tile.plants / avail
			var fmult := 1.2
			t.income += take * fmult
			t.src["Foraging"] = t.src.get("Foraging", 0.0) + take * fmult
		if b.herds > 0:
			t.income += b.herds * 0.3
			t.src["Herds (milk)"] = t.src.get("Herds (milk)", 0.0) + b.herds * 0.3

	if t.is_ai:
		t.income *= diff.ai_food
	var pop := t.population()
	var net := t.income - pop - _leader_upkeep(t)
	t.last_income = t.income
	t.income = 0.0
	t.food += net
	var starving := false
	if t.food < 0.0:
		t.food = 0.0
		starving = true
		var biggest := _biggest_band(t)
		var sheltered: bool = t.wonders.has("mammoth_house") and biggest != null and biggest.hearth and biggest.camped
		if biggest and biggest.population > 1 and not sheltered:
			_lose_people(biggest, 1)
			t.growth = 0.0
			if t == player:
				_log("[color=#f66]Starvation! -1 Population. Find fresh land or game.[/color]")
				_float_text(Hex.to_pixel(biggest.pos), "-1 person (hunger)", Color(1.0, 0.3, 0.3))
	elif net > 0.0 and any_camp and _morale_tier(t) >= 2:
		# New people are only born while the tribe has a camp (and isn't miserable).
		var mult := 1.25 if _morale_tier(t) == 4 else 1.0
		mult *= 1.0 + maxf(0.0, 6.0 - pop) * 0.1  # small clans: +40% at 2 people, fading out by 6
		if t.belief == "earth_mother":
			mult *= 1.2
		if t.wonders.has("mammoth_house"):
			mult *= 1.2
		if t.camp_structures.has("hide_tents"):
			mult *= 1.0 + 0.25 * t.tier_mult("hide_tents")
		if t.lv("spiritual") >= 4:
			mult *= 1.25
		t.growth += net * mult
		if t.growth >= t.growth_needed():
			t.growth = 0.0
			var target := _growth_band(t)
			if target:
				target.population += 1
				if t == player:
					_log("[color=#9cf]Your tribe grows to %d people.[/color]" % t.population())
					_float_text(Hex.to_pixel(target.pos), "+1 person", Color(0.55, 0.85, 1.0))
	t.food = minf(t.food, t.food_cap())
	t.stats.food += maxf(0.0, t.last_income)

	# Morale
	var dm := -3.0 * unemployed
	if starving:
		dm -= 10.0
	elif net > 0.0:
		dm += 2.0
	elif net < 0.0:
		dm -= 2.0
	dm += ((70.0 if t.belief == "ancestors" else 60.0) - t.morale) * 0.05
	t.morale = clampf(t.morale + dm, 0.0, 100.0)
	t.flags["unemployed"] = unemployed
	# Wonders
	if t.wonders.has("caves"):
		t.heritage[t.top_heritage()] += 2.0
	if t.wonders.has("shigir"):
		t.morale += 2.0
		t.heritage["spiritual"] += 2.0
	if t.wonders.has("gobekli"):
		t.heritage["spiritual"] += 3.0
		for m in minors:
			m.relation = clampf(m.relation + 1.0, -100.0, 100.0)
			m.base_relation = clampf(m.base_relation + 0.3, -100.0, 100.0)
	_wonder_progress(t)
	# Inspired tribes learn faster: +10% of this turn's heritage
	var snap: Dictionary = t.flags.get("her_snap", {})
	if _morale_tier(t) == 4 and not snap.is_empty():
		for k in t.heritage:
			t.heritage[k] += maxf(0.0, t.heritage[k] - snap.get(k, t.heritage[k])) * 0.1
	t.flags["her_snap"] = t.heritage.duplicate()
	if t == player and _morale_tier(t) == 0 and rng.randf() < 0.3:
		_splinter(t)
	elif _morale_tier(t) == 1 and rng.randf() < 0.15:
		var big := _biggest_band(t)
		if big and big.population > 1:
			big.population -= 1
			if t == player:
				_log("[color=#f66]Discontent: a family has left the tribe.[/color]")
				_float_text(Hex.to_pixel(big.pos), "-1 person (left)", Color(1.0, 0.4, 0.4))
	if t == player:
		_fix_workers(t)
		_auto_assign(t)  # only reshuffles while you haven't placed people yourself


func _biggest_band(t: Tribe) -> Band:
	var best: Band = null
	for b in t.bands:
		if best == null or b.population > best.population:
			best = b
	return best


func _growth_band(t: Tribe) -> Band:
	# New people are born where life is settled: a camped band if there is one.
	for b in t.bands:
		if b.camped:
			return b
	return _biggest_band(t)


func _regen() -> void:
	var boosted := {}
	for b in player.bands:
		if b.camped and player.lv("agrarian") >= 2:
			for h in _camp_area(b.pos):
				boosted[h] = 1.5
		if b.camped and player.civ == "egypt" and _near_river(b.pos):
			for h in _camp_area(b.pos):
				boosted[h] = boosted.get(h, 1.0) * 2.0
	for h in tiles:
		var tile: Dictionary = tiles[h]
		var rate := REGEN_RIVER if tile.river else 1.0
		var season := _season()
		if boosted.has(h):
			rate *= boosted[h]
		var grate := rate * (1.3 if season == 0 else 1.0)
		var prate := rate * (1.3 if season == 1 else (0.0 if season == 3 else 1.0))
		tile.game = minf(tile.game_max, tile.game + (tile.game_max * REGEN_GAME + 0.01) * grate)
		tile.plants = minf(tile.plants_max, tile.plants + (tile.plants_max * REGEN_PLANTS + 0.01) * prate)


func _respawn() -> void:
	var counts := {}
	for a in animals:
		counts[a.kind] = counts.get(a.kind, 0) + 1
	for kind in GameData.ANIMALS:
		if counts.get(kind, 0) < _animal_target(kind) and rng.randf() < 0.2:
			_spawn_animal(kind, 5)
	if rng.randf() < 0.25:
		var keys := tiles.keys()
		var kinds := GameData.CURIOS.keys()
		var id: String = kinds[rng.randi() % kinds.size()]
		_scatter(keys, 1, GameData.CURIOS[id].terrains, func(t: Dictionary): t.curio = id)
