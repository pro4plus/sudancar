# FIXES3 — Mishwar Sudan: quality round (upgrades tab, camera, HCR feel, all nine vehicles redrawn) — 2026-12-05

**Status: complete and verified (fresh re-runs by the verifier, 2026-12-05 ~17:00–17:10 Riyadh).
Preview only — nothing was deployed.** `~/workspace/mishwar-sudan-web-br.zip`
(23,304,091 B, 2026-12-05 14:43) and `~/workspace/mishwar-sudan-deploy/` were
NOT touched. The web export went to the project's own `web-export/` only.

This is the single consolidated report for the FIXES3 round. It merges:

- `FIX3_REPORT.md` (agent 1 — upgrades tab, camera, menu legibility, HCR feel),
- `FIX3_VEHICLES_REPORT.md` (agent 3 — Hyundai, blue van, Rosa, lorry, donkey
  cart redraws; that file is preserved as-is, NOT overwritten),
- the Hilux 80/82/83 redraws (agent 2 — no separate file was written; details
  from the task brief, verified against the configs and sprites on disk),
- the verifier's fresh verification matrix (all numbers below are fresh runs
  done for this report, not copied from the agents' reports — they reproduce
  the agents' numbers exactly, which is itself the verification).

**Context.** The user tested the live Stage 7 + FIXES2 build on his phone and
reported: he cannot enter the Upgrades tab; the game looks far away; the UI
is bad; and (quality bar set by him) the first Hilux (81) was excellent while
the other vehicles were badly drawn. He is not in a hurry — quality first.
`TEST_UNLOCK_ALL` stays `true`.

---

## 1. Upgrades tab cannot be opened — real bug, reproduced + fixed

**Root cause (one line).** The two full-rect section Controls in
`scripts/garage.gd` default to `MOUSE_FILTER_STOP` and are added to the
CanvasLayer AFTER the tab buttons, so they sit above the tabs in GUI picking
order and swallow every tap on the tab row — the «الترقيات» button never
receives a press.

**Evidence before the fix (real web build, Playwright).** Clicking
«الترقيات» at (760,158) produced a byte-identical screenshot to before the
click (same sha256): vehicles screen unchanged, «المركبات» still highlighted
green. That is also why FIXES2's verification passed — it used the
`--screenshot-garage-upgrades` hook, which calls `_set_section("upgrades")`
directly and never exercises the tap path.

**Fix (`scripts/garage.gd`, lines 261/267).** `mouse_filter =
Control.MOUSE_FILTER_IGNORE` on both `_vehicles_section` and
`_upgrades_section` at creation. Clicks fall through to the tab buttons
below; the sections' CHILDREN (info panel, prev/next, buy buttons) still
receive their own input normally. Verified on disk by the verifier
(`grep` confirms both lines present).

**Verification (fresh, this report — real web build, Playwright, 0 console /
0 page errors).** Click «الترقيات» → upgrades screen opens («الترقيات»
highlighted green, three rows المحرك / خزان الوقود / الإطارات, all «0 من 5»,
buy buttons «رصيد غير كافٍ» — the fresh browser profile has 0 coins,
correct). Click «المركبات» → vehicle screen restored (Hilux 81, «1 من 9»,
«مختارة»). The two fresh screenshots are **byte-identical (same md5) to
agent 1's** `mishwar-fix3-garage-upgrades.png` and the pre-overwrite
`mishwar-fix3-garage-vehicles.png` — the fix reproduces exactly.
Clicking «التالي» twice on the restored screen steps 81 → 80 → 82 and the
re-shot `mishwar-fix3-garage-vehicles.png` now shows the redrawn Hilux 82
(«3 من 9», price 1600, «اختيار»), proving section children still take input
after the `MOUSE_FILTER_IGNORE` change. Headless `--test-purchase` PASS and
`--test-unlock` PASS (agent 1; buy/select paths unchanged).

## 2. Camera: game looked far away

**Change (`scripts/main.gd`, line 219).** Gameplay camera zoom 1.0 → **1.4**
(`camera.zoom = Vector2(1.4, 1.4)`). Lookahead stays 140 px, so ~600 px
(~20 m) of road stays visible ahead. HUD is a CanvasLayer and the garage has
its own camera — neither is affected. The finish line is world geometry shown
by the same camera — unaffected.

**Measurement (agent 1, same Playwright drive, 5 s gas, 1280×720):**

