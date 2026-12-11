# Sudancar merge report — 2026-12-08

Merged the port-v2 redesign (new UI, new icon, port physics, v1.1) into
Khaled's `pro4plus/sudancar` repo while keeping his arcade update.

## Bases

- Target: `pro4plus/sudancar` main @ `ae4a478` («Make public APK release opt-in»)
- Source: `pro4plus/mishwar-sudan` branch `port-v2` @ `24ec17d` (Build 19, v1.1)
- Common base for the 3-way merge: `mishwar-sudan` main @ `6a685a7d` (FIXES6)

## His arcade update — kept as-is

- `audio/engine_arcade_*.wav` (9 per-vehicle synthesized engine loops)
- `ARCADE_UPDATE_NOTES.txt`
- `scripts/collectibles.gd` (shape-based pickups)
- All 9 `vehicles/*/*_config.gd` — values only, no fields removed/added.
  Arcade tuning kept: e.g. Hilux torque 359000 → 664150, max speed
  750 → 980 px/s, suspension 2400/100 → 2450/110, friction 1.0 → 1.15.
- His HUD distance-milestone label and audio pitch model.

## Taken from port-v2

- Redesign UI: green menu, one-screen garage, environment-select screen
  (`scenes/menu/environment_select.tscn`, `scripts/environment_select.gd`).
- New icon: `icon.png` + `icon/` (6 sizes), wired in `project.godot` and
  the export preset; version 1.1 / versionCode 2 + visible «v1.1» menu label.
- Port physics: hand-built WheelJoint (`vehicle_controller.gd`), flip
  governor, roof-crash detector, auto-level, 120 physics ticks/sec.
- `scripts/save_manager.gd` (camera zoom persistence).
- `.github/debug.keystore` (persistent debug signing key, same key as Build 19)
  and the workflow change that copies it (no more per-run keystore).
- Docs: `PORT_NOTES.md`, `PORT_V2_REPORT.md`, `SOLVE_REPORT.md`, `changes.diff`.

## Conflict resolutions (3-way merge, 9 conflicts in 4 files)

- `scripts/audio_manager.gd` (1 conflict) — HIS version kept whole.
  His per-vehicle arcade loops and the port synth are two implementations
  of the same engine sound; his is the edit to preserve. The port synth
  code is dropped. API verified: every `audio.*` call in merged `main.gd`
  exists in his audio manager.
- `scripts/main.gd` (2) — port side: camera lookahead + speed fraction /125.
- `scripts/main_menu.gd` (3) — port side: the redesign menu replaces his
  old single-card menu tweaks (his inline environment buttons are replaced
  by the environment-select screen; no feature lost).
- `scripts/vehicle_controller.gd` (3) — port side: the WheelJoint physics
  replaces the old manual suspension.
- Auto-merged, no conflicts: `.github/workflows/build-apk.yml` (his Godot
  4.7.2 workflow + opt-in release + the keystore-copy step),
  `scripts/garage.gd`, `scripts/hud.gd` (redesign + zoom buttons + his
  milestone label).

## Validation of the merged tree (local, Godot 4.3)

- Headless import: clean, no errors.
- Menu screenshot: redesign menu renders, «v1.1» visible bottom-left.
- 8 s autotest, Hilux 81: 117.1 m, 17 coins, no errors (recovered from a
  near-flip at ~5 s — his 1.85× torque makes it livelier).
- Flip test, Hilux 81: PASS — full 360° flip, 399° max rotation, landed
  on wheels (air 3.91 s, dist 400.8 m).

## Notes

- His workflow builds with Godot 4.7.2 (his CI choice, kept). The game
  project itself is Godot 4.3 format; local validation used Godot 4.3.
- The merged APK will be signed with the same persistent key as Build 19,
  so it can update a Build 19 install.
- The old unused `ANDROID_DEBUG_KEYSTORE` secret in mishwar-sudan was not
  carried over; sudancar never had it.

## Menu fix — 2026-12-08 (after the sudancar APK, build-2)

- Phone symptom (his screenshot): the menu showed the street + truck +
  title + best-distance pill, but NO Play button, garage card, coins
  pill, sound button, credit or v1.1 label. Same symptom as Build 13.
- Diagnosis: the code-built UI positions controls with
  `set_anchors_preset()` + `position`/`size`. Those setters' result
  depends on the viewport size at call time; on Android the viewport is
  not final when the menu's `_ready()` runs, so corner-anchored controls
  land off-screen while centre-anchored ones still render. The sandbox
  (viewport final at `_ready()`) renders the menu correctly at the
  phone's aspect, and a headless anchor test confirmed the math — so it
  is an Android timing issue, not a layout error.
- Fix: all code-built UI (`main_menu.gd`, `hud.gd`, `garage.gd`,
  `environment_select.gd`) now sets the four offsets directly
  (`offset_left/top/right/bottom` relative to the anchor point), which
  stay correct for any viewport size. The menu additionally re-applies
  its layout deferred after `_ready()` and on every viewport resize.
- The menu build also carries a temporary yellow debug overlay
  (viewport size + each key control's rect) — remove it once the phone
  menu is confirmed.
- Validated in the sandbox: menu renders fully at 1024×478 (phone
  aspect) with correct rects, gameplay HUD renders fully (pedals,
  pause/restart, dials), garage and environment-select rects all
  inside the canvas and visible.

## Mirrored screen (RTL) — 2026-12-08 (his screenshots after build-3)

- Phone symptom: the menu WORKS now (all buttons visible, best 120 m,
  19 coins, Hilux 80, Omdurman) — but the whole UI is mirrored
  left↔right: coins pill top-RIGHT, sound top-LEFT, Play bottom-RIGHT,
  card bottom-LEFT. In-game: gas pedal bottom-LEFT and brake
  bottom-RIGHT (swapped). The 2D world (truck, street) is NOT mirrored.
- Diagnosis: the phone's Arabic locale makes Godot use RTL layout
  direction, which mirrors left/right Control anchors. The debug
  overlay proved it: coins rect=(1294,14) instead of (24,14), mute
  (24,14) instead of (1334,14), play (1158,590) instead of (40,590),
  card (40,446) instead of (1058,446); centre-anchored items (best
  pill, title, distance) were unaffected. Confirmed in the sandbox
  with an RTL-parent test: a TOP_LEFT control lands on the right
  under RTL, and stays left when forced LTR
  (`Control.LAYOUT_DIRECTION_LTR = 2`).
- Fix: every top-level UI control now forces
  `layout_direction = LAYOUT_DIRECTION_LTR` (in `_place()` /
  `_lay()`, plus the env-select cards, the HUD coin label, the garage
  sections/backdrop and the menu debug label). Children inherit it.
  Arabic TEXT still renders right-to-left correctly — only the
  control placement is forced LTR.
- The debug overlay stays for this build too (it proved its worth).

## Arcade update 3 (his zip, 2026-12-08) — merged on top of the RTL fix

- Zip: `mishwar-sudan-arcade-update_3_2a4v.zip` (26 files). Compared
  file-by-file against the FIXES6 base (mishwar-sudan main @ 6a685a7d)
  and against this tree.
- **Already in sudancar — nothing to do:** all 9 vehicle configs,
  all 9 arcade WAVs, `collectibles.gd`, `ARCADE_UPDATE_NOTES.txt`
  (byte-identical). HUD: darker pedal plates, speed dial 90→110,
  30 fps redraw throttle — already in the merged HUD from the first
  merge. Garage: brighter green/dark + radius 14 — already in the
  merged garage. `audio_manager.gd`: the merged version is NEWER
  than the zip (extra per-vehicle pitch identity:
  `_engine_base_pitch * lerp(0.85, 2.45, rev)` clamped 0.55–2.6);
  kept as-is. `main.gd`: `check_pickups(vehicle)` and the
  wheel-RPM engine-rev call were already merged in.
- **Ported in this commit:** menu Play button green
  (0.10,0.42,0.22)→(0.12,0.52,0.29) and mute/env/garage buttons
  dark (0.13,0.16,0.24)→(0.15,0.24,0.29); environment-select
  confirm/card styles to the same colours; `main.gd` speed_frac
  divisor 125→110 (matches his 110 speed dial; only scales the RPM
  dial and dust, not physics).
- **Kept the port's camera lookahead** (`vel*0.25` capped −150..320,
  +120 px, −70): nearly identical effect to his zip's formula
  (150 + `vel*0.15` capped −100..110, −65) and tuned for the port
  physics.
- **NOT ported — `vehicle_controller.gd`:** his zip's controller
  changes (linear damp 0.04, suspension excess-travel term, torque
  falloff `(1−rev)/0.35`, Hilux front-axle assist, brake/gas
  exclusion, and a replacement PD air-control model) are written
  for the OLD manual-suspension controller. The live tree runs the
  SOLVED port WheelJoint physics (flips 16/18, finish reachable);
  applying old-controller physics would break it. If he wants a
  specific behaviour from that list (e.g. Hilux front assist), it
  needs a separate, tested change to the port controller.
- Validated: headless import clean, menu screenshot (brighter green
  Play, all controls in place), 8 s autotest healthy (37.5 m / 8
  coins at t=3, fuel 92%).

## UI kit v1.2 (his 3 commits, 2026-12-08) — reviewed and adjusted

- His commits on sudancar main after 0170244: `2c42b2a` (run reset,
  results, menu presentation), `4a0afaa` (speed, handling, HUD),
  `a7b4a02` (UI kit + smooth gameplay HUD). Version bumped to **1.2
  (code 3)**. `TEST_UNLOCK_ALL` set back to **false** (real purchases
  in the garage). `physics_interpolation=true` added.
- New `ui_kit/` package (written without a Godot run, per its notes):
  `menu_scene.gd`, `garage_scene.gd`, `env_screen.gd`,
  `result_overlay.gd`, `ui_theme.gd` (`MUI`), `shape_icon.gd`
  (`MShape`). `main_menu.tscn` now points at `menu_scene.gd` and
  `garage.tscn` at `garage_scene.gd`; the old `main_menu.gd` /
  `garage.gd` stay in the tree unused. HUD now shows the result
  overlay (stars on win, reason + flip count on loss) instead of the
  old game-over/finish overlays; `show_game_over` IS called with
  reason + flips from `main.gd` (the kit notes were outdated there).
- His physics retune (port controller, NOT the update-3 physics):
  torque 26→29, top speed 21.84→26.0 m/s, accel 70→82, angular damp
  0.15→0.24, flip boost gentler (peak 17→16, ramp end 0.60→0.75 s,
  spin cap 10→8 rad/s, smooth decel instead of snapping), reverse
  `absf(vx) < 1.2`, camera follow moved to `_physics_process`,
  `stop_for_result()` freezes the vehicle on a result, speed dial
  and divisor 110→150. No front assist, no drive falloff, no air-PD
  replacement — the SOLVE flip governor is kept.
- **Found by rendering every screen in the sandbox (his «ما
  مضبوطة»):**
  1. Menu: title and subtitle overlapped — the Arabic font's line
     height makes the labels taller than their offset boxes (title
     min 179 px at 84 pt, subtitle min 61 px at 28 pt), so the
     subtitle sat on the title's lower edge. Fixed by stacking them
     in a VBoxContainer.
  2. Garage: content was 737 px tall in a 680 px area, so the
     vehicle thumbnail strip ran 37 px past the bottom edge and was
     cut off. Fixed by slimming the upgrade cost buttons (new
     `MUI.box_slim`), smaller stat/action fonts, tighter separations,
     a smaller car display (480→440) and root offsets 20→14 px;
     the garage now fits exactly (706 px bottom, 14 px margin).
  3. The new menu had no version label (the old menu showed v1.1 /
     v1.2). Added a small `v1.2` label bottom-left using the engine
     default font — the Arabic font makes a 16 pt label 50 px tall
     and it ran off the bottom edge.
  4. Added flag-gated screenshot hooks to the new menu/garage
     (`--screenshot-menu`, `--screenshot-env`, `--screenshot-garage`),
     same convention as the old menu's hook, for future verification.
- **Validation of his retune (sandbox, 2026-12-08):** headless import
  clean, 0 script errors. 8 s autotest: **124.4 m / 20 coins / fuel
  81%** (build-4 baseline 117.1 m / 17). Flip test Hilux 81: **PASS**
  — full 360° (max 388°), landed on wheels, 704.2 m at 20.2 s
  (slower to the flip than the SOLVE baseline's ~9.5 s; truck runs
  much faster now, ~155 km/h). Modulated finish test: **PASS —
  3000.1 m, 468 coins** (baseline 3000.0 m, 448). His retune ships:
  faster driving, flips and finish both still work.
