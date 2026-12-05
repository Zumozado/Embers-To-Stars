class_name Tribe
extends RefCounted
## A people: the player or an AI rival. Shares one food store, growth and heritage across all its bands.

var tribe_name := ""
var civ := ""               # civilization id ("" for independent tribes)
var leader := 0             # index into the civ's leaders
var minor := false          # independent tribe
var relation := 0.0         # attitude toward the player, -100..100
var base_relation := 0.0
var specialty := "martial"  # independent tribes: what they teach
var trade_mat := "flint"    # independent tribes: what they trade
var home := Vector2i.ZERO   # independent tribes: their village
var met := false
var belief := ""
var wonders := []           # completed wonder ids
var wonder := {}            # wonder under construction: {id, pos, progress}
var wonder_workers := 0
var age := 0               # the age of the most advanced technology known (0 Paleolithic, 1 Neolithic ...)
var fame := 0
var stats := {"food": 0.0, "hunts": 0, "built": 0, "explored": 0}            # chosen early belief (root of the future religion)
var color := Color.WHITE
var is_ai := false
var bands: Array[Band] = []
var food := 15.0
var growth := 0.0
var income := 0.0
var last_income := 0.0
var founded := false
var founded_turn := -1
## AI play-style preference (multipliers on how attractive each action looks).
var bias := {"hunt": 1.0, "gather": 1.0, "herd": 1.0}
var materials := {"flint": 0, "bone": 0, "hide": 0, "wood": 0, "fiber": 0, "ochre": 0, "clay": 0}
var levels := {}            # heritage -> last announced level
var announced := {}         # upgrade id -> true once "available" was announced
var morale := 70.0
var famous := {}            # first famous person from The Elder's Choice
var dogs := false
var flags := {}             # event bookkeeping
## Main Camp state (the hearth band's camp)
var camp_structures := {}   # id -> workers
var camp_tiers := {}        # id -> tier (1-3)
var packed_tiers := {}      # tier of each packed portable structure
var src := {}               # food sources last turn, for the resource bar
var camp_turns := 0
var hunter_training := 0
## Knowledge: technology id -> meter 0..GameData.TECH_COST (gains are scaled by the technology's cost).
var tech := {}
## Where the points came from: technology id -> {source name -> points}.
var tech_src := {}
## Build queue in the Clan's camp, one item at a time: {id, tier (0 = new structure, 2-3 = upgrade), cost, work, done}.
var build_queue := []
var builders := 0           # people working on the build queue (taken from the land)
var next_group := 1         # id for the next group of units
var built_before := {}     # structures built at an earlier camp: rebuilt at half cost
var packed := []            # portable structure ids carried while on the move
var locked_land := []       # hexes of the camp's land the player locked: worked first (cleared when the camp moves)
var focus := "food"
var custom_workers := false
var heritage := {
	"martial": 0.0, "pastoral": 0.0, "agrarian": 0.0,
	"wayfinding": 0.0, "riverfolk": 0.0, "spiritual": 0.0, "craft": 0.0,
}


func _init(n: String, c: Color, ai: bool) -> void:
	tribe_name = n
	color = c
	is_ai = ai


func population() -> int:
	var p := 0
	for b in bands:
		p += b.population
	return p


func food_cap() -> float:
	var mult := 1.0
	if knows("foraging"):
		mult += 0.3
	if knows("fire"):
		mult += 0.25
	if lv("craft") >= 3:
		mult += 0.25
	if camp_structures.has("baskets"):
		mult += (0.5 if camp_structures["baskets"] > 0 else 0.25) * tier_mult("baskets")
	return (15.0 + population() * 4.0) * mult


## Food surplus needed for the next person: GROWTH_BASE + GROWTH_LINEAR × people + GROWTH_SQUARE × people².
## Small groups grow quickly, large ones need ever more food per new person. Tuned 28 nov so a
## camp on decent land goes from 2 to 10 people in about 40 turns (it was about 25).
const GROWTH_BASE := 8.0
const GROWTH_LINEAR := 2.4
const GROWTH_SQUARE := 0.3
func growth_needed() -> float:
	var p := float(population())
	return (GROWTH_BASE + p * GROWTH_LINEAR + p * p * GROWTH_SQUARE) * (0.8 if lv("agrarian") >= 4 else 1.0)


func heritage_total() -> float:
	var t := 0.0
	for k in heritage:
		t += heritage[k]
	return t


func top_heritage() -> String:
	var best := "martial"
	for k in heritage:
		if heritage[k] > heritage[best]:
			best = k
	return best


func lv(key: String) -> int:
	var n := 0
	for t in GameData.LEVELS:
		if heritage[key] >= t:
			n += 1
	return n


## A technology is learned when its meter is full.
func known_count() -> int:
	var n := 0
	for id in tech:
		if knows(id):
			n += 1
	return n


func knows(id: String) -> bool:
	return tech.get(id, 0.0) >= GameData.TECH_COST - 0.001


## How many of the Paleolithic technologies are learned (all six are needed to found the village).
func paleo_known() -> int:
	return GameData.PALEO_TECHS.filter(func(id): return knows(id)).size()


func hearth() -> Band:
	for b in bands:
		if b.hearth:
			return b
	return null


func tier(id: String) -> int:
	return camp_tiers.get(id, 1)


## Effects grow 50% per tier above 1.
func tier_mult(id: String) -> float:
	return 1.0 + 0.5 * (tier(id) - 1)


func slots(id: String) -> int:
	var base: int = GameData.STRUCTURES[id].slots
	return base + tier(id) - 1 if base > 0 else 0


func leader_id() -> String:
	if civ == "":
		return ""
	return GameData.CIVS[civ].leaders[leader].id


func attitude() -> String:
	if relation < -20.0:
		return "Hostile"
	if relation > 30.0:
		return "Friendly"
	return "Neutral"