| | zoom | vehicle on-screen width | wheelbase on screen |
|---|---|---|---|
| before | 1.0 | ~425 px (33% of screen) | 250 px |
| after | 1.4 | ~580 px (45% of screen) | 342 px |

Body width is 416.7 world px (config), so 417 px @ 1.0 → 583 px @ 1.4 by
construction; the wheelbase (250.2 world px) measured 250 px → 342 px in the
built game, confirming the 1.4× zoom. The after screenshot
(`mishwar-fix3-zoom.png`, re-checked by eye for this report) shows the HUD
intact (distance 22 m, 34 km/h, fuel bar, pause/restart, gas/brake) with the
road and shops still visible ahead.

## 3. UI review (menu + HUD)

Genuine legibility problem found on the main menu: «العب» and «الكراج» used
the default translucent theme button, and the street scene (shop signs,
windows) showed straight through the text — «العب» sat on top of the «مخبز»
shop frontage. Same for the mute button. **Fix (`scripts/main_menu.gd`):**
opaque styleboxes (dark bg + white border) for Play (green, primary),
الكراج and the mute button — the same treatment the environment buttons got
in Stage 6. Verified by eye in the web build: all three buttons are now
solid and legible.

Left alone (readable, no redesign for its own sake): the HUD top row (title /
coins / distance / speed / pause / restart / fuel bar) and the gas/brake
buttons — all legible in the drive screenshots; the garage info panel, tabs
and prev/next buttons were already opaque and clear.

Minor observation (verifier, pre-existing, NOT fixed in this round): in the
1280×720 mid-run screenshots the HUD title «مشوار السودان» is clipped at the
left screen edge (its first letter is cut). It appears in every mid-run shot
including the FIX3 zoom shot, so it predates this round; flagging for a later
round, not blocking.

## 4. HCR driving feel (shared tuning only, `scripts/vehicle_controller.gd`)

Re-checked against the 13 characteristics in `PHYSICS_REFERENCE.md`: all 13
are implemented and measured (dynamic chassis, independent wheels, manual
spring-damper suspension, air control, momentum, flip crash, per-vehicle
handling). Two shared-code experiments were run:

1. **Droop top-out — REVERTED, no effect.** Stiffening the spring past 35 px
   of extension was meant to tuck the wheels on crests. Street + track
   numbers came out IDENTICAL to baseline: the wheels never droop past ~35 px
   in these runs (they track the chassis closely), so the code never engaged.
   Shipped nothing for it.
2. **Firmer rebound damping — KEPT, small positive effect.** When the wheel
   extends (drops away from the chassis, e.g. over a crest) the damper now
   works 1.5× harder (`cfg.SUSP_DAMP_C * (1.5 if vel_y > 0.0 else 1.0)` in
   `_apply_suspension`, line 235 — confirmed on disk by the verifier), so the
   wheels track the chassis and the spring cannot throw the wheel back down
   after a landing. Compression damping is UNCHANGED (Stage 6 raised it
   60 → 100 to stop porpoising up the jump ramp). The rebound value (150 for
   the Hilux) stays under the explicit-force stability limit (c < 240 for a
   4 kg wheel). Pothole droop (25 px) is unaffected — at 25 px the spring
   alone extends the wheel at ~400 px/s.

**Effect (agent 1, 8 s street run, شارع 15, before → after):** Hilux 81
94.3 → 94.3 m, cart 73.4 → 73.6 m, lorry 80.2 → 80.4 m, Hilux 83
97.2 → 97.5 m. Test track: 81 24.0 → 23.7 s, cart 34.8 → 34.3 s, lorry
29.2 → 28.9 s, 83 22.4 → 22.4 s — all finished, no flips.

Honest limit: the rebound change is small (slightly steadier air rotation,
~1% quicker track times, no regression). The remaining short street air for
the Hiluxes (0.15–0.20 s hops) is set by the Stage 6 kicker lip shapes
(terrain — out of scope for this task, must not break) and the per-vehicle
spring rates, so it was not forced with a riskier shared change. No
per-vehicle config or sprite was touched by this workstream. Note: the
redrawn Hyundai and blue van now show longer street air (0.30 s / 0.31 s —
see §7), from their corrected geometry; the Hiluxes remain at 0.17–0.18 s.

---

## 5. Hilux 80 / 82 / 83 redrawn from the 81's body (agent 2)

