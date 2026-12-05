extends "res://scripts/main_ui.gd"
## Drawing the map: terrain, rivers and coasts, units, effects.

func _shader_mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m


## Shader layers between the terrain and the units: water highlights and cloudy fog of war.
## Also the season tint over the whole map and a soft vignette.
func _build_effects() -> void:
	material = _shader_mat("res://shaders/terrain.gdshader")
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground_fx = Node2D.new()
	ground_fx.material = _shader_mat("res://shaders/ground.gdshader")
	ground_fx.show_behind_parent = true  # under the map's own drawing (water, decor, rivers …)
	ground_fx.draw.connect(func(): ground_fx.draw_rect(map_rect.grow(Hex.SIZE * 2.0), Color.WHITE))
	add_child(ground_fx)
	water_fx = Node2D.new()
	water_fx.material = _shader_mat("res://shaders/water.gdshader")
	water_fx.draw.connect(_draw_water_fx)
	add_child(water_fx)
	coast_fx = Node2D.new()
	coast_fx.material = _shader_mat("res://shaders/coast.gdshader")
	coast_fx.draw.connect(_draw_coast_fx)
	add_child(coast_fx)
	river_fx = Node2D.new()
	river_fx.draw.connect(_draw_river_mouths)
	add_child(river_fx)
	icons_fx = Node2D.new()
	icons_fx.draw.connect(_draw_map_icons)
	add_child(icons_fx)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.84, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	fog_tex = GradientTexture2D.new()
	fog_tex.gradient = g
	fog_tex.fill = GradientTexture2D.FILL_RADIAL
	fog_tex.fill_from = Vector2(0.5, 0.5)
	fog_tex.fill_to = Vector2(1.0, 0.5)
	fog_tex.width = 64
	fog_tex.height = 64
	fog_fx = Node2D.new()
	fog_fx.material = _shader_mat("res://shaders/fog.gdshader")
	fog_fx.draw.connect(_draw_fog_fx)
	add_child(fog_fx)
	season_mod = CanvasModulate.new()
	season_mod.color = SEASON_TINT[_season()]
	add_child(season_mod)
	var vl := CanvasLayer.new()
	vl.layer = 1
	add_child(vl)
	move_child(vl, 0)
	var vr := ColorRect.new()
	vr.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vr.material = _shader_mat("res://shaders/vignette.gdshader")
	vl.add_child(vr)


func _draw_water_fx() -> void:
	var wt := Art.ground_tex("water")
	var m: ShaderMaterial = water_fx.material
	m.set_shader_parameter("has_water_tex", wt != null)
	if wt:
		m.set_shader_parameter("water_tex", wt)
		m.set_shader_parameter("tex_px", Art.WATER_TEX_PX)
	for h in tiles:
		var t: Dictionary = tiles[h]
		if t.explored and t.terrain == "water":
			var seen := visible_tiles.has(h)
			var c := Hex.to_pixel(h)
			if wt:
				# opaque moving water, drawn slightly larger so neighbours overlap with no seams; rgb = brightness
				water_fx.draw_colored_polygon(_full_corners(c), Color.WHITE if seen else Color(0.5, 0.5, 0.5))  # exactly hex-sized: no rim on the land
			else:
				# highlights only; a = strength, transparent seams are invisible
				water_fx.draw_colored_polygon(Hex.corners(c), Color(1, 1, 1, 1.0 if seen else 0.35))


func _compute_water_depth() -> void:
	var seen := {}
	for h in tiles:
		if tiles[h].terrain != "water" or seen.has(h):
			continue
		var comp: Array[Vector2i] = [h]
		seen[h] = true
		var i := 0
		while i < comp.size():
			for n in Hex.neighbors(comp[i]):
				if tiles.has(n) and tiles[n].terrain == "water" and not seen.has(n):
					seen[n] = true
					comp.append(n)
			i += 1
		var lake := comp.size() <= LAKE_MAX
		for c in comp:
			var deep := not lake
			if deep:
				for n in Hex.neighbors(c):
					if tiles.has(n) and tiles[n].terrain != "water":
						deep = false
						break
			tiles[c]["deep"] = deep
			tiles[c]["lake"] = lake


func is_deep_water(h: Vector2i) -> bool:
	return tiles.has(h) and tiles[h].get("deep", false)


func _build_coast_textures() -> void:
	_compute_water_depth()
	var qmin := 99999
	var rmin := 99999
	var qmax := -99999
	var rmax := -99999
	for h in tiles:
		qmin = mini(qmin, h.x)
		rmin = mini(rmin, h.y)
		qmax = maxi(qmax, h.x)
		rmax = maxi(rmax, h.y)
	coast_origin = Vector2i(qmin, rmin)
	var w := qmax - qmin + 1
	var hgt := rmax - rmin + 1
	land_img = Image.create(w, hgt, false, Image.FORMAT_RGBA8)
	land_img.fill(Color(0, 0, 0, 0))
	for h in tiles:
		var tt: String = tiles[h].terrain
		if tt != "water":
			var col: Color = _avg_color(tt)
			land_img.set_pixel(h.x - qmin, h.y - rmin, Color(col.r, col.g, col.b, 1.0))
		elif tiles[h].get("deep", false):
			land_img.set_pixel(h.x - qmin, h.y - rmin, Color(1, 0, 0, 0))  # water: r = 1 for deep ocean
	vis_img = Image.create(w, hgt, false, Image.FORMAT_R8)
	vis_tex = ImageTexture.create_from_image(vis_img)
	_build_ground(w, hgt)
	var m: ShaderMaterial = coast_fx.material
	m.set_shader_parameter("land_tex", ImageTexture.create_from_image(land_img))
	m.set_shader_parameter("vis_tex", vis_tex)
	m.set_shader_parameter("origin", Vector2(coast_origin))
	m.set_shader_parameter("tex_size", Vector2(w, hgt))
	m.set_shader_parameter("hex_size", Hex.SIZE)
	var wt := Art.ground_tex("water")
	m.set_shader_parameter("has_water_tex", wt != null)
	if wt:
		m.set_shader_parameter("water_tex", wt)
		m.set_shader_parameter("tex_px", Art.WATER_TEX_PX)


func _avg_color(kind: String) -> Color:
	if not _avg_cache.has(kind):
		var col: Color = GameData.TERRAIN[kind].color
		var t := Art.ground_tex(kind)
		if t:
			var img := t.get_image()
			if img:
				img = img.duplicate()
				if img.is_compressed():
					img.decompress()
				img.clear_mipmaps()
				img.resize(16, 16, Image.INTERPOLATE_LANCZOS)
				var acc := Color(0, 0, 0, 0)
				for y in 16:
					for x in 16:
						acc += img.get_pixel(x, y)
				col = acc / 256.0
		_avg_cache[kind] = col
	return _avg_cache[kind]


func _update_coast_visibility() -> void:
	if land_img == null:
		_build_coast_textures()
	vis_img.fill(Color(0.5, 0, 0))
	for h in visible_tiles:
		if tiles.has(h):
			vis_img.set_pixel(h.x - coast_origin.x, h.y - coast_origin.y, Color(1, 0, 0))
	vis_tex.update(vis_img)
	_update_ground_cells()
	_update_mouths()


## River mouths for the coast shader: where each river meets the sea or a lake and which
## way it flows out, so the beach opens into water there (mouth_cut in coast.gdshader).
func _update_mouths() -> void:
	_ensure_river_chains()
	var arr := PackedVector4Array()
	for ch in river_chains:
		if ch.get("mouth", false) and arr.size() < 32:
			var sh: Vector2 = ch.shore
			var d: Vector2 = ch.sea_dir
			# the length of the direction carries the river's half-width at the shore, so the
			# opening in the beach flares out from exactly the river's banks
			var pts: PackedVector2Array = ch.pts
			var jn := 0
			for j in pts.size():
				if pts[j].distance_squared_to(sh) < pts[jn].distance_squared_to(sh):
					jn = j
			var hw := 6.5 * (Hex.SIZE / 40.0) * _river_width(ch, jn) * 0.5
			arr.append(Vector4(sh.x, sh.y, d.x * hw, d.y * hw))
	var count := arr.size()
	while arr.size() < 32:
		arr.append(Vector4.ZERO)
	var m: ShaderMaterial = coast_fx.material
	m.set_shader_parameter("mouths", arr)
	m.set_shader_parameter("mouth_count", count)


