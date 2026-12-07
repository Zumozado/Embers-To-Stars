extends Node2D
## Shared state of the game scene: constants, variables and the small helpers everything uses (log, toasts,
## floating text, notices). Declarations at the bottom are filled in by the later files in the chain, so every
## part can call every other part.

## Nomad age, inspired by Humankind's Neolithic era and Civ movement:
## several bands with movement points, multi-turn routes, terrain costs, roaming animals,
## curiosities to collect, temporary camps, heritage, and establishing a permanent village.

const FOUND_POP := 10


const CITY_MIN_DIST := 4
const FOUND_CAMP_TURNS := 3   # turns the Clan must stay camped before founding the village
const OUTPOST_TURNS := 2        # turns a military unit needs to build an outpost on its hex
const OUTPOST_FORT_BONUS := 0.25  # extra defence (share of strength) for a unit fortified on its own outpost
const RAID_PROTECT_TURNS := 8   # after its camp is raided a people can't be raided for this many turns


const SITE_STAR_BASE := 7.7   # settlement site raw score shown as 0 stars (calibrated 4 Dec: 3★ ≈ top 25 %, 4★ top 10 %, 5★ top 3 %)


const SITE_STAR_STEP := 2.2   # raw score per extra star
const CAMP_STAR_BASE := 8.2   # the same for camp sites (_settle_rating kind "camp")
const CAMP_STAR_STEP := 1.6


const CAMP_MIN_DIST := 3  # camps may not share land: their 7-hex areas can't overlap


const VISION := 3


const RIVER_CROSSING := 2


const STACK_LIMIT := 3


const STEP_TIME := 0.2  # seconds per hex when walking


const HEAL_REST := 25.0


const HEAL_CAMP := 15.0


const HEAL_WALK := 5.0


## Supply (strategy doc strid-ledare.md): units far from the Clan or in enemy land fight a little worse.
const SUPPLY_RANGE := 5          # hexes from the Clan before the penalty starts


const SUPPLY_PER_HEX := 0.02     # -2 % attack and defence per hex beyond it


const SUPPLY_MAX := 0.10         # at most -10 % from distance


const SUPPLY_ENEMY := 0.05       # -5 % more in another tribe's land (and half healing)


# Land regrowth per turn, as a share of the hex's maximum (tuned 5 Dec: game is rich but slow to come back,
# plants poorer but steadier; a good camp of ~10 people runs short after about 15-25 turns).
# One kind of food on the land (decided 7 Dec): the camp gathers it; game comes only from Hunters on the map.
# Whether food counts as hunting, fishing or gathering only matters for heritage (a resource's "herit").
const REGEN_FOOD := 0.05     # seasons removed 7 Dec: the yearly average
const REGEN_RIVER := 1.3
const RIVER_FOOD := 2           # river hexes hold this much more food
const FOOD_MULT := 1.5          # food a worker gets per unit taken from the land
const BLIND_HUNT := 0.15        # Hunting Blind: hunt success for hunters within 2 hexes of the camp
const LAND_RADIUS := 2           # a camp's or village's land, for own/enemy land
# Borders and influence (decided 4 Dec, overview/borders-and-influence.md). Numbers to tune.
const INFLUENCE_BASE := 2.0      # influence a settlement makes each turn
const INFLUENCE_PER_POP := 0.2   # ... plus this per population point
const INFLUENCE_WONDER := 1.0    # ... plus this per natural wonder inside its border and per wonder its people built
const BORDER_COST_BASE := 8.0    # influence for the first hex beyond the base radius
const BORDER_COST_STEP := 4.0    # each further hex costs this much more
const BORDER_MAX_RADIUS := 6     # borders grow until they meet another border, but no further than this from the settlement
const PRESSURE_FADE := 3.0       # influence pressure halves every this many hexes
const PRESSURE_REACH := 9        # and reaches no further
const PRESSURE_LEVELS := [1.0, 2.5, 5.0]  # pressure for weak / notable / strong
const PRESSURE_NAMES := ["none", "weak", "notable", "strong"]
const WAR_WEARINESS := [0.0, 3.0, 6.0, 10.0]  # morale lost by a people that attacks someone whose influence it is under
const MINOR_JOIN_TURNS := 10     # turns an independent tribe must stay under strong pressure before it joins