The three variants were rebuilt on the Hilux 81's body so they share its
proportions, pivots and quality instead of each having its own (wrong)
geometry. **Hilux 81 untouched** — verified: `vehicles/hilux/sprites/` and
`hilux_config.gd` timestamps are 2026-12-05 04:45 / 08:49, before all FIX3
work; its config is still BODY 2315×660, scale 0.18, torque 300,000.

All three redraws, verified on disk by the verifier:

| | 80 | 82 | 83 |
|---|---|---|---|
| body PNG | 2315×660 | 2315×660 | 2315×660 |
| BODY_SCALE | 0.18 | 0.18 | 0.18 |
| pivots (rear / front) | (600,615) / (1990,620) | (600,615) / (1990,620) | (600,615) / (1990,620) |
| ENGINE_TORQUE | 285,000 | 295,000 | 305,000 |
| photo | `104605_8_hlh7.jpg` | `104608_7_4x5n.jpg` | `104606_9_hqiw.jpg` |

- **Hilux 80** (photo `104605_8_hlh7.jpg`): cream body, flat orange / black /
  red stripes (the old red-flame swoosh is gone), snorkel thick against the
  rear cab pillar, thin whitewall ring on its own wheels. Slowest of the
  family by design (torque 285k).
- **Hilux 82** (photo `104608_7_4x5n.jpg`): white body, orange triple
  stripes along the side, checkered bed pattern, red HILUX pillar badge,
  black front bumper. Reuses the 81's steel wheels. Torque 295k.
- **Hilux 83** (photo `104606_9_hqiw.jpg`): white body, red double stripe +
  red door swoosh. Reuses the 81's steel wheels. Fastest of the family
  (torque 305k).

**Wheel-position fix (the point of the rebuild).** The old 80/82/83 each had
their own pivot geometry fitted from their photos (80: pivots (517,687) /
(1860,687) at scale 0.1746; 82: (522,544) / (1743,535) at 0.2079; 83:
(407,492) / (1465,490) at 0.2405 — STAGE5C §3), so wheels sat differently
on each body. All three now use the 81's pivots (600,615) / (1990,620) at
the 81's scale 0.18 and body size 2315×660: the wheels sit in the arches by
construction, exactly as on the 81. Collision rects were refit to the new
pivots (same recipe as the 81: sill between the wheels, overhangs outside
them, cab rect above the wheel tops).

**Agent 2 numbers (8 s street / test track):** 80: 85.3 m, 28.3 s; 82:
92.2 m, 24.1 s; 83: 97.0 m, 22.4 s. The verifier's fresh runs reproduce all
six exactly (§7).

**Eye check (verifier, fresh look at the mid-run screenshots):**
- 80 (`mishwar-fix3-hilux80.png`, 76 m / 41 km/h): cream body, flat
  orange/black/red stripes, thin whitewalls, wheels on the ground line —
  good. The snorkel is small at game size but present behind the cab.
- 82 (`mishwar-fix3-hilux82.png`, 80 m / 43 km/h): orange triple stripes,
  red/orange checkered pillar, black bumper, wheels on the ground — good.
  Also confirmed in the garage preview (see §1).
- 83 (`mishwar-fix3-hilux83.png`, 84 m / 47 km/h): red double stripe +
  door swoosh, wheels on the ground — good. (The small yellow star on the
  door is the coin-collect sparkle, not a paint defect — same star appears
  on the 81 in the zoom shot.)

## 6. Five vehicles redrawn (agent 3 — full detail in FIX3_VEHICLES_REPORT.md)

Method: hand-drawn with PIL/Python at 2× supersampling (LANCZOS downsample),
not AI-generated whole images — that is how the mismatched arches, wrong
proportions and invented details arose. Style constants measured from the
81's body (`#EEF1F0` fill, `#E1E4E3` lower band, window gradient, arch
interior `#241B15`, ~3.5 px outline, white diagonal window highlight).
Wheels are now 512×512 (`WHEEL_TEXTURE_RADIUS_PX = 254.0`) — the old
1600×1600 wheels bloated the pck (see §7, pck note). Every redraw was
verified by eye against its photo and against the 81 before install.

