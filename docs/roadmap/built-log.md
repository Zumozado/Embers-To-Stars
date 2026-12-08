# Roadmap — built log

What has been built in the game, newest first. Rules are described in the game's `README.md`; design in the mechanic documents.

## 8 Dec 2026
- **Camp screen on the map (Civ 5 style):** the drawn camp scene (equipment in a ring, people dragged to slots) is replaced by the map: the camera zooms in on the camp, its 7 hexes show food per turn, materials and worker places (click locks a hex, the camp hex frees all locks, Y hides the numbers), the rest of the map is dimmed and the minimap and map panels are hidden. Left: status with turns (food, how long the land lasts, growth, morale, production), Ready to settle, People (−/+, focus buttons), This camp teaches. Bottom: a card per built piece of equipment (picture, tier, effect, workers −/+) and the wonder. Right: Train, the build queue (Up moves an item earlier), Build, Upgrade, Wonders, Unlocks later.

## 7 Dec 2026
- **Seasons removed:** no season per turn any more (a turn covers decades early on). Regrowth (5 %) and gathering (1.5 food a unit) use the yearly average; no winter movement cost, cold damage, frost tint or season item in the top bar. The Harsh Winter stays as an event. Help topic Seasons became Calendar.
- **One kind of food:** the land holds whole units of food instead of game and plants (grassland 8, forest 6, plains 5, hills 3, tundra 3, desert 1, rivers +2); the camp only gathers, game comes from Hunters. The kind only decides heritage (Bison Range Martial, fish Riverfolk, Horse Pasture Pastoral, else Agrarian). One food icon per unit on the map. Regrowth 5.5 % a turn. Hunting Blind now helps Hunters near the camp (+15 % hunt success). Hunting & Tracking learned a bit more from camp life and plains/tundra so rivals still learn it. Rivals found around turns 50–68 in headless runs.
- **Tests in the repo:** `tests/` holds the headless and screenshot test scripts (pacing, depletion, site picker, borders, knowledge screen).

## 5 Dec 2026
- **GitHub:** the project is in the private repo Zumozado/Embers-To-Stars with `.gitignore`, `CLAUDE.md` (standing wishes, code layout, testing) and the design docs under `docs/`.
- **Camps run out of food:** land regrowth lowered (game 2 %, plants 4.5 % of the maximum a turn, ×1.3 by a river; was 4 % / 6 %, ×1.5). A good camp of about 10 people now runs short after roughly 10–25 turns, 5 people can mostly stay; poor land much faster. Before, good land never ran out.
- **Bigger difference between game and plants per terrain:** grassland 1.5 / 6.5, plains 6 / 1.2, forest 4 / 4, hills 2.5 / 1.5, tundra 4.5 / 0.4, desert 0.8 / 0.5. Game feeds more but comes back slowly, plants feed less but steadier (not in winter).
- **Rivals** leave worn-out land to find fresh land before settling. Rivals found around turns 51–70 in headless runs.

## 4 Dec 2026
- **Borders and influence (first part):** territory from outposts (radius 1 at once) and villages (radius 2); no camping, founding or outposts on others' land; villages make influence and their borders grow hex by hex until they meet another border; own outposts touching a border are attached; influence pressure gives war weariness to a people raiding someone whose influence it is under and lets independent tribes join a people after 10 turns of strong pressure; borders drawn in each people's colour, hover and Overview show land and influence. `overview/borders-and-influence.md`.
- **Renamed:** Establish Village → **Found Settlement [F]**, City sites lens → **Settlement sites**, panel "Best settlement sites"; the rating kind is "settlement". A founded place is still a Village.
- **Site picker like Civ over the whole visible map:** Make Camp [C] and Found Settlement [F] tint every valid hex by stars and mark all good sites (number, stars, strongest yield icons, fresh water/hill); a panel lists the best with values, pros and cons. Camps are rated over 7 hexes for what the Clan gets now, villages over 19 hexes with preliminary yields: food, production, science, faith, defence, fresh water, harbour, others close. The Settlement sites lens and rivals use the village rating (`_settle_rating`, `_settle_scan`). Replaces the three nearby suggestions built earlier the same day.
- **No outpost needed to found the village;** rivals no longer build one before founding.
- **Suggested camp sites:** Make Camp numbers up to three better sites within three turns on the map and lists their advantages in a panel (food, room, what they teach, materials, water, places, outpost) next to the current spot; Show / Camp here buttons.
- **Start:** the Clan and the Hunter start on two neighbouring hexes.
- **Choosing the camp site (Humankind style):** Make Camp [C] opens a picker; hovering a hex shows the land a camp there would work (gold/red outline, tent mark, food on the map) and its food, worker places, materials, teachings and route; clicking another hex sends the Clan there and it makes camp on arrival (escorts follow); C again camps here, right-click/Esc cancels.
- **Six branches in the tree:** Food, Industry, Trade & Travel, Military, Knowledge, Society & Faith, with their own colours on the Knowledge screen, the lens and the floating text. Slings merged into Archery and Dugout Canoes into Fishing (their sources moved over): 18 Neolithic technologies.
- **No pre-fill:** Neolithic technologies gain nothing before the village; the camp screen, the land view and the lens show only Paleolithic sources until founding.
- **Free technologies from heritage at founding:** the strongest domain's technology and every domain at level 4 learned at once, level 2–3 give +25 (`HERITAGE_TECH`, `_heritage_techs`); shown on the end screen and in the log.
- **Every technology shows effect, how to learn it and what it unlocks** in the tooltip (all Neolithic technologies got a "how to learn" line), plus its current cost.
- **Ages like Civ:** your age is the age of your most advanced technology (`Tribe.age`); a new age shows the age screen and gives 25 Fame.
- **Era stars removed:** Fame comes from technologies (5 each), ages, wonders and founding; the Timeline tab is now "Fame" (age, technologies, ranking); achievement "Star of the Age" → "Keepers of Lore" (10 technologies). Fixed a crash in the Timeline from two removed achievements still listed.
- **Cost along the tree:** 100/100/250/500 then ×1.8 per age, +10 % per known technology in the same branch, −20 % if a met people knows it; gains are scaled so the meter still shows %. Nomad pacing unchanged in headless runs (rivals found turns 60–65).

