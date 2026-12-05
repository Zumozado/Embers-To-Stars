extends "res://scripts/main_state.gd"
## The map: generation, terrain, rivers, resources, map queries, and the animals that roam it.

# ================================================================ map

func _generate_map() -> void:
	var mt: String = cfg.map_type
	var height := FastNoiseLite.new()
	height.seed = rng.randi()
	height.frequency = 0.08 if mt != "continents" else 0.07
	var moist := FastNoiseLite.new()
	moist.seed = rng.randi()
	moist.frequency = 0.1
	var water_lvl := -0.22
	var hill_lvl := 0.25
	var mount_lvl := 0.42
	var tundra_rows := 3
	var moist_bias := 0.0
	match mt:
		"continents":
			water_lvl = -0.08
		"pangaea":
			water_lvl = -0.35
		"rivers":
			moist_bias = 0.1
		"highlands":
			hill_lvl = 0.12
			mount_lvl = 0.36
		"frozen":
			tundra_rows = int(map_h * 0.33)
			moist_bias = -0.1
	var center := Vector2(map_w / 2.0, map_h / 2.0)
	for r in map_h:
		var q0 := -(r >> 1)
		for c in map_w:
			var h := Vector2i(q0 + c, r)
			var e := height.get_noise_2d(c, r)
			if mt == "pangaea":
				var d := (Vector2(c, r) - center) / center
				e += 0.25 - d.length() * 0.45
			elif mt == "highlands":
				e += 0.08
			var edge := mini(mini(c, map_w - 1 - c), mini(r, map_h - 1 - r))
			if edge < 2:
				e -= (2 - edge) * 0.35
			var m := moist.get_noise_2d(c, r) + moist_bias
			var terrain := "plains"
			if e < water_lvl:
				terrain = "water"
			elif e > mount_lvl:
				terrain = "mountain"
			elif e > hill_lvl:
				terrain = "hills"
			elif r <= tundra_rows or r >= map_h - 1 - tundra_rows:
				terrain = "tundra"
			elif m < -0.3:
				terrain = "desert"
			elif m > 0.18:
				terrain = "forest"
			elif m > -0.08:
				terrain = "grassland"
			var td: Dictionary = GameData.TERRAIN[terrain]
			tiles[h] = {
				"terrain": terrain,
				"game": td.game, "game_max": td.game,
				"plants": td.plants, "plants_max": td.plants,
				"poi": "", "poi_used": false, "curio": "", "explored": false,
				"elev": e, "river": false, "mat": "", "res": "",
			}
	_generate_rivers()
	map_rect = Rect2(Hex.to_pixel(tiles.keys()[0]), Vector2.ZERO)
	for h in tiles:
		map_rect = map_rect.expand(Hex.to_pixel(h))
	map_rect = map_rect.grow(Hex.SIZE)
	var keys := tiles.keys()
	var scale := float(map_w * map_h) / (42.0 * 28.0)
	for id in GameData.POI:
		var p: Dictionary = GameData.POI[id]
		_scatter(keys, int(round(p.count * scale)), p.terrains, func(t: Dictionary):
			t.poi = id
			if p.has("plant_mult"):
				t.plants_max *= p.plant_mult
				t.plants = t.plants_max)
	for id in GameData.NATURAL_WONDERS:
		_place_natural_wonder(id)
	_place_resources(scale)
	for id in GameData.CURIOS:
		var cd: Dictionary = GameData.CURIOS[id]
		_scatter(keys, int(round(cd.count * scale)), cd.terrains, func(t: Dictionary): t.curio = id)
	for id in GameData.MATERIALS:
		_place_material(id, int(round(GameData.MATERIALS[id].count * scale)))