const ADJACENT_BONUS := 0.10     # +10 % per own stack next to a fight, -10 % per enemy stack


const ACTIONS := [
	["camp", "Make Camp [C]", "Choose where to camp: hover a hex to see its land, food and what it teaches, then click it. Another hex: the Clan walks there first and camps on arrival. C again camps where the Clan stands; right-click or Esc cancels. The camp works the land every turn, the land teaches the people, and the Clan unpacks its equipment."],
	["break", "Break Camp [B]", "Pack up and move on. All equipment travels along; a camp with a lot of gear takes a turn to pack (none with a Travois)."],
	["tame", "Tame [Y]", "Tame an adjacent group of Wild Horses or Wild Goats. Builds Pastoral."],
	["rest", "Rest [R]", "The Clan stays put and tends its wounded: +%d health." % HEAL_REST],
	["fortify", "Fortify [R]", "Dig in until given another order: +25 %% defence after 1 turn, +50 %% after 2, and heals +%d health a turn. A fortified unit doesn't ask for orders." % HEAL_REST],
	["heal", "Fortify until healed [Shift+R]", "Fortify and wake up by itself at full health."],
	["explore", "Auto explore [E]", "Walk towards unexplored land every turn by itself. Stops when an enemy or wolves come into sight, when it is wounded below 50 %, or when it finds something (a place, a natural wonder, a curiosity, a resource)."],
	["skip", "Wait [Z]", "This band does nothing this turn."],
	["outpost", "Build Outpost [U]", "Claim this hex and the land around it: the unit works %d turns here. Outposts cost nothing and there is no limit; other peoples can't camp on claimed land. An outpost needs no guard, but an enemy unit that walks into an empty one destroys it; a unit fortified on its own outpost gets +25%% defence." % OUTPOST_TURNS],
	["group", "Group [G]", "Join the units on this hex into one group: it moves and takes orders as one unit (it walks at the pace of its slowest unit and fights with their combined strength) until it is split."],
	["ungroup", "Split group [Shift+G]", "Every unit in the group goes on its own again."],
	["takeout", "Take out", "Take the selected unit (the card you clicked) out of its group; the rest stays together."],
	["disband", "Disband", "Dissolve this unit. Its people go back to the Clan."],
	["scout", "Upgrade to Scout [V]", "Neolithic (Trailcraft): upgrade a Hunter at the Clan's camp (3 hide, 1 turn). +2 movement, +2 vision, avoids wolves. Keeps its level."],
	["warrior", "Upgrade to Warrior [N]", "Neolithic (Warbands): upgrade a Hunter at the Clan's camp (5 flint + 2 hide, 1 turn). Double strength. Keeps its level."],
	["found", "Found Settlement [F]", "The Clan settles for good: your camp becomes a permanent village and the nomad age ends. Shows the best settlement sites on the visible map with their food, production, science, faith, defence, fresh water and harbour; click one and the Clan walks there and camps. Needs all six Paleolithic technologies, %d people and %d turns in camp on the spot." % [FOUND_POP, FOUND_CAMP_TURNS]],
	["abilities", "Skills", "The War Chief's skill tree: what it has learned and what it can learn at its next level."],
	["end", "End Turn [Space]", "Only possible when every band has its orders. Until then this jumps to the next band waiting for orders."],
]


var tiles: Dictionary = {}


var cfg: Dictionary = {}


var diff: Dictionary = {}


var map_w := 42


var map_h := 28


var minors: Array[Tribe] = []


var diplo_open := false


var timeline: Array = []          # {turn, text, cat}


var achieved: Dictionary = {}     # unlocked in this game


var achieved_ever: Dictionary = {}


var tl_layer: CanvasLayer


var tl_view: Control


var tl_list: RichTextLabel


var tl_ach: VBoxContainer


var tl_open := false


var summary_layer: CanvasLayer


var historic_queue: Array = []


var wonder_sites: Dictionary = {}   # wonder id -> {pos, owner}


var stars_box: VBoxContainer


var log_lines: Array = []


var menu_layer: CanvasLayer


var menu_open := false


var drawer: PanelContainer


var drawer_open := false


var unit_panel: PanelContainer


var unit_portrait: Control


var action_row: HBoxContainer


