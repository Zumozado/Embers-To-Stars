# From Embers to Stars — Nomad Age PoC

A playable proof of concept of the nomad age of *From Embers to Stars* (working folder name: Civlike PoC), inspired by Humankind's Neolithic era and Civ-style movement. Design notes and decisions live in the claude.ai project "Civilization like game" (start at `overview/game-overview.md`; open work in `roadmap/todo.md`).

## How to run
1. Install **Godot 4.3+** (standard version, not .NET): https://godotengine.org/download
2. Open Godot → **Import** → select `project.godot` in this folder.
3. Press **F5** (Run Project). The game opens on the **start screen**.

## Start screen
- **Title page:** the full title painting with logo and title, and a menu along the bottom: **Continue** (the autosave, when there is one), **New Game**, **Load Game**, **Settings**, **Achievements** and **Quit**.
- **New Game** opens the setup page below (Back or Esc returns to the title page).
- **Civilization and leader:** Egypt, Mongols, Norse or Mesopotamia, each with a nomad perk, a starting heritage (+10), a start bias, and two leaders with their own bonus.
- **Opponents:** 1–3 rival civilizations; each slot random or a chosen civilization.
- **Difficulty:** Wanderer, Hunter, Chieftain, Legend — affects animal danger, rival food, wolves and how many independent tribes start hostile.
- **Map type:** Continents, Pangaea, Great Rivers, Highlands, Frozen North. **Map size:** Small, Medium, Large (2 / 4 / 6 independent tribes).

| Civilization | Nomad perk | Leaders |
|---|---|---|
| Egypt | Free river crossings; river camps regrow land twice as fast | Ramesses II (+50% heritage from points of interest) · Hatshepsut (double food from curiosities, better trades) |
| Mongols | Herds never slow you; taming always succeeds | Genghis Khan (+1 strength, easier tribute) · Kublai Khan (+1 vision, others like you more) |
| Norse | Tundra and forest cost 1 less; double Wayfinding | Harald Hardrada (hunts +50% food, fewer wounds) · Leif Erikson (+1 movement, start area revealed) |
| Mesopotamia | Double clay; each Paleolithic technology gives +5 Craft; first equipment costs 3 | Gilgamesh (half wounds from dangerous prey) · Hammurabi (+1 person, +10 morale) |

## Goal
Lead your tribe (blue) through the wild, learn the **six Paleolithic technologies**, grow to **10 people**, pick the best spot and **establish a permanent village** there (after 3 turns camped on it). That ends the nomad age.

**Growth:** small clans grow quickly (a person costs less food to raise, and clans under 6 people get a growth bonus), while large ones need more and more food for each new person. The next person needs 8 + 2.4 × people + 0.3 × people² food surplus (`GROWTH_BASE`, `GROWTH_LINEAR`, `GROWTH_SQUARE` in `scripts/tribe.gd`): a camp on decent land goes from 2 to 10 people in about 40 turns. **Rivals follow the same rules:** they learn by doing, build equipment from their own materials, and can only establish their village with all six Paleolithic technologies and 10 people. Raiding a rival camp sets its camp level back to zero.
How you got there decides your **heritage**, which turns into founding bonuses and a people trait.

## Resources and the search for a village site
The nomad age is a search for the best place to settle. Unlike Civilization, your first village is not placed for you, and looking around is not punished.
- **Map resources** (Civ-style, in small clusters): **food** (round badge: Bison Range, Salmon Run, Shellfish Beds, Berry Thicket, Wild Wheat), **materials** (square: Old Timber, Reed Bed, Flint Bed, Ochre Pit, Clay Bank, Obsidian, Copper Ore; a camp within 1 hex gathers them every turn) and **special** (diamond: Salt Flat, Amber, Bright Shells, Healing Herbs, Horse Pasture; morale or healing while camped nearby, joy and trade later).
- **Hidden resources** appear when knowledge grows, like iron in Civ: Wild Wheat (Agrarian 2), Obsidian (Craft 2), Copper (Craft 3), Salt (Wayfinding 1), Healing Herbs (Spiritual 1), Horse Pasture (Pastoral 2). A news item says how many are already on your map.
- **Natural wonders**, one of each per map: Great Waterfall (by a river), Hot Springs, Elder Oak.
- **Village lands** = every hex within **2** of the village (19 hexes). They become the village's own in the settled age. The **Settlement sites** lens rates each hex 0–5 ★ over its lands with the village rating (food, production, science, faith, defence, fresh water, harbour, rivals nearby) and outlines the lands of the hex under the mouse. The founding summary lists what your lands hold.
- Rivals judge sites the same way and race you to the good ones.
- Resource ids, yields and reveal rules live in `GameData.RESOURCES`; icons can be replaced via `art/icons/resources/<id>.png` (see `art/README.md`).

## Movement (Humankind / Civ style)
- Each band has **4 movement points** per turn (3 with more than 6 herd animals).
- **Terrain decides how far you get:** grassland, plains, tundra = 1 · forest, desert = 2 · hills = 3 · water and mountains are impassable.
- A band that hasn't moved this turn can always take one step, however rough the hex.
- Select a band, then **right-click (or left-click) any explored hex**. The route is planned automatically; numbered rings show where each turn ends. Long routes continue on their own over the next turns.
- The white outline shows how far the selected band can get **this turn**.
- **Rivers** run along the hex edges. Crossing one costs **+2 movement**. River land is fertile (+2 food, faster regrowth) and a city by a river gets fresh water.
- **Esc** cancels a band's route.

## Water: coast, ocean and lakes

Water comes in three kinds, as in Civ, shown when you hover a water hex:
- **Coast (shallow water):** water next to land. Light turquoise.
- **Ocean (deep water):** water with no land within 1 hex. Darker blue.
- **Lake:** a small enclosed water (12 hexes or fewer), always shallow.

No unit can enter water in the nomad age. The split is there for boats later: early boats will keep to the coast and lakes, and only later boats can cross the ocean. In code: `is_deep_water(hex)` and the `deep` / `lake` values on each water hex.

## Orders and turns
- When a band is done, the game jumps to the next band still waiting for orders.
- A band is done when it has used its movement, is walking a route, has camped **and** worked, is fortified, or you pressed **Wait (Z)**.

