extends "res://scripts/main_camp.gd"
## The other peoples: rival AI, independent tribes, diplomacy and raids on camps.

# ================================================================ AI

func _best_income(b: Band, pos: Vector2i) -> float:
	var area := _camp_area(pos)
	var hunt := minf(b.population, _sum(area, "game")) * 2.0
	var gather := minf(b.population, _sum(area, "plants")) * 1.5
	return maxf(maxf(hunt, gather), b.herds * 1.2)


func _ai_turn(t: Tribe) -> void:
	if t.bands.is_empty():
		return
	if t.belief == "" and turn >= 8:
		t.belief = GameData.BELIEF_ORDER[rng.randi() % GameData.BELIEF_ORDER.size()]
	_ai_wonders(t)
	_rival_mood(t)
	var b: Band = t.bands[0]
	_ai_escorts(t, b)
	if b.health < 45.0 and not b.camped:
		b.resting = true
		return
	if t.population() >= FOUND_POP and b.camped and t.paleo_known() == GameData.PALEO_TECHS.size() and t.camp_turns >= FOUND_CAMP_TURNS and _can_found(b.pos, t):
		_found_city(t, b)
		return
	if _adjacent_tameable(b) and rng.randf() < 0.3 * t.bias.herd:
		_tame(b)
		return
	if b.camped:
		# close to settling on a good site: stay put until the village can be founded
		var settling: bool = t.population() >= FOUND_POP - 4 and t.paleo_known() >= 5 and _can_found(b.pos, t)
		var poor: bool = _best_income(b, b.pos) < b.population * 1.5
		if settling:
			poor = t.food < b.population * 2.0 and _best_income(b, b.pos) < b.population * 0.9  # only a coming famine moves them
			if t.population() < FOUND_POP and _best_income(b, b.pos) < b.population * 1.2:
				poor = true  # the land is worn out and the people can't grow here: find fresh land first
		if t.camp_turns >= 20 and t.paleo_known() < GameData.PALEO_TECHS.size() and not settling:
			poor = true  # long here: move on and learn from other land
		if poor:
			_break_camp(b)
		else:
			return
	var target := _ai_pick_target(b)
	b.path = _find_path(b, target)
	_advance(b)
	if b.pos == target and b.path.is_empty() and b.hearth and _camp_spot_block(b.pos, b) == "":
		_make_camp(b)


func _rival_mood(t: Tribe) -> void:
	var h := player.hearth()
	var mine := t.hearth()
	if h and mine and h.camped and Hex.distance(h.pos, mine.pos) <= 5:
		t.relation -= 0.4
	t.relation = clampf(t.relation + (t.base_relation - t.relation) * 0.02, -100.0, 100.0)
	if t.relation < -40.0:
		for b in t.bands:
			if b.hearth or b.kind == "leader" or b.training > 0 or b.outpost_turns > 0:
				continue
			for oh in Hex.in_range(b.pos, 1):
				if _own_outpost(player, oh) and _band_at(oh) == null and rng.randf() < 0.25:
					b.path = _find_path(b, oh)
					_advance(b)  # walking into an empty outpost destroys it
					return
		for b in t.bands:
			for pb in player.bands:
				if Hex.distance(b.pos, pb.pos) == 1 and pb.kind != "scout" and rng.randf() < 0.12:
					_raid(b, pb)
					return


