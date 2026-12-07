class_name GameData
extends RefCounted
## All tunable game data lives here so balancing never touches game logic.
## (Later this moves to JSON / Resource files.)

const TERRAIN := {
	"water": {"name": "Water", "color": Color(0.05, 0.27, 0.33), "passable": false, "food": 0, "cost": 1},
	"mountain": {"name": "Mountains", "color": Color(0.45, 0.42, 0.40), "passable": false, "food": 0, "cost": 1},
	"grassland": {"name": "Grassland", "color": Color(0.45, 0.68, 0.30), "passable": true, "food": 8, "cost": 1},
	"plains": {"name": "Plains", "color": Color(0.72, 0.70, 0.38), "passable": true, "food": 5, "cost": 1},
	"forest": {"name": "Forest", "color": Color(0.20, 0.45, 0.22), "passable": true, "food": 6, "cost": 2},
	"hills": {"name": "Hills", "color": Color(0.55, 0.50, 0.32), "passable": true, "food": 3, "cost": 3},
	"desert": {"name": "Desert", "color": Color(0.86, 0.78, 0.52), "passable": true, "food": 1, "cost": 2},
	"tundra": {"name": "Tundra", "color": Color(0.68, 0.72, 0.70), "passable": true, "food": 3, "cost": 1},
}

## Points of interest. One-time bonus goes to the first band that comes within 1 hex.
## camp_* = ongoing bonus per turn while camped next to it.
const POI := {
	"grove": {"name": "Sacred Grove", "symbol": "S", "color": Color(0.6, 1.0, 0.6), "terrains": ["forest", "grassland"], "count": 3,
		"heritage": "spiritual", "amount": 10.0, "camp_heritage": "spiritual", "camp_amount": 1.0,
		"desc": "+10 Spiritual when found. +1 Spiritual per turn while camped nearby."},
	"cave": {"name": "Painted Cave", "symbol": "C", "color": Color(0.95, 0.6, 0.4), "terrains": ["hills"], "count": 2,
		"heritage": "spiritual", "amount": 8.0, "camp_heritage": "craft", "camp_amount": 0.5,
		"desc": "+8 Spiritual when found. +0.5 Craft per turn while camped nearby."},
	"quarry": {"name": "Flint Quarry", "symbol": "Q", "color": Color(0.8, 0.8, 0.85), "terrains": ["hills", "desert", "plains"], "count": 3,
		"heritage": "craft", "amount": 8.0, "camp_heritage": "craft", "camp_amount": 1.5,
		"desc": "+8 Craft when found. +1.5 Craft per turn while camped nearby."},
	"spring": {"name": "Mineral Spring", "symbol": "~", "color": Color(0.5, 0.9, 1.0), "terrains": ["grassland", "hills", "forest"], "count": 3,
		"pop": 1, "heritage": "spiritual", "amount": 3.0,
		"desc": "+1 Population and +3 Spiritual when found."},
	"grain": {"name": "Wild Grain Fields", "symbol": "*", "color": Color(1.0, 0.9, 0.3), "terrains": ["grassland", "plains"], "count": 3,
		"food_add": 4, "heritage": "agrarian", "amount": 6.0,
		"desc": "Lots of edible plants on this hex. +6 Agrarian when found."},
}

## Natural wonders: one of each per map. A village whose lands (2 hexes) hold one keeps its bonus.
const NATURAL_WONDERS := {
	"great_falls": {"name": "Great Waterfall", "symbol": "W", "color": Color(0.55, 0.85, 1.0), "terrains": ["hills", "forest", "grassland"], "river": true,
		"heritage": "spiritual", "amount": 12.0, "camp_heritage": "spiritual", "camp_amount": 1.5,
		"desc": "+12 Spiritual when found. +1.5 Spiritual per turn while camped nearby. Village: +3 food and +2 faith."},
	"hot_springs": {"name": "Hot Springs", "symbol": "H", "color": Color(1.0, 0.75, 0.55), "terrains": ["tundra", "hills"],
		"pop": 1, "heritage": "agrarian", "amount": 8.0, "camp_heritage": "agrarian", "camp_amount": 1.0,
		"desc": "+1 Population and +8 Agrarian when found. +1 Agrarian per turn while camped nearby. Village: +1 growth and healthy winters."},
	"elder_oak": {"name": "Elder Oak", "symbol": "O", "color": Color(0.7, 1.0, 0.55), "terrains": ["forest"],
		"heritage": "spiritual", "amount": 8.0, "camp_heritage": "craft", "camp_amount": 1.0,
		"desc": "+8 Spiritual when found. +1 Craft per turn while camped nearby. Village: +2 wood and +1 joy."},
}

## Settling advice (decided 4 Dec): the same rating marks camp sites (7 hexes) and settlement sites (19 hexes).
## Preliminary village yields per hex until the village's own yields are designed.
const SITE_YIELDS := {
	"grassland": {"food": 2.0}, "plains": {"food": 1.0, "production": 1.0}, "forest": {"food": 1.0, "production": 2.0},
	"hills": {"food": 0.5, "production": 2.0}, "desert": {}, "tundra": {"food": 1.0}, "mountain": {"science": 1.0},
	"water": {"food": 1.0},
}
const SITE_POI := {
	"grove": {"faith": 2.0}, "cave": {"faith": 2.0, "science": 1.0}, "quarry": {"production": 2.0},
	"spring": {"faith": 1.0, "food": 1.0}, "grain": {"food": 2.0},
}
const SITE_WONDER := {"faith": 2.0, "science": 2.0}
const SITE_CATS := ["food", "production", "science", "faith"]
const SITE_CAT_NAMES := {"food": "Food", "production": "Production", "science": "Science", "faith": "Faith"}
const SITE_CAT_ICONS := {"food": "food", "production": "production", "science": "science", "faith": "faith"}