### Hyundai (silver H-1/Starex, photo `104663_1_oyd4.jpg`, faces left — mirrored)
- Front wheel moved forward (old drawing had it too far back; short front
  overhang in the photo, 14%). Roof now ends at 59% of length with a long
  raked windshield (base 91%) instead of the old too-long roof. Driver
  window trapezoid + sliding + rear windows; red roof stripe kept inside
  the roof (no text); green arrow small on the front fender above the
  wheel; big teal parallelogram decal on the front door (no arrowhead
  point); purple/grey diagonal decal below the rear window (it IS in the
  photo); mirror black on the driver window's front edge; grey lower
  cladding; fuel flap at rear.
- Equal arches now (old: front r 234 vs rear 171, front wheel ~8 px lower).
- Axles before → after (body px): rear (541,763) → **(651,612)**, front
  (2428,820) → **(2350,612)**; wheelbase 278.7 → **260.9** game px; wheel
  radius 29.8 → **28.4** game px.
- Config: BODY_SCALE 0.1477 → 0.15357 (on-screen length ~430 px kept),
  BODY_SIZE (2912,800) → (2800,800), ENGINE_TORQUE 300000 → 286000
  (force/mass 347 preserved: 286000 / 28.4 / 29).

### Blue van (blue/silver microvan, photo `104658_5_of41.webp`, 300×225 — faces left, mirrored)
- Cab-over proportions: short hood, steep windshield (roof front 73.6%,
  base 89%) instead of the old long sloped sedan-like hood. Light-tinted
  windows (the photo's are light, not dark); roof rack low with 2 rails +
  2 supports; green swoosh (two sweeping bands) on the rear side; side step
  tube under the sliding door; white 16-spoke wheels with gold centre (the
  photo's wheels are dense white multi-spoke, not holed steel); rear bumper
  plain rect (was an arrowhead shape).
- Axles before → after: rear (650,802) → **(630,612)**, front (2468,785) →
  **(2294,612)**; wheelbase 249.8 → **237.7**; wheel radius 24.9 → **25.0**
  game px.
- Config: BODY_SCALE 0.1374 → 0.14286 (length ~400 px kept), BODY_SIZE →
  (2800,800), ENGINE_TORQUE 240000 → 241000 (force/mass 402 preserved).

### Rosa (white/blue minibus, photo `104610_4_mazk.jpg`, 3/4 front view)
- Front wheel was far too far back (73.5% — nose far too long); real Rosa:
  wheelbase 60% of length, front overhang 16%, rear overhang 24%.
  Curtained windows (light blue, vertical fold lines + rod) ×4 + sliding
  door with two narrow curtained windows, CLOSED, with handle (the photo's
  door is OPEN with a person in it — drawn closed, no people); long low roof
  rack; sloped windshield widened, front more raked; round headlights +
  blank plate; front bumper a simple bottom band; blue lower band with thin
  pink stripe on top; rear bumper plain rect. Grille slats removed (they sat
  stray on the side). No "ROSA" badge.
- Axles before → after: rear (505,958.3) → **(628,770)**, front
  (1411,953.7) → **(1972,770)**; wheelbase 207.6 → **246.4**; wheel radius
  24.7 → **24.8** game px.
- Config: BODY_SCALE 0.2292 → 0.18333 (length ~440 px kept), BODY_SIZE →
  (2400,950), ENGINE_TORQUE 380000 → 381000 (force/mass 453 preserved; the
  Stage 5B 380k tuning comment kept).

### Lorry (old blue lorry, photo `104609_12_7llz.jpg`, faces left — mirrored)
- Long sloped hood (windshield 81–86%, hood to 100% — the old cab front was
  nearly vertical with a ~5% hood). Wooden sun-visor board above the
  windshield, brown with two white diamonds (distinctive photo feature; the
  old blue visor removed). Door window moved to 69–78%. Rails' tops at the
  roof line (old: 53 px above the roof). **Flat rectangular grey fuel tank
  under the bed — NO cylinder anywhere.** Empty dark flatbed with tan
  vertical slat rails + two horizontal rails. Rounded cab roof (no helmet
  dome — the old roof was a bulbous helmet). Mirror on the A-pillar at the
  windshield base; round headlight + nose grille + grey bumper.
- Axles before → after: rear (374.2,601.8) → **(721,605)**, front
  (1504.8,591.7) → **(2066,605)**; wheelbase 296.3 → **258.4**; wheel radius
  33.8 → **31.7** game px.
- Config: BODY_SCALE 0.26208 → 0.19208 (length ~461 px kept), BODY_SIZE →
  (2400,820), ENGINE_TORQUE 506000 → 474000 (force/mass 374 preserved:
  474000 / 31.7 / 40).

### Donkey cart (photo `104662_2_nn9q.jpg`, faces left — mirrored)
- The animal is a DONKEY (grey-brown, long upright ears, short upright
  mane), never a horse. Body lengthened, head shrunk, ears long and thin;
  mane tufts ON the neck edge; collar a narrow curved leather strap
  following the neck (was a giant brown slab); saddle blanket follows the
  back with a thin red edge stripe; tail ends above the front wheel; bed
  shortened to x 80..1500 so the shafts read (bed butted against the donkey
  before, shafts invisible); shafts drawn over the donkey's lower body to
  the harness with rings; sacks reshaped (narrower neck, flatter bottom)
  hanging under the bed near the wheel.
- Legs: four separate sprites, anatomical taper (wide thigh → knee/hock →
  thin cannon → dark hoof), drawn in a natural walking pose (hoof offsets:
  front-near +28, front-far −22, rear-near −28, rear-far +22 body px). Walk
  animation kept working — phase advances with distance travelled, diagonal
  pairs, ±25° (`scripts/vehicle_controller.gd` `_update_cart_legs`).
- Axles UNCHANGED: rear (400,709), front (1720,709); wheelbase 230.0 →
  **220.6** game px (scale change only); wheel radius 38.0 → **36.4** game
  px.
- Config: BODY_SCALE 0.1742 → 0.16714 (length ~468 px kept), BODY_SIZE →
  (2800,950), ENGINE_TORQUE 220000 → 211000 (force/mass 362 preserved),
  CENTER_OF_MASS (−55,10) → (−56.8,10) (midpoint of the new pivots),
  LEG_HIPS_PX rear_near (1890,648) → **(1900,540)**, rear_far (1950,650) →
  **(1950,545)**, front_far (2075,651) → **(2300,545)**, front_near
  (2280,600) → **(2350,540)**.

**Collision rects.** Refit per the 81 recipe for all five: sill between the
wheels (5 px clear of each wheel at install; 10 px for the three below after
the lip fix), overhangs outside them, roof/cab rect above the wheel tops,
lower rects thin. See each config's `COLLISION_RECTS` + comments.

### Bugs found during this work (agent 3)
1. **`cart_body.png` still contained legs below the belly** (7971 opaque px
   in the leg region y 650–928, x 1500–2550) even though STAGE5C claimed the
   legs were split out into `cart_body_new.png` — that file does not exist
   in the sprites dir. So the game was drawing static legs in the body PLUS
   the four animated leg sprites on top (double legs in motion). The redraw
   fixes this: the verifier re-measured the new body — **0 opaque px below
   the belly** in that region.
2. **Jump-lip beaching (found by the test track, fixed in-config).** First
   test-track run: Hyundai, blue van and lorry all got `stuck` at x≈4979–
   5023 (the jump lip), Rosa and cart finished. Diagnosis (temporary
   `TRACK-DBG-FIX3` prints, since removed — verifier confirms **0
   occurrences** remain in `scripts/`): the vehicle lands nose-down ~13°
   with the rear wheel on the crest and the front wheel dangling over the
   gap; the chassis reports a contact (`chas_c=1`) while both wheels are
   airborne, the rear wheel spins at a steady 8 rad/s with the vehicle
   stationary — the classic Stage 6 "wheelie stall". The sill's bottom edge
   (y=+15) clips the lip corner: the Fix 3 pivots sit shallower than the
   81's (pivot y 30–37 vs 51.3), so the sill clearance is only 40–54 px
   (Rosa 64, cart 61 — both finish), and at 13° nose-down the sill's front
   end dips ~1–3 px into the segmented lip corner. Same failure mode as the
   Hilux 82 in STAGE5C, same class of fix (raise the lower rects): the three
   vehicles' lower rects now end at y=0 (Hyundai, blue van) and y=+5
   (lorry) with 10 px wheel clearance on the sills. All three then finish
   the track (see §7). Street numbers moved ≤0.7 m from the rect change.
3. Old cart wheel: spoke gaps opaque white (17/24 samples near-white at
   r=84 px) — fixed: dark spoke gaps in the new wheel.
4. Old lorry drawing: grey cylindrical under-bed tank read exactly like a
   gas cylinder (already fixed in the 5C redraw; kept fixed).
5. Old blue van: long sloped hood (wrong — the microvan is cab-over).

**Eye check (verifier, fresh look at the mid-run screenshots):**
- Hyundai (`mishwar-fix3-hyundai.png`, 75 m / 42 km/h): silver van, teal
  door decal + purple rear decal, long raked windshield, wheels on the
  ground — good.
- Blue van (`mishwar-fix3-bluevan.png`, 76 m / 42 km/h): blue cab-over
  van, light windows, green rear swoosh, white multi-spoke wheels, wheels
  on the ground — good.
- Rosa (`mishwar-fix3-rosa.png`, 83 m / 44 km/h): white/blue bus, curtained
  windows, blue band with pink stripe, roof rack, tilted on a crest with
  both wheels on the road — good.
- Lorry (`mishwar-fix3-lorry.png`, 70 m / 37 km/h): blue cab, brown visor
  with white diamonds, wooden slat rails, empty flatbed, flat grey tank
  under the bed, **no cylinder anywhere** — good.
- Cart (`mishwar-fix3-cart.png`, 64 m / 34 km/h; `mishwar-fix3-cart-legs2.png`,
  26 m / 39 km/h): grey-brown donkey with long ears, shafts to the harness,
  sacks under the bed, wheels on the ground, **no double legs** — good. The
  two cart frames show clearly different leg positions (legs splayed in
  one, near-vertical in the other), so the walk animation works.

---

## 7. Fresh verification matrix (verifier, 2026-12-05 ~17:00–17:10)

All godot invocations serialised with `flock -w 900 /tmp/mishwar-godot.lock`.
All runs headless, stock upgrades (0/0/0), شارع 15, deterministic — the
fresh numbers reproduce the agents' numbers **exactly** in every row.

- `godot --headless --path . --import`: **exit 0, zero ERROR lines**.
- Zero `ERROR` lines in all 9 autotest logs, all 9 test-track logs and the
  export log. No `resources still in use at exit` line appeared in any of
  this round's runs (the autotest path releases audio streams properly; the
  pre-existing garage-hook note from FIX3_REPORT.md — hooks quitting without
  `audio.release_streams()` — was not reproduced here because no garage
  headless hook was run).
- Web export: `godot --headless --path . --export-release Web` **exit 0**,
  **`web-export/index.pck` = 4,376,096 bytes**. This is SMALLER than agent
  1's 10,183,056 B — and that is expected, not a loss: agent 1 exported at
  16:38, before agent 3's 512×512 wheels were imported (16:41 `.ctex`
  timestamps); the old 1600×1600 wheel textures were still in the pack then.
  The fresh export log lists 150 stored files including every redrawn body
  and wheel (`hilux80/82/83_body`, `hyundai/bluevan/rosa/lorry/cart_body`,
  all four cart legs), and the browser test below loaded this exact pck and
  rendered the redrawn Hilux 82 in the garage — nothing is missing.