## Rival Hunters decide each turn: stay stacked with the Clan when danger is near, otherwise roam and hunt nearby.
func _ai_escorts(t: Tribe, clan: Band) -> void:
	var danger := false
	for a in animals:
		if a.kind == "wolves" and Hex.distance(a.pos, clan.pos) <= 4:
			danger = true  # wolves stalk camps
	for o in tribes:
		if o != t and (not o.minor or o.attitude() == "Hostile"):
			for ob in o.bands:
				if Hex.distance(ob.pos, clan.pos) <= 4:
					danger = true
	var builder: Band = null  # outposts are no longer needed to found the village (4 Dec)
	for u in t.bands:
		if u == clan or u.camped or u.training > 0 or u.outpost_turns > 0:
			continue
		if u == builder:
			if u.pos == clan.pos:
				if _outpost_block(u) == "" and u.mp > 0:
					_start_outpost(u)
			else:
				u.path = _find_path(u, clan.pos)
				_advance(u)
			continue
		var target := clan.pos
		if not danger:
			# hunt the nearest game within reach of the Clan, or scout around it
			var best := -1
			for i in animals.size():
				var a: Dictionary = animals[i]
				if GameData.ANIMALS[a.kind].danger < 20.0 and Hex.distance(a.pos, clan.pos) <= 5:
					if best < 0 or Hex.distance(a.pos, u.pos) < Hex.distance(animals[best].pos, u.pos):
						best = i
			if best >= 0:
				target = animals[best].pos
			elif Hex.distance(u.pos, clan.pos) <= 1:
				var around := Hex.in_range(clan.pos, 4).filter(func(h): return tiles.has(h) and _passable(h) and not _occupied(h))
				if not around.is_empty():
					target = around[rng.randi() % around.size()]
		if u.pos != target:
			u.path = _find_path(u, target)
			_advance(u)


func _ai_pick_target(b: Band) -> Vector2i:
	var best := b.pos
	var best_s := -INF
	var wants_city: bool = b.tribe.population() >= FOUND_POP - 3
	for h in Hex.in_range(b.pos, 5):
		if not _passable(h) or _occupied(h) and h != b.pos:
			continue
		if _camp_spot_block(h, b) != "":
			continue
		var s := _area_score(h) - Hex.distance(b.pos, h) * 3.0
		if tiles[h].curio != "":
			s += 10.0
		if tiles[h].river:
			s += 4.0
		if h == b.pos:
			s -= 10.0
		if wants_city and _can_found(h, b.tribe):
			s += 15.0 + _settle_rating(b.tribe, h, "settlement", b).raw * 3.0
			# a village site needs building materials: wood from forest, fiber from grassland
			var ter := {}
			for ah in _camp_area(h):
				ter[tiles[ah].terrain] = true
			if ter.has("forest"):
				s += 8.0
			if ter.has("grassland") or ter.has("plains"):
				s += 5.0
		if s > best_s:
			best_s = s
			best = h
	for a in animals:
		if wants_city:
			break  # looking for a village site, not for game
		var ad: Dictionary = GameData.ANIMALS[a.kind]
		var d := Hex.distance(a.pos, b.pos)
		if d > 5 or ad.has("hostile") or _win_chance(b, a.kind) < 0.55 or b.health < 60.0:
			continue
		var s: float = ad.food * 0.8 * b.tribe.bias.hunt - d * 3.0
		if s > best_s:
			best_s = s
			best = a.pos
	return best


# ================================================================ independent tribes

func _spawn_minors() -> void:
	var names: Array = GameData.MINOR_NAMES.duplicate()
	names.shuffle()
	var n: int = GameData.MAP_SIZES[cfg.map_size].minors
	var hostile_left := int(round(n * diff.hostile))
	for i in n:
		var hostile := i < hostile_left
		_make_minor(names[i], hostile, Vector2i(-9999, -9999))


