# FIXES2 — Mishwar Sudan: five user-reported fixes (2026-12-05)

The user tested the live Stage 7 build on his phone and reported five
problems. All five are fixed, verified headless **and** in the real web
build (headless Chrome + Playwright), and the web export is rebuilt.
The deploy zip / deploy folder were **not** touched; the parent deploys.

## FIX 1 — Jumping must feel like Hill Climb Racing, with potholes and hills

**Investigation.** A Python analysis of the old `ground_y()` proved the
premise: the street's crests needed only 17–143 px/s² of centripetal
acceleration to follow (gravity is 980), max slope 8.1°, no potholes, no
launch crests — the car was firmly grounded everywhere. **Before: 0
airborne moments in an 8 s street run.**

**What changed** (`scripts/terrain_generator.gd`, `ground_y()` /
`_feature_at()`): a 20 px medium rolling wave (1570 px / 52 m) plus
deterministic kicker-crest / pothole features every ~1500 px (~50 m)
from x=1400 (~47 m), centres jittered ±250 px by hash; first two
features always kickers, then 60% kicker / 40% pothole. Final constants:
`FEAT_CREST_H=38`, `FEAT_DIP_D=10`, `FEAT_POTHOLE_D=25`; drop 200 px
with exponent 2.0, recovery 280 px; amplitude ramp
`clampf((c-600)/2000, 0.65, 1.0)`.

**A real bug found on the way (beaching at 1147 m).** The first finish
test drove fine to 1033 m, then the car stopped dead at 1147.3 m
(speed 0, chassis contacts 2, rear wheel airborne) and never moved
again — the finish was unreachable. Root cause, confirmed by a Python
profile of the terrain and a screenshot of the stuck car: the kicker's
steep 35° drop + 18 px dip made a sharp V valley (max slope 30.7°)
that high-centred the chassis (51 px belly clearance) on the crest lip
while the wheels were in the dip. Fix: the drop is now 200 px long
(~26° at the lip, exponent 2.0 so the lip still launches), the dip is
10 px, the recovery 280 px — the valley is wider than the 250 px
wheelbase and max slope in that stretch is 17.9°. The sharp-kicker
version had 7 air events in 8 s but beached; the soft version keeps
the launches and the road is completable.

**Verification — 8 s street run, شارع 15 (Hilux 81 unless noted):**

| vehicle | distance | coins | air events | max air | vs Stage 7 baseline |
|---|---|---|---|---|---|
| Hilux 81 | 94.5 m | 16 | 4 | 0.15 s | 97.3 m (−2.9%) |
| donkey cart | 73.6 m | 11 | 1 | 0.20 s | 74.2 m (−0.8%) |
| lorry | 80.5 m | 12 | 0 | 0.00 s | 81.4 m (−1.1%) |
| Hilux 83 | 97.3 m | 16 | 4 | 0.13 s | 101.5 m (−4.1%) |

Before FIX 1 the same run had **0 air events** for every vehicle.
Air time is capped ~0.2 s by the 70 px suspension travel (both wheels
only leave when the chassis-to-ground gap exceeds 84 + 70 = 154 px),
so the gain is in launch frequency, not longer air. The small
distance drops vs Stage 7 are the features costing a little speed —
the intended HCR trade-off; the softened kickers are faster than the
sharp ones were (81: 92.1 → 94.5 m).

## FIX 2 — Pause → resume makes the car fly up

**Root cause.** `main.gd` sets itself `PROCESS_MODE_ALWAYS`; the
`VehicleController` (child, default INHERIT) inherited ALWAYS, so its
`_physics_process` kept running while the tree was paused, calling
`_apply_suspension()` + engine torque every frame while the physics
server was stopped — forces accumulated in the bodies and discharged
in one step on resume. Reproduced headless: worst upward vy
−337/−252/−416 px/s, chassis rise 64–145 px.

**Fix.** `process_mode = Node.PROCESS_MODE_PAUSABLE` in
`VehicleController._ready()` and in `CollectiblesManager._ready()`
(coins were also animating during pause).

**Verification.** Headless `--test-pause`, 3 rounds: **PASS** — worst
upward vy −44.7 px/s, worst rise 21.8 px (limits: vy > −150, rise
< 25 px; round 1 was vy −2.0, rise 0.1 px). Browser (Playwright,
real web build): paused at 28 m / 33 km/h, resumed — the car is on
the ground at 38 m / 23 km/h, driving normally, no launch.