## Map resources, Civilization-style: permanent deposits that make some places far better to settle than others.
## kind: food (more game/plants on the hex), material (a camp within 1 hex gathers it every turn),
## special (joy and trade later; morale while camped nearby).
## reveal = [heritage, level]: hidden until the tribe's knowledge reaches it (like iron in Civ).
## city = what the village gets from the hex when it lies within its lands (2 hexes).
const RESOURCES := {
	"bison_range": {"name": "Bison Range", "kind": "food", "color": Color(0.75, 0.5, 0.3), "terrains": ["grassland", "plains"], "count": 7, "cluster": 2,
		"food": 3, "herit": "martial", "city": {"food": 2}, "desc": "Rich grazing that draws the herds: +3 food (hunting: Martial heritage). Village: +2 food."},
	"salmon_run": {"name": "Salmon Run", "kind": "food", "color": Color(0.95, 0.55, 0.5), "river": true, "count": 6, "cluster": 2,
		"food": 4, "herit": "riverfolk", "city": {"food": 2}, "desc": "Fish crowd the river each year: +4 food (fishing: Riverfolk heritage). Village: +2 food."},
	"shellfish": {"name": "Shellfish Beds", "kind": "food", "color": Color(0.9, 0.85, 0.75), "coast": true, "count": 6, "cluster": 2,
		"food": 3, "herit": "riverfolk", "city": {"food": 2}, "desc": "Mussels and clams on the shore: +3 food (Riverfolk heritage). Village: +2 food."},
	"berry_thicket": {"name": "Berry Thicket", "kind": "food", "color": Color(0.75, 0.3, 0.6), "terrains": ["forest", "grassland"], "count": 6, "cluster": 2,
		"food": 3, "city": {"food": 1}, "desc": "Bushes heavy with fruit: +3 food. Village: +1 food."},
	"wild_wheat": {"name": "Wild Wheat", "kind": "food", "color": Color(1.0, 0.88, 0.35), "terrains": ["grassland", "plains"], "count": 5, "cluster": 3,
		"food": 4, "reveal": ["agrarian", 2], "city": {"food": 3}, "desc": "Wild grain that can be sown: +4 food. Village: +3 food, the seed of farming."},
	"timber": {"name": "Old Timber", "kind": "material", "mat": "wood", "color": Color(0.55, 0.36, 0.18), "terrains": ["forest"], "count": 7, "cluster": 2,
		"amount": 1, "city": {"production": 1}, "desc": "Tall straight trees: a camp within 1 hex gathers +1 wood per turn. Village: +1 production."},
	"reed_bed": {"name": "Reed Bed", "kind": "material", "mat": "fiber", "color": Color(0.85, 0.85, 0.45), "river": true, "count": 6, "cluster": 2,
		"amount": 1, "city": {"production": 1}, "desc": "Reeds for rope and baskets: +1 fiber per turn to a camp within 1 hex. Village: +1 production."},
	"flint_bed": {"name": "Flint Bed", "kind": "material", "mat": "flint", "color": Color(0.75, 0.75, 0.8), "terrains": ["hills", "desert", "plains"], "count": 6, "cluster": 2,
		"amount": 1, "city": {"production": 1}, "desc": "Nodules of good flint: +1 flint per turn to a camp within 1 hex. Village: +1 production."},
	"ochre_pit": {"name": "Ochre Pit", "kind": "material", "mat": "ochre", "color": Color(0.85, 0.3, 0.2), "terrains": ["hills", "desert"], "count": 4, "cluster": 1,
		"amount": 1, "city": {"faith": 1}, "desc": "Red earth for paint and rites: +1 ochre per turn to a camp within 1 hex. Village: +1 faith."},
	"clay_bank": {"name": "Clay Bank", "kind": "material", "mat": "clay", "color": Color(0.75, 0.55, 0.4), "river": true, "count": 5, "cluster": 2,
		"amount": 1, "city": {"production": 1}, "desc": "Fine river clay: +1 clay per turn to a camp within 1 hex. Village: +1 production, pottery later."},
	"obsidian": {"name": "Obsidian", "kind": "material", "mat": "flint", "color": Color(0.35, 0.3, 0.45), "terrains": ["hills"], "count": 3, "cluster": 1,
		"amount": 2, "reveal": ["craft", 2], "city": {"production": 2}, "desc": "Volcanic glass, sharper than flint: +2 flint per turn to a camp within 1 hex. Village: +2 production."},
	"copper": {"name": "Copper Ore", "kind": "material", "mat": "", "color": Color(0.85, 0.5, 0.25), "terrains": ["hills", "desert"], "count": 3, "cluster": 1,
		"reveal": ["craft", 3], "city": {"production": 2}, "desc": "Green-streaked rock. No use to nomads yet. Village: +2 production, the way to bronze."},
	"salt": {"name": "Salt Flat", "kind": "special", "color": Color(0.95, 0.95, 0.95), "terrains": ["desert", "plains"], "count": 3, "cluster": 1,
		"morale": 1.0, "reveal": ["wayfinding", 1], "city": {"joy": 1, "trade": 1}, "desc": "Salt keeps meat through winter: +1 morale per turn while camped within 1 hex. Village: +1 joy, prized in trade."},
	"amber": {"name": "Amber", "kind": "special", "color": Color(1.0, 0.65, 0.2), "terrains": ["forest", "grassland"], "coast": true, "count": 2, "cluster": 1,
		"morale": 1.0, "city": {"joy": 1, "trade": 1}, "desc": "Golden resin washed ashore: +1 morale per turn while camped within 1 hex. Village: +1 joy, prized in trade."},
	"shells": {"name": "Bright Shells", "kind": "special", "color": Color(0.95, 0.75, 0.8), "coast": true, "count": 3, "cluster": 1,
		"morale": 1.0, "city": {"joy": 1}, "desc": "Shells for beads and ornaments: +1 morale per turn while camped within 1 hex. Village: +1 joy."},
	"healing_herbs": {"name": "Healing Herbs", "kind": "special", "color": Color(0.5, 0.95, 0.6), "terrains": ["forest", "hills", "grassland"], "count": 4, "cluster": 1,
		"heal": 5.0, "reveal": ["spiritual", 1], "city": {"health": 1}, "desc": "Plants that soothe wounds: units in a camp within 1 hex heal +5 per turn. Village: +1 health."},
	"horse_pasture": {"name": "Horse Pasture", "kind": "special", "color": Color(0.8, 0.65, 0.45), "terrains": ["grassland", "plains"], "count": 3, "cluster": 1,
		"food": 2, "herit": "pastoral", "reveal": ["pastoral", 2], "city": {"food": 1, "production": 1}, "desc": "Where wild horses gather: +2 food (Pastoral heritage). Village: +1 food, +1 production, horses later."},
}
const RESOURCE_ORDER := ["bison_range", "salmon_run", "shellfish", "berry_thicket", "wild_wheat", "timber", "reed_bed", "flint_bed", "ochre_pit", "clay_bank", "obsidian", "copper", "salt", "amber", "shells", "healing_herbs", "horse_pasture"]
const VILLAGE_RADIUS := 2


## Curiosities: one-off pickups collected by walking onto the hex (Humankind-style).
const CURIOS := {
	"berries": {"name": "Berry Bushes", "terrains": ["grassland", "forest", "plains"], "count": 14, "food": 8.0, "heritage": "agrarian", "amount": 2.0},
	"mushrooms": {"name": "Mushroom Ring", "terrains": ["forest"], "count": 8, "food": 6.0, "heritage": "spiritual", "amount": 1.0},
	"nest": {"name": "Bird Nests", "terrains": ["grassland", "plains", "hills", "tundra"], "count": 10, "food": 5.0, "heritage": "wayfinding", "amount": 2.0},
	"honey": {"name": "Wild Honey", "terrains": ["forest", "grassland"], "count": 6, "food": 10.0, "heritage": "craft", "amount": 1.0},
}

## Roaming animals. Hunt them by moving into them; tameable ones can be tamed from an adjacent hex.
## flee = chance to run 1 hex when a band is adjacent. wander = chance to move otherwise.
## danger = how badly a hunt can wound the band (health points, before modifiers).
const ANIMALS := {
	"deer": {"bone": 1, "hide": 1, "name": "Deer", "strength": 2.0, "food": 14.0, "danger": 5.0, "terrains": ["grassland", "plains", "forest"], "count": 10, "flee": 0.5, "wander": 0.3},
	"bison": {"bone": 3, "hide": 3, "name": "Bison", "strength": 5.0, "food": 30.0, "danger": 28.0, "terrains": ["grassland", "plains"], "count": 6, "flee": 0.2, "wander": 0.25},
	"mammoth": {"bone": 6, "hide": 5, "name": "Mammoth", "strength": 9.0, "food": 60.0, "danger": 48.0, "terrains": ["tundra", "plains", "grassland"], "count": 3, "flee": 0.05, "wander": 0.15},
	"wolves": {"bone": 1, "hide": 1, "name": "Wolf Pack", "strength": 3.5, "food": 6.0, "danger": 30.0, "terrains": ["forest", "tundra", "hills", "grassland"], "count": 5, "hostile": true, "wander": 0.35},
	"horses": {"bone": 2, "hide": 2, "name": "Wild Horses", "strength": 3.0, "food": 16.0, "danger": 14.0, "terrains": ["grassland", "plains"], "count": 4, "flee": 0.35, "wander": 0.3, "tame": 3},
	"goats": {"bone": 1, "hide": 1, "name": "Wild Goats", "strength": 2.0, "food": 10.0, "danger": 6.0, "terrains": ["hills"], "count": 4, "flee": 0.3, "wander": 0.2, "tame": 2},
}

const HERITAGE_ORDER := ["martial", "pastoral", "agrarian", "wayfinding", "riverfolk", "spiritual", "craft"]