## Create an independent tribe. near = where to put it (or anywhere if far away).
func _make_minor(nm: String, hostile: bool, near: Vector2i) -> Tribe:
	var colors := [Color(0.62, 0.55, 0.45), Color(0.5, 0.62, 0.5), Color(0.62, 0.5, 0.58), Color(0.55, 0.6, 0.68), Color(0.68, 0.6, 0.42), Color(0.55, 0.5, 0.42)]
	var t := Tribe.new(nm, colors[minors.size() % colors.size()], true)
	t.minor = true
	t.relation = rng.randf_range(-60.0, -30.0) if hostile else rng.randf_range(-5.0, 45.0)
	t.base_relation = t.relation
	t.specialty = GameData.HERITAGE_ORDER[rng.randi() % GameData.HERITAGE_ORDER.size()]
	var mats := ["flint", "hide", "wood", "fiber", "ochre", "clay", "bone"]
	t.trade_mat = mats[rng.randi() % mats.size()]
	var keys := tiles.keys()
	var spot := Vector2i(-9999, -9999)
	for attempt in 3000:
		var k: Vector2i
		if near.x != -9999:
			var ring := Hex.in_range(near, 4)
			k = ring[rng.randi() % ring.size()]
		else:
			k = keys[rng.randi() % keys.size()]
		if not _passable(k) or _occupied(k) or tiles[k].poi != "" or _area_score(k) < 12.0:
			continue
		if _camp_spot_block(k, null) != "":
			continue
		var far := true
		if near.x == -9999:
			for o in tribes:
				for ob in o.bands:
					if Hex.distance(ob.pos, k) < 6:
						far = false
		if far:
			spot = k
			break
	if spot.x == -9999:
		return null
	t.home = spot
	var village := Band.new(t, spot, rng.randi_range(3, 4))
	village.hearth = true
	village.camped = true
	t.bands.append(village)
	for nb in Hex.neighbors(spot):
		if _passable(nb) and not _occupied(nb):
			t.bands.append(Band.new(t, nb, 2))
			break
	tribes.append(t)
	minors.append(t)
	return t


func _minor_village(t: Tribe) -> Band:
	for b in t.bands:
		if b.hearth:
			return b
	return null


func _minor_turn(t: Tribe) -> void:
	var village := _minor_village(t)
	if village == null:
		return
	t.relation = clampf(t.relation + (t.base_relation - t.relation) * 0.03, -100.0, 100.0)
	var h := player.hearth()
	if h and h.camped and Hex.distance(h.pos, t.home) <= 4:
		t.relation -= 0.6
	# first contact
	if not t.met:
		for pb in player.bands:
			for b in t.bands:
				if Hex.distance(pb.pos, b.pos) <= 3:
					t.met = true
		if t.met:
			_log("[color=#ddf]You have met the %s (%s).[/color] Click them to talk." % [t.tribe_name, t.attitude()])
			_tech_gain_map(player, GameData.TECH_MEET, "Meeting peoples")
			_milestone("First contact with the %s (%s)" % [t.tribe_name, t.attitude().to_lower()], "tribe")
			if not player.flags.has("first_contact"):
				player.flags["first_contact"] = true
				_historic("First contact: the %s" % t.tribe_name, "You are not alone in this land.")
			if t.attitude() == "Friendly":
				player.heritage[t.specialty] += 5.0
				_log("The %s share their knowledge: +5 %s." % [t.tribe_name, GameData.HERITAGE[t.specialty].name])
	# hunters: respawn, wander, raid
	var roamers: Array = t.bands.filter(func(x): return not x.hearth)
	if roamers.is_empty():
		t.flags["respawn"] = t.flags.get("respawn", 0) + 1
		if t.flags.respawn >= 10:
			t.flags.respawn = 0
			for nb in Hex.neighbors(t.home):
				if _passable(nb) and not _occupied(nb):
					t.bands.append(Band.new(t, nb, 2))
					break
	for b in roamers:
		var target: Band = null
		var bd := 99
		for pb in player.bands:
			var d := Hex.distance(pb.pos, b.pos)
			if d < bd and pb.kind != "scout":
				bd = d
				target = pb
		if t.attitude() == "Hostile" and target and bd <= 5 and Hex.distance(target.pos, t.home) <= 7:
			if bd == 1:
				if rng.randf() < 0.45:
					_raid(b, target)
				continue
			b.path = _find_path(b, target.pos)
			if not b.path.is_empty():
				b.path.remove_at(b.path.size() - 1)
			_advance(b)
		elif rng.randf() < 0.5:
			var opts: Array[Vector2i] = []
			for n in Hex.neighbors(b.pos):
				if _passable(n) and not _occupied(n) and Hex.distance(n, t.home) <= 3:
					opts.append(n)
			if not opts.is_empty():
				var to: Vector2i = opts[rng.randi() % opts.size()]
				_walk_band(b, b.pos, to)
				b.pos = to
	if t.attitude() == "Friendly" and t.met and rng.randf() < 0.06:
		player.materials[t.trade_mat] += 2
		player.food = minf(player.food + 5.0, player.food_cap())
		_log("[color=#9f9]The %s send a gift: +5 food, +2 %s.[/color]" % [t.tribe_name, GameData.MATERIALS[t.trade_mat].name.to_lower()])


