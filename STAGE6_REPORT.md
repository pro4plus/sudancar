# Stage 6 — FIXES (background void, HCR jump physics, unlock all, HUD overlaps) + Omdurman environment

**Date:** 2026-12-05 · **Project:** `/home/hatch/workspace/mishwar-sudan/` (Godot 4.3) ·
**Live site:** https://mishwar-sudan.pages.dev (NOT redeployed in this stage) ·
**Tracked item:** `goal_5ea27e27291d`

This stage has two halves: the FIXES half (below, from the user's phone feedback)
and the Omdurman environment half (at the end) — the second environment,
سوق أم درمان, with menu environment selection.

**Do NOT touch:** `~/workspace/mishwar-sudan-web-br.zip` and the deploy folder were not
touched and nothing was deployed in this stage. The web export below went to the
project's own `web-export/` directory only.

---

## FIX 1 — Background void (highest priority)

### Root cause (one line)
The midground street frontage is anchored at a fixed screen height (baseline y=480)
and draws nothing below it, while the terrain dirt only fills *below* the road surface
— so whenever the road descends below screen y=480 (e.g. after a hill crest), a
pale-blue wedge opens between the buildings' feet and the road, showing the sky /
clear colour (`default_clear_color` 0.62, 0.83, 0.93) where ground should be.

### Evidence
Pixel scans of the user's phone screenshot
(`/home/hatch/workspace/user/files/104671_11_x4um.jpg`, 2048×946, 887 m): at image
y=750, DIRT x120–1100 then SKY x1160–1960; a vertical scan at x=1600 showed buildings
520–720, SKY 720–820, road 820–840, dirt below. Reproduced headless with a teleport
screenshot at 900 m (band temporarily disabled): the same pale-blue wedge right of the
crest. The BEFORE shot is saved as
`~/workspace/your_files/mishwar-stage6-void-before-900.png`.

### Fix (`environments/khartoum/khartoum_env.gd`, `_build_mid`)
A far-ground fill rect, drawn first so the buildings sit on top of it:
`_rect(content, Vector2(0, 0), Vector2(TILE, 280), FAR_GROUND)` with
`FAR_GROUND = Color(0.42, 0.32, 0.22)` — the terrain dirt colour — in the parallax
background (layer −100, behind the terrain). Terrain dirt covers it wherever the road
is higher, so the seam at the road line is invisible. The sky rects were also widened
1280→2600 px (same class of bug: fixed 1280-wide art vs `expand` stretch — the user's
phone shows ~2059 world px wide).

### Verification
AFTER screenshots at 900 m and 1500 m show solid brown ground below the buildings
across the full width, no void; a pixel scan found zero void-blue (148, 182, 210)
pixels below the baseline (remaining light pixels were white button text and pale
banknote sprites). The left edge was checked too — no void there; the band spans the
full width.
- `~/workspace/your_files/mishwar-stage6-navoid-900.png` (912 m, 49 km/h)
- `~/workspace/your_files/mishwar-stage6-navoid-1500.png` (1515 m, 58 km/h)

---

## FIX 2 — Jump physics like Hill Climb Racing

### What was wrong
The Stage 5 test-track jump was a short kicker hop: the landing slope only fell at
12°, so the wheels re-contacted after 0.13–0.21 s of air. The user asked for HCR feel
— proper air time, float and control.

### What the jump is now (`scripts/test_track.gd`, jump zone 4700–6100)
A kicker lip, then empty air, then a downslope landing — the HCR shape:
- **Kicker** 4700–4900: 0 → −65 over 200 px (18° up). Launches the truck with real
  upward velocity.
- **Flat crest** 4900–5050: −65, 150 px, so the truck levels out and both wheels
  leave the lip together.
- **Rounded corner** 5050–5070: −65 → −50 over 20 px (37°). Takes the sharpness off
  the crest-to-drop corner so small wheels (Bluevan 24.9 px radius) and the long
  Hyundai wheelbase (278.7 px) can roll over it. (A 70 px shoulder here was tried
  and removed — it let the wheels stay in contact down a 25° slope and collapsed
  the air time to 0.19 s.)
- **Near-vertical drop** 5070–5100: −50 → +80 over 30 px (77°). A 44–54° cliff face
  let the front wheel re-contact and cut the flight short; a near-vertical face
  cannot be followed by a 33 px wheel. 145 px (4.8 m) of drop in total.
- **Landing downslope** 5100–5450: +80 → +150 (~10° down). HCR jumps land on
  downslopes; this one does too.
- **Rise** 5450–5800: +150 → +40 (~17° up), then flat runout at +40.

### Tuning that made it work (and what did not)
- **Air-control sign was backwards.** Gas applied positive (clockwise = nose-down)
  torque in the air. In HCR — and in the physics of a driven rear wheel — gas
  rotates the nose UP (backflip direction) and brake rotates it DOWN (frontflip).
  The old sign added to the launch's nose-down pitch instead of opposing it, so the
  truck tumbled 58° nose-down down the cliff face. Fixed in
  `scripts/vehicle_controller.gd`: gas is now −1 (nose-up), brake +1 (nose-down),
  with an explanatory comment. Magnitudes retuned: Hilux 120 000, Hyundai 150 000,
  Bluevan 128 000 (scaled by mass).
- **Rev limiter** (`scripts/vehicle_controller.gd`): torque falloff now uses
  `maxf(chassis vx, rear-wheel surface speed)` — a free-spinning airborne wheel
  used to spin up to 50 rad/s with full torque and land with no traction, stalling
  the truck in a "wheelie" on the ramp. Normal rolling is unchanged.
- **Suspension damping** `SUSP_DAMP_C` 60 → 100 on all three (explicit-force
  stability limit c<240 for a 4 kg wheel). The light damping let the truck porpoise
  up the ramp, bounce airborne before the lip and stall. (160 was tried and
  reverted — it did not change air time or rotation.)
- **Belly clearance (the fix that unblocked the vans).** The sharp lip/corner
  beached every vehicle in turn: the lip sits ~45 px above the ground under the
  rear wheel while the belly only cleared it by ~43 px. The three lower collision
  rects were shortened — Hilux to end at +33.4 (was +41.4), Hyundai and Bluevan to
  +15 (was +33.4, via +25). The body visually extends below the rects anyway, so
  nothing looks different. The Hyundai (longest, heaviest) needed +15 to clear the
  drop edge; the Bluevan needed +15 on the 18° kicker for the same reason.
- **Dead ends, for the record:** a long gentle ramp (truck stalled 79–97 px short
  of the lip — the climb is at the power/traction limit); a knife-edge lip with the
  cliff directly behind it (belly beached on the corner, stuck at x=5133–5148);
  a flat crest + 50° cliff (the truck drove down the cliff face instead of flying,
  0.15 s); a downslope approach (sign error made it a climb; and once fixed it
  broke the elevation budget and forced a shallower drop); an 80 px crest (the
  vehicles launched off the kicker itself and stalled on the landing); a 12°/15°
  kicker (all three finish but only 0.15–0.22 s — the kicker angle, not the drop
  depth, sets the air time).

### Air time / distance / rotation — BEFORE (Stage 5) vs AFTER (Stage 6)
Measured on the physics test track (`--test-track`, stock upgrades, headless).
`max_air` = longest both-wheels-off time; `max_air_rot` = max |rotation| while
airborne; `dist` = forward distance covered while airborne.

| Vehicle | BEFORE air | AFTER air | AFTER dist | AFTER max rot | Track time (before → after) | Finishes |
|---|---|---|---|---|---|---|
| Hilux | 0.16 s | **0.59 s** | 72 px | 41° | 23.2 s → 24.3 s | yes |
| Hyundai van | 0.13 s | **0.90 s** | 30 px | 36° | 29.4 s → 28.5 s | yes |
| Blue van | 0.21 s | **0.30 s** | 50 px | 41° | 24.6 s → 25.4 s | yes |

All three finish, none flips. The rotation (36–41°) is the nose-down swing through
the flight; every vehicle levels out and lands on the downslope (rotation −1° at the
landing-zone entry). Air time varies slightly run to run (Hilux 0.57–0.67 s under
Xvfb vs 0.59 s headless) — the numbers above are the headless runs. No claim of HCR
parity is made: the feel was compared against the 13 HCR properties in
`PHYSICS_REFERENCE.md`, not against a recording of the game.

Mid-air screenshot (Hilux, clearly airborne over the gap, nose-down at the apex):
`~/workspace/your_files/mishwar-stage6-jump.png`

### Street regression (8 s autotest, شارع 15, stock upgrades)
| Vehicle | Distance | Top speed | Banknotes | ERROR lines |
|---|---|---|---|---|
| Hilux | **97.3 m** (target ~98.8 m, −1.5%) | ~54 km/h | 13 | 0 |
| Hyundai van | 88.5 m | ~50 km/h | 12 | 0 |
| Blue van | 91.0 m | ~50 km/h | 12 | 0 |

The Hilux street numbers are essentially unchanged (98.8 m → 97.3 m, same ~54 km/h
top speed) — the jump tuning did not break the street.

---

## FIX 3 — Unlock all vehicles for testing

**Flag:** `TEST_UNLOCK_ALL` in `scripts/vehicles.gd` (currently `true`). Setting it
back to `false` restores purchase gating; the save file is never touched by the
unlock (`owned_vehicles` stays as saved).

**Wiring:**
- `scripts/garage.gd`: `_select_vehicle` bypasses the owned check when the flag is
  on; `_on_vehicle_button` selects directly when the flag is on; `_refresh_ui` shows
  "اختيار"/"مختارة" for all three and appends the price to the description line of
  unowned vehicles (`"%s - %d"`, 12 pt so it still fits the 400 px card) so prices
  stay visible; `_vcards` also stores the desc label.
- `scripts/save_manager.gd` `load_from_disk`: does not reset `selected_vehicle` to
  Hilux when the flag is on and the selected vehicle is unowned (with the flag off,
  the old rule applies again).

**Verification:** `--test-unlock` hook (`_run_unlock_test` in `garage.gd`): seeds a
fresh save (0 coins, only Hilux owned), selects Hyundai → Bluevan → Hilux through
the real path, checks button texts and price visibility in the descriptions,
verifies a disk reload keeps the selection without granting ownership, then restores
the original save. Result: **PASS** — all three selectable with 0 coins, prices
visible, no ownership granted, original save restored.

Garage screenshot (fresh save, 0 coins — Hilux "مختارة", Hyundai "اختيار" with 500
visible, Bluevan "اختيار" with 1000 visible):
`~/workspace/your_files/mishwar-stage6-garage.png`

---

## FIX 4 — HUD overlaps

Two separate root causes, both in the font, not the layout (plus one real layout bug):

- **Speed number hidden behind the fuel jerrycan:** the fuel icon was a `Sprite2D`
  at fixed x=956 while the speed label is `CENTER_TOP`-anchored — on the wide phone
  (viewport ~2010 px) the centred label slid under the fixed icon, while the fuel
  bar (`TOP_RIGHT`-anchored) moved away. Fix in `scripts/hud.gd`: the icon is stored
  as `_fuel_icon` and `_layout_fuel_icon()` positions it from the viewport width
  (`vw − 300 − 8 − 21`, y=90), re-laid out when the viewport width changes.
- **Coin counter stray bracket glyph:** the "×" (U+00D7) is NOT in Noto Sans Arabic
  — verified with fontTools cmap on both Regular and Bold; it rendered as a tofu
  box. The same cmap check found the same root cause elsewhere: "/" (U+002F)
  missing → "كم/س" rendered "كم▯س"; "—" (U+2014) missing → garage "شراء — %d"
  (2 places), `TRACK_DESCS`, "خفيف ورشيق — الأسرع"; "←" (U+2190) missing →
  upgrade effect texts; ALL Latin letters A–Z/a–z missing → flip label "زر R";
  "●" (U+25CF) missing (coin fallback). Present and safe: "!", ":", ".", ",", "؟",
  "٪", "٫", "-".
- **Fixes applied:** coin label is now a bare `"%d"`; speed is
  `"السرعة: %d كم في الساعة"`; garage buttons `"شراء: %d"`; effect texts use "إلى"
  instead of "←"; `TRACK_DESCS` and vehicle descriptions use ":"; flip label is
  `"انقلبت السيارة!\nاضغط زر إعادة"` (R dropped); coin fallback is a gold
  `ColorRect` instead of "●".

**Verification by eye:** the 900 m and 1500 m screenshots show "السرعة: 49 كم في
الساعة" / "السرعة: 58 كم في الساعة" fully visible, the fuel icon sitting next to
the fuel bar, and the coin counter "0" with no tofu box.

---

## Verification summary

- `godot --headless --path . --import`: exit 0, no errors.
- Headless autotest 8 s (game scene `res://scenes/gameplay/main.tscn`) for each
  vehicle on شارع 15: see the street table above; zero ERROR lines in every run;
  Hilux 97.3 m / ~54 km/h (target ~98.8 m / ~54 km/h).
- Test-track runs for each vehicle: all finish, no flips, zero ERROR lines; air
  times in the jump table above.
- Long-run screenshots at ~900 m and ~1500 m proving the void is gone; mid-air
  jump screenshot; garage screenshot showing all three vehicles unlocked — all four
  saved under `~/workspace/your_files/` and verified by eye (see the paths in each
  section above).
- Web export (`godot --headless --path . --export-release Web`): exit 0;
  `web-export/index.pck` = **6,311,616 bytes (6.1 MB)** — exactly the Stage 5 size,
  no growth (no new assets were added; the stage is code + track geometry only).
- Save file restored to its pre-stage values after every verification run that
  touched it: `best_distance_m=0.0`, `total_coins=161`, engine/fuel/tires levels
  0/0/0, `selected_vehicle="hilux"`, `owned_vehicles=["hilux"]`.
- Deploy zip (`~/workspace/mishwar-sudan-web-br.zip`) and deploy folder untouched;
  nothing deployed.

## Known caveats
- The jump's max air rotation (36–41° nose-down through the flight) is large but
  lands safely on the downslope every run; it is the swing from the nose-up launch
  attitude, not a flip (flip=false in every run).
- Air time varies a little run to run (Hilux 0.57–0.67 s under Xvfb vs 0.59 s
  headless) — physics timing nondeterminism, not a regression.
- The Hyundai's three lower collision rects are very thin now (sill 7.6 px tall,
  overhangs 2.0 px tall, ending at +15/+17.7) — they exist only as a belly
  clearance plane; the body visually extends below them. If a low obstacle is ever
  added to the game, revisit these rects.