const HERITAGE := {
	"martial": {"color": Color(0.85, 0.3, 0.25), "name": "Martial", "source": "Hunting", "trait": "Hunters of the Wild",
		"major": "Start with 2 Warriors; Military tree +1 step.", "minor": "+1 Warrior at founding."},
	"pastoral": {"color": Color(0.75, 0.55, 0.3), "name": "Pastoral", "source": "Herding", "trait": "Children of the Herd",
		"major": "Animal Husbandry known; herds become a Pasture (+2 food).", "minor": "+1 food from pastures."},
	"agrarian": {"color": Color(0.5, 0.8, 0.3), "name": "Agrarian", "source": "Gathering", "trait": "Keepers of the Grain",
		"major": "Agriculture known; farms +1 food.", "minor": "Agriculture 50% researched."},
	"wayfinding": {"color": Color(0.3, 0.65, 0.9), "name": "Wayfinding", "source": "Exploring", "trait": "Walkers of Far Paths",
		"major": "+1 vision, a free Explorer, cheaper settlers.", "minor": "A free Explorer."},
	# Riverfolk is the nomad age's water heritage; it grows into Seafaring in later ages (later_name).
	"riverfolk": {"color": Color(0.2, 0.72, 0.72), "name": "Riverfolk", "later_name": "Seafaring", "source": "Fishing and water", "trait": "People of the Water",
		"major": "Fishing known; boats can be built at once; +1 food from water hexes in the capital.", "minor": "+1 food from fishing boats."},
	"spiritual": {"color": Color(0.7, 0.5, 0.9), "name": "Spiritual", "source": "Sacred places", "trait": "Dreamers of the Spirit",
		"major": "Religion slot opens: choose a Shaman at founding.", "minor": "Religion tree +1 step."},
	"craft": {"color": Color(0.65, 0.65, 0.7), "name": "Craft", "source": "Toolmaking", "trait": "Makers of Stone",
		"major": "Toolmaking known; +2 production in the capital.", "minor": "+1 production in the capital."},
}


# ================================================================ heritage levels

const LEVELS := [25.0, 60.0, 120.0, 200.0]

## Level bonuses: apply during the nomad age only.
const LEVEL_BONUS := {
	"martial": ["+10% hunt success", "Hunts wound 25% less", "+1 strength for all bands", "Big prey gives +50% food"],
	"pastoral": ["+15% taming chance", "Herds don't slow bands", "Herds grow faster", "Wolves rarely take herds"],
	"agrarian": ["+20% food from gathering", "Land regrows faster around camps", "Curiosities give double food", "Tribe grows faster"],
	"wayfinding": ["+1 vision", "+1 movement", "Hills cost 1 less", "Forest costs 1 less"],
	"riverfolk": ["+25% food from Fishing Nets; +1 food a turn for a camp by water", "Rivers cost only +1 to cross", "River and shore hexes cost 1 movement", "Canoes can be built at a camp by water (coast and lakes)"],
	"spiritual": ["Wounds heal faster", "+50% heritage from points of interest", "Wolves avoid your camps", "More births in camp"],
	"craft": ["+1 strength when hunting", "Camp work +15%", "Food store +25%", "Failed hunts never kill outright"],
}

# ================================================================ materials and upgrades

const MATERIALS := {
	"flint": {"name": "Flint", "color": Color(0.75, 0.75, 0.8), "terrains": ["hills", "desert"], "count": 10},
	"bone": {"name": "Bone", "color": Color(0.95, 0.92, 0.82), "terrains": [], "count": 0},
	"hide": {"name": "Hide", "color": Color(0.7, 0.48, 0.28), "terrains": [], "count": 0},
	"wood": {"name": "Wood", "color": Color(0.55, 0.36, 0.18), "terrains": ["forest"], "count": 12},
	"fiber": {"name": "Fiber", "color": Color(0.85, 0.85, 0.45), "terrains": ["grassland", "plains"], "count": 12},
	"ochre": {"name": "Ochre", "color": Color(0.85, 0.3, 0.2), "terrains": ["hills"], "count": 6},
	"clay": {"name": "Clay", "color": Color(0.75, 0.55, 0.4), "terrains": ["river"], "count": 8},
}
const MATERIAL_ORDER := ["flint", "bone", "hide", "wood", "fiber", "ochre", "clay"]


# ================================================================ camp structures

## portable = packed and carried when the Clan moves. slots = people who can work there.
## Camp equipment (decided 3 Dec): everything the Clan builds in the nomad age is portable gear that gives an edge in the
## nomad phase only. Fixed buildings wait for the village. base = effect when empty, worker = effect per person.
## The fire pit is the camp's centre: always there, not built.
const STRUCTURES := {
	"fire_pit": {"name": "Fire Pit", "cost": {}, "portable": false, "slots": 1, "role": "Storyteller", "base": "+5 healing in camp", "worker": "+1.5 heritage per turn in your strongest domain", "focus": "faith"},
	"hide_tents": {"name": "Hide Tents", "cost": {"hide": 5}, "portable": true, "slots": 0, "role": "", "base": "Births +25%", "worker": "", "focus": ""},
	"travois": {"name": "Travois", "cost": {"wood": 5, "hide": 5}, "portable": true, "slots": 0, "role": "", "base": "Packed gear doesn't slow the Clan; packing 1 turn faster", "worker": "", "focus": ""},
	"tool_kit": {"name": "Tool Kit", "cost": {"flint": 5}, "portable": true, "slots": 1, "role": "Toolmaker", "base": "Equipment costs 3 of each material", "worker": "+1 flint per turn", "focus": "craft"},
	"medicine": {"name": "Medicine Pouch", "cost": {"fiber": 5}, "portable": true, "slots": 1, "role": "Healer", "base": "+5 healing", "worker": "+15 healing, fewer deaths from wounds", "focus": "food"},
	"drum": {"name": "Ritual Drum", "cost": {"hide": 5, "wood": 5}, "portable": true, "slots": 1, "role": "Drummer", "base": "+1 Spiritual per turn", "worker": "+3 Spiritual and +3 morale per turn", "focus": "faith"},
	"nets": {"name": "Fishing Nets", "cost": {"fiber": 5}, "portable": true, "slots": 2, "role": "Fisher", "base": "+2 food by water", "worker": "+3 food each by water", "focus": "food"},
	"blind": {"name": "Hunting Blind", "cost": {"wood": 5, "fiber": 5}, "portable": true, "slots": 1, "role": "Trapper", "base": "Hunters within 2 hexes of the camp: +15% hunt success", "worker": "+3 food per turn (small game)", "focus": "food"},
	"baskets": {"name": "Storage Baskets", "cost": {"fiber": 5}, "portable": true, "slots": 1, "role": "Preserver", "base": "Food store +25%", "worker": "Food store +50% instead", "focus": "food"},
	"grinding": {"name": "Grinding Stones", "cost": {"flint": 3, "wood": 3}, "portable": true, "slots": 1, "role": "Grinder", "base": "+1 food per Wild Wheat or Wild Grain in the camp's land", "worker": "+2 food per turn", "focus": "food"},
}
## What a piece of equipment needs: the Paleolithic technology that unlocks it.
## Tier 2 also needs level 2 in the heritage named here; tier 3 waits for the village.
const STRUCTURE_REQS := {
	"fire_pit": {},
	"hide_tents": {"tech": "hide_working"},
	"travois": {"tech": "hide_working"},
	"tool_kit": {"tech": "stone_tools"},
	"medicine": {"tech": "rituals"},
	"drum": {"tech": "rituals"},
	"nets": {"tech": "foraging"},
	"blind": {"tech": "hunting"},
	"baskets": {"tech": "foraging"},
	"grinding": {"tech": "foraging"},
}
const TIER2_HERITAGE := {
	"fire_pit": "spiritual", "hide_tents": "wayfinding", "travois": "wayfinding", "tool_kit": "craft", "medicine": "agrarian",
	"drum": "spiritual", "nets": "riverfolk", "blind": "martial", "baskets": "agrarian", "grinding": "agrarian",
}
## The fire pit's tier 2 needs Fire Mastery.
const FIRE_PIT_TIER2_TECH := "fire"
## Tiers in the nomad age: 1 and 2 (tier 3 comes with the village).
const MAX_CAMP_TIER := 2

## Each tier adds a worker slot (if the equipment has slots) and makes its effects 50% stronger.
const STRUCTURE_TIERS := {
	"fire_pit": ["Fire Pit", "Stone Hearth", "Great Hearth"],
	"hide_tents": ["Hide Tents", "Hide Lodges", "Great Lodges"],
	"travois": ["Travois", "Loaded Travois", "Twin Travois"],
	"tool_kit": ["Tool Kit", "Tool Mat", "Tool Rack"],
	"medicine": ["Medicine Pouch", "Herb Line", "Healer's Tent"],
	"drum": ["Ritual Drum", "Twin Drums", "Drum and Totem"],
	"nets": ["Fishing Nets", "Wide Nets", "Nets and Fish Rack"],
	"blind": ["Hunting Blind", "Large Blind", "Raised Blind"],
	"baskets": ["Storage Baskets", "Woven Hampers", "Basket Store"],
	"grinding": ["Grinding Stones", "Quern", "Grinding Floor"],
}