## A raid by a hostile band on one of your bands: steals food and materials, causes wounds.
func _raid(raider: Band, target: Band) -> void:
	var t: Tribe = raider.tribe
	var mine: bool = target.tribe == player
	if _raid_protected(target.tribe):
		return
	if target.kind == "leader":
		if _leader_alone(target):
			_kill_leader(target, "by raiders from the %s" % t.tribe_name)
			return
		target = _fighters(target)[0]  # the stack defends its Leader
	# stack against stack: the raiders' strength and the whole defending stack, with the stacks next to them
	var ra: float = raider.population * 1.5 * (diff.danger if mine else 1.0) * _combat_mult(raider, true, true)
	var sb := (_strength(target) + _defense(target)) * _combat_mult(target, false, true)
	effects.append({"type": "dust", "t": 0.0, "dur": 0.6, "at": Hex.to_pixel(target.pos)})
	_war_weariness(t, target.tribe)
	_gain_xp_stack(target, 4.0)
	_tech_gain_map(target.tribe, GameData.TECH_RAIDED, "Hunting & fighting", target.pos)
	_tech_gain_map(target.tribe, GameData.TECH_FIGHT, "Hunting & fighting")
	_tech_gain_map(t, GameData.TECH_FIGHT, "Hunting & fighting")
	if rng.randf() < ra / (ra + sb):
		var victim: Tribe = target.tribe
		var stolen := minf(12.0, victim.food)
		victim.food -= stolen
		var have: Array = GameData.MATERIAL_ORDER.filter(func(m): return victim.materials[m] > 0)
		var mat_txt := ""
		if not have.is_empty():
			var m: String = have[rng.randi() % have.size()]
			var n := mini(3, victim.materials[m])
			victim.materials[m] -= n
			mat_txt = ", -%d %s" % [n, GameData.MATERIALS[m].name.to_lower()]
		var dmg: float = 15.0 * rng.randf_range(0.6, 1.2) * (diff.danger if mine else 1.0)
		var lost := _wound_stack(target, dmg, "wolves", false, rng)
		var fought_on := target.pos
		if _own_outpost(victim, fought_on):
			_destroy_outpost(fought_on, t)  # the defenders lost: the outpost burns
		if target.hearth:
			victim.flags["raid_safe_until"] = turn + RAID_PROTECT_TURNS  # a raided Clan gets a breathing space
		_retreat(target, raider.pos)  # the losing stack falls back
		if mine:
			_log("[color=#f66]The %s raided your band: -%d food%s, %d wounds%s.[/color]" % [t.tribe_name, stolen, mat_txt, int(dmg), ", %d killed" % lost if lost > 0 else ""])
			_float_text(Hex.to_pixel(target.pos), "Raided! -%d food" % stolen, Color(1.0, 0.4, 0.35))
			_notify("The %s raided your band: -%d food" % [t.tribe_name, stolen], Color(0.95, 0.4, 0.35), target.pos, "!")
	else:
		raider.population -= 1
		var at := raider.pos
		if raider.population <= 0:
			t.bands.erase(raider)
			_stack_destroyed(t, at, "when its stack was wiped out")
		else:
			_retreat(raider, target.pos)
		target.tribe.heritage["martial"] += 5.0
		target.tribe.stats.hunts += 1
		if mine:
			_log("[color=#fc8]Your band drove off raiders from the %s.[/color]" % t.tribe_name)
			_float_text(Hex.to_pixel(target.pos), "Raiders driven off", Color(1.0, 0.85, 0.5))


