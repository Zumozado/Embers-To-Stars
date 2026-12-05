# From Embers to Stars — game overview

A turn-based, 2D hex 4X strategy game in Godot (Civilization-like), from nomads around a fire to the stars. Developer: Kristoffer. Last updated 4 Dec 2026.

## Vision
- One people through all ages, from a hunter-gatherer clan to drones, AI and space. **No culture switching between eras.**
- **Phase 1 – the nomad phase (Paleolithic):** historically flavoured hunting and gathering with no permanent home. The point of the phase is to explore part of the map and find the best place for the first village. Inspired by Humankind's Neolithic era.
- **Phase 2 – the settled ages:** plays very much like Civ, from the first village (Neolithic) through the Bronze, Iron and later ages to the Information Age. The space/future end is technologies and projects only (no space colonies).
- Inspirations: Civilization (4, 5, 6, 7), Colonization, Humankind, Crusader Kings (governance, council), Frostpunk (book of laws), Ara: History Untold (formations).

## Design pillars
- **Less micromanagement than Civ:** every unit that only exists to be clicked around (workers, spies, missionaries, traders) is replaced by a minister in the UI. Only tactical units stay on the map. See `government/ministers.md`.
- **Place matters:** where you camp and settle decides what your people learn and become (no science in the early ages; knowledge comes from the land and from what you do). See `knowledge/learning-and-research.md`.
- **Same rules for everyone:** rival AIs follow the player's rules (camps, founding, knowledge, combat).
- **Swappable assets:** graphics and other assets can be replaced easily (`art/assets.json`, a missing file falls back to a drawn placeholder).

## Ages (decided 30 Nov: real historical names, calendar in sync)
Named as historians and archaeologists name them. The **calendar follows history**: how many years a turn covers depends on the historical age the year is in, so a game of about 440 turns runs from 12,000 BCE to 2050. The player's own age can run ahead of or behind the calendar, as in Civ (the turn counter's tooltip says which). Built 30 Nov: `AGES` (with `from` and `ypt`), `year_of`, `history_age` in `game_data.gd`; turn counter above End Turn; the age screen when entering an age.

| # | Age | Years | Years per turn | Calendar reaches it at turn | Defining features |
|---|---|---|---|---|---|
| 0 | **Paleolithic** (the nomad phase) | 12,000–9,600 BCE | 50 | 1 | Hunters and gatherers following herds; flint, spear-thrower, bow, sewn furs; fire, cave paintings, burials; the dog is tamed |
| 1 | **Neolithic** (from founding the village) | 9,600–3,300 BCE | 100 | 49 | Farming and herding, permanent villages (Jericho, Çatalhöyük), pottery and weaving, ground stone axes, megaliths, copper towards the end |
| 2 | **Bronze Age** | 3,300–1,200 BCE | 50 | 112 | Bronze and tin trade; the first cities and states (Sumer, Egypt, Indus, China); writing, laws, calendar, mathematics; wheel, chariot, sail; pyramids; collapse around 1,200 BCE |
| 3 | **Iron Age** | 1,200–500 BCE | 25 | 154 | Iron for everyone, alphabet, the first coins |
| 4 | **Classical Antiquity** | 500 BCE–500 CE | 25 | 182 | Philosophy; empires (Persia, Rome, Maurya, Han), roads and aqueducts; world religions |
| 5 | **Middle Ages** | 500–1450 | 20 | 222 | Feudalism, castles, guilds; Islamic golden age, Song China, Vikings; compass, paper, gunpowder; the Black Death |
| 6 | **Early Modern** | 1450–1750 | 10 | 270 | Ocean-going ships and world trade; printing, renaissance, reformation; firearms; scientific revolution, banks |
| 7 | **Industrial Age** | 1750–1914 | 4 | 299 | Steam, coal, factories, railways, telegraph; revolutions and nation states; electricity, vaccines |
| 8 | **Modern Age** | 1914–1990 | 2 | 340 | Engines, flight; world wars and nuclear weapons; radio, TV, antibiotics; the space race |
| 9 | **Information Age** | 1990– | 1 | 378 (2050 at 438) | Internet, AI, genetic engineering, renewable energy; climate; space as the goal (end of the game, "to Stars") |

