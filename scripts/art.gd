class_name Art
extends RefCounted
## Drawing helpers. Rendered art comes through Assets (art/assets.json); anything missing is drawn with shapes.

const OUTLINE := Color(0.08, 0.06, 0.05, 0.9)


static func tile_rng(h: Vector2i, salt: int = 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(h.x, h.y, salt))
	return r


static func shade(c: Color, dim: bool) -> Color:
	return c.darkened(0.5) if dim else c


# ------------------------------------------------------------ terrain

# ------------------------------------------------------------ rendered art (Blender)

const TEX_PX := 240.0      # game pixels covered by one ground texture
const WATER_TEX_PX := 560.0  # water waves are drawn larger, so the repeat is not visible
static var _tex := {}
static var _sprite_size := {}


static func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


static func clear_cache() -> void:
	_tex.clear()
	_sprite_size.clear()
	_unit_meta.clear()


## Seamless ground texture for a terrain type, or null to fall back to drawing.
static func ground_tex(kind: String) -> Texture2D:
	return Assets.texture("terrain", kind)


static func sprite_size(name: String) -> float:
	if _sprite_size.is_empty():
		var d := Assets.json_merged("sprite_sizes")
		for k in d:
			_sprite_size[k] = float(d[k].size)
		_sprite_size["_loaded"] = 0.0
	return _sprite_size.get(name, 0.0)


# ------------------------------------------------------------ animated units (Blender sprite sheets)

## Unit kind -> sprite set in art/units/ (<set>.json describes the sheets <set>_<anim>.png).
## Kinds without a set, or with missing files, fall back to the drawn figures.
const UNIT_SPRITES := {"band": "hunter", "leader": "hunter"}  # the Leader uses the Hunter figure until it has its own
## Game pixels per metre for unit figures (a 1.9 m hunter is about 45 px from feet to head).
const UNIT_PX_PER_M := 24.0
## Feet positions of the figures in a group of 1-5 units, in hex units (y down, sorted back to front when drawn).
const FORMATION := [
	[Vector2(0, 10)],
	[Vector2(-9, 7), Vector2(9, 13)],
	[Vector2(0, 2), Vector2(-12, 14), Vector2(12, 14)],
	[Vector2(-8, 1), Vector2(8, 1), Vector2(-13, 15), Vector2(13, 15)],
	[Vector2(-9, 0), Vector2(9, 0), Vector2(-16, 13), Vector2(0, 16), Vector2(16, 13)],
]
static var _unit_meta := {}


static func unit_meta(set_id: String) -> Dictionary:
	if not _unit_meta.has(set_id):
		_unit_meta[set_id] = Assets.json_merged("unit_meta", set_id)
	return _unit_meta[set_id]


static func has_unit_sprite(kind: String) -> bool:
	var set_id: String = UNIT_SPRITES.get(kind, "")
	return set_id != "" and unit_meta(set_id).has("anims") and Assets.texture("unit", set_id + "_idle") != null


## Sheet row for a screen direction: 0 E, 1 SE, 2 SW, 3 W, 4 NW, 5 NE (the six hex neighbours).
static func dir_index(v: Vector2) -> int:
	return int(roundf(fposmod(rad_to_deg(v.angle()), 360.0) / 60.0)) % 6


## Length of a one-shot animation in seconds (0 if unknown).
static func unit_anim_length(kind: String, anim: String) -> float:
	var a: Dictionary = unit_meta(UNIT_SPRITES.get(kind, "")).get("anims", {}).get(anim, {})
	return float(a.frames) / float(a.fps) if not a.is_empty() else 0.0


## One animated figure with its feet at p. Returns false when there is no sprite, so the caller can draw its fallback.
static func unit_figure(ci: CanvasItem, kind: String, p: Vector2, dir: int, anim: String, t: float, scale := 1.0, tint := Color.WHITE) -> bool:
	return set_figure(ci, UNIT_SPRITES.get(kind, ""), p, dir, anim, t, scale, tint)


## Same for a sprite set by name (e.g. the Clan's figures "clan_woman").
static func set_figure(ci: CanvasItem, set_id: String, p: Vector2, dir: int, anim: String, t: float, scale := 1.0, tint := Color.WHITE) -> bool:
	if set_id == "":
		return false
	var anims: Dictionary = unit_meta(set_id).get("anims", {})
	if not anims.has(anim):
		anim = "idle"
	if not anims.has(anim):
		return false
	var tex := Assets.texture("unit", set_id + "_" + anim)
	if tex == null:
		return false
	var a: Dictionary = anims[anim]
	var n := int(a.frames)
	var f := int(floor(t * float(a.fps)))
	f = posmod(f, n) if a.get("loop", true) else clampi(f, 0, n - 1)
	var fs := float(a.frame)
	var size := float(a.world) * UNIT_PX_PER_M * scale * Hex.SIZE / 40.0
	var anchor := Vector2(float(a.anchor[0]), float(a.anchor[1]))
	ci.draw_texture_rect_region(tex, Rect2(p - anchor * size, Vector2(size, size)), Rect2(f * fs, posmod(dir, 6) * fs, fs, fs), tint)
	return true


## Turns a unit towards where it is walking.
static func update_facing(u: Band) -> void:
	if not u.vq.is_empty():
		var d: Vector2 = u.vq[0] - u.vis
		if d.length() > 0.5:
			u.facing = dir_index(d)


## A group of units as one figure each, in formation. Returns false if none of them has a sprite.
static func unit_group(ci: CanvasItem, c: Vector2, units: Array, s: float, col: Color, t: float) -> bool:
	if not units.any(func(u): return has_unit_sprite(u.kind)):
		return false
	var n := mini(units.size(), FORMATION.size())
	var slots: Array = FORMATION[n - 1]
	var order := range(n)
	order.sort_custom(func(i, j): return slots[i].y < slots[j].y)
	for i in order:
		var u: Band = units[i]
		var p: Vector2 = c + slots[i] * s
		var anim := "run" if not u.vq.is_empty() else "idle"
		var tt := t + float(u.get_instance_id() % 97) * 0.37   # out of step, so a group looks alive
		if u.anim != "" and t >= u.anim_t:
			if t - u.anim_t < unit_anim_length(u.kind, u.anim) + 0.4:
				anim = u.anim
				tt = t - u.anim_t
			else:
				u.anim = ""
		if u.anim == "":
			update_facing(u)
		if not unit_figure(ci, u.kind, p, u.facing, anim, tt):
			person(ci, p, s * 1.35, col)
	return true


## The Clan on the move: always the same four people (elder with staff, woman, man pulling a sled with hides, child).
## Each one uses art/units/<set>_*.png when it exists, otherwise a drawn figure. Returns true (always drawn).
const CLAN_FIGURES := [
	["clan_elder", Vector2(-13, 4), 1.25],
	["clan_woman", Vector2(-2, -1), 1.3],
	["clan_man", Vector2(10, 6), 1.35],
	["clan_child", Vector2(1, 13), 0.95],
]
static func clan_group(ci: CanvasItem, c: Vector2, b: Band, s: float, col: Color, t: float) -> bool:
	update_facing(b)
	var moving := not b.vq.is_empty()
	var fwd := Vector2.from_angle(deg_to_rad(b.facing * 60.0))
	# the sled trails behind the man
	var man_p: Vector2 = c + CLAN_FIGURES[2][1] * s
	art(ci, "structure", "travois_1", man_p - fwd * 14.0 * s + Vector2(0, 6) * s, 26 * s, false, Color.WHITE, true)
	# only the people that have art are drawn; with no art at all the old drawn figures stand in
	var have := CLAN_FIGURES.filter(func(f): return unit_meta(f[0]).has("anims"))
	var order := range(CLAN_FIGURES.size())
	order.sort_custom(func(i, j): return CLAN_FIGURES[i][1].y < CLAN_FIGURES[j][1].y)
	for i in order:
		var f: Array = CLAN_FIGURES[i]
		var p: Vector2 = c + f[1] * s
		var tt: float = t + i * 0.43
		if not set_figure(ci, f[0], p, b.facing, "walk" if moving else "idle", tt) and have.is_empty():
			person(ci, p, s * f[2], col)
	return true


## Civ 6 style unit marker: a drop-shaped pin in the tribe's colour with a white symbol
## (art/icons/units/<id>.png, drawn fallback) and a count badge when more than one.
const PIN_SYMBOL := {"band": "hunter", "warrior": "warrior", "scout": "scout", "clan": "clan", "canoe": "boat", "leader": "commander"}
static func unit_pin(ci: CanvasItem, p: Vector2, kind: String, count: int, col: Color, font: Font, s: float) -> void:
	var r := 7.5 * s
	var tip := p + Vector2(0, r + 5.0 * s)
	var drop := PackedVector2Array()
	for i in 17:
		var a := PI * 0.78 + (PI * 1.44) * i / 16.0
		drop.append(p + Vector2(cos(a), sin(a)) * r)
	drop.append(tip)
	var shadow := PackedVector2Array()
	for q in drop:
		shadow.append(q + Vector2(1.2, 1.6))
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	ci.draw_colored_polygon(drop, col.darkened(0.25))
	ci.draw_polyline(drop + PackedVector2Array([drop[0]]), Color(1, 0.95, 0.85, 0.95), 1.5)
	var sym: String = PIN_SYMBOL.get(kind, "hunter")
	var tex := Assets.texture("icon", "units/" + sym)
	var w := Color(1, 1, 1, 0.95)
	if tex:
		var sz := Vector2(r, r) * 1.45
		ci.draw_texture_rect(tex, Rect2(p - sz / 2.0, sz), false, w)
	else:
		match sym:
			"clan":
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-4.5, 3) * s, p + Vector2(4.5, 3) * s, p + Vector2(0, -4.5) * s]), w)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-1.3, 3) * s, p + Vector2(1.3, 3) * s, p + Vector2(0, 0) * s]), col.darkened(0.25))
			"scout":
				ci.draw_arc(p, 3.8 * s, PI * 0.15, PI * 0.85, 8, w, 1.4)
				ci.draw_arc(p, 3.8 * s, PI * 1.15, PI * 1.85, 8, w, 1.4)
				ci.draw_circle(p, 1.4 * s, w)
			"warrior":
				ci.draw_circle(p, 3.8 * s, w)
				ci.draw_circle(p, 1.3 * s, col.darkened(0.25))
			_:
				ci.draw_line(p + Vector2(-3.5, 4) * s, p + Vector2(3.5, -4) * s, w, 1.6)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(3.5, -4) * s, p + Vector2(1.2, -3.4) * s, p + Vector2(2.9, -1.7) * s]), w)
				ci.draw_arc(p + Vector2(-0.5, -0.5) * s, 4.2 * s, PI * 0.75, PI * 1.75, 8, w, 1.2)
	if count > 1:
		var bp := p + Vector2(r * 0.85, -r * 0.75)
		ci.draw_circle(bp, 4.6 * s, Color(0.08, 0.07, 0.06, 0.95))
		ci.draw_arc(bp, 4.6 * s, 0, TAU, 12, Color(1, 0.85, 0.45), 1.0)
		var txt := str(count)
		var fs := int(8 * s)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(font, bp + Vector2(-tw / 2.0, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## A five-pointed star (unit levels). Empty stars are drawn as a faint outline.
static func star(ci: CanvasItem, p: Vector2, r: float, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(p + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	if filled:
		ci.draw_colored_polygon(pts, Color(1.0, 0.84, 0.3))
		ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.35, 0.22, 0.05), 1.0)
	else:
		ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
		ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1.0, 0.84, 0.3, 0.45), 1.0)


## 0-3 stars for a unit level, centred on p.
static func level_stars(ci: CanvasItem, p: Vector2, level: int, r := 4.0, show_empty := true, count := 3) -> void:
	var gap := r * 2.3
	for k in count:
		if k < level or show_empty:
			star(ci, p + Vector2((k - (count - 1) / 2.0) * gap, 0), r, k < level)