## The blended land: a texture array with one layer per land terrain, and a small
## per-hex texture saying which layer each hex uses and whether it is explored land.
## Without a ground texture for every land terrain the old per-hex drawing is used.
func _build_ground(w: int, hgt: int) -> void:
	ground_ok = false
	ground_layers.clear()
	var imgs: Array[Image] = []
	var size := 0
	for k in GameData.TERRAIN:
		if k == "water":
			continue
		var t := Art.ground_tex(k)
		if t == null:
			return
		var img := t.get_image()
		if img == null:
			return
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		if size == 0:
			size = mini(img.get_width(), 1024)
		if img.get_width() != size or img.get_height() != size:
			img.resize(size, size, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		ground_layers[k] = imgs.size()
		imgs.append(img)
	var arr := Texture2DArray.new()
	if arr.create_from_images(imgs) != OK:
		return
	cell_img = Image.create(w, hgt, false, Image.FORMAT_RG8)
	cell_tex = ImageTexture.create_from_image(cell_img)
	var m: ShaderMaterial = ground_fx.material
	m.set_shader_parameter("ground_tex", arr)
	m.set_shader_parameter("cell_tex", cell_tex)
	m.set_shader_parameter("vis_tex", vis_tex)
	m.set_shader_parameter("origin", Vector2(coast_origin))
	m.set_shader_parameter("tex_size", Vector2(w, hgt))
	m.set_shader_parameter("hex_size", Hex.SIZE)
	m.set_shader_parameter("tex_px", Art.TEX_PX)
	ground_ok = true
	ground_fx.queue_redraw()


func _update_ground_cells() -> void:
	if not ground_ok:
		return
	cell_img.fill(Color(0, 0, 0))
	for h in tiles:
		var t: Dictionary = tiles[h]
		if t.explored and ground_layers.has(t.terrain):
			cell_img.set_pixel(h.x - coast_origin.x, h.y - coast_origin.y, Color(ground_layers[t.terrain] / 255.0, 1.0, 0.0))
	cell_tex.update(cell_img)


func _draw_coast_fx() -> void:
	coast_fx.draw_rect(map_rect.grow(Hex.SIZE * 2.0), Color.WHITE)


func _draw_fog_fx() -> void:
	var sz := Vector2(Hex.SIZE, Hex.SIZE) * 2.75
	for h in tiles:
		if not tiles[h].explored:
			fog_fx.draw_texture_rect(fog_tex, Rect2(Hex.to_pixel(h) - sz / 2.0, sz), false)


func _update_season_tint() -> void:
	if season_mod == null:
		return
	var target: Color = SEASON_TINT[_season()]
	if season_mod.color.is_equal_approx(target):
		return
	if season_tw:
		season_tw.kill()
	season_tw = create_tween()
	season_tw.tween_property(season_mod, "color", target, 1.5)


## Soft transitions between terrain types, sandy shores and lighter shallows.
func _draw_blends() -> void:
	for h in tiles:
		var t: Dictionary = tiles[h]
		if not t.explored:
			continue
		var c := Hex.to_pixel(h)
		var dim := not visible_tiles.has(h)
		var land: bool = t.terrain != "water"
		for d in Hex.DIRS:
			var n: Vector2i = h + d
			if not tiles.has(n) or not tiles[n].explored or tiles[n].terrain == t.terrain:
				continue
			var nland: bool = tiles[n].terrain != "water"
			var col: Color
			var depth := 0.45
			var alpha := 0.55
			if land and nland:
				col = GameData.TERRAIN[tiles[n].terrain].color
			else:
				continue  # coasts are drawn by the coast shader
			var e := _edge_points(h, n)
			var pts := PackedVector2Array([e[0], e[1], e[1].lerp(c, depth), e[0].lerp(c, depth)])
			var nt := Art.ground_tex(tiles[n].terrain)
			if nt:
				var w := Art.shade(Color.WHITE, dim)
				var uvs := PackedVector2Array()
				for q in pts:
					uvs.append(q / Art.TEX_PX)
				draw_polygon(pts, PackedColorArray([Color(w, 0.75), Color(w, 0.75), Color(w, 0.0), Color(w, 0.0)]), uvs, nt)
			else:
				col = Art.shade(col, dim)
				draw_polygon(pts, PackedColorArray([Color(col, alpha), Color(col, alpha), Color(col, 0.0), Color(col, 0.0)]))


## Rivers are stored edge by edge. Join the edges into continuous chains, round them off
## and point them downstream (towards the sea when one end touches water).
func _ensure_river_chains() -> void:
	if river_chains_for == river_segments.size():
		return
	river_chains_for = river_segments.size()
	river_chains.clear()
	var adj := {}
	var pos := {}
	var ends := []
	for i in river_segments.size():
		var seg: Array = river_segments[i]
		if tiles[seg[0]].terrain == "water" or tiles[seg[1]].terrain == "water":
			continue  # a "river" along the shore would just be a blue line on the beach
		var e := _edge_points(seg[0], seg[1])
		var k0 := Vector2i(roundi(e[0].x * 2.0), roundi(e[0].y * 2.0))
		var k1 := Vector2i(roundi(e[1].x * 2.0), roundi(e[1].y * 2.0))
		pos[k0] = e[0]
		pos[k1] = e[1]
		if not adj.has(k0):
			adj[k0] = []
		if not adj.has(k1):
			adj[k1] = []
		adj[k0].append([i, k1])
		adj[k1].append([i, k0])
		ends.append([k0, k1])
	var used := {}
	var starts: Array = adj.keys().filter(func(k): return adj[k].size() != 2)
	starts.append_array(adj.keys())
	for st in starts:
		for link in adj[st]:
			if used.has(link[0]):
				continue
			var raw := PackedVector2Array([pos[st]])
			var segs := []
			var cur: Vector2i = st
			var nxt: Array = link
			while true:
				used[nxt[0]] = true
				segs.append(nxt[0])
				cur = nxt[1]
				raw.append(pos[cur])
				if adj[cur].size() != 2:
					break
				var found := false
				for l2 in adj[cur]:
					if not used.has(l2[0]):
						nxt = l2
						found = true
						break
				if not found:
					break
			var mouth_start := _near_water(raw[0])
			var mouth_end := _near_water(raw[raw.size() - 1])
			if mouth_start and not mouth_end:
				raw.reverse()
			var mouth := mouth_start or mouth_end
			var shore := Vector2.ZERO
			var sea_dir := Vector2.ZERO
			if mouth:
				# run on past the beach into the water, so the river visibly reaches it
				shore = raw[raw.size() - 1]
				var into := _water_beside(shore)
				sea_dir = (into - shore).normalized()
				raw.append(shore.lerp(into, 0.55))
			var seed := int(absf(raw[0].x * 7.31 + raw[0].y * 3.17)) % 10007
			var pts := _meander(_chaikin(raw, 3), seed)
			var cum := PackedFloat32Array([0.0])
			for j in range(1, pts.size()):
				cum.append(cum[j - 1] + pts[j].distance_to(pts[j - 1]))
			if segs.is_empty():
				continue
			river_chains.append({"pts": pts, "segs": segs, "cum": cum, "taper": mouth_start != mouth_end, "mouth": mouth, "shore": shore, "sea_dir": sea_dir, "seed": seed})


func _river_width(ch: Dictionary, j: int) -> float:
	var pts: PackedVector2Array = ch.pts
	var n := pts.size()
	var w: float = lerpf(0.45, 1.0, float(j) / maxf(1.0, n - 1)) if ch.taper else 0.85
	var cum: PackedFloat32Array = ch.cum
	w *= 0.85 + 0.3 * (0.5 + 0.5 * _noise1(cum[j] / (Hex.SIZE * 1.3), int(ch.get("seed", 0)) + 7))  # pools and narrows
	if ch.get("mouth", false):
		var to_shore: float = pts[j].distance_to(ch.shore)
		var past: bool = (pts[j] - ch.shore).dot(ch.sea_dir) > 0.0
		var f := 1.0 if past else 1.0 - smoothstep(0.0, Hex.SIZE * ESTUARY_LEN, to_shore)
		w *= 1.0 + MOUTH_FLARE * pow(f, 1.6)
	return w


## Centre of the water hex touching a river's end (a hex corner).
func _water_beside(p: Vector2) -> Vector2:
	var best := p
	var bd := 1e9
	for i in 6:
		var h := Hex.from_pixel(p + Vector2.from_angle(TAU * i / 6.0 + 0.5) * 10.0)
		if tiles.has(h) and tiles[h].terrain == "water":
			var c := Hex.to_pixel(h)
			if c.distance_to(p) < bd:
				bd = c.distance_to(p)
				best = c
	return best


func _near_water(p: Vector2) -> bool:
	for i in 6:
		var h := Hex.from_pixel(p + Vector2.from_angle(TAU * i / 6.0 + 0.5) * 10.0)
		if tiles.has(h) and tiles[h].terrain == "water":
			return true
	return false


func _meander(pts: PackedVector2Array, seed: int) -> PackedVector2Array:
	if pts.size() < 2:
		return pts
	# even spacing
	var step := 3.0
	var even := PackedVector2Array([pts[0]])
	var carry := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var seg := a.distance_to(b)
		var t := step - carry
		while t <= seg:
			even.append(a.lerp(b, t / seg))
			t += step
		carry = seg - (t - step)
	if even[even.size() - 1].distance_to(pts[pts.size() - 1]) > 0.5:
		even.append(pts[pts.size() - 1])
	var n := even.size()
	var total := (n - 1) * step
	var out := PackedVector2Array()
	for j in n:
		var d := (even[mini(j + 1, n - 1)] - even[maxi(j - 1, 0)]).normalized()
		var nv := Vector2(-d.y, d.x)
		var sdist := j * step
		var amp := Hex.SIZE * MEANDER * smoothstep(0.0, Hex.SIZE * 0.9, sdist) * smoothstep(0.0, Hex.SIZE * 0.9, total - sdist)
		var off := 0.65 * _noise1(sdist / (Hex.SIZE * 1.7), seed) + 0.35 * _noise1(sdist / (Hex.SIZE * 0.6), seed + 91)
		out.append(even[j] + nv * off * amp)
	return _chaikin(out, 1)


## Smooth 1-D value noise in -1..1.
func _noise1(x: float, seed: int) -> float:
	var i := floori(x)
	var f := x - i
	f = f * f * (3.0 - 2.0 * f)
	var a := _hash1(i, seed)
	var b := _hash1(i + 1, seed)
	return lerpf(a, b, f)


func _hash1(i: int, seed: int) -> float:
	var h := (i * 374761393 + seed * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 5000.0 - 1.0


func _chaikin(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var cur := pts
	for it in iterations:
		if cur.size() < 3:
			return cur
		var out := PackedVector2Array([cur[0]])
		for i in cur.size() - 1:
			var a := cur[i]
			var b := cur[i + 1]
			if i > 0:
				out.append(a.lerp(b, 0.25))
			if i < cur.size() - 2:
				out.append(a.lerp(b, 0.75))
		out.append(cur[cur.size() - 1])
		cur = out
	return cur


func _draw_rivers() -> void:
	_ensure_river_chains()
	var s := Hex.SIZE / 40.0
	var rt := _river_tex()
	# collect the explored chains first, so every bank is drawn before any water:
	# otherwise one river's bank cuts a dark line through the other where they meet
	var todo := []
	for ch in river_chains:
		var explored := false
		var seen := false
		for i in ch.segs:
			var seg: Array = river_segments[i]
			if tiles[seg[0]].explored or tiles[seg[1]].explored:
				explored = true
			if visible_tiles.has(seg[0]) or visible_tiles.has(seg[1]):
				seen = true
		if not explored:
			continue
		var pts: PackedVector2Array = ch.pts
		var n: int = pts.size()
		# a river reaching the sea stops just before the shore here: the mouth layer
		# (_draw_river_mouths) draws the rest over the beach and fades it out in the water,
		# so no hard end shows through the shallow coast water
		if ch.get("mouth", false):
			var cum: PackedFloat32Array = ch.cum
			var into: float = pts[n - 1].distance_to(_water_beside(pts[n - 1])) * (0.55 / 0.45)
			var stop: float = cum[n - 1] - into - Hex.SIZE * 0.85  # where the mouth layer is still solid
			while n > 2 and cum[n - 1] > stop:
				n -= 1
			pts = pts.slice(0, n)
		var widths := PackedFloat32Array()
		for j in n:
			widths.append(_river_width(ch, j))
		todo.append([pts, widths, not seen])
	# everything is opaque, so overlapping strips at bends and junctions leave no marks
	if rt:
		# 1: wet bank, the ground on either side a little darker
		for it in todo:
			_river_strip(it[0], it[1], 11.0 * s, Color.WHITE, null, it[2], true)
		# 2: the water, a lighter copy of the sea texture laid out in world space like the sea
		for it in todo:
			_river_strip(it[0], it[1], 6.5 * s, Art.shade(Color.WHITE, it[2]), rt, it[2], false)
	else:
		for it in todo:
			_river_strip(it[0], it[1], 9.0 * s, Art.shade(Color(0.1, 0.25, 0.45), it[2]), null, it[2], false)
		for it in todo:
			_river_strip(it[0], it[1], 5.5 * s, Art.shade(Color(0.3, 0.6, 0.9), it[2]), null, it[2], false)


func _draw_mountain(h: Vector2i) -> bool:
	var cold := 0
	var dry := 0
	for d in Hex.DIRS:
		var n: Vector2i = h + d
		if tiles.has(n):
			if tiles[n].terrain == "tundra":
				cold += 1
			elif tiles[n].terrain == "desert":
				dry += 1
	var group := "mountain%d"
	var count := 6
	if cold > 0 and cold >= dry:
		group = "mountain_snow%d"
		count = 3
	elif dry > 0:
		group = "mountain_dry%d"
		count = 3
	var id := group % (Art.tile_rng(h, 23).randi() % count)
	if Assets.texture("sprite", id) == null:
		id = "mountain%d" % (Art.tile_rng(h, 23).randi() % 6)  # a temperate one if the others are missing
	# a little jitter in place and size, so a range doesn't look like a grid of stamps
	var jr := Art.tile_rng(h, 29)
	var foot := Hex.to_pixel(h) + Vector2(jr.randf_range(-0.12, 0.12), 0.62 + jr.randf_range(-0.06, 0.06)) * Hex.SIZE
	var size := Hex.SIZE * MOUNTAIN_SIZE * jr.randf_range(0.92, 1.08)
	return Art.art(self, "sprite", id, foot, size, not visible_tiles.has(h), Color.WHITE, true)


func _draw_hills(h: Vector2i) -> bool:
	var cold := 0
	var dry := 0
	for d in Hex.DIRS:
		var n: Vector2i = h + d
		if tiles.has(n):
			if tiles[n].terrain == "tundra":
				cold += 1
			elif tiles[n].terrain == "desert":
				dry += 1
	var id := "hills%d" % (Art.tile_rng(h, 43).randi() % 6)
	if cold > 0 and cold >= dry:
		id = "hills_cold%d" % (Art.tile_rng(h, 43).randi() % 3)
	elif dry > 0:
		id = "hills_dry%d" % (Art.tile_rng(h, 43).randi() % 3)
	if Assets.texture("sprite", id) == null:
		id = "hills%d" % (Art.tile_rng(h, 43).randi() % 6)
	var jr := Art.tile_rng(h, 47)
	var foot := Hex.to_pixel(h) + Vector2(jr.randf_range(-0.12, 0.12), 0.55 + jr.randf_range(-0.06, 0.06)) * Hex.SIZE
	var size := Hex.SIZE * HILLS_SIZE * jr.randf_range(0.92, 1.08)
	return Art.art(self, "sprite", id, foot, size, not visible_tiles.has(h), Color.WHITE, true)


func _forest_kind(h: Vector2i) -> String:
	for d in Hex.DIRS:
		if tiles.has(h + d) and tiles[h + d].terrain == "tundra":
			return "taiga"
	var half := map_h / 2.0
	var lat := absf(h.y - half) / half
	var c := Hex.to_pixel(h)
	lat += _noise1(c.x / (Hex.SIZE * 6.0), 41) * 0.12  # wavy borders between the belts
	if lat > TAIGA_FROM:
		return "taiga"
	if lat < JUNGLE_BELT:
		return "jungle"
	return "forest"


func _draw_forest(h: Vector2i) -> bool:
	var kind := _forest_kind(h)
	var count := 6 if kind == "jungle" else 3
	var id := "%s%d" % [kind, Art.tile_rng(h, 31).randi() % count]
	if Assets.texture("sprite", id) == null:
		return false  # no picture: the old scattered trees are drawn
	var jr := Art.tile_rng(h, 37)
	var foot := Hex.to_pixel(h) + Vector2(jr.randf_range(-0.12, 0.12), 0.72 + jr.randf_range(-0.06, 0.06)) * Hex.SIZE
	var size := Hex.SIZE * FOREST_SIZE * jr.randf_range(0.92, 1.08)
	return Art.art(self, "sprite", id, foot, size, not visible_tiles.has(h), Color.WHITE, true)


## The sea texture lightened towards shallow river water (made once, small: rivers are narrow).
func _river_tex() -> Texture2D:
	var wt := Art.ground_tex("water")
	if wt == null:
		return null
	if _river_tex_from != wt:
		var img := wt.get_image()
		if img == null:
			return null
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGB8)
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		var shallow := Color(0.3, 0.6, 0.64)
		for y in 256:
			for x in 256:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, c.lerp(shallow, 0.42).lightened(0.04))
		img.generate_mipmaps()
		_river_tex_cache = ImageTexture.create_from_image(img)
		_river_tex_from = wt
	return _river_tex_cache


## One river chain as a smooth strip with round ends; width per point = w * widths[j].
## bank = colour each vertex with the darkened ground beside it instead of col.
func _river_strip(pts: PackedVector2Array, widths: PackedFloat32Array, w: float, col: Color, tex: Texture2D, dim: bool, bank: bool, fade := PackedFloat32Array()) -> void:
	var n := pts.size()
	if n < 2:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var lc := PackedColorArray()
	var rc := PackedColorArray()
	var mc := PackedColorArray()
	for j in n:
		var d := (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)]).normalized()
		var nv := Vector2(-d.y, d.x)
		var nrm := nv * w * widths[j] * 0.5
		left.append(pts[j] + nrm)
		right.append(pts[j] - nrm)
		var a := col
		var b := col
		if bank:
			a = _ground_col(pts[j] + nv * 12.0, dim)
			b = _ground_col(pts[j] - nv * 12.0, dim)
		var mid := a.lerp(b, 0.5)
		if not fade.is_empty():
			# (set on the colour before appending: changing an element of a packed array
			# in place, lc[j].a *= f, silently does nothing)
			a.a *= fade[j]
			b.a *= fade[j]
			mid.a *= fade[j]
		lc.append(a)
		rc.append(b)
		mc.append(mid)
	for j in n - 1:
		var quad := PackedVector2Array([left[j], left[j + 1], right[j + 1], right[j]])
		_tex_poly(quad, PackedColorArray([lc[j], lc[j + 1], rc[j + 1], rc[j]]), tex)
	for j in ([0, n - 1] if fade.is_empty() else []):  # a fading stretch joins a river that already has its caps
		var r: float = w * widths[j] * 0.5
		var fan := PackedVector2Array()
		for k in 12:
			fan.append(pts[j] + Vector2.from_angle(TAU * k / 12.0) * r)
		var fc := PackedColorArray()
		fc.resize(12)
		fc.fill(mc[j])
		_tex_poly(fan, fc, tex)


