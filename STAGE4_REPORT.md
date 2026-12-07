# STAGE 4 — مشوار السودان (Mishwar Sudan)

**Date:** 2026-12-05 | **Goal:** `goal_5ea27e27291d` | **Engine:** Godot 4.3 stable, GL Compatibility, 1280×720 landscape
**Scope:** Garage + upgrades ONLY. No new vehicles (Stage 5), no new environments (Stage 6), no sounds (Stage 7). **Not deployed** — parent publishes after the user approves the preview. The deploy zip / deploy folder were not touched.

## What was built

### Upgrade data (`scripts/upgrades.gd`, new, class `Upgrades`)
One place for all tuning, so the garage, the vehicle and the fuel system never drift apart.

| Track | Effect per level | Level 0 → Level 5 |
|---|---|---|
| **المحرك** (engine) | torque +15%/level, top speed +6%/level | 300,000 → 525,000 torque; 750 → 975 px/s (~90 → ~117 km/h) |
| **خزان الوقود** (fuel tank) | capacity +25/level (drain is units/s, so range scales) | 100 → 225 (≈540 m → ≈1,215 m per tank) |
| **الإطارات** (tires) | wheel friction +0.12/level | 1.00 → 1.60 |

**Costs (per level, same for all tracks):** 100 / 250 / 500 / 1000 / 2000 — one full track costs 3,850 coins. Reachability: a 40 s run banks ~95 coins, a long run to the last fuel can banks 300+, so level 1 is one good run away and a full track is a real goal. Level pips, current → next effect, and cost are shown on each row.

### Save (`scripts/save_manager.gd`)
New section `[upgrades]` in the same `user://save.cfg`: `engine_level`, `fuel_level`, `tires_level` (0..5, clamped on load). Old saves without the section load as 0 (stock). The `[progress]` section (`best_distance_m`, `total_coins`) is untouched — buying never rewrites it except through the existing banking path.

### Physics wiring
- `scripts/vehicle_controller.gd`: `apply_upgrades(engine_level, tires_level)` sets instance values `engine_torque` / `max_speed_px` (defaults = stock constants) and updates both wheels' `PhysicsMaterial.friction`. `_physics_process` now uses the instance values instead of the `HiluxConfig` constants. The menu showcase never calls it, so it stays stock + frozen.
- `scripts/main.gd`: `FUEL_MAX` const → `fuel_max` var, set in `_ready` from the saved fuel level; fuel starts full, refills and restarts use `fuel_max`; HUD fraction is `fuel / fuel_max`. Autotest prints now show fuel as a percentage of the current tank (was absolute units — would have printed "216%" with a maxed tank).
- New dev hook `--autotest-maxed`: runs the autotest with all upgrades at level 5 **in memory only** — the save file is never written by this flag (levels stay as saved; run coins still bank through the normal Stage 3 restart path, as in the stock autotest).

### Garage (`scripts/garage.gd` + `scenes/garage/garage.tscn`, new)
- Reached from the main menu via the new **الكراج** button under **العب**; **رجوع** returns to the menu.
- Same showcase as the menu: frozen Hilux parked on the left of the Khartoum street, UI on the right. Truck parked at world x=-200 (screen ≈300) so it is fully on screen.
- Title **الكراج**, balance **رصيدك: N** with the banknote icon, three upgrade rows, hint «اجمع أوراق الجنيه في الجولات لتشتري ترقيات».
- Each row: name + 5 level pips (gold filled / dark empty) + «N من 5», effect line «current ← next», buy button. States: **شراء — N** (affordable), **رصيد غير كافٍ** (disabled button text when short — no separate status line), **المستوى الأقصى** (disabled at level 5).
- `_buy(track)` guards maxed level and insufficient funds, deducts, increments, saves immediately, refreshes the UI, prints a `[GARAGE]` line.
- Dev hooks: `--screenshot-garage` (saves `/tmp/mishwar-garage.png`), `--test-purchase` (see §Verification).

### Menu (`scripts/main_menu.gd`)
Added the **الكراج** button. The buttons + stats were re-laid-out: Play y -60, garage y +40 (centre anchor), stats moved down to y 500/550/600 — the first layout put the garage button on top of «مجموع العملات» (caught by eye in the screenshot, fixed, re-verified).

## Verification

### 1. Import
`godot --headless --path . --import` → exit 0, zero ERROR/WARNING/SCRIPT lines (checked again after the final edits).

### 2. Headless autotest — stock (saved levels 0/0/0)
`-- --autotest` on the game scene: `[UPGRADES] engine_lv=0 torque=300000 max_speed=750 tires_lv=0 friction=1.00` → **98.8 m, 13 banknotes, fuel 82% in 8 s** — identical to Stage 3. Zero ERROR lines. Restart resets correctly (chassis back at (0, −94.7)).