- The `[TRACK-DBG]` 0.5 s jump-zone debug lines added during tuning were removed
  once the jump was tuned; the jump-shot trigger was moved to the true apex
  (cx≥5030, vy>0 after ≥0.08 s airborne) after the first screenshot caught the
  truck already on the landing slope.
- The `ERROR: Condition "status < 0" is true. Returning: ERR_CANT_OPEN` line seen
  on Xvfb runs is pre-existing (an audio/resource open that fails under Xvfb) and
  unrelated to these fixes; it does not appear in headless runs and does not affect
  any screenshot or result.

---

---

## ENVIRONMENT — سوق أم درمان (Omdurman market, second environment)

**Scope:** the next street in the established Khartoum sequence (Stage 2 was
شارع 15). Same code-drawn approach, same physics and terrain length —
different visuals only. Menu environment selection, persisted in `save.cfg`.

### Reference photos used (ground truth)

Studied in `/home/hatch/workspace/kab-al-zogha/references/street_2/` —
`NOTES.md` plus the photos themselves, viewed directly: `01-omdurman-market-overview.jpg`
(mosque with dark dome + green tile roof, crowded parked cars, blue barrel),
`02-souq-omdurman-street.jpg` (tall white minaret, palm, big colourful Arabic
signs, roller shutters), `03-souq-street-alley.jpg` (wide red-brown dirt street,
green rickshaws, hand cart, white vans), `06-spice-stall.jpg` (green/blue basins
heaped with dates, hibiscus, cardamom and grains under a corrugated roof),
`08-souk-dates-stalls.jpg` (multi-colour umbrella over the dates, green shade
cloth, shoppers in colourful thobes), `09-omdurman-market-stalls.jpg` (basins of
spices and grains, yellow oil bottles). Palette from `NOTES.md` §3: market dirt
`#A9713D`, brick `#8A5A33`, beige `#C9B18C`, spice green `#2FA84F`, dates
`#7A4A21`, hibiscus `#8E1B2E`, orange powder `#C75B12`, fabrics red/turquoise/
yellow/pink, shade green `#2E7D32`, rickshaw green `#1E6B3A`, mosque tile green
`#3E7D5B`. **Media budget: 0 image generations used** — everything is
code-drawn, so no Arabic text is ever baked into an image and no photo is
shipped in the game. Real brand names from the photos («قداله فاشون»,
«رومبيسا», «CROWN», «SHARP», «مارس لاند») were NOT copied — all signs are
generic (بهارات، عطارة، أقمشة، تمر…).