## A strip that is solid across its middle (width w_in) and fades to nothing at its
## outer edges (width w_out), for soft sandy banks. fade = strength per point.
func _soft_strip(pts: PackedVector2Array, widths: PackedFloat32Array, w_in: float, w_out: float, col: Color, fade: PackedFloat32Array) -> void:
	var n := pts.size()
	if n < 2:
		return
	var ci: CanvasItem = _river_ci if _river_ci else self
	var lo := PackedVector2Array()
	var li := PackedVector2Array()
	var ri := PackedVector2Array()
	var ro := PackedVector2Array()
	var cs := PackedColorArray()
	for j in n:
		var d := (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)]).normalized()
		var nv := Vector2(-d.y, d.x)
		lo.append(pts[j] + nv * w_out * widths[j] * 0.5)
		li.append(pts[j] + nv * w_in * widths[j] * 0.5)
		ri.append(pts[j] - nv * w_in * widths[j] * 0.5)
		ro.append(pts[j] - nv * w_out * widths[j] * 0.5)
		cs.append(Color(col, col.a * fade[j]))
	for j in n - 1:
		var c0 := cs[j]
		var c1 := cs[j + 1]
		var z0 := Color(c0, 0.0)
		var z1 := Color(c1, 0.0)
		ci.draw_polygon(PackedVector2Array([lo[j], lo[j + 1], li[j + 1], li[j]]), PackedColorArray([z0, z1, c1, c0]))
		ci.draw_polygon(PackedVector2Array([li[j], li[j + 1], ri[j + 1], ri[j]]), PackedColorArray([c0, c1, c1, c0]))
		ci.draw_polygon(PackedVector2Array([ri[j], ri[j + 1], ro[j + 1], ro[j]]), PackedColorArray([c0, c1, z1, z0]))