## 3 Dec 2026
- **Nomad phase redesigned (one tree, learning by doing):** the 13 crafts are gone; **6 Paleolithic technologies** (Foraging, Hide Working, Hunting & Tracking, Stone Tools, Fire Mastery, Rituals) fill by doing and work at once when full; the Neolithic technologies stopped at 50 % until the village (removed 4 Dec). Sources on every map: life in camp, terrain, resources, actions (hunts, wolves, taming, building, breaking camp, burying the dead), finds, events; each learned technology gives +8 heritage. Details: `knowledge/learning-and-research.md`.
- **Camp without levels:** Encampment and Village Site removed. Only portable **equipment** (9 pieces, new Storage Baskets and Grinding Stones), unlocked by technologies; tier 2 needs heritage level 2, tier 3 waits for the village. Fixed buildings moved to phase 2. `nomad-phase/camp-and-clan.md`.
- **Founding:** all six Paleolithic technologies + 10 people + 3 turns camped on the spot + an own outpost there.
- **Outposts:** Build Outpost [U] for military units (2 turns, free, no limit), claims radius 1 (no rival camps or outposts nearby), destroyed when an enemy walks into an empty one or beats its defenders, +25 % defence fortified on it; stakes and banner on the map, checklist item on the camp screen; rivals build one on their camp's hex before founding.
- **Raids:** a raided camp moves with its equipment but loses one piece; 8 turns of protection after a raid.
- **Land view on the camp screen:** the camp's 7 hexes with food per turn, materials, resources, worker places and what each teaches; the land is now worked hex by hex, and clicking a hex locks it (worked first).
- **Interface:** Knowledge [K] with a Paleolithic column and a "Furthest behind" hint; checklist on the camp screen; the drawer's Crafts tab became Knowledge; cheat `learn`. "Village Age" renamed Neolithic everywhere. Rivals found around turns 58–70 in headless runs. Old scripts in `source/backup_2026-12-03_redesign/`.

## 30 Nov 2026
- **Calendar in sync with history** (12,000 BCE start, years per turn by age), turn counter above End Turn, age screen when the village is founded, unknown strategic resources shown as "?".
- **Combat preview:** win/lose chance above animals and rival camps for the selected unit.
- **Bison and mammoth** from Meshy, rigged and animated by code (`source/blender/units/render_meshy_animal.py`); deer, horse and wolf from Quaternius (28 Nov).
- **UI fixes:** the unit panel grows upwards, the stack bar sits above it and stops at the Civilization panel (cards scroll sideways), the build-queue row no longer wraps letter by letter.

## 27–28 Nov 2026
- **Build queue** in the camp (Civ style, builders), **camp banner**, **unit groups** that act as one (G / Shift+G), slower **population growth** (2 → 10 in about 45 turns), **hunt distance loss** (meat has to reach the Clan), **Riverfolk** heritage and the **canoe**.
- River mouths drawn fully in code (the river widens with sandbanks, shallows and a sand bar; the shore opens into water). Painted mouth images and the pale plume removed.
- Mountains (12), forests (taiga, broadleaf/mixed, jungle) and hills (12) as sprites, one per hex, chosen by climate (snowy next to tundra, dry next to desert).

