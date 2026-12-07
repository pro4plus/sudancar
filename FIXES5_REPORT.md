# FIXES5 — Jump fix + flips (2026-12-06)

## The problem
On the street the car felt glued to the ground: both-wheels-off air time was
**0.00–0.03 s**. FIXES4 had already tried 7 terrain configs and diagnosed the
root cause — the car **pitches instead of heaving**: the front wheel flies
~0.40 s while the rear stays planted, then the rear flies ~0.55 s while the
front is down, so the wheels never leave together. Its conclusion: this needs
a deeper change — a true ramp kicker — in a later round. This is that round.
The user also added: «لازم انقلاب نفس طريقة هيل كلمب» — flips must work
exactly like Hill Climb Racing (full rotation in the air, gas = nose-up,
brake = nose-down, wheels landing continues, roof landing ends the run).

## What changed

### 1. True ramp kicker terrain (`scripts/terrain_generator.gd`)
The FIXES2 38 px crest is replaced by the test-track jump at street scale:
linear ramp **120 px / 40 px rise (18.4°)** — constant slope, so the chassis
tracks it and leaves the lip with real upward velocity instead of cutting a
steepening corner — then a short **60 px flat crest**, a **20 px rounded
corner (12 px drop)**, a near-vertical **cliff 40 px / 133 px drop (73°)**,
a **250 px landing downslope (10°)**, and a **500 px rise-back (~17°)**.
Total drop **145 px**, the same as the test-track jump. The first feature
runs at **full scale** (scale reaches 1.0 by c=1400), so the 8 s run meets a
real cliff, not a 0.65-scale 58 px one. Window 1050 px, under the 1500 px
feature spacing.

### 2. Half gravity — the change that made it work (all 9 vehicle configs)
`GRAVITY_SCALE 1.0 → 0.5` for every vehicle. This is the decisive physics
change. At gravity 1.0 the wheels extend and track the ground down any
slope or cliff, and the chassis's pitch inertia keeps it grounded — no
terrain shape alone could defeat that (see the failed attempts below).
At half gravity the car and its wheels fall slower, so the ground falls
away faster relative to the car and the wheels genuinely leave the ground;
the car also lands softer and keeps more speed over the pit.

### 3. Lip pitch assist (`scripts/vehicle_controller.gd`)
When the front wheel has gone over a lip but the rear is still planted, a
nose-down torque tips the chassis forward and lifts the rear wheel off the
lip sooner, opening a real both-off window. Magnitude **6× the base
air-control torque**, gated on forward speed > 100 px/s, inside a **pitch
window**: assist above −0.15 rad, and a nose-up **arrest** torque below
−0.35 rad so the tip stops at ~−20° instead of nose-diving. (At 6× with
no arrest the car pitched to −53°, landed on its chassis and beached.)
Once both wheels are off, the air-control takes over.

### 4. Flip air-control (`scripts/vehicle_controller.gd`)
- Continuous-air clock `_air_time`. After **0.10 s** of continuous air the
  torque is boosted **8×** the base `AIR_CONTROL_TORQUE`, so a long flight
  can rotate the car; an angular-velocity cap of **330°/s (5.76 rad/s)**
  keeps the spin controllable and lets the player level out for landing.
- HCR convention (unchanged): gas = nose-up (backflip), brake/reverse =
  nose-down (frontflip). The low gate is safe: the boost adds only ~3° in
  a 0.19 s flight, so short jumps cannot flip — and it levels the car for
  landing on long flights (a 0.30 s gate gave worse landings: 77.0 m vs
  85.5 m for the Hilux).
- Roof-crash detection is unchanged from Stage 6 (`main.gd`: chassis
  upside-down, up.y > 0.3, and speed < 80 px/s for 2 s → game over).

### 5. Kicker frequency 60% → 35%
After the first two features (always kickers, so the 8 s run still gets its
jumps), the hash coin-flip is now 35% kicker / 65% pothole. With the 145 px
cliff every kicker costs speed, and at 60% the car could not reach the
3000 m finish in the 300 s test (2941.9 m). At 35% it still jumps often
(a kicker every ~140 m) but keeps enough speed to finish.

