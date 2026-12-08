# UI — interface, screens and map readability (updated 4 Dec 2026)

Everything about how the game is shown and controlled: screens, panels, lenses, map markers and planned windows. Mechanics live in their own documents; this one collects the UI side. Full controls table: the game's `README.md` (Controls, Screen layout). Style code: `scripts/ui_theme.gd`; UI code: `scripts/main_ui.gd`.

## Principles
- **Read the map like Civ 6:** icons instead of numbers, lenses by the minimap, pins above units.
- **Show only what applies now:** the unit panel shows only actions possible right now (exception: Found Settlement stays visible on the Clan so you can see what is missing). Before the village, the knowledge displays show only Paleolithic technologies' sources.
- **Names that work in every age:** e.g. the Civilization panel is headed by the people's name, not "Tribe".
- **Clear about why:** knowledge, chances and penalties are explained where they happen (hover, floating text, panel lines such as "out of supply").
- **Shared style** in `scripts/ui_theme.gd`: tabs, buttons, panels and text fields have margins everywhere.
- **Less micromanagement:** later systems (research, Public Works, agents, preachers, trade) are windows owned by ministers instead of units on the map (`government/ministers.md`).

## Screen layout (built)
- **Top bar:** people, food, growth, morale, a collapsible Materials group (click to show all seven), Fame and year. On the right: Civilization [T], Knowledge [K], Overview [O], Timeline [L], Help [F1], Menu.
- **Unit panel (bottom):** portrait with health (and XP for soldiers), details, current actions; Skills (War Chief), Build Outpost, Disband (with confirmation).
- **Stack bar** above the unit panel: one card per unit with portrait, 0–3 stars, health and XP. Click picks a unit (or its group), Ctrl/Shift-click adds or removes units for one move. When several units share a hex their cards appear just above it.
- **Minimap** bottom left (click/drag to jump) with the **Lenses** button on top.
- **Tooltips:** hovering a hex shows its details next to the pointer, including "A camp here teaches: …".
- **Historic moments** appear as a banner in the middle of the screen and are kept on the timeline.

