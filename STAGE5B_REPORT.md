# STAGE 5B REPORT — Remaining vehicles: Rosa, donkey cart, lorry
Date: Sat 2026-12-05. Project: `~/workspace/mishwar-sudan/` (Godot 4.3, GL Compatibility).
Status: BUILT, verified, preview screenshots ready. NOT deployed — Stage 6 publish approval is still open, and the brief says do not deploy.

## What the user asked (his words)
«واصل لبقية السيارات كلها الارسلتها لك كذلك هذا اللوري ارسمه بذون الاشياء الشاحنها» — continue with ALL the remaining vehicles I sent you, and draw this lorry WITHOUT the things loaded on it. Then the correction: «كارو حمار وليس حصان» — it is a DONKEY cart, not a horse. This stage comes before the planned Stage 7 (sounds); Stage 6 (Omdurman + fixes) is built and awaiting his publish approval.

## The three vehicles

### 1. روزا (Rosa bus) — 1500 notes — `vehicles/rosa/`
- Reference: `references/rosa.jpg` (user photo `104610_4_mazk.jpg`, white/blue Rosa minibuses, front 3/4 view).
- Body `rosa_body.png` (1920×1280, downscaled from 2880×1920): white/blue minibus facing right, roof rack, curtained windows, sliding door CLOSED (the photo shows it open with a person standing in it — no people drawn), blank number plates, empty wheel arches, no garbled text, no "ROSA" badge (would render garbled).
- Wheels `rosa_front_wheel.png` = `rosa_rear_wheel.png` (512×512): steel bus wheel, centred.
- Base physics (`rosa_config.gd`, class RosaConfig): chassis mass 24 / wheel mass 5, engine torque 380,000, brake 120,000, air control 170,000, max speed 650 px/s, suspension 2800/100, travel 70, friction 1.0, tank 130, COM (0, 22), angular damp 2.0, wheelbase 207.6 px, wheel radius 24.7 px. Force/mass ≈ 453. Heaviest motor vehicle; biggest motor-vehicle tank.
- Character: big passenger bus — heavy, slow top speed, long range. Over a 40 s run it is essentially tied with the Hilux (578.1 m vs 581.3 m) but finishes with more fuel (67% vs 57%).

### 2. كارو حمار (donkey cart) — 300 notes — `vehicles/cart/`
- Reference: `references/cart.jpg` (user photo `104662_2_nn9q.jpg`, dark brown donkey harnessed to a long flat wooden cart bed with one big black-tyre wheel, desert sand).
- **The animal is a DONKEY — grey-brown, long upright ears, short upright mane, smaller than a horse. Never a horse.** The first horse-body generation was discarded after the user's correction.
- Body `cart_body.png` (2688×928): donkey facing RIGHT pulling a long flat wooden plank bed on metal shafts, harness + saddle blanket, sacks under the far-left end of the bed; no wheels in the body, no text, no watermark.
- Wheels `cart_front_wheel.png` = `cart_rear_wheel.png` (512×512): big black tyre, 5-spoke steel rim, centred. Known cosmetic point: the wheel's spoke gaps are opaque white (17/24 samples near-white at r=84 px). The Hyundai wheel also has light gaps (10/24, ~236), so the convention exists, but the cart's are pure white (255). Acceptable at game size; noted, not a blocker.
- Base physics (`cart_config.gd`, class CartConfig): chassis mass 10 / wheel mass 3, engine torque 220,000, brake 80,000, air control 90,000, max speed 480 px/s, suspension 1800/60 (soft, slightly bouncy), travel 70, friction 1.0, tank 150 (biggest tank — a slow cart needs the range), COM (-55, 10), wheelbase 230.0 px, wheel radius 38.0 px. Lightest vehicle, slowest, bounciest.
- Character: light, modest torque, slightly bouncy — a fun, distinctive vehicle. The two big wheels under the long bed read as one tandem pair, like a wagon (the real cart has one axle; the game needs two wheel pivots).