- Browser tab test (fresh run, Playwright, server on port 8901 reused):
  click «الترقيات» → upgrades screen; click «المركبات» → vehicles screen;
  **0 console errors, 0 page errors**. Fresh screenshots byte-identical to
  agent 1's (same md5).
- `TEST_UNLOCK_ALL` still `true` (`scripts/vehicles.gd:13`).
- User save verified from disk **after all runs and after the browser test**:
  best **0.0**, **196 coins**, selected **hilux**, upgrades **0/0/0**,
  environment **khartoum**, muted=false, volume=1.0. (The 9 autotests banked
  126 coins during the runs — save read 322 mid-round — and it was restored
  to exactly 196 with `sed` on the save file and re-read from disk.)

### 8 s headless autotest, شارع 15 (fresh)

| vehicle | distance | coins | air events | max air | vs baseline |
|---|---|---|---|---|---|
| Hilux 81 | 94.3 m | 16 | 5 | 0.18 s | FIXES2 94.5 (−0.2%) |
| Hilux 80 | 85.3 m | 14 | 3 | 0.17 s | agent 2 85.3 (0.0%); 5C-fix 86.2 (−1.0%) |
| Hilux 82 | 92.2 m | 16 | 4 | 0.18 s | agent 2 92.2 (0.0%); 5C 95.0 (−2.9%) |
| Hilux 83 | 97.0 m | 16 | 3 | 0.18 s | agent 2 97.0 (0.0%); FIXES2 97.3 (−0.3%) |
| Hyundai | 85.2 m | 13 | 4 | 0.30 s | agent 3 85.2 (0.0%); 5B 88.5 (−3.7%) |
| Blue van | 87.1 m | 12 | 10 | 0.31 s | agent 3 87.1 (0.0%); 5B ~91.0 (−4.3%) |
| Rosa | 95.7 m | 16 | 7 | 0.21 s | agent 3 95.7 (0.0%); 5B 101.5 (**−5.7% — flagged, see below**) |
| Donkey cart | 73.2 m | 11 | 1 | 0.23 s | agent 3 73.2 (0.0%); FIXES2 73.6 (−0.5%) |
| Lorry | 79.1 m | 12 | 1 | 0.26 s | agent 3 79.1 (0.0%); FIXES2 80.5 (−1.7%) |

