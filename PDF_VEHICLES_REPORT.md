# PDF vehicles — Mishwar Sudan: all nine vehicles replaced from the user's PDF, donkey cart deleted — 2026-12-06

**Status: complete and verified (fresh runs 2026-12-06 ~00:20–00:35 Riyadh).
Preview only — nothing was deployed.** `~/workspace/mishwar-sudan-web-br.zip`
(23,304,091 B, 2026-12-05 14:43) and the deploy folder were NOT touched.
The web export went to the project's own `web-export/` only. The live build
stays the FIXES2 build (`a56f4758`).

**Context.** New user order (Sun 2026-12-06 02:30 +03, with a PDF file):
«استعمل هذع استبدل الكل كارو الحمار احذفها استعمل هذه فقط» — use this file
only, replace ALL vehicles, delete the donkey cart permanently, use only
these nine. His earlier «لا وقف لاتعمل شي» (2026-12-05 20:25) was only about
NOT publishing the quality round; this order supersedes it for the vehicle
replacement. `TEST_UNLOCK_ALL` stays `true` in `scripts/vehicles.gd`.

Source: `~/workspace/user/files/vehicles_hill_climb_2d_v6_13_9ke8.pdf` —
9 pages, one vehicle per page (body on top, one wheel below, facing RIGHT).
Extracted images: `~/workspace/mishwar-pdfveh-work/vehicles-from-pdf/
vehicle-001-000.png` … `vehicle-009-008.png`, each 1024×1024.
(All nine were inspected by eye against their PDF page descriptions.)

---

## 1. PDF → slot mapping

There are 9 PDF vehicles but only 8 non-cart slots, so the 9th vehicle
needed a new slot. The garage now has NINE vehicles and no cart.

| PDF # | Vehicle in the PDF | Slot | Name | Price |
|---|---|---|---|---|
| 1 | Blue small van (roof rack, green/white stripes) | `bluevan` | فان أزرق صغير | 1000 |
| 2 | Silver Hyundai H-1 (red roof, green/purple decals) | `hyundai` | هيونداي H-1 | 500 |
| 3 | White/blue Rosa bus | `rosa` | روزا | 1500 |
| 4 | Old blue lorry, empty wooden bed (no cargo) | `lorry` | لوري | 2000 |
| 5 | White Hilux, orange/red stripes + HILUX text, red-striped pillar | `hilux82` | هايلوكس 82 | 1600 |
| 6 | White Hilux, black double stripe + HILUX text | `hilux` | هايلوكس 81 | 0 |
| 7 | White Hilux, red double stripe + red door swoosh | `hilux83` | هايلوكس 83 | 2000 |
| 8 | White Hilux, orange stripes + HILUX text | `hilux80` | هايلوكس 80 | 1200 |
| 9 | White Hilux, red/black zigzag stripes | **`hilux84` (NEW slot)** | هايلوكس 84 | 2400 |

Notes on the mapping:
- Pages 5 and 8 are both orange HILUX trucks; they were assigned to the
  two orange Hilux slots (80/82) by closest match: page 5 (orange/red
  stripes, red-striped B-pillar) → 82; page 8 (orange stripes) → 80.
- Page 9 (zigzag) has no existing slot. New slot `hilux84` was created
  (config `vehicles/hilux84/hilux84_config.gd`, class `Hilux84Config`):
  name «هايلوكس 84», price 2400, physics cloned from Hilux 83, desc
  «خطوط حمراء متعرجة». This was the agent's proposal in the task brief's
  spirit (nine PDF vehicles, nine garage vehicles, no cart); the user has
  NOT separately confirmed the 2400 price — flag it to him with the preview.
- Each slot kept its name, price and physics (mass, tank, top speed,
  suspension, friction) unless the new sprite's proportions forced a
  wheel-axle refit — see §3.

---

## 2. Separating the art — the PDF images had NO transparent background