static func sprite(ci: CanvasItem, name: String, p: Vector2, scale: float, dim: bool) -> bool:
	var t := Assets.texture("sprite", name)
	if t == null:
		return false
	var sz := sprite_size(name) * scale * Hex.SIZE / 40.0
	ci.draw_texture_rect(t, Rect2(p - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), false, shade(Color.WHITE, dim))
	return true


## Draws an art file centred on p, fitted into a square of `size` px (keeps the aspect ratio). False if missing.
static func art(ci: CanvasItem, kind: String, id: String, p: Vector2, size: float, dim: bool, tint := Color.WHITE, anchor_bottom := false) -> bool:
	var t := Assets.texture(kind, id)
	if t == null:
		return false
	var ts := Vector2(t.get_width(), t.get_height())
	var sz := ts * (size / maxf(ts.x, ts.y))
	var pos := p - Vector2(sz.x / 2.0, sz.y if anchor_bottom else sz.y / 2.0)
	ci.draw_texture_rect(t, Rect2(pos, sz), false, shade(tint, dim))
	return true


## Ground for one hex, textured by world position so neighbouring hexes join without seams.
static func textured_hex(ci: CanvasItem, c: Vector2, t: Texture2D, col: Color, grow := 1.03, px := TEX_PX) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for p in Hex.corners(c):
		var q := c + (p - c) * grow
		pts.append(q)
		uvs.append(q / px)
		cols.append(col)
	ci.draw_polygon(pts, cols, uvs, t)


## Trees, hills, mountains and rocks standing on a hex. Drawn after all ground so they can overlap edges.
static func decor(ci: CanvasItem, h: Vector2i, kind: String, c: Vector2, dim: bool) -> bool:
	if Assets.texture("sprite", "conifer0") == null:
		return false
	var rng := tile_rng(h, 11)
	var s := Hex.SIZE / 40.0
	var items: Array = []
	match kind:
		"forest":
			for i in 9:
				var p := c + Vector2(rng.randf_range(-27, 27), rng.randf_range(-25, 25)) * s
				var name := ("conifer%d" if rng.randf() < 0.5 else "leafy%d") % rng.randi_range(0, 2)
				items.append([p, name, rng.randf_range(0.85, 1.2)])
		"hills":
			var spots := [Vector2(-12, -6), Vector2(11, -4), Vector2(0, 12)]
			for sp in spots:
				items.append([c + (sp + Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 3))) * s, "mound%d" % rng.randi_range(0, 2), rng.randf_range(0.8, 1.05)])
			if rng.randf() < 0.5:
				items.append([c + Vector2(rng.randf_range(-20, 20), rng.randf_range(-18, 18)) * s, "rocks%d" % rng.randi_range(0, 1), 1.0])
		"mountain":
			items.append([c + Vector2(-9, 6) * s, "mountain%d" % rng.randi_range(0, 1), 0.95])
			items.append([c + Vector2(10, 12) * s, "mountain%d" % rng.randi_range(0, 1), 0.75])
		"tundra", "desert", "plains", "grassland":
			if rng.randf() < (0.5 if kind in ["tundra", "desert"] else 0.2):
				items.append([c + Vector2(rng.randf_range(-20, 20), rng.randf_range(-18, 18)) * s, "rocks%d" % rng.randi_range(0, 1), 1.0])
			if kind == "grassland" and rng.randf() < 0.35:
				items.append([c + Vector2(rng.randf_range(-22, 22), rng.randf_range(-18, 18)) * s, "leafy%d" % rng.randi_range(0, 2), 0.9])
	items.sort_custom(func(a, b): return a[0].y < b[0].y)
	for it in items:
		sprite(ci, it[1], it[0], it[2], dim)
	return true


static func terrain(ci: CanvasItem, h: Vector2i, kind: String, c: Vector2, dim: bool, shallow: bool) -> void:
	var rng := tile_rng(h)
	var base: Color = GameData.TERRAIN[kind].color
	var pts := Hex.corners(c)
	if kind == "water":
		# seamless water texture (art/terrain/water.png); the water shader moves a second layer over it
		var wt := ground_tex("water")
		if wt:
			# exactly hex-sized (Hex.corners is half a pixel small): a larger hex would spill a thin
			# blue rim onto the land, which the ground shader now draws underneath
			textured_hex(ci, c, wt, shade(Color.WHITE, dim), Hex.SIZE / (Hex.SIZE - 0.5), WATER_TEX_PX)
			return
		# one even colour so the sea reads as a single surface; the coast shader adds shallows
		# drawn slightly larger so neighbouring water hexes overlap with no hairline seams
		var big := PackedVector2Array()
		for p in pts:
			big.append(c + (p - c) * 1.04)
		ci.draw_colored_polygon(big, shade(base, dim))
		var sw := Hex.SIZE / 40.0
		for i in 2:
			var p := c + Vector2(rng.randf_range(-18, 18), rng.randf_range(-16, 16)) * sw
			ci.draw_arc(p, 5 * sw, PI * 1.15, PI * 1.85, 6, shade(base.lightened(0.25), dim), 1.5)
			ci.draw_arc(p + Vector2(8, 0) * sw, 5 * sw, PI * 1.15, PI * 1.85, 6, shade(base.lightened(0.25), dim), 1.5)
		return
	var gt := ground_tex(kind)
	if gt:
		textured_hex(ci, c, gt, shade(Color.WHITE, dim))
		return
	base = base.lightened(rng.randf_range(-0.05, 0.05))
	var cols := PackedColorArray()
	for p in pts:
		# light from the top-left
		var t := clampf((p.y - c.y) / Hex.SIZE * 0.5 + 0.5 + (p.x - c.x) / Hex.SIZE * 0.15, 0.0, 1.0)
		cols.append(shade(base.lightened(0.12).lerp(base.darkened(0.15), t), dim))
	ci.draw_polygon(pts, cols)
	var s := Hex.SIZE / 40.0
	match kind:
		"grassland":
			for i in 6:
				var p := c + Vector2(rng.randf_range(-24, 24), rng.randf_range(-20, 20)) * s
				var g := shade(base.darkened(0.3), dim)
				ci.draw_line(p, p + Vector2(-3, -6) * s, g, 1.5)
				ci.draw_line(p, p + Vector2(0, -8) * s, g, 1.5)
				ci.draw_line(p, p + Vector2(3, -6) * s, g, 1.5)
		"plains":
			for i in 7:
				var p := c + Vector2(rng.randf_range(-24, 24), rng.randf_range(-20, 20)) * s
				ci.draw_line(p, p + Vector2(1, -7) * s, shade(Color(0.85, 0.75, 0.35), dim), 1.5)
				ci.draw_circle(p + Vector2(1, -8) * s, 1.6 * s, shade(Color(0.92, 0.82, 0.45), dim))
		"forest":
			var trees: Array[Vector2] = []
			for i in 5:
				trees.append(c + Vector2(rng.randf_range(-20, 20), rng.randf_range(-16, 18)) * s)
			trees.sort_custom(func(a, b): return a.y < b.y)
			for p in trees:
				tree(ci, p, s * rng.randf_range(0.8, 1.15), dim, rng.randf() < 0.5)
		"hills":
			for i in 3:
				var p := c + Vector2(rng.randf_range(-16, 16), rng.randf_range(-8, 14)) * s
				var w := rng.randf_range(14, 20) * s
				mound(ci, p, w, w * 0.6, base, dim)
		"mountain":
			mountain(ci, c + Vector2(-10, 8) * s, 22 * s, 30 * s, dim)
			mountain(ci, c + Vector2(9, 12) * s, 18 * s, 24 * s, dim)
		"water":
			for i in 3:
				var p := c + Vector2(rng.randf_range(-18, 18), rng.randf_range(-16, 16)) * s
				ci.draw_arc(p, 5 * s, PI * 1.15, PI * 1.85, 6, shade(base.lightened(0.35), dim), 1.5)
				ci.draw_arc(p + Vector2(8, 0) * s, 5 * s, PI * 1.15, PI * 1.85, 6, shade(base.lightened(0.35), dim), 1.5)
		"desert":
			for i in 3:
				var p := c + Vector2(rng.randf_range(-18, 18), rng.randf_range(-14, 16)) * s
				ci.draw_arc(p, 12 * s, PI * 1.2, PI * 1.8, 8, shade(base.darkened(0.2), dim), 2.0)
			for i in 6:
				ci.draw_circle(c + Vector2(rng.randf_range(-24, 24), rng.randf_range(-20, 20)) * s, 1.2 * s, shade(base.darkened(0.25), dim))
		"tundra":
			for i in 4:
				var p := c + Vector2(rng.randf_range(-20, 20), rng.randf_range(-16, 16)) * s
				ci.draw_circle(p, rng.randf_range(3, 6) * s, shade(Color(0.92, 0.95, 0.97), dim))
			for i in 3:
				var p := c + Vector2(rng.randf_range(-20, 20), rng.randf_range(-16, 16)) * s
				ci.draw_circle(p, 2.2 * s, shade(Color(0.45, 0.45, 0.45), dim))


## Trampled, over-hunted land: brown wash plus bare patches.
static func depleted(ci: CanvasItem, h: Vector2i, c: Vector2, amount: float) -> void:
	ci.draw_colored_polygon(Hex.corners(c), Color(0.42, 0.33, 0.2, 0.45 * amount))
	var rng := tile_rng(h, 3)
	var s := Hex.SIZE / 40.0
	for i in int(2 + amount * 4):
		ci.draw_circle(c + Vector2(rng.randf_range(-20, 20), rng.randf_range(-16, 16)) * s, rng.randf_range(3, 6) * s, Color(0.5, 0.4, 0.27, 0.6 * amount))


## A river segment along a hex edge.
static func river(ci: CanvasItem, a: Vector2, b: Vector2, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	ci.draw_line(a, b, shade(Color(0.1, 0.25, 0.45), dim), 9.0 * s)
	ci.draw_circle(a, 4.5 * s, shade(Color(0.1, 0.25, 0.45), dim))
	ci.draw_circle(b, 4.5 * s, shade(Color(0.1, 0.25, 0.45), dim))
	ci.draw_line(a, b, shade(Color(0.3, 0.6, 0.9), dim), 5.5 * s)
	ci.draw_circle(a, 2.75 * s, shade(Color(0.3, 0.6, 0.9), dim))
	ci.draw_circle(b, 2.75 * s, shade(Color(0.3, 0.6, 0.9), dim))
	var mid := (a + b) / 2.0
	var along := (b - a).normalized()
	ci.draw_line(mid - along * 4.0 * s, mid + along * 4.0 * s, shade(Color(0.7, 0.88, 1.0, 0.8), dim), 1.5)


static func unexplored(ci: CanvasItem, h: Vector2i, c: Vector2) -> void:
	var rng := tile_rng(h, 7)
	var col := Color(0.09, 0.085, 0.08).lightened(rng.randf_range(0.0, 0.03))
	ci.draw_colored_polygon(Hex.corners(c), col)


static func tree(ci: CanvasItem, p: Vector2, s: float, dim: bool, conifer: bool) -> void:
	ci.draw_circle(p + Vector2(2, 1) * s, 6 * s, Color(0, 0, 0, 0.18))
	ci.draw_rect(Rect2(p + Vector2(-1.2, -4) * s, Vector2(2.4, 5) * s), shade(Color(0.35, 0.22, 0.12), dim))
	if conifer:
		var g := shade(Color(0.12, 0.36, 0.18), dim)
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -3) * s, p + Vector2(7, -3) * s, p + Vector2(0, -13) * s]), g)
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-5.5, -9) * s, p + Vector2(5.5, -9) * s, p + Vector2(0, -18) * s]), g.lightened(0.1))
	else:
		var g := shade(Color(0.2, 0.5, 0.2), dim)
		ci.draw_circle(p + Vector2(0, -9) * s, 6.5 * s, g)
		ci.draw_circle(p + Vector2(-2, -11) * s, 3.5 * s, g.lightened(0.15))