const STRUCTURE_ORDER := ["fire_pit", "hide_tents", "travois", "tool_kit", "medicine", "drum", "nets", "blind", "baskets", "grinding"]

const FOCUSES := {"food": "Growth & Food", "craft": "Crafting", "faith": "Faith", "defense": "Defense"}

## Units a band can be retrained into.
const UNITS := {
	"band": {"name": "Hunter", "class": "melee", "desc": "The only military unit of the nomad age: scouts, hunts, escorts the Clan and raids. One person."},
	"scout": {"name": "Scout", "class": "recon", "cost": {"hide": 3}, "max_pop": 1, "turns": 1, "tech": "trailcraft", "tech_name": "Trailcraft", "desc": "Neolithic (Trailcraft): upgraded from a Hunter. +2 movement, +2 vision, avoids wolves."},
	"canoe": {"name": "Canoe", "class": "naval", "cost": {"wood": 5, "hide": 2}, "desc": "Riverfolk 4: a dugout canoe built at a camp by water. Travels coastal water and lakes only (not deep sea), explores the shore. Can't hunt or fight. One person."},
	"warrior": {"name": "Warrior", "class": "melee", "cost": {"flint": 5, "hide": 2}, "max_pop": 1, "turns": 1, "tech": "warbands", "tech_name": "Warbands", "desc": "Neolithic (Warbands): upgraded from a Hunter. Double strength; protects units on its hex."},
	"leader": {"name": "War Chief", "class": "leader", "cost": {"hide": 4, "bone": 4, "flint": 2}, "desc": "Trained at the camp. Leads the stack it stands in: +25% experience for its units and a skill tree (6 levels). Doesn't fight, takes no slot in the stack, costs 1 food a turn. Dies only if it stands alone when attacked or its whole stack is destroyed."},
}

# ================================================================ start screen data

const CIVS := {
	"egypt": {"name": "Egypt", "people": "Egyptians", "title": "Gift of the Nile", "color": Color(0.95, 0.75, 0.25),
		"history": "A people who built everything around the river's floods.",
		"ability": "River hexes +50% food; river cities grow faster (settled age).",
		"perk": "Crossing rivers costs no extra movement. Camps by a river regrow their land twice as fast.",
		"heritage": "agrarian", "unit": "Maryannu Chariot Archer", "building": "Sphinx",
		"leaders": [
			{"id": "ramesses", "name": "Ramesses II", "title": "the Builder", "desc": "Points of interest give +50% heritage."},
			{"id": "hatshepsut", "name": "Hatshepsut", "title": "the Trader", "desc": "Curiosities give double food; trades with other tribes give more."}]},
	"mongols": {"name": "Mongols", "people": "Mongols", "title": "Riders of the Steppe", "color": Color(0.35, 0.6, 0.95),
		"history": "A people who lived with and on their herds.",
		"ability": "Mounted units +1 movement; herds are worth more (settled age).",
		"perk": "Herds never slow your bands. Taming horses and goats always succeeds.",
		"heritage": "pastoral", "unit": "Keshig Horse Archer", "building": "Ordu",
		"leaders": [
			{"id": "genghis", "name": "Genghis Khan", "title": "the Conqueror", "desc": "+1 strength for all bands; demanding tribute works more easily."},
			{"id": "kublai", "name": "Kublai Khan", "title": "the Unifier", "desc": "+1 vision for all bands; other tribes like you more."}]},
	"norse": {"name": "Norse", "people": "Norse", "title": "Sons of the North", "color": Color(0.85, 0.3, 0.3),
		"history": "A people of explorers, raiders and settlers.",
		"ability": "Units cross rivers and coasts more easily; heritage from exploring (settled age).",
		"perk": "Tundra and forest cost 1 less movement. Wayfinding heritage is doubled.",
		"heritage": "wayfinding", "unit": "Berserker", "building": "Longhouse",
		"leaders": [
			{"id": "harald", "name": "Harald Hardrada", "title": "the Warrior King", "desc": "Hunts give +50% food and wound 20% less."},
			{"id": "leif", "name": "Leif Erikson", "title": "the Explorer", "desc": "+1 movement for all bands; the land around your start is revealed."}]},
	"mesopotamia": {"name": "Mesopotamia", "people": "Sumerians", "title": "Cradle of Civilization", "color": Color(0.6, 0.45, 0.85),
		"history": "The first cities, the first writing and the wheel, between the Euphrates and the Tigris.",
		"ability": "Faster technology per river city; cheaper clay buildings (settled age).",
		"perk": "Clay is collected twice as fast. Each Paleolithic technology learned gives +5 Craft; your first piece of equipment costs only 3.",
		"heritage": "craft", "unit": "Sumerian War Cart", "building": "Ziggurat",
		"leaders": [
			{"id": "gilgamesh", "name": "Gilgamesh", "title": "the Hero King", "desc": "Half the wounds from dangerous prey (bison, mammoths, wolves); wolves give double food."},
			{"id": "hammurabi", "name": "Hammurabi", "title": "the Lawgiver", "desc": "Start with +1 person; morale +10."}]},
}
const CIV_ORDER := ["egypt", "mongols", "norse", "mesopotamia"]

## danger = wound multiplier for your bands; ai_food = rival food multiplier; hostile = share of
## independent tribes that start hostile; ai_pop = extra starting people for rivals.
const DIFFICULTY := {
	"wanderer": {"name": "Wanderer", "desc": "Gentle animals, slow rivals, friendly neighbours.", "danger": 0.6, "ai_food": 0.8, "hostile": 0.2, "ai_pop": 0, "wolves": 0, "food": 10},
	"hunter": {"name": "Hunter", "desc": "The intended experience.", "danger": 1.0, "ai_food": 1.0, "hostile": 0.4, "ai_pop": 0, "wolves": 0, "food": 0},
	"chieftain": {"name": "Chieftain", "desc": "Rivals +20% food, dangerous animals, more wolves, many hostile tribes.", "danger": 1.25, "ai_food": 1.2, "hostile": 0.6, "ai_pop": 0, "wolves": 3, "food": 0},
	"legend": {"name": "Legend", "desc": "Rivals start larger with +40% food. Harsh animals. Most tribes are hostile.", "danger": 1.5, "ai_food": 1.4, "hostile": 0.8, "ai_pop": 2, "wolves": 5, "food": 0},
}
const DIFFICULTY_ORDER := ["wanderer", "hunter", "chieftain", "legend"]

const MAP_TYPES := {
	"continents": {"name": "Continents", "desc": "Several landmasses with water between them."},
	"pangaea": {"name": "Pangaea", "desc": "One large continent: early contact with everyone."},
	"rivers": {"name": "Great Rivers", "desc": "Many rivers and fertile valleys."},
	"highlands": {"name": "Highlands", "desc": "Hills and mountains everywhere: slow movement."},
	"frozen": {"name": "Frozen North", "desc": "Wide tundra and many mammoths: hunting matters most."},
}
const MAP_TYPE_ORDER := ["continents", "pangaea", "rivers", "highlands", "frozen"]

const MAP_SIZES := {
	"small": {"name": "Small", "w": 32, "h": 22, "minors": 2},
	"medium": {"name": "Medium", "w": 42, "h": 28, "minors": 4},
	"large": {"name": "Large", "w": 56, "h": 36, "minors": 6},
}
const MAP_SIZE_ORDER := ["small", "medium", "large"]

# ================================================================ independent tribes

const MINOR_NAMES := ["Ash Hill People", "River Clan", "Children of the Wolf", "Red Ochre Folk", "Salt Marsh Kin",
	"Stone Circle Tribe", "Elk Runners", "Fern Valley People", "Bone Carvers", "Sky Watchers", "Reed Weavers", "Horse Callers"]

## Morale tiers: name, minimum morale, camp work multiplier.
const MORALE_TIERS := [
	{"name": "Splintering", "min": 0.0, "work": 0.75, "color": Color(0.9, 0.2, 0.2), "desc": "Camp work −25%. No births. A group may break away and form its own tribe."},
	{"name": "Unhappy", "min": 15.0, "work": 0.75, "color": Color(0.95, 0.35, 0.3), "desc": "Camp work −25%. No births. Families may leave."},
	{"name": "Restless", "min": 35.0, "work": 0.9, "color": Color(0.95, 0.8, 0.3), "desc": "Camp work −10%. Quarrels can stop the structures for a turn."},
	{"name": "Content", "min": 60.0, "work": 1.05, "color": Color(0.5, 0.85, 0.4), "desc": "Camp work +5%."},
	{"name": "Inspired", "min": 80.0, "work": 1.15, "color": Color(0.45, 0.9, 1.0), "desc": "Camp work +15%, hunt success +10%, births +25%, heritage +10%."},
]