### 3. لوري (lorry) — 2000 notes — `vehicles/lorry/`
- Reference: `references/lorry.jpg` (user photo `104609_12_7llz.jpg`, old blue lorry, blue cab + dark flatbed with side rails, LOADED with orange gas cylinders).
- **Drawn WITHOUT the cargo — NO orange cylinders, empty flatbed — per the user's explicit instruction.** The screenshot `mishwar-stage5b-lorry.png` shows the empty flatbed.
- Body `lorry_body.png` (1920×1184): blue rounded cab facing right, sun visor, long empty dark flatbed with vertical rails, fuel tank under the bed, empty arches, no garbled text.
- Wheels `lorry_front_wheel.png` = `lorry_rear_wheel.png` (512×512): big black truck tyre, centred.
- Base physics (`lorry_config.gd`, class LorryConfig): chassis mass 28 / wheel mass 6, engine torque 420,000, brake 140,000, air control 190,000 (deliberately lower than mass-scaled 262k so the heaviest vehicle is harder to flip), max speed 520 px/s, suspension 3000/100/70, friction 1.0, tank 140, COM (0, 15), wheelbase 279 px, wheel radius 28.1 px. Force/mass ≈ 374. Heaviest and slowest motor vehicle on the street; biggest tank after the cart.
- Character: heaviest and slowest, biggest tank — the workhorse.

### Not a vehicle
The blurry plastic-bag photo (`104653_3`) is NOT a vehicle. Nothing was built from it.

## Garage
- `scripts/vehicles.gd`: IDS = ["hilux", "hyundai", "bluevan", "rosa", "cart", "lorry"]; names روزا / كارو حمار / لوري; prices 1500 / 300 / 2000 (following the existing scale: Hilux free, Hyundai 500, blue van 1000); descriptions «حافلة ركاب كبيرة» / «كارو حمار خفيف» / «لوري قديم ثقيل». TEST_UNLOCK_ALL stays true, so all six are selectable for testing without purchase; prices stay visible.
- `scripts/garage.gd`: cards HBoxContainer → GridContainer, columns=3, same 400×78 card design; upgrade rows moved down to fit; hint moved next to the back button. Screenshot `mishwar-stage5b-garage.png` shows all six cards; the parked showcase truck sits ~11 px behind the second card row's bottom edge (cosmetic, cards remain readable).
- Selection persists in `save.cfg` `[vehicles]` (`selected_vehicle`, `owned_vehicles`); the menu shows the current vehicle name. Upgrades shared per account (existing decision).

## Verification

### Import
`godot --headless --path . --import` — exit 0, no errors.

### Street autotest, 8 s, stock upgrades (final matrix, both environments identical)
| Vehicle | Distance | Banknotes | Fuel left | Top speed |
|---|---|---|---|---|
| Hilux | 97.3 m | 13 | 82% | 54 km/h |
| Hyundai | 88.5 m | 12 | 84% | 50 km/h |
| Blue van | 91.0 m | 12 | 85% | 50 km/h |
| **Rosa** | **101.5 m** | **14** | **86%** | **55 km/h** |
| **Donkey cart** | **74.2 m** | **11** | **88%** | **42 km/h** |
| **Lorry** | **81.4 m** | **12** | **87%** | **44 km/h** |
Zero ERROR lines in all 12 runs. Existing three did not regress (Hilux 97.3 m / 54 km/h matches Stage 6 exactly).
- 40 s long autotest: Rosa 578.1 m / 97 coins / 67% fuel; Hilux 581.3 m / 97 / 57%. The Rosa's 8 s advantage is a short sprint only — over a real run the Hilux's higher top-speed cap (750 vs 650) pulls ahead, and the Rosa finishes with more fuel. Its "slow bus" character holds over distance; the 8 s numbers are noted honestly here rather than hidden.

### Physics test track (all six finish)
| Vehicle | Time | Distance | Top speed | Longest air | Max air rot | Flip |
|---|---|---|---|---|---|---|
| Hilux | 24.3 s | 260.2 m | 81 km/h | 0.58 s | 41° | no |
| Hyundai | 28.5 s | 260.2 m | 75 km/h | 0.90 s | 36° | no |
| Blue van | 25.4 s | 260.2 m | 76 km/h | 0.30 s | 41° | no |
| **Rosa** | **28.6 s** | **260.1 m** | **78 km/h** | **0.60 s** | **83°** | **no** |
| **Donkey cart** | **34.2 s** | **260.0 m** | **69 km/h** | **0.20 s** | **42°** | **no** |
| **Lorry** | **30.3 s** | **260.1 m** | **72 km/h** | **0.25 s** | **38°** | **no** |
All six finish the full ~267 m track (flat, bumps, 16.7° uphill, downhill, valley, jump, uneven landing). Existing three match Stage 5/6 times.

