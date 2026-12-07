# Art and other swappable files

## Project folders

| Folder | What it holds |
|---|---|
| `scenes/`, `scripts/`, `shaders/` | the game itself |
| `art/` | every file the game loads: `brand/` (title painting, logo, app icon), `fonts/` (Cinzel, Alegreya, with their licences), `terrain/`, `sprites/`, `ai/` (leaders, wonders, events), `units/` (animated unit figures), `icons/` (yields, materials, resources, unit symbols), `structures/` (camp buildings), later `sound/`, `music/` |
| `source/` | raw material the game never loads, ignored by Godot (`.gdignore`): `blender/` (render scripts; `blender/units/` for animated units and the sheet cutter), `mixamo/<set>/` (rigged model and one FBX per animation, named `<set>_<anim>.fbx`), `meshy/` (models from Meshy), `concepts/` (concept images for 3D models), `chatgpt_sheets/` (original icon and sprite sheets, and the original terrain and water images before they were made seamless), `terrain_old/` (the earlier Blender ground textures), `quaternius/` (3D models), `fonts/` (unused font weights) |

The game never uses a file path in code. It asks for a **logical asset**, for example
`Assets.texture("event", "mammoth")`, and `art/assets.json` says which file that is.
If no file exists, the game falls back to its own drawing, so you can add, replace or
remove art one file at a time without touching any code.

## Where the game looks

For every asset, the first file found wins:

1. `user://packs/<pack>/…` (on Windows: `%APPDATA%\Godot\app_userdata\Civlike PoC - Nomad Phase\packs\<pack>\…`),
   for players and modders. Works in an exported game, no re-import needed.
2. `res://art/packs/<pack>/…`, packs that ship with the game.
3. `res://art/…`, the base art.

`<pack>` is chosen under **Settings → Graphics pack** ("Standard" = base art only).
A pack only needs the files it changes. Everything else comes from the base art.

## Kinds of assets (art/assets.json)

| Kind | File (relative) | Used for |
|---|---|---|
| terrain | `terrain/{id}.png` | seamless ground texture per terrain type. `water` is drawn larger (560 game px per repeat) and a second drifting copy makes the waves move (`shaders/water_tex.gdshaderinc`); rivers use a lighter copy of the same texture; missing = flat colour. **Land** is drawn as one surface by `shaders/ground.gdshader`: each pixel blends the textures of the three nearest hexes along wavy, noisy borders, so terrain types flow into each other with no hex lines. All land textures are put in one texture array (resized to the size of the first); if any land terrain has no texture the old per-hex drawing is used. **Rivers** follow hex edges in the rules, but are drawn wandering: the path is pushed sideways by noise (long bends and short wiggles, `MEANDER` in `main.gd`) and the width swells and narrows; the ends stay put so junctions and mouths meet. **River mouths** are drawn in code (no picture): over the last stretch before the sea or a lake the river widens (`ESTUARY_LEN`, `MOUTH_FLARE` in `main.gd`) with sandy banks, shallows and a sandbar, and its water's edges soften and fade out just before the shore. There the coast shader opens the beach into shallow water (`mouth_cut` in `shaders/coast.gdshader`): the opening starts as wide as the river (its half-width is passed with each mouth) and flares out like a trumpet, with sandy edges, so the banks run smoothly into the coastline with no line where the river ends |
| sprite | `sprites/{id}.png` | trees and rocks on the map; **mountains**: one painted mountain per mountain hex, `mountain0`–`mountain5` (temperate), `mountain_snow0`–`2` (used next to tundra), `mountain_dry0`–`2` (next to desert), picked per hex, drawn about 2.5 hexes wide from its foot with a little jitter so neighbours grow into ranges (`MOUNTAIN_SIZE`, `_draw_mountain` in `main.gd`; any missing variant falls back to a temperate one); **hills**: one painted group of low hills per hills hex, about 2.2 hexes wide, `hills0`–`5` (temperate), `hills_cold0`–`2` (next to tundra), `hills_dry0`–`2` (next to desert) (`HILLS_SIZE`, `_draw_hills` in `main.gd`); **forests**: one painted forest patch per forest hex, about 2.25 hexes wide, picked by distance from the middle of the map (the equator): `taiga0`–`2` near the cold edges or next to tundra, `jungle0`–`5` in the warm belt around the middle, `forest0`–`2` (broadleaf and mixed) in between, with wavy borders (`FOREST_SIZE`, `JUNGLE_BELT`, `TAIGA_FROM`, `_forest_kind` in `main.gd`; jungle is looks only, same rules as forest; without the pictures the old scattered trees are drawn); places `poi_<id>`, natural wonders `nw_<id>`, curiosities `curio_<id>` (missing = drawn medallion) |
| sprite_sizes | `sprites/manifest.json` | draw size per sprite. A pack's file is merged over the base, so list only what changes |
| leader | `ai/leaders/{id}.png` | leader portraits (start screen, diplomacy) |
| event | `ai/events/{id}.png` | picture at the top of an event window |
| wonder | `ai/wonders/{id}.png` | wonder pictures in the camp screen |
| resource | `icons/resources/{id}.png` | map resource icons (ids in `GameData.RESOURCES`). Missing = drawn badge |
| unit | `units/{set}_{anim}.png`, `units/{set}_portrait.png` | animated unit figures on the map and portraits on the stack cards (see below) |
| unit_meta | `units/{set}.json` | frame size, fps, loop and feet position for each animation of a unit set |
| structure | `structures/{id}_{tier}.png` | camp equipment on the camp screen's cards of what is built (`fire_pit_1` …); a missing tier uses tier 1, a missing image is drawn in code (Storage Baskets and Grinding Stones have no image yet). `hide_tents_1`, `fire_pit_1` and `travois_1` are also used on the map. The images of the fixed buildings (drying racks, storage pit, knapping site, ancestor stone, watchtower, palisade) are kept for the village in phase 2 but not used in the nomad age since 3 Dec |
| icon | `icons/{id}.png` | `icons/yields/<id>` (food — one kind of food since 7 Dec, pointed at food_plants.png by an override in `assets.json`; food_game is kept for later use; production, gold, science, faith, culture), `icons/materials/<id>`, `icons/units/<symbol>` (white symbol in the unit pin: hunter, warrior, scout, clan in use; commander, archer, horse, siege, boat ready for later units), `icons/resources/<id>` (all 17 resources) |
| animal | `units/animal_<id>_<anim>.png` + `units/animal_<id>.json` | animated map animals, same sheet format as the units (6 directions × frames; idle, walk, death). Rendered from the free Quaternius pack in `source/quaternius/` with `source/blender/units/render_animal.py <id>` then `assemble.py animal_<id>`. Bison and mammoth come from Meshy instead (`source/meshy/<id>_meshy.glb`, concept images in `source/meshy/concepts/`): `source/blender/units/render_meshy_animal.py <id> <glb> <out> blend=<path>` builds a simple four-legged rig from the static model, weights it by geometry, animates idle/walk/death by code and renders the same sheets (rigged scenes saved as `source/blender/units/animal_<id>.blend`); a new animal needs its leg, spine, tail (and trunk) positions in `ANIMALS` in that script. In use: `deer`, `horse`, `wolf`, `bison`, `mammoth` (`Art.WILD_SPRITES`, drawn at `WILD_SCALE` 0.62; three per group, or the spots in `Art.WILD_HERD`: two bison, one mammoth; standing animals face different ways, a moving herd faces where it goes, a killed animal plays its death animation and fades). Goats still use the drawn shape |
| title_background, logo | `brand/title.png`, `brand/logo.png` | title page painting and logo (the app icon is `brand/icon.png`, set in project.godot) |
| font_title | `fonts/cinzel/Cinzel-Bold.ttf` | titles and headings |
| font_body, font_body_bold, font_body_italic, font_body_bold_italic | `fonts/alegreya/Alegreya-*.ttf` | all other text |
| sound, music | `sound/{id}.ogg`, `music/{id}.ogg` | reserved for sound |