# ================================================================ time and achievements

const START_YEAR := -12000

## Timeline categories: colour of the marker.
const TIMELINE_COLORS := {
	"start": Color(1.0, 0.85, 0.5), "explore": Color(0.4, 0.7, 1.0), "hunt": Color(0.95, 0.45, 0.35),
	"camp": Color(1.0, 0.75, 0.3), "craft": Color(0.75, 0.75, 0.82), "heritage": Color(0.75, 0.55, 0.95),
	"tribe": Color(0.5, 0.85, 0.45), "event": Color(0.85, 0.6, 0.85), "people": Color(0.55, 0.85, 1.0),
	"rival": Color(1.0, 0.6, 0.3), "achievement": Color(1.0, 0.92, 0.3), "city": Color(1.0, 0.95, 0.6),
}

const ACHIEVEMENTS := {
	"explorer": {"name": "First Steps", "desc": "Explore 100 hexes."},
	"wanderer": {"name": "Far Wanderer", "desc": "Explore 250 hexes."},
	"mammoth": {"name": "Mammoth Hunter", "desc": "Bring down a mammoth."},
	"wolves": {"name": "Pack Breaker", "desc": "Defeat a wolf pack."},
	"tamer": {"name": "Tamer", "desc": "Tame wild animals."},
	"herd": {"name": "Herd Master", "desc": "Own 10 herd animals at once."},
	"builder": {"name": "Home Fires", "desc": "Build your first piece of camp equipment."},
	"master_builder": {"name": "Master Builder", "desc": "Upgrade five pieces of equipment to tier 2."},
	"toolmaker": {"name": "First Knowledge", "desc": "Learn your first technology."},
	"inventor": {"name": "Ready to Settle", "desc": "Learn all six Paleolithic technologies."},
	"heritage3": {"name": "Rising Heritage", "desc": "Reach level 3 in any heritage."},
	"heritage4": {"name": "Living Legend", "desc": "Reach level 4 in any heritage."},
	"inspired": {"name": "Inspired People", "desc": "Reach Inspired morale."},
	"peacemaker": {"name": "Peacemaker", "desc": "An independent tribe joins you peacefully."},
	"conqueror": {"name": "Raider", "desc": "Successfully raid another tribe's camp."},
	"neighbours": {"name": "Good Neighbours", "desc": "Be friends with 2 independent tribes at once."},
	"founder": {"name": "Founder", "desc": "Found your first city."},
	"early": {"name": "Early Founder", "desc": "Found your city before 10,000 BCE."},
	"first": {"name": "First Among Peoples", "desc": "Found your city before every rival."},
	"legend": {"name": "Against All Odds", "desc": "Found your city on Legend difficulty."},
	"wonder": {"name": "Wonder of the World", "desc": "Complete an ancient wonder."},
	"ahead": {"name": "Ahead of History", "desc": "Complete a wonder earlier than it was made in real history."},
	"scholar": {"name": "Keepers of Lore", "desc": "Know 10 technologies."},
}
const ACHIEVEMENT_ORDER := ["explorer", "wanderer", "mammoth", "wolves", "tamer", "herd", "builder", "master_builder",
	"toolmaker", "inventor", "heritage3", "heritage4", "inspired", "peacemaker", "conqueror",
	"neighbours", "founder", "early", "first", "legend", "wonder", "ahead", "scholar"]


## The ages of the game, named as historians and archaeologists name them (decided 30 Nov 2026).
## "from" is the historical start year; "ypt" is years per turn while the calendar is in that age,
## so a game of about 440 turns follows the real timeline (see year_of). The player's own age can run
## ahead of or behind the calendar, as in Civ. Entering an age shows the age screen (_show_age_popup).
const AGES := [
	{"id": "paleolithic", "name": "Paleolithic", "from": -12000, "ypt": 50, "years": "12,000–9,600 BCE", "text": "Hunters and gatherers follow the herds across a cold world. Find the best place to settle."},
	{"id": "neolithic", "name": "Neolithic", "from": -9600, "ypt": 100, "years": "9,600–3,300 BCE", "text": "Fields, herds and the first permanent homes. Your people put down roots."},
	{"id": "bronze", "name": "Bronze Age", "from": -3300, "ypt": 50, "years": "3,300–1,200 BCE", "text": "Bronze, writing and the first cities and kings."},
	{"id": "iron", "name": "Iron Age", "from": -1200, "ypt": 25, "years": "1,200–500 BCE", "text": "Iron for everyone, the alphabet and the first coins."},
	{"id": "classical", "name": "Classical Antiquity", "from": -500, "ypt": 25, "years": "500 BCE–500 CE", "text": "Philosophy, great empires, roads and world religions."},
	{"id": "medieval", "name": "Middle Ages", "from": 500, "ypt": 20, "years": "500–1450", "text": "Faith rules; castles, guilds and the roads of pilgrims and traders."},
	{"id": "early_modern", "name": "Early Modern", "from": 1450, "ypt": 10, "years": "1450–1750", "text": "Ships cross the oceans; printing, gunpowder and science change the world."},
	{"id": "industrial", "name": "Industrial Age", "from": 1750, "ypt": 4, "years": "1750–1914", "text": "Steam, coal and railways; revolutions and nations."},
	{"id": "modern", "name": "Modern Age", "from": 1914, "ypt": 2, "years": "1914–1990", "text": "Engines, flight, world wars and the race to space."},
	{"id": "information", "name": "Information Age", "from": 1990, "ypt": 1, "years": "1990–", "text": "A connected world of computers and AI reaches for the stars."},
]


## The calendar: the year at the start of a turn. Each turn adds the years per turn of the
## historical age the year is in, so early turns cover centuries and late turns single years.
static func year_of(turn: int) -> int:
	var y := START_YEAR
	for i in maxi(0, turn - 1):
		y += years_per_turn_at(y)
	return y


## Years one turn covers at a given year.
static func years_per_turn_at(year: int) -> int:
	var ypt := 1
	for a in AGES:
		if year >= a.from:
			ypt = a.ypt
	return ypt


## The historical age a year belongs to (index in AGES).
static func history_age(year: int) -> int:
	var idx := 0
	for i in AGES.size():
		if year >= AGES[i].from:
			idx = i
	return idx


static func year_text(turn: int) -> String:
	var y := year_of(turn)
	if y == 0:
		y = 1  # there is no year 0: 1 BCE is followed by 1 CE
	var a := absi(y)
	var s := str(a)
	if a >= 1000:
		s = "%d,%03d" % [a / 1000, a % 1000]
	return s + (" BCE" if y < 0 else " CE")

# ================================================================ beliefs (the root of future religion)

const BELIEFS := {
	"spirits": {"name": "Spirits of the Wild", "desc": "Every animal and river has a spirit to be honoured.",
		"perk": "Hunt success +10%; animals flee from you half as often.", "future": "Faith from untouched nature."},
	"ancestors": {"name": "Ancestor Worship", "desc": "The dead watch over the living and guide them.",
		"perk": "Morale settles at 70 instead of 60; deaths cost half as much morale.", "future": "Shrines and temples built faster."},
	"earth_mother": {"name": "The Earth Mother", "desc": "All life is born from the soil and returns to it.",
		"perk": "Gathering +20%; births +20%.", "future": "Faith from farms and growth."},
	"sky_father": {"name": "The Sky Father", "desc": "Sun and stars rule the world and show the way.",
		"perk": "+1 vision for all units; +5 heritage from every point of interest.", "future": "Faith from exploration; star-reading."},
	"totems": {"name": "Animal Totems", "desc": "Each clan descends from an animal ancestor.",
		"perk": "Taming +20%; herds grow faster; wolves attack half as often.", "future": "Faith from herds; animal warriors."},
}
const BELIEF_ORDER := ["spirits", "ancestors", "earth_mother", "sky_father", "totems"]

# ================================================================ unit experience