## 29 Nov 2026
- **main.gd split into ten files** with unchanged behaviour (chain `main_state` → `main_world` → `main_knowledge` → `main_units` → `main_camp` → `main_ai` → `main_events` → `main_ui` → `main_draw` → `main`). Tested headless in Godot 4.7.1: all scripts parse, rule tests, 120 turns of AI play, save and load. Full old main.gd in `source/backup_2026-11-29_split/main.gd`.
- **Knowledge (technology meters) in the nomad age:** the camp's land, actions, finds and events fill the Neolithic technologies (replaced 3–4 Dec). Knowledge screen [K], Knowledge lens (4), "This camp teaches" on the camp screen and on hover, floating text, knowledge listed on the end screen. Rivals learn by the same rules.
- **Unit levels without a tree:** each star +5 % attack and defence, +10 % health; XP 10/25/45. The promotion tree and the Promotions button are gone.
- **Stack combat:** the whole stack fights (hunts, wolves, raids), wounds are spread, everyone gains XP, the loser falls back a hex (escorts by the Clan stay). Against other peoples ±10 % per own/enemy stack next to the fight.
- **Supply:** −2 % per hex beyond 5 from the Clan (max −10 %), −5 % more and half healing in another people's land. Shown in the unit panel.
- **War Chief (Leader):** trained at the camp through the build queue (4 hide, 4 bone, 2 flint). Takes no stack slot, doesn't fight, 1 food a turn, +25 % XP for its stack. Always called War Chief in the nomad age. 6 levels, skill tree of 4 branches × 3 steps (Skills button); Command branch Rally → Drill → Retinue. Dies only alone or when its whole stack is destroyed. AI doesn't train War Chiefs yet. Old scripts backed up in `source/backup_2026-11-29/`.

## 26 Nov 2026
- **Terrain textures:** seven painted, seamless textures from ChatGPT (1024 px) in `art/terrain/`, blended softly without hex lines (`shaders/ground.gdshader`). Old Blender textures in `source/terrain_old/`.
- **Water:** seamless texture (`art/terrain/water.png`) with a slowly sliding second copy for moving waves. No glitter or white dots (removed on request).
- **Water depth as in Civ:** coast (light turquoise), ocean (dark blue, no land within 1 hex) and lakes (closed waters of at most 12 hexes, always shallow). Soft coast–ocean transition, shown on hover and on the minimap. Saved per hex as `deep`/`lake`; `is_deep_water(hex)` in the code.
- **Rivers:** the same water texture, lighter, soft wet banks and irregular meanders; the black lines where rivers meet are gone.
- **Lenses by the minimap (Civ 6):** the Lenses button on top of the minimap (or M); 1/2/3/4 pick City sites, Diplomacy, Movement, Knowledge (Knowledge added 29 Nov).
- **Civilization panel [T]** (was Tribe): headed by the people's name, works in every age.
- **Shared style** in `scripts/ui_theme.gd` with margins everywhere.
- **Cheat console** (§, ` or F12): see the whole map, materials, units, levels, buildings, heritage, technologies, turns, events and more.
- **Orders as in Civ** (military units): Fortify (R) replaces Rest (the Clan keeps Rest) — +25 % defence after 1 turn, +50 % after 2, heals like resting, doesn't ask for orders; Fortify until healed (Shift+R); Auto explore (E) for Hunter, Scout and Warrior, stops on enemies/wolves, below 50 % health or on finds; Wait (Z); Disband with confirmation. A new order cancels fortify and explore. Escort: hunters on the Clan's hex defend it.
- **Unit pins** with white symbols in `art/icons/units/`; all 17 resource badges done.

## 25 Nov 2026
- **Hunter graphics:** Meshy → Mixamo → Blender scripts in `source/blender/units/` → sprite sheets in `art/units/` (idle, run, attack, death in 6 directions + portrait).
- **One figure per unit in the stack** (formation for 1–5), facing the walking direction, running when moving, attacking when hunting. The Clan's escort stands beside the Clan.
- **Stack cards:** portrait and 0–3 stars per unit in the stack bar and on the card under the hex; only the pin and a health bar above the figures.
- **Classes as in Civ:** Hunter and Warrior = Melee, Scout = Recon.
- The Clan's woman (100K polygons, smooth shading) with walk and idle in 6 directions and a portrait; the Clan group drawn with the travois behind the man.
- 14 building images for the camp screen (`art/structures/<id>_1.png`).
- Map icons: yields, materials, resources, unit pins; places, natural wonders and curiosities as sprites (`art/icons/`, `art/sprites/`).

## 23 Nov 2026
- **Resource map version 1:** 17 resources in clusters (food, material, special), hidden resources revealed by heritage, one of each natural wonder per map, the Settlement sites lens (0–5 stars over the village lands, the best ~2 % get five stars), village lands saved with the village and shown on the end screen. Rivals rate sites the same way and mostly picked 4–5-star sites in tests. Details: `nomad-phase/map-and-resources.md`.

## Earlier
- Start screen background, logo and app icon (`art/brand/`).
- Mixamo files moved from the project root to `source/mixamo/`.