**Standing orders for military units** (Hunter, Scout, Warrior), as in Civ. They last from turn to turn until you give the unit another order (moving it, or any other order, ends them):
- **Fortify (R):** the unit digs in. Defence +25 % of its strength after 1 turn, +50 % after 2. It heals like resting (+25 a turn) and no longer asks for orders. Fortify replaces Rest for military units; the Clan still has **Rest (R)**.
- **Fortify until healed (Shift+R):** the same, but the unit wakes up by itself at full health.
- **Auto explore (E):** the unit walks towards unexplored land every turn by itself. It stops and asks for orders when an enemy (a rival or a hostile tribe) or wolves come into sight, when it drops below 50 % health, when it finds a place, natural wonder, curiosity or rare special resource, or when nothing more can be reached. Whatever is already in sight when you give the order doesn't stop it.
- **Wait (Z):** does nothing this turn.
- **Disband:** dissolves the unit after a confirmation; its people go back to the Clan.
- The Overview (O) shows each unit's state: Fortified, Healing, Exploring, En route …
- **End Turn only works when every band is done.** Until then the button reads *Next Band (n)* and takes you to the next one.

## Controls
| Action | Input |
|---|---|
| Select band / cycle a stack | Left-click your band · Tab = cycle all bands |
| Move | Right-click or left-click a hex |
| Make camp (pick the site) / break camp | C / B |
| Open the camp screen | Click your Clan · Enter (Esc to close; Y there hides the hex numbers) |
| Train Scout / Warrior | V / N |
| Tame adjacent horses or goats | Y |
| Split band | X (half the people form a new band) |
| Stack units | Move a unit onto another of yours (up to 3 per hex); they still act on their own |
| Group the units on a hex (act as one) · split the group | G · Shift+G (Take out: click a unit's card, then Take out) |
| Select several in a stack | Ctrl/Shift-click the cards in the stack bar at the bottom |
| Units back into the camp | "Join the Clan" in the stack bar |
| Found city | F |
| End turn | Space |
| Rest (the Clan, heal +25) · Fortify (military units) | R |
| Fortify until healed | Shift+R |
| Auto explore | E |
| Wait (do nothing this turn) | Z |
| Disband a unit | Disband button in the unit panel |
| Skill tree of the selected War Chief | Skills button in the unit panel |
| Speed up animations | Hold Shift |
| Pan the map | Drag with left or middle mouse button · move the mouse to the screen edge · WASD / arrows |
| Zoom | Mouse wheel (zooms towards the pointer) |
| Jump on the map | Click or drag on the minimap (bottom left) |
| Centre on selected band | Q |
| Timeline & achievements | L |
| Build outpost (military unit) | U |
| Lenses (list on top of the minimap) · Settlement sites / Diplomacy / Movement / Knowledge | M · 1 / 2 / 3 / 4 |
| Knowledge screen (technology meters) | K |
| Civilization panel (heritage, camp, knowledge, chronicle) | T |
| Overview (units, peoples) | O |
| Help | F1 or H |
| Cancel a route | Backspace / Delete |
| Game menu (save, load, settings) | Esc |

## Health and hunting
- Each band has **100 health** (bar above the band when wounded). Wounded bands fight worse.
- Hunts and wolf attacks cause wounds. Dangerous prey (bison, wolves, mammoths) can wound even when the hunt succeeds. Below 30 health the band loses a person; a rare critical failure can also kill someone.
- **Hover an animal** to see the success chance, expected wounds and the risk of losing someone.
- Healing per turn: **Rest (R)** +25 (the band stays put) · in camp +15 · while walking +5.
- Animals flee 1 hex, and only when you're right next to them.

## Heritage levels
Each heritage fills its own bar: **Lv 1 at 25 points, Lv 2 at 60, Lv 3 at 120, Lv 4 at 200**. Every level gives a bonus straight away (nomad age only) — see the Heritage tab. The highest heritage (★) becomes your people trait when you establish the village; others at Lv 2+ give smaller founding bonuses.

There are **7 heritages**: Martial (hunting), Pastoral (herding), Agrarian (gathering), Wayfinding (exploring on land), **Riverfolk** (water), Spiritual (sacred places) and Craft (toolmaking).

**Riverfolk** (added 28 nov) is the nomad age's water heritage and grows into **Seafaring** in later ages.
- **Grows from:** a camp by water (river, lake or coast in its area) +0.3 a turn, each fisher in the Fishing Nets +0.5, each known Salmon Run or Shellfish Beds in the camp's area +0.6; ; and events: The Flood (fertile outcome), **The Great Fish Run** (camp by a river) and **A Whale on the Shore** (camp by the sea). Constants `RIVERFOLK_CAMP`, `RIVERFOLK_FISHER`, `RIVERFOLK_FISH_RES` in `main_state.gd`.
- **Levels:** 1: +25 % food from Fishing Nets and +1 food a turn for a camp by water · 2: rivers cost only +1 to cross (as Rafts) · 3: river and shore hexes cost 1 movement · 4: **Canoes** can be built.
- **Fishing Nets now work at any camp by water** (river, lake or coast), not only by a river.
- **Wayfinding** keeps exploring on land; its level 3 is now *Hills cost 1 less* and level 4 *Forest costs 1 less* (river crossing moved to Riverfolk 2).
- **Canoe** (Riverfolk 4): built in the camp's build queue (5 wood, 2 hide), launched on shallow water next to the camp, one person from the Clan paddles it. It travels coastal water and lakes only (not the deep sea), explores the shore (auto explore works) and can't hunt or fight. Drawn as a dugout with a paddler; the pin shows the boat symbol. Carrying other units is not possible yet.
- **Founding trait (settled age, planned):** *People of the Water* — fishing known, boats at once, +1 food from water hexes in the capital (minor: +1 food from fishing boats).

## Materials
- **Materials:** flint, bone, hide, wood, fiber, ochre, clay. Walk onto material icons on the map (+3), hunt (bone and hide), or camp near forest, rivers, quarries and caves.
- They pay for **camp equipment**, units and wonders. Knowledge is never bought: it is learned by doing (see Knowledge). Population can't be bought either.

## Years, timeline and achievements
- **The calendar follows history.** The game begins in **12,000 BCE**. How many years a turn covers depends on the historical age the year is in: Paleolithic 50, Neolithic 100, Bronze Age 50, Iron Age and Classical Antiquity 25, Middle Ages 20, Early Modern 10, Industrial 4, Modern 2, Information Age 1. The calendar reaches the Neolithic at turn 49, the Bronze Age at 112, the Middle Ages at 222, the Modern Age at 340 and 2050 at turn 438 (`AGES` with `from` and `ypt`, `year_of` in `game_data.gd`). The player's own age can run ahead of or behind the calendar, as in Civ; the turn counter's tooltip says which.
- **Turn counter:** a round badge above End Turn shows the turn, the year and your age.
- **Ages:** Paleolithic (the nomad phase), Neolithic (from founding the village), Bronze Age, Iron Age, Classical Antiquity, Middle Ages, Early Modern, Industrial Age, Modern Age, Information Age. Entering a new age shows the **age screen** (all ages as medallions, the new one large, its dates and a line about it); today it appears when the village is founded.
- **Unknown resources:** hidden resources show as a dark badge with **?** on the map; hovering it says which heritage level your people need to understand it.
- **Timeline (L, or the button in the resource bar):** a time axis with a coloured marker for every milestone — discoveries, first contacts, technologies learned, heritage levels, events, hunts, conquests, rival cities and your founding — plus the full history year by year.
- **Achievements:** 22 of them (Mammoth Hunter, Master Builder, Peacemaker, Early Founder…). They pop up when earned, appear on the timeline, and are **saved between games** — see them on the start screen or in the Timeline's Achievements tab.

## Ancient wonders
Wonders of the nomad age are unlocked by Paleolithic technologies, equipment and heritage, and built at the Clan over several turns (place up to 3 people at the wonder on the camp screen's bottom strip; work continues while the camp stays at the site). **Only one people can build each wonder, and your rivals race you for them.**

| Wonder | Real date | Needs | Bonus |
|---|---|---|---|
| The Painted Caves | ~15,000 BCE | Rituals; a Painted Cave next to the Clan | +2 heritage per turn in your strongest domain; scouts +50% experience |
| Mammoth Bone Dwellings | ~13,000 BCE | Hunting & Tracking; 3 mammoths brought down; camp on tundra, plains or grassland | Births +20%; the Clan never starves |
| The Shigir Idol | ~10,000 BCE | Tool Kit; Spiritual level 2; camp in or next to forest | +2 morale and +2 Spiritual per turn |
| Göbekli Tepe | ~9,600 BCE | Stone Tools; Tool Kit tier 2; Spiritual level 3; camp on hills | +3 Spiritual per turn; independent tribes grow friendlier |

Later wonders (Tower of Jericho, Çatalhöyük, Carnac, Newgrange, Stonehenge) are shown locked with the settled-age technology they need. Build a wonder before its real date for the **Ahead of History** achievement.

## Fame, ages and technology cost
**Fame is the score** (era stars were removed 4 Dec): each technology learned gives **5 Fame**, entering a new age **25**, a wonder 30 and founding a city 20. Compare yourself with your rivals in the Timeline's *Fame* tab (or hover Fame in the resource bar).

**Ages work as in Civ:** your age is the age of the most advanced technology you know; the Neolithic begins when you found the village. Nothing is locked by age; entering one shows the age screen.

**Cost rises along the tree:** a technology costs 100 in the Paleolithic and Neolithic, 250 in the Bronze Age, 500 in the Iron Age, then about ×1.8 per age (`TECH_AGE_COST`). From the Neolithic each technology you already know in the same branch makes the next one **+10 %** dearer, and a people you have met who already knows it makes it **−20 %** cheaper. The meter always shows %, the tooltip the cost; learning by doing gives roughly fixed points, so later ages need research to keep pace.

## No seasons
The game has no seasons (removed 7 Dec): a turn covers decades or centuries early on, so a season per turn made little sense. Food regrowth and gathering use the yearly average.

## Historic moments
Big moments — achievements, a new camp level, heritage level 3 or 4, your first famous person, your belief, first contact, rival cities — appear as a banner in the middle of the screen (and are kept on the timeline).

## Beliefs
Around 11,300 BCE (or as soon as Spiritual heritage reaches level 1) your people choose a belief. It gives a bonus now and becomes the root of your religion in the settled age:

| Belief | Bonus now |
|---|---|
| Spirits of the Wild | Hunt success +10%; animals flee half as often |
| Ancestor Worship | Morale settles at 70 instead of 60; deaths cost half the morale |
| The Earth Mother | Gathering +20%; births +20% |
| The Sky Father | +1 vision for all units; +5 heritage from every point of interest |
| Animal Totems | Taming +20%; herds grow faster; wolves attack half as often |

## Unit experience
Every unit has its own **experience** and up to **3 levels**, shown as **0–3 stars** on the unit's card under its hex and in the stack bar. Units earn experience by hunting, fighting wolves and raiders, taming, raiding camps and exploring new land (scouts learn twice as fast from exploring). When the bar is full the unit gains a star and the bar starts again from empty.

**Classes:** like in Civilization, units belong to a class. The **Hunter is the first unit of the melee (warrior) class**, followed by the Warrior; the Scout is recon. Levels stay with a unit when it is upgraded.

**No promotion tree (29 nov):** each star gives the same small bonus: **+5 % attack and defence and +10 % health** per star (+15 % / +30 % at three stars). Experience needed: 10 / 25 / 45. Only **Leaders** have a skill tree.

### Stack combat
- Every unit on the hex fights together (hunts, wolves, raids). The **wounds are spread** over all fighting units (each takes a share; the total grows a little with more units). Escorts take the blows for the Clan.
- Every unit in the stack gains the experience (+25 % when a Leader leads the stack).
- The **losing stack falls back** one hex (escorts by the Clan stay). With nowhere to go it takes extra wounds.
- Against other tribes: **+10 %** for each own stack next to the fight, **−10 %** for each enemy stack.
- Not yet in the nomad age: the ranged phase (ranged units shoot first) and tactical formations. They come with the first ranged units in the Neolithic (design in the project doc `units/combat-and-levels.md`).
- **Supply:** −2 % attack and defence per hex beyond 5 from the Clan (at most −10 %), −5 % more and half healing in another tribe's land (within 2 hexes of its camp or village). The panel shows "out of supply" when it applies.

### War Chief (Leader)
- Trained at the camp (**Train War Chief**, 4 hide + 4 bone + 2 flint, through the build queue). One person from the Clan.
- Leads the stack it stands in. **Doesn't fight and takes no slot** in the stack (one Leader per stack). Costs **1 food a turn** (Levy) on top of eating.
- **Dies only** if it stands alone when attacked, or its whole stack is destroyed. While it has units it is never wounded.
- Always called **War Chief** in the nomad age. From the Neolithic the name will follow how many units it can lead (Headman 3, War Chief 4–5, Warlord 6; from the Iron Age Captain, Colonel, General).
- **6 levels**, one skill per level (6 of the 12), from **Skills** in the unit panel. Each step needs the one before it in the same branch:

| Branch | Step 1 | Step 2 | Step 3 |
|---|---|---|---|
| Assault | Spearhead: +10% attack | Momentum: can keep moving after a hunt | Live off the Land: a successful raid lifts the supply penalty for 2 turns |
| Defense | Hold Fast: +10% defence | Regroup: the stack heals 15 after every fight | Field Camp: +10 healing outside your land, no penalty in enemy land |
| Maneuver | Swift: +1 movement for the stack | Forced March: supply penalty starts at 8 hexes | Outflank: own stacks next to a fight give +20% |
| Command | Rally: own stacks next to it get +10% | Drill: formations +50% (formations come in the Neolithic) | Retinue: +1 unit slot |

The rival AIs follow the same rules but don't train War Chiefs yet.

The Clan is the tribe's pooled people and has no experience; a unit that rejoins the camp loses its experience.

## Knowledge (technology)
**One tree, learned by doing (since 3 Dec).** There is no science before Writing: you can't choose what to learn. Every technology has a meter of 100 that fills by itself and is **learned when the meter is full** — free, and it works at once.

**The six Paleolithic technologies** are the nomad age's knowledge, and **all six are needed to found the village**:

| Technology | Effect | Learned by |
|---|---|---|
| Foraging | Food store +30%; +2 food for a camp by a river; rivers cost only +1 to cross. Unlocks Fishing Nets, Storage Baskets, Grinding Stones | gathering, Wild Wheat, berries, water, curiosities |
| Hide Working | +1 movement; desert costs 1; +5 healing while walking. Unlocks Hide Tents, Travois | hunting (hides), moving the camp, exploring, meeting peoples |
| Hunting & Tracking | +1 hunt strength; hunts wound 20% less; taming +20%. Unlocks Hunting Blind | hunting, fighting, taming |
| Stone Tools | Equipment costs 4 of each material. Unlocks Tool Kit | flint, obsidian, quarries, hills, building equipment |
| Fire Mastery | Wolves attack far less often; food store +25%. Unlocks the Stone Hearth | every turn in camp, fighting wolves, cooking the hunt |
| Rituals | +50% heritage from places; a person lost gives +5 Spiritual and costs less morale. Unlocks Ritual Drum, Medicine Pouch | caves, groves, natural wonders, ochre, healing herbs, burying the dead |

Learning one also gives **+8 heritage** in its domain. The tree has **six branches**: Food, Industry, Trade & Travel, Military, Knowledge, Society & Faith. **The 18 Neolithic technologies** (Slings merged into Archery, Dugout Canoes into Fishing) are learned **in the village only**; nothing fills before it. At founding, heritage gives free ones: the strongest domain's technology and that of every domain at level 4 are learned at once (Martial → Warbands, Pastoral → Animal Husbandry, Agrarian → Cultivation, Wayfinding → Trailcraft, Riverfolk → Fishing, Spiritual → Ancestor Worship, Craft → Ground Stone Tools); domains at level 2–3 give +25 in theirs. A meter fills to half while a prerequisite is missing.

What fills the meters:
- **The land and camp life, every turn:** life in camp itself (Fire Mastery, Rituals, Stone Tools, Hunting, Hide Working), the terrain of the camp's land (the camp and the 6 hexes around it), its resources and places, a river, a shore or lake and tamed herds. Every map has something to learn; **moving the camp to other land teaches other things.**
- **Actions:** hunting and fighting, wolves, taming, building or upgrading equipment, breaking camp, trading, burying the dead.
- **Finds:** places and natural wonders when discovered, curiosities when collected, exploring new land.
- **Events:** meeting a new people and new heritage levels.

Where to see it:
- **Knowledge [K]** (also a button in the top bar): the Paleolithic column (✓ Learned) and the Neolithic columns ("learned in the village"), effect, "how to learn" and what it unlocks in the tooltip, where the knowledge came from, and **Furthest behind: X (n %) — how to learn it**.
- **Camp screen:** a checklist across the top (the six technologies, people, turns here) and *This camp teaches* per turn. **Hover a technology** there (or in the same line on the Knowledge screen) to see where its points per turn come from: life in camp, each terrain ("Grassland ×3"), resources, places, river, shore and herds (`_camp_teaches_parts` in `main_knowledge.gd`).
- **Civilization panel [T], Knowledge tab:** the six meters with how to learn each.
- **Hover a hex:** *A camp here teaches* — to choose a camp site by what it teaches.
- **Knowledge lens (4):** colours the land by branch and outlines the land a camp on the hovered hex would have.
- Floating text (*+2 Fire Mastery*) after actions, a note and a timeline marker when a technology is learned, a note when a Neolithic technology reaches the nomad limit.
- Data: `TECHS` (age 0 = Paleolithic, 1 = Neolithic), `PALEO_TECHS` and the `TECH_*` tables in `game_data.gd`; code in `main_knowledge.gd`.

The rival AIs learn by the same rules.

## Cheat console (for testing)

Press **§** (Swedish keyboard; **`** on an English one, the key left of 1) or **F12** to open it, type a command and press Enter. Esc or the same key closes it; Up/Down recalls earlier commands; `help` lists everything. The code is in `scripts/cheats.gd`.

| Command | What it does |
|---|---|
| `map` | toggle: the whole map visible (fog of war off) |
| `explore` | every hex explored (remembered, not live) |
| `rich` · `free` | 999 of every material and food · toggle: materials always refilled |
| `mat <id\|all> <n>` · `food <n>` · `morale <n>` · `pop <n>` | add materials, food, set morale, add people to the Clan |
| `hunter [n]` · `unit <band\|scout\|warrior> [n]` | spawn units at once next to the Clan or the selected unit |
| `xp <n> [all]` · `level [all]` | XP or top level (3 stars; a Leader 6 levels with 6 skills to choose) for the selected unit or all units |
| `move` · `heal` | toggle unlimited movement · heal all units |
| `build [id\|all]` · `tier [id\|all] [1-3]` | build equipment for free (makes camp if needed) · set its tiers |
| `learn [id\|all\|paleo]` · `heritage [key\|all] <n>` · `tech <warbands\|trailcraft>` | technologies, heritage |
| `village` · `turn [n]` · `event [id]` | found the village here · end n turns · show an event |

## Screen layout
- **Top bar:** people, food, growth, morale, a collapsible Materials group (click to show all seven), Fame and year. On the right: Civilization [T], Overview [O], Timeline [L], Help [F1], Menu.
- **Unit panel (bottom):** portrait with health (and XP for soldiers), details, and only the actions that apply right now. Found Settlement stays visible on the Clan so you can see what is missing. When several units share a hex, their cards appear just above it.
- **End Turn (bottom right):** says *Unit needs orders* while someone is waiting (it then jumps to that unit), and *End Turn* when everyone is done.
- **Civilization panel [T]:** a drawer on the right, headed with your people's name (for example EGYPTIANS), with status, Heritage, Camp, Knowledge and the Chronicle. The name works in every age.
- **Tooltips:** hover a hex for a moment to see its details next to the pointer.
- **News feed:** short readable items on the right edge (achievements, wonders, events, alerts), newest on top. Click one to jump there or dismiss it. They fade after a few turns.
- **Tips:** short tips during the first turns. "Got it" moves on; "Hide all tips" turns them off (also in Settings).

## Lenses
As in Civ 6, lenses live with the minimap: the **Lenses** button on top of the minimap (bottom left, or **M**) opens the list, and **1 / 2 / 3 / 4** pick a lens directly (the same key again turns it off). The active lens colours both the map and the minimap, so you can scan the whole map for good sites at a glance. Lenses: **Settlement sites** (green = good place to settle, the five best are outlined), **Diplomacy** (independent tribes coloured by attitude, rivals in their colour), **Movement** (on which turn the selected unit reaches each hex), **Knowledge** (what the land teaches, coloured by branch). "Food numbers on hexes" toggles the game/plant numbers.

## Overview and help
**Overview [O]** lists all your units (with status and a Go-to button) and all known peoples. **Help [F1]** is an encyclopedia generated from the game data: controls, terrain, animals, heritage, Paleolithic technologies, camp equipment, units and leaders, knowledge, beliefs, wonders, morale, calendar, era stars and lenses.

## Saving and settings
Esc opens the game menu: Resume, Save (3 slots), Load (autosave or a slot), Settings, Exit to main menu, Quit. The game **autosaves at the end of every turn**. The start screen also has Load Game and Settings. Settings: animation speed, interface size, edge scrolling, fullscreen, tips and food numbers. Saves and settings are stored in Godot's user folder (`%APPDATA%\Godot\app_userdata\Civlike PoC - Nomad Phase` on Windows).

## Resource bar
The bar along the top shows people, food (with net change), growth, morale and your materials. Values flash green or red when they change; hover the food icon to see where your food came from. At the start of each turn a short summary shows what changed.

## The camp screen
**Click your Clan** on the map (or press **Enter**) to open the camp screen; **Esc** or **Back to map** returns. Since 8 Dec it is the map itself, Civ 5 style: the camera zooms in on the camp, its 7 hexes are lit and the rest of the map is dimmed. The minimap, lenses, unit panel and the other map panels are hidden; the top bar stays. The banner above the map gives the camp's name and people.
- **The land on the map (Civ city-screen style):** each of the camp's hexes shows the food per turn from the people working it, the materials it gives (deposits, quarry, cave), figures for people working it, rings for free places and a cross where the land is spent. Hovering a hex shows food left, people, materials and what it teaches. **Click a hex to lock it** (gold edge and padlock): locked hexes are worked first, in the order you locked them; click again to free it, or click the camp hex to free all locks. Locks are cleared when the camp moves. **Y** hides and shows the numbers; the mouse wheel zooms.
- **Left — status:** food a turn and the store (hover for the breakdown), how many turns the land lasts at this pace, growth with turns to the next person, morale and production. **Ready to settle:** technologies, people and turns camped, what is learned and which technology is furthest behind. **People:** how many gather, herd or stand idle, builders −/+ while something is being built, and a **focus** (Growth & Food, Crafting, Faith, Defense) that places people for you; changing anyone by hand switches to Custom. **This camp teaches** per turn (hover for the sources) and the materials the land gives as a whole.
- **Bottom — built:** a card for each piece of equipment that stands, with its picture, tier, what it gives and its workers (−/+), and the wonder under construction with its workers (up to 3).
- **Right, like a Civ build list:** **Train** (Hunter, War Chief, Canoe), **Under construction** (the queue with turns per item; Up builds an item earlier, ✕ stops it), **Build** shows the equipment you have unlocked with cost and turns, **Upgrade** what stands, **Wonders** only those your tribe now has the knowledge and heritage for (the site and materials are the last steps), and **Unlocks later** lists what is still locked and what it needs.
- **Equipment (since 3 Dec):** everything the Clan builds is portable gear that gives an edge in the nomad age only — it isn't needed to found the village and is left behind when you do. Fixed buildings (drying racks, storage pit, knapping site, ancestor stone, watchtower, palisade) wait for the village. The fire pit is always there.

| Equipment | Unlocked by | Effect |
|---|---|---|
| Hide Tents | Hide Working | Births +25% |
| Travois | Hide Working | Packed gear doesn't slow the Clan; packing faster |
| Tool Kit | Stone Tools | Equipment costs 3 of each material; Toolmaker +1 flint |
| Medicine Pouch | Rituals | +5 healing; Healer +15 |
| Ritual Drum | Rituals | +1 Spiritual; Drummer +3 Spiritual and morale |
| Fishing Nets | Foraging | +2 food by water; Fishers +3 each |
| Hunting Blind | Hunting & Tracking | Hunters within 2 hexes of the camp +15 % hunt success; Trapper +3 food (small game, a little Martial heritage) |
| Storage Baskets | Foraging | Food store +25% (+50% with a Preserver) |
| Grinding Stones | Foraging | +1 food per Wild Wheat or Wild Grain in the land; Grinder +2 food |

- **Tiers:** tier 2 needs level 2 in the heritage that goes with it (the Stone Hearth needs Fire Mastery); tier 3 comes with the village. Each tier adds a worker slot, makes the effects 50% stronger and has its own picture on the camp screen. Equipment keeps its tier when packed.

## The Clan
- Your first band carries the **Clan** — the seed of your permanent village (gold ring when camped).
- **One camp per tribe in the nomad age:** only the Clan band can make camp. Other bands forage as they walk, scout or rest.
- **Choosing the camp site (Humankind style):** Make Camp [C] opens a picker. Hovering a hex outlines the land a camp there would work (gold, red when the hex is taken) and shows the food per turn with your people on the land, worker places, materials from resources, what it teaches and the route. Click a hex: on the Clan's own hex it camps at once; on another the Clan walks there first and makes camp when it arrives (escorts follow). C again camps where the Clan stands; right-click or Esc cancels. If the site is taken before the Clan arrives, it stops and says why. **Suggested sites (Civ style, over the whole visible map):** every valid hex is tinted by its stars (0–5), and all good sites (3+ stars, at least 2 hexes apart) get a number, their stars and the icons of their two strongest yields (~ fresh water, ▲ a defensive hill). A camp site is rated over its 7 hexes for what the Clan gets now: food a turn and room for workers, materials, knowledge (what it teaches of technologies not yet known; the one furthest behind counts 1.5×), faith from sacred places, defence, fresh water and walking distance. The panel at the top left lists the best with their values, pros and cons; Show moves the view there, Camp here picks it, hovering a row previews it.
- **Camps can't share land:** a camp needs at least 3 hexes to any other camp (yours or a rival's), so their 7-hex areas never overlap. Visible camps show their land outlined in the tribe's colour, and hovering a hex tells you if a camp isn't allowed there.
- **Camps work automatically** every turn: herders first, then each worker goes to the hex of the camp's land where the next worker gets the most food (locked hexes first) and gathers there, taking up to one unit of food from that hex (`_land_plan` in `main_camp.gd`). **The camp only gathers; game comes from Hunters** hunting animals on the map (decided 7 Dec). Each hex feeds up to 2 workers; depleted land feeds fewer. People beyond that are **unemployed**: they eat without working and lower morale.
- **Building takes turns (Civ style build queue):** pressing Build or Upgrade pays the materials and puts the item in the queue (**Under construction** on the camp screen); one item is worked on at a time. Work = the item's material cost (at least 3); each turn the camp puts in 1 work plus 1 per **builder** (up to 3, taken from the land, so less food; set automatically to 2 while something is being built, or by hand with −/+). The button shows how many turns it will take. ✕ stops an item and gives all its materials back, and so does breaking camp. Rivals build the same way. Constants: `BUILD_BASE`, `BUILD_PER_BUILDER`, `BUILD_MIN`, `MAX_BUILDERS` in `main_state.gd`.
- **Camp banner (Civ style):** under every camp a banner in the people's colour shows the population and the name, and under your own camp what is being built, with a progress bar and turns left. Camps show their tents and fire, not their people.
- **Camp tab:** place people at the equipment (−/+). Choose a **focus** (Growth & Food, Crafting, Faith, Defense) to place people automatically; moving people yourself switches to Custom and keeps them where you put them.
- **No camp levels (since 3 Dec):** camp → village, nothing in between. All equipment is packed and carried when you move; a camp with 4 or more pieces takes a turn to pack (none with a Travois). Equipment built at an earlier camp costs **half** to rebuild.
- **Founding the village** needs all **six Paleolithic technologies**, **10 people** and **3 turns** camped on the spot (`FOUND_CAMP_TURNS`), at least 4 hexes from another settlement. No outpost is needed (dropped 4 Dec).
- **Choosing the settlement site:** Found Settlement [F] opens the same picker for villages. Each hex is rated over its **19 village hexes** with preliminary settled yields (`SITE_YIELDS`, `SITE_POI`, resources' village values): **food, production, science, faith**, plus **defence** (+2 on a hill, +1 with mountains next to it, +1 on a river), **fresh water** (river or lake), **harbour** (coast) and other peoples close by (a minus). Good sites are marked on the whole visible map with stars and yield icons, the panel lists them (Settle here; panel "Best settlement sites"). Clicking the Clan's camp founds the village when everything is ready; clicking another site sends the Clan there to camp, and after 3 turns F founds it. The Settlement sites lens [1] and rivals use the same rating.
- **Outposts:** a military unit (Hunter, Scout, Warrior) claims its hex and the land around it with **Build Outpost [U]**: it works **2 turns** there (`OUTPOST_TURNS`; giving it a move order abandons the work). Outposts are free and there is no limit. Other peoples can't camp on claimed land or build their own outposts within 2 hexes. The unit may leave: an outpost needs no guard, but an **enemy unit that walks into an empty outpost destroys it**, and so does beating the units on it. A unit **fortified on its own outpost gets +25 % defence** (`OUTPOST_FORT_BONUS`). On the map an outpost is a ring of stakes with a banner in the owner's colour and its land outlined; hovering shows whose it is. Hostile rivals tear down empty outposts next to them. Outposts claim land; they are no longer needed to found the village.
- **Borders and influence (built 4 Dec):** land belongs to a people through its outposts and settlements (`tiles[h].owner`). An outpost claims its hex and the six around it at once; a village claims every hex within 2. Land never changes hands by claims, and nobody can camp, found a settlement or build an outpost on another people's land (moving through it counts as enemy land for supply). Every settlement makes **influence** each turn (2, +0.2 per population, +1 per natural wonder in its land and per wonder its people built); the border takes the best free hex next to it, one at a time (8 for the first, +4 for each further, at most 6 hexes out), until it meets another border, and never over another people's camp. Own outposts that touch a settlement's border are attached to it and their land stays if the outpost falls. **Influence pressure** radiates from every settlement (halved every 3 hexes, reach 9): a people that attacks someone whose influence it is under loses morale (3/6/10 for weak/notable/strong), and an independent tribe under strong pressure for 10 turns joins that people. Borders are drawn as coloured lines; hovering shows whose land a hex is and the influence there; the Overview shows each people's influence on you. Constants `INFLUENCE_*`, `BORDER_*`, `PRESSURE_*` in `main_state.gd`; code in `main_world.gd`. Buying hexes and the minister for influence come later.
- **Births only happen while the tribe has a camp.**
- Hover any hex to see its **city site rating** (★).

## Morale
Morale drops with unemployment, hunger and deaths, and rises with surplus food, drummers and keepers.

| Tier | Morale | Effects |
|---|---|---|
| Inspired | 80+ | Camp work +15%, hunt success +10%, births +25%, heritage +10% |
| Content | 60–79 | Camp work +5% |
| Restless | 35–59 | Camp work −10%, quarrels can stop the equipment for a turn |
| Unhappy | 15–34 | Camp work −25%, no births, families may leave |
| Splintering | below 15 | Camp work −25%, no births, a group may break away and form its own hostile tribe |

## Independent tribes and diplomacy
- Small tribes with their own villages (Ash Hill People, River Clan, Children of the Wolf…). They don't belong to any civilization and never grow into cities.
- Each has an **attitude** (Hostile, Neutral, Friendly) and a specialty they teach and a material they trade. **Hostile** tribes raid your bands (stealing food and materials, causing wounds) and are marked with a red ring. **Friendly** tribes send gifts and share knowledge when you meet them.
- Camping close to their village slowly annoys them.
- **Click a tribe** (once you've met it) to open diplomacy: give food or materials, trade, demand tribute (needs your bands next to their village and enough strength), invite them to join (attitude 80+ and morale Content), or **raid their camp**.
- **Rival civilizations** can also be clicked: give gifts, trade or raid. Very unfriendly rivals may raid you.

## Raids
- Move units next to another tribe's camp (a rival's Clan or an independent village) and either walk into it or choose **Raid their camp** in diplomacy. You're shown both strengths and the chance first.
- Every unit of yours next to the camp joins in (the Clan doesn't). Success takes food and materials, wounds both sides, gives the raiders experience and **forces the victims to pack up and move their camp** 4–7 hexes away; they keep their equipment but **lose one piece**, and must stay 3 turns at the new site again before founding. Failure wounds your units.
- **Protection:** a people whose camp was raided, or whose Clan lost to raiders, can't be raided again for **8 turns** (`RAID_PROTECT_TURNS`); the raid option and the odds badge say so.
- Raids anger the victim badly and other tribes a little. There is no conquest in the nomad age.

## Units
- **Every civilization starts with the Clan (2 people) and one Hunter** on two neighbouring hexes. Clan and Hunter move independently, or together as a stack (the escort). Rival Hunters stay with their Clan when danger is near and hunt on their own otherwise. **One unit is one person.** The Clan holds the rest of the tribe as a pool.
- **New Hunters are trained in the camp:** on the camp screen, **Train Hunter** (3 wood, 2 turns) turns one person from the Clan into a Hunter, the only military unit of the nomad age. It appears beside the camp (on the next hex if the stack is full).
- **Classes:** the Hunter and the Warrior are the melee class, the Scout is recon. Levels belong to the unit and carry over when it is upgraded (see Unit experience). Upgrading a unit needs only the technology and the resources, at the Clan's camp, and takes 1 turn.
- **Warrior and Scout come in the Neolithic** (technologies Warbands and Trailcraft), as upgrades of a Hunter.
- Units on the same hex **fight and hunt together**: their strength is added up, so a lone hunter should not take on a bison.
- **Scout** (Neolithic, Trailcraft; 3 hide, 1 turn): +2 movement, +2 vision, wolves leave it alone. Can't camp or hunt.
- **Warrior** (Neolithic, Warbands; 5 flint + 2 hide, 1 turn): double strength. A warrior on the same hex as a band **escorts** it — it follows the band's route and fights alongside it. Up to 3 units can share a hex.
- **Escort:** every military unit (Hunter, Scout, Warrior) on the same hex as another of your bands fights alongside it when it is attacked by wolves or raiders: its strength is added to the defence. A Hunter beside the Clan therefore doubles the Clan's defence at the start; a Warrior counts double.

## The Clan and your units
- **The Clan** is your civilian unit, like a settler in Civ: the tribe's families with all the people who aren't out as units. It makes camp, grows, works the land and founds the city. It defends itself only weakly, so keep an escort near it. On the move it is drawn as four people (an elder with a staff, a woman, a man pulling a sled with hides, a child); in camp as tents and a fire. Its pin shows a tent and the number of people.
- The Clan **doesn't take a stack slot**: a hex can hold the Clan plus up to 3 military or scout units. Its card is blue and stands apart in the stack bar, and on the map its escorts stand beside it as figures, inside the hex (the Clan steps a little to the side).
- **Clicking** a hex first selects the units, clicking again selects the Clan. **Select all** moves the Clan and its escort together.
- The stack bar sits just above the unit panel (which grows upwards when its text needs more room) and both stop at the Civilization panel when it is open. If the cards don't fit, they scroll sideways while the buttons (Select all, Join the Clan, Group) stay fixed on the right (`_place_bottom_bars` in `main_units.gd`).

## Stacks
- Up to 3 units can share a hex and form a stack, for example three warriors, or a warrior level 2, a scout level 1 and a hunter. One unit is one person. (The limit is meant to grow with technology later.)
- Every unit keeps its own type, level and experience. Units are never merged into one and experience is never averaged.
- **Units on the same hex act on their own** until you group them. The **stack bar** above the unit panel shows each unit as a card with its portrait, 0–3 level stars, health and experience. **Click** a card to pick that unit (or its whole group), **Ctrl/Shift-click** to add or remove units for one move together.
- **Groups (G):** *Group* joins the military units on the hex into one group. A group is selected, moves and takes orders (Wait, Fortify, Fortify until healed) **as one unit**: it walks at the pace of its slowest unit, asks for orders once, and fights with the units' combined strength. Each unit still keeps its own type, level and experience. **Split group (Shift+G)** sets every unit free again; **Take out** (click the unit's card first) takes out only that unit. A group can't auto explore (split it first); a unit that starts retraining leaves its group.
- **Join the Clan** sends the selected units back into the camp's pool of people (their experience is lost).
- On the map, every unit is drawn as its own figure (one per unit in the stack). Above them a **pin** in the tribe's colour shows the unit type and how many units stand there (Civ 6 style). A small card under the hex shows each unit's XP bar and 0–3 stars, and a gold **!** when a Leader has a skill to choose. A stack led by a Leader shows the Leader symbol on its pin, with the number of units it leads.

## Events
About every 4–6 turns an event offers a choice (strangers, floods, sickness, the great herd and more). **Each event happens at most once per game for each people.** When your tribe reaches 8 people, **The Elder's Choice** picks your first famous person, who becomes your first War Chief, Overseer or Shaman in the city. *(Planned: replaced by advisor slots in the village age, see the design notes.)*

## Mechanics
- **Several bands**, one shared food store, growth and heritage for the whole tribe.
- **Roaming animals:** deer, bison, mammoths, wild horses, wild goats and dangerous wolf packs. Move into an animal to hunt it. **Combat preview (Civ style):** with one of your units selected, hovering an animal or a rival camp shows a badge above it with the chance to win and to lose (a green/red bar, coloured green from 70 %, yellow from 45 %, red below), and for hunts the risk of losing a unit (`_draw_odds` in `main_draw.gd`, same numbers as the hunt and the raid). **The meat has to reach the Clan:** a hunt more than 2 hexes from the Clan (camped or on the move) brings home 10 % less food for each hex further, down to 25 %; bone, hide, experience and Martial heritage are not affected, and wolves killed far away give less food too. Hovering an animal shows how much would arrive. So hunting pays best near the Clan, while units far out exploring hunt mostly for experience and materials (`HUNT_HOME_RANGE`, `HUNT_LOSS_PER_HEX`, `HUNT_MIN_SHARE` in `main_state.gd`). Horses and goats can be tamed into herds. Wolves hunt you.
- **Curiosities:** berry bushes, mushrooms, bird nests and wild honey — walk onto them for food.
- **One kind of food on the land (7 Dec):** every hex holds whole units of **food**, shown as icons Civ style (one icon per unit left, an icon and a number from 5 up; icon `yields/food`, by default the leaves-and-wheat picture, swappable in `art/assets.json`). Terrain food: grassland 8, forest 6, plains 5, hills 3, tundra 3, desert 1; rivers +2; food resources add theirs (Bison Range +3, Salmon Run +4, Shellfish Beds +3, Berry Thicket +3, Wild Wheat +4, Horse Pasture +2; Wild Grain Fields +4). The camp gathers it; **game comes only from Hunters** hunting animals on the map.
- **Heritage is the only difference** between kinds of food: food gathered from Bison Range builds Martial, from Salmon Run and Shellfish Beds Riverfolk, from Horse Pasture Pastoral, everything else Agrarian. Hunters' kills build Martial.
- **Camps** work the camp hex plus the 6 around it. Each worker takes up to one unit of food a turn and gets 1.5 food for it (`FOOD_MULT`, more with Craft 2, Agrarian 1, Earth Mother). Land gets **depleted** (turns brown) and regrows 5 % of its maximum a turn (×1.3 by a river; `REGEN_FOOD`, `REGEN_RIVER`). A good camp of 5 people can mostly stay; 8–10 people run short after roughly 7–15 turns, so the Clan has to move on now and then.
- **Points of interest:** the first band within 1 hex claims the bonus.
- **Rival tribes** (red / gold / violet) explore, hunt, camp and found their own cities.

## Code layout
- `scripts/game_data.gd` — all tunable numbers: terrain costs, animals, curiosities, points of interest, heritage
- The game scene's code is a **chain of scripts**, each extending the one before (split 29 nov; all constants and variables live in `main_state.gd`, so the constants named in this README are there):
  - `scripts/main_state.gd` — constants, variables, small shared helpers (log, toasts, floating text, notices) and declarations of the functions the later files define
  - `scripts/main_world.gd` — map generation, terrain, rivers, resources, map queries, animals
  - `scripts/main_knowledge.gd` — knowledge (technology meters)
  - `scripts/main_units.gd` — strength, stack combat, supply, War Chief, movement, orders, groups, hunting, taming
  - `scripts/main_camp.gd` — camps, equipment, build queue, founding, upkeep and turns
  - `scripts/main_ai.gd` — rival AI, independent tribes, diplomacy, raids on camps
  - `scripts/main_events.gd` — events, wonders, fame, experience, beliefs, timeline, achievements
  - `scripts/main_ui.gd` — camp screen, resource bar, panels, tips, lenses, knowledge screen, overview, help
  - `scripts/main_draw.gd` — drawing the map, terrain, rivers, units, effects
  - `scripts/main.gd` — start-up, input and orders, saving and loading, the game menu (the script on `Main.tscn`)
- `scripts/art.gd` — drawing: rendered art from `art/` where it exists (terrain, decor, animated units), shapes as fallback
- `scripts/assets.gd` — finds swappable files through `art/assets.json` and graphics packs
- `scripts/start.gd`, `scripts/ui_theme.gd`, `scripts/achievements.gd` — start screen, UI style, achievements
- `source/` — raw material the game never loads: Blender render scripts (`source/blender/`, units in `source/blender/units/`), 3D models
- `scripts/tribe.gd`, `scripts/band.gd`, `scripts/hex.gd` — data and hex maths
- `scripts/settings.gd` — player settings (saved to `user://settings.cfg`)
- `scripts/game_config.gd` — new-game settings and save-file helpers