var end_btn: Button
var turn_box: PanelContainer      # the turn counter above the End Turn button
var turn_num_label: Label
var turn_year_label: Label


var notif_box: VBoxContainer


var notifs: Array = []


var hover_time := 0.0


var lens := ""


var lens_cache: Dictionary = {}


const ESCORT_POS := Vector2(-19, -2)        # escort figures beside the Clan on the move (hex units, SIZE 40)


const ESCORT_POS_CAMP := Vector2(-24, 6)    # beside the tents


const ESCORT_CLAN_SHIFT := Vector2(8, 0)    # the Clan moves this far right when it has an escort (band scale)


var drawer_title: Label        # heading of the Civilization panel: the people's name


var lens_btn: Button            # "Lenses" button on top of the minimap (Civ 6 style)


var lens_panel: PanelContainer  # the list of lenses that opens above the minimap


var lens_checks: Dictionary = {}  # lens id (or "food") -> its button in the list


var mats_open := false


var mats_btn: Button


var popup_layer: CanvasLayer


var popup_kind := ""


var tip_panel: PanelContainer


var tip_label: RichTextLabel


var tip_id := ""


var water_fx: Node2D


var fog_fx: Node2D


var fog_tex: GradientTexture2D






var river_pts: Array = []


var coast_fx: Node2D


var land_img: Image


var vis_img: Image


var icons_fx: Node2D             # yields, resources and materials: above the coast layer so beaches never cover them


var river_fx: Node2D             # river mouths, drawn above the coast layer


var ground_fx: Node2D            # the land as one blended surface (shaders/ground.gdshader), drawn behind the map


var ground_ok := false           # true when every land terrain has a ground texture


var ground_layers: Dictionary = {}  # land terrain -> layer in the ground texture array


var cell_img: Image


var cell_tex: ImageTexture


var vis_tex: ImageTexture


var coast_origin := Vector2i.ZERO


var river_chains: Array = []


var river_chains_for := -1


var decor_order: Array = []


var historic_busy := false


var ui_top: CanvasLayer


var tribes: Array[Tribe] = []


var player: Tribe


var selected: Band


var animals: Array = []  # {"kind": String, "pos": Vector2i}


var cities: Array = []


var cheat_see_all := false  # cheat console "map": the whole map is visible


var turn := 1


var hover := Vector2i(-9999, -9999)


var rng := RandomNumberGenerator.new()


var game_over := false


var visible_tiles: Dictionary = {}


var reach: Dictionary = {}


var preview: Array[Vector2i] = []
var camp_pick := false      # Make Camp pressed: the player picks the camp's hex (Humankind style)
var camp_sugs: Array = []   # suggested sites while picking (_settle_rating dictionaries, best first)
var pick_band: Band = null  # the Clan the site picker is for
var pick_kind := "camp"     # what the picker is choosing: "camp" (Make Camp) or "settlement" (Found Settlement)
var pick_ratings := {}      # hex -> rating for every valid hex while picking (map tint, hover)
var sug_panel: PanelContainer
var sug_box: VBoxContainer


var river_edges: Dictionary = {}   # edge key -> true


var river_segments: Array = []      # [Vector2 a, Vector2 b, Vector2i hexA, Vector2i hexB]


var map_rect := Rect2()


var minimap: Control


var drag_button := 0


var drag_start := Vector2.ZERO


var dragging := false


var event_open := false


var next_event_turn := 5


var toast_box: VBoxContainer


var tabs: TabContainer


var heritage_rows: Dictionary = {}


var camp_box: VBoxContainer


var crafts_box: VBoxContainer


var hex_panel: PanelContainer


var multi: Array = []             # units selected together (stack bar)


var stack_bar: PanelContainer
var stack_side: VBoxContainer   # buttons on the right of the stack bar


var stack_cards: HBoxContainer


var cv_flash: Dictionary = {}     # structure id -> seconds of upgrade sparkle left


var camp_open := false


var camp_layer: CanvasLayer


var camp_view: Control          # the open map area of the camp screen (takes the clicks on the camp's hexes)


var camp_built: HBoxContainer   # the strip of built equipment along the bottom of the camp screen


var camp_banner: Label


var camp_cam_saved := {}        # camera position and zoom to return to when the camp screen closes


var camp_yields := true         # Y on the camp screen: show what each of the camp's hexes gives


