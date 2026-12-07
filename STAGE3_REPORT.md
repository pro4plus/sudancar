# STAGE 3 — مشوار السودان (Mishwar Sudan)

**Date:** 2026-12-05 | **Goal:** `goal_5ea27e27291d` | **Engine:** Godot 4.3 stable, GL Compatibility, 1280×720 landscape
**Scope:** Part A — shop variety (user's explicit fix: shops repeated too fast) + Part B — coins, fuel, HUD, crash/restart, save, main menu. No garage/upgrades (Stage 4), no other vehicles (Stage 5), no other environments (Stage 6), no sounds (Stage 7). **Not deployed** — parent publishes after the user approves the preview.

## Part A — Shop variety

### Problem
Stage 2's midground was one 2400 px tile (~80 m of driving) repeating, so the same shops recurred quickly.

### Changes (`environments/khartoum/khartoum_env.gd`)
- **Tile 2400 → 4800 px** (24 slots, two 2400 px halves with different hashes). The same shop appears at most twice per tile, 2400 mid-px apart ≈ **160 m of driving** between identical shops (was ~80 m). Node count stayed sane (~1250 canvas items total, up from ~900 in Stage 2 — not doubled).
- **SHOP_SIGNS 4 → 12 types**, each with its own board colour and goods drawn inside the shopfront:
  - Existing: بقالة، صيدلية، ورشة، مطعم فول (+ ست الشاي، كشك as non-sign shops)
  - New: **مخبز** (bread loaves), **خضار وفاكهة** (produce crates), **عصير** (juice cups), **حلاق** (barber pole + chair), **مكتبة** (bookshelf), **جزارة** (meat cuts), **سوبر ماركت** (shelves), **بنشر** (tyre stack)
- **Poles 4 → 8, trees 8 → 16, street signs 2 → 4** per tile; building heights/colours and roof details vary between the two halves.
- The **sign-zone avoidance system is unchanged** and applies to all new signs (no building/pole/tree crosses an Arabic sign's text). Verified by eye in all screenshots.
- All signs stay engine-rendered Arabic text (Noto Sans Arabic) — nothing baked into images, no real brand names.

## Part B — Gameplay systems

### Sprites (original, Sudanese-inspired)
- `collectibles/coins/coin.png` (1600×1600 RGBA): gold coin, white engraved dove + small palm, beaded/laurel rim. No text, no denomination — it does **not** copy the 1-pound banknote (`~/workspace/user/files/104664_0_bwn2.jpg` was inspiration only) and claims no real value.
- `collectibles/fuel/fuel_can.png` (1920×1280 RGBA): red metal jerrycan, handle, cap upper-left, 7 horizontal ridges, no text/logos.
- Both generated as PNGs, then transparency fixed programmatically (PIL flood-fill: border-connected near-white → alpha 0, 2 px feather). Corners verified alpha 0. Media budget used: 2 of 4 allowed.

### Coins (`scripts/collectibles.gd`)
- **Layout (deterministic, seeded):** coin groups every 750 px (~25 m) from x=600; lines of 4 at ground−70 px; every 4th group an arc of 5 over a nearby crest (apex ground−147 px). **501 coins placed** along the road; all reachable by driving. Coins reset each run.
- **Animation:** spin via scale-x oscillation + gentle bob (±5 px). On pickup: expanding+fading sparkle ring + counter pop.
- **Collection:** distance check vs chassis centre (coin 75 px, fuel 85 px). Uses the PNG sprites when present, else a code-drawn fallback (gold discs / red rect jerrycan).

### Fuel (`scripts/main.gd` + `scripts/collectibles.gd`)
- **Tank:** FUEL_MAX = 100. Drain: **0.9/s base + 1.3/s at full gas + 0.4/s climbing** (slope < −0.10). Full-gas flat = 2.2/s → **~45 s → ~540 m** on one tank.
- **Cans:** 6 placed at **300 / 750 / 1200 / 1650 / 2100 / 2550 m** (first can at 300 m, then every 450 m). Pickup refills the tank to full.
- **Fuel-out:** fuel 0 → engine torque 0, truck coasts; game over when speed < 3 km/h.
- **Flip:** warning label after 0.3 s upside-down, game over after 2.0 s upside-down + stopped (same `_end_run` path as fuel-out).

### HUD (`scripts/hud.gd`)
- Kept: distance + speed (top-centre), big فرامل / بنزين buttons, إعادة button.
- Added: coin counter top-left (coin icon + «× N», pop animation on pickup), fuel gauge top-right (jerrycan icon + 284 px bar, orange, red below 25%), pause button «إيقاف» next to «إعادة».
- **Pause overlay:** استئناف / إعادة / القائمة الرئيسية (tree paused; HUD `PROCESS_MODE_ALWAYS` so buttons work while paused; P key also toggles).
- **Game-over overlay:** «انتهت الجولة!», distance, coins this run, best distance, «رقم قياسي جديد!» in gold when beaten, total coins. Buttons: إعادة اللعب / القائمة الرئيسية.
- Signals: restart / pause / resume / retry / menu_requested.

### Main menu (`scripts/main_menu.gd` + `scenes/menu/main_menu.tscn`)
- Title «مشوار السودان», subtitle «لعبة قيادة سودانية», Play button «العب», best distance, total coins, «المركبة: هايلوكس أبيض».
- Frozen Hilux parked over the Khartoum street (TerrainGenerator + frozen VehicleController). Truck parked on the **left** of the screen; UI on the **right** half (fixed after the first screenshot showed the Play button overlapping the cab).
- This is the new start scene (`project.godot` main scene → `res://scenes/menu/main_menu.tscn`); the game scene loads from Play.

### Save (`scripts/save_manager.gd`)
- `user://save.cfg`, ConfigFile, section `progress`: `best_distance_m`, `total_coins`.
- **Banking rule (documented choice):** run coins are banked to the total when a run ends — on game over, on manual restart (إعادة / R), and on quitting to the menu. Best distance is updated on game over only. Loaded on start (menu + game).

### Sounds — NOT this stage
- `scripts/audio_manager.gd`: stub with no-op `play_coin()` / `play_fuel()` / `play_crash()` / `play_click()` — the Stage 7 hook. No audio files generated. Collection feedback is visual only (sparkle + counter pop).

### Untouched (per task)
Hilux sprites, `hilux_config.gd` physics values, terrain collision shape (`ground_y`), 1280×720. HUD text stays engine-rendered Arabic with Noto Sans Arabic.

## Bugs found and fixed during Stage 3
1. **Giant coin hiding the truck** (mid-run + game-over screenshots): HUD `TextureRect` icons auto-resized to their texture (a 32×32 icon became 1600×1600 — `TextureRect` resizes itself to the texture on assignment, ignoring the later size set). Fix: HUD icons are now `Sprite2D`s (the same pattern the world coins use, which was always correct), 32 px coin / 28 px fuel icon. Verified by `[DBG]` prints, then removed.
2. **Game-over panel overflow**: the second button («القائمة الرئيسية») was cut off at the screen bottom. Fix: compacted the panel (560×420, smaller fonts, separation 10).
3. **Menu overlap**: Play button and stats overlapped the parked truck. Fix: truck parked left (world x=−320), UI moved to the right half.
4. **Headless screenshot crash**: `get_texture().get_image()` is null headless — screenshot helper now guards and returns early with a warning instead of crashing (Xvfb needed for real screenshots).

## Verification

### 1. Import
`godot --headless --path . --import` → exit 0, zero ERROR/WARNING lines.

### 2. Headless autotest (game scene, auto-gas)
- 8 s run: **98.8 m, top speed ~54 km/h — identical to Stages 1–2** (physics untouched), **13 coins in the first 100 m**, fuel 100→82% (2.2%/s at full gas, matches tuning). Restart resets distance/coins/fuel (coins=0, fuel=100%, chassis back to (0, −94.7)).
- `--autotest-long` (40 s): **588.3 m, 95 coins, fuel 56%**. Fuel pickup verified: `[FUEL] picked up at 297.5m — tank refilled`, fuel jumped **55% → 98%** (t=20 → t=21). Second can at 750 m not yet reached in 40 s — pickup code is identical for all cans.
- `--autotest-gameover` (forced fuel-out at 98.8 m / 13 coins): coasted to **137.9 m**, GAMEOVER reason=fuel, coins=21, best=137.9 m, total=21, new_best=true; save check best=137.9 / total=21. **GAMEOVER-FLOW OK.** Zero ERROR lines in all runs (the `ERR_CANT_OPEN` line in Xvfb runs is the known harmless headless noise).
- Flip game over is implemented and shares the `_end_run` path verified above; it was not exercised by the autotest (no flip occurred in any run).

### 3. Rendered screenshots (Xvfb, verified by eye)
- `~/workspace/your_files/mishwar-stage3-menu.png` — title, subtitle, «العب» button right, best 0 m, total 13 (test data from the autotest banking), truck parked left, مخبز shop visible.
- `~/workspace/your_files/mishwar-stage3-midrun.png` — 35 m, 53 km/h, 4 coins, fuel ~92%: «خضار وفاكهة» shop with produce crates, coins on the road, «شارع 15» sign, small coin icon + «× 4», small jerrycan icon + orange fuel bar. HUD unclipped, no sign text crossed.
- `~/workspace/your_files/mishwar-stage3-late.png` — 85 m, 50 km/h, 12 coins: «شارع محمد نجيب» sign, coin arc over the brick houses, minaret, neem trees.
- `~/workspace/your_files/mishwar-stage3-pause.png` — pause at 14 m: «إيقاف مؤقت» with استئناف / إعادة / القائمة الرئيسية over the dimmed scene.
- `~/workspace/your_files/mishwar-stage3-gameover.png` — 137 m, 21 coins, best 137 m, «رقم قياسي جديد!» in gold, total 21, both buttons fully visible.

### 4. Web export
`godot --headless --path . --export-release Web` → exit 0. `web-export/index.html` (4.8 KB) + `index.pck` (**3.0 MB**, up from 1.0 MB — the coin 2.3 MB + jerrycan 0.86 MB PNGs). `references/` excluded: the only `jpg`/`references/` strings in the pck are the two reference-photo paths in `.godot/uid_cache.bin` metadata — zero JPEG data blocks, no photos exported (same as Stages 1–2).

## Dev hooks (kept in code, harmless in the shipped game)
`--autotest` (8 s drive + stats), `--autotest-long` (40 s drive, reaches the first fuel can), `--autotest-gameover` (forced fuel-out flow), `--screenshot` / `--screenshot-late` (3.5 s / 7 s frame), `--screenshot-pause` (pause overlay at 2 s), `--screenshot-menu` (menu frame). Screenshots saved to `/tmp/mishwar-*.png`.

## Known limitations / what Stage 4 needs
- Coin sprite PNG is 2.3 MB (1600×1600) — the pck grew to 3.0 MB; a smaller sprite (e.g. 512×512) would cut it if size matters for web.
- The midground tile still repeats every 4800 px (160 m) — identical shops recur at that distance by design; further variety would need a third tile or per-slot sign randomisation.
- Flip game-over was not exercised end-to-end (no flip occurred in any autotest); the shared `_end_run` path is verified via fuel-out.
- Pause buttons are wired to their signals (resume/restart/menu) but the restart/menu actions from the pause overlay were not exercised in a live click test — only the game-over buttons' wiring was exercised by the flow test.
- Stage 4 (garage/upgrades) needs: an upgrade currency sink for the banked total coins, and a vehicle-stats model (engine/tyres/suspension) to upgrade against.

## Coin redesign (user request, 2026-12-05 — after Stage 3 preview)
The user asked for the coin to look like the Sudanese 1-pound note he sent («العملات خلها بصورة الجنيه الارسلته لك اعد رسمه») — an explicit override of the earlier "do not copy the banknote" note. The note is now copied into the project as `references/pound_note.jpg` (excluded from export — `exclude_filter` still `references/*,web-export/*`, verified).
- **Kept from the note:** the central motif, redrawn as a coin face — large dove in flight at the centre, palm tree + bank-building silhouette below/behind it, beaded rim. The single numeral **١** engraved at the bottom rendered cleanly, so it was KEPT.
- **Dropped:** the serial number (AA69476500) and the «بنك السودان المركزي» / «واحد جنيه سوداني» lettering — never put on the coin. One adaptation: the note's dove is white, but on the gold coin it is engraved in gold tones (a white dove on gold would not read at game size); the shape is unmistakably the note's dove.
- **File:** `collectibles/coins/coin.png` replaced at the same path — **512×512, 347 KB** (was 1600×1600, 2.3 MB). The generator returned an RGB image with a white background, so transparency was fixed the Stage 3 way (PIL flood-fill: border-connected near-white → alpha 0, 2 px feather); corners verified alpha 0. One generation call used, no retry needed. HUD icon, world coins and spin/bob animation picked it up unchanged; layout, fuel, physics, terrain and HUD code untouched.
- **Verification:** `--import` exit 0; autotest 8 s (game scene) **98.8 m, ~54 km/h, 13 coins, fuel 82%** — identical to Stage 3, zero ERROR lines (note: since the main scene is now the menu, the autotest must be run against `res://scenes/gameplay/main.tscn`); Xvfb mid-run screenshot (35 m, 53 km/h, 4 coins) + 3× close-up crop verified by eye — dove/palm/building readable on the coins; web export exit 0, **`index.pck` 1.9 MB** (was 3.0 MB). Screenshots: `~/workspace/your_files/mishwar-stage3-coin2.png` (mid-run), `~/workspace/your_files/mishwar-coin-new.png` (close-up). Not deployed — parent publishes after user approval.

## Coin redesign v2 — CANCELLED by user correction (2026-12-05, same day)
The user re-sent the note and said «ليس قرص عايزها نفس الشكل» — NOT a disc; he wants it the SAME SHAPE as the banknote. The v2 gold-disc coin (white dove on an ivory medallion inside a gold coin) was discarded entirely. The v2 file is backed up OUTSIDE the project at `/tmp/coin-v2-disc-cancelled.png` (v1 gold coin backup: `/tmp/coin-v1-gold.png`); neither is in the project, so neither bloats the export.

## Collectible redesign v3 — rectangular banknote pickup (user correction, 2026-12-05)
- **Shape change:** the collectible is now a RECTANGULAR BANKNOTE pickup — same rectangular shape and layout as the note itself, not a coin and not a disc. Redrawn from `references/pound_note.jpg`: greenish left panel with the big gold numeral **١**, pinkish-beige main panel, white dove in flight at the centre, palm tree + tall bank tower, decorative gold borders.
- **Text:** the generator garbled the «واحد جنيه سوداني» lettering in BOTH attempts (stray letter, then disconnected letters), so per the agreed fallback the bottom text was removed and replaced with a clean denomination band (panel colour + thin gold rules). The numeral **١** on the green panel is the only text left and it renders cleanly. Serial number never copied.
- **File:** `collectibles/coins/coin.png` replaced at the same path — **512×280 PNG, 254 KB** (aspect ~1.83:1, like the note). The rectangle fills the frame, so there is no transparent margin to cut.
- **Sizing (code, same files):** world pickup display 46 → **70 px wide** (`collectibles.gd`, uniform scale so aspect is preserved), line/arc spacing 46 → **74 px** so the wider notes don't overlap; HUD icon 32 → **48 px wide** (`hud.gd`, label moved 54 → 66 so it clears the wider icon). The scale-x spin animation is kept — on a rectangle it reads as a flipping note. Collection radius (75 px), layout, counts (501), fuel, physics, terrain and HUD code otherwise unchanged. The code-drawn disc fallback in `_add_coin` only triggers if the PNG is missing; it was left as-is.
- **Verification:** `--import` exit 0; autotest 8 s (game scene) **98.8 m, ~54 km/h, 13 coins, fuel 82%** — identical to Stage 3, zero ERROR lines; Xvfb mid-run screenshot (34 m, 53 km/h, 4 notes by the خضار وفاكهة shop, HUD ×4 with the note icon) + 3× close-up crop verified by eye — white dove, palm, tower, green ١ panel all readable on the road notes; web export exit 0, **`index.pck` 1.8 MB**. Screenshots: `~/workspace/your_files/mishwar-stage3-note1.png` (mid-run), `~/workspace/your_files/mishwar-note-v1.png` (close-up). Not deployed — parent publishes after user approval.
