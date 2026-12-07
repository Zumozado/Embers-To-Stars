# Roadmap — open work and decisions (updated 8 Dec 2026)

What is left to do, in rough priority order. What has already been built is in `roadmap/built-log.md`. Decision: **game mechanics first, then the map is rebuilt in full 3D in Civ 4 style** (`art/map-graphics-plan.md`).

## Next steps (updated 4 Dec)
1. ~~Split main.gd~~ — done 29 Nov.
2. ~~Build the nomad-phase redesign decided 3 Dec~~ and ~~outposts~~ — built 3 Dec. Left: playtest the pacing.
3. ~~Decide the transition to phase 2~~ — decided 3 Dec (below); free technologies from heritage built 4 Dec.
4. ~~Six branches, next age, cost along the tree, era stars removed~~ — built 4 Dec.
5. **Design the village:** yields, buildings (incl. the fixed camp structures moved here), new villages, Public Works, indirect steering of learning before Writing.
6. **Build the village**, then Overseer, Council of Elders, Writing and the science minister, the other ministers.

## Decided 8 Dec: the camp screen is the map (built)
- Civ 5 style city view: the camera centres on the camp, its land is lit, the rest dimmed; minimap and map panels hidden; status left, build queue right, built equipment as named cards along the bottom; people with −/+ and focus buttons; Y hides the hex numbers. Picked from what Civ and Humankind players ask for (everything on one screen, a build queue, growth turns, names not only icons, breakdowns on hover) and against what they dislike (panels covering the map, states instead of numbers, missing information).
- **Phase 2:** arrows in the name banner to step between settlements, and an **overview of all settlements** (one of the most asked-for screens in Civ 7 and Humankind). The same screen serves camp, settlement and city.

## Decided 7 Dec: no seasons (built)
- Seasons removed; food uses the yearly average. Good and bad years could come back later as events.

## Decided 7 Dec: one kind of food (built)
- Food is one category on the land; the camp gathers, Hunters bring game; kind of food only matters for heritage. Open: fish and water hexes as a food source for camps (talked about 5 Dec).

## Decided 4 Dec: borders and influence (not built)
- **Influence** (one measure, not Fame), **first part built 4 Dec** (territory, border growth, attaching outposts, war weariness, independent tribes joining): borders grow hex by hex until they meet another border; never take others' land or cities; outposts claim at once and can be attached to a settlement; pressure changes politics (less resistance to annexation, war weariness for a people under your pressure that attacks you, relations); no recruiting other peoples' ministers (maybe espionage later). Buying hexes and the owning minister postponed. `overview/borders-and-influence.md`.

## Decided 4 Dec: site picker like Civ
- Make Camp and Found Settlement mark all good sites on the visible map with stars and yields; camps rated for now, villages with preliminary settled yields (food, production, science, faith, defence, fresh water, harbour, nearness). Built. Open: tune the preliminary yields when the village is designed; whether settlers later need an outpost; rivals choosing camp sites with the same rating.

