# Nomad phase — heritage (updated 7 Dec 2026)

Heritage is the nomad age's progress: seven domains that collect points from what the people do. **Heritage ends after phase 1** — it exists to give a relevant bonus going into phase 2, not as a meter that lives on (so minister bonuses never involve heritage). Data: `HERITAGE`, `LEVELS`, `LEVEL_BONUS` in `scripts/game_data.gd`.

## Domains and levels
Four levels per domain, at **25, 60, 120 and 200** points.

| Domain | Grows from | Level 1 | Level 2 | Level 3 | Level 4 |
|---|---|---|---|---|---|
| **Martial** | Hunters' kills, fighting, food gathered from Bison Range, trappers | +10 % hunt success | Hunts wound 25 % less | +1 strength for all bands | Big prey gives +50 % food |
| **Pastoral** | herding, taming, food gathered from Horse Pasture | +15 % taming chance | Herds don't slow bands | Herds grow faster | Wolves rarely take herds |
| **Agrarian** | gathering (all food from the land not counted elsewhere) | +20 % food from gathering | Land regrows faster around camps | Curiosities give double food | Tribe grows faster |
| **Wayfinding** | exploring | +1 vision | +1 movement | Hills cost 1 less | Forest costs 1 less |
| **Riverfolk** | fishing and water | +25 % food from Fishing Nets; +1 food a turn for a camp by water | Rivers cost only +1 to cross | River and shore hexes cost 1 movement | Canoes can be built at a camp by water |
| **Spiritual** | sacred places | Wounds heal faster | +50 % heritage from points of interest | Wolves avoid your camps | More births in camp |
| **Craft** | toolmaking | +1 strength when hunting | Camp work +15 % | Food store +25 % | Failed hunts never kill outright |

Level bonuses apply **during the nomad age only**. Riverfolk (added 28 Nov) is the nomad age's water heritage and grows into **Seafaring** in later ages; it grows from a camp by water (+0.3/turn), food gathered from Salmon Run and Shellfish Beds (since 7 Dec), each fisher (+0.5), each known Salmon Run or Shellfish Beds in the camp's area (+0.6) and events (The Flood, The Great Fish Run, A Whale on the Shore). Constants `RIVERFOLK_CAMP`, `RIVERFOLK_FISHER`, `RIVERFOLK_FISH_RES` (`main_state.gd`).

## What heritage also gives
- **Hidden resources:** Wild Wheat (Agrarian 2), Obsidian (Craft 2), Copper (Craft 3), Salt (Wayfinding 1), Healing Herbs (Spiritual 1), Horse Pasture (Pastoral 2).
- **Equipment tier 2:** each piece needs level 2 in its heritage (e.g. Hunting Blind Martial, Fishing Nets Riverfolk) — see `nomad-phase/camp-and-clan.md`. Equipment itself is unlocked by technologies, not heritage.
- **Knowledge:** each new level gives points in its Paleolithic technology (Martial → Hunting & Tracking 8, Pastoral → Hunting & Tracking 6, Agrarian → Foraging 8, Wayfinding → Hide Working 8, Riverfolk → Foraging 6, Craft → Stone Tools 8, Spiritual → Rituals 8). Neolithic technologies get nothing before the village (4 Dec); heritage pays them at founding instead (below).
- **Back the other way:** learning a Paleolithic technology gives +8 heritage in its domain.
- **People trait at founding:** the highest domain becomes the people's trait (shown on the end screen).

## Into phase 2: free technologies (decided 3 Dec, built 4 Dec)
Heritage pays off as a head start in the Neolithic tree when the village is founded (`HERITAGE_TECH`, `HERITAGE_TECH_POINTS`, `_heritage_techs`):

| Domain | Trait | Technology |
|---|---|---|
| Martial | Hunters of the Wild | Warbands (Warrior) |
| Pastoral | Children of the Herd | Animal Husbandry |
| Agrarian | Keepers of the Grain | Cultivation |
| Wayfinding | Walkers of Far Paths | Trailcraft (Scout) |
| Riverfolk | People of the Water | Fishing |
| Spiritual | Dreamers of the Spirit | Ancestor Worship |
| Craft | Makers of Stone | Ground Stone Tools |

- **The strongest domain** (the people trait) gives its technology **fully learned** at founding.
- **Every other domain at level 4** also gives its technology free.
- **Domains at level 2–3** give +25 points in their technology.
- Shown on the end screen and in the log. Replaces the old "major/minor" trait bonuses.
