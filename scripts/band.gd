class_name Band
extends RefCounted
## One moving group of people on the map. A tribe can have several bands.

const BASE_MP := 4

var tribe  # Tribe that owns this band
var pos := Vector2i.ZERO
var population := 3
var herds := 0
var camped := false
var acted := false
## Player chose "Wait" for this band this turn.
var skipped := false
## Chose to rest this turn (heals most).
var resting := false
# Standing orders (Civ style), kept from turn to turn until the unit gets another order:
var fortified := false      # dug in: more defence, heals as when resting; never asks for orders
var fortify_turns := 0      # whole turns fortified (defence +25 % after 1, +50 % after 2)
var heal_until := false     # "Fortify until healed": wakes up by itself at full health
var exploring := false      # auto explore: walks towards unexplored land every turn
var explore_ignore: Array[String] = []  # dangers already in sight when ordered to explore: only new ones stop it
## Units grouped together (0 = on its own). A group moves and takes orders as one unit until it is split.
var group := 0
## 0-100. Below 30 the band starts losing people. Weak bands fight worse.
var health := 100.0
## The hearth band carries the Main Camp (the seed of the first city).
var hearth := false
## "band", "scout" or "warrior"
var kind := "band"
var training := 0           # turns left of retraining
var outpost_turns := 0      # turns left building an outpost on its hex (busy, can't move)
var camp_at := Vector2i(-9999, -9999)  # the Clan walks here and makes camp on arrival (Make Camp on another hex)
var training_to := ""
## Last camp work split, for display: hunters, gatherers, herders, unemployed, land slots
var roles := {}
var packing := 0           # turns left packing up the Main Camp
## Experience: 3 levels (stars), each a small bonus. Leaders: 6 levels, a skill chosen at each (perks).
var xp := 0.0
var level := 0
## Leader skills (ids in GameData.LEADER_SKILLS). Other units have none.
var perks: Array[String] = []
var pending_perks := 0
## Turns left without supply penalty (Leader skill Live off the Land, after a raid).
var supply_free := 0
## Visual position and queued waypoints for smooth hex-to-hex walking.
var vis := Vector2.ZERO
var vq: Array[Vector2] = []
## Facing on the map for rendered figures: 0 E, 1 SE, 2 SW, 3 W, 4 NW, 5 NE.
var facing := 1
## One-shot animation ("attack", "death") and the time it starts (seconds, like Time.get_ticks_msec() / 1000).
var anim := ""
var anim_t := 0.0
var mp := BASE_MP
## Queued route (excluding the current hex). Continues automatically on later turns.
var path: Array[Vector2i] = []


func _init(t, p: Vector2i, pop: int) -> void:
	tribe = t
	pos = p
	population = pop
	vis = Hex.to_pixel(p)


func max_mp() -> int:
	var m := BASE_MP
	if herds > 6 and tribe.lv("pastoral") < 2 and tribe.civ != "mongols":
		m -= 1  # large herds slow the band down
	if tribe.lv("wayfinding") >= 2:
		m += 1
	if tribe.knows("hide_working"):
		m += 1
	if tribe.leader_id() == "leif":
		m += 1
	if kind == "scout":
		m += 2
	if _swift_leader_here():
		m += 1  # Leader skill Swift: +1 movement for its stack
	if tribe.flags.get("herd_mp", 0) > 0:
		m += 1
	if hearth and tribe.packed.size() >= 2 and not tribe.packed.has("travois"):
		m -= 1  # carrying packed camp structures
	return maxi(1, m)


## A Leader with the Swift skill stands on this hex (it leads the stack here, itself included).
func _swift_leader_here() -> bool:
	for u in tribe.bands:
		if u.kind == "leader" and u.pos == pos and u.perks.has("swift"):
			return true
	return false