### What was built

**New file: `environments/omdurman/omdurman_env.gd` (class `OmdurmanEnv`)** —
mirrors the `KhartoumEnv` structure (same 4 parallax layers, same sign-zone
avoidance, same far-ground void fix) with a distinct market identity:

| Layer | Content |
|---|---|
| 1. Sky | Same 3-band sky, dustier horizon (`#D9D1BE`); sun top-right, 6 drifting clouds |
| 2. Distant skyline | Dusty hills, 12 far buildings, two antenna towers, and a distant mosque — big dark dome + tall white minaret with a small green dome (photos 01/02) |
| 3. Midground market frontage | The main new work (below), 4800 px mirror tile, 24 slots |
| 4. Foreground | Grain sacks, wooden crates, dry tufts + stones along the very bottom, middle band only |

**Midground frontage** — crowded, not residential: 2–4 storey brick commercial
blocks (arched windows, iron balcony rails, corrugated-iron roofs on wooden
beams, ground-floor roller shutters, some down), 2-storey buildings with a shop
on the ground floor, and freestanding market stalls in front of a low back wall.
Specials, all from the photos:
- **The market mosque** (fixed, slots 5 and 17, spans two slots): cream hall,
  dark dome on a drum, green tile roof band, arched windows with green frames,
  arched gate, green iron fence, tall white minaret with a small green dome,
  «مسجد السوق» label.