## Replacing something

- **One picture:** save a file with the same name in a pack folder, e.g.
  `packs/mine/ai/events/mammoth.png`, and pick the pack in Settings.
- **Point one id at another file:** add it under `override` in `assets.json`, e.g.
  `"event:mammoth": "ai/events/mammoth_v2.png"`.
- **Move a whole kind:** change its pattern under `paths`.
- **A new kind:** add a line under `paths` and ask for it in code with `Assets.texture("<kind>", id)`.

Images can be any size; they are scaled to fit. Keep the same aspect ratio as the original
(events and wonders 16:9, leaders roughly square).

When exporting the game, include `*.json` in the export filter (Export → Resources →
"Filters to export non-resource files") so `assets.json` and the sprite manifest are packed.

## Animated units

A unit kind is linked to a sprite set in `Art.UNIT_SPRITES` (`"band"` → `hunter`). A set is:

- `units/<set>_idle.png`, `_run.png`, `_attack.png`, `_death.png`: one sheet per animation. Rows are the six hex
  directions **E, SE, SW, W, NW, NE**, columns are the frames.
- `units/<set>.json`: per animation the frame count, fps, loop, frame size in px, the world size of a frame
  (metres) and the feet position in the frame (`anchor`, 0–1). The game scales every frame to the same px per metre.
- `units/<set>_portrait.png`: the picture on the unit's card in the stack bar.

Figures are drawn one per unit in a stack (1–5, in formation), turn towards where they walk, run while moving,
strike when hunting, and stand idle otherwise. A missing set falls back to the drawn figures.

The Clan is drawn from four sets, `clan_elder`, `clan_woman`, `clan_man` and `clan_child` (`walk` and `idle`), plus `structures/travois_1` as the sled; only the sets that exist are drawn.

To make a new set: rig and animate the model (e.g. Mixamo, "In Place" for walks and runs), put one FBX per animation
in `source/mixamo/<set>/` as `<set>_<anim>.fbx`, add the set to `UNITS` in `source/blender/units/render_unit.py`, run it, then `assemble.py` and `portrait.py` (see the top of each file).

## Icon and sprite sheets from ChatGPT

Several icons can be generated in one image (prompts in the project notes, `art/sprite-sheet-prompts.md`). Save the sheet in `source/chatgpt_sheets/` and list its ids in `SHEETS` in `source/blender/units/cut_sheets.py`; it removes the background, cuts each item out, names and scales it and writes it to `art/`. Sheets in `SOFT_EDGES` (mountains and hills) keep the soft fade at the foot of each object, recoloured from the nearby ground so it doesn't glow white.