static func mound(ci: CanvasItem, p: Vector2, w: float, hgt: float, base: Color, dim: bool) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(p + Vector2(cos(a) * w, sin(a) * hgt))
	ci.draw_colored_polygon(pts, shade(base.darkened(0.12), dim))
	var hl := PackedVector2Array()
	for i in 7:
		var a := PI + PI * 0.5 * i / 6.0
		hl.append(p + Vector2(cos(a) * w * 0.8, sin(a) * hgt * 0.8))
	hl.append(p)
	ci.draw_colored_polygon(hl, shade(base.lightened(0.15), dim))


static func mountain(ci: CanvasItem, p: Vector2, w: float, hgt: float, dim: bool) -> void:
	var peak := p + Vector2(0, -hgt)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w, 0), peak, p]), shade(Color(0.58, 0.55, 0.52), dim))
	ci.draw_colored_polygon(PackedVector2Array([p, peak, p + Vector2(w, 0)]), shade(Color(0.40, 0.38, 0.36), dim))
	var k := 0.35
	ci.draw_colored_polygon(PackedVector2Array([
		peak, peak + Vector2(w * k, hgt * k), peak + Vector2(w * k * 0.3, hgt * k * 0.8),
		peak + Vector2(-w * k * 0.2, hgt * k * 0.95), peak + Vector2(-w * k, hgt * k)]), shade(Color(0.95, 0.96, 0.98), dim))


# ------------------------------------------------------------ resources

static func resource_pips(ci: CanvasItem, c: Vector2, tile: Dictionary) -> void:
	var s := Hex.SIZE / 40.0
	var y := c.y + 22 * s
	var bw := 30 * s
	var x := c.x - bw / 2
	if tile.game_max > 0.0:
		ci.draw_rect(Rect2(x - 1, y - 1, bw + 2, 5 * s + 2), Color(0, 0, 0, 0.55))
		ci.draw_rect(Rect2(x, y, bw * tile.game / tile.game_max, 5 * s), Color(0.9, 0.35, 0.25))
	if tile.plants_max > 0.0:
		y += 7 * s
		ci.draw_rect(Rect2(x - 1, y - 1, bw + 2, 5 * s + 2), Color(0, 0, 0, 0.55))
		ci.draw_rect(Rect2(x, y, bw * tile.plants / tile.plants_max, 5 * s), Color(0.4, 0.9, 0.35))


## Food on a hex: game (red) and plants (green) with numbers, always visible.
static func yields(ci: CanvasItem, c: Vector2, game: float, plants: float, font: Font, dim: bool) -> void:
	# Civ style: 1-4 small icons per kind (game food, plant food), one icon and a number from 5 up. No plate.
	var s := Hex.SIZE / 40.0
	var groups := []
	var g := int(roundf(game))
	var p := int(roundf(plants))
	if g > 0:
		groups.append(["food_game", g, Color(0.95, 0.4, 0.3)])
	if p > 0:
		groups.append(["food_plants", p, Color(0.45, 0.9, 0.35)])
	if groups.is_empty():
		return
	var icon := 11.0 * s
	var step := 6.5 * s
	var widths := []
	var total := 0.0
	for gr in groups:
		var w: float = icon + 9.0 * s if gr[1] >= 5 else icon + step * (gr[1] - 1)
		widths.append(w)
		total += w
	total += 4.0 * s * (groups.size() - 1)
	var x := c.x - total / 2.0
	var y := c.y + 25 * s
	for i in groups.size():
		var gr: Array = groups[i]
		var tex := Assets.texture("icon", "yields/" + gr[0])
		var n: int = 1 if gr[1] >= 5 else gr[1]
		for k in n:
			var ip := Vector2(x + icon / 2.0 + k * step, y)
			if tex:
				ci.draw_texture_rect(tex, Rect2(ip - Vector2(icon, icon) / 2.0, Vector2(icon, icon)), false, shade(Color.WHITE, dim))
			else:
				ci.draw_circle(ip, 4.0 * s, shade(gr[2], dim))
				ci.draw_arc(ip, 4.0 * s, 0, TAU, 10, OUTLINE, 1.0)
		if gr[1] >= 5:
			var tp := Vector2(x + icon + 1.0 * s, y + 4.5 * s)
			ci.draw_string_outline(font, tp, str(gr[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * s), 3, Color(0, 0, 0, 0.9))
			ci.draw_string(font, tp, str(gr[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * s), shade(Color.WHITE, dim))
		x += widths[i] + 4.0 * s


## A material deposit you can pick up.
static func material(ci: CanvasItem, c: Vector2, id: String, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var p := c + Vector2(-15, -14) * s
	ci.draw_circle(p + Vector2(1, 1.5), 8 * s, Color(0, 0, 0, 0.3))
	if art(ci, "icon", "materials/" + id, p, 20 * s, dim):
		return
	var col: Color = shade(GameData.MATERIALS[id].color, dim)
	ci.draw_circle(p, 8 * s, shade(Color(0.12, 0.1, 0.08, 0.85), dim))
	ci.draw_arc(p, 8 * s, 0, TAU, 16, col, 1.5)
	match id:
		"flint":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 4) * s, p + Vector2(0, -5) * s, p + Vector2(4, 3) * s]), col)
		"wood":
			ci.draw_line(p + Vector2(-4, 2) * s, p + Vector2(4, -2) * s, col, 3.0 * s)
			ci.draw_line(p + Vector2(-4, -1) * s, p + Vector2(4, 3) * s, col.darkened(0.2), 3.0 * s)
		"fiber":
			for i in 3:
				ci.draw_line(p + Vector2(-3 + i * 3, 4) * s, p + Vector2(-2 + i * 2, -4) * s, col, 1.5)
		"ochre":
			ci.draw_circle(p, 4 * s, col)
			ci.draw_circle(p + Vector2(-1.5, -1.5) * s, 1.3 * s, col.lightened(0.3))
		"clay":
			ci.draw_rect(Rect2(p + Vector2(-3.5, -2.5) * s, Vector2(7, 6) * s), col)
			ci.draw_rect(Rect2(p + Vector2(-2.5, -4) * s, Vector2(5, 1.5) * s), col.lightened(0.2))
		_:
			ci.draw_circle(p, 4 * s, col)


## Animated light for unclaimed points of interest.
static func poi_glow(ci: CanvasItem, c: Vector2, id: String, t: float, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var p := c + Vector2(0, -6) * s
	var a := 0.5 if dim else 1.0
	var seed := c.x * 0.37 + c.y * 0.11
	var pulse := 0.5 + 0.5 * sin(t * 2.2 + seed)
	match id:
		"grove":
			ci.draw_circle(p, (18 + 3 * pulse) * s, Color(0.5, 1.0, 0.5, 0.12 * a))
			for i in 5:
				var ang := t * 0.7 + i * 1.3 + seed
				var fp := p + Vector2(cos(ang) * (14 + 5 * sin(t + i)), sin(ang * 1.3) * 10 - 6) * s
				var fl := 0.5 + 0.5 * sin(t * 5.0 + i * 2.0)
				ci.draw_circle(fp, 2.6 * s, Color(1.0, 1.0, 0.5, 0.25 * fl * a))
				ci.draw_circle(fp, 1.2 * s, Color(1.0, 1.0, 0.7, 0.9 * fl * a))
		"cave":
			var flick := 0.6 + 0.25 * sin(t * 11.0 + seed) + 0.15 * sin(t * 17.0)
			ci.draw_circle(p + Vector2(0, 3) * s, 9 * s * flick, Color(1.0, 0.55, 0.15, 0.35 * a))
			ci.draw_circle(p + Vector2(0, 3) * s, 4 * s * flick, Color(1.0, 0.85, 0.4, 0.6 * a))
		"spring":
			for i in 2:
				var k := fmod(t * 0.6 + i * 0.5 + seed, 1.0)
				ci.draw_arc(p + Vector2(0, 3) * s, (6 + 14 * k) * s, 0, TAU, 24, Color(0.6, 0.9, 1.0, 0.6 * (1.0 - k) * a), 1.5)
			var sp := 0.5 + 0.5 * sin(t * 6.0 + seed)
			ci.draw_circle(p + Vector2(5, -6) * s, 1.8 * s * sp, Color(1, 1, 1, 0.9 * a))
		"quarry":
			var k := fmod(t * 0.5 + seed, 1.0)
			if k < 0.15:
				var g := sin(k / 0.15 * PI)
				var gp := p + Vector2(4, -3) * s
				ci.draw_line(gp + Vector2(-6, 0) * s * g, gp + Vector2(6, 0) * s * g, Color(1, 1, 1, 0.9 * a), 1.5)
				ci.draw_line(gp + Vector2(0, -6) * s * g, gp + Vector2(0, 6) * s * g, Color(1, 1, 1, 0.9 * a), 1.5)
			ci.draw_circle(p, (15 + 2 * pulse) * s, Color(0.85, 0.85, 1.0, 0.08 * a))
		"grain":
			ci.draw_circle(p, (16 + 3 * pulse) * s, Color(1.0, 0.85, 0.3, 0.14 * a))
			for i in 3:
				var sway := sin(t * 2.0 + i + seed) * 3.0
				var bx := p + Vector2(-8 + i * 8, 12) * s
				ci.draw_line(bx, bx + Vector2(sway, -9) * s, Color(1.0, 0.85, 0.35, 0.7 * a), 1.5)


static func curio_glow(ci: CanvasItem, c: Vector2, t: float, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var p := c + Vector2(14, -14) * s
	var pulse := 0.5 + 0.5 * sin(t * 3.0 + c.x * 0.2)
	ci.draw_arc(p, (9 + 3 * pulse) * s, 0, TAU, 20, Color(1.0, 0.95, 0.6, (0.5 - 0.35 * pulse) * (0.5 if dim else 1.0)), 2.0)


# ------------------------------------------------------------ people, camps, animals

static func person(ci: CanvasItem, p: Vector2, s: float, body: Color) -> void:
	ci.draw_circle(p + Vector2(0, 1) * s, 3.5 * s, Color(0, 0, 0, 0.25))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-3.5, 0) * s, p + Vector2(3.5, 0) * s, p + Vector2(0, -9) * s]), body)
	ci.draw_polyline(PackedVector2Array([p + Vector2(-3.5, 0) * s, p + Vector2(0, -9) * s, p + Vector2(3.5, 0) * s, p + Vector2(-3.5, 0) * s]), OUTLINE, 1.0)
	ci.draw_circle(p + Vector2(0, -10.5) * s, 2.8 * s, Color(0.87, 0.7, 0.55))
	ci.draw_arc(p + Vector2(0, -10.5) * s, 2.8 * s, 0, TAU, 10, OUTLINE, 1.0)


static func animal(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	ci.draw_line(p + Vector2(-3, 0) * s, p + Vector2(-3, 4) * s, OUTLINE, 1.5)
	ci.draw_line(p + Vector2(3, 0) * s, p + Vector2(3, 4) * s, OUTLINE, 1.5)
	var body := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		body.append(p + Vector2(cos(a) * 5.5, sin(a) * 3.2) * s)
	ci.draw_colored_polygon(body, col)
	ci.draw_circle(p + Vector2(6, -2.5) * s, 2.4 * s, col)
	ci.draw_circle(p + Vector2(7, -3) * s, 0.7 * s, OUTLINE)


static func tent(ci: CanvasItem, p: Vector2, s: float, trim: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 0) * s, p + Vector2(9, 0) * s, p + Vector2(0, -14) * s]), Color(0.86, 0.74, 0.55))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -14) * s, p + Vector2(9, 0) * s, p + Vector2(3, 0) * s]), Color(0.7, 0.58, 0.42))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, 0) * s, p + Vector2(2.5, 0) * s, p + Vector2(0, -6) * s]), Color(0.2, 0.14, 0.1))
	ci.draw_line(p + Vector2(-4, -8) * s, p + Vector2(4, -8) * s, trim, 2.0 * s)
	ci.draw_polyline(PackedVector2Array([p + Vector2(-9, 0) * s, p + Vector2(0, -14) * s, p + Vector2(9, 0) * s, p + Vector2(-9, 0) * s]), OUTLINE, 1.0)