## Decided 4 Dec: six branches, no pre-fill, cost along the tree
- **Six branches** (Food, Industry, Trade & Travel, Military, Knowledge, Society & Faith), one tree without a civics tree, 12–16 technologies per age; Slings merged into Archery, Dugout Canoes into Fishing (Neolithic 18), four Bronze merges (16). Built 4 Dec.
- **No 50 % pre-fill:** Neolithic technologies are learned in the village only; **heritage gives free ones at founding** (built 4 Dec). No age lock.
- Ministers have their own bonuses, not tied to branches. Every technology shows effect, how to learn it and what it unlocks (built).
- **Next age like Civ** (your age = your most advanced technology's age), **era stars removed** (Fame from technologies, ages, wonders, city), **cost rising along the tree** (100/100/250/500, +10 % per known technology in the branch, −20 % if a met people knows it). Built 4 Dec.

## Decided 3 Dec: one tree, learning by doing, camp without levels
- **One tree:** the 13 crafts are replaced by **6 Paleolithic technologies** learned by doing (Foraging, Hide Working, Hunting & Tracking, Stone Tools, Fire Mastery, Rituals), each with an effect in phase 1 and successors in the Neolithic. Only learning by doing until Writing; after Writing research as in Civ with a small bonus from doing. (`knowledge/learning-and-research.md`, `knowledge/tech-tree.md`)
- **Founding:** all 6 technologies + 10 people + the Clan camped for 3 turns + 4 hexes from another settlement (outpost requirement dropped 4 Dec).
- **Camp:** no Encampment/Village Site; fixed buildings (Drying Racks, Storage Pit, Knapping Site, Ancestor Stone, Watchtower, Palisade) move to phase 2; phase 1 has only portable **equipment** that gives an edge in the nomad phase and becomes nothing in phase 2. (`nomad-phase/camp-and-clan.md`)
- **Built 3 Dec:** raids redone (one piece of equipment lost, 8 turns of protection), every Paleolithic technology has sources on every map (life in camp, terrain, actions), "Furthest behind" hint. Pacing to check by playtesting (rivals found around turns 58–70). Heritage levels for equipment tier 2 built; half the equipment's materials come back at founding (decided). **Population can never be bought** (no trading materials for food or people, decided 3 Dec); materials go to equipment, tier 2, units, outposts and wonders.

## Decided 30 Nov: ages, calendar, settlements
- **Ages** with real names (Paleolithic, Neolithic, Bronze Age, Iron Age, Classical Antiquity, Middle Ages, Early Modern, Industrial, Modern, Information Age) and a **calendar in sync with history** (built; `overview/game-overview.md`). Next age: like Civ, no era stars (built 4 Dec).
- **Settlements** (`overview/settlements.md`): Outpost → Village → Town → City → Metropolis → Megacity, each step population + age/technology; no Hamlet; inhabitants shown; outposts built by military units to claim land (no longer needed to found the village, 4 Dec). Outposts built 3 Dec (no limit, 2 turns, destroyed when an enemy walks in, +25 % defence fortified); the ladder comes in phase 2.

## Decided 3 Dec: what carries over into phase 2
- **Technologies:** the Paleolithic ones are done; Neolithic ones start from zero in the village (4 Dec).
- **Heritage:** free Neolithic technologies — the strongest domain gives its technology fully learned, other domains at level 4 too, level 2–3 give +25 points (`nomad-phase/heritage.md`). **Built 4 Dec.**
- **Population:** the Clan's people become the village's population points (1 : 1), shown as inhabitants (about 50 per point in the Neolithic).
- **Units** carry over with their levels; the War Chief keeps its name for now. **Materials and food** carry over as the village's starting stock. **Equipment** is left behind, but **half its materials come back**. **Outposts** stay and keep their claim. **Fame** carries over as score. **Rivals** stay nomads until they found.
- **On screen:** the age screen, then a summary of what carried over, then the village view. Not built except the heritage technologies.

## Phase 2 design (open)
- **Village yields:** food, production and faith from the start? Culture? Gold only with Weights and Measures?
- **Population ladder:** decided 30 Nov (`overview/settlements.md`); thresholds to tune with village growth; inhabitants per population point per age to set.
- **Buildings:** which exist in the Neolithic (incl. the fixed camp structures moved from phase 1); equipment does not carry over (decided 3 Dec).
- **New villages:** Settlers trained from population move into an outpost (`overview/settlements.md`).
- **Public Works:** own labour pool (recommended) or the city's production queue? See `government/ministers.md`.
- **Overseer:** own minister slot (recommended name: Overseer, window "Public Works"); unlocked when the village is founded.
- Boats (decided 26 Nov, as in Civ): early boats stay on coast and lakes; only later boats cross deep water. Water depth already exists on the map.

## Nomad phase — remaining
- **Map and resources:** resource effects for the village ("city" values) only used in phase 2; herds that wander over time; early vs late founding (a clear head start for founding early); balance after playtesting (how much resources matter, are 3 turns enough).
- **Knowledge:** balance of land points after playtesting; Tally Marks thin, Mud-brick and Copper Working still one source each.
- **Mid-phase lacks decisions** (turns ~10–25). Since 3 Dec: chasing the lagging Paleolithic technology, locking hexes in the land view, outposts. Ideas: more goals on the map (exploration, quarries, sacred sites), more place-bound events, clan decisions. Evaluate after playtesting.
- **End screen is too thin:** has heritage, free technologies, fresh water, village lands and knowledge, but lacks score, history and how the rivals did. It should become the gate to phase 2.
- **Map (proposals 26 Nov, not decided):** grid off or as a setting; remembered terrain paler instead of darker; a map symbol for fortified/exploring units (like the shield in Civ); more lenses (resources, hunting); Overview could be extended (resources, comparison with rivals, sorting).

## Units and War Chief — remaining
- War Chief: own figure and portrait (uses the Hunter figure for now), AI that trains and uses War Chiefs, balance (cost, XP needs, supply numbers).
- Ranged phase and formations come with the first ranged units in the Neolithic.
- Weapons for the hunter (spear/club) and team colour on figures. The death animation is rendered but not hooked up.
- Orders not chosen 26 Nov but possible later: Sentry (wakes when an enemy is seen), Skip turn. AI rivals don't use Fortify yet.
- Open design questions: `units/combat-and-levels.md`, `units/war-chief.md`.

## Ministers, laws, knowledge — open questions
- Ministers: `government/ministers.md` and `government/minister-candidates.md` (candidate lists for Overseer and Intelligence, a third Mesopotamian diplomat, cost of switching, balance, fact checking).
- Laws: `government/laws-and-governments.md` (who handles laws before Interior, cost to change a law, cooldown, which governments to keep, numbers).
- Knowledge: `knowledge/learning-and-research.md` and `knowledge/tech-tree.md`.

## Graphics still missing
- Clan: the man (concept missing), the elder and the child (concepts exist; Meshy and Mixamo left; the elder's staff is added in Blender). Three Meshy downloads needed (10 free per month). Workflow and prompts: `art/graphics-prompts.md`.
- Animals: only the ibex (goat) is left. Deer, horse and wolf are done from Quaternius, bison and mammoth from Meshy with a rig built by code (30 Nov, `render_meshy_animal.py`); the goat uses the same flow (`art/graphics-prompts.md`).
- War Chief figure; buildings tiers 2 and 3. All icon sheets, terrain and water are done. Icons for technologies (about 15 per age).
- Sound and music (plan exists in Docs).

## Smaller things
- Events (14) repeat in a long phase: each at most once, or follow-up events.
- AI: simple use of stacks and escorts. Mesopotamia (Sumerians) is clearly fastest and may need per-civ balancing.
- A fixed balance script (growth, when villages are founded) run after every change. Save-file version numbers skipped for now (no save files exist, decided 29 Nov).
- Code: move functions that ended up in the wrong file after the split and reduce the declarations in `main_state.gd` (when needed).
- The cheat console doesn't disable achievements — should it, or should cheats need to be switched on in the settings?
- Collaboration with a friend: private GitHub repo **done 5 Dec** (github.com/Zumozado/Embers-To-Stars, .gitignore, CLAUDE.md, docs/). Git LFS not used (uploads were blocked from the cloud session); migrate later if the repo grows. Still to export into docs/: art/*, government/*, units/*, marketing/*.
