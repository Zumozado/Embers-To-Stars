# Knowledge — learning and research (updated 4 Dec 2026)

How technologies are gained. **Decided 3 Dec: crafts and technologies become one tree.** Until Writing there is only **learning by doing**. After Writing you research as in Civ, and doing gives a small bonus. The technologies themselves (six branches, decided 4 Dec) are in `knowledge/tech-tree.md`; the camp, equipment and founding in `nomad-phase/camp-and-clan.md`.

**Status:** built 3–4 Dec for the nomad phase and the founding. Numbers below are the built values; tune after playtesting.

## Decided 3–4 Dec

### One tree
- **No separate craft system.** Phase 1 has **6 Paleolithic technologies** (table below).
- **All 6 must be learned to found the village** (with 10 people, at one of your outposts). That is the nomad phase's goal.
- Every Paleolithic technology has an effect in phase 1 **and** leads to Neolithic technologies, so it stays relevant in phase 2.
- Heritage stays separate (the people's character); its levels keep pushing technologies, and **at founding it gives free Neolithic technologies** (built 4 Dec, table in `knowledge/tech-tree.md`).

### Mode 1: learning by doing (start → Writing)
- **The player does not choose** what to learn. Each technology has a meter, filled by the land, actions, finds and events.
- **A full meter = learned, free**, effect at once. No materials are spent on learning.
- **Neolithic technologies are learned in the village only** (decided 4 Dec, replaces the 50 % pre-fill): nothing fills before founding, and the camp screens show only what can be learned now. A meter can fill to half while a prerequisite is missing.
- **No age lock** (decided 4 Dec): after founding, any technology whose prerequisites are known can be learned.
- Every technology needs **at least 3–4 sources in different terrains**, one of them an ordinary action that always exists, so that no map blocks the village.
- Writing is reached through doing too (Tally Marks in the Neolithic).

### The 6 Paleolithic technologies
| Branch | Technology | Phase 1 effect | Leads to (Neolithic) | Learned by | Equipment it unlocks |
|---|---|---|---|---|---|
| Food | **Foraging** | food store +30 %, +2 food by a river, rivers cost +1 to cross | Cultivation, Pottery, Fishing | gathering, Wild Wheat, berries, water in the land, curiosities | Grinding Stones, Storage Baskets, Fishing Nets |
| Industry | **Stone Tools** | equipment costs 4 instead of 5 | Ground Stone Tools, Copper Working | Flint Bed, Obsidian, Flint Quarry, hills, building | Tool Kit |
| Industry | **Fire Mastery** | wolves attack rarely, food store +25 % | Pottery, Copper Working | wolves, wood, every turn in camp | Stone Hearth (fire pit tier 2) |
| Trade & Travel | **Hide Working** | +1 movement, desert costs 1, no cold damage | Trailcraft, Weaving, Barter | hides from hunting, moving the camp, meeting peoples | Hide Tents, Travois |
| Military | **Hunting & Tracking** | +1 hunt strength, fewer wounds, taming +20 % | Warbands, Archery, Animal Husbandry | hunting, fighting, taming | Hunting Blind |
| Society & Faith | **Rituals** | heritage from places, morale | Ancestor Worship, Shamanism, Megaliths | ochre, caves, natural wonders, people lost | Ritual Drum, Medicine Pouch |

### Built 3 Dec — sources (points)
- **Every turn camped ("The land and camp life"):** life in camp Fire Mastery 1.9, Rituals 1.9, Stone Tools 1.4, Hunting & Tracking 0.9, Hide Working 0.9, Foraging 0.2 (`TECH_CAMP_TURN`); terrain of each land hex: grassland Foraging 0.1, plains Foraging 0.08 + Hunting 0.1, forest Foraging 0.08 + Fire 0.1, hills/mountain Stone Tools 0.3, tundra Hide Working 0.3 + Fire 0.15, desert Hide Working 0.3 + Stone Tools 0.1 (`TECH_LAND_TERRAIN`); resources and places add more (e.g. Wild Wheat and Berry Thicket Foraging 1.5, Flint Bed/Obsidian Stone Tools 2, Ochre Pit Rituals 2, Bison Range/Horse Pasture Hunting 1.5, caves and groves Rituals 1.5); river or shore Foraging 0.6 once per camp.
- **Actions:** successful hunt Hunting 5 + Hide Working 4 + Fire 1.5 + Stone Tools 0.5; failed hunt Hunting 2; fight Hunting 3; wolves Fire 4 + Hunting 2; taming Hunting 4; breaking camp Hide Working 5; every equipment built or upgraded Stone Tools 3; a person lost Rituals 6.
- **Finds and events:** places 4–8 (cave Rituals 8, quarry Stone Tools 8, wild grain Foraging 8); curiosities Foraging 2–3; each new hex explored Hide Working 0.1; a new people Hide Working 4; a heritage level 6–8 in its Paleolithic technology.
- The Neolithic sources in the same tables (e.g. Clay Bank → Pottery, salmon → Fishing) only count after founding. Slings' sources went to Archery and Dugout Canoes' to Fishing when they merged (4 Dec).
- Learning a Paleolithic technology also gives **+8 heritage** in its domain (Foraging → Agrarian, Hide Working → Wayfinding, Hunting → Martial, Stone Tools and Fire → Craft, Rituals → Spiritual).
- **Pacing (headless runs, 4 Dec):** rivals learn all six around turns 50–60 and found around 58–70; Foraging comes first (~turn 30), Rituals and Stone Tools last.
- **Where it comes from:** hovering a technology in "This camp teaches" (camp screen and Knowledge screen) lists its sources per turn (`_camp_teaches_parts`).
- **Interface:** Knowledge [K] has six branch rows, a Paleolithic column ("✓ Learned"), the Neolithic columns ("learned in the village"); every technology's tooltip shows effect, how to learn it and what it unlocks; a line "Furthest behind: X (n %) — how to learn it". Cheat: `learn <id|all|paleo>`.
- Data: `TECHS` (age 0/1, `branch`, `effect`, `hint`, `unlocks`, `heritage`), `PALEO_TECHS`, `HERITAGE_TECH`, `TECH_*` in `scripts/game_data.gd`; `_tech_open`, `_tech_cap`, `_tech_cost`, `_tribe_age`, `_tech_learned`, `_next_to_learn` in `main_knowledge.gd`; `_heritage_techs` in `main_camp.gd`.

### Mode 2: research (after Writing)
- **As in Civ:** Writing opens the Science minister (choice of 2 people, `government/minister-candidates.md`); one technology at a time, paid with science (scribes, knowledge buildings, population). Cost and turns on each card; Shift-click queues.
- **Doing gives a small bonus:** actions in the branch of the technology being researched give it extra points (e.g. fighting a lot while researching a Military technology). Proposal: Military +3 % of the cost per battle; Trade & Travel per trade; Food per new field; Society & Faith per shrine/temple; Industry per building; Knowledge per new knowledge building; at most 50 % of the cost from actions.
- **Ministers have their own bonuses, not tied to branches** (decided 4 Dec).
- **Cost rises along the tree** (decided and built 4 Dec), stronger when you push one line: cost per age 100/100/250/500 (then ×1.8), +10 % per technology already known in the same branch, −20 % if a met people knows it. It applies to learning by doing too (from the Neolithic); details in `knowledge/tech-tree.md`.
- Switching science minister (slot empty 3 turns): research continues without the minister's bonus.

## Open
1. **Steering before Writing (biggest risk):** from founding (~turn 50) to Writing (~turn 110) the player never chooses what to learn. Proposal: indirect steering in the village (village focus, buildings and ministers give a branch +50 % learning).
2. Pacing for the player: target all 6 around turns 40–50 (rivals ~50–60); check in playtesting.
3. Does doing keep filling all technologies after Writing, or only the bonus? (Assumed: only the bonus.) Eureka-like one-off head starts after Writing — keep or drop?
4. Choice events that push a technology — which?
5. Balance of the cost numbers once research exists.