func _generate_rivers() -> void:
	var vpos := {}     # vertex key -> pixel position
	var vhexes := {}   # vertex key -> hexes touching it
	var vnext := {}    # vertex key -> [[other vertex key, hexA, hexB], ...]
	for h in tiles:
		var c := Hex.to_pixel(h)
		for k in 6:
			var pa := Hex.corner_exact(c, k)
			var pb := Hex.corner_exact(c, (k + 1) % 6)
			var ka := Vector2i(roundi(pa.x * 2.0), roundi(pa.y * 2.0))
			var kb := Vector2i(roundi(pb.x * 2.0), roundi(pb.y * 2.0))
			vpos[ka] = pa
			if not vhexes.has(ka):
				vhexes[ka] = []
			if not vhexes[ka].has(h):
				vhexes[ka].append(h)
			var nb: Vector2i = h + Hex.DIRS[Hex.dir_of_edge(k)]
			if not tiles.has(nb):
				continue
			if not vnext.has(ka):
				vnext[ka] = []
			vnext[ka].append([kb, h, nb])
			if not vnext.has(kb):
				vnext[kb] = []
			vnext[kb].append([ka, h, nb])
	var height := func(v: Vector2i) -> float:
		var sum := 0.0
		for hh in vhexes[v]:
			sum += tiles[hh].elev
		return sum / vhexes[v].size()
	var wet := func(v: Vector2i) -> bool:
		for hh in vhexes[v]:
			if tiles[hh].terrain == "water":
				return true
		return false
	var starts: Array = []
	for v in vhexes:
		var high := false
		for hh in vhexes[v]:
			if tiles[hh].terrain in ["hills", "mountain"]:
				high = true
		if high and not wet.call(v) and vhexes[v].size() == 3:
			starts.append(v)
	starts.shuffle()
	var rivers := 0
	for start in starts:
		if rivers >= (18 if cfg.map_type == "rivers" else 9) * maxf(0.7, float(map_w * map_h) / (42.0 * 28.0)):
			break
		var cur: Vector2i = start
		var visited := {cur: true}
		var edges: Array = []
		var ok := false
		for step in 40:
			if wet.call(cur):
				ok = true
				break
			var best = null
			var bh := INF
			for e in vnext.get(cur, []):
				if visited.has(e[0]):
					continue
				var hv: float = height.call(e[0]) + rng.randf_range(0.0, 0.03)
				if hv < bh:
					bh = hv
					best = e
			if best == null or bh > height.call(cur) + 0.04:
				break
			edges.append(best)
			visited[best[0]] = true
			if river_edges.has(_ekey(best[1], best[2])):
				ok = true  # joined another river
				break
			cur = best[0]
		if not ok or edges.size() < 4:
			continue
		rivers += 1
		for e in edges:
			var key := _ekey(e[1], e[2])
			if river_edges.has(key):
				continue
			river_edges[key] = true
			var a: Vector2i = e[1]
			var b: Vector2i = e[2]
			river_segments.append([a, b])
			for hh in [a, b]:
				if tiles[hh].terrain != "water" and tiles[hh].terrain != "mountain" and not tiles[hh].river:
					tiles[hh].river = true
					# Fertile river land
					tiles[hh].game_max *= 1.3
					tiles[hh].game = tiles[hh].game_max
					tiles[hh].plants_max *= 1.5
					tiles[hh].plants = tiles[hh].plants_max


func _ekey(a: Vector2i, b: Vector2i) -> Vector4i:
	if a.x < b.x or (a.x == b.x and a.y < b.y):
		return Vector4i(a.x, a.y, b.x, b.y)
	return Vector4i(b.x, b.y, a.x, a.y)


## Pixel endpoints of the edge shared by two neighbouring hexes.
func _edge_points(a: Vector2i, b: Vector2i) -> PackedVector2Array:
	var d := b - a
	var i := Hex.DIRS.find(d)
	var k := (6 - i) % 6
	var c := Hex.to_pixel(a)
	return PackedVector2Array([Hex.corner_exact(c, k), Hex.corner_exact(c, (k + 1) % 6)])


func _scatter(keys: Array, count: int, terrains: Array, apply: Callable) -> void:
	var placed := 0
	var attempts := 0
	while placed < count and attempts < 2000:
		attempts += 1
		var t: Dictionary = tiles[keys[rng.randi() % keys.size()]]
		if t.poi != "" or t.curio != "" or t.mat != "" or t.get("res", "") != "" or not (t.terrain in terrains):
			continue
		apply.call(t)
		placed += 1


# ================================================================ map resources (Civ-style)

func _coastal(h: Vector2i) -> bool:
	for n in Hex.neighbors(h):
		if tiles.has(n) and tiles[n].terrain == "water":
			return true
	return false


func _res_fits(h: Vector2i, rd: Dictionary) -> bool:
	var t: Dictionary = tiles[h]
	if not GameData.TERRAIN[t.terrain].passable or t.poi != "" or t.get("res", "") != "":
		return false
	if rd.has("terrains") and not (t.terrain in rd.terrains):
		return false
	if rd.get("river", false) and not t.river:
		return false
	if rd.get("coast", false) and not _coastal(h):
		return false
	return true


## Resources come in small clusters, so some valleys are rich and others poor.
func _place_resources(scale: float) -> void:
	var keys: Array = tiles.keys()
	for id in GameData.RESOURCE_ORDER:
		var rd: Dictionary = GameData.RESOURCES[id]
		var want := maxi(1, int(round(rd.count * scale)))
		var placed := 0
		var attempts := 0
		while placed < want and attempts < 3000:
			attempts += 1
			var seed_h: Vector2i = keys[rng.randi() % keys.size()]
			if not _res_fits(seed_h, rd):
				continue
			_set_res(seed_h, id)
			placed += 1
			var extra := rng.randi_range(0, int(rd.get("cluster", 1)) - 1)
			for n in Hex.in_range(seed_h, 2):
				if extra <= 0 or placed >= want:
					break
				if n != seed_h and tiles.has(n) and _res_fits(n, rd) and rng.randf() < 0.5:
					_set_res(n, id)
					placed += 1
					extra -= 1


func _set_res(h: Vector2i, id: String) -> void:
	var t: Dictionary = tiles[h]
	var rd: Dictionary = GameData.RESOURCES[id]
	t.res = id
	t.game_max += rd.get("game", 0.0)
	t.plants_max += rd.get("plants", 0.0)
	t.game = t.game_max
	t.plants = t.plants_max