## Very low morale: a group breaks away and becomes its own (unfriendly) tribe nearby.
func _splinter(t: Tribe) -> void:
	var big := _biggest_band(t)
	if big == null or big.population < 4:
		return
	var used := {}
	for m in minors:
		used[m.tribe_name] = true
	var nm := "Breakaway Clan"
	for cand in GameData.MINOR_NAMES:
		if not used.has(cand):
			nm = cand
			break
	var n := maxi(2, big.population / 3)
	var m := _make_minor(nm, true, big.pos)
	if m == null:
		return
	_minor_village(m).population = n
	for b in m.bands:
		if not b.hearth:
			m.bands.erase(b)
			break
	m.met = true
	big.population -= n
	t.morale += 15.0
	_milestone("%d people broke away and founded the %s" % [n, nm], "people")
	_log("[color=#f66][b]Your people are splitting apart![/b] %d of them leave and found the %s.[/color]" % [n, nm])
	_toast("%d people broke away: the %s" % [n, nm])


# ---------------------------------------------------------------- diplomacy

func _most_plentiful(t: Tribe) -> String:
	var best := "wood"
	for m in GameData.MATERIAL_ORDER:
		if t.materials[m] > t.materials[best]:
			best = m
	return best


func _least_plentiful(t: Tribe) -> String:
	var best := "wood"
	for m in GameData.MATERIAL_ORDER:
		if t.materials[m] < t.materials[best]:
			best = m
	return best


func _change_relation(t: Tribe, amount: float) -> void:
	if amount > 0.0 and player.leader_id() == "kublai":
		amount *= 1.5
	t.relation = clampf(t.relation + amount, -100.0, 100.0)
	t.base_relation = clampf(t.base_relation + amount * 0.5, -100.0, 100.0)


## Your strength near a tribe's village vs. the village's strength.
func _force_near(t: Tribe) -> Array:
	var mine := 0.0
	var attacker: Band = null
	for b in player.bands:
		if Hex.distance(b.pos, t.home) <= 1 and b.kind != "scout":
			mine += _strength(b)
			if attacker == null or _strength(b) > _strength(attacker):
				attacker = b
	var theirs := 4.0
	for b in t.bands:
		if Hex.distance(b.pos, t.home) <= 1:
			theirs += b.population * 1.5
	return [mine, theirs, attacker]