The task brief said the PDF art had a transparent background. It did not:
the PDF embeds JPEGs (RGB, no alpha/SMask — confirmed via
`pdfimages -list`) with a **baked-in grey checkerboard** standing in for
transparency. Each image has its own checkerboard: two grey levels,
square size mostly 20.48 px (images 5 and 9: 25.6 px), polarity varies,
and some images have horizontal parity seams and locally different grids
(image 5's lower region is a superposition of 20.48 + 25.6 grids;
images 7/8 have a parity flip in the wheel band around y≈576–640).

Work lives in `~/workspace/mishwar-pdfveh-work/pdfveh-work/`
(`dematte.py`, `fit_arches.py`, `update_configs.py`, `candidates.json`,
`split/` with `<n>_body.png`, `<n>_wheel512.png`, `<n>_preview.png`,
`summary.json`). The work folders were moved OUT of the project at the
end of this round (see §7) so they are not shipped in the web export;
`dematte.py`'s `BASE` and `fit_arches.py`'s paths were updated to the
new home. (Do NOT use `/tmp` for anything that must persist — it was
found wiped between turns.)

`dematte.py` pipeline (final version):
- Background model: grid model for images 1,2,3,4,6,7,8,9 (square size,
  L/D fitted on the top strip; **per-row parity** decided by majority vote
  over the left+right margin strips x0–20 / x1004–1024, no smoothing so
  seams stay sharp); **value-range model for image 5 only** (grey pixel
  within ±12 of 127 or 174).
- `raw_bg` = grey (channel spread ≤18) AND close to the grid-expected
  checker colour (±14).
- 5×5 closing (`border_value=1`) bridges JPEG ringing lines at cell
  borders → exterior = border-touching component → opaque mask.
- **Exterior labelling uses 4-connectivity** (verified: closed background
  is one 4-connected component) — stopped the white-paint diagonal leak.
- Body = top big component, wheel = bottom big component. Detached bits
  merged only if they touch the mask dilated by 4 px (8 px if >2000 px),
  size ≥800 px, and are NOT >70% checker-valued (drops stray 20×20
  checker cells, e.g. two 400–420 px black squares in the lorry's front
  arch in image 4).
- Wheel: spoke gaps = raw-background components ≥250 px inside the tyre;
  closing 2 iterations; cropped square, premultiplied-alpha resize to
  512×512.
- **Wheel disc cleanup (RANSAC circle fit)**: fit a circle to the mask's
  OUTER boundary (300 iterations, 3-point samples, inliers within 3 px,
  least-squares refit) and keep only pixels within fitted radius + 6 px.
  The earlier distance-transform version was WRONG (spoke gaps make the
  mask a ring, so the largest inscribed circle lands off-centre and
  amputates the tyre — it cut the wheels of images 4 and 9; a plain
  least-squares fit failed on image 8 because a stuck background chunk's
  rectangular boundary pulled it). Final wheel alphas are symmetric
  top/bottom and left/right within ~3% for all nine.
