extends "res://scripts/main_knowledge.gd"
## Units: strength, stack combat, supply, leaders, movement and routes, standing orders, groups, hunting and taming.

# ---------------------------------------------------------------- stack combat, supply and leaders

## The units that take part when b's stack fights: every military unit on its hex that is out on the map
## (Leaders and the Clan don't fight; escorts take the blows for the Clan). [b] when there are none.
func _fighters(b: Band) -> Array:
	var out: Array = []
	for u in b.tribe.bands:
		if u.pos == b.pos and not u.hearth and not u.camped and u.training == 0 and u.kind != "leader":
			out.append(u)
	if out.is_empty():
		out.append(b)
	return out


## The Leader leading the stack on b's hex (null = none). A Leader leads itself too.
func _stack_leader(b: Band) -> Band:
	for u in b.tribe.bands:
		if u.kind == "leader" and u.pos == b.pos:
			return u
	return null


func _leader_skill(b: Band, id: String) -> bool:
	var l := _stack_leader(b)
	return l != null and l.perks.has(id)


## A Leader with no fighting unit beside it (the Clan is no escort for it).
func _leader_alone(b: Band) -> bool:
	if b.kind != "leader":
		return false
	return not b.tribe.bands.any(func(u): return u.pos == b.pos and not u.hearth and u.kind != "leader")


## Within the land of one of t's camps (the Clan's camp, or a minor tribe's village).
func _own_land(h: Vector2i, t: Tribe) -> bool:
	var c := _land_centre(t)
	return c.x != -9999 and Hex.distance(h, c) <= LAND_RADIUS


## Within the land of another tribe's camp or village.
func _enemy_land(h: Vector2i, t: Tribe) -> bool:
	var own := _territory_owner(h)
	if own != null and own != t:
		return true
	for o in tribes:
		if o == t:
			continue
		var c := _land_centre(o)
		if c.x != -9999 and Hex.distance(h, c) <= LAND_RADIUS:
			return true
	return false


func _land_centre(t: Tribe) -> Vector2i:
	if t.minor:
		return t.home
	var h := t.hearth()
	if h != null and h.camped:
		return h.pos
	return Vector2i(-9999, -9999)


## Supply: -2 % per hex beyond 5 from the Clan (at most -10 %), -5 % more in another tribe's land.
## The Clan itself, camps and minor tribes are never out of supply.
func _supply_mult(b: Band) -> float:
	if b.hearth or b.camped or b.tribe.minor or b.supply_free > 0:
		return 1.0
	var h: Band = b.tribe.hearth()
	if h == null:
		return 1.0
	var start := SUPPLY_RANGE + (3 if _leader_skill(b, "forced_march") else 0)
	var pen := clampf(SUPPLY_PER_HEX * (Hex.distance(b.pos, h.pos) - start), 0.0, SUPPLY_MAX)
	if _enemy_land(b.pos, b.tribe):
		pen += SUPPLY_ENEMY
	return 1.0 - pen


## Strength multiplier for a fight: the Leader's Spearhead (attack) or Hold Fast (defence), and against other
## tribes the stacks next to the fight (+10 % per own stack, +20 % with Outflank; -10 % per enemy stack;
## an own Leader with Rally next to it adds +10 %).
func _combat_mult(b: Band, attacking: bool, vs_tribe: bool) -> float:
	var m := 1.0
	if attacking and _leader_skill(b, "spearhead"):
		m += 0.1
	if not attacking and _leader_skill(b, "hold_fast"):
		m += 0.1
	if vs_tribe:
		var own_bonus := ADJACENT_BONUS * (2.0 if _leader_skill(b, "outflank") else 1.0)
		for n in Hex.neighbors(b.pos):
			var own := false
			var rally := false
			var enemy := false
			for u in _all_bands():
				if u.pos != n or u.hearth or u.camped:
					continue
				if u.tribe == b.tribe:
					if u.kind == "leader":
						rally = rally or u.perks.has("rally")
					else:
						own = true
				elif u.kind != "scout":
					enemy = true
			if own:
				m += own_bonus
			if rally:
				m += 0.1
			if enemy:
				m -= ADJACENT_BONUS
	return maxf(0.5, m)


## Wounds for a whole stack: the blows are spread over every fighting unit on the hex (each takes a share,
## the total grows a little with more units). A Leader is never wounded while it has units. Returns people lost.
func _wound_stack(b: Band, dmg: float, kind: String, success: bool, r: RandomNumberGenerator) -> int:
	var fighters := _fighters(b)
	var n := fighters.size()
	var each := dmg * (1.0 + 0.5 * (n - 1)) / n
	var lost := 0
	for u in fighters:
		lost += _wound(u, each, kind, success, r)
	if r == rng and _leader_skill(b, "regroup"):
		for u in fighters:
			u.health = minf(100.0, u.health + 15.0)  # Leader skill Regroup
	return lost


## Experience multiplier: +25 % for units led by a Leader.
func _xp_mult(u: Band) -> float:
	return 1.25 if u.kind != "leader" and _stack_leader(u) != null else 1.0


## Every fighting unit of b's stack gains the experience (+25 % with a Leader); the Leader gains it too.
func _gain_xp_stack(b: Band, amount: float) -> void:
	for u in _fighters(b):
		_gain_xp(u, amount * _xp_mult(u))
	var l := _stack_leader(b)
	if l != null:
		_gain_xp(l, amount)


## The losing stack falls back one hex, away from where the blow came from. With nowhere to go it takes
## extra wounds instead. The Clan and camps don't retreat.
func _retreat(b: Band, from: Vector2i) -> void:
	if b.hearth or b.camped or not b.tribe.bands.has(b):
		return
	if b.tribe.bands.any(func(u): return u.pos == b.pos and u.hearth):
		return  # escorts stand by the Clan
	var group: Array = b.tribe.bands.filter(func(u): return u.pos == b.pos and not u.hearth and not u.camped)
	var best := Vector2i(-9999, -9999)
	var best_d := -1
	for n in Hex.neighbors(b.pos):
		if not _passable(n) or _occupied(n) or _animal_at(n) >= 0:
			continue
		var d := Hex.distance(n, from)
		if d > best_d:
			best_d = d
			best = n
	if best.x == -9999:
		_wound_stack(b, 10.0, "wolves", false, rng)
		return
	for u in group:
		var was: Vector2i = u.pos
		u.pos = best
		u.path.clear()
		u.mp = 0
		_clear_orders(u)
		_walk_band(u, was, best)
	if b.tribe == player:
		_log("Your %s fell back to the next hex." % ("stack" if group.size() > 1 else _unit_name(b).to_lower()))