## Screens and panels (built)
| Screen | Key | Content |
|---|---|---|
| **Site picker** | C / F | Make Camp or Found Settlement (Civ settler lens): every valid hex on the visible map tinted by stars, all good sites numbered with stars and yield icons, a panel top left with the best (values, pros, cons; Show / Camp here or Settle here); hover any hex for its rating and the land it would use; click to choose (the Clan walks there first); C/F = where the Clan stands, right-click/Esc = cancel (`overview/settlements.md`) |
| **Camp screen** | click the Clan / Enter | The map itself (Civ 5 style, since 8 Dec): the camera centres on the camp, its 7 hexes are lit with food per turn, materials and worker places (click locks a hex, the camp hex frees all; Y hides the numbers), the rest is dimmed; minimap and map panels hidden. Left: status (food, how long the land lasts, growth turns, morale, production), Ready to settle, People (−/+, focus buttons), This camp teaches. Bottom: cards of the built equipment with workers −/+ and the wonder. Right: Train, the build queue (Up = earlier, ✕ stop), Build, Upgrade, Wonders, Unlocks later |
| **Knowledge** | K | Six branch rows (Food, Industry, Trade & Travel, Military, Knowledge, Society & Faith); a Paleolithic column and the Neolithic columns ("learned in the village"); meter and %; tooltip with %, cost, effect, how to learn, what it unlocks and where the points came from; at the top "Furthest behind" and what the camp teaches per turn (`knowledge/learning-and-research.md`) |
| **Civilization panel** | T | Drawer on the right headed with the people's name: status, Heritage, Camp, Knowledge, Chronicle |
| **Overview** | O | All units (status Fortified / Healing / Exploring / En route, Go-to button) and all known peoples with Fame, technologies and their influence on you |
| **Timeline** | L | Timeline of moments; **Fame** tab (your age, technologies and Fame, ranking of the peoples; era stars removed 4 Dec); Achievements tab |
| **Help** | F1 / H | Encyclopedia generated from game data (controls, terrain, animals, heritage, Paleolithic technologies, equipment, units and leaders, knowledge, beliefs, wonders, morale, calendar, fame, ages and cost, lenses) |
| **Age screen** | — | When entering an age: at founding and when the first technology of a later age is learned |
| **Skills** | button | The War Chief's skill tree (`units/war-chief.md`) |
| **End screen** | — | Summary at founding: people trait, the free technologies from heritage, fresh water, village lands, knowledge carried into the village, Fame |
| **Game menu** | Esc | Resume, Save (3 slots), Load, Settings, Exit, Quit; autosave every turn |
| **Cheat console** | § / ` / F12 | Test commands (`scripts/cheats.gd`) |

Settings: animation speed, interface size, edge scrolling, fullscreen, tips, food numbers.

## Lenses (built, Civ 6 style)
Lenses button on the minimap or M; 1/2/3/4 pick directly (same key turns off). The active lens colours both the map and the minimap.
| # | Lens | Shows |
|---|---|---|
| 1 | **Settlement sites** | 0–5 ★ per hex over its village lands with the village rating; the best outlined; lands of the hovered hex outlined (`overview/settlements.md`) |
| 2 | **Diplomacy** | Independent tribes by attitude, rivals in their colour |
| 3 | **Movement** | On which turn the selected unit reaches each hex |
| 4 | **Knowledge** | What the land teaches, coloured by branch (green Food, brown Industry, gold Trade & Travel, red Military, blue Knowledge, purple Society & Faith); outlines a camp's land on the hovered hex |

## On the map (built)
- **Yield icons** always on explored hexes (1–4 per kind, one icon + number at 5+), no background plate. "Food numbers on hexes" can be toggled.
- **Unit pins:** a drop-shaped pin in the civilisation's colour with a white symbol; a stack shows one pin with a count; the Clan's pin shows the population; War Chief uses the commander symbol. Rivals get pins in their colours.
- **Outposts:** stakes and a banner in the owner's colour.
- **Borders:** coloured lines along the edges of each people's territory with a faint wash; hovering a hex shows whose land it is and the influence there (built 4 Dec).
- **Resource badges** (round), place/wonder/curiosity sprites. Spec and prompts: `art/map-icons.md`.
- **Figures:** one per unit in the stack; only the pin and a health bar (when wounded) above figures. XP and stars live on the cards, not above figures.
- **Floating text** after actions ("+2 Hunting & Tracking"); a note at half way.
- **Water depth** shown on hover and on the minimap.

## Planned windows (not built)
- **Science minister — Research:** choose technology, cost and turns per card, Shift-click to queue; the choice of two candidates when Writing is discovered (`knowledge/learning-and-research.md`).
- **One window per minister** (Research, Public Works, Army, Treasury, Diplomacy, Faith/Culture, Intelligence) with one ongoing task; agents and preachers as mission lists (`government/ministers.md`).
- **Book of Laws** (Interior / Council of Elders): law trees per category, opposing choices, cooldown (`government/laws-and-governments.md`).
- **Tech tree later:** ages as columns with names and dates, an icon per technology, the historical line in the tooltip, done green / in progress gold / available white / locked grey (`knowledge/tech-tree.md`).
- **Phase 2 transition:** the end screen as the gate to phase 2, then the village map (`roadmap/todo.md`).
- **3D map:** fog, lenses, highlights and mouse picking move to 3D; icons and pins drawn on top (`art/map-graphics-plan.md`).

## Open
- Grid off or as a setting; remembered terrain paler instead of darker.
- A map symbol for fortified/exploring units (like the shield in Civ).
- More lenses (resources, hunting).
- Overview extended (resources, comparison with rivals, sorting).
- End screen: score, history and how the rivals did.
- Pin shape: drop (current) or shield.
- Should the cheat console disable achievements, or should cheats be switched on in settings?