- **Spice stall**: corrugated roof on wooden beams with a hanging bulb, 5
  green/blue basins heaped with dates, hibiscus, orange powder, cardamom and
  grains, grain sacks in front (photos 06/09).
- **Fabric stall**: green shade cloth, hanging clothes on a line, folded
  red/turquoise/yellow/pink fabric stacks (photo 07/08).
- **Dates stall**: multi-colour umbrella (cream/green/red) over bowls heaped
  with dates (photo 08).
- **Vegetable stall**: wooden hand cart with produce crates (photo 03).
- **Parked green rickshaw** (tuk-tuk, canvas roof — photo 03) and **blue
  plastic barrels** (photo 01) as props; fewer trees and fewer roof water
  tanks than St 15 (market roofs are corrugated iron and shade cloth).
- **12 shop types** (market mix): بهارات، عطارة، أقمشة، تمر، خضار وفاكهة، ذهب،
  أحذية، بقالة، صيدلية، مطعم فول، مخبز، حلاق — each with its own board colour
  and goods drawn inside the shopfront (spice basins, oil bottles, fabric
  stacks, date bowls, gold display, shoe shelves…). Street signs:
  «سوق أم درمان» and «سوق الذهب».

**The void fix is carried over, not re-invented:** the midground opens with
the same far-ground fill rect (`FAR_GROUND`, the terrain dirt colour
`0.42, 0.32, 0.22`) drawn first, so the wedge that used to open below the
fixed baseline stays filled in the new environment too.

