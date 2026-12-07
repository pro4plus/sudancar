# FIX3 — Vehicle redraws: Hyundai, blue van, Rosa, lorry, donkey cart (2026-12-05)

The user tested the live build on his phone: the FIRST Hilux (81) was
excellent and is the quality bar; the other five were badly drawn. All
five are redrawn piece by piece from his photos, to the 81's quality
and side-view style. Preview only — the deploy zip / deploy folder were
NOT touched, nothing was deployed.

Note: `FIX3_REPORT.md` (same date) is a concurrent agent's Fix 3 —
garage tabs, camera zoom, menu legibility, HCR feel. This file is the
vehicle-redraw Fix 3 only. `vehicles/hilux/` was NOT touched.

## Method — hand-drawn with PIL, not image generation

The rejected drawings were AI-generated whole images — that is how the
mismatched arches, wrong proportions and invented details arose. These
redraws are hand-drawn with PIL/Python at 2× supersampling (downsampled
with LANCZOS): exact control of proportions, arch centres (= pivots by
construction), no garbled text, exact style match to the Hilux 81.
Style constants measured from `vehicles/hilux/sprites/hilux_body.png`:
body fill #EEF1F0, lower band #E1E4E3, window gradient light grey-blue
(215,218,224) → dark (12,16,21), arch interior #241B15, outline
~3.5 px at final size, white diagonal highlight streak on windows,
arches as dark-filled cutouts with a black arc outline. Wheels are
512×512 (tyre radius ~254 in-canvas) — the old 1600×1600 wheels
bloated the pck; all five now use `WHEEL_TEXTURE_RADIUS_PX = 254.0`.
Every redraw was verified by eye against its photo and against the 81
before install, at full size and at game size (~460 px).

## Per vehicle — what was redrawn / fixed

### Hyundai (silver H-1/Starex, photo `104663_1_oyd4.jpg`, faces left — mirrored)
- Front wheel moved forward: the old drawing had it too far back
  (short front overhang in the photo, 14%). Roof now ends at 59% of
  length with a long raked windshield (base 91%) instead of the old
  too-long roof. Driver window trapezoid + sliding + rear windows;
  red roof stripe kept inside the roof (no text); green arrow small
  on the front fender above the wheel; big teal parallelogram decal
  on the front door (no arrowhead point); purple/grey diagonal decal
  below the rear window (it IS in the photo); mirror black on the
  driver window's front edge; grey lower cladding; fuel flap at rear.
- Equal arches now (old: front r 234 vs rear 171, front wheel ~8 px lower).
- Axles before → after (body px): rear (541, 763) → **(651, 612)**,
  front (2428, 820) → **(2350, 612)**; wheelbase 278.7 → **260.9**
  game px; wheel radius 29.8 → **28.4** game px.
- Config: BODY_SCALE 0.1477 → 0.15357 (on-screen length ~430 px kept),
  BODY_SIZE (2912, 800) → (2800, 800), ENGINE_TORQUE 300000 → 286000
  (force/mass 347 preserved: 286000 / 28.4 / 29).