Order preserved as designed: 83 > 81 > 82 > 80 among the Hiluxes; no
chassis contacts (c=0) in any run; rotations within ±10°. The small drops
follow the corrected geometry — the wheels now sit where the photos put
them, which changes the bump response slightly. Torque was NOT tuned to
chase the numbers: it was rescaled only to preserve each vehicle's
force/mass ratio.

### Physics test track (fresh — all nine finished, no flips)

| vehicle | time | max x | top speed | max air | max air rot | susp. compress r/f |
|---|---|---|---|---|---|---|
| Hilux 81 | 23.7 s | 260.2 m | 81 km/h | 0.39 s | 41° | 21/9 px |
| Hilux 80 | 28.3 s | 260.1 m | 78 km/h | 0.20 s | 42° | 25/13 px |
| Hilux 82 | 24.1 s | 260.1 m | 80 km/h | 0.18 s | 42° | 26/8 px |
| Hilux 83 | 22.4 s | 260.1 m | 82 km/h | 0.18 s | 43° | 23/10 px |
| Hyundai | 27.9 s | 260.2 m | 77 km/h | 0.53 s | 42° | 24/11 px |
| Blue van | 26.0 s | 260.0 m | 77 km/h | 0.37 s | 43° | 23/14 px |
| Rosa | 22.7 s | 260.2 m | 78 km/h | 0.21 s | 48° | 18/17 px |
| Donkey cart | 34.0 s | 260.0 m | 69 km/h | 0.23 s | 51° | 12/15 px |
| Lorry | 31.0 s | 260.2 m | 72 km/h | 0.43 s | 32° | 22/13 px |