## A Leader dies: it was alone when attacked, or its whole stack was destroyed. Its levels are lost.
func _kill_leader(l: Band, why: String) -> void:
	var t: Tribe = l.tribe
	if not t.bands.has(l):
		return
	t.bands.erase(l)
	t.morale -= 8.0
	if selected == l:
		selected = null
		multi.clear()
	if t == player:
		_log("[color=#f66][b]Your %s (level %d) was killed %s.[/b][/color]" % [_unit_name(l), l.level, why])
		_notify("Your %s was killed %s" % [_unit_name(l), why], Color(0.95, 0.35, 0.3), l.pos, "!")
		_float_text(Hex.to_pixel(l.pos), "War Chief killed", Color(1.0, 0.3, 0.3))


## After units have been destroyed: a Leader left without its stack dies with it.
func _stack_destroyed(t: Tribe, h: Vector2i, why: String) -> void:
	for u in t.bands.duplicate():
		if u.kind == "leader" and u.pos == h and _leader_alone(u):
			_kill_leader(u, why)


## How many units a Leader can lead (Retinue +1), which sets its rank.
func _leader_capacity(l: Band) -> int:
	return STACK_LIMIT + (1 if l.perks.has("retinue") else 0)


## A unit's name for the player. A Leader is always a War Chief in the nomad age; ranks by how many units it
## leads (GameData.LEADER_RANKS) come with the Neolithic.
func _unit_name(u: Band) -> String:
	if u.kind == "leader":
		return GameData.LEADER_NOMAD_NAME
	return GameData.UNITS[u.kind].name


## Food the tribe's Leaders cost every turn on top of eating (Levy).
func _leader_upkeep(t: Tribe) -> float:
	var n := 0
	for u in t.bands:
		if u.kind == "leader":
			n += 1
	return n * GameData.LEADER_UPKEEP


# ================================================================ movement

## Hexes the band can still reach this turn -> movement left there.
func _reachable(b: Band) -> Dictionary:
	var res := {b.pos: b.mp}
	if b.camped or b.mp <= 0:
		return res
	var frontier: Array[Vector2i] = [b.pos]
	while not frontier.is_empty():
		var bi := 0
		for i in frontier.size():
			if res[frontier[i]] > res[frontier[bi]]:
				bi = i
		var cur: Vector2i = frontier[bi]
		frontier.remove_at(bi)
		var left: int = res[cur]
		for n in Hex.neighbors(cur):
			if not _walkable(n, b):
				continue
			var cost := _step_cost(b, cur, n)
			var nl := -1
			if left >= cost:
				nl = left - cost
			elif cur == b.pos and left == b.max_mp():
				nl = 0  # a fresh band can always take one step, however rough
			if nl < 0:
				continue
			if not res.has(n) or res[n] < nl:
				res[n] = nl
				frontier.append(n)
	return res