var ui_layer: CanvasLayer       # the map interface; hidden while the camp screen is open


var camp_left: VBoxContainer


var camp_right: VBoxContainer


var res_bar: HBoxContainer


var res_items: Dictionary = {}


var res_last: Dictionary = {}


var effects: Array = []   # short-lived visual effects (spears, dust, floating text)


var poi_list: Array[Vector2i] = []


var curio_list: Array[Vector2i] = []


var camera: Camera2D


var camera_target := Vector2.ZERO


var overlay: Node2D


var font: Font


var status_label: RichTextLabel


var band_label: RichTextLabel


var tile_label: RichTextLabel


var log_label: RichTextLabel


var heritage_bars: Dictionary = {}


var buttons: Dictionary = {}


func _float_text(at: Vector2, text: String, col: Color, delay: float = 0.0) -> void:
	effects.append({"type": "text", "t": -delay, "dur": 1.6, "at": at, "text": text, "col": col})


## Meat has to reach the people: a hunt more than HUNT_HOME_RANGE hexes from the Clan (camped or on
## the move) brings home HUNT_LOSS_PER_HEX less food for each hex further, down to HUNT_MIN_SHARE.
## Bone, hide, experience and Martial heritage are not affected. So hunting pays best near the
## Clan, while units far out exploring still hunt, but mostly for experience and materials.
const HUNT_HOME_RANGE := 2


const HUNT_LOSS_PER_HEX := 0.1


const HUNT_MIN_SHARE := 0.25


## [text, met] for each thing a structure needs before it can be built.
const HUNTER_COST := {"wood": 3}


const HUNTER_TURNS := 2


# ---------------------------------------------------------------- build queue
## Work a structure takes: the sum of its materials (at least BUILD_MIN). Each turn the camp
## puts BUILD_BASE work into the first item, plus BUILD_PER_BUILDER for each builder.
const BUILD_BASE := 1.0


const BUILD_PER_BUILDER := 1.0


const BUILD_MIN := 3.0


const MAX_BUILDERS := 3


## Riverfolk (the water heritage, later Seafaring) grows from a camp by water, its fishers and
## the fish and shellfish in its area. Events add more.
const RIVERFOLK_CAMP := 0.3        # a turn for a camp by water


const RIVERFOLK_FISHER := 0.5      # a turn for each fisher in the Fishing Nets


const RIVERFOLK_FISH_RES := 0.6    # a turn for each known Salmon Run or Shellfish Beds in the camp's area


# ---------------------------------------------------------------- toasts

func _toast(text: String) -> void:
	if toast_box == null:
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_box.add_child(l)
	while toast_box.get_child_count() > 4:
		var old := toast_box.get_child(0)
		if old.has_meta("tw"):
			(old.get_meta("tw") as Tween).kill()
		toast_box.remove_child(old)
		old.queue_free()
	var tw := create_tween()
	l.set_meta("tw", tw)
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)


## A big on-screen banner for a historic moment. Several queue up and show one after another.
func _historic(title: String, detail: String) -> void:
	historic_queue.append([title, detail, turn])
	while historic_queue.size() > 3:
		historic_queue.pop_front()  # everything is still on the timeline
	if not historic_busy:
		_next_historic()


# ================================================================ timeline and achievements

func _milestone(text: String, cat: String) -> void:
	timeline.append({"turn": turn, "text": text, "cat": cat})
	var cols := {"achievement": Color(1.0, 0.85, 0.35), "wonder": Color(0.85, 0.6, 1.0), "event": Color(0.55, 0.8, 1.0), "war": Color(0.95, 0.4, 0.35)}
	var glyphs := {"achievement": "A", "wonder": "W", "event": "E", "war": "!"}
	_notify(text, cols.get(cat, Color(0.85, 0.8, 0.65)), selected.pos if selected and cat in ["camp", "city"] else Vector2i(-9999, -9999), glyphs.get(cat, "i"))


func _unlock(id: String) -> void:
	if achieved.has(id) or not GameData.ACHIEVEMENTS.has(id):
		return
	achieved[id] = true
	var a: Dictionary = GameData.ACHIEVEMENTS[id]
	var new := not achieved_ever.has(id)
	if new:
		achieved_ever[id] = true
		Achievements.save_unlock(id, "%s, %s" % [GameData.CIVS[player.civ].name, GameData.year_text(turn)])
	_milestone("Achievement: %s" % a.name, "achievement")
	_historic(a.name, a.desc)
	_log("[color=#fe6][b]Achievement%s: %s[/b] — %s[/color]" % [" unlocked" if new else "", a.name, a.desc])
	_toast("Achievement: %s%s" % [a.name, "  (new!)" if new else ""])