## Average ground colour at a point, darkened like wet earth (for river banks).
func _ground_col(p: Vector2, dim: bool) -> Color:
	var h := Hex.from_pixel(p)
	var kind: String = tiles[h].terrain if tiles.has(h) else "grassland"
	var c: Color = _avg_color(kind) if kind != "water" else Color(0.55, 0.5, 0.36)
	return Art.shade(c.darkened(0.32), dim)


func _tex_poly(poly: PackedVector2Array, cols: PackedColorArray, tex: Texture2D) -> void:
	var ci: CanvasItem = _river_ci if _river_ci else self
	if tex:
		var uvs := PackedVector2Array()
		for q in poly:
			uvs.append(q / Art.WATER_TEX_PX)
		ci.draw_polygon(poly, cols, uvs, tex)
	else:
		ci.draw_polygon(poly, cols)


## Map icons (materials, resource badges, yields) on their own layer above the coast and
## river mouths, so the beach drawn by the coast shader never covers them.
func _draw_map_icons() -> void:
	var ci := icons_fx
	var nums := bool(GameSettings.get_value("food_numbers"))
	for h in tiles:
		var t: Dictionary = tiles[h]
		if not t.explored:
			continue
		var dim := not visible_tiles.has(h)
		var c := Hex.to_pixel(h)
		if t.mat != "":
			Art.material(ci, c, t.mat, dim)
		if t.get("res", "") != "":
			if _res_known(player, t.res):
				Art.resource(ci, c, t.res, dim)
			else:
				Art.unknown_resource(ci, c, font, dim)  # something is there, but your people can't tell what yet
		if nums and GameData.TERRAIN[t.terrain].passable:
			Art.yields(ci, c, t.game, t.plants, font, dim)


## River mouths, drawn above the coast layer: the last stretch of each river that reaches
## the sea or a lake, running over the beach and fading out in the water.
func _draw_river_mouths() -> void:
	_ensure_river_chains()
	var rt := _river_tex()
	if rt == null:
		return
	var s := Hex.SIZE / 40.0
	var todo := []
	for ch in river_chains:
		if not ch.get("mouth", false):
			continue
		var explored := false
		var seen := false
		for i in ch.segs:
			var seg: Array = river_segments[i]
			explored = explored or tiles[seg[0]].explored or tiles[seg[1]].explored
			seen = seen or visible_tiles.has(seg[0]) or visible_tiles.has(seg[1])
		if not explored:
			continue
		var pts: PackedVector2Array = ch.pts
		var cum: PackedFloat32Array = ch.cum
		var n := pts.size()
		var total: float = cum[n - 1]
		var into: float = pts[n - 1].distance_to(_water_beside(pts[n - 1])) * (0.55 / 0.45)  # length run into the water
		# start well inland, where the beach doesn't reach: there this layer is identical to the
		# river drawn under it, so the join can't be seen; only the part in the water fades
		var reach_len := into + Hex.SIZE * (ESTUARY_LEN + 0.4)
		var sub := PackedVector2Array()
		var widths := PackedFloat32Array()
		var fade := PackedFloat32Array()
		var bank_fade := PackedFloat32Array()
		var sand := PackedFloat32Array()
		var soft := PackedFloat32Array()
		for k in n:
			var from_end: float = total - cum[k]
			if from_end <= reach_len:
				sub.append(pts[k])
				widths.append(_river_width(ch, k))  # same widths as the river below
				# fades out right at the shore into the opening the coast shader cuts in the beach,
				# so no river strip with hard sides lies out in the sea
				fade.append(smoothstep(into + Hex.SIZE * 0.05, into + Hex.SIZE * 0.5, from_end))
				bank_fade.append(smoothstep(Hex.SIZE * 0.45, Hex.SIZE * 0.8, from_end - into))
				# the water's edges soften towards the shore, so it melts into the open water
				soft.append(1.0 - smoothstep(Hex.SIZE * 0.4, Hex.SIZE * 1.2, from_end - into))
				# sand grows in over the last stretch before the shore and fades out in the water
				var to_shore := from_end - into
				# (gone before the shore: there the coast shader opens the beach into water with its
				# own sandy edges, see mouth_cut)
				sand.append((1.0 - smoothstep(Hex.SIZE * 0.2, Hex.SIZE * ESTUARY_LEN, to_shore)) * smoothstep(Hex.SIZE * 0.5, Hex.SIZE * 0.85, to_shore) * 0.95)
		# a sandbar in the widening river, a little upstream of the shore
		var bar := -1
		var bd := 1e9
		for k in sub.size():
			var fe: float = total - cum[n - sub.size() + k]
			var dd: float = absf(fe - (into + Hex.SIZE * 0.55))
			if dd < bd:
				bd = dd
				bar = k
		todo.append([sub, widths, fade, not seen, bank_fade, sand, bar, soft])
	_river_ci = river_fx
	for it in todo:
		# sandy banks at the estuary instead of dark wet earth: three widths with falling
		# strength, so the sand fades softly into the land instead of ending in a hard line
		_soft_strip(it[0], it[1], 14.0 * s, 25.0 * s, Art.shade(Color(0.87, 0.79, 0.56, 0.95), it[3]), it[5])
	for it in todo:
		var bf := PackedFloat32Array()
		for k in it[4].size():
			bf.append(it[4][k] * clampf(1.0 - it[5][k] * 1.6, 0.0, 1.0))
		_river_strip(it[0], it[1], 11.0 * s, Color.WHITE, null, it[3], true, bf)
	for it in todo:
		_feather_strip(it[0], it[1], 6.5 * s, Art.shade(Color.WHITE, it[3]), rt, it[2], it[7])
	for it in todo:
		# shallow, sandy water along the edges of the estuary
		var edge := PackedFloat32Array()
		for k in it[5].size():
			edge.append(it[5][k] * it[2][k])
		_edge_strip(it[0], it[1], 6.5 * s, Art.shade(Color(0.8, 0.76, 0.54, 0.7), it[3]), edge)
		_sandbar(it[0], it[1], it[6], 6.5 * s, it[3])
	_river_ci = null