func _open_diplomacy(t: Tribe) -> void:
	if not t.met and not t.minor:
		t.met = true
	diplo_open = true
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
	panel.custom_minimum_size = Vector2(560, 0)
	panel.position = Vector2(-280 - 180, -260)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)
	var close := func():
		layer.queue_free()
		event_open = false
		diplo_open = false
		_refresh()
	var title := Label.new()
	title.text = t.tribe_name
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", t.color.lightened(0.3))
	vb.add_child(title)
	var att := t.attitude()
	var acol := "f66" if att == "Hostile" else ("7d5" if att == "Friendly" else "ddd")
	var face: Texture2D = null if t.minor else Assets.texture("leader", GameData.CIVS[t.civ].leaders[t.leader].id)
	if face:
		var tr := TextureRect.new()
		tr.texture = face
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, 180)
		vb.add_child(tr)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	var txt := "Attitude: [color=#%s][b]%s[/b][/color] (%+d)\n" % [acol, att, int(t.relation)]
	if t.minor:
		txt += "An independent tribe of %d people. They are skilled in [b]%s[/b] and trade [b]%s[/b].\n" % [t.population(), GameData.HERITAGE[t.specialty].name, GameData.MATERIALS[t.trade_mat].name.to_lower()]
		var f := _force_near(t)
		txt += "Their village strength: %.0f · Your strength next to it: %.0f" % [f[1], f[0]]
	else:
		var lname: String = GameData.CIVS[t.civ].leaders[t.leader].name
		txt += "A rival civilization led by %s, %d people." % [lname, t.population()]
	info.text = txt
	vb.add_child(info)
	var add := func(label: String, ok: bool, why: String, fn: Callable):
		var b := Button.new()
		b.text = label + ("" if ok else "  — " + why)
		b.disabled = not ok
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(520, 36)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func():
			fn.call()
			close.call())
		vb.add_child(b)
	var p := player
	add.call("Give a gift of 10 food (+15 attitude)", p.food >= 10.0, "not enough food", func():
		p.food -= 10.0
		_change_relation(t, 15.0)
		_log("You gave the %s 10 food." % t.tribe_name))
	var mp := _most_plentiful(p)
	add.call("Give a gift of 5 %s (+15 attitude)" % GameData.MATERIALS[mp].name.to_lower(), p.materials[mp] >= 5, "not enough materials", func():
		p.materials[mp] -= 5
		_change_relation(t, 15.0)
		_log("You gave the %s 5 %s." % [t.tribe_name, GameData.MATERIALS[mp].name.to_lower()]))
	var get_mat: String = t.trade_mat if t.minor else _least_plentiful(p)
	var get_n := 5 if p.leader_id() == "hatshepsut" else 3
	add.call("Trade 3 %s for %d %s" % [GameData.MATERIALS[mp].name.to_lower(), get_n, GameData.MATERIALS[get_mat].name.to_lower()], att != "Hostile" and p.materials[mp] >= 3 and mp != get_mat, "they won't trade" if att == "Hostile" else "nothing to trade", func():
		p.materials[mp] -= 3
		p.materials[get_mat] += get_n
		_tech_gain_map(p, GameData.TECH_TRADE, "Trade")
		_change_relation(t, 3.0)
		_log("Traded with the %s: +%d %s." % [t.tribe_name, get_n, GameData.MATERIALS[get_mat].name.to_lower()]))
	if t.minor:
		var f := _force_near(t)
		var need := 1.2 if p.leader_id() == "genghis" else 1.5
		add.call("Demand tribute (needs your bands next to their village, %.1f× their strength)" % need, f[0] > 0.0, "move your bands next to their village", func():
			if f[0] >= f[1] * need:
				p.food = minf(p.food + 15.0, p.food_cap())
				p.materials[t.trade_mat] += 3
				_change_relation(t, -30.0)
				_log("[color=#fc8]The %s pay tribute: +15 food, +3 %s.[/color]" % [t.tribe_name, GameData.MATERIALS[t.trade_mat].name.to_lower()])
			else:
				_change_relation(t, -15.0)
				_log("[color=#f99]The %s laugh at your demand.[/color]" % t.tribe_name))
		var can_join: bool = t.relation >= 80.0 and _morale_tier(p) >= 3
		add.call("Invite them to join your tribe (needs attitude 80+ and morale Content)", can_join, "attitude %d, morale %s" % [int(t.relation), GameData.MORALE_TIERS[_morale_tier(p)].name], func(): _absorb_minor(t, false, null))
	var rf := _raid_force(t)
	var prot := _raid_protected(t)
	add.call("Raid their camp (your %.0f vs their %.0f)" % [rf[0], rf[1]], rf[0] > 0.0 and not prot, "raided recently: wait %d turns" % (t.flags.raid_safe_until - turn) if prot else "move units next to their camp", func(): _raid_camp(t))
	add.call("Leave", true, "", func(): pass)


func _absorb_minor(t: Tribe, by_force: bool, into: Band) -> void:
	var total := t.population()
	if by_force:
		into.population += int(ceil(total / 2.0))
	else:
		for b in t.bands.duplicate():
			b.tribe = player
			b.hearth = false
			b.camped = false
			b.kind = "band"
			player.bands.append(b)
		player.heritage[t.specialty] += 5.0
	t.bands.clear()
	tribes.erase(t)
	minors.erase(t)
	if not by_force:
		_unlock("peacemaker")
		_milestone("The %s joined the tribe peacefully" % t.tribe_name, "tribe")
		_log("[color=#9cf][b]The %s join your tribe![/b] +%d people.[/color]" % [t.tribe_name, total])
		_toast("The %s joined your tribe (+%d people)" % [t.tribe_name, total])


# ---------------------------------------------------------------- raiding camps

## The band that holds a tribe's camp: a rival's Clan, or an independent tribe's band at its village.
func _camp_target(t: Tribe) -> Band:
	if not t.minor:
		return t.hearth()
	var best: Band = null
	for b in t.bands:
		if Hex.distance(b.pos, t.home) <= 1 and (best == null or b.population > best.population):
			best = b
	return best


