# Nomad phase — the Clan, camps and founding the village (updated 4 Dec 2026)

The tribe's people travel as the **Clan** (the civilian/settler unit). There are no permanent places in the nomad age: camps are pitched, not built — gear and knowledge are carried. Full rules of what is built in the game's `README.md`.

**Decided and built 3 Dec:** no camp levels, no fixed buildings in phase 1 (they wait for phase 2), only portable **equipment**, crafts replaced by 6 Paleolithic technologies, new founding requirements and raids redone. Outposts built the same day. **Built 4 Dec:** choosing the camp site Humankind style.

## The Clan
- The only starting units are the Clan and the generic **Hunter** (melee class), on two neighbouring hexes (decided 4 Dec). Warriors and scouts come later (Neolithic technologies Warbands and Trailcraft).
- The whole Clan merges into the permanent village when it is founded. Camp people are pooled.
- Population can be trained into units: **Train Hunter** at the camp (3 wood, 2 turns); a **War Chief** through the build queue (see `units/war-chief.md`). A unit that rejoins the Clan loses its experience.
- Small populations grow faster, large ones slower: the next person needs 8 + 2.4 × people + 0.3 × people² food surplus (`GROWTH_BASE`, `GROWTH_LINEAR`, `GROWTH_SQUARE` in `scripts/tribe.gd`). A camp on decent land goes from 2 to 10 people in about 40 turns. Births only happen while the tribe has a camp.
- **Graphics (decided 25 Nov):** always the same four figures — an elder with a staff, a woman, a man and a child — plus a travois with hides pulled by the man. Nobody carries weapons. The pin shows the tent symbol with the population as a number. Workflow and prompts: `art/graphics-prompts.md`.

## Camps
- One camp per tribe in the nomad age; only the Clan makes camp. The camp works its land (the camp hex and the 6 around it) automatically every turn; camps may not share land. The land teaches knowledge every turn (`knowledge/learning-and-research.md`).
- **Choosing the site (decided and built 4 Dec, Humankind style):** Make Camp [C] opens a picker. Hovering a hex outlines the 7 hexes a camp there would work (gold; red when the hex is taken) with a tent mark and the food per turn on the map; the hex info adds food per turn with the Clan's people on the land, worker places, materials from resources, what it teaches and the route. Clicking the Clan's own hex camps at once; clicking another hex sends the Clan there and it **makes camp when it arrives** (escorts on its hex follow). C again camps where the Clan stands; right-click or Esc cancels; a new move order cancels the planned camp. If the land is taken before the Clan arrives, it stops and says why.
- **Suggested sites (decided and built 4 Dec, Civ style):** all good camp sites on the visible map are marked (stars, number, strongest yields), every valid hex is tinted by stars, and a panel lists the best with food a turn, room for workers, materials, knowledge, faith, defence, fresh water, distance, pros and cons. The same rating chooses village sites with Found Settlement [F]; details in `overview/settlements.md`.
- **No camp levels (decided 3 Dec).** Camp → village, nothing in between. The camp screen shows a checklist "Ready to settle" (the 6 technologies, people, turns here).
- **Land view (built 3 Dec, on the map since 8 Dec):** the camp screen shows the 7 hexes Civ style on the map itself — food per turn from the people working each hex, materials, resource, worker places, what it teaches. Workers go hex by hex where the next one gets the most food; the player can **lock hexes** to have them worked first (cleared when the camp moves).
- **One kind of food (decided 7 Dec):** the land holds whole units of food (shown as icons, one per unit): grassland 8, forest 6, plains 5, hills 3, tundra 3, desert 1, rivers +2, food resources +2 to +4. **The camp only gathers; game comes from Hunters** hunting animals on the map. The kind of food only decides the heritage: Bison Range builds Martial, Salmon Run and Shellfish Beds Riverfolk, Horse Pasture Pastoral, the rest Agrarian; Hunters' kills build Martial.
- **The land runs out:** each worker takes up to 1 food a turn and gets 1.5 for it; a hex regrows 5 % of its maximum a turn (×1.3 by a river). No seasons (removed 7 Dec). A good camp of 5 people can mostly stay; 8–10 people run short after roughly 7–15 turns, so the Clan has to move on now and then.
- **Hunting Blind** (7 Dec): Hunters within 2 hexes of the camp +15 % hunt success; the Trapper slot gives +3 food (small game) and a little Martial heritage.
- The **fire pit** is the camp's centre: always there, not built. Its tier 2 (Stone Hearth) needs Fire Mastery.
- Breaking camp (B) packs the equipment; Travois makes packing faster and stops packed gear slowing the Clan.
- A camp with 4 or more pieces of equipment takes a turn to pack; none with a Travois.