## A* route. The target itself may hold an animal (hunt) or one of your bands (merge).
func _find_path(b: Band, target: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if target == b.pos or not _can_stand(b, target):
		return out
	if not b.tribe.is_ai and not tiles[target].explored:
		return out
	var other := _band_at(target)
	if other != null and other.tribe != b.tribe:
		return out
	var open: Array[Vector2i] = [b.pos]
	var came := {}
	var g := {b.pos: 0}
	var guard := 0
	while not open.is_empty() and guard < 5000:
		guard += 1
		var bi := 0
		var bf := INF
		for i in open.size():
			var f: float = g[open[i]] + Hex.distance(open[i], target)
			if f < bf:
				bf = f
				bi = i
		var cur: Vector2i = open[bi]
		open.remove_at(bi)
		if cur == target:
			var node := cur
			while node != b.pos:
				out.push_front(node)
				node = came[node]
			return out
		for n in Hex.neighbors(cur):
			if n != target and not _walkable(n, b):
				continue
			if not _can_stand(b, n):
				continue
			var ng: int = g[cur] + _step_cost(b, cur, n)
			if not g.has(n) or ng < g[n]:
				g[n] = ng
				came[n] = cur
				if not open.has(n):
					open.append(n)
	return out


## For each step of a route: on which turn (0 = this turn) the band gets there.
func _route_turns(b: Band, path: Array[Vector2i]) -> Array[int]:
	var res: Array[int] = []
	var maxm := b.max_mp()
	var mp := b.mp if not b.camped else 0
	var t := 0
	var fresh := mp == maxm
	var prev := b.pos
	for step in path:
		var cost := _step_cost(b, prev, step)
		prev = step
		if mp >= cost:
			mp -= cost
		elif fresh and mp > 0:
			mp = 0
		else:
			t += 1
			mp = maxm
			mp = mp - cost if mp >= cost else 0
		fresh = false
		res.append(t)
	return res


func _set_route(b: Band, target: Vector2i) -> void:
	_clear_orders(b)
	if b.camped:
		_log("Break camp before moving.")
		return
	var path := _find_path(b, target)
	if path.is_empty():
		return
	var start := b.pos
	b.path = path
	_advance(b)
	if b.kind != "warrior":
		for w in b.tribe.bands:
			if w != b and w.kind == "warrior" and w.pos == start and w.path.is_empty() and w.mp > 0 and not w.camped and w.training == 0:
				w.path = path.duplicate()
				_advance(w)
	if b == selected:
		_focus(b.pos)


## Walk along the queued route as far as movement allows this turn.
func _advance(b: Band) -> void:
	while not b.path.is_empty():
		var nxt: Vector2i = b.path[0]
		var final := b.path.size() == 1
		var ai := _animal_at(nxt)
		if ai >= 0:
			if final and b.mp > 0 and b.kind != "scout" and b.kind != "leader":
				_hunt(b, ai)
				b.mp = maxi(0, b.mp - 1) if _leader_skill(b, "momentum") else 0  # Leader skill Momentum
			elif final and b.kind == "leader" and b.tribe == player:
				_log("A War Chief can't hunt on its own: it needs units in its stack.")
			elif not final and not b.tribe.is_ai:
				_log("An animal blocks the route.")
			b.path.clear()
			return
		var other := _band_at(nxt)
		if other != null and other != b and other.tribe != b.tribe:
			b.path.clear()
			if final and b.tribe == player and other == _camp_target(other.tribe) and (other.tribe.met or not other.tribe.minor):
				_ask_raid.call_deferred(other.tribe)
			return
		if final and other != null and other != b and other.tribe == b.tribe and not b.hearth and b.kind != "leader" and _stack_size(nxt, b.tribe) >= _stack_limit_at(nxt, b.tribe):
			if b.tribe == player:
				_log("That hex already holds %d of your units." % _stack_limit_at(nxt, b.tribe))
			b.path.clear()
			return
		if final and b.kind == "leader" and _has_leader_at(nxt, b.tribe):
			if b.tribe == player:
				_log("That stack already has a War Chief.")
			b.path.clear()
			return
		var cost := _step_cost(b, b.pos, nxt)
		if b.mp >= cost:
			b.mp -= cost
		elif b.mp == b.max_mp() and b.mp > 0:
			b.mp = 0
		else:
			return
		var from := b.pos
		b.pos = nxt
		b.path.remove_at(0)
		_walk_band(b, from, nxt)
		_on_enter(b)
	if b.path.is_empty() and b.camp_at == b.pos and not b.camped:
		_arrive_camp(b)


# ---------------------------------------------------------------- standing orders

## Ends fortify and auto explore (a new order replaces them).
func _clear_orders(b: Band) -> void:
	b.camp_at = Vector2i(-9999, -9999)
	b.fortified = false
	b.fortify_turns = 0
	b.heal_until = false
	b.exploring = false


## What on a newly explored hex is worth stopping auto explore for ("" = nothing).
func _interesting(h: Vector2i) -> String:
	var t: Dictionary = tiles[h]
	if t.poi != "" and not t.poi_used:
		return _poi_def(t.poi).get("name", "a special place")
	if t.curio != "":
		return GameData.CURIOS[t.curio].name
	# only the rare special resources: food and material resources are too common to stop for
	var res: String = t.get("res", "")
	if res != "" and GameData.RESOURCES.has(res) and GameData.RESOURCES[res].kind == "special" and _res_known(player, res):
		return GameData.RESOURCES[res].name
	return ""


func _stop_exploring(b: Band, why: String) -> void:
	b.exploring = false
	b.path.clear()
	if b.tribe == player:
		_log("[color=#fd8]Auto explore stopped: %s.[/color] The %s awaits orders." % [why, GameData.UNITS[b.kind].name])
		_float_text(b.vis + Vector2(0, -30), "Explore stopped", Color(1.0, 0.85, 0.45))


## Why an exploring unit should stop before going on ("" = carry on). Dangers that were
## already in sight when the order was given are ignored until they leave sight.
func _explore_danger(b: Band) -> String:
	var now := _explore_sightings(b)
	var ignore: Array[String] = []
	for k in b.explore_ignore:
		if now.has(k):
			ignore.append(k)
	b.explore_ignore = ignore
	for k in now:
		if not ignore.has(k):
			return now[k]
	return ""


## Everything that would stop auto explore right now: key -> reason.
func _explore_sightings(b: Band) -> Dictionary:
	var out := {}
	if b.health < 50.0:
		out["wounded"] = "wounded (%d health)" % int(b.health)
	var r := _vision(b)
	for a in animals:
		if a.kind == "wolves" and Hex.distance(a.pos, b.pos) <= r and visible_tiles.has(a.pos):
			out["wolves"] = "wolves in sight"
	for t in tribes:
		if t == b.tribe or (t.minor and t.attitude() != "Hostile"):
			continue
		for o in t.bands:
			if Hex.distance(o.pos, b.pos) <= r and visible_tiles.has(o.pos):
				out["tribe:" + t.tribe_name] = "%s in sight" % t.tribe_name
	return out


## One turn of auto explore: head for the nearest explored hex at the edge of the unknown.
func _auto_explore(b: Band) -> void:
	for step in 3:
		if not b.exploring or b.mp <= 0:
			return
		var danger := _explore_danger(b)
		if danger != "":
			_stop_exploring(b, danger)
			return
		var target := _explore_target(b)
		if target == b.pos:
			_stop_exploring(b, "nothing more to explore within reach")
			return
		var path := _find_path(b, target)
		if path.is_empty():
			_stop_exploring(b, "nothing more to explore within reach")
			return
		b.path = path
		var before := b.mp
		_advance(b)
		_compute_visible()
		if b.mp == before:
			return  # blocked this turn; try again next turn
	if b.exploring:
		var danger := _explore_danger(b)
		if danger != "":
			_stop_exploring(b, danger)


## Nearest reachable explored hex that borders unexplored land (b.pos if there is none).
## Breadth-first over walkable hexes; ties are broken at random so units fan out.
func _explore_target(b: Band) -> Vector2i:
	var seen := {b.pos: true}
	var frontier: Array[Vector2i] = [b.pos]
	var claimed := {}
	for o in player.bands:
		if o != b and o.exploring and not o.path.is_empty():
			claimed[o.path[o.path.size() - 1]] = true
	while not frontier.is_empty():
		var hits: Array[Vector2i] = []
		var nxt: Array[Vector2i] = []
		for h in frontier:
			for n in Hex.neighbors(h):
				if seen.has(n) or not tiles.has(n):
					continue
				seen[n] = true
				if not tiles[n].explored:
					if h != b.pos and not claimed.has(h) and not hits.has(h):
						hits.append(h)
					continue
				if _walkable(n, b) and (_band_at(n) == null or _band_at(n) == b or not _occupied(n)):
					nxt.append(n)
		if not hits.is_empty():
			return hits[rng.randi() % hits.size()]
		frontier = nxt
	return b.pos


## Disband asks first: it can't be undone.
func _ask_disband(b: Band) -> void:
	var nm: String = GameData.UNITS[b.kind].name
	var clan: Band = player.hearth()
	_show_event({"title": "Disband the %s?" % nm, "silent": true,
		"text": "The unit is dissolved. %s" % ("Its people go back to the Clan." if clan else "There is no Clan to take them in, so they are lost."),
		"choices": [
			{"label": "Disband", "desc": "can't be undone.", "fn": func():
				if clan:
					clan.population += b.population
					_auto_assign(player)
				player.bands.erase(b)
				if selected == b:
					selected = null
				_log("The %s is disbanded%s." % [nm, " and its people rejoin the Clan" if clan else ""])
				_compute_visible()},
			{"label": "Keep it", "desc": "the unit stays.", "fn": func(): pass},
		]})


# ---------------------------------------------------------------- animation

func _seen(h: Vector2i) -> bool:
	return visible_tiles.has(h)


## Queue a visual step for a band or animal. Off-screen movement snaps instantly.
func _walk_band(b: Band, from: Vector2i, to: Vector2i) -> void:
	if b.tribe == player or _seen(from) or _seen(to):
		b.vq.append(Hex.to_pixel(to))
	else:
		b.vq.clear()
		b.vis = Hex.to_pixel(to)


func _walk_animal(a: Dictionary, from: Vector2i, to: Vector2i) -> void:
	if _seen(from) or _seen(to):
		a.vq.append(Hex.to_pixel(to))
	else:
		a.vq.clear()
		a.vis = Hex.to_pixel(to)


func _animate(delta: float) -> void:
	var speed := Hex.SIZE * sqrt(3.0) / STEP_TIME * float(GameSettings.get_value("anim_speed"))
	if Input.is_key_pressed(KEY_SHIFT):
		speed *= 4.0
	for b in _all_bands():
		_step_visual(b, delta * speed)
	for a in animals:
		var q: Array = a.vq
		if q.is_empty():
			continue
		var target: Vector2 = q[0]
		a.vis = (a.vis as Vector2).move_toward(target, delta * speed)
		if (a.vis as Vector2).distance_to(target) < 0.5:
			q.pop_front()
	for e in effects:
		e.t += delta * (4.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	effects = effects.filter(func(e): return e.t < e.dur)


func _step_visual(b: Band, dist: float) -> void:
	if b.vq.is_empty():
		return
	b.vis = b.vis.move_toward(b.vq[0], dist)
	if b.vis.distance_to(b.vq[0]) < 0.5:
		b.vq.pop_front()


## Start building an outpost on the unit's hex (it works OUTPOST_TURNS turns there).
func _start_outpost(b: Band) -> void:
	_clear_orders(b)
	b.path.clear()
	b.mp = 0
	b.outpost_turns = OUTPOST_TURNS
	if b.tribe == player:
		_log("The %s starts building an outpost (%d turns)." % [GameData.UNITS[b.kind].name, OUTPOST_TURNS])


func _finish_outpost(b: Band) -> void:
	if _outpost_owner(b.pos) != null:
		return
	tiles[b.pos]["outpost"] = tribes.find(b.tribe)
	_claim_outpost_land(b.pos, b.tribe)
	for ci in cities.size():
		if cities[ci].owner == b.tribe:
			_attach_touching_outposts(ci)
	if b.tribe == player:
		_log("[color=#ffd27a]An outpost now claims this land.[/color] Other peoples can't camp here or build outposts within 2 hexes.")
		_float_text(b.vis + Vector2(0, -40), "Outpost!", Color(1.0, 0.85, 0.45))
		if not player.flags.has("first_outpost"):
			player.flags["first_outpost"] = true
			_milestone("The first outpost", "camp")


## An outpost is destroyed: an enemy unit walked into it, or its defenders lost a fight on it.
func _destroy_outpost(h: Vector2i, by: Tribe) -> void:
	var owner := _outpost_owner(h)
	if owner == null:
		return
	tiles[h]["outpost"] = -1
	if tiles[h].get("attached", -1) < 0:
		_release_claims(_outpost_src(h))  # an attached outpost's land stays with its settlement
	tiles[h].erase("attached")
	if owner == player:
		_log("[color=#f88]The %s destroyed your outpost.[/color]" % by.tribe_name)
		_toast("Outpost destroyed!")
	elif by == player:
		_log("Your unit tore down the %s outpost." % owner.tribe_name)
		owner.relation -= 15.0
	if _seen(h):
		_float_text(Hex.to_pixel(h) + Vector2(0, -40), "Outpost destroyed", Color(1.0, 0.5, 0.4))


func _on_enter(b: Band) -> void:
	if not b.hearth and b.kind != "leader":
		var oo := _outpost_owner(b.pos)
		if oo != null and oo != b.tribe:
			_destroy_outpost(b.pos, b.tribe)
	if b.tribe == player:
		var new_tiles := 0
		var found := ""
		for t in Hex.in_range(b.pos, _vision(b)):
			if tiles.has(t) and not tiles[t].explored:
				tiles[t].explored = true
				new_tiles += 1
				if found == "":
					found = _interesting(t)
		if b.exploring and found != "":
			_stop_exploring(b, "found %s" % found)
		player.heritage["wayfinding"] += new_tiles * 0.2 * (2.0 if player.civ == "norse" else 1.0)
		_tech_gain_map(player, GameData.TECH_EXPLORE_PER_HEX, "Exploring", Vector2i(-9999, -9999), float(new_tiles))
		_gain_xp(b, new_tiles * (0.5 if b.kind == "scout" else 0.25))
	else:
		b.tribe.heritage["wayfinding"] += 0.3 * (2.0 if b.tribe.civ == "norse" else 1.0)
		b.tribe.stats.explored += 2
		_tech_gain_map(b.tribe, GameData.TECH_EXPLORE_PER_HEX, "Exploring", Vector2i(-9999, -9999), 2.0)
	var tile: Dictionary = tiles[b.pos]
	if tile.mat != "":
		var md: Dictionary = GameData.MATERIALS[tile.mat]
		var amount := 6 if tile.mat == "clay" and b.tribe.civ == "mesopotamia" else 3
		b.tribe.materials[tile.mat] += amount
		if b.tribe == player:
			_log("[color=#ddb]Collected %d %s.[/color]" % [amount, md.name])
			_float_text(Hex.to_pixel(b.pos) + Vector2(0, -16), "+%d %s" % [amount, md.name], md.color.lightened(0.3), STEP_TIME * b.vq.size())
		tile.mat = ""
	if tile.curio != "":
		var cd: Dictionary = GameData.CURIOS[tile.curio]
		if GameData.TECH_FIND_CURIO.has(tile.curio):
			_tech_gain_map(b.tribe, GameData.TECH_FIND_CURIO[tile.curio], "Finds", b.pos)
		var cfood: float = cd.food * (2.0 if b.tribe.lv("agrarian") >= 3 else 1.0) * (2.0 if b.tribe.leader_id() == "hatshepsut" else 1.0)
		b.tribe.income += cfood
		b.tribe.heritage[cd.heritage] += cd.amount
		if b.tribe == player:
			_log("[color=#9f9]Found %s:[/color] +%d food, +%d %s" % [cd.name, cfood, cd.amount, GameData.HERITAGE[cd.heritage].name])
			_float_text(Hex.to_pixel(b.pos), "+%d food" % cfood, Color(0.6, 1.0, 0.5), STEP_TIME * b.vq.size())
		tile.curio = ""
	_check_poi(b)


func _check_poi(b: Band) -> void:
	for t in Hex.in_range(b.pos, 1):
		if not tiles.has(t):
			continue
		var tile: Dictionary = tiles[t]
		if tile.poi == "" or tile.poi_used:
			continue
		var p: Dictionary = _poi_def(tile.poi)
		tile.poi_used = true
		if GameData.TECH_FIND_POI.has(tile.poi):
			_tech_gain_map(b.tribe, GameData.TECH_FIND_POI[tile.poi], "Finds", t)
		var parts: Array[String] = []
		if p.has("heritage"):
			var amt: float = p.amount
			if b.tribe.lv("spiritual") >= 2:
				amt *= 1.5
			if b.tribe.knows("rituals"):
				amt *= 1.5
			if b.tribe.leader_id() == "ramesses":
				amt *= 1.5
			if b.tribe.belief == "sky_father":
				amt += 5.0
			b.tribe.heritage[p.heritage] += amt
			parts.append("+%d %s" % [amt, GameData.HERITAGE[p.heritage].name])
		if p.has("pop"):
			b.population += p.pop
			parts.append("+%d Population" % p.pop)
		if b.tribe == player:
			_log("[color=#9f9]Discovered %s:[/color] %s" % [p.name, ", ".join(parts)])
			_milestone("Discovered the %s" % p.name, "explore")
		elif tile.explored:
			_log("[color=#f99]%s claimed the %s.[/color]" % [b.tribe.tribe_name, p.name])


## Why the chosen units can't be merged ("" = they can).
## Why the chosen units can't join the Clan ("" = they can).
func _merge_block(list: Array) -> String:
	var camp: Band = null
	var joiners := 0
	for u in list:
		if u.hearth:
			camp = u
		else:
			joiners += 1
	if camp == null:
		for u in _stack_at(selected.pos if selected else Vector2i(-9999, -9999), player):
			if u.hearth:
				camp = u
	if camp == null:
		return "The Clan must be on this hex."
	if joiners == 0:
		return "Select the units that should join the camp."
	for u in list:
		if u.training > 0:
			return "A unit is still training."
	return ""


func _merge_selected() -> void:
	if _merge_block(multi) != "":
		return
	var into: Band = null
	for u in _stack_at(selected.pos, player):
		if u.hearth:
			into = u
	for u in multi.duplicate():
		if u != into:
			_merge(u, into)
	selected = into
	multi = [into]
	_refresh()


func _build_stack_bar() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	stack_bar = PanelContainer.new()
	stack_bar.theme = _make_theme()
	stack_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	stack_bar.offset_left = 264
	stack_bar.offset_right = -284
	stack_bar.offset_top = -236
	stack_bar.offset_bottom = -128
	stack_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stack_bar.visible = false
	layer.add_child(stack_bar)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 8)
	stack_bar.add_child(m)
	# many units scroll sideways instead of pushing the bar over the Civilization panel
	# the buttons stay fixed on the right
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	m.add_child(row)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sc)
	stack_cards = HBoxContainer.new()
	stack_cards.add_theme_constant_override("separation", 8)
	sc.add_child(stack_cards)
	stack_side = VBoxContainer.new()
	stack_side.add_theme_constant_override("separation", 4)
	stack_side.custom_minimum_size = Vector2(150, 0)
	row.add_child(stack_side)
	unit_panel.resized.connect(_place_bottom_bars)
	_place_bottom_bars()