## [your strength, their strength, your units next to the camp]
func _raid_force(t: Tribe) -> Array:
	var target := _camp_target(t)
	if target == null:
		return [0.0, 0.0, []]
	var units: Array = []
	var mine := 0.0
	for b in player.bands:
		if not b.hearth and b.training == 0 and b.kind != "leader" and Hex.distance(b.pos, target.pos) <= 1:
			units.append(b)
			mine += _strength(b) * (0.5 if b.kind == "scout" else 1.0) * _combat_mult(b, true, true)
	var theirs := 3.0 + _strength(target)
	for b in t.bands:
		if b != target and Hex.distance(b.pos, target.pos) <= 1:
			theirs += _strength(b) * 0.5
	return [mine, theirs, units]


func _ask_raid(t: Tribe) -> void:
	var f := _raid_force(t)
	if f[2].is_empty() or _raid_protected(t):
		return
	var chance := clampf(f[0] / (f[0] + f[1]) * 1.1, 0.1, 0.9)
	_show_event({"title": "Raid the %s?" % t.tribe_name,
		"text": "Your %d unit%s next to their camp have strength %.0f against their %.0f (about %d%% to succeed). A successful raid takes food and materials and forces them to move their camp. They will not forget it." % [f[2].size(), "" if f[2].size() == 1 else "s", f[0], f[1], int(chance * 100)],
		"silent": true,
		"choices": [{"label": "Raid the camp", "desc": "Attack with every unit next to it.", "fn": func(): _raid_camp(t)},
			{"label": "Hold back", "desc": "Leave them alone for now.", "fn": func(): pass}]})


func _raid_camp(t: Tribe) -> void:
	var target := _camp_target(t)
	var f := _raid_force(t)
	var units: Array = f[2]
	if target == null or units.is_empty() or _raid_protected(t):
		return
	effects.append({"type": "dust", "t": 0.0, "dur": 0.8, "at": Hex.to_pixel(target.pos)})
	_war_weariness(player, t)
	var chance := clampf(f[0] / (f[0] + f[1]) * 1.1, 0.1, 0.9)
	var won := rng.randf() < chance
	_tech_gain_map(player, GameData.TECH_FIGHT, "Hunting & fighting", target.pos, 1.5)
	_tech_gain_map(t, GameData.TECH_RAIDED, "Hunting & fighting")
	if won:
		var food := minf(15.0, t.food) + (6.0 if t.minor else 0.0)
		t.food = maxf(0.0, t.food - food)
		player.food = minf(player.food + food, player.food_cap())
		var loot: Array[String] = []
		var mats: Array = GameData.MATERIAL_ORDER.duplicate()
		mats.sort_custom(func(a, b): return t.materials[a] > t.materials[b])
		for m in mats.slice(0, 2):
			var n := mini(3, t.materials[m])
			if n > 0:
				t.materials[m] -= n
				player.materials[m] += n
				loot.append("%d %s" % [n, GameData.MATERIALS[m].name.to_lower()])
		if t.minor:
			player.materials[t.trade_mat] += 2
			loot.append("2 %s" % GameData.MATERIALS[t.trade_mat].name.to_lower())
		_wound(target, 20.0 * rng.randf_range(0.7, 1.2), "mammoth", false, rng)
		for u in units:
			if player.bands.has(u):
				_wound(u, 8.0 * rng.randf_range(0.5, 1.2), "wolves", false, rng)
				_gain_xp(u, 10.0 * _xp_mult(u))
		player.heritage["martial"] += 10.0
		_change_relation(t, -40.0)
		for m in minors:
			if m != t:
				_change_relation(m, -8.0)
		var where := _relocate_camp(t, target)
		if not player.flags.has("first_raid"):
			player.flags["first_raid"] = true
			_milestone("The first raid, on the %s" % t.tribe_name, "war")
		_unlock("conqueror")
		var txt := "Raided the %s: +%d food%s. They pack up and move their camp%s." % [t.tribe_name, int(food), (", " + ", ".join(loot)) if not loot.is_empty() else "", " and lose their %s" % t.flags.raid_lost if t.flags.get("raid_lost", "") != "" else ""]
		_log("[color=#fc8][b]%s[/b][/color]" % txt)
		_toast("Raid on the %s succeeded" % t.tribe_name)
		_notify(txt, Color(0.95, 0.55, 0.3), where, "!")
		_float_text(Hex.to_pixel(target.pos), "Raided!", Color(1.0, 0.75, 0.4))
	else:
		for u in units:
			if player.bands.has(u):
				_wound(u, 18.0 * rng.randf_range(0.7, 1.2), "mammoth", false, rng)
				_gain_xp(u, 4.0 * _xp_mult(u))
		_change_relation(t, -30.0)
		_log("[color=#f66]The raid on the %s was beaten back.[/color]" % t.tribe_name)
		_float_text(Hex.to_pixel(target.pos), "Raid beaten back", Color(1.0, 0.45, 0.4))
	for u in units:
		if player.bands.has(u):
			u.mp = 0
			u.path.clear()
	# the Leaders of the stacks that took part: experience, Regroup and Live off the Land
	var leaders: Array = []
	for u in units:
		var l := _stack_leader(u)
		if l != null and not leaders.has(l):
			leaders.append(l)
	for l in leaders:
		_gain_xp(l, 10.0 if won else 4.0)
		for u in units:
			if u.pos != l.pos or not player.bands.has(u):
				continue
			if l.perks.has("regroup"):
				u.health = minf(100.0, u.health + 15.0)
			if won and l.perks.has("live_off_land"):
				u.supply_free = 2
	_refresh()