## Experience needed for each star (max 3). Levels have no promotion tree: each star gives a small bonus.
const XP_LEVELS := [10.0, 25.0, 45.0]
## Bonus per star: +5 % attack and defence, +10 % health (fewer wounds taken). Kept through upgrades.
const LEVEL_ATTACK := 0.05
const LEVEL_DEFENSE := 0.05
const LEVEL_HP := 0.10
## Unit classes, as in Civilization: the Hunter is the first unit of the melee (warrior) line, like the Warrior later.
const UNIT_CLASSES := {
	"melee": {"name": "Melee", "desc": "Hunter, Warrior and the foot soldiers after them."},
	"recon": {"name": "Recon", "desc": "Scouts and explorers."},
	"leader": {"name": "Leader", "desc": "Leads the stack it stands in. Has the only skill tree."},
}

# ================================================================ leaders

## A Leader is the only unit with a skill tree. It doesn't fight and takes no slot in the stack.
## Up to 6 levels, one skill per level (6 of the 12). Each step needs the step before it in the same branch.
const LEADER_XP_LEVELS := [10.0, 25.0, 45.0, 70.0, 100.0, 140.0]
## Extra food a Leader costs every turn (Levy: leaders and armies are fed with food in the early ages).
const LEADER_UPKEEP := 1.0
## In the nomad age a Leader is always called War Chief (decision 29 nov).
const LEADER_NOMAD_NAME := "War Chief"
## From the Neolithic: rank by how many units the Leader can lead (3 / 4-5 / 6), as real ranks follow the
## size of the force. Stone and Bronze Age names; from the Iron Age: Captain, Colonel, General. Not used yet.
const LEADER_RANKS := ["Headman", "War Chief", "Warlord"]
const LEADER_RANKS_IRON := ["Captain", "Colonel", "General"]
const LEADER_BRANCHES := ["Assault", "Defense", "Maneuver", "Command"]
## tier: step 1-3 (column). row: branch (0 Assault, 1 Defense, 2 Maneuver, 3 Command).
const LEADER_SKILLS := {
	"spearhead": {"name": "Spearhead", "desc": "+10% attack for the stack.", "tier": 1, "row": 0, "requires": []},
	"momentum": {"name": "Momentum", "desc": "Units can keep moving after a hunt.", "tier": 2, "row": 0, "requires": ["spearhead"]},
	"live_off_land": {"name": "Live off the Land", "desc": "A successful raid lifts the supply penalty for 2 turns.", "tier": 3, "row": 0, "requires": ["momentum"]},
	"hold_fast": {"name": "Hold Fast", "desc": "+10% defence for the stack.", "tier": 1, "row": 1, "requires": []},
	"regroup": {"name": "Regroup", "desc": "The stack heals 15 after every fight.", "tier": 2, "row": 1, "requires": ["hold_fast"]},
	"field_camp": {"name": "Field Camp", "desc": "Full healing away from home: +10 healing outside your land, no penalty in enemy land.", "tier": 3, "row": 1, "requires": ["regroup"]},
	"swift": {"name": "Swift", "desc": "+1 movement for the stack.", "tier": 1, "row": 2, "requires": []},
	"forced_march": {"name": "Forced March", "desc": "The supply penalty starts 8 hexes from the Clan instead of 5.", "tier": 2, "row": 2, "requires": ["swift"]},
	"outflank": {"name": "Outflank", "desc": "Your stacks next to a fight give +20% instead of +10%.", "tier": 3, "row": 2, "requires": ["forced_march"]},
	"rally": {"name": "Rally", "desc": "Your stacks next to this one get +10% strength.", "tier": 1, "row": 3, "requires": []},
	"drill": {"name": "Drill", "desc": "Formation bonuses +50% (formations arrive in the Neolithic).", "tier": 2, "row": 3, "requires": ["rally"]},
	"retinue": {"name": "Retinue", "desc": "+1 unit slot in the stack.", "tier": 3, "row": 3, "requires": ["drill"]},
}

# ================================================================ knowledge (Neolithic technologies)

## One tree (decided 3 Dec), six branches (decided 4 Dec). No science before Writing: each technology has a meter that fills
## from the land around the camp (every turn), from what the people do (hunting, fighting, taming, building, trading),
## from finds (places, curiosities, natural wonders) and from events (meeting other peoples, heritage levels).
## age 0 = Paleolithic: learned in the nomad phase; all of them are needed to found the village.
## age 1 = Neolithic: learned in the village only (nothing fills before it; heritage gives free ones at founding).
## A meter can fill to half while a prerequisite is missing; the technology completes once all are learned.
const TECH_COST := 100.0
const TECH_NOMAD_CAP := 0.5   # share a meter can reach while a prerequisite is missing
## Cost along the tree (decided 4 Dec). A meter always shows 0-100 %; what it takes to fill is the cost:
## the age's base, +TECH_FOCUS for each technology already known in the same branch (Neolithic and later),
## -TECH_CATCHUP when a people you have met already knows it. Learning by doing gives roughly fixed points,
## so later ages need research to keep pace.
const TECH_AGE_COST := [100.0, 100.0, 250.0, 500.0, 900.0, 1600.0, 2900.0, 5200.0, 9400.0, 17000.0]
const TECH_FOCUS := 0.10
const TECH_CATCHUP := 0.20
const TECH_BRANCHES := ["Food", "Industry", "Trade & Travel", "Military", "Knowledge", "Society & Faith"]
const TECH_BRANCH_COLORS := [Color(0.45, 0.85, 0.35), Color(0.88, 0.58, 0.32), Color(0.95, 0.8, 0.3), Color(0.95, 0.4, 0.3), Color(0.45, 0.7, 1.0), Color(0.75, 0.5, 0.95)]
const TECHS := {
	"foraging": {"name": "Foraging", "branch": 0, "age": 0, "heritage": "agrarian", "requires": [], "effect": "Food store +30%; +2 food a turn for a camp by a river; rivers cost only +1 to cross. Unlocks Fishing Nets, Storage Baskets, Grinding Stones.", "hint": "camp on grassland, by Wild Wheat, berries or water; gather curiosities", "unlocks": "Leads to Cultivation, Pottery and Fishing."},
	"stone_tools": {"name": "Stone Tools", "branch": 1, "age": 0, "heritage": "craft", "requires": [], "effect": "Equipment costs 4 instead of 5 of each material. Unlocks Tool Kit.", "hint": "camp by flint, obsidian, a quarry or hills; build equipment", "unlocks": "Leads to Ground Stone Tools and Copper Working."},
	"fire": {"name": "Fire Mastery", "branch": 1, "age": 0, "heritage": "craft", "requires": [], "effect": "Wolves attack far less often; food store +25%. Unlocks the Stone Hearth (fire pit tier 2).", "hint": "keep the camp (every turn camped), fight wolves, cook the hunt", "unlocks": "Leads to Pottery and Copper Working."},
	"hide_working": {"name": "Hide Working", "branch": 2, "age": 0, "heritage": "wayfinding", "requires": [], "effect": "+1 movement for all bands; desert costs 1 movement; no cold damage in winter; +5 healing while walking. Unlocks Hide Tents, Travois.", "hint": "hunt for hides, move the camp, explore and meet other peoples", "unlocks": "Leads to Trailcraft, Weaving and Barter."},
	"hunting": {"name": "Hunting & Tracking", "branch": 3, "age": 0, "heritage": "martial", "requires": [], "effect": "+1 hunt strength; hunts wound 20% less; taming +20%. Unlocks Hunting Blind.", "hint": "hunt, fight and tame animals", "unlocks": "Leads to Warbands, Archery and Animal Husbandry."},
	"rituals": {"name": "Rituals", "branch": 5, "age": 0, "heritage": "spiritual", "requires": [], "effect": "+50% heritage from places; each person lost gives +5 Spiritual and less morale loss. Unlocks Ritual Drum, Medicine Pouch.", "hint": "find caves, groves and natural wonders; ochre and healing herbs; bury the dead", "unlocks": "Leads to Ancestor Worship, Shamanism and Megaliths."},
	"cultivation": {"name": "Cultivation", "branch": 0, "age": 1, "requires": [], "hint": "Wild Wheat, berries and wild grain in the land; gathering", "unlocks": "Fields on grassland and plains; the village grows faster."},
	"animal_husbandry": {"name": "Animal Husbandry", "branch": 0, "age": 1, "requires": [], "hint": "taming; tamed herds; bison and horse land", "unlocks": "Pastures; tamed herds give food in the village."},
	"irrigation": {"name": "Irrigation", "branch": 0, "age": 1, "requires": ["cultivation"], "hint": "a village by a river", "unlocks": "Irrigated fields by rivers (+food); needed for big cities."},
	"fishing": {"name": "Fishing", "branch": 0, "age": 1, "requires": [], "hint": "salmon runs, shellfish, a river, coast or lake; Fishing Nets", "unlocks": "Fishing grounds on coast, lakes and rivers (+food); canoes and fishing boats on coast and lakes."},
	"ground_stone_tools": {"name": "Ground Stone Tools", "branch": 1, "age": 1, "requires": [], "hint": "flint, obsidian, timber, a quarry; building", "unlocks": "Clearing forest, carpenters (+production)."},
	"pottery": {"name": "Pottery", "branch": 1, "age": 1, "requires": ["cultivation"], "hint": "a clay bank; stores and storage baskets", "unlocks": "Stores and clay pots: food keeps between turns."},
	"mud_brick": {"name": "Mud-brick Building", "branch": 1, "age": 1, "requires": ["ground_stone_tools"], "hint": "a clay bank; building houses", "unlocks": "Mud-brick houses (+housing), stores."},
	"copper_working": {"name": "Copper Working", "branch": 1, "age": 1, "requires": ["ground_stone_tools"], "hint": "copper ore in the land", "unlocks": "Copper tools, mines on Copper Ore."},
	"trailcraft": {"name": "Trailcraft", "branch": 2, "age": 1, "requires": [], "hint": "exploring, meeting peoples, curiosities", "unlocks": "Scout; trails (+1 movement in your own land)."},
	"barter": {"name": "Barter", "branch": 2, "age": 1, "requires": ["trailcraft"], "hint": "trading, meeting peoples; salt, obsidian, amber, shells", "unlocks": "Barter with tribes, a market place; the first trade opens the Economy minister."},
	"weaving": {"name": "Weaving", "branch": 2, "age": 1, "requires": ["animal_husbandry"], "hint": "reed beds; hide tents", "unlocks": "Cloth and sailcloth, a trade good."},
	"warbands": {"name": "Warbands", "branch": 3, "age": 1, "requires": [], "hint": "hunting, fighting, raids", "unlocks": "Warrior."},
	"archery": {"name": "Archery", "branch": 3, "age": 1, "requires": ["warbands"], "hint": "successful hunts; hunting blinds", "unlocks": "Bowman and slinger (ranged units)."},
	"palisades": {"name": "Palisades", "branch": 3, "age": 1, "requires": ["warbands", "ground_stone_tools"], "hint": "being raided; defending the village", "unlocks": "A palisade around the village (+defence)."},
	"tally_marks": {"name": "Tally Marks", "branch": 4, "age": 1, "requires": ["pottery"], "hint": "trading, stores, counting the hunt", "unlocks": "Counting tokens; leads to Writing."},
	"ancestor_worship": {"name": "Ancestor Worship", "branch": 5, "age": 1, "requires": [], "hint": "ochre pits, painted caves, burials", "unlocks": "Shrine, faith."},
	"shamanism": {"name": "Shamanism", "branch": 5, "age": 1, "requires": ["ancestor_worship"], "hint": "healing herbs, sacred groves, springs, natural wonders", "unlocks": "Healer; the first temple opens the Faith minister."},
	"megaliths": {"name": "Megaliths", "branch": 5, "age": 1, "requires": ["ancestor_worship", "ground_stone_tools"], "hint": "great waterfalls, elder oaks, natural wonders", "unlocks": "Stone monuments (culture, morale); wonders like Carnac and Newgrange."},
}
## Heritage pays off at founding (decided 3 Dec): the strongest domain's technology is learned free, so is that of
## every other domain at level 4; domains at level 2-3 give HERITAGE_TECH_POINTS in theirs.
const HERITAGE_TECH := {"martial": "warbands", "pastoral": "animal_husbandry", "agrarian": "cultivation", "wayfinding": "trailcraft",
	"riverfolk": "fishing", "spiritual": "ancestor_worship", "craft": "ground_stone_tools"}