### Purchase / select / persist (TEST_UNLOCK_ALL temporarily false, restored true after)
- `--test-vehicles` (existing two vehicles): PASS.
- `--test-vehicles-b` (new test): seeds 5000 coins, buys Rosa 1500 → 3500, lorry 2000 → 1500, cart 300 → 1200; insufficient-funds guard (Rosa refused at 200 coins); not-owned select guard (Rosa refused); select lorry; reload persistence check; original save restored. PASS.
- `--test-unlock` (flag true): PASS — all six selectable with 0 coins, prices visible, no ownership granted, original save restored.
- Original save restored after all tests (best 0.0 m, 161 coins, Hilux selected, upgrades 0/0/0 — verified from disk).

### Screenshots (Xvfb, verified by eye)
- `~/workspace/your_files/mishwar-stage5b-garage.png` — garage, all six cards.
- `~/workspace/your_files/mishwar-stage5b-rosa.png` — Rosa mid-run on شارع 15 (37 m, 54 km/h).
- `~/workspace/your_files/mishwar-stage5b-cart.png` — donkey cart mid-run (26 m, 39 km/h); the donkey, bed, sacks and two big wheels all read clearly.
- `~/workspace/your_files/mishwar-stage5b-lorry.png` — lorry mid-run (30 m, 44 km/h); **the flatbed is EMPTY, no orange cylinders.**
- `~/workspace/your_files/mishwar-stage5b-lorry-jump.png` — lorry at the apex of the test-track jump, empty flatbed visible.
(The `ERROR: status < 0 ... ERR_CANT_OPEN` line on Xvfb runs is pre-existing and unrelated — see Stage 6.)

### Web export
`godot --headless --path . --export-release Web` — exit 0. `index.pck` 8,808,896 bytes (8.4 MB), up from 6.1 MB in Stage 6 — the +2.3 MB is the three new vehicles' sprites (Rosa 1920×1280 body + wheels, lorry 1920×1184 body + wheels, cart 2688×928 body + wheels). The deploy zip would be ~21 MB, still under Cloudflare's 25 MB direct-upload limit. NOT deployed (Stage 6 publish approval still open).

## Tuning history — the two hard problems (what was wrong, what fixed it)

### Donkey cart: stalled, then flipped, in the test-track bumps
1. First build: COM at (0, 10), 11 px AHEAD of the front wheel pivot (-11), wheelbase 109.9 px. The chassis sat ~4° nose-down, the front spring carried >100% of the weight and the driven rear wheel was unloaded (contact r=0 at t=0 on the street log). It drove on the street (59.5 m) but stalled in the test-track bumps at 877 px.
2. COM moved to the wheelbase midpoint (-66, 10): barely changed it (stuck at 888 px). The COM was not the main cause.
3. Per-second debug on the track showed the real cause: the front overhang rect under the donkey (188×2 at (121, 14), extending 215 px ahead of the centre and only ~66 px above the wheel bottoms) touched the ground in the bumps (chassis contacts c=2 at t=5); once it dragged, its friction braked the cart and levered it nose-down to 43°, beached on its belly with the driven rear wheel in the air (r=0, rear wheel free-spinning at 11.2 rad/s). Fix: removed the front overhang, the rear overhang and the rear riser — the donkey's legs/head are visual only; the wheels + sill are the only ground contact the cart needs.
4. With the overhangs gone the cart no longer beached — but then it FLIPPED (118°) in the bumps: a 110 px wheelbase cannot steady a 468 px body with a 215 px front overhang (the donkey). Fix: widened the wheelbase to 230.0 px (rear pivot to body x=368, front pivot to body x=1688 — both still under the bed, rear under the bed's back end, front under the bed's front end by the harness), COM to the new midpoint (-55, 10), sill widened to 154 px to span the new gap (~17 px clear of each wheel). The cart now finishes the track in 34.2 s and drives the street at 74.2 m / 42 km/h (up from 59.5 m — the wider base also fixed the street nose-down attitude).