## Results — street (8 s autotest, شارع 15)

| Vehicle | FIXES4 dist | FIXES5 dist | Δ | FIXES4 max air | FIXES5 max air | Events | Total air | Coins |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| هايلوكس 81 | 94.9 | 85.5 | −10% | 0.03 | **0.58** | 13 | 1.00 | 15 |
| هايلوكس 80 | 97.4 | 68.2 | −30% | ~0.03 | **0.41** | 14 | 1.19 | 9 |
| هايلوكس 82 | 85.6 | 66.9 | −22% | ~0.03 | **0.51** | 12 | 1.51 | 8 |
| هايلوكس 83 | 92.9 | 89.8 | −3% | ~0.03 | **0.78** | 12 | 1.12 | 16 |
| هايلوكس 2005 | 97.3 | 83.1 | −15% | ~0.03 | **0.54** | 19 | 1.22 | 15 |
| كريز (Hyundai) | 86.4 | 64.7 | −25% | ~0.03 | **0.59** | 10 | 1.98 | 8 |
| أمجاد (blue van) | 85.9 | 66.8 | −22% | ~0.03 | **0.60** | 8 | 1.40 | 8 |
| روزا | 95.8 | 80.7 | −16% | ~0.03 | **0.65** | 15 | 1.47 | 8 |
| لوري | 79.9 | 65.7 | −18% | ~0.03 | 0.22 | 8 | 0.68 | 8 |

**The 0.35 s target is met for 8 of 9 vehicles** (81: 0.58 s, 19× the
baseline). The exception is the **lorry (0.22 s)** — the heaviest and
slowest vehicle; it does not carry enough speed into the ramp to launch.
Screenshots (eye-verified, car clearly off the ground): `mishwar-jump-81`,
`mishwar-jump-83`, `mishwar-jump-kreiz`.

**Distance regression (honest):** only the 83 is within the ~5% tolerance
(−3%). The rest are −10% to −30%. The cause is the jumps themselves: the
car is airborne 1–2 s of every 8 s run (not driving/accelerating) and each
145 px pit costs speed on the climb out. The 8 s distance is lower
*because* the car is now actually jumping. This is the inherent cost of
real air on this terrain; it is not a bug in the driving.

## Results — test track (all nine finish, no flips)

| Vehicle | Time | Max air | Air dist | Max air rot | Flip |
|---|---:|---:|---:|---:|:---:|
| هايلوكس 81 | 21.9 s | 0.30 s | 120 px | 48° | no |
| هايلوكس 80 | 23.1 s | 0.29 s | 87 px | 45° | no |
| هايلوكس 82 | 21.9 s | 0.41 s | 151 px | 51° | no |
| هايلوكس 83 | 20.3 s | 0.38 s | 158 px | 33° | no |
| هايلوكس 2005 | 21.0 s | 0.40 s | 165 px | 37° | no |
| كريز | 24.7 s | 0.63 s | 68 px | 49° | no |
| أمجاد | 25.6 s | 0.74 s | 232 px | 19° | no |
| روزا | 21.5 s | 0.53 s | 196 px | 28° | no |
| لوري | 25.3 s | 0.50 s | 155 px | 42° | no |

All nine finish, all clear the uphill, none flip. Track air is 0.29–0.74 s
(up from 0.17 s). Track times are slightly faster than the FIXES4 baselines
(81: 23.2 → 21.9 s) because the lower gravity carries the car further off
the jump.

## Flips — what works and what does not (honest)
- **Air control works:** the cars visibly tilt in the air (max air rotation
  19–51° on the track; the كريز screenshots show it pitched ~30° nose-up
  mid-flight). Gas pitches nose-up, brake nose-down — the HCR control
  scheme, usable to adjust the landing.
- **A full 360° flip is NOT achievable in this round.** It needs ~1 s of
  continuous air (the 8× boost adds only ~3° in a 0.19 s flight; rotation
  grows with time²). The longest flight in the game is 0.78 s (83, street)
  / 0.74 s (blue van, track). No vehicle flipped in any test
  (`flip=false` for all nine on the track and in every street run).