static var _glow_tex: GradientTexture2D


## Soft round light, used for fire glow.
static func glow(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	if _glow_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 64
		_glow_tex.height = 64
	ci.draw_texture_rect(_glow_tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


## Embers rising from a fire and fading out.
static func sparks(ci: CanvasItem, p: Vector2, s: float, t: float, n: int) -> void:
	for i in n:
		var f := fposmod(t * 0.45 + float(i) / n + sin(i * 7.31) * 0.2, 1.0)
		var sway := sin(t * 2.0 + i * 3.7) * 5.0 * f
		var q := p + Vector2(sway + sin(i * 12.9) * 3.0, -8.0 - f * 46.0) * s
		var a := (1.0 - f) * (0.6 + 0.4 * sin(t * 11.0 + i))
		ci.draw_circle(q, (1.6 - f * 0.8) * s, Color(1.0, 0.75 - f * 0.3, 0.3, a))


static func campfire(ci: CanvasItem, p: Vector2, s: float, t: float) -> void:
	glow(ci, p + Vector2(0, -3) * s, 40 * s, Color(1.0, 0.55, 0.2, 0.28 + 0.05 * sin(t * 6.0)))
	ci.draw_circle(p, 9 * s, Color(1.0, 0.6, 0.2, 0.15 + 0.05 * sin(t * 6.0)))
	ci.draw_line(p + Vector2(-5, 2) * s, p + Vector2(5, -1) * s, Color(0.35, 0.2, 0.1), 2.5 * s)
	ci.draw_line(p + Vector2(-5, -1) * s, p + Vector2(5, 2) * s, Color(0.35, 0.2, 0.1), 2.5 * s)
	var f := 1.0 + 0.15 * sin(t * 9.0)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 0) * s, p + Vector2(4, 0) * s, p + Vector2(0, -10 * f) * s]), Color(1.0, 0.45, 0.1))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-2, 0) * s, p + Vector2(2, 0) * s, p + Vector2(0, -6 * f) * s]), Color(1.0, 0.9, 0.3))
	sparks(ci, p, s, t, 6)


static func banner(ci: CanvasItem, p: Vector2, s: float, col: Color, text: String, font: Font) -> void:
	ci.draw_line(p, p + Vector2(0, -34) * s, Color(0.3, 0.2, 0.1), 2.5 * s)
	var flag := PackedVector2Array([p + Vector2(1, -34) * s, p + Vector2(22, -34) * s, p + Vector2(18, -27) * s, p + Vector2(22, -20) * s, p + Vector2(1, -20) * s])
	ci.draw_colored_polygon(flag, col)
	var outline := flag.duplicate()
	outline.append(flag[0])
	ci.draw_polyline(outline, OUTLINE, 1.5)
	ci.draw_string(font, p + Vector2(2, -23) * s, text, HORIZONTAL_ALIGNMENT_CENTER, 16 * s, int(12 * s), Color.WHITE)


## group: the units shown as figures here (the stack on this hex, b first); empty = only b.
## offset: shifts the figures, e.g. beside a Clan on the same spot.
## A ring as a band of quads, colour fading from ca (inner edge) to cb (outer edge).
## sy squashes it vertically (perspective).
static func _annulus(ci: CanvasItem, c: Vector2, r0: float, r1: float, ca: Color, cb: Color, sy := 1.0, segs := 48) -> void:
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var d0 := Vector2(cos(a0), sin(a0) * sy)
		var d1 := Vector2(cos(a1), sin(a1) * sy)
		ci.draw_polygon(PackedVector2Array([c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1]),
			PackedColorArray([ca, ca, cb, cb]))


## Civ 5 style selection: a soft golden glow filling the hex, brightest at a glowing rim,
## with a faint highlight on the hex edge. Breathes slowly.
static func selection_ring(ci: CanvasItem, c: Vector2, r: float, col: Color, t: float) -> void:
	var pulse := 0.85 + 0.15 * sin(t * 3.0)
	var sy := 0.88
	var clear := Color(col, 0.0)
	# hex edge, faint
	var pts := Hex.corners(c)
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(col, 0.35 * pulse), 2.0, true)
	# inner wash: nothing in the middle, warm towards the rim
	_annulus(ci, c, r * 0.25, r * 0.75, clear, Color(col, 0.14 * pulse), sy)
	_annulus(ci, c, r * 0.75, r * 0.95, Color(col, 0.14 * pulse), Color(col, 0.5 * pulse), sy)
	# the rim and its outer glow
	_annulus(ci, c, r * 0.95, r * 1.0, Color(col, 0.5 * pulse), Color(col.lightened(0.45), 1.0), sy)
	_annulus(ci, c, r * 1.0, r * 1.04, Color(col.lightened(0.45), 1.0), Color(col, 0.75 * pulse), sy)
	_annulus(ci, c, r * 1.04, r * 1.2, Color(col, 0.75 * pulse), clear, sy)


## A quieter ring for units that are not selected: a soft wash in the tribe's colour.
static func soft_ring(ci: CanvasItem, c: Vector2, r: float, col: Color, strength: float) -> void:
	var clear := Color(col, 0.0)
	_annulus(ci, c, r * 0.4, r * 0.92, clear, Color(col, 0.18 * strength), 0.9, 32)
	_annulus(ci, c, r * 0.92, r, Color(col, 0.18 * strength), Color(col, 0.85 * strength), 0.9, 32)
	_annulus(ci, c, r, r * 1.12, Color(col, 0.5 * strength), clear, 0.9, 32)


static func band(ci: CanvasItem, c: Vector2, b: Band, col: Color, font: Font, t: float, label: String, selected: bool, group: Array = [], offset := Vector2.ZERO) -> void:
	var s := Hex.SIZE / 40.0 * 1.4
	if selected:
		selection_ring(ci, c, Hex.SIZE * 0.9, Color(1.0, 0.84, 0.32), t)
	else:
		soft_ring(ci, c + Vector2(0, 6) * s, 22 * s, col, 0.55)
	if b.camped and b.hearth:
		ci.draw_arc(c + Vector2(0, 6) * s, 31 * s, 0, TAU, 36, Color(1, 0.85, 0.4, 0.55), 2.0)
	if b.camped:
		if not art(ci, "structure", "hide_tents_1", c + Vector2(-2, 2) * s, 40 * s, false, Color.WHITE, true):
			tent(ci, c + Vector2(-12, -6) * s, s * 1.2, col)
			tent(ci, c + Vector2(10, -10) * s, s * 1.05, col)
		if art(ci, "structure", "fire_pit_1", c + Vector2(4, 16) * s, 18 * s, false, Color.WHITE, true):
			glow(ci, c + Vector2(4, 11) * s, 12 * s, Color(1.0, 0.6, 0.2, 0.3 + 0.1 * sin(t * 7.0)))
		else:
			campfire(ci, c + Vector2(2, 9) * s, s, t)
	# military units are rendered figures (one per unit in the stack); the Clan and units without art are drawn
	var figures := not b.hearth and not b.camped and unit_group(ci, c + offset * s, group if not group.is_empty() else [b], s, col, t)
	if b.hearth and not b.camped:
		figures = clan_group(ci, c + offset * s, b, s, col, t)
	if b.kind == "canoe":
		canoe(ci, c + Vector2(0, 8) * s, s, col, t)
		figures = true
	if not figures and not b.camped:  # a camp shows its tents and fire, not its people
		var n := mini(b.population, 8)
		var spots: Array[Vector2] = []
		for i in n:
			var a := TAU * i / maxf(1.0, n) + 0.4
			var r := (17.0 if b.camped else 10.0) if n > 1 else 0.0
			spots.append(c + Vector2(cos(a) * r, sin(a) * r * 0.55 + 12) * s)
		spots.sort_custom(func(x, y): return x.y < y.y)
		for p in spots:
			person(ci, p, s * 1.35, col)
	for i in mini(b.herds, 4):
		animal(ci, c + Vector2(-22 + i * 8, 20 + (i % 2) * 4) * s, s * 0.9, Color(0.6, 0.42, 0.25) if i % 2 == 0 else Color(0.92, 0.9, 0.85))
	if b.kind == "warrior":
		ci.draw_line(c + Vector2(-14, 18) * s, c + Vector2(-8, -12) * s, Color(0.45, 0.3, 0.15), 2.5 * s)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -12) * s, c + Vector2(-10, -6) * s, c + Vector2(-5, -8) * s]), Color(0.8, 0.8, 0.85))
		ci.draw_circle(c + Vector2(-16, 10) * s, 6 * s, col.darkened(0.3))
		ci.draw_arc(c + Vector2(-16, 10) * s, 6 * s, 0, TAU, 14, OUTLINE, 1.5)
	elif b.kind == "scout":
		ci.draw_line(c + Vector2(-12, 18) * s, c + Vector2(-12, -10) * s, Color(0.45, 0.3, 0.15), 2.0 * s)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -10) * s, c + Vector2(-4, -14) * s, c + Vector2(-12, -2) * s]), Color(0.95, 0.95, 0.9))
	if b.training > 0:
		ci.draw_string(font, c + Vector2(-26, -2) * s, "⚒", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s), Color(1, 0.9, 0.5))
	if b.hearth and not b.camped and not figures and not b.tribe.packed.is_empty():
		# packed camp on a sled
		ci.draw_rect(Rect2(c + Vector2(-26, 12) * s, Vector2(12, 7) * s), Color(0.7, 0.55, 0.35))
		ci.draw_line(c + Vector2(-26, 19) * s, c + Vector2(-10, 19) * s, Color(0.4, 0.27, 0.15), 1.5)
	if not figures and not b.camped:  # a camp has its banner below instead (camp_banner)
		banner(ci, c + Vector2(14, 14) * s, s, col, str(b.population), font)
	var oc := c + (Vector2(0, -8) * s if figures else Vector2.ZERO)  # bars sit above the figures' heads
	if b.health < 100.0:
		var hb := Rect2(oc + Vector2(-16, -20) * s, Vector2(32, 4) * s)
		ci.draw_rect(hb.grow(1.0), Color(0, 0, 0, 0.7))
		var hc := Color(0.4, 0.85, 0.3) if b.health >= 70 else (Color(0.95, 0.8, 0.25) if b.health >= 40 else Color(0.95, 0.3, 0.25))
		ci.draw_rect(Rect2(hb.position, Vector2(hb.size.x * b.health / 100.0, hb.size.y)), hc)
	# Civ style marker above the figures: tribe colour, unit symbol and how many units stand here
	var pin_at := c + offset * s + Vector2(0, -36) * s
	if figures or b.camped:
		if b.hearth:
			unit_pin(ci, pin_at, "clan", b.population, col, font, s)
		else:
			# a stack led by a Leader shows the Leader's symbol and the number of units it leads
			var g: Array = group if not group.is_empty() else [b]
			if g.any(func(u): return u.kind == "leader"):
				unit_pin(ci, pin_at, "leader", maxi(1, g.filter(func(u): return u.kind != "leader").size()), col, font, s)
			else:
				unit_pin(ci, pin_at, b.kind, maxi(1, g.size()), col, font, s)
	if not b.tribe.minor and not b.hearth and b.pending_perks > 0:
		# experience and levels are shown per unit on the card under the hex; "!" = a promotion to choose
		ci.draw_string(font, pin_at + Vector2(-17, 4) * s, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(1.0, 0.9, 0.3))
	if label != "" and not b.camped:  # a camp's name is on its banner
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x
		var tp := c + Vector2(-w / 2.0, -52 * s)
		ci.draw_rect(Rect2(tp + Vector2(-4, -13 * s), Vector2(w + 8, 17 * s)), Color(0, 0, 0, 0.6))
		ci.draw_string(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), col.lightened(0.4))