## Equipment (built 3 Dec, replaces camp structures)
- Phase 1 has only **portable equipment**, unlocked by the Paleolithic technologies and paid with materials through the build queue. **Equipment gives an edge in the nomad phase only:** it is not needed to found the village and becomes nothing in phase 2 (left behind at founding; half its materials come back as starting stock, decided 3 Dec).
- **Tiers:** tier 2 needs level 2 in the heritage that goes with it (Hide Tents/Travois Wayfinding, Tool Kit Craft, Medicine Pouch/Storage Baskets/Grinding Stones Agrarian, Ritual Drum Spiritual, Fishing Nets Riverfolk, Hunting Blind Martial; the Stone Hearth needs Fire Mastery); tier 3 waits for the village. Each tier adds a worker slot (if it has slots) and makes effects 50 % stronger.

| Equipment | Unlocked by | Effect |
|---|---|---|
| Hide Tents | Hide Working | Births +25 % |
| Travois | Hide Working | Packed equipment doesn't slow the Clan; packing faster |
| Tool Kit | Stone Tools | Equipment costs 3 of each material (Stone Tools alone: 4); Toolmaker +1 flint |
| Medicine Pouch | Rituals | +5 healing; Healer, fewer deaths from wounds |
| Ritual Drum | Rituals | +1 Spiritual; Drummer +Spiritual and morale |
| Fishing Nets | Foraging | +2 food by a river; Fisher |
| Hunting Blind | Hunting & Tracking | Hunters within 2 hexes of the camp +15 % hunt success; Trapper +3 food |
| Storage Baskets | Foraging | Food store +25 % |
| Grinding Stones | Foraging | +1 food per Wild Wheat or Wild Grain in the land; Grinder +2 food |

**Fixed buildings moved to phase 2:** Drying Racks, Storage Pit, Knapping Site, Ancestor Stone, Watchtower, Palisade (to be designed freely as village buildings). Wonders: the Painted Caves need Rituals, Mammoth Bone Dwellings Hunting & Tracking, Göbekli Tepe Stone Tools and the Tool Kit at tier 2.

**Build queue (Civ style, built):** pressing Build or Upgrade pays the materials and puts the item in the queue; one item at a time. Work = the item's material cost (at least 3); each turn the camp puts in 1 work plus 1 per builder (up to 3, taken from the land). ✕ stops an item and returns all materials, as does breaking camp. Rivals build the same way. Constants `BUILD_BASE`, `BUILD_PER_BUILDER`, `BUILD_MIN`, `MAX_BUILDERS` (`main_state.gd`).

## Paleolithic technologies (built 3 Dec)
The old crafts are replaced by **6 technologies learned by doing**: Foraging, Hide Working, Hunting & Tracking, Stone Tools, Fire Mastery, Rituals. Effects and sources: `knowledge/learning-and-research.md`.

## Founding the village (end of phase 1)
- **Found Settlement (F)**, only by the Clan.
- **Requirements (decided and built 3 Dec):** **all 6 Paleolithic technologies**, **10 people**, the Clan camped for **3 turns** (`FOUND_CAMP_TURNS`) at least **4 hexes** from another settlement; **no outpost needed** (dropped 4 Dec). No requirement on equipment. **Found Settlement [F]** shows the best village sites on the visible map; clicking one sends the Clan there to camp, and after 3 turns it can found the village. The camp screen shows them as a checklist.
- Village lands = every hex within 2 (19 hexes); the Settlement sites lens rates them.
- Founding gives the free Neolithic technologies from heritage (`nomad-phase/heritage.md`) and shows the **end screen** (people trait, free technologies, fresh water, village lands, knowledge carried into the village, Fame) — phase 2 is not built yet. What carries over: `roadmap/todo.md`.
- Rivals follow the same rules.

## Raids
- Units next to another people's camp can raid it (chance shown first): food and materials, the victims move their camp with their equipment but **lose one piece**, must stay 3 turns again before founding, and relations drop.
- **Protection (built 3 Dec):** a people whose camp was raided, or whose Clan lost to raiders, can't be raided again for 8 turns (`RAID_PROTECT_TURNS`); the raid option and the odds badge say so. Defence comes from units (Fortify, escorts). Idea for later: a guard post as equipment.
- No conquest in the first age: raiding a camp forces it to relocate.

## Events
- About every 4–6 turns an event offers a choice (strangers, floods, sickness, the great herd and more). **Each event happens at most once per game for each people.**
- **The Elder's Choice** (at 8 people) picks the first famous person (War Chief, Overseer or Shaman) — **planned to be replaced by minister slots** (`government/ministers.md`); still in the game for now.

## Mid-phase (open)
Around turns 10–25 there is little to decide. With the new goal (all 6 technologies) the player seeks the actions a lagging technology needs ("we need Rituals — find a cave"), compares camp and village sites with the picker, locks hexes and claims land with outposts. More place-bound events still to come. Evaluate after playtesting.