## FIX 3 — Restart does not work (returns to the same place)

**Root cause.** A `RigidBody2D`'s transform is owned by the physics
server. `reset_to()` set `global_position` directly from the restart
button's input callback; on the web build the server reverted it on
the next step — the car snapped back to its old position while its
velocities stayed zeroed (speed 0) and the coins re-collected at the
old spot. Reproduced in headless Chrome before the fix: 44 m → 47 m,
0 km/h, 5 → 2 coins.

**Fix — three attempts, only the third worked on the web.**
1. Freeze the three bodies around the teleport — passed headless,
   **failed in the browser** (48 m after a restart click).
2. Defer the unfreeze past one physics frame — passed headless,
   **failed in the browser** (45 m after a restart click).
3. **`PhysicsServer2D.body_set_state`** (new `_set_body_state()` in
   `vehicle_controller.gd`): the transform + zero velocities are
   written directly into the physics server, which cannot revert
   them. The node transform is set too, so the cached state agrees.
   A `keep_frozen` parameter was added so the menu/garage showcases
   (which freeze the vehicle after `reset_to`) are not unfrozen a
   frame later by the deferred unfreeze.

**Verification.** Headless `--test-restart` and
`--test-restart-paused`: **PASS** — before 100.2 m, right after
restart dist 0.0 m / x 0.0 / coins 0 / fuel 100%, 3 s later 26.1 m.
Browser (Playwright, real web build): before 42 m / 38 km/h / 5
coins → after clicking «إعادة» **0 m / 0 km/h / 0 coins**, car back
at the start line → after 3 s driving 14 m / 26 km/h. **FIX 3 is
verified in the real web build.**

## FIX 4 — Finish line (3000 m)

**What changed.** `TerrainGenerator.FINISH_X_PX = 90000` (**3000 m**;
the road is ~3020 m; the last fuel can is at 2550 m and a full tank
covers ~540 m, so the line is reachable). `_build_finish_line()`
draws a checkered strip on the road surface (3×2 squares, following
the road slope), a tall pole (190 px) with a 5×3 checkered flag, and
a «خط النهاية» label. `main.gd`: `FINISH_DISTANCE_M = 3000.0`;
`_finish_run()` on crossing banks the coins, updates the best
distance, saves, plays the jingle and shows the finish screen.
`hud.gd`: `show_finish()` — title «وصلت إلى خط النهاية!» (gold),
distance / coins / best / new-best / total, buttons «العب مجدداً»
and «القائمة الرئيسية».

**A bug found while verifying.** The first finish screenshot showed
the truck tilted off-screen right: it crossed at 84 km/h and the road
ends only 20 m past the line, so a coasting truck drove off the end
of the world and fell. Fix: `_finish_run()` now freezes the three
bodies at the line (the restart button's `reset_to()` unfreezes, so
this is safe). The final screenshot shows the truck stopped upright
on the road at the line behind the overlay.

**Verification.** Headless `--test-finish`: `[FINISH] reached
3000.3m coins=487 best=3000.3m total=996 new_best=true` (t=231 s).
Xvfb run of the same hook saved the finish screen:
`mishwar-fix2-finishscreen.png` (3001 m, 484 coins, «رقم قياسي
جديد!»). Finish line: `mishwar-fix2-finishline.png` (teleport to
2990 m — the flag, pole and «خط النهاية» label are clearly visible
just ahead of the truck).

## FIX 5 — Garage UI redesign

**Problem.** One crowded screen: a 3×3 grid of 70 px-tall cards with
90×38 thumbnails + three upgrade rows squeezed below.

**What changed** (`scripts/garage.gd` — the card grid is gone).
Two tabs at the top, each its own screen:
- **«المركبات» (default):** the parked vehicle is the hero — the
  camera zooms 1.5× onto it so the Hilux renders ~625 px wide on
  the left, big and clear. On the right, a large info panel: name
  (36 pt), description, stats derived from the vehicle's own config
  (top speed in km/h, approximate range in m, weight class), price /
  «مملوكة», and one big select/buy button (64 px tall). Prev/next
  («السابق» / «التالي») browse all nine with a «1 من 9» counter.
- **«الترقيات»:** the three upgrade rows on their own screen,
  full-width (1100 px) and roomy, inside one opaque panel (so no
  street sign shows through the gaps between rows, as the first
  screenshot revealed).