## A dugout canoe with one paddler, rocking gently on the water (drawn; no rendered figure yet).
static func canoe(ci: CanvasItem, c: Vector2, s: float, col: Color, t: float) -> void:
	var rock := sin(t * 2.2 + c.x * 0.1) * 0.06
	var hull := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		hull.append(c + Vector2(-cos(a) * 20.0, sin(a) * 5.0).rotated(rock) * s)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-24, 3) * s, c + Vector2(24, 3) * s, c + Vector2(20, 7) * s, c + Vector2(-20, 7) * s]), Color(0.05, 0.15, 0.2, 0.35))
	ci.draw_colored_polygon(hull, Color(0.45, 0.28, 0.14))
	ci.draw_polyline(hull, Color(0.22, 0.13, 0.06), 1.5 * s)
	ci.draw_line(c + Vector2(-19, 0).rotated(rock) * s, c + Vector2(19, 0).rotated(rock) * s, Color(0.62, 0.42, 0.22), 2.0 * s)
	var p := c + Vector2(2, -6).rotated(rock) * s
	person(ci, p, s * 1.1, col)
	ci.draw_line(p + Vector2(-10, -6) * s, p + Vector2(10, 10) * s, Color(0.55, 0.38, 0.2), 1.8 * s)


## Civ style banner under a camp: the people's colour, the population in a round badge on the left,
## the name, and (for your own camp) what is being built with a progress bar and turns left.
static func camp_banner(ci: CanvasItem, c: Vector2, name: String, pop: int, col: Color, font: Font, build := "", frac := 0.0) -> void:
	var s := Hex.SIZE / 40.0
	var fs := int(12 * s)
	var tw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var h := 17.0 * s
	var r := h * 0.62
	var w := tw + 18.0 * s
	var top := c + Vector2(-w * 0.5 + r * 0.5, 30.0 * s)
	var body := Rect2(top, Vector2(w, h))
	var dark := col.darkened(0.45)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(dark, 0.92)
	sb.border_color = col.lightened(0.15)
	sb.set_border_width_all(maxi(1, int(1.5 * s)))
	sb.set_corner_radius_all(int(h * 0.5))
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = int(3 * s)
	ci.draw_style_box(sb, body)
	ci.draw_string(font, top + Vector2(r + 4.0 * s, h * 0.5 + fs * 0.36), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.97, 0.9))
	# population badge
	var pc := top + Vector2(0, h * 0.5)
	ci.draw_circle(pc, r + 1.5 * s, col.lightened(0.1))
	ci.draw_circle(pc, r, Color(0.1, 0.07, 0.05, 0.95))
	ci.draw_arc(pc, r + 1.5 * s, 0, TAU, 24, Color(1, 0.9, 0.6), 1.2 * s)
	var ps := str(pop)
	var pfs := int(12 * s)
	var pw := font.get_string_size(ps, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x
	ci.draw_string(font, pc + Vector2(-pw * 0.5, pfs * 0.36), ps, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, Color.WHITE)
	if build != "":
		var by := top.y + h + 2.0 * s
		var bw := maxf(w - r, 40.0 * s)
		var bx := top.x + r * 0.6
		ci.draw_rect(Rect2(Vector2(bx, by), Vector2(bw, 4.0 * s)), Color(0, 0, 0, 0.7))
		ci.draw_rect(Rect2(Vector2(bx, by), Vector2(bw * clampf(frac, 0.0, 1.0), 4.0 * s)), Color(1.0, 0.72, 0.25))
		var bfs := int(10 * s)
		ci.draw_string(font, Vector2(bx, by + 4.0 * s + bfs), build, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Color(1, 0.9, 0.7))


## Animated animal figures (art/units/animal_<id>_<anim>.png, rendered from the Quaternius pack
## by source/blender/units/render_animal.py): which set each map animal uses, and where the
## animals of a group stand (hex units, back to front). Kinds not listed keep the drawn shapes.
const WILD_SPRITES := {"deer": "animal_deer", "horses": "animal_horse", "wolves": "animal_wolf",
	"bison": "animal_bison", "mammoth": "animal_mammoth"}
const WILD_SCALE := 0.62  # animals are drawn smaller than life next to the units, so a herd fits a hex
const WILD_SPOTS := [Vector2(2, -3), Vector2(-9, 5), Vector2(9, 9)]
## Kinds with fewer, bigger animals per group (the rest use WILD_SPOTS).
const WILD_HERD := {"bison": [Vector2(-6, 0), Vector2(7, 8)], "mammoth": [Vector2(0, 5)]}


## A roaming animal group as animated figures. move = where it is walking (zero when standing),
## dying >= 0 plays the death animation (seconds since it started). False if there is no sprite.
static func wild_figures(ci: CanvasItem, c: Vector2, kind: String, t: float, move := Vector2.ZERO, dying := -1.0, alpha := 1.0) -> bool:
	var set_id: String = WILD_SPRITES.get(kind, "")
	if set_id == "" or Assets.texture("unit", set_id + "_idle") == null:
		return false
	var s := Hex.SIZE / 40.0
	var walking := move.length() > 0.5
	var seed_i := int(absf(c.x * 7.0 + c.y * 13.0))
	var spots: Array = WILD_HERD.get(kind, WILD_SPOTS)
	for i in spots.size():
		var p: Vector2 = c + spots[i] * s
		# standing animals look in different directions; a moving herd faces the way it goes
		var dir := dir_index(move) if walking else (seed_i / 7 + i * 2) % 6
		var anim := "death" if dying >= 0.0 else ("walk" if walking else "idle")
		var tt := dying if dying >= 0.0 else t + i * 0.37  # out of step with each other
		set_figure(ci, set_id, p, dir, anim, tt, WILD_SCALE, Color(1, 1, 1, alpha))
	if GameData.ANIMALS[kind].has("hostile") and dying < 0.0:
		ci.draw_arc(c + Vector2(0, 6) * s, 22 * s, 0, TAU, 28, Color(1, 0.25, 0.2, 0.7), 2.0)
	return true


## A roaming animal group on the map.
static func wild(ci: CanvasItem, c: Vector2, kind: String, font: Font, t: float, move := Vector2.ZERO) -> void:
	if wild_figures(ci, c, kind, t, move):
		return
	var s := Hex.SIZE / 40.0
	ci.draw_circle(c + Vector2(0, 8) * s, 20 * s, Color(0, 0, 0, 0.18))
	var bob := sin(t * 2.0 + c.x) * 1.0
	match kind:
		"deer":
			for o in [Vector2(-8, 4), Vector2(7, 9), Vector2(2, -2)]:
				var p: Vector2 = c + o * s + Vector2(0, bob)
				animal(ci, p, s * 1.3, Color(0.7, 0.45, 0.25))
				ci.draw_line(p + Vector2(8, -5) * s, p + Vector2(7, -11) * s, Color(0.85, 0.75, 0.6), 1.5)
				ci.draw_line(p + Vector2(9, -5) * s, p + Vector2(12, -10) * s, Color(0.85, 0.75, 0.6), 1.5)
		"bison":
			for o in [Vector2(-7, 2), Vector2(8, 9)]:
				var p: Vector2 = c + o * s + Vector2(0, bob)
				animal(ci, p, s * 1.8, Color(0.32, 0.2, 0.12))
				ci.draw_circle(p + Vector2(-1, -5) * s, 5 * s, Color(0.4, 0.26, 0.15))
		"mammoth":
			var p := c + Vector2(0, 6) * s + Vector2(0, bob)
			animal(ci, p, s * 3.0, Color(0.45, 0.3, 0.18))
			ci.draw_circle(p + Vector2(-3, -10) * s, 9 * s, Color(0.5, 0.34, 0.2))
			ci.draw_arc(p + Vector2(22, 0) * s, 6 * s, -PI * 0.5, PI * 0.6, 8, Color(0.95, 0.92, 0.85), 3.0 * s)
			ci.draw_line(p + Vector2(20, -4) * s, p + Vector2(24, 8) * s, Color(0.4, 0.27, 0.16), 3.0 * s)
		"wolves":
			for o in [Vector2(-8, 3), Vector2(6, 9), Vector2(4, -3)]:
				var p: Vector2 = c + o * s + Vector2(0, bob)
				animal(ci, p, s * 1.2, Color(0.5, 0.5, 0.52))
				ci.draw_circle(p + Vector2(7.5, -3.5) * s, 1.0 * s, Color(1, 0.2, 0.1))
		"horses":
			for o in [Vector2(-8, 4), Vector2(8, 8), Vector2(0, -3)]:
				var p: Vector2 = c + o * s + Vector2(0, bob)
				animal(ci, p, s * 1.5, Color(0.55, 0.35, 0.2))
				ci.draw_line(p + Vector2(6, -6) * s, p + Vector2(3, -2) * s, Color(0.15, 0.1, 0.05), 2.0)
		"goats":
			for o in [Vector2(-7, 4), Vector2(7, 8), Vector2(1, -2)]:
				var p: Vector2 = c + o * s + Vector2(0, bob)
				animal(ci, p, s * 1.2, Color(0.93, 0.92, 0.86))
				ci.draw_arc(p + Vector2(7, -6) * s, 2.5 * s, PI, TAU, 6, Color(0.35, 0.3, 0.25), 1.5)
	if GameData.ANIMALS[kind].has("hostile"):
		ci.draw_arc(c + Vector2(0, 6) * s, 22 * s, 0, TAU, 28, Color(1, 0.25, 0.2, 0.7), 2.0)


## A small one-off food pickup.
static func curio(ci: CanvasItem, c: Vector2, kind: String, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var p := c + Vector2(14, -14) * s
	if art(ci, "sprite", "curio_" + kind, c + Vector2(13, -2) * s, 30 * s, dim, Color.WHITE, true):
		return
	ci.draw_circle(p, 8 * s, shade(Color(0.12, 0.1, 0.08, 0.85), dim))
	ci.draw_arc(p, 8 * s, 0, TAU, 16, shade(Color(1, 0.9, 0.5), dim), 1.5)
	match kind:
		"berries":
			ci.draw_circle(p, 5 * s, shade(Color(0.2, 0.55, 0.2), dim))
			for o in [Vector2(-2, -1), Vector2(2, 1), Vector2(0, 2.5), Vector2(1.5, -2.5)]:
				ci.draw_circle(p + o * s, 1.3 * s, shade(Color(0.85, 0.1, 0.2), dim))
		"mushrooms":
			ci.draw_rect(Rect2(p + Vector2(-1, 0) * s, Vector2(2, 4) * s), shade(Color(0.95, 0.9, 0.8), dim))
			ci.draw_circle(p + Vector2(0, -0.5) * s, 4 * s, shade(Color(0.85, 0.15, 0.1), dim))
			ci.draw_circle(p + Vector2(-1.5, -1.5) * s, 0.8 * s, shade(Color.WHITE, dim))
		"nest":
			ci.draw_arc(p + Vector2(0, 1) * s, 4.5 * s, 0, PI, 8, shade(Color(0.5, 0.35, 0.2), dim), 2.5 * s)
			ci.draw_circle(p + Vector2(-1.5, 0) * s, 1.8 * s, shade(Color(0.85, 0.9, 0.95), dim))
			ci.draw_circle(p + Vector2(1.8, 0.3) * s, 1.8 * s, shade(Color(0.85, 0.9, 0.95), dim))
		"honey":
			ci.draw_circle(p, 4.5 * s, shade(Color(1.0, 0.75, 0.15), dim))
			ci.draw_line(p + Vector2(-4, -1) * s, p + Vector2(4, -1) * s, shade(Color(0.3, 0.2, 0.05), dim), 1.0)
			ci.draw_line(p + Vector2(-4, 1.5) * s, p + Vector2(4, 1.5) * s, shade(Color(0.3, 0.2, 0.05), dim), 1.0)


## Route preview: dots along the path, a numbered marker where each turn ends.
static func route(ci: CanvasItem, start: Vector2i, path: Array[Vector2i], turns: Array[int], font: Font, faint: bool, end_kind: String) -> void:
	if path.is_empty():
		return
	var prev := Hex.to_pixel(start)
	for i in path.size():
		var p := Hex.to_pixel(path[i])
		var now := turns[i] == 0
		var col := Color(1, 1, 1, 0.9) if now else Color(0.75, 0.8, 0.9, 0.65)
		if faint:
			col.a *= 0.45
		if now:
			ci.draw_line(prev, p, col, 3.0)
		else:
			ci.draw_dashed_line(prev, p, col, 3.0, 8.0)
		prev = p
	for i in path.size():
		var p := Hex.to_pixel(path[i])
		var last_of_turn := i == path.size() - 1 or turns[i + 1] != turns[i]
		var col := Color(1, 1, 1) if turns[i] == 0 else Color(0.75, 0.8, 0.9)
		if faint:
			col.a = 0.5
		if last_of_turn:
			ci.draw_circle(p, 11, Color(0.1, 0.08, 0.06, 0.9 if not faint else 0.5))
			ci.draw_arc(p, 11, 0, TAU, 20, col, 2.0)
			ci.draw_string(font, p + Vector2(-11, 5), str(turns[i] + 1), HORIZONTAL_ALIGNMENT_CENTER, 22, 14, col)
		else:
			ci.draw_circle(p, 4, col)
	if end_kind == "hunt":
		var p := Hex.to_pixel(path[-1])
		ci.draw_arc(p, 24, 0, TAU, 24, Color(1, 0.3, 0.2), 3.0)
		ci.draw_line(p + Vector2(-30, 0), p + Vector2(-18, 0), Color(1, 0.3, 0.2), 3.0)
		ci.draw_line(p + Vector2(18, 0), p + Vector2(30, 0), Color(1, 0.3, 0.2), 3.0)
		ci.draw_line(p + Vector2(0, -30), p + Vector2(0, -18), Color(1, 0.3, 0.2), 3.0)
		ci.draw_line(p + Vector2(0, 18), p + Vector2(0, 30), Color(1, 0.3, 0.2), 3.0)


static func city(ci: CanvasItem, c: Vector2, col: Color, font: Font, label: String) -> void:
	var s := Hex.SIZE / 40.0
	ci.draw_circle(c, 27 * s, Color(col, 0.2))
	var huts := [Vector2(-12, -2), Vector2(10, -6), Vector2(0, 8), Vector2(-14, 12), Vector2(14, 10)]
	for hp in huts:
		var p: Vector2 = c + hp * s
		ci.draw_rect(Rect2(p + Vector2(-6, -6) * s, Vector2(12, 8) * s), Color(0.6, 0.45, 0.3))
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-8, -6) * s, p + Vector2(8, -6) * s, p + Vector2(0, -14) * s]), Color(0.78, 0.65, 0.35))
		ci.draw_rect(Rect2(p + Vector2(-1.5, -3) * s, Vector2(3, 5) * s), Color(0.2, 0.12, 0.08))
	ci.draw_arc(c, 25 * s, 0, TAU, 28, col, 3.0 * s)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x
	var tp := c + Vector2(-w / 2.0, 38 * s)
	ci.draw_rect(Rect2(tp + Vector2(-5, -13 * s), Vector2(w + 10, 18 * s)), col.darkened(0.5))
	ci.draw_string(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color.WHITE)


