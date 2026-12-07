# Nomad phase — map and resources (updated 7 Dec 2026)

The nomad phase is the hunt for the best place to settle. Direction (23 Nov): a resource map as in Civilization — but unlike Civ the first city's site isn't random and searching isn't punished. The nomad phase should leave room for tactical choices of where the first village goes, which needs bigger differences between sites and resources.

## Decisions
- The village's radius is 2 hexes (19 hexes) (23 Nov).
- Hidden resources are revealed by heritage, as technology reveals resources in Civ (23 Nov).
- **Site picker like Civ (4 Dec):** Make Camp and Found Settlement mark all good sites on the visible map with stars and their yields; one rating for camps, villages and later cities (`overview/settlements.md`).

How resources work and where to change them: everything except the placement rules and effects in code is changed in **`scripts/game_data.gd`**, in the `RESOURCES` table. Change the number, save, start a new game.

## 1. Three kinds of resources
| Kind (`kind`) | What it does in the nomad age | Examples |
|---|---|---|
| **food** | The hex holds more food for good (`food`); its kind only decides the heritage (`herit`: Martial, Riverfolk, Pastoral, otherwise Agrarian). | Bison Range, Salmon Run |
| **material** | A camp within 1 hex gets the material every turn (`mat`, `amount`). | Old Timber, Flint Bed |
| **special** | A camp within 1 hex gets morale (`morale`) or healing (`heal`) every turn. Joy and trade in phase 2. | Salt Flat, Healing Herbs |

Every resource also has a **village value** (`city`): what the village gets from the hex if it lies in the village lands (2 hexes). Today it is used in the village site rating (food, production, faith) and saved with the village; the effect comes in phase 2. Resources also teach knowledge to a camp nearby (see `knowledge/learning-and-research.md`).

## 2. All 17 resources
Count = on a normal map (42×28); scaled with map area. Cluster = at most this many in one group.

| Resource (id) | Kind | Where | Count / cluster | Nomad effect | Village (phase 2) | Hidden until |
|---|---|---|---|---|---|---|
| Bison Range (`bison_range`) | food | grassland, plains | 7 / 2 | +3 food (Martial) | +2 food | — |
| Salmon Run (`salmon_run`) | food | river hex | 6 / 2 | +4 food (Riverfolk) | +2 food | — |
| Shellfish Beds (`shellfish`) | food | coast | 6 / 2 | +3 food (Riverfolk) | +2 food | — |
| Berry Thicket (`berry_thicket`) | food | forest, grassland | 6 / 2 | +3 food | +1 food | — |
| Wild Wheat (`wild_wheat`) | food | grassland, plains | 5 / 3 | +4 food | +3 food | Agrarian 2 |
| Old Timber (`timber`) | material | forest | 7 / 2 | +1 wood/turn | +1 production | — |
| Reed Bed (`reed_bed`) | material | river hex | 6 / 2 | +1 fiber/turn | +1 production | — |
| Flint Bed (`flint_bed`) | material | hills, desert, plains | 6 / 2 | +1 flint/turn | +1 production | — |
| Ochre Pit (`ochre_pit`) | material | hills, desert | 4 / 1 | +1 ochre/turn | +1 faith | — |
| Clay Bank (`clay_bank`) | material | river hex | 5 / 2 | +1 clay/turn | +1 production | — |
| Obsidian (`obsidian`) | material | hills | 3 / 1 | +2 flint/turn | +2 production | Craft 2 |
| Copper Ore (`copper`) | material | hills, desert | 3 / 1 | none (yet) | +2 production | Craft 3 |
| Salt Flat (`salt`) | special | desert, plains | 3 / 1 | +1 morale/turn | +1 joy, +1 trade | Wayfinding 1 |
| Amber (`amber`) | special | forest, grassland, coast | 2 / 1 | +1 morale/turn | +1 joy, +1 trade | — |
| Bright Shells (`shells`) | special | coast | 3 / 1 | +1 morale/turn | +1 joy | — |
| Healing Herbs (`healing_herbs`) | special | forest, hills, grassland | 4 / 1 | units within 1 hex of the camp heal +5/turn | +1 health | Spiritual 1 |
| Horse Pasture (`horse_pasture`) | special | grassland, plains | 3 / 1 | +2 food (Pastoral) | +1 food, +1 production | Pastoral 2 |