**Dirt road, not asphalt** (`scripts/terrain_generator.gd`, visual only —
collision, `ground_y()`, chunking and length untouched): when the environment
is Omdurman the road band is the driven dirt track (`#946639`) with a pale
track edge and two tyre-track lines following the surface, instead of worn
asphalt with centre dashes; the sidewalk/curb dressing is skipped (market dirt
streets have no pavement). This is the one place the fixes worker's terrain
file was touched, and only in the visual dressing paths.

**Environment selection** — new `scripts/environments.gd` registry
(`khartoum` / `omdurman`, Arabic names), `SaveManager` gains
`selected_environment` in a new `environment` section of `save.cfg`
(default `khartoum`; old saves without the section load as Khartoum).
`TerrainGenerator.environment_id` (static) is set from the save by `main.gd`
and `main_menu.gd` before the terrain is built; the background layers and the
road dressing follow it. The main menu has an environment selector in the free
column between the parked truck and the Play column: «البيئة: …» label plus
two buttons (selected = green, disabled; the other = dark navy) — tapping one
saves immediately and reloads the menu so the background rebuilds with the new
environment. Dev hooks: `--autotest-env=<id>` (in-memory override, game and
menu) and `--set-env=<id>` (persists, menu) — same pattern as the existing
`--autotest-vehicle=` hook.

### Bugs found and fixed during this half

1. **Menu selector overlapped the street sign** (seen by eye in the first
   menu screenshot): the first layout put the selector at screen y 300–474,
   exactly where the midground «سوق أم درمان» street-sign board sits, so the
   label text collided with the sign text. Moved to y 500–674 (below the
   street-sign band and the pole bottoms, clear of the truck and the stats).