# ------------------------------------------------------------ points of interest

static func poi(ci: CanvasItem, c: Vector2, id: String, used: bool, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var p := c + Vector2(0, -6) * s
	if GameData.NATURAL_WONDERS.has(id):
		natural_wonder(ci, c, id, dim)
		return
	# rendered place: greyed out once claimed
	if art(ci, "sprite", "poi_" + id, c + Vector2(0, 14) * s, 54 * s, dim, Color(0.62, 0.62, 0.62) if used else Color.WHITE, true):
		return
	var col: Color = GameData.POI[id].color
	ci.draw_circle(p + Vector2(1.5, 2), 13 * s, Color(0, 0, 0, 0.35))
	ci.draw_circle(p, 13 * s, shade(Color(0.15, 0.12, 0.1), dim))
	ci.draw_arc(p, 13 * s, 0, TAU, 24, shade(col if not used else Color(0.5, 0.5, 0.5), dim), 2.5 * s)
	match id:
		"grove":
			tree(ci, p + Vector2(0, 8) * s, s * 1.1, dim, false)
		"cave":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 7) * s, p + Vector2(-6, -6) * s, p + Vector2(6, -8) * s, p + Vector2(10, 7) * s]), shade(Color(0.55, 0.5, 0.45), dim))
			ci.draw_circle(p + Vector2(0, 3) * s, 4.5 * s, Color(0.05, 0.04, 0.03))
			ci.draw_rect(Rect2(p + Vector2(-4.5, 3) * s, Vector2(9, 4) * s), Color(0.05, 0.04, 0.03))
			ci.draw_circle(p + Vector2(-5, -2) * s, 1.3 * s, Color(0.9, 0.4, 0.2))
		"quarry":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 6) * s, p + Vector2(-6, -3) * s, p + Vector2(1, -1) * s, p + Vector2(2, 6) * s]), shade(Color(0.7, 0.7, 0.75), dim))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 6) * s, p + Vector2(3, -7) * s, p + Vector2(9, -2) * s, p + Vector2(9, 6) * s]), shade(Color(0.45, 0.45, 0.5), dim))
		"spring":
			ci.draw_arc(p + Vector2(0, 3) * s, 8 * s, 0, TAU, 20, shade(col, dim), 1.5)
			ci.draw_arc(p + Vector2(0, 3) * s, 4.5 * s, 0, TAU, 16, shade(col, dim), 1.5)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-3, -2) * s, p + Vector2(3, -2) * s, p + Vector2(0, -9) * s]), shade(col, dim))
			ci.draw_circle(p + Vector2(0, -2) * s, 3 * s, shade(col, dim))
		"hunting":
			animal(ci, p + Vector2(-2, 2) * s, s * 1.2, shade(Color(0.65, 0.4, 0.22), dim))
			ci.draw_line(p + Vector2(5, -2) * s, p + Vector2(3, -9) * s, shade(Color(0.85, 0.75, 0.6), dim), 1.5)
			ci.draw_line(p + Vector2(7, -2) * s, p + Vector2(10, -9) * s, shade(Color(0.85, 0.75, 0.6), dim), 1.5)
		"horses":
			animal(ci, p + Vector2(-2, 2) * s, s * 1.3, shade(Color(0.55, 0.35, 0.2), dim))
			ci.draw_line(p + Vector2(4, -4) * s, p + Vector2(1, -1) * s, shade(Color(0.15, 0.1, 0.05), dim), 2.0)
		"goats":
			animal(ci, p + Vector2(-2, 2) * s, s * 1.2, shade(Color(0.93, 0.92, 0.86), dim))
			ci.draw_arc(p + Vector2(6, -6) * s, 3 * s, PI, TAU, 6, shade(Color(0.4, 0.35, 0.3), dim), 1.5)
		"grain":
			for i in 3:
				var bx := p + Vector2(-5 + i * 5, 8) * s
				ci.draw_line(bx, bx + Vector2(0, -14) * s, shade(Color(0.75, 0.6, 0.25), dim), 1.5)
				for j in 3:
					ci.draw_circle(bx + Vector2(0, -8 - j * 2.5) * s, 1.6 * s, shade(col, dim))
	if used:
		ci.draw_circle(p, 13 * s, Color(0, 0, 0, 0.35))


## Natural wonder: a larger gold-ringed medallion so it reads as special from far away.
static func natural_wonder(ci: CanvasItem, c: Vector2, id: String, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var p := c + Vector2(0, -6) * s
	if art(ci, "sprite", "nw_" + id, c + Vector2(0, 18) * s, 70 * s, dim, Color.WHITE, true):
		return
	var wd: Dictionary = GameData.NATURAL_WONDERS[id]
	var col: Color = shade(wd.color, dim)
	var gold := shade(Color(1.0, 0.82, 0.35), dim)
	ci.draw_circle(p + Vector2(2, 3), 17 * s, Color(0, 0, 0, 0.4))
	ci.draw_circle(p, 17 * s, shade(Color(0.13, 0.11, 0.09), dim))
	ci.draw_arc(p, 17 * s, 0, TAU, 32, gold, 3.0 * s)
	ci.draw_arc(p, 13.5 * s, 0, TAU, 32, Color(gold, 0.5), 1.0)
	match id:
		"great_falls":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-10, -6) * s, p + Vector2(10, -6) * s, p + Vector2(8, -2) * s, p + Vector2(-8, -2) * s]), shade(Color(0.5, 0.45, 0.4), dim))
			for i in 4:
				var x := -6 + i * 4
				ci.draw_line(p + Vector2(x, -3) * s, p + Vector2(x, 9) * s, col, 2.0 * s)
			ci.draw_arc(p + Vector2(0, 10) * s, 7 * s, PI, TAU, 10, Color(1, 1, 1, 0.8), 1.5)
		"hot_springs":
			ci.draw_circle(p + Vector2(0, 6) * s, 7 * s, shade(Color(0.45, 0.75, 0.85), dim))
			for i in 3:
				var x := -5 + i * 5
				ci.draw_arc(p + Vector2(x, -2) * s, 2.5 * s, PI * 0.5, PI * 1.5, 6, Color(1, 1, 1, 0.75), 1.5)
				ci.draw_arc(p + Vector2(x, -7) * s, 2.5 * s, -PI * 0.5, PI * 0.5, 6, Color(1, 1, 1, 0.75), 1.5)
		"elder_oak":
			ci.draw_line(p + Vector2(0, 10) * s, p + Vector2(0, 0) * s, shade(Color(0.4, 0.27, 0.15), dim), 4.0 * s)
			ci.draw_circle(p + Vector2(0, -4) * s, 9 * s, shade(Color(0.25, 0.5, 0.22), dim))
			ci.draw_circle(p + Vector2(-5, -1) * s, 6 * s, shade(Color(0.3, 0.58, 0.25), dim))
			ci.draw_circle(p + Vector2(5, -1) * s, 6 * s, shade(Color(0.3, 0.58, 0.25), dim))


