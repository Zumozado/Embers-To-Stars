extends "res://scripts/main_world.gd"
## Knowledge: the technology meters fed by the land, actions, finds and events (no science in the early ages).

# ================================================================ knowledge (technology meters)

## Whether a technology can be learned at all now: Neolithic ones only once the village stands (decided 4 Dec).
func _tech_open(t: Tribe, id: String) -> bool:
	return GameData.TECHS[id].age == 0 or t.founded


## How far a meter can fill now: nothing for a Neolithic technology before the village, and never past half
## while a prerequisite is missing.
func _tech_cap(t: Tribe, id: String) -> float:
	var td: Dictionary = GameData.TECHS[id]
	if not _tech_open(t, id):
		return 0.0
	for r in td.requires:
		if not t.knows(r):
			return GameData.TECH_COST * GameData.TECH_NOMAD_CAP
	return GameData.TECH_COST


## What a technology costs this people now (see TECH_AGE_COST): the age's base, more for each technology
## already known in its branch (Neolithic on), less when a people they have met knows it.
func _tech_cost(t: Tribe, id: String) -> float:
	var td: Dictionary = GameData.TECHS[id]
	var c: float = GameData.TECH_AGE_COST[mini(td.age, GameData.TECH_AGE_COST.size() - 1)]
	if td.age == 0:
		return c
	var same := 0
	for k in GameData.TECHS:
		if k != id and GameData.TECHS[k].branch == td.branch and t.knows(k):
			same += 1
	c *= 1.0 + GameData.TECH_FOCUS * same
	if _known_by_met(t, id):
		c *= 1.0 - GameData.TECH_CATCHUP
	return c


## Whether a people this tribe has met already knows the technology (the player: rivals met; rivals: any rival).
func _known_by_met(t: Tribe, id: String) -> bool:
	for o in tribes:
		if o == t or o.minor or not o.knows(id):
			continue
		if t != player or o.met:
			return true
	return false


## The age a tribe is in: the age of its most advanced technology, at least the Neolithic once it has a village.
func _tribe_age(t: Tribe) -> int:
	var a := 1 if t.founded else 0
	for id in t.tech:
		if t.knows(id):
			a = maxi(a, GameData.TECHS[id].age)
	return a


func _tech_frac(t: Tribe, id: String) -> float:
	return t.tech.get(id, 0.0) / GameData.TECH_COST


## Add knowledge to one technology. source names where it came from (shown on the knowledge screen).
## at = where to show a floating "+2 Cultivation" for the player (none = no floating text).
func _tech_gain(t: Tribe, id: String, amount: float, source: String, at := Vector2i(-9999, -9999), delay := 0.0) -> void:
	if t == null or t.minor or amount <= 0.0 or not GameData.TECHS.has(id):
		return
	var cap := _tech_cap(t, id)
	if source != "Heritage" and source != "Cheat":
		amount *= GameData.TECH_COST / _tech_cost(t, id)  # the meter shows %, the cost decides how fast it fills
	var old: float = t.tech.get(id, 0.0)
	var now := minf(cap, old + amount)
	var add := now - old
	if add <= 0.0:
		return
	t.tech[id] = now
	if not t.tech_src.has(id):
		t.tech_src[id] = {}
	t.tech_src[id][source] = t.tech_src[id].get(source, 0.0) + add
	if now >= GameData.TECH_COST - 0.001:
		_tech_learned(t, id)
	if t != player:
		return
	var nm: String = GameData.TECHS[id].name
	if at.x != -9999 and add >= 0.95:
		_float_text(Hex.to_pixel(at) + Vector2(0, -34), "+%d %s" % [int(round(add)), nm], GameData.TECH_BRANCH_COLORS[GameData.TECHS[id].branch].lightened(0.25), delay)
	var half := cap * 0.5
	if old < half and now >= half and now < cap:
		_log("[color=#adf]Knowledge: your people are learning [b]%s[/b] (%d%%).[/color]" % [nm, int(now)])
	if old < cap and now >= cap and cap < GameData.TECH_COST:
		_log("[color=#adf][b]%s[/b] is half learned; it completes once its prerequisites are known.[/color]" % nm)