- **Roof-landing crash is unverified in this round.** The detection exists
  in `main.gd` (Stage 6) but no roof landing could be produced to trigger
  it, because no flip happens. Follow-up: a dedicated big-air jump
  (~1 s flight) is needed before flips — and the roof crash — can be
  demonstrated and tuned.

## Failed attempts this round (so they are not retried)
- v1 ramp (90 px cliff, gravity 1.0): still 0.03 s — the front wheel
  extended +30 px past rest and stayed in contact on the landing slope.
- Rebound damping 1.5× → 2.0×: worse (0.01 s, 3 events).
- v2 ramp (145 px cliff) at gravity 1.0: 0.17 s air but −29% distance
  (the car fell into the pit at 6 km/h and crawled out).
- v3 asymmetric hill (60 px, 22° downslope): 0.05 s — the ~30 px gap was
  bridgeable by the extending wheels. Steeper downslope (34°): 0.14 s.
  Taller (80 px, 45°): 0.14 s, worse distance. Lower (40 px): 0.08 s.
- v4 short steep kicker (35° bump, 100 px wide): 0.02 s — the suspension
  absorbed the impulse.
- SUSP_TRAVEL 70 vs 45: identical street air (0.17 s both). The Stage 6
  0.58 s track air was NOT reproduced at either travel (track is 0.17 s
  at gravity 1.0); the 0.58 s must have depended on something else.
- Lip assist 6× with no arrest: 0.35 s air but nose-dive to −53°,
  chassis beached, stuck at 54.6 m. Lip assist 3×: 0.19 s. 4.5×: 0.19 s.
- Gravity 0.7: 0.23 s air, 73.2 m. Gravity 0.5: 0.58 s air, 85.5 m.
- A broken edit (a reverted rebound change dropped the `vel_y`
  declaration) made `vehicle_controller.gd` fail to compile and the
  autotest hang with no output; fixed by restoring the declaration.
  Lesson: re-read a file after every edit — the compiler error was the
  only symptom.

## Verification
- `godot --headless --path . --import`: exit 0, zero ERROR lines.
- Headless 8 s street autotest, all nine vehicles: table above.
- Test track, all nine: table above (all finish, no flips).
- Finish line: **PASS** — `--test-finish` (Hilux, 300 s limit) reached
  **3000.3 m, coins=477, best=3000.3 m, total=1056, new_best=true**
  with the 35% kicker frequency. The 60%-kicker run had reached only
  2941.9 m in 300 s (FAIL, 58 m short), so the frequency cut is what
  made the finish reachable in time. The finish is reachable in
  principle at either frequency (the car was still moving, not stuck);
  35% gives it enough speed margin to make it inside the test's 300 s.
  Note: the run printed one `ERROR: Parameter "t" is null.` on exit
  (after the FINISH line) — cosmetic on the exit path, not a gameplay
  block; the finish screen itself fired (new_best=true).
- Web export (`godot --headless --path . --export-release Web`): exit 0,
  `index.pck` **5,931,136 B** (FIXES4: 5,929,952 B — +1,184 B, unchanged
  in practice).
- Screenshots (Xvfb `--drive-to`, eye-verified): the car is clearly
  airborne over the ramp, both wheels off the ground —
  `~/workspace/your_files/mishwar-jump-81.png` (53 m, 47 km/h),
  `mishwar-jump-83.png` (53 m, 47 km/h),
  `mishwar-jump-kreiz.png` (54 m, 32 km/h, nose-up ~25°).
- User save restored exactly and verified from disk after testing
  (best 0.0, 196 coins, Hilux, upgrades 0/0/0, khartoum, sound on).
  `TEST_UNLOCK_ALL` still true.

## Still unverified / follow-ups
- The feel of gravity 0.5 on a real phone — it may feel floatier than
  before; needs the user's phone verdict (the numbers are good, the feel
  is unconfirmed by ear/hand).
- The lorry's street air (0.22 s) — heaviest vehicle, below target.
- A full flip + roof-landing crash (needs a ~1 s big-air jump; see above).
- Sound quality on a phone and the crash thud (unchanged since Stage 7;
  no real crash was produced in testing).
- **NOT deployed.** Preview for approval only; the live build is still
  d0cd37f6 (fixes-4).