## Keeps the unit panel and the stack bar above it clear of the Civilization panel, and the
## stack bar just above the unit panel (which grows upwards when its text needs more room).
func _place_bottom_bars() -> void:
	if unit_panel == null or stack_bar == null:
		return
	var right := -368.0 if drawer_open else -284.0
	unit_panel.offset_right = right
	stack_bar.offset_right = right
	var top := unit_panel.get_global_rect().position.y - unit_panel.get_viewport_rect().size.y
	stack_bar.offset_bottom = minf(top, -122.0) - 6
	stack_bar.offset_top = stack_bar.offset_bottom - 108


func _refresh_stack_bar() -> void:
	if stack_bar == null:
		return
	# keep the multi-selection valid: always contains the selected unit, all on its hex
	if selected == null or not player.bands.has(selected) or game_over:
		multi = []
		stack_bar.visible = false
		return
	_clean_groups(player)
	multi = multi.filter(func(u): return player.bands.has(u) and u.pos == selected.pos)
	if not multi.has(selected):
		multi = [selected]
	var stack := _stack_at(selected.pos, player)
	stack.sort_custom(func(a, b): return a.hearth and not b.hearth)  # the Clan first, apart from the units
	stack_bar.visible = stack.size() > 1 and not camp_open
	if not stack_bar.visible:
		return
	_clear(stack_cards)
	_clear(stack_side)
	var title := _small_label("UNITS %d/%d\nClick: this unit (or its group)\nCtrl/Shift: add/remove" % [_stack_size(selected.pos, player), _stack_limit_at(selected.pos, player)], 11, Color(0.85, 0.68, 0.38))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	stack_cards.add_child(title)
	for u in stack:
		var card := Button.new()
		card.toggle_mode = true
		card.button_pressed = multi.has(u)
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(150, 88)
		# selected units get a bright gold frame, the others are dimmed
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			var on: bool = st in ["pressed", "hover_pressed"]
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.36, 0.27, 0.14) if on else Color(0.14, 0.12, 0.1)
			if st.begins_with("hover"):
				sb.bg_color = sb.bg_color.lightened(0.08)
			sb.border_color = Color(1.0, 0.82, 0.35) if on else Color(0.4, 0.34, 0.26)
			sb.set_border_width_all(3 if on else 1)
			sb.set_corner_radius_all(6)
			sb.content_margin_left = 8
			sb.content_margin_top = 4
			card.add_theme_stylebox_override(st, sb)
		if u.hearth:
			for st in ["normal", "hover", "pressed", "hover_pressed"]:
				var cs: StyleBoxFlat = card.get_theme_stylebox(st).duplicate()
				cs.bg_color = Color(0.13, 0.18, 0.22) if not st.contains("pressed") else Color(0.2, 0.32, 0.4)
				if not st.contains("pressed"):
					cs.border_color = Color(0.4, 0.55, 0.65)
				card.add_theme_stylebox_override(st, cs)
		card.add_theme_color_override("font_color", Color(0.6, 0.56, 0.5))
		card.add_theme_color_override("font_pressed_color", Color(1.0, 0.95, 0.82))
		card.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.95, 0.82))
		var nm: String = "Clan · civilian" if u.hearth else _unit_name(u)
		var line2 := "%d people" % u.population
		if not u.hearth:
			line2 = "Level %d" % u.level + ("" if u.population == 1 else " · %d people" % u.population)
			if u.kind == "leader":
				line2 = "Level %d" % u.level
		if u.training > 0:
			line2 += " · training"
		card.text = "%s\n%s\n\n" % [nm, line2]
		var portrait := _unit_portrait(u)
		if portrait:
			card.icon = portrait
			card.custom_minimum_size = Vector2(176, 88)
			card.add_theme_constant_override("icon_max_width", 64)
			card.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if portrait else VERTICAL_ALIGNMENT_TOP
		var bars := Control.new()
		bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.set_anchors_preset(Control.PRESET_FULL_RECT)
		var uu: Band = u
		bars.draw.connect(func():
			var w := bars.size.x - 16
			var y := bars.size.y - 24
			bars.draw_rect(Rect2(8, y, w, 5), Color(0, 0, 0, 0.6))
			var hc := Color(0.4, 0.85, 0.3) if uu.health >= 70 else (Color(0.95, 0.8, 0.25) if uu.health >= 40 else Color(0.95, 0.3, 0.25))
			bars.draw_rect(Rect2(8, y, w * uu.health / 100.0, 5), hc)
			if not uu.hearth:
				bars.draw_rect(Rect2(8, y + 9, w, 5), Color(0, 0, 0, 0.6))
				bars.draw_rect(Rect2(8, y + 9, w * _xp_frac(uu), 5), Color(0.45, 0.75, 1.0))
				if uu.kind == "leader":
					Art.level_stars(bars, Vector2(bars.size.x - 40, 13), uu.level, 4.0, true, 6)
				else:
					Art.level_stars(bars, Vector2(bars.size.x - 26, 13), uu.level, 6.0))
		card.add_child(bars)
		card.pressed.connect(func():
			if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT):
				if multi.has(uu) and multi.size() > 1:
					multi.erase(uu)
					if selected == uu:
						selected = multi[0]
				elif not multi.has(uu):
					multi.append(uu)
			else:
				selected = uu
				multi = _group_of(uu)  # a grouped unit's card selects its whole group
			_refresh())
		stack_cards.add_child(card)
		if u.hearth:
			stack_cards.add_child(VSeparator.new())
	var col := stack_side
	var all := Button.new()
	all.text = "Select all"
	all.focus_mode = Control.FOCUS_NONE
	all.pressed.connect(func():
		multi = stack.duplicate()
		_refresh())
	col.add_child(all)
	var mb := Button.new()
	var why := _merge_block(multi)
	var joiners := multi.filter(func(u): return not u.hearth).size()
	mb.text = "Join the Clan (%d)" % joiners
	mb.disabled = why != ""
	mb.tooltip_text = why if why != "" else "The selected units go back into the camp's pool of people. Their experience and abilities are lost."
	mb.focus_mode = Control.FOCUS_NONE
	mb.pressed.connect(_merge_selected)
	col.add_child(mb)
	var gb := Button.new()
	gb.focus_mode = Control.FOCUS_NONE
	if selected.group != 0:
		gb.text = "Split group [Shift+G]"
		gb.tooltip_text = _action_tip("ungroup") + "\nTo take out only one unit: click its card, then Take out."
		gb.pressed.connect(func(): _on_action("ungroup"))
	else:
		gb.text = "Group [G]"
		var gwhy := _group_block(selected)
		gb.disabled = gwhy != ""
		gb.tooltip_text = _action_tip("group") + ("" if gwhy == "" else "\n\nNot possible: " + gwhy)
		gb.pressed.connect(func(): _on_action("group"))
	col.add_child(gb)
	if selected.group != 0:
		col.add_child(_small_label("Grouped: %d units act as one" % _group_of(selected).size(), 11, Color(0.95, 0.85, 0.55)))
	elif multi.size() > 1:
		col.add_child(_small_label("The %d selected move together" % multi.size(), 11, Color(0.75, 0.7, 0.62)))