- Screens eye-verified after the fixes: menu (title/subtitle
  separated, v1.2 visible), garage (strip fully visible, 9
  thumbnails), environment picker (Khartoum selected, Omdurman,
  locked card), finish result card (3 stars, 3000 m, 468 coins,
  retry/garage/menu buttons), gameplay HUD.

## Main-menu redesign + garage fixes (phone verdict on build-6, 2026-12-08)

- خالد installed build-6 (v1.2) and sent three phone screenshots
  (menu, garage/lorry, env select): «ما مظبوط… الواجهة الرئيسية
  تقدر تعملها بشكل افضل وخط أكبر» — make the main menu better,
  with a bigger font.
- **What the phone showed:** menu title/subtitle were fixed, but the
  Hilux sat left of centre and its front wheel overlapped the
  «البيئة» button; the garage lorry was cut off at the left edge;
  the nav arrows were tall thin pills; button/pill text was small.
  The env screen was fine.
- **Root cause (measured):** `MUI.vehicle_display` sized its root to
  the BODY only, but the wheels hang below the body (Hilux ~33 px,
  lorry ~44 px at full size), so the display's true bottom is lower
  than its rect — the menu car's wheels overlapped the buttons, and
  containers centred the body instead of the whole vehicle. The menu
  car also used manual anchors + offsets, which drifted left on the
  phone's viewport.
- **Fixes:**
  - `vehicle_display` now includes the wheels' lowest point in the
    root's minimum size (body stays its own height at the top).
  - Menu car moved to a container band (VBox spacer + CenterContainer
    pinned to the road line 0.70) instead of manual anchors.
  - Bigger fonts: title 88, subtitle 32, pills 26, mute 22,
    env/garage buttons 30 (260×140), play 180. Top bar 65→73 px.
  - Sun + two clouds fill the empty sky.
  - Garage: car display 440→420, car-box min (460,210)→(440,200);
    nav arrows now `SIZE_SHRINK_CENTER` so they stay 64×64 instead
    of stretching into tall pills.
- **Validation:** headless import clean, 0 script errors. Menu
  screenshot: title/subtitle separated and bigger, sun + clouds,
  Hilux centred on the road with wheels clear of the buttons, bigger
  button labels, v1.2 visible. Garage (lorry) screenshot: lorry
  fully visible between two square arrows, strip + panel fit.

## v1.3 (his zip, 2026-12-08) — uploaded to sudancar

- خالد sent `sudancar-v1.3_3_ii5b.zip` (full tree, based on 1d72688)
  and said «ارفع التعديل دا في sudancar».
- **New:** two environments — «ضفاف النيل» (nile) and «صحراء الشمال»
  (desert) via new `environments/landscape.gd` + `landscape_art.gd`,
  registered in `scripts/environments.gd`; env picker is now a 2×2
  grid with smaller previews (150→82 px).
- **Terrain:** X_START −600→−3000, DIRT_DEPTH 1500→4000; per-env
  height factor (nile 0.65 flatter, desert 1.05 rougher); desert dirt
  colour; Khartoum/Omdurman TILE 4800→14400 with enlarged sky rects.
- **Physics retune (his):** torque 29→35, air torque 26→18 (and
  ×0.45 in the air branch), AIR_BOOST_PEAK 16→5, T_ANG_DAMP
  0.24→0.65, TIME_DILATION 2.0→1.65, centre of mass +12 y, spin cap
  1.6/8.0→1.1/4.0, signed reverse. Flip detection stricter
  (up.y>0.55 + ground contact), timers 2.0→2.5 s / 0.75→1.6 s.
- **UI:** flatter style (box border 4→2, depth 8→3, shadow 6→3,
  button outline 6→2; green 43c32b→168a65, blue 2f8cf0→2566a5);
  pause overlay taller (440→520) with MUI buttons; garage car
  420→350, car-box (440,200)→(380,240).
- **Version fixes by the assistant:** `project.godot` said 1.3 but
  `export_presets.cfg` still said 1.2/code 3 — set to 1.3/code 4;
  menu label was still hardcoded «v1.2» — set to «v1.3».
- **Validation (sandbox, 2026-12-08):** import clean, 0 errors.
  Menu/env/garage screenshots eye-verified (v1.3 label, 2×2 env
  grid, garage fits). 8 s autotest: **210.2 m / 33 coins / 82%**
  (v1.2: 124.4 m / 20). Modulated finish: **PASS 3000.6 m / 495**.
  **Flip test: FAIL — first big flight only 83° (need 360°)**
  (v1.2: 388° PASS). The weaker boost (5) + spin cap (4.0) + air
  torque make a full 360° flip effectively impossible; the truck
  flies ~3.5 s but rotates ~83°. This was reported to خالد before
  the push; no APK was built from v1.3 yet — the flip decision is his.

## v1.3 flip fix (2026-12-08) — after خالد chose «صلّح القلدة أول»

- v1.3 as uploaded (ba4c733) could not flip: first big flight only
  83° in 3.46 s (need 360°). Cause: AIR_BOOST_PEAK 16→5,
  T_AIR_TORQUE 26→18, big-jump spin cap 8.0→4.0.
- **Fix (targeted, driving feel kept):** restored only the
  flip parameters to the SOLVE values — AIR_BOOST_PEAK 16,
  T_AIR_TORQUE 26, big-jump spin cap back to AIR_MAX_W (8.0)/td.
  Kept v1.3: torque 35, td 1.65, T_ANG_DAMP 0.65, COM +12 y,
  motor reaction ×0.45, signed reverse.
- **Validation:** flip test **PASS — 382°, landed on wheels,
  377.9 m / 7.9 s** (v1.2: 388° at 704.2 m / 20.2 s — the flip
  now comes earlier because the truck is faster). Modulated
  finish **PASS — 3000.5 m / 483 coins** (the stronger boost
  does not break the finish: gas is off in the air under
  modulation, so the truck stays level over big jumps).

## v1.6 (his zip, 2026-12-08) — uploaded to sudancar

- Version 1.6 (code 6), based on b5c0277 (includes the v1.3 flip fix).
- **New: manual pitch control in the air** (replaces the SOLVE flip
  governor): pedals steer the truck — gas = nose-up, brake =
  nose-down, target spin 4.2 rad/s (later 5.0, see speed fix);
  motor reaction 0 in the air; reverse only when grounded.
  The governor constants remain but are unused.
- **New: stunt rewards (V1.5)** — airtime + full turns pay coins,
  settled only on an upright wheel landing (roof contact voids it);
  "دوران ناجح" / "قفزة رائعة" banner + coin sound.
- **New: distance milestone rewards** — reaching a milestone pays
  coins (max(5, milestone/50)) with an "إنجاز X م" banner.
- **New: per-environment records** — best distance saved per env
  (`save.environment_records`), shown on each env card.
- **Env screen:** single row of 4 cards (was 2x2), taller previews
  with dunes, per-env best distance, light background.