## A clickable icon on the right edge. Clicking jumps to the place it is about.
## A news item on the right edge: what happened, in one line. Clicking jumps to the place it is about.
func _notify(text: String, col: Color, pos := Vector2i(-9999, -9999), glyph := "!") -> void:
	if notif_box == null:
		return
	var cats := {"A": "ACHIEVEMENT", "W": "WONDER", "E": "EVENT", "!": "ALERT", "i": "NEWS"}
	var item := PanelContainer.new()
	item.custom_minimum_size = Vector2(290, 0)
	item.mouse_filter = Control.MOUSE_FILTER_STOP
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.tooltip_text = text + ("\n\nClick to go there." if tiles.has(pos) else "\n\nClick to dismiss.")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.085, 0.07, 0.92)
	sb.border_color = col
	sb.border_width_left = 5
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 6
	item.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_child(vb)
	var head := Label.new()
	head.text = "%s · %s" % [cats.get(glyph, "NEWS"), GameData.year_text(turn)]
	head.set_meta("plain_font", true)
	head.add_theme_font_size_override("font_size", 10)
	head.add_theme_color_override("font_color", col)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(265, 0)
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color(0.93, 0.9, 0.84))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(body)
	var entry := {"btn": item, "turn": turn}
	item.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if tiles.has(pos):
				_focus(pos)
			notifs.erase(entry)
			item.queue_free())
	notif_box.add_child(item)
	notif_box.move_child(item, 0)  # newest on top
	notifs.append(entry)
	while notifs.size() > 5:
		var old: Dictionary = notifs.pop_front()
		old.btn.queue_free()


# ---------------------------------------------------------------- visual effects



## Terrain colour and land/water per hex, packed in a small texture the coast shader reads.
## Water depth, as in Civ: water next to land is coast (shallow); water with no land
## within 1 hex is deep ocean; small enclosed waters (lakes) are always shallow.
## Stored per hex as "deep" and "lake", so later boats can check what they may cross.
const LAKE_MAX := 12


var _avg_cache := {}


## Width factor of a river at point j: thin at the source, full downstream, and flaring
## out like a trumpet over the last stretch before the sea (an estuary).
const MOUTH_FLARE := 1.9  # extra width at the shore (1.9 = almost three times as wide)


const ESTUARY_LEN := 2.2  # how far inland (in hexes) the river starts to widen and its banks turn to sand


## Rivers wander: the smoothed edge path is resampled finely and pushed sideways by two
## layers of noise (long, lazy bends and short wiggles), so the river no longer swings
## evenly from hex corner to hex corner. The ends stay put, so junctions and mouths meet.
const MEANDER := 0.3          # how far the river strays from the hex edges (share of a hex)


## One painted mountain per mountain hex (art/sprites/mountain*.png), a little larger than the
## hex so neighbouring mountains grow together into ranges. Snowy ones next to tundra, dry
## ones next to desert, otherwise temperate; the variant is fixed per hex. False if missing.
const MOUNTAIN_SIZE := 2.5  # width of the picture in hex sizes (a hex is about 1.73 wide)


## One painted group of low hills per hills hex (art/sprites/hills*.png), a little larger than
## the hex so neighbouring hills roll into each other. Cold ones (hills_cold0-2) next to tundra,
## dry ones (hills_dry0-2) next to desert, otherwise temperate (hills0-5). False if missing.
const HILLS_SIZE := 2.2  # width of the picture in hex sizes


## One painted patch of forest per forest hex (art/sprites/), larger than the hex so forests
## grow together. Which kind depends on how far the hex is from the middle of the map (the
## equator; tundra is at the top and bottom): taiga0-2 near the cold edges or next to tundra,
## jungle0-5 in the warm belt around the middle, forest0-2 (broadleaf and mixed) in between.
## The belts are wavy, not straight lines. Looks only: jungle has the same rules as forest.
const FOREST_SIZE := 2.25  # width of the picture in hex sizes


