# Borders and influence (decided 4 Dec 2026, partly built 4 Dec)

How a people's land grows in the settled ages and how its standing presses on others. Settlements and outposts: `overview/settlements.md`. In-game names are English.

## Decided 4 Dec
- **Name: Influence.** One measure (no separate culture and influence). Not to be confused with **Fame**, which is the score.
- **Borders grow until they meet another border.** A settlement's step gives its base radius (Village 2, City 3, …); influence then adds one hex at a time beyond it, choosing the best hex, until it reaches someone else's land.
- **No land or settlements change hands by influence.** You can never take another people's land or cities this way; an empty hex both could reach goes to whoever gets there first.
- **Outposts claim land at once** and can be **attached to a settlement**, which then owns their land.
- **Influence pressure changes politics, not borders:**
  - **Annexation:** a people (or settlement) under your pressure resists less when you annex or take its settlements — less unrest, shorter resistance, lower cost. Independent tribes under your pressure can join peacefully.
  - **War against you:** a people under your pressure that attacks you gets war weariness and unrest at home (its people admire you), lower morale and harder recruitment.
  - **Diplomacy:** strong pressure improves relations and trade.
  - It works both ways: a people under strong pressure from others suffers the same.
- **Ministers can't be recruited from other peoples.** Influence may become a tool for **espionage** later (`government/ministers.md`, Intelligence).
- **Postponed until that part is worked on:** buying hexes (ideas: an Overseer task "Claim Land" paid with influence; population allocated as specialists to speed border growth; buildings and laws that make growth cheaper) and which minister owns influence.

## Built 4 Dec (what works before phase 2)
- **Territory:** `tiles[h].owner` (people) and `tiles[h].claim` (an outpost `o:x,y` or settlement `c:i`). An outpost claims its hex and the six around it when finished; a village claims every hex within 2 when founded. Claims only take land nobody owns.
- **Rules on others' land:** nobody can camp, found a settlement or build an outpost there; it counts as enemy land for supply.
- **Border growth:** every settlement makes influence each turn — 2, +0.2 per population, +1 per natural wonder in its land and per wonder its people built (`INFLUENCE_*`). The first hex beyond the base costs 8, each further 4 more (`BORDER_COST_*`); the border takes the free hex next to it with the best preliminary yields, resources, places and river, preferring hexes close to the settlement; at most 6 hexes out (`BORDER_MAX_RADIUS`) and never over another people's camp. Stops when it meets other borders.
- **Attaching outposts:** own outposts whose land touches a settlement's border are attached automatically; their land becomes the settlement's and stays if the outpost falls. A lone outpost that falls releases its land.
- **Pressure:** each settlement radiates its influence, halving every 3 hexes up to 9 (`PRESSURE_FADE`, `PRESSURE_REACH`); the pressure on a people is the population-weighted pressure on its settlements, or where its Clan or village is while it has none. Levels weak / notable / strong at 1 / 2.5 / 5 (`PRESSURE_LEVELS`).
- **Effects now:** war weariness — a people that raids someone whose influence it is under loses 3/6/10 morale (`WAR_WEARINESS`); independent tribes under strong pressure from a people with a settlement for 10 turns join it (their people move to its nearest settlement, their home becomes its land; `MINOR_JOIN_TURNS`).
- **Display:** borders as coloured lines along the edges of each people's land with a faint wash; hovering shows whose land a hex is (settlement or outpost) and the influence there; the Overview's Peoples tab shows each people's influence on you; Help topic "Borders & influence".
- **Not yet testable by the player:** the player's own borders and pressure start when the village is founded, which still ends the game today; rival villages already grow their borders and press on their neighbours during the nomad phase.
- Code: `main_world.gd` (`_territory_owner`, `_claim_hex`, `_claim_outpost_land`, `_claim_city_land`, `_attach_touching_outposts`, `_borders_turn`, `_pressure_at`, `_pressure_on`, `_pressure_level`, `_war_weariness`, `_minors_pressure_turn`), `_draw_borders` in `main_draw.gd`.

## Pressure model (decided 4 Dec)
- **Calculated per settlement**, with **local effects per settlement** (resistance to annexation or conquest of that settlement, independent tribes joining, unrest in border towns) and **national effects per people** (war weariness, relations, trade, later espionage).
- **Display later:** one number per people in the diplomacy window, a map lens with pressure per hex, the pressure on a settlement when hovering it.

## Sources (ideas, to be decided)
Monuments, Megaliths, wonders, temples, natural wonders inside the border, population, trade, Faith/Culture minister tasks, and a tradition from the strongest heritage at founding.

## Uses (ideas, to be decided)
Border growth, attaching outposts, enacting and changing laws (no civics tree), later espionage. Not recruiting other peoples' ministers.

## Open
1. Balance the numbers once the village plays (growth speed, fade and reach, level thresholds).
2. Which minister owns influence and buying hexes (postponed).
3. Annexation resistance and unrest once conquest and annexing exist; relations and trade effects.
4. A pressure lens.