## Portrait for a unit's card (art/units/<set>_portrait.png), or null for the plain card.
func _unit_portrait(u: Band) -> Texture2D:
	if u.hearth:
		return Assets.texture("unit", "clan_woman_portrait")
	var set_id: String = Art.UNIT_SPRITES.get(u.kind, "")
	if set_id == "":
		return null
	return Assets.texture("unit", str(Art.unit_meta(set_id).get("portrait", set_id + "_portrait")))


func _stack_at(h: Vector2i, t: Tribe) -> Array[Band]:
	var out: Array[Band] = []
	for b in t.bands:
		if b.pos == h:
			out.append(b)
	return out


func _xp_frac(b: Band) -> float:
	var table := _xp_table(b)
	if b.level >= table.size():
		return 1.0
	var lo: float = 0.0 if b.level == 0 else table[b.level - 1]
	return clampf((b.xp - lo) / (table[b.level] - lo), 0.0, 1.0)


## How many units may share a hex. Starts at 3; meant to grow with technology later.
func _stack_limit(_t: Tribe) -> int:
	return STACK_LIMIT


## Units allowed on hex h: the stack limit, +1 when a Leader with Retinue stands there.
func _stack_limit_at(h: Vector2i, t: Tribe) -> int:
	for u in t.bands:
		if u.kind == "leader" and u.pos == h and u.perks.has("retinue"):
			return STACK_LIMIT + 1
	return STACK_LIMIT