All `reason=finished`, `uphill_cleared=true`, `flip=false`. Baselines
(STAGE5/5B/FIXES2): 81 24.3 s, 80 28.1 s, 82 24.5 s, 83 22.4 s, Hyundai
28.5–29.4 s, blue van 24.6–25.4 s, Rosa 28.6 s, cart 34.2 s, lorry
29.4–30.3 s. Rosa is much faster than its 5B baseline (22.7 vs 28.6 s) —
its corrected wheelbase (207.6 → 246.4 px) changed its jump/landing
behaviour; blue van and lorry are a little slower than their 5B baselines
but finish cleanly.

### Screenshots (all re-checked by eye for this report — verdicts in §5/§6)

- `~/workspace/your_files/mishwar-fix3-hilux80.png` — good
- `~/workspace/your_files/mishwar-fix3-hilux82.png` — good
- `~/workspace/your_files/mishwar-fix3-hilux83.png` — good
- `~/workspace/your_files/mishwar-fix3-hyundai.png` — good
- `~/workspace/your_files/mishwar-fix3-bluevan.png` — good
- `~/workspace/your_files/mishwar-fix3-rosa.png` — good
- `~/workspace/your_files/mishwar-fix3-lorry.png` — good
- `~/workspace/your_files/mishwar-fix3-cart.png` — good
- `~/workspace/your_files/mishwar-fix3-cart-legs2.png` — good (legs differ
  from `mishwar-fix3-cart.png` — walk animation confirmed)
- `~/workspace/your_files/mishwar-fix3-garage-upgrades.png` — good
  (byte-identical re-shoot in the fresh browser run)
- `~/workspace/your_files/mishwar-fix3-garage-vehicles.png` — **overwritten
  in the fresh browser run: now the redrawn Hilux 82** («3 من 9», 1600,
  «اختيار») instead of the Hilux 81
- `~/workspace/your_files/mishwar-fix3-zoom.png` — good (zoom 1.4)