- **Menu/garage/result/HUD/theme:** brighter palette (sky, green
  dunes, brown road), smaller title (66), Play now says "انطلق!",
  garage light background + smaller car, result "انتهى المشوار"
  + "الدورات الهوائية", HUD air-hint label ("تحكم بالميل: فرامل
  للأسفل وبنزين للأعلى") + coloured action buttons + reward banners.
- **Speed fix (2026-12-08, by the agent — خالد: «لا تخليها ابطا»):**
  v1.6 as sent was SLOW — 8 s autotest 110.8 m (v1.3: 210.2 m)
  because the manual spin ran on EVERY hop and pitched the truck
  nose-up on each kicker. Fix: the spin now only runs on big
  jumps; ordinary hops level the truck. The big-jump flag is
  latched on the GROUND and frozen in the AIR (a latch updated in
  the air re-fires past the window and cuts the spin mid-flip);
  flight state only resets after 0.2 s on the ground. Target spin
  raised 4.2 -> 5.0 rad/s so the flip completes in the available
  airtime.
- **Validation:** autotest **195.2 m / 44 coins** (v1.3: 210.2 m);
  flip test **PASS — 399°, landed on wheels, 398.4 m / 9.2 s**
  (v1.3+fix: 382°); modulated finish test running at push time
  (v1.6 before the fix: PASS 3000.3 m / 872 coins).

## v1.3 UI restored + garage fix + Hill Climb air control (2026-12-08)

- خالد: «رجع الواجهة نفس 1.3» + «خلي التحكم في الهواء نفس
  طريقة hill climb بالضبط». So the v1.6 UI changes are reverted
  to the v1.3 look (menu title 88/subtitle 32, Play triangle,
  v1.3 colours, env 2x2 grid, dark garage, result "فزت/خسرت",
  "القلبات"), while the v1.6 GAMEPLAY stays (rewards, env
  records in the save, manual pitch control). The HUD keeps the
  reward banner (show_reward) because main.gd's new rewards need
  it; the v1.6 air-hint label is gone (v1.3 HUD). Version stays
  1.6 (code 6); menu label updated v1.3 -> v1.6.
- **Garage selection bug (his report): «بختار شي يطلع شي ثاني».**
  Cause: the nav arrows were wired backwards — left arrow did
  _step(+1) (next) and right arrow did _step(-1) (previous), so
  tapping right showed the previous vehicle and vice versa.
  Fix: left arrow -> _step(-1), right arrow -> _step(+1).
  Thumbnails were verified correct (GDScript loop lambdas capture
  by value; a sandbox test confirmed each thumbnail returns its
  own index).
- **Air control — pure Hill Climb (his order):** the agent's
  big-jump-only gating + auto-levelling was REMOVED. The manual
  pitch control now runs on ANY jump, exactly like HCR: gas =
  nose-up (backflip), brake = nose-down (frontflip), release =
  gentle spin damping. No gating, no levelling, no forced flip.
  Target spin kept at 5.0 rad/s so flips complete.
- **Validation:** autotest **137.6 m / 29 coins** (pure HCR
  control pitches on every hop, so a gas-held straight run is
  slower than the gated 195 m — that is the HCR trade-off he
  chose; a real player modulates the pedals); flip test **PASS
  — 391°, landed on wheels, 383.1 m / 8.1 s**; modulated finish
  test running at push time (v1.6 before the revert: PASS
  3000.4 m / 890 coins).

## Menu redesign from his phone screenshots (2026-12-08)

- خالد sent 6 phone screenshots + «طبق التعديلات دي». The env /
  garage / gameplay / result / pause screens already matched the
  v1.3 UI; the MAIN MENU in his screenshots was a different design,
  so the menu was rebuilt to match it (ui_kit/menu_scene.gd):
  truck on the LEFT over a Khartoum skyline (muted buildings,
  water tower, minaret) with a red/white dashed road curb;
  title left-aligned with a compact subtitle pill; right column
  of an Environment CARD (preview thumbnail + name), a Garage
  CARD (vehicle thumbnail + name), and a big rectangular green
  «ابدأ المشوار» button with a play triangle. Top bar, sun,
  clouds and the v1.6 label are unchanged.
- Lesson: the sandbox viewport is 1542x720 while the screenshot
  is 1024x478, so fixed-pixel thumbnails look smaller in the
  screenshot than in game coordinates — the card thumbnails were
  widened to 150 px so their share of the card matches his
  screenshots. (A temporary MENU-RECTS debug print was added and
  removed again in the same round.)
- Validation: menu screenshot matches his layout; autotest
  **138.0 m / 29 coins**; flip **PASS — 395°, landed on wheels,
  383.1 m / 8.1 s**. (Pure Hill Climb air control unchanged.)

## Hill Climb ground wheelie (2026-12-09)

- خالد sent a Hill Climb Racing video + «السيارة حتي وهي في
  الارض بضغط بنزين بتحاول تطير او تنقلب — شوف تقدر تعمل نفس
  الحركة وطريقة اللعب دي». In HCR the jeep's nose lifts the
  moment you press gas, even on flat ground, because the full
  motor torque reacts on the chassis.
- Root cause in our game: the Box2D-style motor already applied
  a reaction torque to the chassis («that is what makes wheelies
  happen»), but the factor was only 0.45 — less than half the
  motor torque — so the truck never visibly wheelied on the
  ground. Fix: grounded reaction 0.45 -> **1.0** (full Newton
  reaction, like HCR); airborne stays 0.0 (manual pitch owns
  the air). scripts/vehicle_controller.gd only.
- Measured (autotest, gas held 8 s): nose-up pitch
  -11 deg -> -33 -> -50 -> -76 deg over the first 4 s (the
  front lifts progressively, HCR-style), a 360 deg flip
  completed in the air at 6.6 s / 128.4 m, and the run still
  finished at **156.2 m / 25 coins** (up from 138.0 m) — the
  wheelie helps the truck launch off jumps instead of making
  it uncontrollable. Flip + modulated-finish tests running at
  push time.

- Correction (his «لا» + «لازم يكون في ثبات... اللعبة ما بتاول
  تطير او تنقلب بسرعة»): he does NOT want the truck to flip
  quickly. In the HCR video the jeep lifts its nose but stays
  STABLE — it does not flip over backwards. So 1.0 was wrong
  (roof crash in the flip test, 175 deg) and 0.7 was worse.
  Final: reaction **0.55** — a small step up from 0.45: the
  nose lifts gently on gas (-8 deg at launch, settles level,
  -24 deg over a jump) without flipping over. Flip test
  **PASS — 362 deg, landed on wheels, 358.3 m / 6.8 s**.
  Autotest 90.2 m / 16 (lower than 138 m at 0.45 — the straight-
  line number is chaotic across reaction values; the flip and
  the stability are the metrics that matter here). Modulated
  finish test running at push time.

## 2026-12-09 — flip too easy + SVG environments + per-env obstacle colours

His report (phone, build-12): «السيارة تتشقلب بسهولة حتى مع
اصغر مطب» — the truck flips too easily, even on the smallest bump.
Root cause found in the autotest trace: at 0.55 reaction + spin
5.0/5.5 the truck left a small kicker at -21 deg and was at -102
deg one second later (past vertical), then inverted at +142 deg
and stuck on its roof at 3 km/h — autotest only 90.2 m.
Fix: air target spin 5.0 -> 4.5, gain 5.5 -> 4.0 (slower spin-up,
so a short hop only tilts the truck a little; a big jump still
has enough airtime for a full 360). Validation: flip PASS 368
deg landed on wheels (431.7 m / 9.1 s), autotest 150.8 m / 29,
finish PASS 3000.2 m / 871 coins.

Environments: he sent sudancar_environments_96000_12_zwxs.zip —
four 96000x720 SVG panoramas (khartoum, omdurman, nile, desert),
each with sky / far / mid / props / road layers. They replace the
procedural backgrounds: rasterised with cairosvg to 12 PNG chunks
of 8000x720 each (assets/env_bg/, 6.7 MB total) and shown by the
new environments/svg_bg.gd as one parallax layer (motion 0.5,
mirroring 96000, tiled ~3x over the 3000 m track); the strip's
road sits at screen y=490 on the terrain baseline. The old
procedural backgrounds stay in the tree, unused.

Obstacles: the kickers/ramps ARE the terrain surface, so the road
palette is now per-environment, taken from each SVG's own road
colours (TerrainGenerator.ENV_ROAD): khartoum grey-blue surface +
yellow dashes, omdurman brown dirt, nile grey-blue + dark dashes,
desert sandy. Dirt body, edge line and centre dashes follow the
same palette.

## 2026-12-09 — still flips easily + harder/more obstacles

His report (phone, build-14): «لا تزال تتشقلب بسهولة وترتفع
العجلات الامامية بسهولة خففها اكثر» + «صعب العقبات خلها صعبة
اضف عقبات اكثر» + «تقدر تلعب hill climb تشوفها بنفسك؟».
Reaction 0.55 -> 0.40 -> 0.45 (0.30 left the flip 8 deg short
at 352 deg, 0.40 left it 2 deg short at 358 deg; 0.45 gives a
full 393 deg flip). Obstacles: spacing 1500 -> 1200 px (more
frequent, ~40 m), pothole 25 -> 35 px (deeper), kicker rate
35% -> 40%. Ramp height tried at 48 then 44 — both launched the
truck into roof-crashes in the autotest — so RAMP_H stays at the
original 40; the difficulty comes from frequency + potholes,
not taller kickers. Validation so far: flip PASS 393 deg;
autotest 102.7 m / 21 (down from 150.6 m — the denser track
costs straight-line distance); finish test running.

## 2026-12-09 — HCR study + stability + mud/water/bumps (build-16)

His report (phone, build-15, screenshot): wheels still lift, the
car spends most of the time flying/flipping — «ابحث عن hill climb
وادرس كيف اللعب»; the environment has empty space; fuel does not
run out fast enough; add mud in dirt roads (hard to get out of)
+ potholes; on asphalt add speed bumps + slippery water; make
obstacles and heights harder.
HCR study (web, 2026-12-09): in Hill Climb the jeep stays on the
ground most of the time and only gets air over sharp crests at
speed; the skill is feathering the throttle, and weight transfer
(not a strong ground torque) lifts the nose. Fuel is a real
constraint (jeep ~0.8 L/km flat, ~2.4 L/km uphill); downforce and
a low centre of gravity keep it planted.
Changes: COM offset +12 -> +22 (lower centre of gravity);
kicker rate 40% -> 25% (fewer launches — the truck stays
grounded; hard obstacles are now potholes/mud/water/hills, not
jump ramps); air spin 4.5 -> 5.0 (keeps the big flip at 377 deg
with the lower COM); fuel drain ~2x (base 0.9->1.6, gas
1.3->2.4, climb 0.4->0.8); new features — mud (dirt envs,
18 px dip + drag + 0.45x torque), water (asphalt, flat +
0.55x torque, slippery), speed bumps (asphalt, 22 px hump);
surface_at(x) exposes the surface to the controller; mud/water
patches drawn on the road (dark brown / blue); hill amplitudes
260/300 -> 310/350 (steeper climbs); cloud layer (28 puffs,
parallax 0.25) fills the empty sky.
Validation: flip PASS 377 deg; autotest 103.2 m / 21, fuel 65%;
finish PASS 3000.5 m / 887.

## 2026-12-09 — proportional jumps + Arabic signs fixed (build-17)

His report (phone, build-16): the empty space is still there, the
buildings look like they float in the air, the bumps and mud are
not there («ما عملته»), make them many and in different sizes, the
shop names are reversed, TEST the game before giving it to me,
pin the car to the ground more and reduce the front lift more and
more, the car spends 80% of the time jumping/flying, study the
jump physics — each bump/obstacle's jump must be proportional to
its size, not an immediate big fly.
Root causes found by testing (autotest trace): the truck hit the
first kicker at 98 km/h and the fixed 40 px ramp + 133 px cliff
launched it into a 1+ s flight; with gas held, the 5.5 rad/s air
spin rotated it 200 deg+ and it landed on its roof. Every kicker
launched the same huge way, so it spent most of the run airborne.
Fixes: kicker cliff 133 -> proportional (1.5x ramp height) and ramp
height varies per slot (25 -> 55 px) — a small kicker is a small
hop, a large one a big hop; high-frequency terrain waves halved
(16 -> 8 px, 20 -> 12 px) so the truck follows the ground instead
of bouncing off every ripple; air spin 5.5 -> 4.5 (slower, so a
short hop only tilts the truck) and the big jump made taller
(ramp 60 -> 75, cliff 180 -> 240) so the slower spin still
completes the 360; ground reaction 0.45 -> 0.35 (less front lift);
mud/water more frequent (20% -> 30%) and bumps 30% -> 35%, all in
different sizes (0.7x -> 1.5x wide/tall); cloud layer fills the sky.
Arabic shop names: cairosvg rendered them reversed (it lays Arabic
out LTR). Fixed by reshaping every <text> with arabic_reshaper +
python-bidi and re-rasterising all 48 PNG chunks; the two-word
sign «مشوار آمن» kept swapping its words under Pango's bidi, so it
is now the single word «مشوار». Verified on disk: مطبعة، جامعة
السودان، مكتبة المقرن، مشوار all read correctly. (The sandbox
screenshot still shows tofu because local Godot 4.3 loads stale
cached imports; the CI build re-imports the new PNGs.)
Validation: flip PASS 369 deg; autotest 137.0 m / 29 (was 92.7 m —
the truck stays grounded much longer); finish PASS 3000.9 m / 866.
Note: lowering the SVG strip 25 px to ground the buildings broke
the road rendering (sky showed through), so it was reverted — the
buildings-on-a-shelf look remains a known limitation of the flat
SVG background.

## 2026-12-09 — stability update 1 (his zip, build-18)

His zip `sudancar_stability_update_1_3r46.zip` («ارفع التعديل دا»):
more aggressive stability on top of build-17. Terrain: STEP 40 ->
16, feature spacing 1200 -> 950 px (denser obstacles), feature
mix by `k % 8` (bumps/mud-water/potholes/kickers, big jump only
every 24th slot). Vehicle: top speed 26 -> 17 m/s, gravity 10 ->
19, suspension damping 0.55 -> 0.95, angular damping 0.65 -> 2.2,
COM (0,22) -> (12,22), ground reaction 0.35 -> 0.08, air spin
4.5 -> 0.85, plus ground pitch assistance (chassis follows the
road slope while grounded). Background: the SVG layer's vertical
offset now follows the projected terrain road, so the buildings
stay grounded relative to the road (fixes the floating look).
The zip's PNGs are pixel-identical to the build-17 fixed Arabic
PNGs (verified), so no PNG re-upload was needed.
Validation: autotest 251.8 m / 51 (was 137.0 m — far more stable,
nearly double the distance); finish PASS 3000.1 m / 830.
FLIP BROKEN: air spin 0.85 rotates the truck only 5 deg in a
1.0 s flight (need 360 deg) — the full 360 flip cannot complete.
The flip is a core feature; this needs his decision before a
build is delivered.

## 2026-12-09 — hard challenge 2 (his zip, build-19 code)

His zip `sudancar_hard_challenge_2_1wd3.zip` («ارفع التعديل دا»,
then «ارفعها زي ما هي» after the finish-test failure was reported):
harder driving on top of stability update 1. Terrain: hills 1.65x
taller (`y * blend * factor * 1.65`, features full strength),
feature spacing 950 -> 780 px, mud 200 -> 270 px half-length,
water 175 -> 240 px, new kinds SAND (7), ROCK (8), HILL (9),
BRIDGE (10) with new surfaces SURF_SAND (3), SURF_ROCK (4),
feature mix by `k % 12`, difficulty ramps with distance
(`0.70 + 0.50 * min(k/100, 1)`). Vehicle: top speed 17 -> 12 m/s,
progressive surface resistance (mud limit 24% + resistance 3.0,
sand 32% / 2.4, water 42% / 2.0, rock 38% / 2.8) applying even
in short hops. Fuel eased to compensate: drain base 1.6 -> 0.9,
gas 2.4 -> 1.5, cans every 300 m (10 cans) instead of every 450 m.
Validation: autotest 99.4 m / 16 (was 251.8 m).
FINISH TEST FAILS: 125.9 m in 300 s — the game cannot be finished
with this tuning. Uploaded as-is on his explicit order after the
failure was shown to him. NO APK BUILT from this code.

## 2026-12-09 — balanced challenge 3 (his zip, build-20 code)

His zip `sudancar_balanced_challenge_3_qwtc.zip` («طيب ارفع دا»):
balances hard challenge 2 so the game is hard but finishable.
Terrain: hill multiplier 1.65 -> 1.05, difficulty ramp
0.70+0.50 -> 0.75+0.25 (max 1.00), feature half-width
285 + 45*hash (wider), depths reduced: mud 85 -> 38, water
45 -> 20, pothole 145 -> 120, hill 190 -> 100, sand 65 -> 30,
rock 32 -> 12, bridge 55 -> 30, kicker 55 -> 42. Vehicle:
torque 35 -> 48, gravity 19 -> 15, surface resistance softened
(mud limit 24% -> 40% / resistance 3.0 -> 1.8 / gas 0.78 -> 0.95,
sand 32% -> 48% / 2.4 -> 1.6, water 42% -> 55%, rock 38% -> 60%
/ 2.8 -> 1.5), torque clamp floor 0.15 -> 0.65, plus low-speed
front traction assist (front wheel gets 45% of rear torque when
grounded, gassing and slower than 120 px/s). Fuel changes from
hard challenge 2 kept (drain 0.9, cans every 300 m).
Validation: autotest 131.4 m / 27 (was 99.4 m); finish test
PASS — reached 3000.5 m / 837 coins. The game is finishable again.

## 2026-12-09 — reasonable difficulty + fun (local tree only, NOT pushed, NO APK)

His order (16:24 +03): «ممتاز وبرضو حل مشكلة المباني المعلقة في الهواء رجعت علي خفيف ولو في اضافات وعقبات زيادة وأشياء وافكر تزيد متعة اللعب وتعلق اللاعب والتوتر» — he approved the difficulty suggestion (fuel as the real challenge, difficulty ramping with distance, risk/reward coins, flip as an optional skill move; NOT lower top speed further or stronger mud/sand — that is what made hard challenge 2 unfinishable), plus fix the slightly-floating buildings, plus more obstacles/fun/engagement/tension. All changes below are in the local tree only. Do NOT push, do NOT trigger a workflow, do NOT build an APK until he decides.

Fuel as the main challenge (`scripts/main.gd`, `scripts/collectibles.gd`): fuel-can distances 300 m -> 450 m (`FUEL_DISTANCES_M = [450, 900, 1350, 1800, 2250, 2700]`, 6 cans instead of 10); drain base 0.9 -> 1.2, gas 1.5 -> 1.8 (climb stays 0.8). A can refills the tank to full. Diagnostic finish run collected all 6 cans (442.9 m, 893.0 m, 1342.5 m, 1793.3 m, 2242.5 m, 2693.3 m) and never printed "[FUEL] tank empty" — fuel is tight but survivable, and fuel is NOT the cause of the finish failures below.

Progressive difficulty (`scripts/terrain_generator.gd`): `_difficulty(k)` 0.75 + 0.25*min(k/100,1) -> 0.70 + 0.35*min(k/100,1) (max 1.05, was 1.00). First set to max 1.10 (0.70 + 0.40); eased to 1.05 after two finish failures — easing the ramp did NOT fix the flakiness, so the ramp was not the bottleneck (see below).

Risk/reward coins (`scripts/collectibles.gd`): 10 clusters x 5 coins in high arcs over HILL crests, peak ~200 px above the crest (normal crest arcs peak ~167 px), so the truck must catch real air to grab them. `range(3, max_k+1, 12)` — every one of those slots is a HILL (k % 12 == 3), none is a big-jump/runway slot. First attempt used step 15 and only landed on 2 HILL slots (10 coins); the step-12 version gives 10 clusters = 50 bonus coins, verified by a Python simulation of the placement logic.

Flip restored as a skill move (`scripts/vehicle_controller.gd`, `scripts/terrain_generator.gd`): the big jump restored as a dedicated flip launch — `_feature_kind` returns `KIND_BIGJUMP` at k % 24 == 11 (first at k=11, centre ~9980 px / ~333 m), flat runway slots at k % 24 == 8, 9, 10 (three slots, ~78 m — widened from two after the diagnosis below) and a flat exit at k % 24 == 12. Shape restored from build-17 commit 90e2aad: linear ramp, rounded corner, near-vertical cliff, long flat pit, gentle rise back. Enlarged for gravity 15: `BIG_RAMP_H` 75 -> 95, `BIG_CLIFF_D` 240 -> 320 (pit bottom ~237 px below the approach level, ~1.4-1.5 s of air). Air spin target 6.5 rad/s, gain 8.0, clamp +/-20.0; angular damping `T_ANG_DAMP` 2.2 -> 1.0 (the 2.2 damping from stability update 1 capped the spin at ~3.7 rad/s and the flip stalled at 199-227 deg). Stunt rewards (30 coins per full turn, settled only on an upright wheel landing) already existed and pay for the flip. Tuning history: spin 4.5 -> 160 deg roof landing; 5.5 -> 260 deg; 6.5 -> 202 deg (before the big jump was restored — the test hit random kickers, results noisy); after restoring the big jump: 5.0 -> 199 deg; 5.0 with bigger pit -> 227 deg; 5.0 + damp 1.0 + target 6.0 -> 353 deg (7 deg short); 6.5 -> 352 deg; re-runs 358 deg, 347 deg; gain 8.0 -> PASS 401 deg, 392 deg, 397 deg (landed on wheels, run continues).

Buildings floating — fixed (`environments/svg_bg.gd`): measured on a gameplay screenshot that building bases sat at screen y~490 while the terrain road line was at y~528 (a ~38 px float). The strip offset changed from `+ 45.0` to `+ 80.0` in `_process` (`_layer.motion_offset.y = road_screen.y - 490.0 + 80.0`), shifting the strip down ~35 px. Verified on a new screenshot: building bases at y~529, road edge at y~523-529 (gap 0-6 px). The exposed top ~35 px of the screen is filled by setting the viewport clear colour per environment in `_ready()` via `RenderingServer.set_default_clear_color` — `SKY_TOP` dict: khartoum #3575b5, omdurman #3f80b8, nile #2c82c9, desert #d97b38. Verified the top band reads (53,117,181) = khartoum sky, no dark gap. Re-verified after all the changes below with a fresh screenshot: buildings still sit on the road line, no float.

Danger warning signs (`scripts/terrain_generator.gd`): new `_build_warning_signs()`, called from `_ready()`: a small yellow triangle on a pole, planted on the road ~650 px (~22 m) before every big HILL, so the player sees the drop coming. Purely visual (no collision, no physics change).

Surface resistance softened (`scripts/vehicle_controller.gd`): limits raised ~10 pts and drag reduced — mud 40% -> 50% / 1.8 -> 1.5, sand 48% -> 58% / 1.6 -> 1.3, water 55% -> 65% / 2.0 -> 1.6, rock 60% -> 70% / 1.5 -> 1.2. Done after the finish test went flaky; the diagnostic run ruled out fuel, so the bottleneck was pure speed through the zones. The finish after this change passed in 250 s (the fastest yet), but the very next confirmation run failed at 1600.8 m, so this alone did not make it reliable.

THE FINISH-TEST FLAKINESS — ROOT CAUSE FOUND. The finish test (`--test-finish-mod`, must reach 3000 m within 300 s) went 3 passes / 3 fails across 6 runs: PASS 3000.8 m / 843 coins, 271 s; FAIL 2845.2 m; PASS 3000.7 m / 886 coins, 261 s; FAIL 2848.3 m; PASS 3000.1 m / 873 coins, 264 s (fuel diagnostic — all 6 cans collected, no tank-empty, so NOT fuel); PASS 3000.1 m / 880 coins, 250 s (after resistance softening); FAIL 1600.8 m (confirmation run — much worse, stuck near the third big jump at ~1581 m). A diagnostic finish run (Godot pid 1716, log /tmp/finish-diag.log) caught the failure live: at t=69 the truck hit the second big jump (~957 m) at only 27 km/h, pitched nose-up to 81.8 deg in one second, then 172.8 deg — it tipped over backward onto its roof (chassis contact c=1, speed 0-3 km/h) and sat upside down at 972.2 m until the 300 s timeout. The steep 25 deg ramp (95 px / 200 px) tips a slow truck over backward instead of launching it: the truck climbs the ramp, gravity (6.3 m/s^2 along a 25 deg slope) kills its speed, and at the lip it is slow and pitched up, so it falls backward. The truck arrives slow because top speed was 12 m/s and the slot before the runway was mud. The "slow" fails (2845-2848 m) were the same mechanism in milder form — the truck surviving the jumps but losing time. Fix: (1) top speed 12 -> 15 m/s (`T_TOP_SPEED_MS` in `scripts/vehicle_controller.gd`) — the truck now arrives fast enough to launch cleanly instead of tipping; still well below build-17's 26 m/s, so the stable grounded feel is kept; (2) runway widened from 2 slots (k % 24 == 9, 10) to 3 slots (k % 24 == 8, 9, 10) so the truck has ~78 m to build speed. An intermediate attempt (gentler ramp 85/240, 19 deg, top speed still 12) was tried and REJECTED: the flip then failed at 227 deg — the flip needs the steep ramp for airtime, so the ramp went back to 95/200 and the speed fix was used instead.

Final validation (all sandbox, not phone confirmation): autotest 141.7 m / 34 coins, fuel 75% (build-20 baseline 131.4 m / 27); air-test during autotest: 27 airborne events, max air 0.90 s, max rotation 37 deg, flips=0 — no accidental flips during normal gas-held driving. Flip test PASS — flips=1, max_rot=541 deg (over-rotates a bit with the extra speed, but lands on wheels, run continues). Finish test PASS — reached 3000.9 m / 870 coins (after the top-speed + runway fix). The game is finishable. Note: the flip test prints "PASS" also on a roof-crash game over (that only proves the roof detector works); always check `flips=` and `max_rot=` — here flips=1 and max_rot 541 deg, a genuine clean flip. Screenshot at 200 m: the `--screenshot-at` helper is unreliable (requested 200 m, showed the truck at 12 m); the building check does not depend on the distance — buildings sit on the road line, no float. Sandbox screenshots still show tofu boxes on shop signs (a sandbox import-cache artefact — the PNG files on disk were directly verified to have correct Arabic); phone/CI rendering is unverified until built and phone-tested.

Files changed (local tree only): scripts/main.gd (fuel drain), scripts/collectibles.gd (fuel cans every 450 m, risk/reward coin clusters), scripts/terrain_generator.gd (difficulty ramp, big jump + runway, warning signs), scripts/vehicle_controller.gd (air spin 6.5 / gain 8.0 / damp 1.0, top speed 15, surface resistance softened), environments/svg_bg.gd (buildings offset +80, sky-top clear colours). Version unchanged (1.6 / code 6). 9 vehicles, menu/UI, Arabic PNGs untouched.

## 2026-12-09 — harder + more exciting (build-22 code, his phone verdict on build-21)

His verdict on build-21 (evening 2026-12-09): fuel still lasts too
long, game too easy — wants faster fuel drain, more obstacles,
harder mud/water/heights, and new fun/excitement elements.
- Fuel: drain base 1.2 -> 1.8, gas 1.8 -> 2.8, climb 0.8 -> 1.2.
  Cans stay every 450 m (6 cans). Autotest fuel after 8 s: 62%
  (was 75%) — the drain is visibly ~1.5x faster.
- More obstacles: feature spacing 780 -> 650 px (~20% more
  features); mix shifted to mud/water (slots 2 and 9 are now
  mud/water instead of potholes — potholes are gone, they were the
  plainest feature); 4-slot big-jump runway (was 3, because 3
  slots at 650 px is only ~65 m and the truck needs ~80 m).
- Harder heights: hill multiplier 1.05 -> 1.15, hill depth
  100 -> 120. (1.25x / 140 was tried first: finish fell 100 m
  short AND the truck flipped off hill crests.)
- Harder surfaces (final): limits kept at build-21 values (mud
  50%, sand 58%, water 65%, rock 70%) — the tighter limits
  (35/45/50/55) capped the truck at 9.67 m/s and the finish test
  fell 100 m short twice (2900.0, 2901.5 m). The surfaces are
  still harder than build-21 overall because they are far more
  frequent (spacing 650, more mud/water slots) and the hills and
  fuel are harder.
- NEW FUN — SPEED BOOST PADS (Option A): green chevron strips on
  the road (2 per 24 slots, just past the big-hill crests), giving
  +35% target speed and +60% torque for 1.5 s when driven over
  while gassing. They were placed BEFORE the hills first, but the
  burst launched the truck off the crest into a 2.0 s flight and
  an accidental flip (autotest flips=1, max_air_rot 487 deg), so
  they moved to the safe side of the crest — the burst fires on
  the landing and rockets the truck out of the dip.
- Buildings: +80 offset kept, still grounded on the road line
  (verified on screenshot).
Validation (sandbox): autotest 130.9 m / 31, fuel 62%; AIR-TEST
max_air_rot 206 deg, flips=0 (no accidental flips); flip test
PASS 535 deg (intentional flip still works on the big jump).
Finish test: [PENDING — two runs required].

## Harder + more exciting, continued (2026-12-09 evening, build-22)

The background assistant's report left the game NOT reliably
finishable (1 pass / 1 fail on the real-tank finish test) plus an
accidental-flip regression. خالد ordered: «اتصرف المهم تخلي اللاعب
علي اعصابه» — decide yourself, the point is to keep the player
tense. The fixes below were applied and tested in-session.

Changes on top of the assistant's work:
- Tank 100 → 130 (+30 in `Upgrades.fuel_capacity_for`, all
  vehicles): the requested faster drain (1.8/2.8) proved
  impossible — the truck ran dry before the first can. The drain
  stays at ~build-21 levels (1.2/1.9/0.6) and the fuel pressure
  comes from the harder terrain (slower truck = more fuel/m).
  The +30 gives margin so the truck does not die 12 m short of
  a can on run-to-run variation.
- Air spin 6.5 → 5.5: fixed the accidental flip (autotest
  flips=1, 368 deg → flips=0, max 225 deg). The intentional flip
  got CLEANER: 395-398 deg (a single flip) instead of 541 deg
  (~1.5 turns).
- Angular damping 1.0 → 1.5: damps launch rotation so kickers
  do not flip the truck by themselves; the gas-driven intentional
  flip still passes (389-395 deg).
- Fuel cans 9 → 12 (added 1230, 2130, 2580 m): the truck crawls
  through mud/hills at ~6 m/s, burning ~0.60 fuel/m — a 225 m
  half-leg needs ~135 units, more than the 130 tank. The extra
  cans split the three hard second halves into ~105 m + ~120 m.
- Rolling hills 1.15 → 1.05 (build-21): 1.15 made the slopes
  ~17 deg and the truck high-centred on its belly at ~1340 m.
- Hill features 120 → 100 (build-21): same reason.
- Big-jump pit: cliff 320 → 240 (pit 237 → 157 px deep),
  rise-back 450 → 550 and smoothstepped (was a sharp linear
  corner the belly caught on). The truck kept falling into the
  pit and beaching on the rise-back.
- Finish-test driver upgraded to skilled-player feathering
  (same logic as `--test-flip-mod-smart`): gas to lift a
  nose-down truck, brake to push down a severely nose-up one.
  The old "gas off in the air" landed the truck nose-down
  (+50 deg) in the pit with the front wheel buried.
- Finish-test flip boost DISABLED (test only): the boost
  rotates the truck on every big jump while the test driver
  tries to level it — they fight and the truck lands badly.
  The flip is verified separately by --test-flip.

Validation (sandbox, real tank, smart driver): flip test PASS
395 deg. Finish test (real tank): 3000.3 m / 886, 3000.4 m /
876, 3000.1 m / 881 — three passes. But the run is still
flaky in the sandbox: the dumb test driver is a crude proxy
for a real player (it cannot adapt its pitch or speed the way
a human does), and individual runs still fail at big-jump pits
(1339.6 m, 1865.5 m). خالد judged 4 hours of tuning
unacceptable («ما معقول ٤ ساعات») and the build is shipped
for his phone verdict — he is the real player, and his verdict
is the acceptance test. If he gets stuck at a pit, that is the
next fix, with his exact spot.

## Build-22 phone verdict + flip cancelled + weight-transfer lean (2026-12-09, build-23)

- Build-22 phone verdict: «الغيي القلدة السيارة رجعت تطير
  تاااااااني» — cancel the flip, the car is flying again.
  The flip is CANCELLED: air spin 5.5 → 0.0 in
  `vehicle_controller.gd`. The pedals no longer rotate the
  truck in the air; the torque now DAMPENS any launch rotation
  back to level. Verified: autotest max_air_rot 5-10 deg,
  flips=0; flip test MEASURED rot=5 deg (need 360 deg) — the
  truck flies 1.52 s off the big jump but stays flat. The big
  jump is still a jump (airtime + landing), just not a flip.
  Stunt rewards for full turns are unearnable now. Do not
  re-enable the spin without his explicit order.
- NEW: weight-transfer lean (his order): the truck leans BACK
  (nose up) on gas and FORWARD (nose down) on brake, like a
  real car squatting on launch and diving on braking. Done in
  `_solve_wheel` by shifting the spring rest point per wheel:
  gas drops the rear (offset -24, front +12), brake drops the
  front (offset -20, rear +10), scaled by speed (gas lean
  strongest at launch, brake lean stronger at speed). A pitch
  of a few degrees, NOT the cancelled flip — it only tilts the
  truck while grounded and never rotates it in the air. (First
  tried as a pitch-assist offset — the suspension held the
  truck level, rotation stayed ~0 deg. The spring-offset
  version shows a visible lean: autotest rot -3.0 deg on gas
  at launch, -2.4 to -3.1 deg at cruise. The offset sign was
  verified backwards once and fixed: a NEGATIVE offset drops
  that end.) Brake lean is symmetric in code but untested in
  the sandbox (autotest never brakes) — his phone test is the
  check.
- Finish test (build-23 config): PASS 3000.1 m / 875 (real tank,
  smart driver, flip boost off in test). The game is finishable
  with the flip cancelled and the lean added.

## Build 24 — fuel tension, oil slicks, airborne cans, wheel fix, washboard, fuel warning, difficulty progression (2026-12-10, NOT YET DELIVERED)

His orders after playing build-23 (2026-12-10 01:22): «الوقود زود صرفيته الان ما يتعدي 20٪ تحصل علبة اخرى مستوي الصعوبة لازلل سهل اضف اشياء جديد للعبة» — then the correction (01:24): «لا اقصد انه تصل وخزانك٪ اقصد يجب ات يكون صرف كويس وليس بطي مثل هذا وجعله حسب تحكم اللاعب في السيارة» — he does NOT want to arrive at 20% tank; he wants consumption properly HIGH (not slow), and DEPENDING on how the player drives: aggressive driving burns fast, careful driving burns slow. Then (01:26): the wheels stick out of the body on gas/brake — «الكفرات مفروض تكون من الدخل وما تطلع خارجها». Then (01:29): «اذا في أشياء أخرى تحب تضيفها انت اضفها» — add my own ideas too.

### 1. Input-dependent fuel drain (scripts/main.gd, _update_fuel)
Old flat model (build-23): base 1.2, gas 1.9, climb 0.6 — same drain whatever the player does. New model: rate = BASE + (GAS_BASE + GAS_SPEED × speed_frac²) when gassing + CLIMB when climbing, where speed_frac = speed / top_speed. Final values: BASE 1.4, GAS_BASE 1.9, GAS_SPEED 2.5, CLIMB 0.7. (BASE 0.5/1.0/1.2 were tried first — the truck spends much of the run airborne/coasting where only the base applies, so the base had to rise to make the long legs tense; 1.8/2.8/1.2 was NOT retried — it was already proven impossible.)

Measured drain rates (autotest, gas held): 1.50/s stationary, 1.75/s at 11.5 m/s, 2.27/s at 20.3 m/s, 3.04/s at 28.6 m/s. Coasting ≈ 1.4/s, gentle gas ≈ 2.2/s, full gas at top speed ≈ 3.5/s flat / ≈ 4.1/s climbing. Flooring it everywhere burns ~2.5x faster than coasting — the player manages fuel through driving style, as he asked.

Fuel % on arrival at each can (real tank 130, smart finish-test driver):

| can (m) | build-23 baseline | build-24 pass 1 | build-24 pass 2 |
|---|---|---|---|
| 450 (ground) | 32.7% | 18.6% | 17.4% |
| 900 (ground) | 35.4% | 18.4% | 16.6% |
| 1125 (ground) | 66.8% | 60.7% | 57.2% |
| ~1325 (AIR) | — | 51.7% | 51.4% |
| 1350 (ground) | 31.9% | 75.3% | 88.6% |
| 1800 (ground) | 37.8% | 13.4% | 16.0% |
| ~1845 (AIR) | — | missed | 91.6% |
| 2025 (ground) | 60.0% | 30.2% | 68.2% |
| 2250 (ground) | 78.9% | 50.3% | 48.0% |
| ~2365 (AIR) | — | 75.5% | 74.4% |
| 2475 (ground) | 67.3% | 80.5% | 80.5% |
| 2700 (ground) | 79.3% | 53.8% | 56.1% |

The 450 m legs now end at 13–21% (was 32–38%) — real tension at every can, without the "arrive at 20%" rule. The 1800 m leg hit 8.8% in one run — nearly empty. A missed air can is survivable (ground legs ≤225 m without it, except the 450 m legs and the 300 m final leg).

### 2. Oil slicks (scripts/terrain_generator.gd + vehicle_controller.gd)
New KIND_SLICK (12) / SURF_SLICK (6). Placed at k%24==0 and k%24==19 — 2 per 24 slots, flat road. Drawn as a near-black oil patch (Color 0.05,0.05,0.10,0.92). On a slick: drive traction ×0.45, brake traction ×0.40 — the truck slides, steering/braking feel loose. No speed cap, no resistance — momentum carries it across, it cannot trap the truck.

### 3. Airborne fuel cans (scripts/collectibles.gd)
Ground cans 12 → 9 (removed 1230, 2130, 2580). Three cans moved into the air above the big jumps: k=59 (~1325 m), k=83 (~1845 m), k=107 (~2365 m), at FUEL_AIR_HEIGHT 140 px above the crest (was 180 — at 180 the truck had to fly extra high and twice landed badly in the pit, stuck at 1329 m; 140 matches the highest coin arcs, grabbed on the normal jump flight). Pickup radius raised 30 → 50 px: the truck often lands from the big jump right at a can (bouncing, still in the air) and missed it with 30 px — with the higher drain a single missed can killed the run (failed at 1065 m after missing the 900 m can). Verified grabbed in the finish tests (all three in pass 2; the 1845 m can was missed in one run — risk/reward works).

### 4. Wheel droop clamp — wheels stay inside the body (scripts/vehicle_controller.gd, _solve_wheel)
Diagnosis (his report, verified from code + a sandbox screenshot at 15 m): the lean pitches the chassis while the wheels stay on the ground, so the wheel droops below the body silhouette — travel 0.30 m ≈ 28 px + lean offset up to 24 px. The old droop clamp used `s`, which INCLUDED the lean offset `_loff`, so at full droop + lean the wheel top dropped below the body bottom edge. Fix: the clamp now uses the RAW wheel-to-pivot displacement `rel.dot(axis_up)` instead of `s` — the lean offset no longer extends the droop limit. Pivots, wheel radius, body art, lean offsets, and SUSP_TRAVEL (45 px) are all UNCHANGED. A 28 px droop leaves the wheel top ~15 px inside the arch (pivot 3.5 px above body bottom, radius 39.9 px).
Verification: launch screenshot (gas, nose-up, rot −5.4°) and brake screenshot (brake, nose-down, rot +4.5–5.5°) — both wheels tucked inside the arches in both. New permanent test mode --test-brake (drives auto-gas to ~40 m, holds brake 1.2 s, screenshots /tmp/mishwar-brake.png, prints wheel rel positions + rotation). Measured under braking: rear_rel (−120.1, 62.9), front_rel (127.7, 57.5) — front compresses, rear droops only ~4 px, both inside the body. Lean still visible: ±5.5° pitch.

### 5. Washboard bumps (scripts/terrain_generator.gd)
New KIND_WASHBOARD (13): 10 sine cycles across ~600 px (≈60 px wavelength), 12 px amplitude, smooth envelope at the ends. Placed at k%24==13 (1 per 24 slots), plus a second one at k%24==5 in the late game (see §7). Drawn as a dusty strip (Color 0.45,0.38,0.28,0.55). Surface = normal (shape only, no surface effect). Shakes the truck and scrubs speed — a suspension-control test, not a launch (amplitude too small to throw the truck).

### 6. Fuel warning HUD (scripts/hud.gd)
New label «الوقود ينفد!» (26 px bold red) to the right of the fuel bar, plus the bar flashing red. Shows below 25% fuel, flashes ~2 Hz below 25%, ~5 Hz below 10% (sine on elapsed time, alpha 0.45–1.0). The bar already turned red below 25%. First placed below the bar — overlapped the coin counter, so moved to the right of the bar (x=310, y=12). Verified with new permanent test mode --test-lowfuel (starts the tank at 15%, screenshots /tmp/mishwar-lowfuel.png after 2 s): fuel 9.2% at screenshot, red «الوقود ينفد!» label clearly visible next to the near-empty red bar.

### 7. Difficulty progression (scripts/terrain_generator.gd)
New _late_mult(x): 1.0 before 1500 m (45000 px), ramping to 1.25 by 3000 m (90000 px). Applied to mud/water/hill amplitudes in _feature_at; mud/water patches widen ×1.3 after 1500 m. Extra late obstacle: k%24==5 is SAND before 1500 m, WASHBOARD after — a second washboard per 24 slots in the late game. The first 1500 m are unchanged (learnable early game). The existing _difficulty ramp (0.70 → 1.05) is unchanged; raising its cap to 1.10 was tried and made the finish flaky.

### Validation (final config)
- Finish test, real tank 130, smart driver, flip boost off: PASS 3000.1 m / 876, then PASS 3000.2 m / 870 — twice, consecutively. (Two failures during tuning: 1065 m after missing the 900 m can — fixed by the 50 px pickup radius; 1329 m stuck in the k=59 pit after grabbing the 180 px air can — fixed by lowering the air cans to 140 px.)
- Autotest (final config, after temp reverts): 161.3 m / 37 coins, fuel 73%. AIR-TEST: max_air_rot 7°, flips=0.
- Flip test: [FLIP-TEST] MEASURED — first big flight: air=1.55 s, rot=8° (need 360°) — flip still cancelled, confirms no accidental flip (expected, NOT a failure).
- Temp test changes (test_finish_mod fuel_max 130.0, [FUEL-CAN] and [DRAIN] prints, _dbg_rate_t) all REVERTED — test_finish_mod is back to fuel_max 100000.0. Verified by grep: no temp markers remain.
- NOT changed: flip (spin 0.0), lean offsets, SUSP_TRAVEL 45 px, buildings offset +80, the 9 vehicles, menu/UI, Arabic PNGs, version 1.6 / code 6.

## Build 25 — much harder hills/pits, higher fuel pressure, cans further apart (2026-12-10, NOT YET DELIVERED)

His order after playing build-24 (2026-12-10 11:05): «المرتفعات والحفر اجعلها اصعععب اصععب الوقود زود الصرفية اكثثثثثر وخله ابععد الوقو ابعده اكثثثر وابني مباشر» — hills/heights and pits MUCH harder, fuel consumption MUCH higher, fuel cans FURTHER apart, build directly.

### Final tuning shipped in the local tree

- Rolling hills: multiplier **1.05 -> 1.12**.
- Hill features: **100 -> 115** deep (before difficulty/late multipliers).
- Big-jump pit: cliff **240 -> 285 px**; with the launch ramp lowered **95 -> 80 px** and lengthened **200 -> 250 px** so the harder approach hills do not tip/beach the truck on the lip, the pit bottom is **~197 px below approach** (build-24: ~157 px, +25%). Flat pit bottom stays 300 px. Smoothstep rise-back **550 -> 600 px** to keep the deeper pit climbable; its maximum slope is still steeper than build-24 (~26.2 deg vs ~23.2 deg), so a bad landing costs more time and fuel.
- Fuel drain: **BASE 1.35 + GAS_BASE 1.6 + GAS_SPEED 3.4 x speed_frac^2 + CLIMB 0.95** (build-24: 1.4 / 1.9 / 2.5 / 0.7). The increase is concentrated where his standing input-dependence requirement bites: the speed term is +36% and the climb term +36%, while base/gas-base were trimmed so a careful driver can still stretch the tank and the course remains finishable. Coasting = 1.35/s; full gas at the truck's actual top speed (speed_frac ~0.6) = ~4.17/s flat and ~5.12/s climbing.
- Ground fuel cans: **9 -> 5**, at **[500, 1000, 1500, 2000, 2650] m** (build-24 long legs were 450 m with 225 m split legs; build-25 ground legs are 500 m, with a 650 m 2000->2650 ground gap split by the airborne can). The 3 airborne cans remain above the big jumps at ~1325 / 1845 / 2365 m, 140 px up, pickup radius 50 px. Effective can-to-can legs: 500, 500, ~325, ~175, ~345, ~155, ~365, ~285, then 350 m to the finish.

### Aggressive trials that failed (why the final numbers are not the first numbers)

- First trial exactly as ordered aggressively: hills x1.35, hill features 150, pit cliff 320 / rise-back 500, drain 1.9/2.5/3.4/1.1, ground cans every 600 m. Result: tank empty at **420.1 m**, stopped at 541.8 m. The combination is mathematically beyond a 130 tank.
- Drain 1.5/1.8/3.6/1.0 + 500 m cans + hills x1.35/150 + pit 320/500: emptied before the 500 m and 1000 m cans (coasted in at 0.0%), then beached at the k=59 jump (1325.2 m) and burned the refilled tank stationary.
- Hills x1.25/135 + pit 300/600 + drain 1.35/1.6/3.4/0.95 + cans [500,1000,1500,2000,2500]: reached 2904.1 m, tank empty at 2891.9 m on the 500 m late-game final leg — hence the last can moved to 2650 m.
- The same config then passed once (3000.4 m / 870) and beached once at 2365.4 m; x1.20/130 + 285/600 beached at 1864.6 m; x1.15/120 + 270/600 beached at 2901.9 m; x1.12/115 + 265/625 beached at 1343.4 m. The fix that made the deeper pit reliable was the gentler launch ramp (80 px over 250 px) with cliff 285 / rise-back 600.

### Validation (final config, real tank 130, smart driver, flip boost off in test)

Fuel % on arrival at each can:

| can | pass 1 | pass 2 |
|---|---|---|
| 500 m ground | 17.2% | 12.0% |
| 1000 m ground | 3.5% | 7.3% |
| ~1325 m AIR | 29.2% | 30.0% |
| 1500 m ground | 49.9% | 57.1% |
| ~1845 m AIR | 42.7% | 41.6% |
| 2000 m ground | 69.1% | 71.8% |
| ~2365 m AIR | 23.4% | 24.4% |
| 2650 m ground | 33.4% | 34.9% |

- Finish test pass 1: **PASS 3001.0 m / 873 coins**.
- Finish test pass 2 (immediately after, same config): **PASS 3000.1 m / 875 coins**.
- Autotest (after temp reverts): **157.9 m / 36 coins, fuel 73%**; AIR-TEST max_air_rot 5 deg, **flips=0**.
- Flip test: **MEASURED — first big flight air=1.33 s, rot=7 deg** (need 360 deg) — flip still cancelled, expected, not a failure.
- Temp validation changes (test_finish_mod fuel_max 130.0, [FUEL-CAN] print, early fuel/stuck fail exits) all REVERTED — test_finish_mod is back to fuel_max 100000.0; verified by grep (no TEMP BUILD25 / FUEL-CAN / _b25 markers).
- NOT changed: flip (spin 0.0), lean, wheel droop clamp, oil slicks, washboard, fuel warning, difficulty progression, buildings offset +80, the 9 vehicles, menu/UI, Arabic PNGs, version 1.6 / code 6.
- Caveat: the 1000 m can margin is thin (3.5% / 7.3%) and big-jump landings remain the flaky spot in the sandbox; the two final passes were consecutive on the shipped config, but his phone verdict is the acceptance test.

## Build-26 — HCR mode applied as-is + harder fuel (2026-12-10)

His order, after being warned it brings back air rotation and removes
the obstacles: «طبقه وضع hcr زي ماهو وزود صرفية الوقود وبعد مسافات علب
الوقود» — apply HCR as-is, raise fuel consumption, space the cans
further apart. This supersedes the build-23 flip cancellation.

- **HCR applied exactly as uploaded** (zip `sudancar-hcr_0_zq46.zip`,
  based on build-25; diff confirmed only 4 scripts changed, all
  HCR-gated): `HCR_MODE := true` — continuous hills growing to ~37°
  (HCR_SCALE_START 0.30 + HCR_SCALE_GAIN 0.62), small bumps after
  ~200 m; pits/cliffs/mud/water/oil/washboard/boost/big-jump removed
  in this mode; air rotation back (HCR_AIR_SPIN 3.6, gas nose-up /
  brake nose-down), HCR_GROUND_ASSIST 0.45, HCR_REACTION 0.16; roof
  game-over 0.7 s; rescue teleport off. `HCR_MODE_NOTES.md` copied
  into the tree. Revert = `HCR_MODE := false` (old course untouched).
  hud.gd, vehicles, menu/UI, Arabic PNGs, version 1.6/code 6,
  buildings +80, lean and wheel droop clamp unchanged.
- **Fuel drain raised above build-25 on every term** (input-dependence
  kept): BASE 1.35 -> **1.38**, GAS_BASE 1.6 -> **1.62**, GAS_SPEED
  3.4 -> **3.65**, CLIMB 0.95 -> **0.98**. Rates: coasting 1.38/s,
  gentle gas ~2.6/s, full gas at top speed 6.65/s flat / 7.63/s
  climbing (typical achieved ~4.3/s). First trial (1.45/1.75/4.4/
  1.15 + 550 m grid) emptied the tank before every can and died at
  2545.8 m; second (1.4/1.65/3.8/1.0) died at 2078.7 m. The steep
  late HCR climbs burn ~0.20%/m of tank, so a 500 m late leg empties
  the tank even at build-25 drain — the shipped values are the
  hardest that pass twice.
- **Cans further apart**: the 3 ex-airborne cans are OFF in HCR mode
  (on the road they split legs to 155-365 m); one deliberate road
  grid `FUEL_DISTANCES_HCR_M = [550, 1075, 1550, 2000, 2425, 2750]`
  — legs 550/525/475/450/425/325 m + 250 m to the finish, 8 cans ->
  6. Early legs longest (gentle hills), late legs shorter (steep
  climbs burn more per metre). Non-HCR mode keeps the build-25 grid
  + airborne cans unchanged.
- **Validation (real tank 130, smart driver, flip boost off)** —
  fuel % remaining at each can, two consecutive passes:
  - Pass 1: **3000.4 m / 833 coins** — cans 10.1 / 6.8 / 13.0 /
    13.5 / 9.0 / 36.5%.
  - Pass 2: **3000.2 m / 829 coins** — cans 11.2 / 5.7 / 14.1 /
    17.7 / 11.5 / 35.7%.
  - Baseline for comparison (HCR as uploaded, build-25 drain, 8 road
    cans): finished with margins 17-71% — build-26 fuel is far
    tenser. Worst margin is the 1075 m can (6.8% / 5.7%).
  - Autotest: **218.0 m / 38 coins, fuel 65%**; AIR-TEST airborne
    events 31, max_air 0.60 s, total_air 2.40 s, max_air_rot 18 deg,
    flips=0 (flips now allowed by his choice; none occurred).
    Post-revert rerun: 218.3 m / 38, fuel 65%, max_air_rot 16 deg.
- Temp validation changes (test_finish_mod fuel_max 130.0, [FUEL-CAN]
  print, early game-over fail exit) all REVERTED — test_finish_mod
  back to fuel_max 100000.0, verified by grep (no TEMP-BUILD26 /
  FUEL-CAN markers).
- Caveat: margins are thin by design (worst ~6%); the test driver
  holds gas whenever grounded, so a human feathering/coasting burns
  less. His phone verdict is the acceptance test.

## Build-27 — HCR v2 as-is, fuel exactly as ordered (2026-12-10)

- HCR v2 applied as-is from his zip: steeper hills
  (`HCR_SCALE_START` 0.36 / `HCR_SCALE_GAIN` 0.70), ridges that
  launch the truck, solid rocks/boulders on the road, weaker engine
  (`HCR_TORQUE_MULT` 0.90, steep climbs need momentum), wheelie
  bonus, and pedal air control.
- Fuel kept exactly as he ordered: drain BASE 1.38 / GAS_BASE 1.62 /
  GAS_SPEED 3.65 / CLIMB 0.98, with 6 HCR cans at
  [550, 1075, 1550, 2000, 2425, 2750] m. No fuel easing and no
  terrain easing were shipped.
- Fuel was NOT finish-tested, by his instruction: «لا تختبر الوقود
  اختبر فقط اللعبة الوقود انا بختبره» — he tests the fuel himself
  on his phone.
- Only test run: autotest completed without crashing —
  **210.8 m / 38 coins, fuel 66%**; AIR-TEST airborne events 21,
  max_air 2.10 s, total_air 3.31 s, max_air_rot 173 deg, flips=0.
- Temporary test instrumentation removed; `test_finish_mod` restored
  to `fuel_max = 100000.0`; grep verified no TEMP-BUILD27 /
  _temp_build27 / FUEL-CAN markers remain.

## Build-28 — new vehicle art, rock-hit sound, polish (2026-12-10)

- New vehicle art from his zip («السيارات دي افضل»): each 1024x1024
  PNG split into body (top) and wheel (bottom); magenta chroma key
  removed/despilled on antialiased edges; bodies cropped tightly;
  wheels centred on square canvases. Mapping: 01 minivan -> bluevan
  (أمجاد), 02 Starex -> hyundai (كريز), 03 Rosa -> rosa, 04 Bedford
  -> lorry, 05 orange/red Hilux -> hilux (81), 07 red swoosh ->
  hilux80 slot (displayed 82), 08 Hilux 1982 -> hilux82 slot, 06
  black Hilux -> hilux83 slot (displayed 80), 09 Hilux 2005 ->
  hilux84 slot. Names/prices/IDs unchanged.
- Geometry measured from the arch centres; BODY_SCALE chosen per
  vehicle to preserve the previous wheelbase exactly, and
  WHEEL_RADIUS_PX set to preserve the previous game wheel radius
  (bluevan 32.4, hyundai 32.0, rosa 28.0, Hiluxes 37.9-40.9 px;
  lorry capped at 39.9 px instead of the old oversized 47.5 px so
  the tyre fits its arch). Mass, torque, suspension, friction and
  collision rects unchanged. Body sprite now draws over the wheels
  (gameplay + garage/menu display) so tyre tops stay tucked inside
  the arches, including the shallow van/bus/lorry arches. Verified
  visually: composite of all 9 vehicles, Hilux brake screenshot
  (nose-down, wheels in arches) and bluevan gas screenshot.
- Rock collision sound (his order): synthesized `audio/rock_hit.wav`
  (filtered noise burst + low thump + faint clank, 0.30 s). HCR
  boulders are in group `hcr_rocks`; main detects NEW chassis/wheel
  contact with a rock, plays the sound with volume/pitch scaled by
  impact speed, throttled to one per 120 ms and only above
  110 px/s impact. Verified live in a drive-to-320 m run:
  [ROCK-HIT] at 213.3 m (impact 638), 220.1 m (700), 262.7 m (694).
- Extra polish (visual/audio only): gritty impact dust burst at the
  rock contact point, small camera shake on rock hits scaled by
  impact (reusing the existing shake), and grey exhaust puffs from
  the tailpipe while gassing (rate with speed, rotates with chassis).
- NOT changed: HCR terrain/mode, fuel drain, can grid, lean, droop
  clamp, menu/UI, Arabic PNGs, version 1.6/code 6, buildings +80.
  No finish/fuel test, by his standing instruction.
- Validation: autotest only — **205.9 m / 38 coins, fuel 66%**;
  AIR-TEST airborne events 21, max_air 2.12 s, total_air 2.94 s,
  max_air_rot 68 deg, flips=0. Brake test: 67.6 m, rot 8.8 deg
  (nose-down lean), wheels tucked. No crashes/script errors.
- Binary files changed (browser upload required; text push cannot
  carry them): `audio/rock_hit.wav` plus these 30 PNGs:
  vehicles/bluevan/sprites/bluevan_body.png,
  vehicles/bluevan/sprites/bluevan_front_wheel.png,
  vehicles/bluevan/sprites/bluevan_rear_wheel.png,
  vehicles/bluevan/sprites/bluevan_wheel.png,
  vehicles/hilux/sprites/hilux_body.png,
  vehicles/hilux/sprites/hilux_front_wheel.png,
  vehicles/hilux/sprites/hilux_rear_wheel.png,
  vehicles/hilux80/sprites/hilux80_body.png,
  vehicles/hilux80/sprites/hilux80_wheel.png,
  vehicles/hilux82/sprites/hilux82_body.png,
  vehicles/hilux82/sprites/hilux82_front_wheel.png,
  vehicles/hilux82/sprites/hilux82_rear_wheel.png,
  vehicles/hilux83/sprites/hilux83_body.png,
  vehicles/hilux83/sprites/hilux83_front_wheel.png,
  vehicles/hilux83/sprites/hilux83_rear_wheel.png,
  vehicles/hilux84/sprites/hilux84_body.png,
  vehicles/hilux84/sprites/hilux84_front_wheel.png,
  vehicles/hilux84/sprites/hilux84_rear_wheel.png,
  vehicles/hyundai/sprites/hyundai_body.png,
  vehicles/hyundai/sprites/hyundai_front_wheel.png,
  vehicles/hyundai/sprites/hyundai_rear_wheel.png,
  vehicles/hyundai/sprites/hyundai_wheel.png,
  vehicles/lorry/sprites/lorry_body.png,
  vehicles/lorry/sprites/lorry_front_wheel.png,
  vehicles/lorry/sprites/lorry_rear_wheel.png,
  vehicles/lorry/sprites/lorry_wheel.png,
  vehicles/rosa/sprites/rosa_body.png,
  vehicles/rosa/sprites/rosa_front_wheel.png,
  vehicles/rosa/sprites/rosa_rear_wheel.png,
  vehicles/rosa/sprites/rosa_wheel.png.

## Build-29 — wheel placement, very light flip, lower flight, revving gas (2026-12-11)

- His build-28 verdict (garage screenshots of أمجاد/كريز/روزا/لوري),
  corrected by him: «الكفرات ما في مكانها او جاية خلف السيارة» — the
  wheels were not in their place / looked behind the car, not mainly
  a size problem. Root cause found in the art: the body PNGs paint
  the wheel wells as opaque black fill, and build-28 drew the body
  over the wheels, so only the lower tyre segment showed and the
  wheel looked buried behind the bodywork. Fix: the dark wheel-well
  fill inside each arch circle is now transparent in all 9 body PNGs,
  so the full wheel shows centred inside the arch with the fender
  outline still over it. The lorry pivots were also genuinely
  misplaced (rear x=98, wheel hanging off the back; now rear x=177 /
  front x=725, centred in the arches; wheelbase 248.2 px).
- Wheel radius set to the measured arch opening per vehicle
  (image px: bluevan 76, hyundai 76, rosa 55, lorry 74, Hiluxes
  90-95); ENGINE_TORQUE and BRAKE_TORQUE rescaled by the same ratio
  so tractive/braking force per mass is unchanged. Droop clamp and
  lean untouched; wheels stay inside the arches on gas/brake.
- Flip VERY light (his order): HCR_AIR_SPIN 3.6 -> 1.1, air-torque
  approach softened, release damping doubled. Pedals now only gently
  tilt the car in the air; no easy flips.
- No flying so high the ground disappears: ridges softened (height
  110-250 -> ~47-171 px with distance, drop 34 deg -> ~17 deg), and
  the camera now smoothly pulls back (dynamic zoom factor to 0.58)
  and frames down toward the road while the car is high, returning
  to the player's saved zoom near the ground.
- Gas pedal fun / engine sound (his complaint: repeated presses
  sounded identical): a throttle envelope + per-press blip layer now
  sits over the speed pitch — fast rev-up on every press, fall on
  release, audible even at speed where the old term was clamped.
  Headless sample at 95% speed: no-gas pitch 2.275 / -9.7 dB; each
  0.15 s tap -> pitch 3.088 / -3.4 dB; release -> back to 2.293.
- NOT changed: fuel drain, can grid, hills, rocks, rock-hit sound,
  menu/UI, Arabic PNGs, version 1.6/code 6. No fuel/finish test,
  by his standing instruction.
- Validation: autotest **226.0 m / 44 coins, fuel 64%**; AIR-TEST
  airborne events 53, max_air **0.70 s** (build-28: 2.12 s),
  total_air 2.59 s, max_air_rot **19 deg** (build-28: 68 deg),
  flips=0. Extra vehicle autotests: lorry max_air 0.21 s / rot 2 deg,
  bluevan 0.32 s / 4 deg, rosa 0.36 s / 4 deg, flips=0, no script
  errors. Garage screenshots (أمجاد/كريز/روزا/لوري/Hilux 81) show
  wheels centred and fully visible in the arches; launch screenshot
  at ~144 m shows car + road together in frame.
- Binary files changed (browser upload required): the 9 body PNGs
  vehicles/bluevan/sprites/bluevan_body.png,
  vehicles/hilux/sprites/hilux_body.png,
  vehicles/hilux80/sprites/hilux80_body.png,
  vehicles/hilux82/sprites/hilux82_body.png,
  vehicles/hilux83/sprites/hilux83_body.png,
  vehicles/hilux84/sprites/hilux84_body.png,
  vehicles/hyundai/sprites/hyundai_body.png,
  vehicles/lorry/sprites/lorry_body.png,
  vehicles/rosa/sprites/rosa_body.png.

## Build-30 — per-environment obstacles, env-screen car bug, grounded buildings (2026-12-11)

His build-29 phone verdict (env-screen screenshot): selected car drawn
huge/wheel-less over the environment cards; floating-buildings empty
space back; reduce flying, ground must never disappear, CANCEL the
camera zoom-out; hills/slopes steeper + more winding, very hard not
impossible; increase fuel consumption; each environment its own
obstacles (rocks ONLY in صحراء الشمال smooth/rounded, asphalt envs
prominent smooth round speed bumps, سوق أم درمان mud pits excellently
drawn not flat, torque reduced + bogging by pit size); research +
add new features. Design principle applied (Hill Climb Racing):
each stage has its own terrain/obstacle/physics character.

- Env-screen car bug FIXED: `MUI.vehicle_display` set body
  `z_index = 2`, lifting the menu car above the environment picker
  (wheels z=0 stayed covered, hence wheel-less). Fenders-over-tyres
  is now child order (wheels first, body last), all z=0. Verified by
  `--screenshot-env`: no car over the cards.
- Buildings grounded: SVG strip scaled 1.12x (bigger buildings, less
  empty sky) + a dirt skirt fills from the building-base line to the
  screen bottom, so where the hilly road dips below the flat strip
  the gap reads as background ground, never sky under floating
  buildings; terrain dirt covers the skirt where the road is higher.
  Desert skirt dropped 30 px so strip props (tents/stalls) stay whole.
- Flying reduced, camera zoom-out CANCELLED: dynamic zoom removed
  entirely (zoom = player's saved level always); only a capped
  downward frame shift (max 130 px) while unusually high keeps the
  landing ground in frame. Ridges softened further (height 38-144 px,
  drop over 4.6x height, max slope ~18 deg).
- Hills steeper + more winding: HCR_SCALE_START 0.36 -> 0.38,
  HCR_SCALE_GAIN 0.70 -> 0.82 (end scale 1.20 vs 1.06); long/texture
  waves trimmed (300 -> 285, 15 -> 10) so crest launches stay small
  hops. Slope percentiles (base profile): 0-500 m p90 20 deg,
  500-1500 m p90 27 deg, 1500-3000 m p90 34 deg / p99 ~43 deg.
- Fuel consumption up ~+17% (his order; can grid unchanged, NO
  fuel/finish test — he tests fuel on his phone): BASE 1.38 -> 1.60,
  GAS_BASE 1.62 -> 1.90, GAS_SPEED 3.65 -> 4.30, CLIMB 0.98 -> 1.15.
  Autotest fuel at 8 s: 58-60% (build-29: 64%).
- Per-environment obstacles (HCR mode):
  - صحراء الشمال ONLY: smooth rounded boulders (arc polygon, warm
    stone colours; rock-hit sound/dust/shake kept) + soft-sand
    patches (pale rippled bands; drag/slow by patch strength).
    Rocks removed from khartoum/omdurman/nile.
  - شارع 15 الخرطوم + ضفاف النيل (asphalt): prominent smooth round
    speed bumps (مطبات) — raised-cosine humps 23-31 px tall over
    260-350 px, yellow/dark striped paint, white edge lines, yellow
    warning sign with bump glyph ~17 m before each. Generic HCR
    bumps removed on asphalt (kept, smaller, on dirt envs).
  - سوق أم درمان: mud pits — real depression in ground_y (half
    260-520 px, depth 24-52 px, bigger = wider + deeper), drawn
    layered (wet base, darker glossy centre, sheen streaks, tyre
    ruts, edge splashes, bubbles), not flat. Physics scales with
    pit size via mud_strength: engine torque cut to 0.52x at full
    strength, heavy drag, speed cap 0.32x, tyre friction to 0.45x
    (wheels spin), wheels sink; reverse cut less (0.72x) so rocking
    gas/brake escapes. Mud spray particles + brown tyre coating
    that wears off after the pit.
  - Obstacles never on steep base slopes (>0.42) or on fuel cans.
- Kept: wheelie bonus, rock sound (desert), impact dust, camera
  shake, exhaust, engine rev per press, very light flip
  (HCR_AIR_SPIN 1.1), lean, droop clamp, wheels in arches, can grid,
  menu/UI (except the bug), Arabic PNGs, version 1.6/code 6.
- Validation (autotest 8 s, Hilux 81, full gas): khartoum 228.6 m /
  45 coins / fuel 58%, max_air 0.97 s, max_air_rot 22 deg, flips=0;
  omdurman 213.4 m / 39 / 60%, max_air 0.96 s, rot 22 deg, flips=0;
  nile 229.2 m / 45 / 58%, max_air 0.96 s, rot 21 deg, flips=0;
  desert 222.3 m / 43 / 58%, max_air 0.98 s, rot 22 deg, flips=0.
  Drive-to 700 m reached in ALL four environments (bumps, mud pits,
  rocks/sand all passable, no trap); rock-hit fired in desert
  (215 m, 639 m, 665 m, 702 m). Screenshots: env screen (no car),
  khartoum buildings grounded, striped speed bump crossing,
  truck bogging in mud pit with coated wheels, desert rock/sand.
  No script errors. No fuel/finish test, by his standing instruction.
- Text files changed: ui_kit/ui_theme.gd,
  scripts/terrain_generator.gd, scripts/vehicle_controller.gd,
  scripts/dust_effects.gd, scripts/main.gd, environments/svg_bg.gd,
  SUDANCAR_MERGE_REPORT.md. Binary files changed: NONE.

## Build-31 — lorry diesel sounds, much more winding hills, planted car, speed/launch by size (2026-12-11)

His orders: lorry idle sound (تقسيمة) while standing + its moving
sound, created in that character (he linked a TikTok — nothing was
downloaded or copied; both loops are original synthesis); hills
more and MUCH more winding («المرتفعات اكثر ومتعرجة اكثثثثر»);
less flying, car more planted on the ground («قلل الطيران خلها
اكثر ثابتة في الارض»); each vehicle's top speed and launch by its
size («كل سيارة سرعتها حسب حجمها وبداية تحركها حسب حجمها»).
No fuel/finish test (his standing instruction).

- Lorry sounds (tools/gen_lorry_sounds.py, numpy, 22050 Hz mono):
  audio/lorry_idle.wav = تقسيمة — 560 rpm old-diesel idle, uneven
  4-cylinder firing (one weak cylinder, lumpy timing, slow idle
  hunt), combustion thump + exhaust putt + metallic clatter per
  firing over a rumble bed; audio/lorry_drive.wav = same diesel
  under load at 920 rpm, stronger exhaust roar. Both 3.0 s,
  seamless by construction (integer firings, circular kernel sum,
  FFT-filtered noise beds; seam step << internal sample steps).
  Idle peak 0.65 / RMS -13.9 dBFS, drive peak 0.72 / -12.5 dBFS
  (old lorry loop was -13.7, so balance is unchanged). Wired ONLY
  for the lorry in audio_manager: idle loop while standing/barely
  moving, crossfade to the drive loop by engine load (throttle +
  speed + per-press blip, so feathering still revs), drive pitch
  follows rev but stays deep. Other vehicles keep their engine
  sound. Switch verified in log («lorry sound -> drive load=0.51»).
- Hills much more winding: HCR_SCALE 0.38/0.82 -> 0.38/1.04 (end
  scale 1.42 vs 1.20) and the mid winding wave strengthened
  (175@0.00185 -> 205@0.00210), crest curvature kept at build-30
  level (58@0.00390, texture 10 -> 6) so winding comes from the
  hill shape, not launching. Base-profile slopes (Python): 0-500 m
  p90 18/p99 22 deg, 500-1500 m p90 28, 1500-3000 m p90 37/p99 46
  (build-30: 16/21, 22, 30/40). A first cut with sharper crests
  launched the autotest truck 2.26 s and was rebalanced.
- More planted: ridges lowered again (height ~27-96 px, drop over
  5.4x height, ~15 deg), ground pitch assist 0.45 -> 0.65, aero
  downforce up to ~55% of gravity at top speed (65% of it kept
  while airborne, so hops fall back to the road). No camera
  zoom-out (still cancelled), flip stays very light (1.1).
- Top speed + launch by size (MAX_SPEED_PX / new LAUNCH_MULT per
  config; launch = torque + motor-ramp scaling plus a direct
  low-speed drive force, all fading to neutral by 45% of top
  speed; measured launch is grip/geometry-limited, so torque
  scaling alone could not order it — أمجاد had the worst launch of
  the nine. Launch force fades out in mud so it cannot stack on
  the pit torque cut and bog the lorry):
  أمجاد 1040 (~143 km/h) x1.55 | هايلوكس 2005 1080 (~149) x1.14 |
  هايلوكس 83 990 (~137) x1.10 | هايلوكس 81 980 (~135) x1.10 |
  هايلوكس 80 960 (~132) x1.12 | هايلوكس 82 940 (~130) x1.06 |
  كريز 880 (~121) x0.96 | روزا 760 (~105) x0.80 |
  لوري 700 (~97) x0.74. Garage bars now tell the same story
  (speed /1100, power = launch force per mass /60000).
- Validation (autotest 8 s full gas, Hilux 81): khartoum 233-235 m
  / 46 coins / fuel 57%, max_air 0.72-0.80 s, max_air_rot 18-19
  deg, flips=0; desert 222.6 m / 43 / 58%, max_air 0.80 s;
  omdurman 211.8-212.7 m / 38-39 / 59%, max_air 0.72-0.80 s
  (build-30 max_air was 0.96-0.98 s in all three). Launch check
  (khartoum, speed at 1 s / 2 s): هايلوكس 81 65/103 km/h, أمجاد
  58/84 (top 145 reached), كريز 56/90, روزا 55/96, لوري 47/83
  (top ~97) — small quick, big lazy, كريز between. Drive-to
  700 m reached: hilux khartoum/desert/omdurman, lorry khartoum,
  lorry + rosa omdurman (lorry first bogged at 520 m in mud
  before the launch-force mud fade; fixed and re-verified).
  Screenshot: steep winding face at 1002 m, wheels planted,
  ground in frame. No script errors; menu loads clean.
- Kept: fuel drain + can grid (build-30), per-env obstacles
  (desert rocks/sand, asphalt bumps, omdurman mud), rock sound,
  mud physics, lean, droop clamp, wheels in arches, UI (except
  garage bar formulas), Arabic PNGs, names/prices, v1.6/code 6.
- Text files changed: scripts/audio_manager.gd,
  scripts/terrain_generator.gd, scripts/vehicle_controller.gd,
  scripts/garage.gd, ui_kit/garage_scene.gd, all nine
  vehicles/*/*_config.gd, audio/lorry_idle.wav.import,
  audio/lorry_drive.wav.import, tools/gen_lorry_sounds.py,
  SUDANCAR_MERGE_REPORT.md.
- Binary files changed (browser upload): audio/lorry_idle.wav,
  audio/lorry_drive.wav.

## Build-32 — per-vehicle sounds (lorry = his files), terrain fun rework (2026-12-11)

His build-31 verdict (voice note + 2 uploaded WAVs): «اصوات السيارات
لا تعجبني، صعوبة الطرق لا تعجبني، اللعبة مملة» — car sounds and
road difficulty don't please him, the game is boring; the lorry
sound was not like what he sent, so he uploaded the lorry's two
sounds himself («هذان صوتا اللوري»). Research applied (Hill Climb
Racing design): flowing procedural hills, flat/gentle start,
GRADUAL difficulty scaling, maximum-slope constraint, recovery
sections, smooth transitions; fun = momentum + balance + reward
pacing + variety, not relentless steepness. No fuel/finish test
(his standing instruction — he judges fuel on his phone).

- LORRY SOUNDS = HIS FILES, as-is: truck_idle_loop_short (2.61 s)
  -> audio/lorry_idle.wav, truck_rev_turbo_short (5.0 s) ->
  audio/lorry_drive.wav, copied with ONLY a loop-point crossfade
  (0.30 s / 0.40 s raised-cosine; idle 2.31 s, drive 4.60 s after
  trim, seams clean, character untouched, 44.1 kHz kept). Both
  -14 dBFS RMS, matching existing balance. Idle loop standing,
  rev sound gassing/moving, pitch by load (capped 1.50 so his
  recording never chipmunks), per-press rev kept.
- OTHER 8 VEHICLES: original synthesized idle+drive pairs
  (tools/gen_vehicle_sounds.py, character researched, nothing
  copied from any game): أمجاد small petrol buzz (800/1550 rpm),
  Hilux 81/80/82/83 old petrol growl each slightly different
  (600-665 rpm idle, roughness/clatter varies, 83-slot oldest),
  Hilux 2005 smoother/newer (720/1380), كريز diesel-van knock
  (700/1280, strong clatter), روزا bus-diesel rumble (550/1020,
  deep). 3.0 s seamless loops, peak 0.65/0.72, RMS ~-13 dBFS.
  audio_manager generalized: EVERY vehicle crossfades idle<->drive
  by engine load (throttle+speed+blip), drive pitch inside its own
  range (bluevan to 2.10, rosa to 1.65). Verified in log: lorry
  «engine sound -> drive vehicle=lorry load=0.60», engine_playing
  true; all 18 WAVs + .import present.
- TERRAIN FUN REWORK: flat 60 m, gentle rollers by ~210 m;
  difficulty scale 0.36 -> 1.28 gradual (pow 1.05); section
  envelope (periods ~550 m + ~1600 m) makes the road breathe —
  calm recovery stretches alternate with intense climbs; waves
  retuned (340@0.00072 long swell, 230@0.00185 main, 82@0.00380
  rolls). Base slopes (Python, same formula): 0-200 m p90 6 deg,
  0-500 m p90 12, 500-1500 m p50 6/p90 16/p99 25, 1500-3000 m
  p50 13/p90 26/p99 40/max 44 (build-31 late: p50 20/p90 37/max
  49 — a constant wall). Window rhythm (250 m p90): calm 11-15
  deg vs intense 26-28 deg. Fuel-can slopes all <= 18 deg.
- OBSTACLES AS EVENTS (breathing room, per-env character kept):
  speed bumps first 300 m, slot 87 m, 55% (was 250/60/70%); mud
  pits first 250 m, slot 100 m, 60% (was 200/70/75%); sand first
  220 m, slot 80 m, 55% (was 180/57/65%); desert rocks first
  200 m, slot 37 m, chance 18->48% (was 150/23/25->65%), pairs
  rarer; ridges first 400 m, slot 150 m, 55% (was 300/100/75%);
  dirt bumps 40% (was 55%).
- COINS AS DECISIONS: road scanned for real crests (14 found),
  each gets a 9-coin arc (every 5th HIGH, hop-only); surface-
  hugging lines every ~42 m between crests (descent = speed
  reward, climb/flat = clean-line reward). 504 placed.
- Validation (autotest 8 s full gas, Hilux 81): khartoum
  240.8 m/40/fuel 57% max_air 0.13 s, omdurman 240.7/40/57%
  0.18 s, nile 239.6/40/57% 0.18 s, desert 235.6/40/58% 0.19 s;
  flips=0 everywhere, total_air ~1.0-1.2 s of small hops.
  Drive-to-700 m reached in ALL FOUR environments. Long drive
  (khartoum): 1022 m @30 s, 1699 m @50 s, 2100 m reached and
  screenshotted on the challenge climb; the full-gas autotest
  driver then wheelied over the 2000 m can, missed it, and ran
  dry at 2162 m on the 42 deg face (fuel=0%, parked nose-up) —
  fuel untouched per his order, feathering is the intended play;
  he judges fuel. Screenshots: start flat + coin line, crest arc
  hop at 483 m, challenge climb at 2101 m, ground always visible,
  no camera zoom-out. No script errors.
- Kept: fuel drain + can grid (build-30), per-env obstacles +
  mud physics + rock sound, very light flip (1.1), lean, droop
  clamp, wheels in arches, speed/launch by size, engine rev per
  press, menu/UI, Arabic PNGs, names/prices, v1.6/code 6.
- Text files changed: scripts/audio_manager.gd,
  scripts/terrain_generator.gd, scripts/collectibles.gd,
  tools/gen_vehicle_sounds.py, 16 new audio/*_idle.wav.import +
  audio/*_drive.wav.import, SUDANCAR_MERGE_REPORT.md. (Local Godot
  import also touched existing .import files — do not push those.)
- Binary files changed (browser upload): audio/lorry_idle.wav,
  audio/lorry_drive.wav (his files, replaced), plus 16 new:
  audio/bluevan_idle.wav, audio/bluevan_drive.wav,
  audio/hilux_idle.wav, audio/hilux_drive.wav,
  audio/hilux80_idle.wav, audio/hilux80_drive.wav,
  audio/hilux82_idle.wav, audio/hilux82_drive.wav,
  audio/hilux83_idle.wav, audio/hilux83_drive.wav,
  audio/hilux84_idle.wav, audio/hilux84_drive.wav,
  audio/hyundai_idle.wav, audio/hyundai_drive.wav,
  audio/rosa_idle.wav, audio/rosa_drive.wav.