2. **Default buttons are translucent** (seen in the same screenshot): the
   market frontage showed through both env buttons. The env buttons now get
   opaque `StyleBoxFlat` overrides (green for selected, dark navy otherwise).
   Note: the pre-existing العب / الكراج buttons still use the default theme
   and show the same translucency — left as-is, out of scope.
3. The «مشوار السودان» text in the top-left of the mid-run shot is the
   pre-existing HUD title (`hud.gd`), not a stray environment label.

### Verification

- `godot --headless --path . --import`: exit 0, no errors.
- **Headless autotest 8 s** (game scene `res://scenes/gameplay/main.tscn`),
  every vehicle × every environment — zero ERROR lines in all six runs.
  Physics is identical by design (same terrain, same collision):

| Vehicle | شارع 15 — distance | شارع 15 — top speed | سوق أم درمان — distance | سوق أم درمان — top speed | Banknotes (both) |
|---|---|---|---|---|---|
| Hilux | **97.3 m** | ~54 km/h | **97.3 m** | ~54 km/h | 13 |
| Hyundai van | 88.5 m | ~50 km/h | 88.5 m | ~50 km/h | 12 |
| Blue van | 91.0 m | ~50 km/h | 91.0 m | ~50 km/h | 12 |

  Hilux on شارع 15 stays 97.3 m / ~54 km/h — the fixes-half regression
  baseline, unchanged.
- **Persistence, verified end-to-end:** `--set-env=omdurman` on the menu
  wrote `selected_environment="omdurman"` to `save.cfg`; a game run with NO
  override then printed `[ENV] environment=omdurman (سوق أم درمان)` and drove
  the market; set back to `khartoum` afterwards. The `[ENV]` line is also
  printed on every game/menu start, so the active environment is visible in
  every log.
- **Screenshots (Xvfb, verified by eye):**
  - `~/workspace/your_files/mishwar-stage6-market.png` — mid-run, 84 m,
    49 km/h: the mosque (dark dome, green tile roof, minaret, «مسجد السوق»),
    «سوق الذهب» street sign, brick blocks, dirt road with no asphalt,
    banknotes on the road, HUD unclipped.
  - `~/workspace/your_files/mishwar-stage6-envmenu.png` — the menu on the
    market background (dates stall with multi-colour umbrella, «تمر» label,
    «سوق أم درمان» street sign): «البيئة: سوق أم درمان» label, «شارع 15
    الخرطوم» dark navy button, «سوق أم درمان» green selected button — all
    fully readable, no overlap.
  - `~/workspace/your_files/mishwar-stage6-market-900.png` — long run,
    913 m, 51 km/h: fabric stall with colourful folded fabrics («أقمشة»),
    spice stall («بهارات»), vegetable stall («خضار»), «سوق الذهب» sign, and
    **the void fix holds in the new environment** — solid brown ground below
    the buildings across the full width. A pixel scan found **zero**
    void-blue pixels below the baseline in both market screenshots.
- **Web export** (`godot --headless --path . --export-release Web`): exit 0;
  `web-export/index.pck` = **6,343,424 bytes (6.1 MB)** — the fixes baseline
  was 6,311,616; +31,808 bytes (~0.5%) from the new code only, no new assets.
- **Save restored** to its pre-stage values after every verification run that
  touched it: `best_distance_m=0.0`, `total_coins=161`, engine/fuel/tires
  levels 0/0/0, `selected_vehicle="hilux"`, `owned_vehicles=["hilux"]`
  (autotest restarts bank 12–13 coins per run, so the save was restored from
  backup after the matrix and again after the final regression run).
- **Deploy zip** (`~/workspace/mishwar-sudan-web-br.zip`) and deploy folder
  untouched; nothing deployed. The web export above went to the project's own
  `web-export/` directory only.

### Known caveats

- The midground tile still repeats every 4800 px (~160 m of driving) — the
  mosque, the stalls and the shops recur at that distance by design, same as
  Stage 3's Khartoum tile.
- The stall labels («بهارات»، «خضار»…) sit above their stall roofs by design
  (same label position as the Stage 2 tea stall); from some camera angles
  they read as floating slightly above the stall.
- The `ERROR: Condition "status < 0" is true. Returning: ERR_CANT_OPEN`
  line seen on Xvfb runs is pre-existing (an audio/resource open that fails
  under Xvfb) and unrelated to this half; it does not appear in headless runs
  and does not affect any screenshot or result.
- The ركشة prop and the market blocks are code-drawn side views, not the
  photographed vehicles — the same simplification as every other background
  element in the game.