const JUNGLE_BELT := 0.3   # half-width of the jungle belt, as a share of half the map height


const TAIGA_FROM := 0.62   # taiga beyond this share of half the map height from the middle


var _river_tex_cache: Texture2D = null


var _river_tex_from: Texture2D = null


var _river_ci: CanvasItem = null  # where river strips are drawn (null = the map itself)


# ---------------------------------------------------------------- tips

const TIPS := [
	["move", "[b]Moving[/b]\nClick a hex to walk there. Rough terrain costs more movement, and the numbers on a route show which turn you arrive. Drag the map or use WASD to look around."],
	["endturn", "[b]Ending the turn[/b]\nThe big button at the bottom right ends the turn. While a unit still needs orders, it jumps to that unit instead."],
	["camp", "[b]Make camp[/b]\nPress [b]C[/b] with your Clan and click where to camp (the Clan walks there first). A camp gathers food every turn, and only a camp lets your tribe grow."],
	["campscreen", "[b]Your Clan's camp[/b]\nPress [b]Enter[/b] or click the camp to open its screen: place workers, build and upgrade equipment."],
	["drawer", "[b]Civilization panel[/b]\nPress [b]T[/b] for heritage, camp details, knowledge and the chronicle. The icons on the right edge are news: click one to go there."],
	["lenses", "[b]Lenses[/b]\nThe Lenses button on top of the minimap (bottom left, or M) colours the map and the minimap: good city sites, diplomacy, or how many turns it takes to walk somewhere. F1 opens the help."],
	["split", "[b]More units[/b]\nTrain new Hunters on the camp screen: one person from the Clan becomes a Hunter. Up to 3 units share a hex beside the Clan and move together; pick them on the cards above the unit panel."],
]


const LENSES := [["", "No lens", "Plain map."],
	["site", "Settlement sites", "How good each hex is for a settlement, rated over its 19 hexes (green is best, the five best are outlined)."],
	["diplomacy", "Diplomacy", "Who is around you; independent tribes coloured by attitude."],
	["movement", "Movement", "On which turn the selected unit can reach each hex."],
	["knowledge", "Knowledge", "What the land teaches: each hex coloured by the branch of knowledge it gives a camp nearby (the hovered hex shows a camp's land and what it would teach)."]]


func _log(text: String) -> void:
	var line := "[color=#888]%s[/color] %s" % [GameData.year_text(turn), text]
	log_lines.append(line)
	if log_lines.size() > 400:
		log_lines.pop_front()
	if log_label:
		log_label.append_text(line + "\n")


# ================================================================ declarations
## Functions defined in the later files of the chain (they override these). Declared here so that every
## part can call every other part; the real code is in the file named by the section it belongs to.

@warning_ignore("unused_parameter")
func _fighters(b: Band) -> Array:
	return []


@warning_ignore("unused_parameter")
func _leader_alone(b: Band) -> bool:
	return false


@warning_ignore("unused_parameter")
func _supply_mult(b: Band) -> float:
	return 0.0


@warning_ignore("unused_parameter")
func _combat_mult(b: Band, attacking: bool, vs_tribe: bool) -> float:
	return 0.0


@warning_ignore("unused_parameter")
func _wound_stack(b: Band, dmg: float, kind: String, success: bool, r: RandomNumberGenerator) -> int:
	return 0


@warning_ignore("unused_parameter")
func _gain_xp_stack(b: Band, amount: float) -> void:
	pass


@warning_ignore("unused_parameter")
func _kill_leader(l: Band, why: String) -> void:
	pass


@warning_ignore("unused_parameter")
func _tech_gain_map(t: Tribe, gains: Dictionary, source: String, at := Vector2i(-9999, -9999), mult := 1.0) -> void:
	pass


@warning_ignore("unused_parameter")
func _seen(h: Vector2i) -> bool:
	return false


@warning_ignore("unused_parameter")
func _walk_animal(a: Dictionary, from: Vector2i, to: Vector2i) -> void:
	pass


@warning_ignore("unused_parameter")
func _roll_damage(b: Band, kind: String, success: bool, r: RandomNumberGenerator) -> float:
	return 0.0


@warning_ignore("unused_parameter")
func _carry_share(t: Tribe, at: Vector2i) -> float:
	return 0.0