## River water whose edges fade out softly where soft[k] is 1 (hard edges where it is 0).
func _feather_strip(pts: PackedVector2Array, widths: PackedFloat32Array, w: float, col: Color, tex: Texture2D, fade: PackedFloat32Array, soft: PackedFloat32Array) -> void:
	var n := pts.size()
	if n < 2:
		return
	var lo := PackedVector2Array()
	var li := PackedVector2Array()
	var ri := PackedVector2Array()
	var ro := PackedVector2Array()
	var cs := PackedColorArray()
	for j in n:
		var d := (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)]).normalized()
		var nv := Vector2(-d.y, d.x)
		var half := w * widths[j] * 0.5
		var inner := half * lerpf(1.0, 0.45, soft[j])
		lo.append(pts[j] + nv * half)
		li.append(pts[j] + nv * inner)
		ri.append(pts[j] - nv * inner)
		ro.append(pts[j] - nv * half)
		cs.append(Color(col, col.a * fade[j]))
	for j in n - 1:
		var c0 := cs[j]
		var c1 := cs[j + 1]
		# the outer edge keeps a little colour where soft is 0, so it stays a hard edge there
		var z0 := Color(c0, c0.a * (1.0 - soft[j]))
		var z1 := Color(c1, c1.a * (1.0 - soft[j + 1]))
		_tex_poly(PackedVector2Array([li[j], li[j + 1], ri[j + 1], ri[j]]), PackedColorArray([c0, c1, c1, c0]), tex)
		if soft[j] > 0.01 or soft[j + 1] > 0.01:  # no feathered edge yet: nothing to draw outside
			_tex_poly(PackedVector2Array([lo[j], lo[j + 1], li[j + 1], li[j]]), PackedColorArray([z0, z1, c1, c0]), tex)
			_tex_poly(PackedVector2Array([ri[j], ri[j + 1], ro[j + 1], ro[j]]), PackedColorArray([c0, c1, z1, z0]), tex)


## Light sandy shallows along both edges of a strip of width w (clear in the middle).
func _edge_strip(pts: PackedVector2Array, widths: PackedFloat32Array, w: float, col: Color, fade: PackedFloat32Array) -> void:
	var n := pts.size()
	if n < 2:
		return
	var ci: CanvasItem = _river_ci if _river_ci else self
	for j in n - 1:
		var q: Array = []
		for k in [j, j + 1]:
			var d := (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized()
			var nv := Vector2(-d.y, d.x)
			var half := w * widths[k] * 0.5
			q.append([pts[k] + nv * half, pts[k] + nv * half * 0.45, pts[k] - nv * half * 0.45, pts[k] - nv * half, Color(col, col.a * fade[k])])
		var c0: Color = q[0][4]
		var c1: Color = q[1][4]
		ci.draw_polygon(PackedVector2Array([q[0][0], q[1][0], q[1][1], q[0][1]]), PackedColorArray([c0, c1, Color(c1, 0.0), Color(c0, 0.0)]))
		ci.draw_polygon(PackedVector2Array([q[0][3], q[1][3], q[1][2], q[0][2]]), PackedColorArray([c0, c1, Color(c1, 0.0), Color(c0, 0.0)]))


## A small sandbar lying along the flow in the middle of a wide river mouth.
func _sandbar(pts: PackedVector2Array, widths: PackedFloat32Array, k: int, w: float, dim: bool) -> void:
	if k < 1 or k >= pts.size() - 1 or widths[k] < 1.5:
		return  # only where the river has widened enough
	var ci: CanvasItem = _river_ci if _river_ci else self
	var d := (pts[k + 1] - pts[k - 1]).normalized()
	var nv := Vector2(-d.y, d.x)
	var half := w * widths[k] * 0.5
	var c := pts[k] + nv * half * 0.18
	var length := half * 1.0
	var thick := half * 0.3
	for layer in [[1.35, 0.35], [1.0, 0.95]]:
		var poly := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20.0
			# a slightly lopsided ellipse, pointed downstream
			var r := 1.0 + 0.25 * maxf(0.0, cos(a))
			poly.append(c + d * cos(a) * length * r * layer[0] + nv * sin(a) * thick * layer[0])
		ci.draw_colored_polygon(poly, Art.shade(Color(0.9, 0.82, 0.6, layer[1]), dim))


# ================================================================ drawing

## Make Camp picker: the land a camp on the hovered hex would work (gold, red when the hex is taken),
## a pulsing tent mark on the site and the food it would give.
## Site picker over the whole visible map (Civ settler lens): every valid hex tinted by its stars, and the
## suggested sites marked with a number, their stars and the icons of their strongest yields.
func _draw_camp_suggestions(ci: CanvasItem) -> void:
	for h in pick_ratings:
		var st: int = pick_ratings[h].stars
		if st <= 0:
			continue
		var col := Color(0.35, 0.9, 0.4) if st >= 4 else (Color(0.85, 0.9, 0.35) if st == 3 else Color(0.9, 0.6, 0.3))
		ci.draw_colored_polygon(Hex.corners(Hex.to_pixel(h)), Color(col, 0.05 + 0.035 * st))
	for i in camp_sugs.size():
		var r: Dictionary = camp_sugs[i]
		var c := Hex.to_pixel(r.hex)
		_outline(ci, r.hex, Color(1.0, 0.82, 0.35, 0.9), 2.5)
		var bc := c + Vector2(0, -24)
		ci.draw_circle(bc, 13.0, Color(0.12, 0.09, 0.05, 0.92))
		ci.draw_arc(bc, 13.0, 0, TAU, 24, Color(1.0, 0.82, 0.35), 2.0)
		var num := str(i + 1)
		var w := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		ci.draw_string(font, bc + Vector2(-w / 2, 6), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.85, 0.45))
		var stars := "★".repeat(r.stars)
		var sw := font.get_string_size(stars, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		# the two strongest yields as icons (camp: food surplus counts as food)
		var vals := []
		for k in GameData.SITE_CATS:
			var v: float = r.surplus * 3.0 if (k == "food" and r.kind == "camp") else r[k]
			vals.append([v, k])
		vals.sort_custom(func(x, y): return x[0] > y[0])
		var bw: float = maxf(sw, 40.0) + 10.0
		ci.draw_rect(Rect2(c + Vector2(-bw / 2, 12), Vector2(bw, 34)), Color(0, 0, 0, 0.62))
		ci.draw_string(font, c + Vector2(-sw / 2, 24), stars, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.4))
		var extra := []
		if r.water != "":
			extra.append("~")
		if r.defence >= 2:
			extra.append("▲")
		var ix := c.x - 19
		for j in 2:
			if vals[j][0] <= 0.0:
				continue
			var tex := Assets.texture("icon", "yields/" + GameData.SITE_CAT_ICONS[vals[j][1]])
			if tex:
				ci.draw_texture_rect(tex, Rect2(Vector2(ix, c.y + 28), Vector2(16, 16)), false)
			ix += 18
		if not extra.is_empty():
			ci.draw_string(font, Vector2(ix + 1, c.y + 42), "".join(extra), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.5, 0.8, 1.0))