### Rosa: flipped off the test-track jump lip, five times
The bus arrived at the jump lip at ~25 km/h, tipped over the edge, fell 145 px nose-down and flipped at 5319 px (109°). Five configurations flipped identically there, which showed the cause was not the parameter being changed each time:
1. Torque 340k → 380k (arrive faster): it got over the lip but BACKFLIPPED (109°, flip at 5319 px) — the extra speed gave it a longer flight and the air-control torque over-rotated it. Reverted the air-control part.
2. Air control 170k → 250k: still flipped (109°) — the rotation happens on the ground at the lip, not in the air; air torque was irrelevant. Reverted to 170k.
3. COM (0, 18) → (0, 10): identical flip. COM height does not drive the lip tip-over.
4. COM → (20, 10) (load the front wheel): identical flip. Moving the COM forward lengthened the tip-over lever (COM further ahead of the rear wheel) — wrong direction.
5. COM → (0, 22) + torque back to 340k (shorten the drive moment arm): identical flip at 5300 px. The drive-moment theory was wrong too.
6. Removed the front + rear overhang rects (76×2 planes at the nose and tail, ~82 px above the wheel bottoms): the bus flew further (1.17 s air, 78 px) but tumbled 164° — the overhangs had been ANCHORING the nose on landing; without them it tumbled freely. The anchor was a symptom, not the root.
7. Angular damp 0.5 → 2.0: no more flip (max rot 87°) but STUCK at 5493 px on the landing rise — it landed nose-down ~87° and could not drive out. The rotation was damped but the landing attitude was still bad.
8. **The fix that worked: torque 380k + max speed 550 → 650.** The real cause was arrival speed all along: the torque falloff (1 − v/max_speed) at 45 km/h left the bus with only 24% torque on the 18° climb, so it bled from 67 to 25 km/h and tipped over the lip instead of flying it. Softening the falloff (36% torque at 45 km/h) lets it arrive at ~35 km/h and fly the gap (0.60 s air). With angular damp 2.0 (a bus is pitch-stable by nature) it lands and finishes in 28.6 s. Torque 360k was tried to bring the street numbers down and the bus stuck on the landing rise again (5515 px) — 380k is the known-good value.
- Honest note: with 380k/650 the Rosa's 8 s street numbers (101.5 m / 55 km/h) sit just above the Hilux (97.3 m / 54 km/h) — a short-sprint effect. Over 40 s the Hilux pulls ahead (581.3 m vs 578.1 m) and the Rosa finishes with more fuel (67% vs 57%). The bus stays the heaviest vehicle with the biggest motor-vehicle tank; its "slow" character holds over distance.
- The Rosa's max air rotation on the track (83°) is the highest of the six — it still pitches hard off the lip and lands steep, but it recovers and finishes. Worth watching in playtesting; the lorry (38°) and cart (42°) are calmer.

## Files changed
- New: `vehicles/rosa/` (sprites + `rosa_config.gd`), `vehicles/cart/` (sprites + `cart_config.gd`), `vehicles/lorry/` (sprites + `lorry_config.gd`), `references/rosa.jpg`, `references/cart.jpg`, `references/lorry.jpg`.
- Edited: `scripts/vehicles.gd` (six IDs, names, prices, descriptions; TEST_UNLOCK_ALL still true), `scripts/garage.gd` (3-column grid, rows moved, hint moved), `scripts/test_track.gd` (temporary per-second debug added for diagnosis, then REMOVED — verified 0 occurrences of TRACK-DBG remain).
- Not touched: deploy folder / deploy zip, Stage 6 environment code, existing three vehicle configs, `main.gd` physics.

## Caveats (stated plainly)
- The Rosa's test-track jump is its weakest moment: 83° max air rotation, steep landing. It finishes, but it is the least graceful of the six off a big jump.
- The cart wheel's spoke gaps are opaque white (see above) — visible in a close-up, fine at game size.
- The garage showcase truck sits ~11 px behind the second card row's bottom edge (cosmetic).
- HCR feel is compared against the 13 characteristics in `PHYSICS_REFERENCE.md`, not watched footage (same caveat as Stage 5).
- The flip game-over path is shared with the verified `_end_run` path, but no actual flip-ending run occurred in these tests (the Rosa's flips happened on the test track, which ends the run with a summary, not the game-over screen).