func _has_leader_at(h: Vector2i, t: Tribe) -> bool:
	return t.bands.any(func(u): return u.kind == "leader" and u.pos == h)


## Select a unit together with the rest of its stack that can still act this turn.
## The Clan (civilian) is selected on its own; military units together.
func _select_stack(b: Band) -> void:
	selected = b
	multi = [b]
	if b.group != 0:
		multi = _group_of(b)  # a group is selected as one unit; units on their own are selected alone


# ---------------------------------------------------------------- groups
## Units in the same group as b on its hex ([b] when on its own).
func _group_of(b: Band) -> Array:
	if b.group == 0:
		return [b]
	return b.tribe.bands.filter(func(u): return u.group == b.group and u.pos == b.pos)


## Why the units on b's hex can't be grouped ("" = they can).
func _group_block(b: Band) -> String:
	if b.hearth:
		return "The Clan is not a military unit (its escort protects it without grouping)."
	var mates: Array = _stack_at(b.pos, b.tribe).filter(func(u): return not u.hearth and u.training == 0 and not u.camped)
	if mates.size() < 2:
		return "Needs at least two units on the same hex."
	if mates.all(func(u): return u.group != 0 and u.group == b.group):
		return "Already one group."
	return ""


func _make_group(b: Band) -> void:
	var t: Tribe = b.tribe
	var gid := t.next_group
	t.next_group += 1
	var mates: Array = _stack_at(b.pos, t).filter(func(u): return not u.hearth and u.training == 0 and not u.camped)
	var mp := 999
	for u in mates:
		mp = mini(mp, u.mp)
	for u in mates:
		u.group = gid
		u.mp = mp  # the group has what its most tired unit has left
		u.path.clear()
		_clear_orders(u)
		u.skipped = false
	selected = b
	multi = mates.duplicate()
	_log("%d units form a group: they move and take orders as one unit." % mates.size())


## Split b's group: all = every unit goes on its own; otherwise only b leaves.
func _ungroup(b: Band, all: bool) -> void:
	var mates := _group_of(b)
	if all:
		for u in mates:
			u.group = 0
		_log("The group splits up: %d units on their own." % mates.size())
	else:
		b.group = 0
		_log("The %s leaves the group." % GameData.UNITS[b.kind].name)
	_clean_groups(b.tribe)
	selected = b
	multi = [b]


## Groups of one (or whose units ended up apart) are dissolved.
func _clean_groups(t: Tribe) -> void:
	var count := {}
	for u in t.bands:
		if u.group != 0:
			var k := "%d|%d,%d" % [u.group, u.pos.x, u.pos.y]
			count[k] = count.get(k, 0) + 1
	for u in t.bands:
		if u.group != 0 and (count["%d|%d,%d" % [u.group, u.pos.x, u.pos.y]] < 2 or u.hearth or u.training > 0):
			u.group = 0