The buy/select/persistence logic is unchanged (`_buy_vehicle`,
`_select_vehicle`, `_refresh_ui`, `TEST_UNLOCK_ALL` behaviour); the
preview is synced to the selected vehicle on select.

**Verification.** Screenshots (verified by eye):
`mishwar-fix2-garage-vehicles.png` (Hilux 81 selected, big preview +
info panel) and `mishwar-fix2-garage-upgrades.png` (three roomy rows).
Garage tests: `--test-unlock` **PASS** (all nine selectable with 0
coins, prices visible, no ownership granted); `--test-purchase`
**PASS**; `--test-vehicles`, `--test-vehicles-b`, `--test-vehicles-c`
**PASS** with the flag off (with the flag on, `--test-vehicles`
fails by design — the flag intentionally bypasses the not-owned
guard, which is what that test checks; the flag is back on).

## Full verification matrix

- `godot --headless --path . --import`: exit 0, **zero ERROR lines**.
- 8 s headless autotest, شارع 15: see FIX 1 table (all within ~4%
  of Stage 7 baselines; no regression).
- Physics test track (`--test-track`): all four **finished, no
  flips** — Hilux 81: 24.3 s / 260.2 m / top 81 km/h / max air
  0.58 s; cart: 34.2 s / 260.0 m / 69 km/h / 0.20 s; lorry: 29.4 s /
  260.0 m / 71 km/h / 0.03 s; Hilux 83: 22.4 s / 260.2 m / 81 km/h /
  0.15 s. Uphill cleared by all four.
- Pause/resume: headless 3 rounds **PASS**; browser **PASS** (no
  launch, run continues).
- Restart: headless **PASS** (both paths); browser **PASS** (0 m
  after click, driving from the start).
- Finish: headless **PASS** (3000.3 m); Xvfb finish screen saved.
- Web export: `godot --headless --path . --export-release Web`
  exit 0, **`web-export/index.pck` = 9,825,904 bytes** (Stage 7 was
  9,810,496 — +15,408 bytes for the finish line, garage redesign
  and teleport fix). Browser runs: 0 console errors, 0 page errors.
- User save restored exactly and verified from disk: best 0.0,
  196 coins, Hilux selected, upgrades 0/0/0, khartoum.

## Files changed

- `scripts/terrain_generator.gd` — medium wave + kicker/pothole
  features; softened drop/dip (beaching fix); finish line
  (`FINISH_X_PX`, `_build_finish_line()`).
- `scripts/main.gd` — test hooks (`--test-pause`,
  `--test-restart`, `--test-restart-paused`, `--test-finish`), air
  tracking, `FINISH_DISTANCE_M`, `_finish_run()` (+ freeze at the
  line).
- `scripts/vehicle_controller.gd` — `PROCESS_MODE_PAUSABLE`;
  `reset_to()` rewritten around `PhysicsServer2D.body_set_state`
  (+ deferred unfreeze, `keep_frozen` param).
- `scripts/collectibles.gd` — `PROCESS_MODE_PAUSABLE`.
- `scripts/hud.gd` — finish overlay + `show_finish()`.
- `scripts/garage.gd` — two-tab redesign (vehicles / upgrades),
  preview browsing, `--screenshot-garage-upgrades` hook, unlock
  test updated for the new UI.
- `scripts/main_menu.gd` — showcase `reset_to(..., true)`.
- `tools/web_restart_test.py`, `tools/web_pause_test.py` — new
  Playwright browser verifications (pattern follows
  `tools/web_verify.py`; Playwright lives in `/tmp/pw-venv`).

Not touched: `~/workspace/mishwar-sudan-web-br.zip`,
`~/workspace/mishwar-sudan-deploy/`, `scripts/vehicles.gd`
(`TEST_UNLOCK_ALL` still true).

## Screenshots

- `~/workspace/your_files/mishwar-fix2-garage-vehicles.png`
- `~/workspace/your_files/mishwar-fix2-garage-upgrades.png`
- `~/workspace/your_files/mishwar-fix2-finishline.png`
- `~/workspace/your_files/mishwar-fix2-finishscreen.png`

## Still unverified

- Nothing in scope is unverified. The phone test is the user's
  (the parent deploys; the live link needs his phone check, as
  always — a browser/sandbox pass is not a phone confirmation).