## 8. Files changed (whole round)

- `scripts/garage.gd` — `MOUSE_FILTER_IGNORE` on both section Controls
  (tab-click fix).
- `scripts/main.gd` — gameplay camera zoom 1.0 → 1.4.
- `scripts/main_menu.gd` — opaque styleboxes for Play / الكراج / mute
  (`_apply_opaque_style`).
- `scripts/vehicle_controller.gd` — firmer rebound damping (1.5×) in
  `_apply_suspension` (shared logic only).
- `vehicles/hilux80/`, `vehicles/hilux82/`, `vehicles/hilux83/` — new
  `<id>_body.png` (2315×660), 80 also its own whitewall wheel; configs
  (BODY_SCALE 0.18, 81's pivots, torques 285k / 295k / 305k, refit
  collision rects). `vehicles/hilux/` NOT touched.
- `vehicles/{hyundai,bluevan,rosa,lorry,cart}/sprites/` — new
  `<id>_body.png`, `<id>_wheel.png`, `<id>_front_wheel.png`,
  `<id>_rear_wheel.png` (512×512); cart also has four new
  `cart_leg_<pos>.png` (500×900, hip at centre). Old sprites + configs
  backed up in `/tmp/mishwar-fix3/backup/`.
- `vehicles/{hyundai,bluevan,rosa,lorry,cart}/*_config.gd` — pivots,
  BODY_SIZE/SCALE, wheel radius/texture radius, wheelbase, torque
  (force/mass preserved), collision rects, cart leg hips + COM. Draw
  scripts kept in `/tmp/mishwar-fix3/` (`draw_hyundai.py`,
  `draw_bluevan.py`, `draw_rosa.py`, `draw_lorry.py`, `draw_cart.py`,
  `drawlib.py`, `wheels.py`, `install.py`).
- `scripts/test_track.gd` was edited only for temporary diagnosis and
  restored (0 occurrences of the debug marker remain).
- `tools/web_garage_tab_test.py`, `tools/web_drive_shot.py`,
  `tools/web_fix3_verify.py` — new Playwright verifications (pattern
  follows `tools/web_verify.py`; Playwright lives in `/tmp/pw-venv`).
- This report: `FIXES3_REPORT.md` (new). `FIX3_REPORT.md` and
  `FIX3_VEHICLES_REPORT.md` kept as the agents' own records.

Not touched: `~/workspace/mishwar-sudan-web-br.zip`,
`~/workspace/mishwar-sudan-deploy/`, `scripts/terrain_generator.gd`
(Stage 6 kicker/pothole terrain), any other vehicle's files.

## 9. Still unverified / honest caveats

- **Phone confirmation pending** (as always — a browser/sandbox pass is not
  a phone confirmation; the parent deploys, the user tests on his phone).
- **Rosa −5.7% vs its Stage 5B baseline** (95.7 m vs 101.5 m in 8 s) — just
  beyond the ~5% flag threshold. It follows the corrected geometry (front
  wheel moved far forward, wheelbase 207.6 → 246.4 px); torque was
  deliberately NOT retuned to chase the number. Its track time actually
  improved sharply (22.7 s vs 28.6 s). No action taken; flagging it so the
  user can decide whether the trade-off is acceptable.
- **Street air still short for the Hiluxes** (0.17–0.18 s max in 8 s). The
  Hyundai (0.30 s) and blue van (0.31 s) now jump longer after their
  redraws, but the Hiluxes' hops remain set by the Stage 6 kicker lips and
  per-vehicle spring rates (out of scope here).
- **Blue van track time slower than its 5B baseline** (26.0 s vs 24.6–25.4 s)
  and lorry slightly slower (31.0 s vs 29.4–30.3 s); both finish cleanly
  with no flips, and both are within a few percent — noted, not chased.
- **HUD title clipped at the left edge** in 1280×720 mid-run shots
  (pre-existing, §3) — minor, for a later round.
- The finish-line / pause / restart fixes from FIXES2 were not re-run in
  this round (out of scope; their code was not touched except the shared
  rebound damping, which the §7 numbers show did not regress the four
  vehicles FIXES2 measured).
- Flip-crash game-over by an actual flip is still untested (same caveat as
  STAGE5C/STAGE7 — the track's max air rotation stays ≤51° with no flips,
  so the crash path never triggers in these runs).