### Blue van (blue/silver microvan, photo `104658_5_of41.webp`, 300×225 — faces left, mirrored)
- Cab-over proportions: short hood, steep windshield (roof front
  73.6%, base 89%) instead of the old long sloped sedan-like hood.
  Light-tinted windows (the photo's are light, not dark); roof rack
  low with 2 rails + 2 supports; green swoosh (two sweeping bands) on
  the rear side; side step tube under the sliding door; white 16-spoke
  wheels with gold centre (the photo's wheels are dense white
  multi-spoke, not holed steel); rear bumper plain rect (was an
  arrowhead shape).
- Axles before → after: rear (650, 802) → **(630, 612)**,
  front (2468, 785) → **(2294, 612)**; wheelbase 249.8 → **237.7**;
  wheel radius 24.9 → **25.0** game px.
- Config: BODY_SCALE 0.1374 → 0.14286 (length ~400 px kept),
  BODY_SIZE → (2800, 800), ENGINE_TORQUE 240000 → 241000
  (force/mass 402 preserved).

### Rosa (white/blue minibus, photo `104610_4_mazk.jpg`, 3/4 front view)
- Front wheel was far too far back (73.5% — nose far too long);
  real Rosa: wheelbase 60% of length, front overhang 16%, rear
  overhang 24%. Curtained windows (light blue, vertical fold lines +
  rod) ×4 + sliding door with two narrow curtained windows, CLOSED,
  with handle (the photo's door is OPEN with a person in it — drawn
  closed, no people); long low roof rack; sloped windshield widened,
  front more raked; round headlights + blank plate; front bumper a
  simple bottom band; blue lower band with thin pink stripe on top;
  rear bumper plain rect. Grille slats removed (they sat stray on the
  side). No "ROSA" badge.
- Axles before → after: rear (505, 958.3) → **(628, 770)**,
  front (1411, 953.7) → **(1972, 770)**; wheelbase 207.6 → **246.4**;
  wheel radius 24.7 → **24.8** game px.
- Config: BODY_SCALE 0.2292 → 0.18333 (length ~440 px kept),
  BODY_SIZE → (2400, 950), ENGINE_TORQUE 380000 → 381000
  (force/mass 453 preserved; the Stage 5B 380k tuning comment kept).

### Lorry (old blue lorry, photo `104609_12_7llz.jpg`, faces left — mirrored)
- Long sloped hood (windshield 81–86%, hood to 100% — the old cab
  front was nearly vertical with a ~5% hood). Wooden sun-visor board
  above the windshield, brown with two white diamonds (distinctive
  photo feature; the old blue visor removed). Door window moved to
  69–78%. Rails' tops at the roof line (old: 53 px above the roof).
  Flat rectangular grey fuel tank under the bed — NO cylinder
  anywhere. Empty dark flatbed with tan vertical slat rails + two
  horizontal rails. Rounded cab roof (no helmet dome — the old roof
  was a bulbous helmet). Mirror on the A-pillar at the windshield
  base; round headlight + nose grille + grey bumper.
- Axles before → after: rear (374.2, 601.8) → **(721, 605)**,
  front (1504.8, 591.7) → **(2066, 605)**; wheelbase 296.3 → **258.4**;
  wheel radius 33.8 → **31.7** game px.
- Config: BODY_SCALE 0.26208 → 0.19208 (length ~461 px kept),
  BODY_SIZE → (2400, 820), ENGINE_TORQUE 506000 → 474000
  (force/mass 374 preserved: 474000 / 31.7 / 40).

### Donkey cart (photo `104662_2_nn9q.jpg`, faces left — mirrored)
- The animal is a DONKEY (grey-brown, long upright ears, short
  upright mane), never a horse. Body lengthened, head shrunk, ears
  long and thin; mane tufts ON the neck edge; collar a narrow curved
  leather strap following the neck (was a giant brown slab); saddle
  blanket follows the back with a thin red edge stripe; tail ends
  above the front wheel; bed shortened to x 80..1500 so the shafts
  read (bed butted against the donkey before, shafts invisible);
  shafts drawn over the donkey's lower body to the harness with rings;
  sacks reshaped (narrower neck, flatter bottom) hanging under the
  bed near the wheel.
- Legs: four separate sprites, anatomical taper (wide thigh →
  knee/hock → thin cannon → dark hoof), drawn in a natural walking
  pose (hoof offsets: front-near +28, front-far −22, rear-near −28,
  rear-far +22 body px). Walk animation kept working — phase advances
  with distance travelled, diagonal pairs, ±25° (see
  `scripts/vehicle_controller.gd` `_update_cart_legs`).
- Axles UNCHANGED: rear (400, 709), front (1720, 709); wheelbase
  230.0 → **220.6** game px (scale change only); wheel radius
  38.0 → **36.4** game px.
- Config: BODY_SCALE 0.1742 → 0.16714 (length ~468 px kept),
  BODY_SIZE → (2800, 950), ENGINE_TORQUE 220000 → 211000
  (force/mass 362 preserved), CENTER_OF_MASS (−55, 10) → (−56.8, 10)
  (midpoint of the new pivots), LEG_HIPS_PX rear_near (1890, 648) →
  **(1900, 540)**, rear_far (1950, 650) → **(1950, 545)**,
  front_far (2075, 651) → **(2300, 545)**, front_near (2280, 600) →
  **(2350, 540)**.

## Collision rects

Refit per the 81 recipe for all five: sill between the wheels (5 px
clear of each wheel at install; 10 px for the three below after the
lip fix), overhangs outside them, roof/cab rect above the wheel tops,
lower rects thin. See each config's `COLLISION_RECTS` + comments.

## Bugs found during this work

1. **`cart_body.png` still contained legs below the belly** (7971
   opaque px in the leg region y 650–928, x 1500–2550) even though
   STAGE5C claimed the legs were split out into `cart_body_new.png`
   — that file does not exist in the sprites dir. So the game was
   drawing static legs in the body PLUS the four animated leg sprites
   on top (double legs in motion). The redraw fixes this: the new
   body has 0 opaque px below the belly (verified).
2. **Jump-lip beaching (found by the test track, fixed in-config).**
   First test-track run: Hyundai, blue van and lorry all got
   `stuck` at x≈4979–5023 (the jump lip), Rosa and cart finished.
   Diagnosis (temporary `TRACK-DBG-FIX3` prints, since removed —
   0 occurrences remain): the vehicle lands nose-down ~13° with the
   rear wheel on the crest and the front wheel dangling over the gap;
   the chassis reports a contact (`chas_c=1`) while both wheels are
   airborne, the rear wheel spins at a steady 8 rad/s with the
   vehicle stationary — the classic Stage 6 "wheelie stall". The
   sill's bottom edge (y=+15) clips the lip corner: the Fix 3 pivots
   sit shallower than the 81's (pivot y 30–37 vs 51.3), so the sill
   clearance is only 40–54 px (Rosa 64, cart 61 — both finish), and
   at 13° nose-down the sill's front end dips ~1–3 px into the
   segmented lip corner. Same failure mode as the Hilux 82 in
   STAGE5C, same class of fix (raise the lower rects): the three
   vehicles' lower rects now end at y=0 (Hyundai, blue van) and y=+5
   (lorry) with 10 px wheel clearance on the sills. All three then
   finish the track (see matrix below). Street numbers moved ≤0.7 m
   from the rect change.
3. Old cart wheel: spoke gaps opaque white (17/24 samples near-white
   at r=84 px) — fixed: dark spoke gaps in the new wheel.
4. Old lorry drawing: grey cylindrical under-bed tank read exactly
   like a gas cylinder (already fixed in the 5C redraw; kept fixed).
5. Old blue van: long sloped hood (wrong — the microvan is cab-over).

## Full verification matrix

- `godot --headless --path . --import`: exit 0, **zero ERROR lines**.
- 8 s headless autotest, شارع 15, stock upgrades (deterministic —
  re-runs reproduce exactly):

| vehicle | distance | coins | 5B-matrix baseline | vs 5B | vs task baseline |
|---|---|---|---|---|---|
| Hyundai | 85.2 m | 13 | 88.5 m | −3.7% | ~90 m (−5.3%) |
| Blue van | 87.1 m | 12 | 91.0 m | −4.3% | ~92 m (−5.3%) |
| Rosa | 95.7 m | 16 | 101.5 m | −5.7% | ~101 m (−5.2%) |
| Lorry | 79.1 m | 12 | 81.4 m | −2.8% | 80.5 m (−1.7%) |
| Cart | 73.2 m | 11 | 74.2 m | −1.3% | 73.6 m (−0.5%) |

  No chassis contacts (c=0) in any run; rotations within ±10°.
  The small drops (a few metres) follow the corrected geometry —
  the wheels now sit where the photos put them, which changes the
  bump response slightly. Torque was NOT tuned to chase the numbers:
  it was rescaled only to preserve each vehicle's force/mass ratio,
  per the task rule.
- Physics test track (`--test-track`, stock upgrades) — all five
  **finished, no flips**:

| vehicle | time | max x | top speed | max air | max air rot |
|---|---|---|---|---|---|
| Hyundai | 27.9 s | 260.2 m | 77 km/h | 0.54 s | 42° |
| Blue van | 26.0 s | 260.0 m | 77 km/h | 0.37 s | 43° |
| Rosa | 22.7 s | 260.2 m | 78 km/h | 0.21 s | 48° |
| Lorry | 31.0 s | 260.2 m | 72 km/h | 0.43 s | 32° |
| Cart | 34.0 s | 260.0 m | 69 km/h | 0.23 s | 51° |

  Baselines (STAGE5/5B): Hyundai 28.5–29.4 s, blue van 24.6–25.4 s,
  Rosa 28.6 s, lorry 29.4–30.3 s, cart 34.2 s. Uphill cleared by all.
- Screenshots (Xvfb, `--screenshot-late` ~7 s, verified by eye —
  wheel on the ground line, body on the wheels, no floating):
  `~/workspace/your_files/mishwar-fix3-hyundai.png`,
  `mishwar-fix3-bluevan.png`, `mishwar-fix3-rosa.png`,
  `mishwar-fix3-lorry.png`, `mishwar-fix3-cart.png` (64 m, 7 s),
  plus `mishwar-fix3-cart-legs2.png` (26 m, 3.5 s) — the two cart
  frames show clearly different leg positions (walk animation works).
- User save restored exactly and verified from disk: best 0.0,
  196 coins, Hilux selected, upgrades 0/0/0, khartoum, muted=false,
  volume=1.0. `TEST_UNLOCK_ALL` still true.
  (Note: the test runs banked coins — the save read 260 after the
  runs; it was restored to 196. The `/tmp/mishwar-fix3/backup/save.cfg`
  copy itself read 235, banked by pre-compaction autotest runs, so
  the restore used the task's stated 196, not the backup's 235.)
- Not touched: `vehicles/hilux/`, `~/workspace/mishwar-sudan-web-br.zip`,
  `~/workspace/mishwar-sudan-deploy/`, any other vehicle's files.
  `scripts/test_track.gd` was edited only for temporary diagnosis
  and restored (0 occurrences of the debug marker remain).

## Files changed

- `vehicles/{hyundai,bluevan,rosa,lorry,cart}/sprites/` — new
  `<id>_body.png`, `<id>_wheel.png`, `<id>_front_wheel.png`,
  `<id>_rear_wheel.png` (512×512); cart also has four new
  `cart_leg_<pos>.png` (500×900, hip at centre). Old sprites +
  configs backed up in `/tmp/mishwar-fix3/backup/`.
- `vehicles/{hyundai,bluevan,rosa,lorry,cart}/*_config.gd` — pivots,
  BODY_SIZE/SCALE, wheel radius/texture radius, wheelbase, torque
  (force/mass preserved), collision rects, cart leg hips + COM.
  Draw scripts kept in `/tmp/mishwar-fix3/` (`draw_hyundai.py`,
  `draw_bluevan.py`, `draw_rosa.py`, `draw_lorry.py`, `draw_cart.py`,
  `drawlib.py`, `wheels.py`, `install.py`).

## Still unverified

- Nothing in scope is unverified headlessly. The phone test is the
  user's (preview only — no deploy; the live link needs his phone
  check, as always — a sandbox pass is not a phone confirmation).