## 3. Placement (at map creation)
1. Resources are placed in the order of `RESOURCE_ORDER` (the first in the list pick hexes first).
2. For each resource random fitting hexes are chosen. Each hit becomes the centre of a small cluster: up to `cluster − 1` more within 2 hexes (50 % chance per fitting hex), until the count is reached.
3. A hex fits if it is **passable** (not water or mountain), has no place/natural wonder or other resource, and meets the resource's needs: `terrains` (terrain must be one of these), `river: true` (hex must have a river), `coast: true` (hex must border water).
4. A hex has at most **one** resource. Food resources add their food to the hex's maximum directly.
5. Order of placement: places (POI), then natural wonders, then resources, last curiosities and loose materials. Code: `_place_resources` and `_res_fits` (`main_world.gd`).

## 4. Hidden resources
- A resource with `reveal: [heritage, level]` is on the map from the start but invisible, and gives nothing, until the tribe's heritage reaches the level (like iron in Civ).
- When revealed, a news item says how many already lie on the explored map.
- Code: `_res_known` and `_check_reveals`.
- Reveals: Wild Wheat (Agrarian 2), Obsidian (Craft 2), Copper (Craft 3), Salt (Wayfinding 1), Healing Herbs (Spiritual 1), Horse Pasture (Pastoral 2).

## 5. Effects in the game
- **Camp:** every turn a camp gathers from all known resources within 1 hex (`_resource_camp_turn`): materials to the store, morale, healing.
- **Food (7 Dec: one kind):** food resources raise the hex's food permanently; the camp gathers it, Hunters get game from animals on the map.
- **Site rating (4 Dec, replaces the old City sites score):** camps and villages are rated with `_settle_rating` — food, production, science, faith, defence, fresh water, harbour, nearness — with preliminary village yields per terrain (`SITE_YIELDS`), places (`SITE_POI`), natural wonders (`SITE_WONDER`) and resources' village values. Stars: 3 ≈ best 25 %, 4 best 10 %, 5 best 3 % (`SITE_STAR_*`, `CAMP_STAR_*` in `main_state.gd`). The Settlement sites lens, the site picker and the rivals all use it. Details: `overview/settlements.md`.
- **Founded village:** the resources in the village lands are saved with the village (shown on the end screen).
- **Map:** known resources are shown as round badges (`art/icons/resources/<id>.png`); the name shows on hover.

## 6. Places and natural wonders
- **Places (POI):** Sacred Grove (+10 Spiritual when found, +1 Spiritual/turn camped nearby), Painted Cave (+8 Spiritual; +0.5 Craft/turn), Flint Quarry (+8 Craft; +1.5 Craft/turn), Mineral Spring (+1 population, +3 Spiritual), Wild Grain Fields (+4 food; +6 Agrarian).
- **Natural wonders,** one of each per map: Great Waterfall (+12 Spiritual; +1.5/turn camped nearby; village +3 food, +2 faith), Hot Springs (+1 population, +8 Agrarian; +1/turn; village +1 growth, healthy winters), Elder Oak (+8 Spiritual; +1 Craft/turn; village +2 wood, +1 joy).
- **Curiosities:** one-off pickups (Berry Bushes, Mushroom Ring, Bird Nests, Wild Honey) collected by walking onto the hex: food and a little heritage.

## 7. Loose materials (not resources)
Besides resources, loose materials are scattered (`MATERIALS` in `game_data.gd`, field `count`): flint, wood, fiber, ochre, clay. They are picked up **once** when a unit enters the hex (+3, Mesopotamians +6 clay) and then disappear. Resources are permanent.

## 8. How to change
| You want … | Change in `scripts/game_data.gd` → `RESOURCES` |
|---|---|
| more/fewer of a resource | `count` |
| bigger/smaller groups | `cluster` (1 = always alone) |
| where it can appear | `terrains`, `river`, `coast` |
| food bonus | `food` (whole numbers), `herit` (heritage the food builds) |
| material per turn | `mat` (which material), `amount` |
| morale or healing | `morale`, `heal` |
| hidden / visible from start | add or remove `reveal: ["heritage", level]` |
| village value in phase 2 | `city` (food, production, faith, joy, trade, health) |
| text in the game | `name`, `desc` (written by hand — update when numbers change) |
| new resource | new row in `RESOURCES` + id in `RESOURCE_ORDER` + badge `art/icons/resources/<id>.png` |

Other places:
- How far a camp gathers (1 hex): `_camp_area`.
- Village radius (2 hexes): `VILLAGE_RADIUS` in `game_data.gd`.
- Site rating weights: `_settle_rating` (`main_camp.gd`); preliminary yields `SITE_YIELDS`, `SITE_POI`, `SITE_WONDER` (`game_data.gd`).
- Map size scaling: count × (map width × height) / (42 × 28).

## Open
- Resource effects for the village ("city" values) only used in phase 2.
- Herds that migrate with the seasons.
- Early vs late founding: a clear head start in phase 2 for founding early.
- Balance after playtesting: how much do resources matter, are 3 turns enough?