## After a successful raid the victims pack up and settle somewhere safer, a few hexes away.
func _relocate_camp(t: Tribe, target: Band) -> Vector2i:
	var from := target.pos
	var camps: Array[Vector2i] = []
	for tr in tribes:
		if tr == t:
			continue
		var h: Band = tr.hearth() if not tr.minor else null
		if h:
			camps.append(h.pos)
		if tr.minor:
			camps.append(tr.home)
	var best := from
	var best_score := -1.0
	for h in tiles:
		var d := Hex.distance(h, from)
		if d < 4 or d > 7 or not _passable(h) or _occupied(h):
			continue
		if camps.any(func(c): return Hex.distance(c, h) < CAMP_MIN_DIST):
			continue
		var sc := _area_score(h) + rng.randf() * 2.0 + (2.0 if Hex.distance(h, player.bands[0].pos if not player.bands.is_empty() else from) > d else 0.0)
		if sc > best_score:
			best_score = sc
			best = h
	if best == from:
		return from
	var movers: Array = t.bands.filter(func(b): return Hex.distance(b.pos, from) <= 1)
	var spots: Array = [best] + Hex.neighbors(best).filter(func(n): return _passable(n) and not _occupied(n))
	for i in movers.size():
		var b: Band = movers[i]
		b.pos = spots[mini(i, spots.size() - 1)]
		b.vis = Hex.to_pixel(b.pos)
		b.vq.clear()
		b.path.clear()
	if t.minor:
		t.home = best
	else:
		# a raided camp moves: the equipment goes along, but the raiders take or break one piece,
		# and the Clan must stay at the new site a few turns again before founding
		t.camp_turns = 0
		var gear: Array = t.camp_structures.keys().filter(func(id): return id != "fire_pit")
		t.flags["raid_lost"] = ""
		if not gear.is_empty():
			var lost: String = gear[rng.randi() % gear.size()]
			t.camp_structures.erase(lost)
			t.camp_tiers.erase(lost)
			t.flags["raid_lost"] = GameData.STRUCTURES[lost].name
	t.flags["raid_safe_until"] = turn + RAID_PROTECT_TURNS
	return best


## A people whose camp was raided can't be raided again for a while.
func _raid_protected(t: Tribe) -> bool:
	return t.flags.get("raid_safe_until", -1) > turn