func _draw_camp_pick(ci: CanvasItem, b: Band, time: float) -> void:
	var ok := pick_ratings.has(hover) or hover == b.pos and _camp_spot_block(hover, b) == ""
	var area := _camp_area(hover) if pick_kind == "camp" else _village_area(hover)
	var col := Color(1.0, 0.82, 0.35) if ok else Color(1.0, 0.4, 0.35)
	for h in area:
		ci.draw_colored_polygon(Hex.corners(Hex.to_pixel(h)), Color(col, 0.13))
		_outline(ci, h, Color(col, 0.85), 2.0)
	var c := Hex.to_pixel(hover)
	var pulse := 0.6 + 0.4 * sin(time * 4.0)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -16), c + Vector2(-13, 8), c + Vector2(13, 8)]), Color(col, 0.55 + 0.35 * pulse))
	if ok and pick_kind == "settlement" and pick_ratings.has(hover):
		var st := "★".repeat(pick_ratings[hover].stars) + "☆".repeat(5 - pick_ratings[hover].stars)
		var sw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		ci.draw_rect(Rect2(c + Vector2(-sw / 2 - 6, 14), Vector2(sw + 12, 21)), Color(0, 0, 0, 0.65))
		ci.draw_string(font, c + Vector2(-sw / 2, 30), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.85, 0.4))
	elif ok:
		var cp := _camp_site_preview(b, hover)
		var txt := "%+.0f food" % (cp.food - b.population)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		ci.draw_rect(Rect2(c + Vector2(-w / 2 - 6, 14), Vector2(w + 12, 21)), Color(0, 0, 0, 0.65))
		ci.draw_string(font, c + Vector2(-w / 2, 30), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.6, 1.0, 0.5) if cp.food >= b.population else Color(1.0, 0.7, 0.5))
	else:
		var txt2 := "No camp"
		var w2 := font.get_string_size(txt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		ci.draw_rect(Rect2(c + Vector2(-w2 / 2 - 6, 14), Vector2(w2 + 12, 21)), Color(0, 0, 0, 0.65))
		ci.draw_string(font, c + Vector2(-w2 / 2, 30), txt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)


func _outline(ci: CanvasItem, h: Vector2i, col: Color, width: float) -> void:
	var pts := Hex.corners(Hex.to_pixel(h))
	pts.append(pts[0])
	ci.draw_polyline(pts, col, width)


## Hex corners at full size: neighbouring hexes share their edges exactly, so a
## see-through fill over several hexes shows no hairline gaps between them.
func _full_corners(c: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := deg_to_rad(60.0 * i - 30.0)
		pts.append(c + Vector2(cos(a), sin(a)) * Hex.SIZE)
	return pts


func _is_shallow(h: Vector2i) -> bool:
	for n in Hex.neighbors(h):
		if _passable(n):
			return true
	return false


## Static layer: terrain, points of interest, curiosities. Redrawn only when something changes.
func _draw() -> void:
	if land_img == null and water_fx:
		_build_coast_textures()  # also builds the blended ground, so land is never drawn twice
	for h in tiles:
		var t: Dictionary = tiles[h]
		var c := Hex.to_pixel(h)
		if not t.explored:
			Art.unexplored(self, h, c)
			continue
		var dim := not visible_tiles.has(h)
		if not (ground_ok and t.terrain != "water"):  # land is drawn by the ground shader when it can
			Art.terrain(self, h, t.terrain, c, dim, t.terrain == "water" and _is_shallow(h))
		var cap: float = t.game_max + t.plants_max
		if cap > 0.0:
			var left: float = (t.game + t.plants) / cap
			if left < 0.6:
				Art.depleted(self, h, c, 1.0 - left / 0.6)
		if t.terrain != "water" and not ground_ok:
			_outline(self, h, Color(0, 0, 0, 0.07), 1.0)
	if not ground_ok:
		_draw_blends()
	_draw_rivers()
	if _season() == 3:
		for h in tiles:
			if tiles[h].explored and GameData.TERRAIN[tiles[h].terrain].passable:
				draw_colored_polygon(Hex.corners(Hex.to_pixel(h)), Color(0.88, 0.94, 1.0, 0.22))
	if decor_order.is_empty():
		decor_order = tiles.keys()
		decor_order.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for h in decor_order:
		if tiles[h].explored:
			if tiles[h].terrain == "mountain" and _draw_mountain(h):
				continue
			if tiles[h].terrain == "forest" and _draw_forest(h):
				continue
			if tiles[h].terrain == "hills" and _draw_hills(h):
				continue
			Art.decor(self, h, tiles[h].terrain, Hex.to_pixel(h), not visible_tiles.has(h))
	for h in tiles:
		var t: Dictionary = tiles[h]
		if not t.explored:
			continue
		if t.poi != "":
			Art.poi(self, Hex.to_pixel(h), t.poi, t.poi_used, not visible_tiles.has(h))
		if t.curio != "":
			Art.curio(self, Hex.to_pixel(h), t.curio, not visible_tiles.has(h))
	if water_fx:
		_update_coast_visibility()
		water_fx.queue_redraw()
		coast_fx.queue_redraw()
		river_fx.queue_redraw()
		icons_fx.queue_redraw()
		fog_fx.queue_redraw()
	_update_season_tint()


## Movement range of the selected unit: a faint wash over the hexes it can reach, a soft
## glow on the inside of the border, and a clean white edge with rounded corners on top.
func _draw_reach(ci: CanvasItem, time: float) -> void:
	var b := selected
	for h in reach:
		if h != b.pos:
			ci.draw_colored_polygon(_full_corners(Hex.to_pixel(h)), Color(1, 1, 1, 0.05))
	var edges: Array = []  # [corner a, corner b, hex centre]
	for h in reach:
		var c := Hex.to_pixel(h)
		var pts := _full_corners(c)
		for i in 6:
			if not reach.has(h + Hex.DIRS[i]):
				# the hex edge that faces neighbour direction i
				edges.append([pts[(6 - i) % 6], pts[(7 - i) % 6], c])
	var glow := 0.85 + 0.15 * sin(time * 2.0)
	var inner := 12.0 * Hex.SIZE / 40.0
	for e in edges:
		var ca: Vector2 = e[0]
		var cb: Vector2 = e[1]
		var c: Vector2 = e[2]
		var ia := ca + (c - ca).normalized() * inner
		var ib := cb + (c - cb).normalized() * inner
		ci.draw_polygon(PackedVector2Array([ca, cb, ib, ia]), PackedColorArray([Color(1, 1, 1, 0.22 * glow), Color(1, 1, 1, 0.22 * glow), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)]))
	for e in edges:
		ci.draw_line(e[0], e[1], Color(1, 1, 1, 0.12 * glow), 8.0, true)
	for e in edges:
		ci.draw_line(e[0], e[1], Color(1, 1, 1, 0.25 * glow), 4.5, true)
	for e in edges:
		ci.draw_line(e[0], e[1], Color(1, 1, 1, 0.9), 2.0, true)
		ci.draw_circle(e[0], 1.0, Color(1, 1, 1, 0.9))  # rounded joins
		ci.draw_circle(e[1], 1.0, Color(1, 1, 1, 0.9))


## Dynamic layer: reach, routes, animals, bands, cities. Redrawn every frame.
func _draw_overlay() -> void:
	var ci := overlay
	var time := Time.get_ticks_msec() / 1000.0
	var b := selected
	if lens != "":
		_draw_lens(ci)
	for t in tribes:
		for ob in t.bands:
			if ob.camped and ob != b and (t == player or visible_tiles.has(ob.pos)):
				for h in _camp_area(ob.pos):
					_outline(ci, h, Color(t.color, 0.55), 2.0)
	if b and not game_over:
		if b.camped:
			for h in _camp_area(b.pos):
				_outline(ci, h, Color(1, 0.85, 0.3, 0.9), 2.0)
		else:
			# Where the band can get to this turn
			_draw_reach(ci, time)
	# Queued routes of your other bands (faint)
	for ob in player.bands:
		if not ob.path.is_empty() and (ob != b or preview.is_empty()):
			Art.route(ci, ob.pos, ob.path, _route_turns(ob, ob.path), font, ob != b, "")
	if b and not preview.is_empty():
		var kind := "hunt" if _animal_at(preview[-1]) >= 0 else ""
		Art.route(ci, b.pos, preview, _route_turns(b, preview), font, false, kind)
	if camp_pick and pick_band != null:
		_draw_camp_suggestions(ci)
		if tiles.has(hover) and _passable(hover) and tiles[hover].explored:
			_draw_camp_pick(ci, pick_band, time)
	for h in poi_list:
		Art.poi_glow(ci, Hex.to_pixel(h), tiles[h].poi, time, not visible_tiles.has(h))
	for h in curio_list:
		Art.curio_glow(ci, Hex.to_pixel(h), time, not visible_tiles.has(h))
	for id in wonder_sites:
		var ws: Dictionary = wonder_sites[id]
		if tiles[ws.pos].explored:
			Art.wonder(ci, Hex.to_pixel(ws.pos) + Vector2(0, -6), id, 1.0, time, 1.0)
	if not player.wonder.is_empty():
		var wp: Vector2i = player.wonder.pos
		Art.wonder(ci, Hex.to_pixel(wp) + Vector2(18, -18), player.wonder.id, 0.6, time, player.wonder.progress / float(GameData.WONDERS[player.wonder.id].work))
	_draw_borders(ci)
	for city in cities:
		if tiles[city.pos].explored:
			Art.city(ci, Hex.to_pixel(city.pos), city.owner.color, font, "Village of " + city.owner.tribe_name.replace(" Tribe", ""))
	for oh in tiles:
		var ow: int = tiles[oh].get("outpost", -1)
		if ow >= 0 and tiles[oh].explored:
			_draw_outpost(ci, oh, tribes[ow].color, 1.0, not visible_tiles.has(oh))
	for t in tribes:
		for ob in t.bands:
			if ob.outpost_turns > 0 and (t == player or visible_tiles.has(ob.pos)):
				_draw_outpost(ci, ob.pos, t.color, 1.0 - ob.outpost_turns / float(OUTPOST_TURNS + 1), false)
	for a in animals:
		if visible_tiles.has(a.pos) or not (a.vq as Array).is_empty():
			var mv := Vector2.ZERO
			if not (a.vq as Array).is_empty():
				mv = (a.vq[0] as Vector2) - (a.vis as Vector2)
			Art.wild(ci, a.vis, a.kind, font, time, mv)
	var drawn := {}
	for t in tribes:
		for ob in t.bands:
			if t != player and not visible_tiles.has(ob.pos):
				continue
			if t == player and ob.vq.is_empty():
				var stack := _stack_at(ob.pos, player)
				if stack.size() > 1:
					var top: Band = b if stack.has(b) else stack[0]
					for u in stack:
						if u.hearth:
							top = u  # the Clan is always drawn; its escorts show as shields beside it
					if ob != top:
						continue
					var soldiers := stack.filter(func(u): return not u.hearth)
					if not drawn.has(ob.pos) and not soldiers.is_empty():
						drawn[ob.pos] = soldiers
				elif not ob.hearth:
					drawn[ob.pos] = [ob]  # a lone unit also gets its card (experience and stars)
			# units on the same spot are drawn once, as one figure per unit (the Clan's escorts are drawn beside it below)
			var group: Array = []
			var offset := Vector2.ZERO
			if not ob.hearth:
				group = _figure_group(ob)
				var lead: Band = b if group.has(b) else group[0]
				if ob != lead:
					continue
				group.erase(lead)
				group.push_front(lead)
				if t.bands.any(func(u): return u.hearth and u.vis.distance_to(ob.vis) < 2.0):
					if t == player and ob.vq.is_empty():
						continue  # drawn beside the Clan
					offset = Vector2(-24, 2)
			elif t == player and not ob.camped and ob.vq.is_empty() and _stack_at(ob.pos, player).size() > 1:
				offset = ESCORT_CLAN_SHIFT  # the Clan steps aside so its escort fits inside the hex
			var label := "" if t == player else t.tribe_name
			if t.minor:
				label = "%s (%s)" % [t.tribe_name, t.attitude()]
			if label != "" and ob != _label_band(t):
				label = ""  # one name per people, on its camp or largest visible group
			Art.band(ci, ob.vis, ob, t.color, font, time, label, ob == b, group, offset)
			if ob.camped:
				var btxt := ""
				var bfrac := 0.0
				if t == player and not t.build_queue.is_empty():
					var q0: Dictionary = t.build_queue[0]
					var tl := _queue_turns(t, 0)
					btxt = "⚒ %s · %d" % [_queue_name(q0), tl]
					bfrac = q0.done / q0.work
				var bname: String = t.tribe_name.replace(" Tribe", "")
				if t.minor:
					bname = "%s (%s)" % [t.tribe_name, t.attitude()]
				Art.camp_banner(ci, ob.vis, bname, ob.population, t.color, font, btxt, bfrac)
			if t != player and t.attitude() == "Hostile":
				ci.draw_arc(ob.vis + Vector2(0, 8), 36.0, 0, TAU, 32, Color(1, 0.25, 0.2, 0.8), 2.5)
	for pos in drawn:
		var st := _stack_at(pos, player)
		var units: Array = st.filter(func(u): return not u.hearth)
		var clan_here: Array = st.filter(func(u): return u.hearth)
		if not clan_here.is_empty():
			var c := Hex.to_pixel(pos)
			# the escort stands beside the Clan, inside the hex (and the selection ring)
			var at := ESCORT_POS_CAMP if clan_here[0].camped else ESCORT_POS
			var k := Hex.SIZE / 40.0
			if Art.unit_group(ci, c + at * k, units, k, player.color, time):
				Art.unit_pin(ci, c + (at + Vector2(0, -38)) * k, units[0].kind, units.size(), player.color, font, k * 1.4)
			else:
				for i in units.size():
					_draw_unit_badge(ci, c + (at + Vector2(0, -30 + i * 20)) * k, units[i])
		_draw_stack_card(ci, pos, units)
	_draw_effects(ci)
	if tiles.has(hover):
		_outline(ci, hover, Color.WHITE, 3.0)
		_draw_odds(ci)


## Civ style combat preview: with one of your units selected, hovering an animal or a rival camp
## shows above it the chance to win and to lose (and for hunts the risk of losing someone).
var _odds_cache_key := ""
var _odds_cache := []
## An outpost: a ring of stakes with a banner in the owner's colour, and its claimed land outlined.
## progress < 1 = still being built (fewer stakes, no banner).
## Territory borders as in Civ: a coloured line along every edge between a people's land and someone else's
## (or no one's), with a faint wash over the land. Only on explored hexes.
func _draw_borders(ci: CanvasItem) -> void:
	for h in tiles:
		var oi: int = tiles[h].get("owner", -1)
		if oi < 0 or not tiles[h].explored:
			continue
		var col: Color = tribes[oi].color
		var dim := not visible_tiles.has(h)
		var c := Hex.to_pixel(h)
		var pts := Hex.corners(c)
		ci.draw_colored_polygon(pts, Color(col, 0.05 if dim else 0.08))
		var nbs := Hex.neighbors(h)
		for i in 6:
			var n: Vector2i = nbs[i]
			if tiles.has(n) and tiles[n].get("owner", -1) == oi:
				continue
			# the edge facing neighbour n: the two corners closest to it
			var nc := Hex.to_pixel(n)
			var cs := []
			for k in pts.size():
				cs.append([pts[k].distance_squared_to(nc), pts[k]])
			cs.sort_custom(func(x, y): return x[0] < y[0])
			var a2: Vector2 = cs[0][1]
			var b2: Vector2 = cs[1][1]
			var inset := (c - (a2 + b2) / 2.0).normalized() * 2.5
			ci.draw_line(a2 + inset, b2 + inset, Color(col.lightened(0.15), 0.55 if dim else 0.9), 3.0)


func _draw_outpost(ci: CanvasItem, h: Vector2i, col: Color, progress: float, dim: bool) -> void:
	var c := Hex.to_pixel(h)
	if progress >= 1.0:
		_outline(ci, h, Color(col, 0.5 if dim else 0.8), 2.0)
	var base := c + Vector2(-16, 14)
	var wood := Color(0.45, 0.32, 0.18) if not dim else Color(0.32, 0.27, 0.22)
	var stakes := 7 if progress >= 1.0 else maxi(2, int(7 * progress))
	for i in stakes:
		var x := -12.0 + i * 4.0
		var top := base + Vector2(x + 12.0, -14.0 - (2.0 if i % 2 == 0 else 0.0))
		ci.draw_line(base + Vector2(x + 12.0, 0), top, wood, 2.5)
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-1.3, 0), top + Vector2(1.3, 0), top + Vector2(0, -3)]), wood)
	if progress >= 1.0:
		var pole := base + Vector2(14, 0)
		ci.draw_line(pole, pole + Vector2(0, -30), Color(0.3, 0.22, 0.14), 2.0)
		var fc := col if not dim else col.darkened(0.4)
		ci.draw_colored_polygon(PackedVector2Array([pole + Vector2(0, -30), pole + Vector2(13, -26), pole + Vector2(0, -21)]), fc)
		ci.draw_polyline(PackedVector2Array([pole + Vector2(0, -30), pole + Vector2(13, -26), pole + Vector2(0, -21)]), Color(0, 0, 0, 0.6), 1.0)