Not used: Copper Age (4,500–3,300 BCE) is folded into the end of the Neolithic.

**Entering the next age (decided and built 4 Dec, as in Civ):** Paleolithic → Neolithic by founding the village. After that your age is the age of the most advanced technology you know; nothing is locked by age, and there are no era stars. Fame (the score) comes from technologies, new ages, wonders and founding. Cost rises along the tree (`knowledge/tech-tree.md`).

## Core decisions (summary)
- Turn-based, 2D hex now; the map will be rebuilt in **full 3D in Civ 4 style after the game mechanics are done** (`art/map-graphics-plan.md`).
- Many cities, unique civilization bonuses, rival AI civs from the start that can't be eliminated, bandits/barbarians, points of interest.
- Starting civilizations: Egypt, Mongols, Norse, Mesopotamia; the player picks civilization + famous leader, number of opponents, difficulty and map type.
- Movement inspired by Humankind and Civ: multi-hex moves, terrain affects how far you go. Stacks of up to 3 units (5 later with technology).
- Ministers (famous historical people, UI only) instead of great people as units. Government emerges from laws (Frostpunk-style book of laws), Crusader Kings-inspired.
- In-game text and names are English; design discussion is in Swedish.

## Documents
| Folder | Document | What it covers |
|---|---|---|
| overview | `game-overview.md` | This page |
| roadmap | `todo.md` | Open work and decisions to make, in order |
| roadmap | `built-log.md` | What has been built, by date |
| nomad-phase | `map-and-resources.md` | Resources, hidden resources, natural wonders, places, the City sites lens |
| nomad-phase | `camp-and-clan.md` | The Clan, camps, equipment, build queue, founding the village, raids, events |
| nomad-phase | `heritage.md` | Heritage domains, levels and bonuses, free technologies at founding |
| units | `combat-and-levels.md` | Unit levels, stack combat, formations, supply, upkeep, standing orders |
| units | `war-chief.md` | The Leader unit (War Chief), skill tree, ranks |
| knowledge | `tech-tree.md` | Six branches, technologies of the Paleolithic, Neolithic and Bronze Age, next age, cost, later ages |
| knowledge | `learning-and-research.md` | No science early: learning from land and actions, research via the science minister |
| government | `ministers.md` | The minister system: slots, windows, tasks, agents, replaced units |
| government | `minister-candidates.md` | The historical people per civilization and their bonuses |
| government | `laws-and-governments.md` | Book of laws and the 19 forms of government |
| ui | `interface.md` | Screens, panels, lenses, map markers, planned minister windows, open UI questions |
| art | `map-graphics-plan.md` | Plan for the 3D map and map generator (Civ 4 style) |
| art | `map-icons.md` | Map icon decisions, spec and prompts |
| art | `graphics-prompts.md` | Prompts and workflow for units, Clan, animals, buildings, terrain; file organisation |
| art | `sprite-sheet-prompts.md` | Prompts for sheets with several icons/sprites per image |
| marketing | `trailer-concept.md` | Trailer storyboard and start screen idea |

Outside the project docs: the game's own `README.md` (rules, controls, cheat console, code layout) and `art/README.md` (graphics files, swappable assets, folder structure) in the project folder `F:\Bibliotek\1 - Utveckling\Claude_Civlike`. Sound and music plan: Docs "From Embers to Stars — Ljud och musik".

## Code (29 Nov)
The game scene's script is a chain where each file extends the one before: `main_state.gd` (all constants and variables, small shared helpers, declarations) → `main_world.gd` → `main_knowledge.gd` → `main_units.gd` → `main_camp.gd` → `main_ai.gd` → `main_events.gd` → `main_ui.gd` → `main_draw.gd` → `main.gd`. Tunable game data in `scripts/game_data.gd`. Details in the game's README (Code layout). Changes are tested headless in Godot 4.7.2 before they are copied into the project; backups of scripts before big changes go in `source/backup_<date>/`.