## The simple standing orders, for the other units of a group.
func _order_one(id: String, u: Band) -> void:
	match id:
		"skip":
			u.skipped = true
		"fortify", "heal":
			if u.training == 0:
				_clear_orders(u)
				u.fortified = true
				u.heal_until = id == "heal"
				u.path.clear()
				u.mp = 0


## Military/scout units on a hex. The Clan is a civilian and a Leader takes no slot: neither counts.
func _stack_size(h: Vector2i, t: Tribe) -> int:
	var n := 0
	for b in t.bands:
		if b.pos == h and not b.hearth and b.kind != "leader":
			n += 1
	return n


func _merge(b: Band, into: Band) -> void:
	var total := into.population + b.population
	into.health = (into.health * into.population + b.health * b.population) / float(total)
	into.population = total
	into.herds += b.herds
	into.hearth = into.hearth or b.hearth
	var moved := b.mp < b.max_mp() or into.mp < into.max_mp()
	into.mp = mini(into.mp, b.mp)
	if moved:
		into.skipped = true  # a group that has already walked this turn ends its turn when it merges
	b.tribe.bands.erase(b)
	if selected == b:
		selected = into
	if b.tribe == player:
		_log("The %s rejoins the Clan: %d people in the pool%s." % [GameData.UNITS[b.kind].name.to_lower(), total, " (its experience is lost)" if b.xp > 0 else ""])


## One person leaves a group (usually the Clan) as an individual unit.
func _split(b: Band) -> void:
	if b.kind != "band" or (b.camped and not b.hearth):
		_log("Only the Clan or a group can send someone out.")
		return
	if b.population < 2:
		_log("Needs at least 2 people: one stays, one goes.")
		return
	var spot := Vector2i(-9999, -9999)
	if _stack_size(b.pos, b.tribe) < _stack_limit_at(b.pos, b.tribe):
		spot = b.pos
	for n in Hex.neighbors(b.pos):
		if spot.x != -9999:
			break
		if _passable(n) and not _occupied(n):
			spot = n
	if spot.x == -9999:
		_log("No room: this hex is full and there is no free hex next to it.")
		return
	var nb := Band.new(b.tribe, spot, 1)
	b.population -= 1
	nb.health = b.health
	nb.vis = b.vis
	if spot != b.pos:
		nb.vq.append(Hex.to_pixel(spot))
		nb.mp = 0
	elif b.camped:
		nb.mp = nb.max_mp()
	else:
		nb.mp = b.mp
	b.tribe.bands.append(nb)
	if b.camped:
		_auto_assign(b.tribe)
	_on_enter(nb)
	selected = nb
	multi = [nb]
	_log("One of the tribe sets out as a hunter." if spot == b.pos else "One of the tribe sets out as a hunter, on the next hex (this one is full).")


# ================================================================ hunting, taming, camps

## Wound damage for one hunt/fight. Bigger bands spread the blows.
## Wound damage for one hunt/fight. Bigger bands spread the blows; skills and weapons reduce it.
func _roll_damage(b: Band, kind: String, success: bool, r: RandomNumberGenerator) -> float:
	var t: Tribe = b.tribe
	var danger: float = GameData.ANIMALS[kind].danger
	var people := 0
	for u in t.bands:
		if u.pos == b.pos and not u.camped:
			people += u.population
	var size_factor := clampf(6.0 / (maxi(people, b.population) + 2.0), 0.5, 1.5)
	var mult := 1.0
	if t.lv("martial") >= 2:
		mult *= 0.75
	if t.knows("hunting"):
		mult *= 0.8
	if t.leader_id() == "harald":
		mult *= 0.8
	if t.leader_id() == "gilgamesh" and kind in ["bison", "mammoth", "wolves"]:
		mult *= 0.5
	if t == player:
		mult *= diff.danger
	return danger * r.randf_range(0.5, 1.2) * (1.0 if success else 1.6) * size_factor * mult


## Apply wounds. A badly wounded band (below 30 health) loses someone.
## A rare critical failure kills someone outright. Returns people lost.
func _wound(b: Band, dmg: float, kind: String, success: bool, r: RandomNumberGenerator) -> int:
	var t: Tribe = b.tribe
	var lost := 0
	dmg /= 1.0 + GameData.LEVEL_HP * b.level  # each star: +10 % health, so the same blow hurts less
	b.health = maxf(0.0, b.health - dmg)
	var no_crit: bool = t.lv("craft") >= 4 or (_healer_on(t) and b.hearth)
	if not success and not no_crit and r.randf() < GameData.ANIMALS[kind].danger / 200.0:
		lost += 1
	if b.health < 30.0:
		lost += 1
		b.health += 20.0
	lost = mini(lost, b.population - 1)
	if r == rng and lost > 0:
		_lose_people(b, lost)
	return lost


## People die: morale drops (less with burial rites, which also give Spiritual).
func _lose_people(b: Band, n: int) -> void:
	var t: Tribe = b.tribe
	b.population -= n
	_tech_gain_map(t, GameData.TECH_PERSON_LOST, "The dead", Vector2i(-9999, -9999), float(n))
	var cost := 6.0 * n
	if t.knows("rituals"):
		t.heritage["spiritual"] += 5.0 * n
		cost *= 0.5
	if t.belief == "ancestors":
		cost *= 0.5
	t.morale -= cost


func _healer_on(t: Tribe) -> bool:
	return t.camp_structures.get("medicine", 0) > 0


func _carry_share(t: Tribe, at: Vector2i) -> float:
	var h := t.hearth()
	if h == null:
		return 1.0
	var d := Hex.distance(at, h.pos)
	return clampf(1.0 - HUNT_LOSS_PER_HEX * (d - HUNT_HOME_RANGE), HUNT_MIN_SHARE, 1.0)


func _hunt_preview(b: Band, kind: String) -> Array:
	var sim := RandomNumberGenerator.new()
	sim.seed = 12345
	var p := _win_chance(b, kind)
	var dmg_sum := 0.0
	var losses := 0
	for i in 200:
		var ok := sim.randf() < p
		var dmg := _roll_damage(b, kind, ok, sim)
		dmg_sum += dmg
		var crit: bool = not ok and sim.randf() < GameData.ANIMALS[kind].danger / 200.0
		if crit or b.health - dmg < 30.0:
			losses += 1
	return [p, dmg_sum / 200.0, losses / 200.0]


