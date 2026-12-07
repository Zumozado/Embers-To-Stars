# From Embers to Stars — instructions for Claude

A turn-based hex 4X strategy game in **Godot 4.7** (Civilization-like), from a nomad clan around a fire to the stars. Developer: Kristoffer. Today the **nomad phase (phase 1)** is playable; founding the first village ends the game until phase 2 is built.

## Standing wishes (always follow)
- **Reply in Swedish.** In-game text, names, code and docs are **English**.
- **Keep the docs up to date** in the same change: `README.md` (rules, controls, code layout), `art/README.md` (graphics files) and the design docs in `docs/`. Remove outdated parts instead of leaving them.
- **Gather requirements before big design features:** ask a few focused questions (options, a recommendation) before building something large.
- **Game mechanics first;** the full 3D map rebuild (Civ 4 style) comes after (`docs/art/map-graphics-plan.md` when exported).
- **Assets must be swappable** (`art/assets.json`; a missing file falls back to a drawn placeholder).
- **Send/attach screenshots** of visible results.
- **Population can never be bought** (no trading materials or food for people).
- **Same rules for everyone:** rival AIs follow the player's rules.
- **Less micromanagement than Civ:** click-around units (workers, spies, traders…) become ministers in the UI.

## Code layout
- The game scene's script is a chain where each file extends the one before:
  `main_state.gd` → `main_world.gd` → `main_knowledge.gd` → `main_units.gd` → `main_camp.gd` → `main_ai.gd` → `main_events.gd` → `main_ui.gd` → `main_draw.gd` → `main.gd` (all in `scripts/`).
- A function called from an **earlier** file in the chain needs a stub (declaration) in `main_state.gd`.
- Constants and state live in `main_state.gd`; tunable game data (techs, resources, terrain, wonders…) in `scripts/game_data.gd`. Other: `tribe.gd`, `band.gd`, `art.gd`, `assets.gd`, `cheats.gd` (console: § / ` / F12), `hex.gd`, `ui_theme.gd`.
- GDScript: avoid `:=` where the type can't be inferred (use an explicit type), use `Array.assign()` for typed arrays.

## Testing
- Parse check: `godot --headless --check-only --script res://scripts/main.gd` (check each chain file separately if errors are hidden).
- Test scripts live in `tests/` (run with `godot --headless -s res://tests/<name>.gd`; `paleo.gd` pacing, `deplete.gd` land depletion, `calib.gd` site-star calibration, `settle.gd`/`camppick.gd`/`vpick.gd` site picker, `borders.gd` borders, `paleo_ui.gd` screenshots). On a fresh clone run `godot --headless --import` once first.
- Headless simulations / rule tests as small `SceneTree` scripts (e.g. a test that ends turns with the player as AI and prints when rivals found their villages; rivals should found around turns 50–70).
- Screenshots: run a test script with a window (or `xvfb-run` on Linux, `--rendering-driver opengl3 --resolution 1600x900`) and save `get_viewport().get_texture().get_image()`. Close event popups by freeing CanvasLayer nodes with layer 20.
- Back up scripts before big redesigns only if not committed — Git history is the backup now.

## Design docs (`docs/`)
- `overview/` — game overview (ages, pillars), settlements (ladder, site rating), borders and influence.
- `nomad-phase/` — camp and Clan, heritage, map and resources.
- `knowledge/` — tech tree (six branches, ages, cost), learning and research.
- `ui/` — interface.
- `roadmap/` — `todo.md` (open work, decisions) and `built-log.md` (what was built, newest first). Update both when something is built or decided.
- The same docs also live in the claude.ai Project "Civilization like game"; the repo copy is the one to keep current from now on.

## Art pipeline (short)
Meshy → Mixamo → Blender scripts in `source/blender/units/` → sprite sheets in `art/units/`. Four-legged animals: Meshy static model rigged by code (`render_meshy_animal.py`). ChatGPT sheets in `source/chatgpt_sheets/` are cut by `cut_sheets.py`. `art/` = what the game loads, `source/` = raw material. Binary files are plain Git for now (no LFS); no single file is over 20 MB. If the repo grows, consider `git lfs migrate`.