func _draw_odds(ci: CanvasItem) -> void:
	var b := selected
	if b == null or b.tribe != player or not visible_tiles.has(hover) or b.kind in ["scout", "leader", "canoe"]:
		return
	var win := -1.0
	var risk := -1.0
	var ai := _animal_at(hover)
	if ai >= 0:
		var kind: String = animals[ai].kind
		var key := "%s|%s|%d|%d|%d" % [kind, str(b.get_instance_id()), int(b.health), b.population, _stack_size(b.pos, player)]
		if key != _odds_cache_key:
			_odds_cache_key = key
			_odds_cache = _hunt_preview(b, kind)  # 200 simulated hunts: cached until something changes
		win = _odds_cache[0]
		risk = _odds_cache[2]
	else:
		var ob := _band_at(hover)
		if ob == null or ob.tribe == player or not ob.camped or _raid_protected(ob.tribe):
			return
		var f := _raid_force(ob.tribe)
		var mine: float = f[0]
		if not (f[2] as Array).has(b) and not b.hearth:
			mine += _strength(b) * _combat_mult(b, true, true)
		if mine <= 0.0:
			return
		win = clampf(mine / (mine + f[1]) * 1.1, 0.1, 0.9)  # the same odds as _raid_camp
	var k := Hex.SIZE / 40.0
	var c := Hex.to_pixel(hover) + Vector2(0, -Hex.SIZE * 0.75)
	var fs := int(12 * k)
	var rfs := int(10 * k)
	var txt := "Win %d%% · Lose %d%%" % [int(round(win * 100)), 100 - int(round(win * 100))]
	var rt := "Risk of losing a unit %d%%" % int(round(risk * 100))
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var rw := font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x if risk >= 0.0 else 0.0
	var w := maxf(tw, rw) + 16.0 * k
	var h := fs + 12.0 * k
	var col := Color(0.35, 0.85, 0.4) if win >= 0.7 else (Color(0.95, 0.8, 0.3) if win >= 0.45 else Color(0.95, 0.35, 0.3))
	var rect := Rect2(c - Vector2(w * 0.5, h), Vector2(w, h + (rfs + 6.0 * k if risk >= 0.0 else 0.0)))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.9)
	sb.border_color = col
	sb.set_border_width_all(maxi(1, int(2 * k)))
	sb.set_corner_radius_all(int(6 * k))
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = int(4 * k)
	ci.draw_style_box(sb, rect)
	# a bar: green part = win, red part = lose
	var bx := rect.position.x + 6 * k
	var bw := w - 12 * k
	var by := rect.position.y + h - 7 * k
	ci.draw_rect(Rect2(Vector2(bx, by), Vector2(bw, 3 * k)), Color(0.8, 0.25, 0.2))
	ci.draw_rect(Rect2(Vector2(bx, by), Vector2(bw * win, 3 * k)), Color(0.35, 0.85, 0.4))
	ci.draw_string(font, Vector2(c.x - tw * 0.5, rect.position.y + fs + 2 * k), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.96, 0.88))
	if risk >= 0.0:
		var rc := Color(0.95, 0.4, 0.35) if risk >= 0.35 else (Color(0.95, 0.8, 0.45) if risk >= 0.1 else Color(0.8, 0.78, 0.7))
		ci.draw_string(font, Vector2(c.x - rw * 0.5, by + 4 * k + rfs), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, rc)