func _hunt(b: Band, idx: int) -> void:
	var a: Dictionary = animals[idx]
	var ad: Dictionary = GameData.ANIMALS[a.kind]
	var mine: bool = b.tribe == player
	var success := rng.randf() < _win_chance(b, a.kind)
	var dmg := _roll_damage(b, a.kind, success, rng)
	var lost := _wound_stack(b, dmg, a.kind, success, rng)  # the whole stack hunts and shares the wounds
	var shown := mine or _seen(a.pos)
	if shown:
		_hunt_effect(b, a, success)
	var delay := STEP_TIME * b.vq.size() + 0.6
	var food: float = ad.food
	if a.kind in ["bison", "mammoth"] and b.tribe.lv("martial") >= 4:
		food *= 1.5
	if b.tribe.leader_id() == "harald":
		food *= 1.5
	if a.kind == "wolves" and b.tribe.leader_id() == "gilgamesh":
		food *= 2.0
	var share := _carry_share(b.tribe, a.pos)
	var spoiled := food * (1.0 - share)
	food *= share
	_gain_xp_stack(b, (4.0 + ad.food / 10.0) if success else 3.0)
	_tech_gain_map(b.tribe, GameData.TECH_HUNT_WIN if success else GameData.TECH_HUNT_LOSS, "Hunting & fighting", a.pos if shown else Vector2i(-9999, -9999))
	if success:
		b.tribe.stats.hunts += 1
		if a.kind == "mammoth":
			b.tribe.flags["mammoths"] = b.tribe.flags.get("mammoths", 0) + 1
		animals.remove_at(idx)
		b.tribe.income += food
		b.tribe.heritage["martial"] += ad.food * 0.4
		b.tribe.materials["bone"] += ad.bone
		b.tribe.materials["hide"] += ad.hide
		if a.kind == "wolves":
			b.tribe.flags["wolves_killed"] = true
		if mine and a.kind in ["mammoth", "wolves"]:
			_unlock("mammoth" if a.kind == "mammoth" else "wolves")
		if mine and a.kind in ["mammoth", "bison"] and not b.tribe.flags.has("first_" + a.kind):
			b.tribe.flags["first_" + a.kind] = true
			_milestone("First %s brought down" % ad.name.to_lower(), "hunt")
		if mine:
			_log("[color=#fc8]Successful hunt: %s brought down! +%d food%s, +%d bone, +%d hide, %d wounds.[/color]" % [ad.name, food, " (%d lost on the long way to the Clan)" % int(spoiled) if spoiled >= 1.0 else "", ad.bone, ad.hide, int(dmg)])
	else:
		if mine:
			_log("[color=#f99]The %s hunt failed. %d wounds.[/color]" % [ad.name, int(dmg)])
		if ad.has("flee"):
			_animal_flee(a)
	if shown:
		var at := Hex.to_pixel(a.pos)
		if success:
			_float_text(at, "+%d food" % food, Color(0.6, 1.0, 0.5), delay)
			_float_text(at + Vector2(0, 18), "+%d bone  +%d hide" % [ad.bone, ad.hide], Color(0.95, 0.85, 0.65), delay + 0.25)
		else:
			_float_text(at, "Failed", Color(1.0, 0.8, 0.5), delay)
		if dmg >= 1.0:
			_float_text(Hex.to_pixel(b.pos) + Vector2(0, 18), "-%d health" % int(dmg), Color(1.0, 0.55, 0.4), delay + 0.3)
	if lost > 0:
		if mine:
			_log("[color=#f66]%d %s died of wounds.[/color]" % [lost, "hunter" if lost == 1 else "hunters"])
		if shown:
			_float_text(Hex.to_pixel(b.pos) + Vector2(0, 36), "-%d person" % lost, Color(1.0, 0.3, 0.3), delay + 0.6)


## Spears fly from the band to the animal, dust bursts on impact; the animal falls or bolts.
func _hunt_effect(b: Band, a: Dictionary, success: bool) -> void:
	var start := STEP_TIME * b.vq.size()   # wait until the band has arrived
	var from := Hex.to_pixel(b.pos)
	var to: Vector2 = a.vis
	# hunters face the prey and strike (rendered figures), lunging forward and back
	b.facing = Art.dir_index(to - from)
	b.anim = "attack"
	b.anim_t = Time.get_ticks_msec() / 1000.0 + start
	b.vq.append(from.lerp(to, 0.35))
	b.vq.append(from)
	for i in 3:
		effects.append({"type": "spear", "t": -(start + 0.15 + i * 0.12), "dur": 0.35,
			"from": from + Vector2(rng.randf_range(-10, 10), rng.randf_range(-12, 4)), "to": to + Vector2(rng.randf_range(-8, 8), rng.randf_range(-6, 6))})
	effects.append({"type": "dust", "t": -(start + 0.5), "dur": 0.6, "at": to})
	if success:
		effects.append({"type": "fall", "t": -start, "dur": start + 1.1, "at": to, "kind": a.kind})


func _tame(b: Band) -> void:
	if b.kind == "leader":
		return
	for i in animals.size():
		var a: Dictionary = animals[i]
		var ad: Dictionary = GameData.ANIMALS[a.kind]
		if not ad.has("tame") or Hex.distance(a.pos, b.pos) != 1:
			continue
		var chance := clampf(0.45 + b.tribe.heritage["pastoral"] / 80.0 + b.population * 0.03 + (0.15 if b.tribe.lv("pastoral") >= 1 else 0.0) + (0.2 if b.tribe.knows("hunting") else 0.0), 0.1, 0.95)
		b.mp = 0
		if b.tribe.belief == "totems":
			chance = minf(0.97, chance + 0.2)
		if b.tribe.civ == "mongols":
			chance = 1.0
		_gain_xp(b, 3.0)
		if rng.randf() < chance:
			animals.remove_at(i)
			b.herds += ad.tame
			_tech_gain_map(b.tribe, GameData.TECH_TAME, "Taming", b.pos)
			b.tribe.heritage["pastoral"] += 6.0
			if b.tribe == player:
				_log("[color=#9cf]You tamed the %s: +%d herds.[/color]" % [ad.name, ad.tame])
				_unlock("tamer")
				if not b.tribe.flags.has("tamed"):
					b.tribe.flags["tamed"] = true
					_milestone("First animals tamed: %s" % ad.name, "hunt")
		else:
			_animal_flee(a)
			if b.tribe == player:
				_log("The %s got away." % ad.name)
		return


func _adjacent_tameable(b: Band) -> bool:
	for a in animals:
		if GameData.ANIMALS[a.kind].has("tame") and Hex.distance(a.pos, b.pos) == 1:
			return true
	return false


func _deplete(area: Array[Vector2i], key: String, take: float, total: float) -> void:
	if total <= 0.0:
		return
	for t in area:
		var tile: Dictionary = tiles[t]
		tile[key] = maxf(0.0, tile[key] - take * tile[key] / total)