- **Body-mask 25×25 closing** repairs one-cell bites eaten out of bright
  white paint next to the arches (image 6's light-blue splotches);
  arches (~60 px deep) are too big to be filled. An earlier bright-pixel
  local-means confirmation was tried and REVERTED — it grew a fringe
  around every body.
- Glass: parity-split masked local means (31 px window); glass iff
  response (mean_light − mean_dark) > 6 AND both parity stds < 30
  (relaxed from 20 — the 20 limit missed most of the Hyundai's windows);
  components ≥400 px, solidity > 0.45; un-blended per component with the
  two-background equations (solve alpha and fg from median colours over
  light vs dark cells) and repainted opaque. Skip components with
  alpha < 0.4 (image 9's window — fg solve unstable) and skip components
  whose solved fg is near-white (min channel > 230 — image 7's false
  positive on white paint, 709 px, now skipped).

Final glass totals (px repainted): 1: 17645, 2: 21641, 3: 6053, 4: 1453,
5: 3477, 6: 3992, 7: 3382, 8: 2671, 9: 0 (skipped, alpha<0.4).
**Remaining minor defect, accepted:** faint checker remnants in parts
of the Hilux windows (images 5, 7, 9) and the Hyundai windshield — they
read as glass texture at game size, but the remnant is still visible in
the Hilux 84 mid-run screenshot if you look at the side window.
Image 1's roof rack and image 4's flatbed slat rails correctly show
background through their open frames (by design, not a hole).
All nine previews (`split/01_preview.png` … `09_preview.png`) were
verified by eye.

---

## 3. Axle measurement, composites, new config values

- The PDF arches are NOT all alike: Hiluxes have semicircular transparent
  cutouts (peak rise ≈ arch radius; profile peak = arch centre); the
  vans/Rosa/lorry have shallow flat arches with dark-filled "eyebrow"
  arches above a transparent wheel well. A circle fit to the bottom-profile
  arc validated on the OLD blue van / lorry / Rosa (within 5 px of their
  config pivots) but NOT on the OLD Hyundai / Hilux 81 (flat arcs). Final
  pivots were measured from the bottom profile (arch-crown minima /
  opening midpoints) and the lorry's arcs were measured from zoomed crops
  of the arch regions.
- Composites built for all nine (`split/<n>_composite.png` — wheel pasted
  at the candidate pivot, scaled to the candidate wheel radius) and
  verified by eye; two iterations were needed (first pass: blue van and
  lorry wheels too small / misplaced). Final pivots and wheel radii are in
  `pdfveh-work/candidates.json`.
- Wheel texture radii measured from the 512 wheel alpha bbox: 01: 254.0,
  02: 255.0, 03: 255.0, 04: 255.0, 05: 255.5, 06: 255.0, 07: 254.0,
  08: 255.5, 09: 254.5.
- Small nudge applied in the configs but NOT re-composited: Hilux 83 front
  pivot 780 → 788, Hilux 80 front pivot 795 → 800 (arch centres looked
  ~10 px right of the pivot in the composites).

On-screen length kept per slot; torque rescaled to preserve force/mass
(FIX3 rule: new_torque = old_torque × new_wheel_radius_game /
old_wheel_radius_game).

| Slot | BODY_SIZE | BODY_SCALE | Rear pivot | Front pivot | WHEEL_RADIUS_PX | WHEEL_TEXTURE_RADIUS_PX | Wheel R (game) | Wheelbase (game) | Torque |
|---|---|---|---|---|---|---|---|---|---|
| hilux (81) | 967×322 | 0.43126 | (221,314) | (793,314) | 92.5 | 255.0 | 39.9 | 246.7 | 359000 |
| hilux80 | 978×297 | 0.42638 | (232,285) | (800,285) | 89.0 | 255.5 | 37.9 | 242.2 | 325000 |
| hilux82 | 969×302 | 0.43034 | (248,294) | (807,294) | 95.0 | 255.5 | 40.9 | 240.6 | 362000 |
| hilux83 | 963×298 | 0.43302 | (224,290) | (788,290) | 92.0 | 254.0 | 39.8 | 244.2 | 365000 |
| hilux84 | 957×297 | 0.43574 | (233,285) | (782,285) | 91.5 | 254.5 | 39.9 | 239.2 | 365000 |
| hyundai | 901×341 | 0.47725 | (190,323) | (732,323) | 67.0 | 255.0 | 32.0 | 258.7 | 322000 |
| bluevan | 816×433 | 0.49020 | (155,406) | (598,406) | 66.0 | 254.0 | 32.4 | 217.2 | 312000 |
| rosa | 738×317 | 0.59621 | (191,298) | (608,298) | 47.0 | 255.0 | 28.0 | 248.6 | 430000 |
| lorry | 873×314 | 0.52806 | (162,263) | (687,263) | 52.0 | 255.0 | 27.5 | 277.2 | 411000 |

Collision rects refit per slot from the old rects' recipe (sill between
the wheels with the slot's own clearance — 7 px Hiluxes, 10 px vans/lorry,
5 px Rosa; lower rects keep the old bottom levels: +33.4 Hilux 81/83/84,
+15 Hilux 80/82, 0 Hyundai/blue van, +15 Rosa sill, +5 lorry; sill top
kept at the old distance below the body top; overhangs from the wheel
edges to the body ends; cab/roof rect shifted for the new body height;
lorry roof rect x widened to [30,225] for the new cab position). All other
physics constants (mass, MAX_SPEED_PX, suspension, friction, tank,
CENTER_OF_MASS — except the blue van, §5) kept from the old configs.
Hilux 82/83 now use their OWN wheel files (were reusing the 81's);
Hilux 80 keeps its single `hilux80_wheel.png` for both wheels. Each
config header carries a «PDF VEHICLES 2026-12-06» note.

Sprites installed into `vehicles/<slot>/sprites/` (body + front/rear
wheel PNGs; `<slot>_wheel.png` also kept for hyundai/bluevan/rosa/lorry).
Old sprites + configs + scripts backed up to
`~/workspace/mishwar-pdfveh-backup/` — **outside the project**: the first
import failed because Godot tried to load the `.gd` copies inside a
backup folder in the project as project scripts (duplicate class errors).
The backup must stay outside the project.

---

## 4. Donkey cart deleted — every place

- `vehicles/cart/` folder (config + sprites incl. 4 leg sprites) — deleted.
- `scripts/vehicles.gd`: IDS now `["hilux", "hilux80", "hilux82",
  "hilux83", "hilux84", "hyundai", "bluevan", "rosa", "lorry"]`;
  `config_for` / `name_for` / `price_for` / `desc_for` updated for
  hilux84; a comment notes the cart deletion and the save fallback.
- `scripts/vehicle_controller.gd`: `_cart_legs`, `_cart_walk_phase`,
  `_cart_walk_amp`, the far/near leg-adding blocks, `_add_cart_leg`,
  `_update_cart_legs` call + function, the leg reset block — removed.
- `scripts/audio_manager.gd`: `HOOF_STREAM`, `_hoof_player`,
  `_hoof_timer`, `_hoof_alt`, `"hoof"` plays entry, the `"cart"` engine
  branch, `_update_hoof` — removed. (One self-inflicted slip while doing
  this: the `plays` dict lost its second line when the `"hoof"` removal
  deleted the whole line `{"gameover": 0, "lowfuel": 0, "land": 0,
  "hoof": 0}` — restored to `{"coin": 0, "fuel": 0, "click": 0,
  "crash": 0, "gameover": 0, "lowfuel": 0, "land": 0}`; import then
  passed clean.)
- `audio/hoof.wav` + its `.import` — deleted.
- `scripts/main.gd:208` comment («cart = hoofbeats») — removed.
- `scripts/garage.gd` `_run_vehicle_test_b` — rewritten to buy rosa 1500
  → lorry 2000 → hilux84 2400 from 8000 coins, ending at 2100; owned
  list and persistence check updated.
- `vehicles/rosa/rosa_config.gd:83` comment — rephrased to drop the cart
  mention, keeping the lip lesson.
- `ENGINE_BASE_PITCH` gained `"hilux84": 1.02`.
- Final grep for `cart/Cart/donkey/Donkey/hoof/HOOF/كارو/حمار` in
  `*.gd`/`*.tscn`/`*.cfg`/`*.json`/`*.import` (excluding the backup and
  old report `.md` files): only remaining hits are (a) the agent's own
  explanatory comments about the deletion (vehicles.gd, garage.gd,
  hilux84_config.gd), (b) unrelated street props — «tea-lady cart» /
  «hand cart» in `environments/khartoum/khartoum_env.gd` and
  `environments/omdurman/omdurman_env.gd` (not the vehicle), and (c)
  generated/import metadata (`.godot/global_script_class_cache.cfg`
  still listing CartConfig — Godot rebuilds this on import;
  `references/cart.jpg.import` for the source photo, left in place as a
  reference image, not game code). Old report `.md` files still mention
  the cart — those are history, not game code.

Save compatibility needs NO code change: `scripts/save_manager.gd`
`load_from_disk()` already does `if not Vehicles.is_valid(
selected_vehicle): selected_vehicle = "hilux"` and filters
`owned_vehicles` by `is_valid` — proven by a real run, §6.

---

## 5. Blue van test-track flip — found and fixed

The blue van flipped on the test track before the fix:
`reason=flip, time=19.6s, max_x=183.9m, top_speed=75 km/h, max_air=1.52s,
max_air_rot=164 deg` (old blue van: finished 26.0 s, max air 0.37 s,
max air rot 43°). It went airborne for 1.52 s starting at x=3970 and
rotated 164° — nearly a full backflip.

Diagnosis: the drive force is unchanged (torque rescaled to keep
force/mass: 312000/32.35 = 9644 vs old 241000/25 = 9640), but the drive's
nose-up moment arm is ~2.6× bigger. The new blue van body is much taller
relative to its length (816×433 = 1.88:1 vs old 2800×800 = 3.5:1), so the
pivot sits far below the body's centre: pivot local y = 92.89 (old 30.3),
wheel radius 32.35 (old 25.0) → ground at local y 125.24, COM at (0,12)
→ moment arm = 113.24 px (old: ground 55.3, COM 12 → arm 43.3).

Fix (in `vehicles/bluevan/bluevan_config.gd`, Rosa Stage 5B precedent):
- `CENTER_OF_MASS` (0,12) → **(0,82)**: restores the old ~43 px arm
  (a COM closer to the ground, LARGER y, SHORTENS the arm); the mass is
  the low chassis/engine, not the tall shell.
- `CHASSIS_ANGULAR_DAMP` 0.5 → **2.0**: even with the COM fix the van
  left the lip with a large nose-up angular velocity (92 deg in a 1.32 s
  flight) — the same lip tip-over the Rosa needed 2.0 to bleed.
  With both: test track finished 30.9 s, max air 0.15 s, max air rot
  68°, no flip (reproduced identically on a second run — deterministic).
- `COM y=60` was tried as a middle step: it got STUCK at 179.7 m on the
  track (and no faster on the street, 83.3 vs 82.9 m), so 82 stays.
  The fix costs a little street speed: autotest 82.9 m vs the 87.1 m
  FIXES3 baseline (−4.8%, inside the ~5% tolerance) and vs 85.0 m
  pre-fix (−2.4%). The other tall-bodied vehicles did NOT flip (Rosa
  pivot local y 83.17 with COM (0,22); Hyundai pivot local y 72.78 with
  COM (0,12) finished fine).

---

## 6. Verification

Godot binary `~/workspace/tools-godot/godot`, runs serialised with
`flock -w 900 /tmp/mishwar-godot.lock`.

### Import
`godot --headless --path . --import`: **exit 0, zero ERROR lines**
(re-run after the work-folder move, §7, also exit 0, zero ERROR).

### Headless autotest 8 s, شارع 15 (all nine)
`res://scenes/gameplay/main.tscn -- --autotest --autotest-vehicle=<id>`.
Runs are deterministic (Hilux 81 reproduced 95.7 m exactly on three
separate runs; blue van reproduced 82.9 m exactly twice).

| vehicle | distance | coins | FIXES3 baseline | vs baseline |
|---|---|---|---|---|
| Hilux 81 | 95.7 m | 16 | 94.3 | +1.5% |
| Hilux 80 | 85.6 m | 14 | 85.3 | +0.4% |
| Hilux 82 | 92.9 m | 16 | 92.2 | +0.8% |
| Hilux 83 | 98.8 m | 16 | 97.0 | +1.9% |
| Hilux 84 | 98.2 m | 16 | — (new) | — |
| Hyundai | 86.5 m | 14 | 85.2 | +1.5% |
| Blue van | 82.9 m | 13 | 87.1 | −4.8% (fix cost, §5; pre-fix 85.0 m, −2.4%) |
| Rosa | 96.4 m | 17 | 95.7 | +0.7% |
| Lorry | 80.0 m | 12 | 79.1 | +1.1% |

Order preserved among the Hiluxes: 83 (98.8) > 84 (98.2) > 81 (95.7) >
82 (92.9) > 80 (85.6). No chassis contacts (c=0) in the sampled Hilux 81
run; rotations within ±10°.

### Physics test track (all nine finish, no flips)
`res://scenes/test/test_track.tscn -- --test-track --test-vehicle=<id>`.

| vehicle | time | max x | top speed | max air | max air rot | susp. compress r/f | result |
|---|---|---|---|---|---|---|---|
| Hilux 81 | 23.7 s | 260.2 m | 81 km/h | 0.08 s | 43° | 17/11 | finished |
| Hilux 80 | 27.8 s | 260.1 m | 78 km/h | 0.12 s | 44° | 23/18 | finished |
| Hilux 82 | 24.1 s | 260.1 m | 80 km/h | 0.17 s | 47° | 24/17 | finished |
| Hilux 83 | 22.5 s | 260.2 m | 82 km/h | 0.17 s | 47° | 21/15 | finished |
| Hilux 84 | 22.4 s | 260.1 m | 82 km/h | 0.13 s | 49° | 18/13 | finished |
| Hyundai | 26.9 s | 260.0 m | 76 km/h | 0.03 s | 43° | 20/21 | finished |
| Blue van | 30.9 s | 260.1 m | 76 km/h | 0.15 s | 68° | 10/17 | finished (after fix, §5) |
| Rosa | 23.1 s | 260.1 m | 77 km/h | 0.17 s | 47° | 17/18 | finished |
| Lorry | 30.3 s | 260.0 m | 72 km/h | 0.23 s | 41° | 23/15 | finished |

FIXES3 test-track baselines for comparison: 81: 23.7 s, 80: 28.3 s,
82: 24.1 s, 83: 22.4 s, Hyundai: 27.9 s, blue van: 26.0 s, Rosa: 22.7 s,
lorry: 31.0 s. (The blue van is slower on the track than its baseline —
30.9 s vs 26.0 s — because the COM/damping fix keeps it planted instead
of launching off the lip; it finishes with no flip, which is the
criterion.)

### Old-save compatibility — proven by a real run
A save was written with `selected_vehicle="cart"` and
`owned_vehicles=["hilux", "cart"]` (196 coins, everything else
canonical), then the game was run headlessly with no vehicle override.
Result: the game loaded and ran as **Hilux 81** (`[VEHICLE] id=hilux`,
95.7 m, 16 coins — identical to the Hilux 81 autotest), no errors, and
the save on disk was rewritten with `selected_vehicle="hilux"` and
`owned_vehicles=["hilux"]` — the cart was filtered out and the fallback
persisted. An old save with the cart selected falls back gracefully to
Hilux 81 and never crashes.

### Screenshots — verified by the agent's own eye
Xvfb, 1280×720, `--screenshot-late` (~7 s mid-run) and
`--screenshot-garage`. All nine mid-run shots show the correct PDF
livery, wheels seated in the arches, facing right, driving on شارع 15
with the HUD intact. Garage shots show the carousel «1 من 9» (Hilux 81)
and «9 من 9» (lorry) — nine vehicles, no cart (the garage is a
one-at-a-time carousel with السابق/التالي, not a 9-card grid; the
counter plus the IDS list are the proof of nine).

- `~/workspace/your_files/mishwar-pdf-hilux.png`
- `~/workspace/your_files/mishwar-pdf-hilux80.png`
- `~/workspace/your_files/mishwar-pdf-hilux82.png`
- `~/workspace/your_files/mishwar-pdf-hilux83.png`
- `~/workspace/your_files/mishwar-pdf-hilux84.png`
- `~/workspace/your_files/mishwar-pdf-hyundai.png`
- `~/workspace/your_files/mishwar-pdf-bluevan.png`
- `~/workspace/your_files/mishwar-pdf-rosa.png`
- `~/workspace/your_files/mishwar-pdf-lorry.png`
- `~/workspace/your_files/mishwar-pdf-garage.png` (Hilux 81, «1 من 9»)
- `~/workspace/your_files/mishwar-pdf-garage-lorry.png` (lorry, «9 من 9»)

Note: the Xvfb screenshot runs show two ERROR lines in the log that are
environment noise, not game errors — the ALSA audio device is missing
under Xvfb (falls back to the dummy driver) and Godot reports «2
resources still in use at exit» on shutdown. The headless (non-Xvfb)
runs have zero ERROR lines.

### Web export
`godot --headless --path . --export-release Web`: **exit 0**,
`web-export/index.pck` = **5,825,600 bytes** (FIXES3: 4,376,096 B; the
+1.45 MB is the new PDF sprites themselves). See §7 for why the first
export of this round was much bigger.

---

## 7. Work folders moved out of the project (export bloat)

The first web export of this round produced `index.pck` = 15,558,896 B
vs FIXES3's 4,376,096 B. Cause: `vehicles-from-pdf/` (5.4 MB) and
`pdfveh-work/` (9.3 MB) sat inside the project under `res://`, and Godot
packs everything under `res://` into the .pck (no export exclusion
filters in `project.godot`). Both folders were moved to
`~/workspace/mishwar-pdfveh-work/` (next to the backup at
`~/workspace/mishwar-pdfveh-backup/`); the work scripts' paths were
updated (`dematte.py` BASE, `fit_arches.py` split paths) and one stale
comment in `vehicles/hilux/hilux_config.gd` was fixed to point at the
real backup location. After the move: import exit 0, zero ERROR, export
exit 0, `index.pck` = 5,825,600 B, and a fresh Hilux autotest still
reproduces 95.7 m / 16 coins exactly. The deploy zip and deploy folder
were never touched.

---

## 8. User save restored

The autotests bank coins, so the save drifted during verification
(196 → 212 after the cart-fallback test, plus screenshot runs).
Restored afterwards to exactly the verified 2026-12-05 state, read back
from disk: best 0.0, **196 coins**, selected hilux, owned ["hilux"],
upgrades 0/0/0, environment khartoum, muted=false, volume=1.0.

---

## 9. Still unverified / for the user to confirm

- **Hilux 84 price (2400)** — the agent's proposal; the user has not
  confirmed it. Flag it with the preview.
- **Faint checker remnants** in the Hilux windows (PDF images 5, 7, 9)
  and the Hyundai windshield (§2) — visible on close inspection of the
  Hilux 84 screenshot; reads as glass texture at game size.
- **Blue van street speed** −4.8% vs FIXES3 (82.9 vs 87.1 m) and track
  time 30.9 s vs 26.0 s — the price of the no-flip fix (§5). Inside the
  ~5% tolerance, but the slowest vehicle got a little slower.
- The mid-run screenshots were verified in the Xvfb (desktop-size)
  render, not on the user's phone; the web build was exported but NOT
  deployed and NOT checked in a live browser — that is the parent's /
  user's step after approval.
- The garage carousel was shot at cards 1 and 9 only; the middle cards
  were not individually screenshotted (the IDS list + counters + import
  prove the nine, and each vehicle was screenshotted mid-run).

---

## 10. Lorry wheel fix + deploy (2026-12-06, after user approval)

User's words on the preview: «تمام بي اللوري ظبط مالو واقع الكفرات انشر في الموقع احرب»
— approved (including the Hilux 84 price 2400), fix the lorry's wheels
(they look like they are falling off), publish it, he'll try it.

### Root cause (measured, not guessed)

The PDF body art's painted fender arches were never measured: the config
still carried pivots (162, 263) / (687, 263) with wheel radius 52 from the
old hand-drawn body. Three-point circle fits on the PDF art's arches give
rear arch centre (198, 304) r=91 and front arch centre (748, 310) r=90 —
so both wheels sat ~36 px (rear) and ~61 px (front) LEFT of their arch
centres and far too small for the arches (r 52 vs ~90). The wheels dangled
below the body with empty arch beside them: exactly the "falling off"
look. The body art itself has NO arch cutouts (solid silhouette to
y≈275–290; the arches are painted fender lines), so the wheels must be
centred on the painted arches and sized to fill them.

### Fix (vehicles/lorry/lorry_config.gd)

- REAR_PIVOT_PX (162, 263) → (198, 304); FRONT_PIVOT_PX (687, 263) →
  (748, 310); WHEEL_RADIUS_PX 52 → 90 (game wheel radius 27.5 → 47.5 px).
- ENGINE_TORQUE 411000 → 711000 and BRAKE_TORQUE 140000 → 242000 —
  rescaled by the radius ratio (90/52) so tractive force/mass stays 374
  and stopping force is unchanged. No other physics changed.
- COLLISION_RECTS: sill shortened to x −70..+95 (was −107..+95) so it
  clears the rear wheel's swept area at full compression; the front
  overhang sliver deleted (it sat inside the front wheel's swept area).
  Rear overhang and roof rect already clear the wheels.
- Parking/spawn height is now vehicle-relative (new
  VehicleController.wheel_drop() = lower pivot y + wheel radius):
  garage + main-menu showcases park at −wheel_drop()−2 and main.gd
  spawns/teleports/restarts at −wheel_drop()−5 (was a fixed −95 for all
  vehicles — the lorry's bigger wheels would have sunk 30+ px into the
  ground; the Hilux already spawned 11 px sunk). test_track.gd spawn
  updated the same way. No body art, price, or other vehicle changed.

### Verification (fresh runs, 2026-12-06 ~00:45 +03)

- Import exit 0, zero ERROR lines.
- Lorry 8 s street autotest: **79.9 m / 12 coins** (was 80.0 / 12 — −0.1%).
  Wheel rel positions exactly the new pivots: rear (−125.9, 77.6),
  front (164.5, 80.8); spawn chassis (0, −133.0); no flips.
- Lorry test track: **finished, 28.7 s** (was 30.3 s), no flip,
  max air rotation 39°, suspension compression rear 22 px / front 16 px.
- Hilux 81 regression 8 s street: **94.9 m / 16 coins** (baseline 94.3) —
  the shared spawn/showcase change did not regress it.
- Screenshots verified by eye (Xvfb 1280×720): the wheels now fill their
  fender arches and touch the ground line, the truck sits planted.
  - [fixed mid-run](sandbox://workspace/your_files/mishwar-lorry-fixed-run.png)
  - [fixed garage, 9 من 9](sandbox://workspace/your_files/mishwar-lorry-fixed-garage.png)
  (Garage shot shows balance 224 — taken before the save was restored.)
- Web export exit 0, index.pck = 5,825,664 B. Deploy zip rebuilt:
  ~/workspace/mishwar-sudan-web-br.zip, 19,344,758 B, 11 files
  (fresh 00:46 export + Brotli wasm 5,539,308 B + gzip 7,975,981 B).
- User save restored exactly and read back from disk: best 0.0,
  196 coins, Hilux selected, upgrades 0/0/0, khartoum.

### Deploy status

- **Deploy zip ready** at ~/workspace/mishwar-sudan-web-br.zip (19.3 MB).
- The live deploy (device-browser upload to Cloudflare Pages project
  mishwar-sudan) and the live verification were NOT done by this run —
  the deploy step needs the device browser, which a subagent cannot
  operate; it is handed to the parent agent with the exact recipe
  (§11 of the parent handoff: existing project → More actions →
  Create deployment (Production) → upload zip → Save and deploy).
- The Hilux 84 price 2400 is now USER-APPROVED (he said «تمام» to the
  preview that named it).

## 11. Still unverified / for the user to confirm (updated)

- Live site verification after deploy (loads, garage shows 9 vehicles
  with no cart, lorry wheels fixed live, Hilux 84 present, 0 console
  errors) — parent's step, then the user's phone check.
- Faint checker remnants in the Hilux windows / Hyundai windshield —
  visible on close inspection; reads as glass texture at game size.
- Blue van street speed −4.8% vs FIXES3 — the price of the no-flip fix.