## A technology is learned (its meter is full): effects apply at once (see Tribe.knows).
func _tech_learned(t: Tribe, id: String) -> void:
	t.fame += GameData.FAME_PER_TECH
	var a := _tribe_age(t)
	if a > t.age:
		t.age = a
		if t.founded:  # the step into the Neolithic is the founding itself
			t.fame += GameData.FAME_AGE
			if t == player:
				_show_age_popup(a)
			elif t.met:
				_log("[color=#ccc]The %s have entered the %s.[/color]" % [t.tribe_name, GameData.AGES[a].name])
	if t == player and t.known_count() >= 10:
		_unlock("scholar")
	if GameData.TECHS[id].has("heritage"):
		t.heritage[GameData.TECHS[id].heritage] += 8.0  # as the crafts did: +8 in the domain it belongs to
	if t.civ == "mesopotamia" and GameData.TECHS[id].age == 0:
		t.heritage["craft"] += 5.0
	if t != player:
		return
	var td: Dictionary = GameData.TECHS[id]
	var col: Color = GameData.TECH_BRANCH_COLORS[td.branch].lightened(0.3)
	_log("[color=#%s][b]Learned: %s![/b][/color] %s" % [col.to_html(false), td.name, td.get("effect", td.unlocks)])
	_milestone("Learned %s" % td.name, "craft")
	_toast("Learned: %s" % td.name)
	var h := t.hearth()
	if h:
		_float_text(h.vis + Vector2(0, -50), td.name + "!", col, 0.3)
	if td.age == 0:
		var left := GameData.PALEO_TECHS.size() - t.paleo_known()
		if left == 0:
			_log("[color=#ff9][b]Your people know all six Paleolithic technologies.[/b] With %d people and a few turns in camp the Clan can found the settlement [F].[/color]" % FOUND_POP)
			_historic("Ready to settle", "The %s have learned everything a wandering people can learn." % t.tribe_name)


## A hint for the Paleolithic technology furthest behind: "Furthest behind: Rituals (12%) — find caves …".
func _next_to_learn(t: Tribe) -> String:
	var best := ""
	var low := INF
	for id in GameData.PALEO_TECHS:
		var v: float = t.tech.get(id, 0.0)
		if v < GameData.TECH_COST - 0.001 and v < low:
			low = v
			best = id
	if best == "":
		return ""
	var td: Dictionary = GameData.TECHS[best]
	return "Furthest behind: %s (%d%%) — %s." % [td.name, int(low), td.hint]


## Add a whole table of knowledge ({tech id -> points}).
func _tech_gain_map(t: Tribe, gains: Dictionary, source: String, at := Vector2i(-9999, -9999), mult := 1.0) -> void:
	var i := 0
	for id in gains:
		_tech_gain(t, id, gains[id] * mult, source, at, 0.25 * i)
		i += 1


## What one hex teaches by itself (its resource or place); rivers and shores count once per camp, see _camp_teaches.
func _tile_teaches(t: Tribe, h: Vector2i) -> Dictionary:
	var out := {}
	if not tiles.has(h):
		return out
	var tile: Dictionary = tiles[h]
	var res: String = tile.get("res", "")
	if res != "" and GameData.TECH_LAND_RES.has(res) and _res_known(t, res):
		for id in GameData.TECH_LAND_RES[res]:
			if _tech_open(t, id):
				out[id] = out.get(id, 0.0) + GameData.TECH_LAND_RES[res][id]
	var poi: String = tile.poi
	if poi != "" and GameData.TECH_LAND_POI.has(poi):
		for id in GameData.TECH_LAND_POI[poi]:
			if _tech_open(t, id):
				out[id] = out.get(id, 0.0) + GameData.TECH_LAND_POI[poi][id]
	return out


## What a camp at pos would teach every turn: its land's resources, places and terrain, life in camp, a river,
## a shore or lake, tamed herds. Returns {tech id -> points per turn}.
func _camp_teaches(t: Tribe, pos: Vector2i, herds := 0) -> Dictionary:
	var out := {}
	var parts := _camp_teaches_parts(t, pos, herds)
	for id in parts:
		for src in parts[id]:
			out[id] = out.get(id, 0.0) + parts[id][src]
	return out