const HERITAGE_TECH_POINTS := 25.0
const PALEO_TECHS := ["foraging", "stone_tools", "fire", "hide_working", "hunting", "rituals"]
const TECH_ORDER := ["foraging", "stone_tools", "fire", "hide_working", "hunting", "rituals", "cultivation", "animal_husbandry", "irrigation", "fishing",
	"ground_stone_tools", "pottery", "mud_brick", "copper_working", "trailcraft", "barter", "weaving", "warbands", "archery", "palisades", "tally_marks",
	"ancestor_worship", "shamanism", "megaliths"]

## The land: what each hex in a camp's land (the camp and the 6 hexes around it) teaches every turn.
const TECH_LAND_RES := {
	"wild_wheat": {"foraging": 1.5, "cultivation": 2.0}, "berry_thicket": {"foraging": 1.5, "cultivation": 1.0},
	"bison_range": {"hunting": 1.5, "hide_working": 0.5, "animal_husbandry": 1.0}, "horse_pasture": {"hunting": 1.5, "animal_husbandry": 2.0},
	"salmon_run": {"foraging": 1.5, "fishing": 2.0}, "shellfish": {"foraging": 1.5, "fishing": 2.0},
	"timber": {"stone_tools": 0.5, "fire": 0.5, "ground_stone_tools": 1.0}, "reed_bed": {"foraging": 1.0, "weaving": 2.0, "archery": 0.5},
	"flint_bed": {"stone_tools": 2.0, "ground_stone_tools": 2.0}, "obsidian": {"stone_tools": 2.0, "ground_stone_tools": 2.0, "barter": 1.0},
	"ochre_pit": {"rituals": 2.0, "ancestor_worship": 2.0}, "clay_bank": {"pottery": 2.0, "mud_brick": 1.0},
	"copper": {"copper_working": 3.0}, "salt": {"barter": 2.0, "tally_marks": 0.5}, "amber": {"barter": 1.0, "rituals": 0.5},
	"shells": {"barter": 1.0, "rituals": 1.0, "ancestor_worship": 1.0}, "healing_herbs": {"rituals": 1.5, "shamanism": 2.0},
}
## Places and natural wonders in the camp's land (every turn).
const TECH_LAND_POI := {
	"grove": {"rituals": 1.5, "shamanism": 2.0}, "cave": {"rituals": 1.5, "ancestor_worship": 2.0}, "quarry": {"stone_tools": 2.0, "ground_stone_tools": 2.0},
	"spring": {"rituals": 1.0, "shamanism": 1.0}, "grain": {"foraging": 2.0, "cultivation": 2.0},
	"great_falls": {"rituals": 1.5, "shamanism": 2.0, "megaliths": 1.0}, "hot_springs": {"rituals": 1.0, "shamanism": 1.0, "cultivation": 1.0},
	"elder_oak": {"rituals": 1.0, "shamanism": 1.0, "megaliths": 1.0},
}
## The terrain of each hex in the camp's land (every turn): something to learn on every map.
const TECH_LAND_TERRAIN := {
	"grassland": {"foraging": 0.1}, "plains": {"foraging": 0.08, "hunting": 0.2}, "forest": {"foraging": 0.08, "fire": 0.1},
	"hills": {"stone_tools": 0.3}, "mountain": {"stone_tools": 0.3}, "tundra": {"hide_working": 0.3, "fire": 0.15, "hunting": 0.15},
	"desert": {"hide_working": 0.3, "stone_tools": 0.1},
}
## Life in camp (every turn the Clan is camped): the fire is kept and stories are told.
const TECH_CAMP_TURN := {"fire": 1.9, "foraging": 0.2, "rituals": 1.9, "stone_tools": 1.4, "hunting": 1.4, "hide_working": 0.9}  # hunting raised 7 Dec: the camp no longer hunts its land
## Features of the camp's land, counted once per camp (every turn).
const TECH_LAND_RIVER := {"foraging": 0.6, "irrigation": 2.0, "fishing": 1.0}
const TECH_LAND_WATER := {"foraging": 0.6, "fishing": 2.0}   # coast or lake next to the land
const TECH_LAND_HERDS := {"hunting": 0.5, "animal_husbandry": 1.0}               # tamed herds with the Clan
## Actions (once each time).
const TECH_HUNT_WIN := {"hunting": 5.0, "hide_working": 4.0, "fire": 1.5, "stone_tools": 0.5, "warbands": 2.0, "archery": 1.5, "tally_marks": 0.3}
const TECH_HUNT_LOSS := {"hunting": 2.0, "warbands": 1.0}
const TECH_FIGHT := {"hunting": 3.0, "warbands": 2.0}
const TECH_WOLVES := {"fire": 4.0, "hunting": 2.0, "warbands": 2.0}   # driving off or beating wolves
const TECH_RAIDED := {"palisades": 4.0}
const TECH_TAME := {"hunting": 4.0, "animal_husbandry": 5.0}
const TECH_TRADE := {"barter": 4.0, "tally_marks": 2.0}
const TECH_BREAK_CAMP := {"hide_working": 5.0}   # packing up and moving on
const TECH_PERSON_LOST := {"rituals": 6.0}       # the dead are buried
const TECH_BUILD_ANY := {"stone_tools": 3.0}     # every piece of equipment built or upgraded
const TECH_BUILD := {
	"hide_tents": {"hide_working": 3.0, "weaving": 2.0}, "travois": {"hide_working": 3.0, "trailcraft": 3.0},
	"tool_kit": {"stone_tools": 4.0, "ground_stone_tools": 4.0}, "medicine": {"rituals": 3.0, "shamanism": 3.0},
	"drum": {"rituals": 3.0, "ancestor_worship": 3.0}, "nets": {"foraging": 3.0, "fishing": 4.0}, "blind": {"hunting": 3.0, "archery": 3.0},
	"baskets": {"foraging": 3.0, "pottery": 2.0, "tally_marks": 2.0}, "grinding": {"foraging": 3.0, "cultivation": 2.0},
	"fire_pit": {"fire": 4.0, "pottery": 1.0},
}
## Finds (once): places and natural wonders when discovered, curiosities when collected, new land explored.
const TECH_FIND_POI := {
	"grove": {"rituals": 6.0, "shamanism": 6.0}, "cave": {"rituals": 8.0, "ancestor_worship": 8.0}, "quarry": {"stone_tools": 8.0, "ground_stone_tools": 6.0},
	"spring": {"rituals": 4.0, "shamanism": 4.0}, "grain": {"foraging": 8.0, "cultivation": 6.0},
	"great_falls": {"rituals": 6.0, "megaliths": 6.0, "shamanism": 4.0}, "hot_springs": {"rituals": 4.0, "shamanism": 4.0, "cultivation": 4.0},
	"elder_oak": {"rituals": 4.0, "megaliths": 4.0, "shamanism": 4.0},
}
const TECH_FIND_CURIO := {
	"berries": {"foraging": 3.0, "cultivation": 2.0, "trailcraft": 1.0}, "mushrooms": {"foraging": 2.0, "rituals": 1.0, "shamanism": 2.0, "trailcraft": 1.0},
	"nest": {"foraging": 2.0, "trailcraft": 3.0}, "honey": {"foraging": 2.0, "pottery": 1.0, "trailcraft": 1.0},
}
const TECH_EXPLORE_PER_HEX := {"trailcraft": 0.05, "hide_working": 0.1}   # for every new hex explored
## Events.
const TECH_MEET := {"hide_working": 4.0, "barter": 6.0, "trailcraft": 4.0}   # meeting a new people
const TECH_HERITAGE := {
	"martial": {"hunting": 8.0, "warbands": 6.0}, "pastoral": {"hunting": 6.0, "animal_husbandry": 6.0},
	"agrarian": {"foraging": 8.0, "cultivation": 6.0}, "wayfinding": {"hide_working": 8.0, "trailcraft": 6.0},
	"riverfolk": {"foraging": 6.0, "fishing": 6.0}, "spiritual": {"rituals": 8.0, "ancestor_worship": 4.0, "shamanism": 3.0},
	"craft": {"stone_tools": 8.0, "ground_stone_tools": 6.0},
}