## Map resource: a small badge at the top right of the hex. Shape by kind, colour by resource.
## A hidden resource the tribe doesn't understand yet: a dark badge with a question mark, where
## the resource's badge will be (like Humankind's unknown strategic resources).
static func unknown_resource(ci: CanvasItem, c: Vector2, font: Font, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var p := c + Vector2(15, -14) * s
	ci.draw_circle(p + Vector2(1, 1.5), 9 * s, Color(0, 0, 0, 0.35))
	ci.draw_circle(p, 9 * s, shade(Color(0.18, 0.15, 0.12, 0.92), dim))
	ci.draw_arc(p, 9 * s, 0, TAU, 24, shade(Color(0.75, 0.68, 0.5), dim), 1.5 * s)
	var fs := int(13 * s)
	var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, p + Vector2(-w * 0.5, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, shade(Color(0.95, 0.88, 0.65), dim))


static func resource(ci: CanvasItem, c: Vector2, id: String, dim: bool) -> void:
	var s := Hex.SIZE / 40.0
	var rd: Dictionary = GameData.RESOURCES[id]
	var p := c + Vector2(15, -14) * s
	var col: Color = shade(rd.color, dim)
	ci.draw_circle(p + Vector2(1, 1.5), 9 * s, Color(0, 0, 0, 0.35))
	var icon := Assets.texture("resource", id)
	if icon:
		# a real icon from the asset registry (art/icons/resources/<id>.png) replaces the drawn badge
		var sz := Vector2(22, 22) * s
		ci.draw_texture_rect(icon, Rect2(p - sz / 2.0, sz), false, Color(1, 1, 1, 0.55) if dim else Color.WHITE)
		return
	match rd.kind:
		"food":
			ci.draw_circle(p, 8.5 * s, shade(Color(0.12, 0.2, 0.1, 0.9), dim))
			ci.draw_arc(p, 8.5 * s, 0, TAU, 18, shade(Color(0.55, 0.85, 0.4), dim), 1.5 * s)
			ci.draw_circle(p, 4.2 * s, col)
		"material":
			var sq := PackedVector2Array([p + Vector2(-7.5, -7.5) * s, p + Vector2(7.5, -7.5) * s, p + Vector2(7.5, 7.5) * s, p + Vector2(-7.5, 7.5) * s])
			ci.draw_colored_polygon(sq, shade(Color(0.16, 0.13, 0.1, 0.92), dim))
			sq.append(sq[0])
			ci.draw_polyline(sq, shade(Color(0.85, 0.75, 0.55), dim), 1.5 * s)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 3.5) * s, p + Vector2(0, -4.5) * s, p + Vector2(4, 3.5) * s]), col)
		_:
			var dm := PackedVector2Array([p + Vector2(0, -9.5) * s, p + Vector2(9.5, 0) * s, p + Vector2(0, 9.5) * s, p + Vector2(-9.5, 0) * s])
			ci.draw_colored_polygon(dm, shade(Color(0.18, 0.12, 0.2, 0.92), dim))
			dm.append(dm[0])
			ci.draw_polyline(dm, shade(Color(1.0, 0.82, 0.4), dim), 1.5 * s)
			ci.draw_circle(p, 3.8 * s, col)


# ------------------------------------------------------------ camp screen structures

static func _logpile(ci: CanvasItem, p: Vector2, s: float) -> void:
	ci.draw_line(p + Vector2(-10, 3) * s, p + Vector2(10, -2) * s, Color(0.4, 0.25, 0.12), 4.0 * s)
	ci.draw_line(p + Vector2(-10, -2) * s, p + Vector2(10, 3) * s, Color(0.35, 0.22, 0.1), 4.0 * s)


static func _flame(ci: CanvasItem, p: Vector2, s: float, t: float, size: float) -> void:
	var f := 1.0 + 0.15 * sin(t * 9.0) + 0.08 * sin(t * 13.0)
	glow(ci, p + Vector2(0, -8) * s, 60 * s * size, Color(1.0, 0.55, 0.2, 0.22))
	ci.draw_circle(p + Vector2(0, -6) * s, 22 * s * size, Color(1.0, 0.6, 0.2, 0.12))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 0) * s * size, p + Vector2(7, 0) * s * size, p + Vector2(0, -20 * f) * s * size]), Color(1.0, 0.45, 0.1))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 0) * s * size, p + Vector2(4, 0) * s * size, p + Vector2(0, -12 * f) * s * size]), Color(1.0, 0.9, 0.3))


static func _stones(ci: CanvasItem, p: Vector2, s: float, r: float, n: int) -> void:
	for i in n:
		var a := TAU * i / n
		ci.draw_circle(p + Vector2(cos(a) * r, sin(a) * r * 0.5) * s, 3.5 * s, Color(0.55, 0.53, 0.5))
		ci.draw_circle(p + Vector2(cos(a) * r - 1, sin(a) * r * 0.5 - 1) * s, 1.8 * s, Color(0.7, 0.68, 0.65))


static func _rack(ci: CanvasItem, p: Vector2, s: float) -> void:
	ci.draw_line(p + Vector2(-12, 0) * s, p + Vector2(-12, -22) * s, Color(0.4, 0.27, 0.15), 2.5 * s)
	ci.draw_line(p + Vector2(12, 0) * s, p + Vector2(12, -22) * s, Color(0.4, 0.27, 0.15), 2.5 * s)
	ci.draw_line(p + Vector2(-14, -20) * s, p + Vector2(14, -20) * s, Color(0.45, 0.3, 0.17), 2.5 * s)
	for i in 4:
		ci.draw_rect(Rect2(p + Vector2(-9 + i * 5, -19) * s, Vector2(3, 9) * s), Color(0.7, 0.3, 0.25))


## A camp structure as drawn on the camp screen, at tier 1-3. `ghost` = not yet built.
static func structure(ci: CanvasItem, p: Vector2, id: String, tier: int, t: float, ghost: bool) -> void:
	var s := 1.6
	if ghost:
		ci.draw_circle(p + Vector2(0, -10) * s, 22 * s, Color(1, 1, 1, 0.05))
		ci.draw_arc(p + Vector2(0, -10) * s, 22 * s, 0, TAU, 28, Color(1, 1, 1, 0.25), 1.5)
		ci.draw_line(p + Vector2(-6, -10) * s, p + Vector2(6, -10) * s, Color(1, 1, 1, 0.35), 2.0)
		ci.draw_line(p + Vector2(0, -16) * s, p + Vector2(0, -4) * s, Color(1, 1, 1, 0.35), 2.0)
		return
	# rendered building (art/structures/<id>_<tier>.png, tier 1 art grows a little for higher tiers)
	var tid := "%s_%d" % [id, tier]
	var grow := 1.0
	if Assets.texture("structure", tid) == null:
		tid = id + "_1"
		grow = [1.0, 1.0, 1.12, 1.25][clampi(tier, 0, 3)]
	if art(ci, "structure", tid, p + Vector2(0, 10) * s, 64 * s * grow, false, Color.WHITE, true):
		if id == "fire_pit":
			glow(ci, p + Vector2(0, -6) * s, 26 * s, Color(1.0, 0.6, 0.2, 0.25 + 0.08 * sin(t * 7.0)))
			sparks(ci, p + Vector2(0, -8) * s, s, t, 3 + tier)
		return
	ci.draw_circle(p + Vector2(0, 2) * s, 20 * s, Color(0, 0, 0, 0.18))
	match id:
		"fire_pit":
			if tier >= 2:
				_stones(ci, p, s, 14 if tier == 2 else 18, 8 if tier == 2 else 12)
			_logpile(ci, p, s)
			_flame(ci, p, s, t, 1.0 if tier < 3 else 1.5)
			if tier == 3:
				for i in 3:
					var k := fmod(t * 0.4 + i * 0.33, 1.0)
					ci.draw_circle(p + Vector2(sin(t + i) * 4, -30 - 30 * k) * s, (3 + 4 * k) * s, Color(0.7, 0.7, 0.7, 0.35 * (1.0 - k)))
		"hide_tents":
			var spots := [Vector2(0, 0), Vector2(-16, 6), Vector2(16, 6)]
			for i in tier:
				tent(ci, p + spots[i] * s, s * (1.3 if tier == 3 and i == 0 else 1.0), Color(0.6, 0.35, 0.2))
		"travois":
			for k in (2 if tier == 3 else 1):
				var q := p + Vector2(-12 + k * 22 if tier == 3 else 0, 0) * s
				ci.draw_line(q + Vector2(-12, 4) * s, q + Vector2(10, -14) * s, Color(0.45, 0.3, 0.15), 2.5 * s)
				ci.draw_line(q + Vector2(-2, 6) * s, q + Vector2(16, -12) * s, Color(0.45, 0.3, 0.15), 2.5 * s)
				ci.draw_rect(Rect2(q + Vector2(-6, -6) * s, Vector2(12, 6) * s), Color(0.7, 0.5, 0.3))
				if tier >= 2:
					ci.draw_rect(Rect2(q + Vector2(-5, -11) * s, Vector2(10, 5) * s), Color(0.6, 0.42, 0.25))
		"tool_kit":
			if tier >= 2:
				ci.draw_rect(Rect2(p + Vector2(-16, -4) * s, Vector2(32, 8) * s), Color(0.6, 0.45, 0.3))
			if tier >= 3:
				ci.draw_line(p + Vector2(-14, 0) * s, p + Vector2(-14, -22) * s, Color(0.4, 0.27, 0.15), 2.0 * s)
				ci.draw_line(p + Vector2(14, 0) * s, p + Vector2(14, -22) * s, Color(0.4, 0.27, 0.15), 2.0 * s)
				ci.draw_line(p + Vector2(-15, -20) * s, p + Vector2(15, -20) * s, Color(0.45, 0.3, 0.17), 2.0 * s)
				for i in 3:
					ci.draw_line(p + Vector2(-8 + i * 8, -20) * s, p + Vector2(-8 + i * 8, -12) * s, Color(0.75, 0.75, 0.8), 2.0)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 0) * s, p + Vector2(-3, -9) * s, p + Vector2(2, 0) * s]), Color(0.75, 0.75, 0.8))
			ci.draw_line(p + Vector2(4, 0) * s, p + Vector2(10, -10) * s, Color(0.45, 0.3, 0.15), 2.5 * s)
		"medicine":
			if tier >= 3:
				tent(ci, p + Vector2(0, -2) * s, s * 1.2, Color(0.4, 0.7, 0.4))
			if tier >= 2:
				ci.draw_line(p + Vector2(-18, -18) * s, p + Vector2(18, -18) * s, Color(0.45, 0.3, 0.15), 1.5)
				for i in 5:
					ci.draw_line(p + Vector2(-14 + i * 7, -18) * s, p + Vector2(-14 + i * 7, -11) * s, Color(0.35, 0.65, 0.3), 2.5 * s)
			ci.draw_circle(p + Vector2(0, 2) * s, 6 * s, Color(0.65, 0.45, 0.28))
			ci.draw_line(p + Vector2(0, -4) * s, p + Vector2(0, 2) * s, Color(0.3, 0.6, 0.3), 2.0 * s)
		"drum":
			var drums := 1 if tier == 1 else 2
			for i in drums:
				var q := p + Vector2(-9 + i * 18 if drums == 2 else 0, 0) * s
				ci.draw_rect(Rect2(q + Vector2(-7, -12) * s, Vector2(14, 12) * s), Color(0.55, 0.35, 0.2))
				ci.draw_circle(q + Vector2(0, -12) * s, 7 * s, Color(0.9, 0.82, 0.65))
			if tier == 3:
				ci.draw_rect(Rect2(p + Vector2(-3, -48) * s, Vector2(6, 36) * s), Color(0.5, 0.3, 0.18))
				ci.draw_circle(p + Vector2(0, -44) * s, 5 * s, Color(0.85, 0.3, 0.2))
				ci.draw_circle(p + Vector2(0, -32) * s, 4 * s, Color(0.95, 0.85, 0.4))
		"nets":
			var w := 14 + 8 * (tier - 1)
			ci.draw_line(p + Vector2(-w, 0) * s, p + Vector2(-w, -22) * s, Color(0.4, 0.27, 0.15), 2.5 * s)
			ci.draw_line(p + Vector2(w, 0) * s, p + Vector2(w, -22) * s, Color(0.4, 0.27, 0.15), 2.5 * s)
			for i in 5:
				ci.draw_line(p + Vector2(-w, -20 + i * 4) * s, p + Vector2(w, -20 + i * 4) * s, Color(0.85, 0.8, 0.6, 0.6), 1.0)
			for i in int(w / 4):
				ci.draw_line(p + Vector2(-w + i * 8, -20) * s, p + Vector2(-w + i * 8, -4) * s, Color(0.85, 0.8, 0.6, 0.6), 1.0)
			if tier == 3:
				for i in 3:
					ci.draw_circle(p + Vector2(-8 + i * 8, 6) * s, 3 * s, Color(0.6, 0.7, 0.8))
		"blind":
			var r := 12 + 4 * (tier - 1)
			if tier == 3:
				for x in [-12, 12]:
					ci.draw_line(p + Vector2(x, 0) * s, p + Vector2(x, -20) * s, Color(0.4, 0.27, 0.15), 2.5 * s)
				mound(ci, p + Vector2(0, -20) * s, r * s, r * 0.6 * s, Color(0.35, 0.5, 0.25), false)
			else:
				mound(ci, p, r * s, r * 0.7 * s, Color(0.35, 0.5, 0.25), false)
		"baskets":
			var bs := [Vector2(0, 0), Vector2(-14, 5), Vector2(14, 5)]
			for i in mini(3, tier + 1):
				var q: Vector2 = p + bs[i] * s
				ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-8, -12) * s, q + Vector2(8, -12) * s, q + Vector2(6, 2) * s, q + Vector2(-6, 2) * s]), Color(0.72, 0.56, 0.32))
				for k in 3:
					ci.draw_line(q + Vector2(-7 + k * 0.5, -9 + k * 4) * s, q + Vector2(7 - k * 0.5, -9 + k * 4) * s, Color(0.5, 0.36, 0.18), 1.2 * s)
				ci.draw_line(q + Vector2(-8, -12) * s, q + Vector2(8, -12) * s, Color(0.45, 0.32, 0.16), 2.0 * s)
		"grinding":
			for i in tier:
				var q := p + Vector2(-12 + i * 24 if tier >= 2 else 0, 0) * s
				ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-13, 0) * s, q + Vector2(-9, -6) * s, q + Vector2(10, -6) * s, q + Vector2(13, 1) * s, q + Vector2(0, 4) * s]), Color(0.55, 0.53, 0.5))
				ci.draw_circle(q + Vector2(2, -8) * s, 4.5 * s, Color(0.65, 0.63, 0.6))
				for k in 4:
					ci.draw_circle(q + Vector2(-6 + k * 4, -4) * s, 1.2 * s, Color(0.95, 0.88, 0.6))
		# drying racks, storage pit, knapping site, ancestor stone, watchtower and palisade: fixed buildings that
		# wait for the village (decided 3 Dec); their drawings are kept for phase 2.
		"drying_racks":
			for i in mini(tier, 2):
				_rack(ci, p + Vector2(-14 + i * 28 if tier >= 2 else 0, 0) * s, s * 0.9)
			if tier == 3:
				ci.draw_rect(Rect2(p + Vector2(-10, -14) * s, Vector2(20, 14) * s), Color(0.5, 0.36, 0.22))
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-13, -14) * s, p + Vector2(13, -14) * s, p + Vector2(0, -26) * s]), Color(0.4, 0.3, 0.2))
				ci.draw_circle(p + Vector2(0, -32) * s, 4 * s, Color(0.7, 0.7, 0.7, 0.4))
		"storage_pit":
			for i in (2 if tier == 3 else 1):
				var q := p + Vector2(-10 + i * 20 if tier == 3 else 0, 0) * s
				ci.draw_circle(q, 10 * s, Color(0.25, 0.18, 0.1))
				ci.draw_arc(q, 10 * s, 0, TAU, 20, Color(0.55, 0.42, 0.3), 2.0)
				if tier >= 2:
					ci.draw_circle(q, 8 * s, Color(0.6, 0.45, 0.28))
			if tier == 3:
				ci.draw_rect(Rect2(p + Vector2(-4, -16) * s, Vector2(8, 10) * s), Color(0.75, 0.55, 0.4))
		"knapping":
			ci.draw_rect(Rect2(p + Vector2(-10, -8) * s, Vector2(20, 9) * s), Color(0.55, 0.53, 0.5))
			if tier >= 2:
				ci.draw_rect(Rect2(p + Vector2(10, -6) * s, Vector2(10, 7) * s), Color(0.5, 0.48, 0.45))
			for i in 6:
				ci.draw_circle(p + Vector2(-14 + i * 5, 6) * s, 1.5 * s, Color(0.8, 0.8, 0.85))
			if tier == 3:
				for x in [-16, 16]:
					ci.draw_line(p + Vector2(x, 2) * s, p + Vector2(x, -24) * s, Color(0.4, 0.27, 0.15), 2.5 * s)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-20, -22) * s, p + Vector2(20, -22) * s, p + Vector2(0, -34) * s]), Color(0.55, 0.45, 0.25))
		"ancestor_stone":
			var spots := [Vector2(0, 0), Vector2(-14, 4), Vector2(14, 4)]
			for i in tier:
				var q: Vector2 = p + spots[i] * s
				var hgt := 30.0 if i == 0 else 22.0
				ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-6, 0) * s, q + Vector2(-5, -hgt) * s, q + Vector2(0, -hgt - 4) * s, q + Vector2(5, -hgt) * s, q + Vector2(6, 0) * s]), Color(0.5, 0.5, 0.52))
				ci.draw_circle(q + Vector2(0, -hgt * 0.6) * s, 2.5 * s, Color(0.85, 0.3, 0.2, 0.8 + 0.2 * sin(t * 2.0 + i)))
		"watchtower":
			var hgt := 26.0 + 14.0 * (tier - 1)
			ci.draw_line(p + Vector2(-6, 0) * s, p + Vector2(-3, -hgt) * s, Color(0.4, 0.27, 0.15), 3.0 * s)
			ci.draw_line(p + Vector2(6, 0) * s, p + Vector2(3, -hgt) * s, Color(0.4, 0.27, 0.15), 3.0 * s)
			if tier >= 2:
				for k in 3:
					ci.draw_line(p + Vector2(-5, -8 - k * 10) * s, p + Vector2(5, -14 - k * 10) * s, Color(0.45, 0.3, 0.17), 1.5)
			ci.draw_rect(Rect2(p + Vector2(-9, -hgt - 3) * s, Vector2(18, 4) * s), Color(0.5, 0.35, 0.2))
			if tier == 3:
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-11, -hgt - 3) * s, p + Vector2(11, -hgt - 3) * s, p + Vector2(0, -hgt - 14) * s]), Color(0.6, 0.45, 0.25))
		"palisade":
			var rows := 2 if tier == 3 else 1
			var hgt := 16.0 if tier == 1 else 24.0
			for row in rows:
				for i in 7:
					var q := p + Vector2(-21 + i * 7 + row * 3, row * 6) * s
					if tier == 1:
						ci.draw_line(q, q + Vector2(sin(i * 2.3) * 2.0, -hgt) * s, Color(0.45, 0.4, 0.2), 2.0 * s)
					else:
						ci.draw_rect(Rect2(q + Vector2(-2.5, -hgt) * s, Vector2(5, hgt) * s), Color(0.5, 0.33, 0.18))
						ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-2.5, -hgt) * s, q + Vector2(2.5, -hgt) * s, q + Vector2(0, -hgt - 4) * s]), Color(0.55, 0.37, 0.2))
	for i in tier:
		ci.draw_circle(p + Vector2(-6 + i * 6, 14) * s, 1.8 * s, Color(1.0, 0.85, 0.4))