## The same, split by where it comes from: {tech id -> {"Life in camp": 1.9, "Grassland ×3": 0.3, …}}.
func _camp_teaches_parts(t: Tribe, pos: Vector2i, herds := 0) -> Dictionary:
	var out := {}
	var counts := {}   # label -> how many hexes, for "Grassland ×3"
	var add := func(label: String, d: Dictionary) -> void:
		for id in d:
			if not _tech_open(t, id):
				continue
			if not out.has(id):
				out[id] = {}
			out[id][label] = out[id].get(label, 0.0) + d[id]
	var river := false
	var water := false
	var area := _camp_area(pos)
	for h in area:
		var tile: Dictionary = tiles[h]
		var tname: String = GameData.TERRAIN[tile.terrain].name
		counts[tname] = counts.get(tname, 0) + 1
	for h in area:
		var tile: Dictionary = tiles[h]
		var res: String = tile.get("res", "")
		if res != "" and GameData.TECH_LAND_RES.has(res) and _res_known(t, res):
			add.call(GameData.RESOURCES[res].name, GameData.TECH_LAND_RES[res])
		if tile.poi != "" and GameData.TECH_LAND_POI.has(tile.poi):
			add.call(GameData.POI[tile.poi].name if GameData.POI.has(tile.poi) else tile.poi.capitalize(), GameData.TECH_LAND_POI[tile.poi])
		var tname: String = GameData.TERRAIN[tile.terrain].name
		add.call(tname + (" ×%d" % counts[tname] if counts[tname] > 1 else ""), GameData.TECH_LAND_TERRAIN.get(tile.terrain, {}))
		if tile.river:
			river = true
		if _coastal(h):
			water = true
	add.call("Life in camp", GameData.TECH_CAMP_TURN)   # the fire, stories, small game
	if river:
		add.call("River", GameData.TECH_LAND_RIVER)
	if water:
		add.call("Shore or lake", GameData.TECH_LAND_WATER)
	if herds > 0:
		add.call("Tamed herds", GameData.TECH_LAND_HERDS)
	return out


## Hover text for one technology in "This camp teaches": where its points per turn come from.
func _teach_source_tip(id: String, parts: Dictionary) -> String:
	var src: Dictionary = parts.get(id, {})
	var keys: Array = src.keys()
	keys.sort_custom(func(a, b): return src[a] > src[b])
	var total := 0.0
	for k in keys:
		total += src[k]
	var lines: Array[String] = ["%s +%s a turn, from:" % [GameData.TECHS[id].name, str(snappedf(total, 0.1)).trim_suffix(".0")]]
	for k in keys:
		lines.append("  %s +%s" % [k, str(snappedf(src[k], 0.01)).trim_suffix(".0")])
	return "\n".join(lines)


## "Cultivation +2, Fishing +1": the strongest first.
func _teaches_text(d: Dictionary, limit := 6) -> String:
	var ids: Array = d.keys()
	ids.sort_custom(func(a, b): return d[a] > d[b])
	var parts: Array[String] = []
	for id in ids.slice(0, limit):
		parts.append("%s +%s" % [GameData.TECHS[id].name, str(snappedf(d[id], 0.1)).trim_suffix(".0")])
	return ", ".join(parts)


## Every turn: the land around the Clan's camp teaches the people.
func _tech_land_turn(t: Tribe, clan: Band) -> void:
	if t.minor or not clan.camped:
		return
	var d := _camp_teaches(t, clan.pos, clan.herds)
	for id in d:
		_tech_gain(t, id, d[id], "The land and camp life")


## New heritage levels give a push in the technology they lead to (all peoples alike).
func _tech_heritage_turn(t: Tribe) -> void:
	if t.minor:
		return
	for k in GameData.HERITAGE_ORDER:
		var l := t.lv(k)
		var was: int = t.flags.get("tech_lv_" + k, 0)
		if l > was:
			t.flags["tech_lv_" + k] = l
			if GameData.TECH_HERITAGE.has(k):
				_tech_gain_map(t, GameData.TECH_HERITAGE[k], "Heritage", Vector2i(-9999, -9999), float(l - was))


## Column of a technology on the knowledge screen: one more than the deepest technology it needs.
func _tech_depth(id: String) -> int:
	var d := 0
	for r in GameData.TECHS[id].requires:
		d = maxi(d, _tech_depth(r) + 1)
	return d


func _win_chance(b: Band, kind: String) -> float:
	var sb := _stack_strength(b) * _combat_mult(b, true, false)
	var sa: float = GameData.ANIMALS[kind].strength
	var bonus := 0.1 if b.tribe.lv("martial") >= 1 else 0.0
	if b.tribe.belief == "spirits":
		bonus += 0.1
	if _morale_tier(b.tribe) == 4:
		bonus += 0.1
	if b.tribe.camp_structures.has("blind"):  # Hunting Blind: hunters near the camp
		var hb: Band = b.tribe.hearth()
		if hb != null and hb.camped and Hex.distance(hb.pos, b.pos) <= 2:
			bonus += BLIND_HUNT
	return clampf(sb / (sb + sa) * 1.15 + bonus, 0.1, 0.95)


func _vision(b: Band) -> int:
	var v := VISION + (1 if tiles[b.pos].terrain == "hills" else 0)
	var t: Tribe = b.tribe
	if t.lv("wayfinding") >= 1:
		v += 1
	if b.kind == "scout":
		v += 2
	if t.leader_id() == "kublai":
		v += 1
	if t.belief == "sky_father":
		v += 1
	if b.hearth and b.camped and t.camp_structures.has("watchtower"):
		v += t.tier("watchtower") + (2 if t.camp_structures["watchtower"] > 0 else 0)
	return v
