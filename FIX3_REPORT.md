# FIX3 — Mishwar Sudan: upgrades tab, camera zoom, menu legibility, HCR feel (2026-12-05)

The user tested the live Stage 7 + FIXES2 build on his phone: he cannot
enter the Upgrades tab; the game looks far away; the UI is bad. Not in a
hurry — quality first. Preview only: the deploy zip / deploy folder were
NOT touched; `web-export/` was rebuilt for browser verification.

## FIX 1 — Upgrades tab cannot be opened (real bug, reproduced + fixed)

**Root cause (one line).** The two full-rect section Controls in
`garage.gd` default to `MOUSE_FILTER_STOP` and are added to the
CanvasLayer AFTER the tab buttons, so they sit above the tabs in GUI
picking order and swallow every tap on the tab row — the «الترقيات»
button never receives a press.

**Evidence before the fix (real web build, Playwright).** Clicking
«الترقيات» at (760,158) produced a byte-identical screenshot to before
the click (same sha256): vehicles screen unchanged, «المركبات» still
highlighted green. That is also why FIXES2's verification passed — it
used the `--screenshot-garage-upgrades` hook, which calls
`_set_section("upgrades")` directly and never exercises the tap path.

**Fix (`scripts/garage.gd`).** `mouse_filter =
Control.MOUSE_FILTER_IGNORE` on both `_vehicles_section` and
`_upgrades_section` at creation. Clicks fall through to the tab buttons
below; the sections' CHILDREN (info panel, prev/next, buy buttons)
still receive their own input normally.

**Verification (real web build, Playwright, 0 console/page errors).**
Click «الترقيات» → the upgrades screen opens: «الترقيات» highlighted
green, three rows (المحرك / خزان الوقود / الإطارات, all «0 من 5»),
buy buttons present («رصيد غير كافٍ» — the fresh browser profile has
0 coins, correct). Click «المركبات» → the vehicle screen is restored
(Hilux 81, «1 من 9», «مختارة»). Clicking «التالي» on the restored
screen steps the preview to هايلوكس 80 («2 من 9», price 1200,
«اختيار»), proving section children still take input after the
`MOUSE_FILTER_IGNORE` change. Headless `--test-purchase` PASS and
`--test-unlock` PASS (buy/select paths unchanged).

## FIX 2 — Camera: game looked far away

**Change (`scripts/main.gd`).** Gameplay camera zoom 1.0 → **1.4**
(`camera.zoom = Vector2(1.4, 1.4)`). Lookahead stays 140 px, so ~600 px
(~20 m) of road stays visible ahead. HUD is a CanvasLayer and the
garage has its own camera — neither is affected. The finish line is
world geometry shown by the same camera — unaffected.

**Measurement (same Playwright drive, 5 s gas, 1280×720).**

| | zoom | vehicle on-screen width | wheelbase on screen |
|---|---|---|---|
| before | 1.0 | ~425 px (33% of screen) | 250 px |
| after | 1.4 | ~580 px (45% of screen) | 342 px |

Body width is 416.7 world px (config), so 417 px @ 1.0 → 583 px @ 1.4
by construction; the wheelbase (250.2 world px) measured 250 px →
342 px in the built game, confirming the 1.4× zoom. The after
screenshot shows the HUD intact (distance 22 m, 34 km/h, fuel bar,
pause/restart, gas/brake) with the road and shops still visible ahead.

## FIX 3 — UI review (menu + HUD, from the screenshots)

Genuine legibility problem found on the main menu: «العب» and
«الكراج» used the default translucent theme button, and the street
scene (shop signs, windows) showed straight through the text — «العب»
sat on top of the «مخبز» shop frontage. Same for the mute button.
**Fix (`scripts/main_menu.gd`):** opaque styleboxes (dark bg + white
border) for Play (green, primary), الكراج and the mute button — the
same treatment the environment buttons got in Stage 6. Verified by eye
in the web build: all three buttons are now solid and legible.

Left alone (readable, no redesign for its own sake): the HUD top row
(title / coins / distance / speed / pause / restart / fuel bar) and the
gas/brake buttons — all legible in the drive screenshots; the garage
info panel, tabs and prev/next buttons were already opaque and clear.

## FIX 4 — HCR driving feel (shared tuning only, vehicle_controller.gd)

Re-checked against the 13 characteristics in PHYSICS_REFERENCE.md: all
13 are implemented and measured (dynamic chassis, independent wheels,
manual spring-damper suspension, air control, momentum, flip crash,
per-vehicle handling). Two shared-code experiments were run:

1. **Droop top-out — REVERTED, no effect.** Stiffening the spring
   past 35 px of extension was meant to tuck the wheels on crests.
   Street + track numbers came out IDENTICAL to baseline: the wheels
   never droop past ~35 px in these runs (they track the chassis
   closely), so the code never engaged. Shipped nothing for it.
