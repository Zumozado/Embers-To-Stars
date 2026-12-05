# From Embers to Stars — settlements (decided 30 Nov 2026, updated 4 Dec)

How places people live in are named and grow, from the nomad camp to the megacity. Ages are in `overview/game-overview.md`. In-game names are English.

## Two kinds of places
- **Outpost:** claims land but has no people. Built by a **military unit** (Hunter, Warrior, later others) on the hex it stands on; that unit is also what defends it. Claims the hexes around it (radius 1) as territory at once (built 4 Dec), guards resources and borders, does not grow by itself. Can be built already in the nomad phase. Touching a settlement's border it is attached to it.
- **Settlement:** has people and grows in steps by population. Each step also needs the right age or technology (historically cities needed surplus, trade, writing and rule, not only people).

## Founding a settlement (updated 4 Dec)
- **Naming (decided 4 Dec):** the action and the picker say **settlement** — Found Settlement [F], "Best settlement sites", the Settlement sites lens — because the same mechanic will found every later settlement. What gets founded is still a **Village**, the first step of the ladder.
- **No outpost needed any more** (dropped 4 Dec; the 30 Nov rule "only at one of your outposts" is gone). Outposts still claim land and keep other peoples out.
- Requirements (decided 3 Dec): **all 6 Paleolithic technologies**, **10 people**, the Clan camped there for 3 turns, at least 4 hexes from another settlement (`nomad-phase/camp-and-clan.md`).
- **Choosing the site (decided and built 4 Dec, Civ style):** Found Settlement [F] marks all good village sites on the visible map with stars and their strongest yields; the same mechanic will be used for founding cities later, when sites matter even more. Rating below.
- **Outposts (decided and built 3 Dec):** no limit; building one takes a military unit 2 turns and costs nothing; an enemy unit walking into an empty outpost (or beating the units on it) destroys it; the unit doesn't have to stay, but a unit fortified on its own outpost gets +25 % defence. Other peoples can't camp, found or build outposts on claimed land (territory, 4 Dec), nor outposts within 2 hexes of an outpost.

## Site rating (built 4 Dec)
One rating (`_settle_rating`, `_settle_scan` in `main_camp.gd`) serves camps, the village and later cities; only the area and the values differ.

| | Camp (Make Camp) | Settlement (Found Settlement) |
|---|---|---|
| Area | 7 hexes (radius 1) | 19 hexes (radius 2); cities later radius 3 |
| Food | food a turn with the Clan's people on the land, room for workers | preliminary yields per terrain (`SITE_YIELDS`), river +0.5, resources' village food |
| Production | materials a turn from resources | terrain (forest, hills), resources, Flint Quarry |
| Science | knowledge a turn of technologies not yet known (furthest behind ×1.5) | mountains, Painted Cave, natural wonders |
| Faith | spiritual heritage a turn from sacred places | Sacred Grove, Painted Cave, Mineral Spring, Ochre Pit, natural wonders |
| Defence | +2 on a hill, +1 with mountains next to it, +1 on a river | the same |
| Fresh water | river or lake | river or lake (more food and growth) |
| Harbour | — | coast next to the centre |
| Nearness | walking distance; other peoples close (minus) | other peoples within 5 hexes (minus) |

- **Display:** every valid hex on the visible map tinted by stars (0–5); all good sites (3+ stars, at least 2 hexes apart for camps, 3 for villages) marked with a number, stars and the icons of their two strongest yields (~ fresh water, ▲ hill); a panel lists the best with values, pros and cons (Show, Camp here / Settle here); hovering any hex shows its rating.
- **Stars:** calibrated 4 Dec so that 3 stars ≈ the best 25 %, 4 stars the best 10 %, 5 stars the best 3 % of sites (`SITE_STAR_*`, `CAMP_STAR_*`).
- **Preliminary values** until the village's yields are designed: grassland food 2; plains food 1, production 1; forest food 1, production 2; hills food 0.5, production 2; tundra food 1; mountains science 1; coast and lake food 1; natural wonders faith 2, science 2. Weights: food 0.25, production 0.3, science 0.6, faith 0.4, defence 0.6, fresh water +2, harbour +1, others close −2.
- The Settlement sites lens [1] and the rivals' choice of village site use the village rating.

## The settlement ladder
No Hamlet step (decided 30 Nov): a settlement becomes a Village directly, because reaching Village has a population requirement.

| Step | Requirement | Historical | Gives |
|---|---|---|---|
| **Camp** | Nomad phase (no levels, decided 3 Dec) | Seasonal camps, Ohalo II, Gönnersdorf | Camp, portable equipment |
| **Outpost** | A military unit claims the hex | Trading posts, mining camps | Land around it (radius 1), no growth |
| **Village** | 5+ population (the first village: founding requirements, 10 people) | Jericho, Çatalhöyük, Skara Brae | Radius 2 (decided), fields, pastures |
| **Town** | 10+ and the Bronze Age (or Weights and Measures) | Mohenjo-daro, Knossos, Troy | Market, walls, more building slots |
| **City** | 18+ and Writing or Kingship | Uruk, Memphis, Babylon | Radius 3, palace and temple, can be the capital with ministers |
| **Metropolis** | 30+ and Classical Antiquity | Rome, Alexandria, Chang'an | Great wonders, aqueduct, more districts |
| **Megacity** | 50+ and the Industrial or Modern Age | London 1900, Tokyo | Industry, metro, airport |

Thresholds accepted 30 Nov as a starting point; tune when village growth is designed. A settlement that has the population but lacks the technology stays at its step, with a warning (like a Civ city lacking housing).

## Population shown as inhabitants (decided 30 Nov)
Population points drive the rules; next to them the game shows a **number of inhabitants** that grows with the age, e.g. one point ≈ 50 people in the Neolithic, hundreds in antiquity, thousands later (numbers to be set). So Rome can have a million inhabitants without the game counting them.

## New settlements
- **Settlers** trained in a village or city (Neolithic on) cost population; they choose a site with the same picker and found a Village there once its population requirement is met (open: whether they still need an outpost).
- Outposts without people claim resources (copper, tin) or border land and don't grow until someone moves in. They can be attached to a settlement (decided 4 Dec).
- Border growth beyond the base radius and influence pressure: `overview/borders-and-influence.md`.