### 3. Headless autotest — maxed upgrades prove they apply
`-- --autotest-maxed` (all levels 5, in memory): `[UPGRADES] engine_lv=5 torque=525000 max_speed=975 tires_lv=5 friction=1.60` → **148.2 m (+50%), top speed ~78 km/h (vs ~54), 24 banknotes, fuel 92%** (bigger tank: drained ~18 of 225 units). Zero ERROR lines. Save file checked after: levels still 0/0/0 — the flag did not write the save.
Note: at launch with max torque the rear wheel briefly spins (rear_av 19.8 vs front 5.5 at t=0) before grip catches — realistic RWD wheelspin, settled by t=1 (14.6 vs 14.3, no slip after).

### 4. Purchase test (headless, `--test-purchase` on the garage scene)
Seeds a known save (500 coins, all levels 0), buys through the real `_buy()` path, reloads from disk, then restores the original save exactly:
- Engine lv1 (100) → level 1, balance 400; fuel lv1 (100) → level 1, balance 300; engine lv2 (250) → level 2, balance 50.
- Tires lv1 refused at 50 coins (cost 100) — level and balance unchanged.
- Reload from disk: eng=2, fuel=1, tires=0, coins=50, best unchanged. **PASS.**
- Original save restored and re-verified after the test (best/total/levels identical to before).

### 5. Rendered screenshots (Xvfb, verified by eye)
Seeded demo save for the shots (best 588.3 m, 1,250 coins, engine 2, fuel 1, tires 0), restored afterwards.
- `~/workspace/your_files/mishwar-stage4-garage.png` — title, balance 1,250 with banknote icon, three rows: المحرك 2 من 5 (2 gold pips, «قوة المحرك: 390000 ← 435000», «شراء — 500»), خزان الوقود 1 من 5 («سعة الخزان: 125 ← 150», «شراء — 250»), الإطارات 0 من 5 («التماسك: 1.00 ← 1.12», «شراء — 100»); truck parked left, رجوع bottom-left, hint at the bottom.
- `~/workspace/your_files/mishwar-stage4-menu.png` — العب + الكراج stacked right, stats below (أفضل مسافة: 588 م، مجموع العملات: 1250، المركبة: هايلوكس أبيض), no overlaps.
- `~/workspace/your_files/mishwar-stage4-midrun.png` — 43 m, 63 km/h with the seeded engine-2 truck, banknotes on the road, HUD ×5, fuel bar. (Faster than the stock 34 m / 53 km/h at the same point — the upgrades are visibly working.)

### 6. Web export
`godot --headless --path . --export-release Web` → exit 0. `web-export/index.pck` **1.8 MB** (same as Stage 3 + banknote — no new media was added in this stage).

## Bugs found and fixed during Stage 4
1. **Garage rows off-screen** (first screenshot): `PRESET_CENTER_TOP` positions are relative to the screen centre (640, 0), so the rows VBox at x=660 rendered at 1300 and the balance label at x=970..1590. Fix: rows at x=20 (→ 660..1260), balance label centred at x=-300 (→ 340..940).
2. **Third row cut off** (second screenshot): each panel's content min-height (~190 px, Arabic line metrics ≈1.9× point size) exceeded the 470 px VBox — the VBox overflowed and the tires row fell off the bottom. Fix: dropped the per-row description line and merged effect + buy button onto one line; panels now ~150 px and all three rows fit.
3. **Menu overlap** (first menu screenshot): the new الكراج button covered «مجموع العملات». Fix: Play/garage moved up, stats moved down to y 500/550/600.
4. **Level label glyph**: «2/5» rendered the slash as a circled-slash in Noto Sans Arabic. Fix: label now reads «2 من 5».

## Known limitations / what Stage 5 needs
- The garage shows only the Hilux — Stage 5 (more vehicles) will need a vehicle selector here, and the upgrade levels are currently per-account, not per-vehicle (a per-vehicle upgrade model would need a save migration).
- Tires (friction 1.0 → 1.6) have no dedicated slope-climb measurement yet — the maxed autotest shows no slip and the same stable suspension numbers, but grip on the steepest late hills was not isolated from the engine gain.
- The mid-run screenshot was taken with the seeded upgraded truck, not a stock truck; the stock numbers are covered by the headless autotest instead.
- Dev hooks kept in code: `--autotest-maxed`, `--test-purchase`, `--screenshot-garage` (garage), `--screenshot-menu` (menu). Remove before a public release if desired.