2. **Firmer rebound damping — KEPT, small positive effect.** When the
   wheel extends (drops away from the chassis, e.g. over a crest) the
   damper now works 1.5× harder, so the wheels track the chassis and
   the spring cannot throw the wheel back down after a landing.
   Compression damping is UNCHANGED (Stage 6 raised it 60 → 100 to
   stop porpoising up the jump ramp). The rebound value (150 for the
   Hilux) stays under the explicit-force stability limit (c < 240 for
   a 4 kg wheel). Pothole droop (25 px) is unaffected — at 25 px the
   spring alone extends the wheel at ~400 px/s.

**Numbers — 8 s street run, شارع 15 (before → after):**

| vehicle | distance | air events | max air | vs FIXES2 baseline |
|---|---|---|---|---|
| Hilux 81 | 94.3 → 94.3 m | 5 → 5 | 0.18 → 0.18 s | 94.5 m (−0.2%) |
| donkey cart | 73.4 → 73.6 m | 1 → 2 | 0.19 → 0.19 s | 73.6 m (0.0%) |
| lorry | 80.2 → 80.4 m | 0 → 0 | 0.00 s | 80.5 m (−0.1%) |
| Hilux 83 | 97.2 → 97.5 m | 3 → 4 | 0.15 → 0.13 s | 97.3 m (+0.2%) |

**Test track (before → after, all finished, no flips):**

| vehicle | time | max air | max air rot | susp. compress r/f |
|---|---|---|---|---|
| Hilux 81 | 24.0 → 23.7 s | 0.40 → 0.39 s | 43° → 41° | 23/9 → 21/9 px |
| donkey cart | 34.8 → 34.3 s | 0.20 → 0.19 s | 48° → 48° | 9/14 → 10/14 px |
| lorry | 29.2 → 28.9 s | 0.02 s | 38° | 21/18 → 23/18 px |
| Hilux 83 | 22.4 → 22.4 s | 0.15 → 0.17 s | 42° → 42° | 21/11 → 23/12 px |

Honest limit: the rebound change is small (slightly steadier air
rotation, ~1% quicker track times, no regression). The remaining
short street air (0.15–0.20 s hops) is set by the Stage 6 kicker lip
shapes (terrain — out of scope for this task, must not break) and the
per-vehicle spring rates (owned by other agents), so it was not forced
with a riskier shared change. No per-vehicle config or sprite was
touched.

## Full verification matrix

- `godot --headless --path . --import`: exit 0, **zero ERROR lines**
  (re-run after all edits).
- 8 s headless autotest: see table above (all within 0.2% of FIXES2
  baselines; no regression beyond ~5%).
- Test track: all four **finished, no flips** (see table above).
- Garage headless: `--test-purchase` **PASS**, `--test-unlock` **PASS**.
- Web export: `godot --headless --path . --export-release Web` exit 0,
  **`web-export/index.pck` = 10,183,056 bytes** (was 9,825,904 — the
  increase is other agents' concurrent asset work in the same project,
  not this fix's few lines). Browser runs: 0 console errors, 0 page
  errors.
- User save restored exactly and verified from disk: best 0.0,
  196 coins, Hilux selected, upgrades 0/0/0, khartoum.
  `TEST_UNLOCK_ALL` still true.

Note (pre-existing, not this fix): the garage headless test hooks print
`ERROR: 1 resources still in use at exit` — they quit without the
`audio.release_streams()` that `main.gd`'s autotest does. The import
and gameplay autotest logs are clean.

## Files changed

- `scripts/garage.gd` — `MOUSE_FILTER_IGNORE` on both section Controls
  (tab-click fix).
- `scripts/main.gd` — gameplay camera zoom 1.0 → 1.4.
- `scripts/main_menu.gd` — opaque styleboxes for Play / الكراج / mute
  (`_apply_opaque_style`).
- `scripts/vehicle_controller.gd` — firmer rebound damping (1.5×) in
  `_apply_suspension` (shared logic only).
- `tools/web_garage_tab_test.py`, `tools/web_drive_shot.py`,
  `tools/web_fix3_verify.py` — new Playwright verifications (pattern
  follows `tools/web_verify.py`; Playwright lives in `/tmp/pw-venv`,
  recreated 2026-12-05 — `/tmp` had been cleaned).

Not touched: `~/workspace/mishwar-sudan-web-br.zip`,
`~/workspace/mishwar-sudan-deploy/`, any per-vehicle config or sprite,
`scripts/terrain_generator.gd` (Stage 6 kicker/pothole terrain).

## Screenshots (verified by eye in the real web build)

- `~/workspace/your_files/mishwar-fix3-garage-upgrades.png` (upgrades
  tab open by real click: three rows, buy buttons)
- `~/workspace/your_files/mishwar-fix3-garage-vehicles.png` (vehicles
  tab restored by real click: Hilux 81, «1 من 9», «مختارة»)
- `~/workspace/your_files/mishwar-fix3-zoom.png` (mid-run at zoom 1.4)

## Still unverified

- Nothing in scope is unverified. The phone test is the user's (the
  parent deploys; the live link needs his phone check, as always — a
  browser/sandbox pass is not a phone confirmation).