# ------------------------------------------------------------ wonders

## A wonder drawn at `p`. progress < 1 = under construction (scaffolding).
static func wonder(ci: CanvasItem, p: Vector2, id: String, s: float, t: float, progress: float) -> void:
	ci.draw_circle(p + Vector2(0, 4) * s, 26 * s, Color(1.0, 0.85, 0.4, 0.10 + 0.05 * sin(t * 2.0)))
	if progress < 1.0:
		# scaffolding and a heap of materials
		for x in [-14, 0, 14]:
			ci.draw_line(p + Vector2(x, 8) * s, p + Vector2(x, -22) * s, Color(0.5, 0.35, 0.2), 2.0 * s)
		ci.draw_line(p + Vector2(-16, -8) * s, p + Vector2(16, -8) * s, Color(0.5, 0.35, 0.2), 2.0 * s)
		ci.draw_line(p + Vector2(-16, -20) * s, p + Vector2(16, -20) * s, Color(0.5, 0.35, 0.2), 2.0 * s)
		var bar := Rect2(p + Vector2(-18, 12) * s, Vector2(36, 4) * s)
		ci.draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.7))
		ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), Color(1.0, 0.85, 0.35))
		return
	match id:
		"caves":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-22, 10) * s, p + Vector2(-14, -16) * s, p + Vector2(14, -18) * s, p + Vector2(22, 10) * s]), Color(0.55, 0.48, 0.42))
			ci.draw_circle(p + Vector2(0, 2) * s, 9 * s, Color(0.08, 0.05, 0.03))
			ci.draw_rect(Rect2(p + Vector2(-9, 2) * s, Vector2(18, 8) * s), Color(0.08, 0.05, 0.03))
			# a painted bison and hand prints
			ci.draw_circle(p + Vector2(-10, -8) * s, 3.5 * s, Color(0.85, 0.35, 0.2))
			ci.draw_circle(p + Vector2(-5, -9) * s, 2.5 * s, Color(0.85, 0.35, 0.2))
			ci.draw_circle(p + Vector2(11, -10) * s, 2.2 * s, Color(0.95, 0.75, 0.3))
			ci.draw_circle(p + Vector2(0, 4) * s, 5 * s * (0.8 + 0.2 * sin(t * 9.0)), Color(1.0, 0.6, 0.2, 0.5))
		"mammoth_house":
			var pts := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				pts.append(p + Vector2(cos(a) * 20, sin(a) * 18 + 8) * s)
			ci.draw_colored_polygon(pts, Color(0.55, 0.42, 0.3))
			for i in 7:
				var a := PI + PI * (i + 0.5) / 7.0
				var q := p + Vector2(cos(a) * 20, sin(a) * 18 + 8) * s
				ci.draw_arc(q, 4 * s, 0, PI, 6, Color(0.95, 0.92, 0.85), 2.0 * s)
			ci.draw_arc(p + Vector2(-8, -6) * s, 10 * s, PI * 1.1, PI * 1.9, 10, Color(0.97, 0.95, 0.88), 3.0 * s)
			ci.draw_arc(p + Vector2(8, -6) * s, 10 * s, PI * 1.1, PI * 1.9, 10, Color(0.97, 0.95, 0.88), 3.0 * s)
			ci.draw_rect(Rect2(p + Vector2(-4, 0) * s, Vector2(8, 8) * s), Color(0.15, 0.1, 0.06))
		"shigir":
			ci.draw_rect(Rect2(p + Vector2(-5, -34) * s, Vector2(10, 44) * s), Color(0.55, 0.38, 0.2))
			for k in 4:
				var y := -28 + k * 10
				ci.draw_line(p + Vector2(-5, y) * s, p + Vector2(5, y + 3) * s, Color(0.3, 0.18, 0.08), 1.5)
				ci.draw_line(p + Vector2(-5, y + 3) * s, p + Vector2(5, y) * s, Color(0.3, 0.18, 0.08), 1.5)
			ci.draw_circle(p + Vector2(0, -36) * s, 6 * s, Color(0.6, 0.42, 0.22))
			ci.draw_circle(p + Vector2(-2, -37) * s, 1.2 * s, Color(0.1, 0.05, 0.02))
			ci.draw_circle(p + Vector2(2, -37) * s, 1.2 * s, Color(0.1, 0.05, 0.02))
		"gobekli":
			for i in 6:
				var a := TAU * i / 6.0
				var q := p + Vector2(cos(a) * 18, sin(a) * 9 + 4) * s
				ci.draw_rect(Rect2(q + Vector2(-3, -16) * s, Vector2(6, 16) * s), Color(0.78, 0.72, 0.6))
				ci.draw_rect(Rect2(q + Vector2(-5, -18) * s, Vector2(10, 3) * s), Color(0.85, 0.8, 0.68))
			ci.draw_rect(Rect2(p + Vector2(-4, -26) * s, Vector2(8, 28) * s), Color(0.82, 0.76, 0.64))
			ci.draw_rect(Rect2(p + Vector2(-8, -29) * s, Vector2(16, 4) * s), Color(0.9, 0.85, 0.72))
			ci.draw_circle(p + Vector2(0, -16) * s, 2 * s, Color(0.55, 0.45, 0.35))