func _place_natural_wonder(id: String) -> void:
	var wd: Dictionary = GameData.NATURAL_WONDERS[id]
	var keys: Array = tiles.keys()
	for i in 4000:
		var h: Vector2i = keys[rng.randi() % keys.size()]
		var t: Dictionary = tiles[h]
		if t.poi != "" or not (t.terrain in wd.terrains) or (wd.get("river", false) and not t.river):
			continue
		t.poi = id
		return


## Natural wonders reuse the point-of-interest system; this finds either kind.
func _poi_def(id: String) -> Dictionary:
	if GameData.POI.has(id):
		return GameData.POI[id]
	return GameData.NATURAL_WONDERS.get(id, {})


## Is a resource visible to this tribe? Hidden ones need knowledge first, like iron in Civ.
func _res_known(t: Tribe, id: String) -> bool:
	var rd: Dictionary = GameData.RESOURCES.get(id, {})
	if rd.is_empty():
		return false
	if not rd.has("reveal"):
		return true
	return t.lv(rd.reveal[0]) >= int(rd.reveal[1])


## Each turn a camp gathers from known deposits within 1 hex; special resources lift morale or heal.
func _resource_camp_turn(t: Tribe, b: Band) -> void:
	for a in _camp_area(b.pos):
		var id: String = tiles[a].get("res", "")
		if id == "" or not _res_known(t, id):
			continue
		var rd: Dictionary = GameData.RESOURCES[id]
		if rd.get("mat", "") != "":
			t.materials[rd.mat] += int(rd.get("amount", 1))
			t.src[rd.name] = t.src.get(rd.name, 0.0)
		if rd.has("morale"):
			t.morale = minf(100.0, t.morale + rd.morale)
		if rd.has("heal"):
			for ob in t.bands:
				if Hex.distance(ob.pos, b.pos) <= 1:
					ob.health = minf(100.0, ob.health + rd.heal)


## Announce resources that new knowledge has revealed.
func _check_reveals(t: Tribe) -> void:
	for id in GameData.RESOURCE_ORDER:
		var rd: Dictionary = GameData.RESOURCES[id]
		if not rd.has("reveal") or t.flags.has("rev_" + id) or not _res_known(t, id):
			continue
		t.flags["rev_" + id] = true
		if t != player:
			continue
		var seen := 0
		for h in tiles:
			if tiles[h].explored and tiles[h].get("res", "") == id:
				seen += 1
		var where := ("%d already on your map." % seen) if seen > 0 else "None found yet: keep exploring."
		_notify("%s knowledge reveals %s. %s" % [GameData.HERITAGE[rd.reveal[0]].name, rd.name, where], rd.color, -Vector2i.ONE, "R")
		lens_cache.clear()
		queue_redraw()