# ================================================================ ancient wonders

## Nomad-age wonders are unlocked by Paleolithic technologies, equipment and heritage.
## site: "camp" = built at the Clan (terrain rule), "cave" = at a Painted Cave next to the Clan.
## year = when the real one was made (build it earlier for "Ahead of History").
const WONDERS := {
	"caves": {"name": "The Painted Caves", "year": -15000, "history": "Like Lascaux and Chauvet: animals painted on cave walls 17,000–30,000 years ago.",
		"site": "cave", "terrains": [], "tech": "rituals", "heritage": {}, "mammoths": 0,
		"cost": {"ochre": 6, "wood": 4}, "work": 10, "bonus": "+2 heritage per turn in your strongest domain; scouts gain +50% experience.",
		"ai": {"spiritual": 1}, "ai_turn": 10},
	"mammoth_house": {"name": "Mammoth Bone Dwellings", "year": -13000, "history": "Like Mezhyrich in Ukraine: huts built from the bones of a hundred mammoths.",
		"site": "camp", "terrains": ["tundra", "plains", "grassland"], "tech": "hunting", "heritage": {}, "mammoths": 3,
		"cost": {"bone": 15, "hide": 8}, "work": 12, "bonus": "Births +20%; the Clan never starves.",
		"ai": {"martial": 2}, "ai_turn": 14},
	"shigir": {"name": "The Shigir Idol", "year": -10000, "history": "A carved wooden idol from the Urals, about 12,000 years old — the oldest wooden sculpture known.",
		"site": "camp", "terrains": ["forest"], "near": "forest", "tech": "", "structure": "tool_kit", "heritage": {"spiritual": 2}, "mammoths": 0,
		"cost": {"wood": 12, "ochre": 4}, "work": 14, "bonus": "+2 morale and +2 Spiritual per turn.",
		"ai": {"spiritual": 2}, "ai_turn": 16},
	"gobekli": {"name": "Göbekli Tepe", "year": -9600, "history": "The world's oldest known temple: carved stone pillars raised by hunter-gatherers about 11,600 years ago.",
		"site": "camp", "terrains": ["hills"], "tech": "stone_tools", "structure_tier": {"tool_kit": 2}, "heritage": {"spiritual": 3}, "mammoths": 0,
		"cost": {"flint": 15, "ochre": 6, "wood": 6}, "work": 24, "bonus": "+3 Spiritual per turn; independent tribes grow friendlier every turn and are easier to win over.",
		"ai": {"spiritual": 2, "craft": 1}, "ai_turn": 22},
}
const WONDER_ORDER := ["caves", "mammoth_house", "shigir", "gobekli"]

## Wonders of later eras: shown locked with the technology they need.
const LATER_WONDERS := [
	{"name": "Tower of Jericho", "year": -8000, "needs": "Masonry (Military tree, settled age)"},
	{"name": "Çatalhöyük", "year": -7400, "needs": "Agriculture (Agriculture tree, settled age)"},
	{"name": "Newgrange", "year": -3200, "needs": "Burial Mounds (Religion tree, settled age)"},
	{"name": "Stonehenge", "year": -3000, "needs": "Astronomy (Knowledge tree, settled age)"},
	{"name": "Carnac Stones", "year": -4500, "needs": "Megaliths (Religion tree, settled age)"},
]

# ================================================================ fame

## Fame is the score (era stars removed 4 Dec): each technology learned, each new age, wonders, founding a city.
const FAME_PER_TECH := 5
const FAME_AGE := 25
const FAME_WONDER := 30
const FAME_CITY := 20

# ================================================================ seasons

const SEASONS := [
	{"name": "Spring", "color": Color(0.55, 0.9, 0.45), "desc": "Animals give birth: game regrows 30% faster."},
	{"name": "Summer", "color": Color(1.0, 0.85, 0.35), "desc": "Plants regrow 30% faster."},
	{"name": "Autumn", "color": Color(0.95, 0.55, 0.25), "desc": "Fruits and nuts: gathering +20%."},
	{"name": "Winter", "color": Color(0.75, 0.88, 1.0), "desc": "No plant regrowth, gathering −40%, tundra and hills cost +1 movement, bands on the move lose 3 health from the cold (not with Hide Working)."},
]