@warning_ignore("unused_parameter")
func _auto_assign(t: Tribe) -> void:
	pass


@warning_ignore("unused_parameter")
func _defense(b: Band) -> float:
	return 0.0


@warning_ignore("unused_parameter")
func _ai_turn(t: Tribe) -> void:
	pass


@warning_ignore("unused_parameter")
func _screen_to_world(p: Vector2) -> Vector2:
	return Vector2()


@warning_ignore("unused_parameter")
func _center_on(world: Vector2, instant: bool) -> void:
	pass


@warning_ignore("unused_parameter")
func _focus(h: Vector2i) -> void:
	pass


@warning_ignore("unused_parameter")
func _action_tip(id: String) -> String:
	return ""


@warning_ignore("unused_parameter")
func _band_done(b: Band) -> bool:
	return false


@warning_ignore("unused_parameter")
func _waiting_bands() -> Array[Band]:
	return []


@warning_ignore("unused_parameter")
func _advance_group(group: Array) -> void:
	pass


@warning_ignore("unused_parameter")
func _update_preview() -> void:
	pass


@warning_ignore("unused_parameter")
func _arrive_camp(b: Band) -> void:
	pass


func _zoom_at(_factor: float) -> void:
	pass


func _update_tile_info() -> void:
	pass


func _show_camp_suggestions() -> void:
	pass


func _hide_camp_suggestions() -> void:
	pass


@warning_ignore("unused_parameter")
func _on_action(id: String) -> void:
	pass


@warning_ignore("unused_parameter")
func _train_block(b: Band, kind: String) -> String:
	return ""


@warning_ignore("unused_parameter")
func _maybe_event() -> void:
	pass


@warning_ignore("unused_parameter")
func _show_event(ev: Dictionary) -> void:
	pass


@warning_ignore("unused_parameter")
func _save_game(path: String) -> bool:
	return false


@warning_ignore("unused_parameter")
func _toggle_menu() -> void:
	pass


@warning_ignore("unused_parameter")
@warning_ignore("unused_parameter")
func _wonder_progress(t: Tribe) -> void:
	pass


@warning_ignore("unused_parameter")
func _ai_wonders(t: Tribe) -> void:
	pass


@warning_ignore("unused_parameter")
@warning_ignore("unused_parameter")
func _xp_table(b: Band) -> Array:
	return []


@warning_ignore("unused_parameter")
func _gain_xp(b: Band, amount: float) -> void:
	pass


@warning_ignore("unused_parameter")
func _next_historic() -> void:
	pass


@warning_ignore("unused_parameter")
func _minor_turn(t: Tribe) -> void:
	pass


@warning_ignore("unused_parameter")
func _splinter(t: Tribe) -> void:
	pass


@warning_ignore("unused_parameter")
func _camp_target(t: Tribe) -> Band:
	return null


@warning_ignore("unused_parameter")
func _ask_raid(t: Tribe) -> void:
	pass


@warning_ignore("unused_parameter")
func _turn_summary(before: Dictionary) -> void:
	pass


@warning_ignore("unused_parameter")
func _make_theme() -> Theme:
	return null


@warning_ignore("unused_parameter")
func _right_inset() -> float:
	return 0.0


@warning_ignore("unused_parameter")
func _expire_notifs() -> void:
	pass


@warning_ignore("unused_parameter")
func _refresh() -> void:
	pass


@warning_ignore("unused_parameter")
func _morale_tier(t: Tribe) -> int:
	return 0


@warning_ignore("unused_parameter")
func _clear(box: Control) -> void:
	pass


@warning_ignore("unused_parameter")
func _small_label(text: String, size: int = 13, col: Color = Color(0.92, 0.87, 0.78)) -> Label:
	return null


@warning_ignore("unused_parameter")
func _cost_text(cost: Dictionary) -> String:
	return ""


@warning_ignore("unused_parameter")
func _compute_visible() -> void:
	pass


@warning_ignore("unused_parameter")
func _show_age_popup(_idx: int, _then: Callable = Callable()) -> void:
	pass


@warning_ignore("unused_parameter")
func _show_founding_summary() -> void:
	pass


@warning_ignore("unused_parameter")
func _outline(ci: CanvasItem, h: Vector2i, col: Color, width: float) -> void:
	pass