func _village_area(h: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for a in Hex.in_range(h, GameData.VILLAGE_RADIUS):
		if tiles.has(a):
			out.append(a)
	return out


func _place_material(id: String, count: int) -> void:
	var terrains: Array = GameData.MATERIALS[id].terrains
	var keys := tiles.keys()
	var placed := 0
	var attempts := 0
	while placed < count and attempts < 2000:
		attempts += 1
		var t: Dictionary = tiles[keys[rng.randi() % keys.size()]]
		if t.poi != "" or t.curio != "" or t.mat != "" or t.get("res", "") != "" or not GameData.TERRAIN[t.terrain].passable:
			continue
		var ok: bool = (t.terrain in terrains) or ("river" in terrains and t.river)
		if not ok:
			continue
		t.mat = id
		placed += 1


func _spawn_tribes() -> void:
	# player civ first, then rivals: chosen slots, random ones from the rest
	var civs: Array = [cfg.civ]
	var pool: Array = GameData.CIV_ORDER.filter(func(c): return c != cfg.civ)
	pool.shuffle()
	for o in cfg.opponents:
		if o != "random" and not civs.has(o):
			civs.append(o)
			pool.erase(o)
	for o in cfg.opponents:
		if o == "random" and not pool.is_empty():
			civs.append(pool.pop_front())
	var biases := {"egypt": {"gather": 1.4}, "mongols": {"herd": 1.6}, "norse": {"hunt": 1.4}, "mesopotamia": {"gather": 1.2}}
	var keys := tiles.keys()
	var min_dist := int(maxi(map_w, map_h) * 0.3)
	for i in civs.size():
		var id: String = civs[i]
		var cd: Dictionary = GameData.CIVS[id]
		var ai := i > 0
		var t := Tribe.new(cd.people, cd.color, ai)
		t.civ = id
		t.leader = cfg.leader if not ai else rng.randi() % 2
		for k in biases[id]:
			t.bias[k] = biases[id][k]
		t.heritage[cd.heritage] += 10.0
		var pop := 2  # every civilization starts as a Clan of 2 with one Hunter
		if t.leader_id() == "hammurabi":
			pop += 1
			t.morale += 10.0
		if ai:
			pop += diff.ai_pop
		else:
			t.food += diff.food
		var tries := 0
		while true:
			tries += 1
			if tries % 400 == 0:
				min_dist = maxi(4, min_dist - 2)
			var k: Vector2i = keys[rng.randi() % keys.size()]
			if not _passable(k) or tiles[k].poi != "" or _area_score(k) < 20.0:
				continue
			if tries < 1200 and not _fits_bias(id, k):
				continue
			var ok := true
			for other in tribes:
				if Hex.distance(other.bands[0].pos, k) < min_dist:
					ok = false
			if ok:
				var hb := Band.new(t, k, pop)
				hb.hearth = true
				t.bands.append(hb)
				# the starting Hunter stands on a hex of its own next to the Clan (decided 4 Dec)
				var hk := k
				for n in Hex.neighbors(k):
					if tiles.has(n) and _passable(n) and tiles[n].poi == "" and _band_at(n) == null:
						hk = n
						break
				t.bands.append(Band.new(t, hk, 1))
				break
		tribes.append(t)
	player = tribes[0]
	if player.civ == "mongols":
		# wild horses near the Mongol start
		var p := player.bands[0].pos
		for h in Hex.in_range(p, 4):
			if Hex.distance(h, p) >= 3 and tiles.has(h) and tiles[h].terrain in ["grassland", "plains"] and _band_at(h) == null:
				animals.append({"kind": "horses", "pos": h, "vis": Hex.to_pixel(h), "vq": []})
				break
	if player.leader_id() == "leif":
		for h in Hex.in_range(player.bands[0].pos, 7):
			if tiles.has(h):
				tiles[h].explored = true


## Start bias: the kind of land each civilization tends to start in.
func _fits_bias(civ: String, h: Vector2i) -> bool:
	var area := Hex.in_range(h, 2)
	var count := func(cond: Callable) -> int:
		var n := 0
		for a in area:
			if tiles.has(a) and cond.call(tiles[a]):
				n += 1
		return n
	match civ:
		"egypt":
			return count.call(func(t): return t.river) >= 2 and count.call(func(t): return t.terrain in ["grassland", "desert", "plains"]) >= 8
		"mongols":
			return count.call(func(t): return t.terrain in ["plains", "grassland"]) >= 12
		"norse":
			return count.call(func(t): return t.terrain in ["tundra", "forest"]) >= 5 and count.call(func(t): return t.terrain == "water") >= 2
		"mesopotamia":
			return count.call(func(t): return t.river) >= 4
	return true


func _animal_target(kind: String) -> int:
	var scale := float(map_w * map_h) / (42.0 * 28.0)
	var n: float = GameData.ANIMALS[kind].count * scale
	if kind == "wolves":
		n += diff.wolves
	if kind == "mammoth" and cfg.map_type == "frozen":
		n *= 2.0
	return int(round(n))


func _spawn_initial_animals() -> void:
	for kind in GameData.ANIMALS:
		for i in _animal_target(kind):
			_spawn_animal(kind, 4)


func _spawn_animal(kind: String, min_band_dist: int) -> void:
	var ad: Dictionary = GameData.ANIMALS[kind]
	var keys := tiles.keys()
	for attempt in 200:
		var k: Vector2i = keys[rng.randi() % keys.size()]
		if not (tiles[k].terrain in ad.terrains) or _occupied(k):
			continue
		if _dist_to_nearest_band(k) < min_band_dist:
			continue
		animals.append({"kind": kind, "pos": k, "vis": Hex.to_pixel(k), "vq": []})
		return


# ================================================================ queries

func _passable(h: Vector2i) -> bool:
	return tiles.has(h) and GameData.TERRAIN[tiles[h].terrain].passable


func _move_cost(h: Vector2i) -> int:
	return GameData.TERRAIN[tiles[h].terrain].cost


## Cost of stepping from one hex into a neighbour: terrain, plus +2 for crossing a river.
## Cost of stepping from one hex into a neighbour: terrain (with bonuses), plus river crossing.
func _step_cost(b: Band, from: Vector2i, to: Vector2i) -> int:
	var terrain: String = tiles[to].terrain
	var c := _move_cost(to)
	if terrain == "desert" and b.tribe.knows("hide_working"):
		c = 1
	if (terrain == "hills" and b.tribe.lv("wayfinding") >= 3) or (terrain == "forest" and b.tribe.lv("wayfinding") >= 4):
		c = maxi(1, c - 1)
	if b.tribe.lv("riverfolk") >= 3 and terrain != "water" and (tiles[to].river or _coastal(to)):
		c = 1  # Riverfolk 3: rivers and shores are their roads
	if terrain in ["forest", "tundra"] and b.tribe.civ == "norse":
		c = maxi(1, c - 1)
	if _season() == 3 and terrain in ["tundra", "hills"]:
		c += 1
	if river_edges.has(_ekey(from, to)):
		var rc := RIVER_CROSSING
		if b.tribe.knows("foraging") or b.tribe.lv("riverfolk") >= 2:
			rc = 1
		if b.tribe.civ == "egypt":
			rc = 0
		c += rc
	return c


func _all_bands() -> Array[Band]:
	var out: Array[Band] = []
	for t in tribes:
		out.append_array(t.bands)
	return out


func _band_at(h: Vector2i) -> Band:
	for b in _all_bands():
		if b.pos == h:
			return b
	return null


func _animal_at(h: Vector2i) -> int:
	for i in animals.size():
		if animals[i].pos == h:
			return i
	return -1


# ---------------------------------------------------------------- outposts

## The tribe whose outpost stands on h, or null. Stored on the tile as the owner's index in tribes.
func _outpost_owner(h: Vector2i) -> Tribe:
	if not tiles.has(h):
		return null
	var i: int = tiles[h].get("outpost", -1)
	return tribes[i] if i >= 0 and i < tribes.size() else null


func _own_outpost(t: Tribe, h: Vector2i) -> bool:
	return _outpost_owner(h) == t


## The people whose land h is (territory from outposts and settlements), or null. Kept as _outpost_claim's name
## for the camp and outpost rules: nobody camps or builds on another people's land.
func _outpost_claim(h: Vector2i) -> Tribe:
	return _territory_owner(h)


# ---------------------------------------------------------------- borders and influence (decided 4 Dec)

## Whose territory hex h is, or null. tiles[h].owner = tribe index, tiles[h].claim = what claims it
## ("o:x,y" an outpost, "c:i" settlement i).
func _territory_owner(h: Vector2i) -> Tribe:
	if not tiles.has(h):
		return null
	var i: int = tiles[h].get("owner", -1)
	return tribes[i] if i >= 0 and i < tribes.size() else null


## Claim h for t, only if nobody owns it (land never changes hands by claims). Returns whether it was claimed.
func _claim_hex(h: Vector2i, t: Tribe, src: String) -> bool:
	if not tiles.has(h) or tiles[h].get("owner", -1) >= 0:
		return false
	tiles[h]["owner"] = tribes.find(t)
	tiles[h]["claim"] = src
	lens_cache.clear()
	return true


func _release_claims(src: String) -> void:
	for h in tiles:
		if tiles[h].get("claim", "") == src:
			tiles[h]["owner"] = -1
			tiles[h]["claim"] = ""
	lens_cache.clear()


func _outpost_src(h: Vector2i) -> String:
	return "o:%d,%d" % [h.x, h.y]


## A finished outpost claims its hex and the six around it at once (only land nobody owns).
func _claim_outpost_land(h: Vector2i, t: Tribe) -> void:
	for x in Hex.in_range(h, 1):
		_claim_hex(x, t, _outpost_src(h))


## Attach an own outpost to settlement ci: its land becomes the settlement's.
func _attach_outpost(ci: int, oh: Vector2i) -> void:
	var src := _outpost_src(oh)
	for h in tiles:
		if tiles[h].get("claim", "") == src:
			tiles[h]["claim"] = "c:%d" % ci
	tiles[oh]["attached"] = ci
	lens_cache.clear()


## A new settlement claims its base land (the step's radius; a village 2) and takes in own outposts that touch it.
func _claim_city_land(ci: int) -> void:
	var c: Dictionary = cities[ci]
	c["influence"] = c.get("influence", 0.0)
	c["grown"] = c.get("grown", 0)
	for h in Hex.in_range(c.pos, GameData.VILLAGE_RADIUS):
		var o := _territory_owner(h)
		if o == null:
			_claim_hex(h, c.owner, "c:%d" % ci)
		elif o == c.owner and tiles[h].get("claim", "").begins_with("o:"):
			tiles[h]["claim"] = "c:%d" % ci  # an own outpost's land inside the village becomes the village's
	_attach_touching_outposts(ci)


## Own outposts whose land touches the settlement's border are attached to it.
func _attach_touching_outposts(ci: int) -> void:
	var c: Dictionary = cities[ci]
	var t: Tribe = c.owner
	var src := "c:%d" % ci
	for oh in tiles:
		if tiles[oh].get("outpost", -1) != tribes.find(t) or tiles[oh].get("attached", -1) >= 0:
			continue
		var touches := false
		for x in Hex.in_range(oh, 2):
			if tiles.has(x) and tiles[x].get("claim", "") == src:
				touches = true
				break
		if touches:
			_attach_outpost(ci, oh)
			if t == player:
				_log("Your outpost is now part of the village's land.")


## Influence a settlement makes each turn: a base, its people, natural wonders inside its border, its people's wonders.
func _city_influence(c: Dictionary) -> float:
	var v: float = INFLUENCE_BASE + INFLUENCE_PER_POP * float(c.get("pop", 1))
	var ci := cities.find(c)
	for h in Hex.in_range(c.pos, BORDER_MAX_RADIUS):
		if tiles.has(h) and tiles[h].get("claim", "") == "c:%d" % ci and GameData.NATURAL_WONDERS.has(tiles[h].poi):
			v += INFLUENCE_WONDER
	v += INFLUENCE_WONDER * c.owner.wonders.size()
	return v


## How much a hex is worth to a growing border: its preliminary settled yields, resources, places, river.
func _border_value(h: Vector2i, t: Tribe) -> float:
	var td: Dictionary = tiles[h]
	var v := 0.0
	var y: Dictionary = GameData.SITE_YIELDS.get(td.terrain, {})
	for k in y:
		v += y[k]
	var id: String = td.get("res", "")
	if id != "" and _res_known(t, id):
		v += 2.0
	if td.poi != "":
		v += 2.0
	if td.river:
		v += 0.5
	return v


## Each turn every settlement gathers influence; when it has enough its border takes the best free hex next to it,
## until it meets another border (or reaches BORDER_MAX_RADIUS). Own outposts it touches are attached.
func _borders_turn() -> void:
	for ci in cities.size():
		var c: Dictionary = cities[ci]
		if not c.has("grown"):
			_claim_city_land(ci)
		c.influence = c.get("influence", 0.0) + _city_influence(c)
		var cost: float = BORDER_COST_BASE + BORDER_COST_STEP * c.grown
		if c.influence < cost:
			continue
		var src := "c:%d" % ci
		var best := Vector2i(-9999, -9999)
		var best_v := -INF
		for h in Hex.in_range(c.pos, BORDER_MAX_RADIUS):
			if not tiles.has(h) or tiles[h].get("owner", -1) >= 0:
				continue
			var next_to := false
			for n in Hex.neighbors(h):
				if tiles.has(n) and tiles[n].get("claim", "") == src:
					next_to = true
					break
			if not next_to or _foreign_camp_near(h, c.owner):
				continue
			var v := _border_value(h, c.owner) - 0.4 * Hex.distance(h, c.pos)
			if v > best_v:
				best_v = v
				best = h
		if best.x == -9999:
			continue  # the border has met others all round
		_claim_hex(best, c.owner, src)
		c.influence -= cost
		c.grown += 1
		_attach_touching_outposts(ci)
	_minors_pressure_turn()


## A camp of another people works hex h (borders don't grow over a camp's land).
func _foreign_camp_near(h: Vector2i, t: Tribe) -> bool:
	for o in tribes:
		if o == t:
			continue
		for b in o.bands:
			if b.camped and Hex.distance(b.pos, h) <= 1:
				return true
	return false


## Influence pressure of people src on hex h: each of its settlements radiates its influence, halving every
## PRESSURE_FADE hexes up to PRESSURE_REACH.
func _pressure_at(src: Tribe, h: Vector2i) -> float:
	var p := 0.0
	for c in cities:
		if c.owner != src:
			continue
		var d := Hex.distance(c.pos, h)
		if d <= PRESSURE_REACH:
			p += _city_influence(c) * pow(0.5, d / PRESSURE_FADE)
	return p


## The pressure of people src on people target: over target's settlements weighted by population, or where its
## Clan (or an independent tribe's village) is while it has none.
func _pressure_on(src: Tribe, target: Tribe) -> float:
	if src == target:
		return 0.0
	var tot := 0.0
	var w := 0.0
	for c in cities:
		if c.owner == target:
			var cw: float = maxf(1.0, float(c.get("pop", 1)))
			tot += _pressure_at(src, c.pos) * cw
			w += cw
	if w > 0.0:
		return tot / w
	var home: Vector2i = target.home if target.minor else Vector2i(-9999, -9999)
	if not target.minor:
		var hb := target.hearth()
		if hb != null:
			home = hb.pos
	return _pressure_at(src, home) if home.x != -9999 else 0.0


## 0 none, 1 weak, 2 notable, 3 strong.
func _pressure_level(src: Tribe, target: Tribe) -> int:
	var p := _pressure_on(src, target)
	var lv := 0
	for i in PRESSURE_LEVELS.size():
		if p >= PRESSURE_LEVELS[i]:
			lv = i + 1
	return lv


## War weariness: a people that attacks someone whose influence it is under loses morale at home.
func _war_weariness(attacker: Tribe, victim: Tribe) -> void:
	if attacker.minor or victim.minor:
		return
	var lv := _pressure_level(victim, attacker)
	if lv <= 0:
		return
	attacker.morale = maxf(0.0, attacker.morale - WAR_WEARINESS[lv])
	if attacker == player:
		_log("[color=#fc8]Your people are uneasy attacking the %s, whose influence they are under (%s): -%d morale.[/color]" % [victim.tribe_name, PRESSURE_NAMES[lv], int(WAR_WEARINESS[lv])])
	elif victim == player:
		_log("The %s attack you although they are under your influence (%s): unrest among their people." % [attacker.tribe_name, PRESSURE_NAMES[lv]])


## Independent tribes that stay under strong pressure from a people with a settlement for MINOR_JOIN_TURNS join it:
## their people move to its nearest settlement and their home becomes its land.
func _minors_pressure_turn() -> void:
	for m in tribes:
		if not m.minor or m.bands.is_empty() or m.flags.get("joined", false):
			continue
		var best: Tribe = null
		var best_p := 0.0
		for o in tribes:
			if o.minor or not o.founded:
				continue
			var p := _pressure_on(o, m)
			if p > best_p:
				best_p = p
				best = o
		if best == null or _pressure_level(best, m) < 3:
			m.flags.erase("pull")
			continue
		var key := str(tribes.find(best))
		var pull: Dictionary = m.flags.get("pull", {})
		pull[key] = pull.get(key, 0) + 1
		for k in pull.keys():
			if k != key:
				pull.erase(k)
		m.flags["pull"] = pull
		if pull[key] < MINOR_JOIN_TURNS:
			continue
		var near: Dictionary = {}
		var nd := 999
		for c in cities:
			if c.owner == best and Hex.distance(c.pos, m.home) < nd:
				nd = Hex.distance(c.pos, m.home)
				near = c
		var people := 0
		for b in m.bands:
			people += b.population
		m.bands.clear()
		m.flags["joined"] = true
		if not near.is_empty():
			near.pop = near.get("pop", 1) + maxi(1, people / 3)
			for h in Hex.in_range(m.home, 1):
				_claim_hex(h, best, "c:%d" % cities.find(near))
		if m.met or best == player:
			_log("[color=#fd8]The %s have joined the %s, drawn by their influence.[/color]" % [m.tribe_name, best.tribe_name])
			_milestone("The %s joined the %s" % [m.tribe_name, best.tribe_name], "rival" if best != player else "city")


## Why band b can't start an outpost on its hex ("" = it can).
func _outpost_block(b: Band) -> String:
	if b == null or b.hearth or b.kind == "leader" or b.kind == "canoe":
		return "Only a military unit (Hunter, Scout, Warrior) can build an outpost."
	if b.training > 0 or b.outpost_turns > 0:
		return "The unit is busy."
	var h := b.pos
	if not _passable(h) or not tiles.has(h):
		return "Not on this hex."
	if _outpost_owner(h) != null:
		return "There is already an outpost here."
	for c in Hex.in_range(h, 2):
		var o := _outpost_owner(c)
		if o != null and o != b.tribe:
			return "Too close to the %s outpost — that land is claimed." % o.tribe_name
	var own := _territory_owner(h)
	if own != null and own != b.tribe:
		return "This is the land of the %s." % own.tribe_name
	for c in cities:
		if Hex.distance(c.pos, h) <= LAND_RADIUS:
			return "This land belongs to a village."
	for o in _all_bands():
		if o.camped and o.tribe != b.tribe and Hex.distance(o.pos, h) <= 1:
			return "That is the %s camp's land." % o.tribe.tribe_name
	return ""


func _occupied(h: Vector2i) -> bool:
	return _band_at(h) != null or _animal_at(h) >= 0


func _city_at(h: Vector2i):
	for c in cities:
		if c.pos == h:
			return c
	return null


func _dist_to_nearest_band(h: Vector2i) -> int:
	var best := 999
	for b in _all_bands():
		best = mini(best, Hex.distance(b.pos, h))
	return best


## Can band b walk THROUGH hex h? Own bands can be passed, others and animals block.
## Where a unit can be: land for everyone, except canoes, which travel shallow water only
## (coast and lakes, not the deep sea).
func _can_stand(b: Band, h: Vector2i) -> bool:
	if not tiles.has(h):
		return false
	if b.kind == "canoe":
		return tiles[h].terrain == "water" and not tiles[h].get("deep", false)
	return _passable(h)


func _walkable(h: Vector2i, b: Band) -> bool:
	if not _can_stand(b, h):
		return false
	if not b.tribe.is_ai and not tiles[h].explored:
		return false
	if _animal_at(h) >= 0:
		return false
	var other := _band_at(h)
	return other == null or other.tribe == b.tribe


func _camp_area(pos: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t in Hex.in_range(pos, 1):
		if _passable(t):
			out.append(t)
	return out


func _area_score(pos: Vector2i) -> float:
	var s := 0.0
	for t in _camp_area(pos):
		s += tiles[t].game * 2.0 + tiles[t].plants * 1.5
	return s


func _sum(area: Array[Vector2i], key: String) -> float:
	var s := 0.0
	for t in area:
		s += tiles[t][key]
	return s


func _strength(b: Band) -> float:
	if b.kind == "leader":
		return 0.0  # a Leader commands its stack, it doesn't fight
	var t: Tribe = b.tribe
	var base: float = b.population + minf(4.0, t.heritage["martial"] / 40.0)
	if t.lv("martial") >= 3:
		base += 1.0
	if t.lv("craft") >= 1:
		base += 1.0
	if t.knows("hunting"):
		base += 1.0
	if t.dogs:
		base += 1.0
	if t.leader_id() == "genghis":
		base += 1.0
	base *= 1.0 + GameData.LEVEL_ATTACK * b.level  # each star: +5 % (attack and defence alike)
	if b.kind == "warrior":
		base *= 2.0
	if b.hearth:
		base *= 0.5  # the Clan is families, not fighters: it needs an escort
	return base * (0.5 + 0.5 * b.health / 100.0) * _supply_mult(b)  # wounded bands fight worse


## Units sharing a hex fight together.
func _stack_strength(b: Band) -> float:
	var s := 0.0
	for u in b.tribe.bands:
		if u.pos == b.pos and not u.camped:
			s += _strength(u)
	return maxf(s, _strength(b))


# ================================================================ animals

func _animals_turn() -> void:
	for a in animals.duplicate():
		if not animals.has(a):
			continue
		if a.get("calm", 0) > 0:
			a["calm"] -= 1
			continue
		var ad: Dictionary = GameData.ANIMALS[a.kind]
		var near := _nearest_band(a.pos)
		var d := Hex.distance(near.pos, a.pos) if near else 99
		if ad.has("hostile"):
			if d == 1 and rng.randf() < 0.45 * _wolf_attack_mult(near):
				_wolf_attack(a, near)
				continue
			if d <= 3 and rng.randf() < 0.4:
				_animal_step(a, near.pos, true)
				continue
		elif d <= 1 and rng.randf() < ad.flee * (0.5 if near.tribe.belief == "spirits" else 1.0):
			_animal_flee(a)
			continue
		if rng.randf() < ad.wander:
			_animal_step(a, a.pos, false)


func _nearest_band(h: Vector2i) -> Band:
	var best: Band = null
	var bd := 999
	for b in _all_bands():
		var d := Hex.distance(b.pos, h)
		if d < bd:
			bd = d
			best = b
	return best


func _animal_can_enter(a: Dictionary, h: Vector2i) -> bool:
	return tiles.has(h) and (tiles[h].terrain in GameData.ANIMALS[a.kind].terrains) and not _occupied(h)


## toward=true: step closer to `goal`; false: random wander.
func _animal_step(a: Dictionary, goal: Vector2i, toward: bool) -> void:
	var options: Array[Vector2i] = []
	for n in Hex.neighbors(a.pos):
		if _animal_can_enter(a, n):
			if not toward or Hex.distance(n, goal) < Hex.distance(a.pos, goal):
				options.append(n)
	if not options.is_empty():
		var to: Vector2i = options[rng.randi() % options.size()]
		_walk_animal(a, a.pos, to)
		a.pos = to


func _animal_flee(a: Dictionary) -> void:
	for step in 1:
		var best: Vector2i = a.pos
		var bd := _dist_to_nearest_band(a.pos)
		for n in Hex.neighbors(a.pos):
			if _animal_can_enter(a, n):
				var d := _dist_to_nearest_band(n)
				if d > bd:
					bd = d
					best = n
		if best != a.pos:
			_walk_animal(a, a.pos, best)
		a.pos = best


func _wolf_attack_mult(b: Band) -> float:
	var t: Tribe = b.tribe
	if b.kind == "scout":
		return 0.0
	if b.camped and (t.lv("spiritual") >= 3 or (b.hearth and t.camp_structures.has("ancestor_stone"))):
		return 0.0
	var m := 0.3 if t.knows("fire") else 1.0
	if t.belief == "totems":
		m *= 0.5
	return m


func _wolf_attack(a: Dictionary, b: Band) -> void:
	var mine: bool = b.tribe == player
	if b.kind == "leader":
		if _leader_alone(b):
			_kill_leader(b, "by wolves")
			return
		b = _fighters(b)[0]  # the units of the stack meet the wolves, not their Leader
	var sb := (_strength(b) + _defense(b)) * _combat_mult(b, false, false)
	var won := rng.randf() < clampf(sb / (sb + GameData.ANIMALS[a.kind].strength) * 1.15, 0.1, 0.97)
	_gain_xp_stack(b, 6.0 if won else 3.0)
	_tech_gain_map(b.tribe, GameData.TECH_WOLVES, "Hunting & fighting", b.pos)
	var shown := mine or _seen(b.pos)
	if shown:
		effects.append({"type": "dust", "t": 0.0, "dur": 0.6, "at": Hex.to_pixel(b.pos)})
	if won:
		var dmg := _roll_damage(b, a.kind, true, rng) * 0.5
		_wound_stack(b, dmg, a.kind, true, rng)
		animals.erase(a)
		b.tribe.stats.hunts += 1
		b.tribe.heritage["martial"] += 4.0
		b.tribe.income += GameData.ANIMALS[a.kind].food * _carry_share(b.tribe, b.pos)
		b.tribe.flags["wolves_killed"] = true
		if mine:
			_log("[color=#fc8]Wolves attacked your band and were driven off for good.[/color]")
			_unlock("wolves")
			_float_text(Hex.to_pixel(b.pos), "Wolves driven off", Color(1.0, 0.85, 0.5))
	else:
		if b.herds > 0 and (b.tribe.lv("pastoral") < 4 or rng.randf() < 0.25):
			b.herds -= 1
			if mine:
				_log("[color=#f99]Wolves attacked and took one of your herd animals.[/color]")
				_float_text(Hex.to_pixel(b.pos), "-1 herd", Color(1.0, 0.5, 0.4))
		else:
			var dmg := _roll_damage(b, a.kind, false, rng)
			var lost := _wound_stack(b, dmg, a.kind, false, rng)
			if mine:
				_log("[color=#f99]Wolves attacked your band! %d wounds%s.[/color]" % [int(dmg), ", %d killed" % lost if lost > 0 else ""])
				_float_text(Hex.to_pixel(b.pos), "-%d health" % int(dmg), Color(1.0, 0.55, 0.4))
				if lost > 0:
					_float_text(Hex.to_pixel(b.pos) + Vector2(0, 18), "-%d person" % lost, Color(1.0, 0.3, 0.3), 0.3)