func _label_band(t: Tribe) -> Band:
	var best: Band = null
	for ob in t.bands:
		if not visible_tiles.has(ob.pos):
			continue
		if best == null or (ob.hearth and not best.hearth) or (ob.hearth == best.hearth and ob.population > best.population):
			best = ob
	return best


## The military units of a tribe standing on (or walking through) the same spot as ob, so they are drawn as one group.
func _figure_group(ob: Band) -> Array:
	var out: Array = []
	for u in ob.tribe.bands:
		if not u.hearth and u.vis.distance_to(ob.vis) < 2.0:
			out.append(u)
	return out


## A military unit shown as a small shield beside the Clan it escorts.
func _draw_unit_badge(ci: CanvasItem, p: Vector2, u: Band) -> void:
	var col: Color = u.tribe.color
	var shield := PackedVector2Array([p + Vector2(-8, -9), p + Vector2(8, -9), p + Vector2(8, 2), p + Vector2(0, 10), p + Vector2(-8, 2)])
	ci.draw_colored_polygon(shield, Color(0.08, 0.07, 0.06, 0.95))
	var inner := PackedVector2Array()
	for q in shield:
		inner.append(p + (q - p) * 0.78)
	ci.draw_colored_polygon(inner, col.darkened(0.15))
	ci.draw_polyline(shield + PackedVector2Array([shield[0]]), Color(1, 0.85, 0.45, 0.9) if multi.has(u) else Color(0, 0, 0, 0.8), 1.5)
	var letter: String = GameData.UNITS[u.kind].name.left(1)
	ci.draw_string(font, p + Vector2(-4, 4), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1))
	for k in u.level:
		ci.draw_circle(p + Vector2(-5 + k * 5, 14), 1.8, Color(1.0, 0.85, 0.3))


## A small card under a unit or stack: one row per unit with its experience bar and 0-3 level stars.
## When the bar is full the unit gains a star and the bar starts again from empty.
func _draw_stack_card(ci: CanvasItem, pos: Vector2i, stack: Array) -> void:
	var c := Hex.to_pixel(pos) + Vector2(-34, 30)
	if _stack_at(pos, player).any(func(u): return u.camped):
		c.y += 26.0 + (14.0 if not player.build_queue.is_empty() else 0.0)  # below the camp's banner
	var card := Rect2(c, Vector2(68, 9 * stack.size() + 6))
	ci.draw_rect(card, Color(0.06, 0.05, 0.04, 0.85))
	ci.draw_rect(card, Color(0.78, 0.62, 0.35, 0.8), false, 1.0)
	for i in stack.size():
		var u: Band = stack[i]
		var y := c.y + 4 + i * 9
		var letter: String = _unit_name(u).left(1)
		ci.draw_string(font, Vector2(c.x + 3, y + 7), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 0.9, 0.7) if u != selected else Color(1, 0.85, 0.3))
		var bar := Rect2(c.x + 12, y + 1, 36, 5)
		ci.draw_rect(bar, Color(0, 0, 0, 0.7))
		ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _xp_frac(u), bar.size.y)), Color(0.45, 0.75, 1.0))
		if u.kind == "leader":
			Art.level_stars(ci, Vector2(c.x + 56, y + 3.5), u.level, 1.6, true, 6)
		else:
			Art.level_stars(ci, Vector2(c.x + 58, y + 3.5), u.level, 2.4)
		if u.pending_perks > 0:
			ci.draw_string(font, Vector2(c.x + 70, y + 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.9, 0.3))


func _draw_effects(ci: CanvasItem) -> void:
	for e in effects:
		if e.t < 0.0:
			if e.type == "fall":
				Art.wild(ci, e.at, e.kind, font, 0.0)  # still standing until the spears land
			continue
		var k: float = e.t / e.dur
		match e.type:
			"spear":
				var p: Vector2 = (e.from as Vector2).lerp(e.to, k) + Vector2(0, -40.0 * sin(k * PI))
				var dir: Vector2 = ((e.to as Vector2) - (e.from as Vector2)).normalized().rotated(-0.6 * cos(k * PI))
				ci.draw_line(p - dir * 12.0, p + dir * 6.0, Color(0.45, 0.3, 0.15), 2.5)
				ci.draw_line(p + dir * 6.0, p + dir * 10.0, Color(0.75, 0.75, 0.8), 3.0)
			"dust":
				for i in 6:
					var ang := TAU * i / 6.0 + k
					var r := 6.0 + 22.0 * k
					ci.draw_circle(e.at + Vector2(cos(ang), sin(ang) * 0.6) * r, 7.0 * (1.0 - k) + 2.0, Color(0.75, 0.65, 0.5, 0.7 * (1.0 - k)))
			"fall":
				# the prey stays a moment after the hit, then fades as a dust cloud
				var stand: float = (e.dur - 1.1) / e.dur
				var since: float = (k - stand) * e.dur  # seconds since the spears hit
				if since >= 0.0 and Art.wild_figures(ci, e.at, e.kind, 0.0, Vector2.ZERO, since, clampf(1.6 - since * 0.9, 0.0, 1.0)):
					pass  # animated animals fall over and fade out
				elif k < stand + 0.35 / e.dur:
					Art.wild(ci, e.at, e.kind, font, 0.0)
				else:
					var f: float = clampf((k - stand) * e.dur / 1.1, 0.0, 1.0)
					ci.draw_circle(e.at + Vector2(0, 8), 18.0 * (1.0 - f), Color(0.45, 0.3, 0.2, 0.6 * (1.0 - f)))
			"text":
				var a := 1.0 - maxf(0.0, (k - 0.6) / 0.4)
				var pos: Vector2 = e.at + Vector2(0, -30.0 - 40.0 * k)
				var w := font.get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				ci.draw_string_outline(font, pos - Vector2(w / 2.0, 0), e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, a))
				ci.draw_string(font, pos - Vector2(w / 2.0, 0), e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(e.col, a))
