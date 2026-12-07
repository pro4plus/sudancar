# Mishwar Sudan — physics solve report (2026-12-07)

Solves the port-patch-v2 physics problems by tuning (no redesign-physics
copy). Scratch tree only; main project untouched. Godot 4.3, TIME_DILATION
2.0 kept (measured — see §6).

## What was broken (baseline, port-patch-v2 on FIXES6)

- Finish unreachable: 1020 m max, truck wedges upside-down in a pit with
  NO game over (run sits to the 300 s timeout).
- Flips 0/18. 3 Hiluxes (80/82/83) roof-crash at the first big jump k=5.
- 8 s autotest Hilux 81: 111.1 m, 8 coins, max air 1.91 s, max rot 65°.

## What changed and why

### 1. Roof-crash / inverted-wedged detector — `scripts/main.gd`

New `_inv_slow_timer`: inverted (wrapped rotation past 120°) + any ground
contact (chassis or wheels) + speed < 10 km/h sustained 0.75 s → game over
`flip`. Timer only resets when clearly upright (< 60°), fast (> 15 km/h),
or fully airborne; rocking in the 60–120° grey zone holds it. A real
mid-flip is fully airborne, so the contact gate cannot false-trigger.
Old 2 s detector kept as backstop. Verified: `--test-roofcrash` PASS in
1.3 s (was: run sat to timeout).

### 2. Flip governor — `scripts/vehicle_controller.gd`

Plain prototype torque gave only ~1.15 rad/s² on the Hilux (2 s flight ≈
130°, never a flip; 0/18 measured). Added, all inertia-proportional so the
nine vehicles keep their relative tuning:

- Big jumps: boost after 0.30 s air, ramp 2× → PEAK 17× by 0.60 s air
  (`AIR_BOOST_AFTER_BIG`, `AIR_BOOST_RAMP_END`, `AIR_BOOST_PEAK`).
  `_air_on_big` latches at takeoff (the boost previously cut out mid-flight
  because `is_big_jump()` goes false past centre+810 px while port flights
  travel ~2200 px).
- PD levelling at 355° (`FLIP_LEVEL_AT` 6.196 rad; gains KP 31.5·I,
  KD 2.0·I, MAX 59·I) so the truck settles at exactly one flip.
  The PD is a strong servo that CLAMPS rotation at its target: a 340°
  target made Hilux k=5 regress 388° → 348° once spin-up got fast enough
  to reach 340° early; 355° lets momentum carry it past 360°.
- Spin cap 5.0 rad/s (`AIR_MAX_W` 10.0, applied only in the torque's
  direction, never fighting a correction).
- Ordinary kickers: base torque only (`ORDINARY_BOOST_MULT` 1.0), 35°
  per-flight cap, past the cap torque cuts to 0. The redesign's 2×
  over-rotates in the port (max_air_rot 89° vs 65° baseline — the torque
  cuts at 35° but momentum coasts the truck to near-vertical on a street
  hop). Base torque keeps street hops near the baseline.
- `disable_flip_boost` is now honored (big-jump boost caps at 1×), so
  `--test-finish` (no-flip terrain check) works again.
- PEAK tuning history: 16 → rosa k=5 359°, hilux83 k=11 348°,
  lorry k=11 353° (all 1–12° short); 18 → rosa k=5 passes (360°) but
  Hilux k=5 regresses 388° → 349°; 17 is the compromise (Hilux k=5 363°,
  rosa k=5 360°).

### 3. Rear wheel free-spins in the air — `scripts/vehicle_controller.gd`

With gas off in the air the coast torque braked the rear wheel to a dead
stop (measured 13.3 → 0 rad/s over one flight), so the truck landed on a
dead drive wheel and tipped forward over its nose (the k=19 kicker wedge
at ~1000 m). In the air the wheel now free-spins (HCR feel); on the ground
engine braking still applies. This alone got the truck past k=19
(1019.9 m → 1215.8 m).

### 4. Auto-level assist — `scripts/vehicle_controller.gd`

Airborne with NEITHER pedal held, the truck eases toward level (gentle PD,
capped at the base air torque). The cliff lips pitch the truck nose-down
~70°/s at takeoff and pure mod (gas off in the air) has no correction, so
the truck landed nose-first and wedged (k=19 kicker, k=23 big jump: the
truck pitched −11° → +58° in 1 s and tumbled to 203°). Gas/brake override
the assist, so flip control stays the player's; the assist never flips the
truck (it stops at level) and never fights a held pedal. With it, the
k=19 probe passes (max rot 24°, was 203°) and the finish is reachable.

### 5. Test fixes — `scripts/main.gd`

- Flip test now measures the flight that started over a big jump
  (latched `_takeoff_on_big`); previously it quit early on long hill
  flights on the approach, so all k=11 numbers were invalid.
- Flip-test timeout 15 s → 20 s: the rosa's k=11 flight alone is 6.44 s
  and the approach is ~8.7 s, so the test timed out 0.1 s before the
  landing even though the flip had completed (403°, flips=1).
- New `--test-flip-mod` probe (teleport + modulated gas: on while
  grounded, off in the air) and `--test-flip-mod-smart` (skilled-player
  feathering: gas in the air only to lift a nose-down truck over an
  ORDINARY kicker, never over a big jump — it uses the same latched
  `_takeoff_on_big` the flip boost uses, so the two can never disagree).

### 6. TIME_DILATION 1.0 vs 2.0 — measured, 2.0 kept

Hilux 81, same code, only the constant changed:

| | td=1.0 | td=2.0 |
|---|---|---|
| 8 s autotest | 317.5 m, 41 coins, 45 air events, max_air 0.94 s | 115.2 m, 8 coins, 9 air events, max_air 1.87 s |
| flip k=5 | 47° in 0.67 s flight (MEASURED) | PASS 392° |
| jump-mod k=5 | FAIL — flip crash at 325.9 m (max_rot 148°) | PASS |

At td=1.0 the truck is ~2.8× faster but bounces constantly (terrain too
short/rough for prototype speed), the 0.67 s flight is too short for the
governor (tuned in real seconds) to engage, and the big jump throws it
into a tumble even with gas off. td=2.0 kept. Rotation per flight is
invariant under time dilation in theory (α ∝ 1/td², flight time ∝ td),
so td=1.0 could not fix flips by itself.

### 7. Redesign UI + icon merged — from main commit `06642aa`

New main menu, one-screen garage (9 PDF vehicles only), two-card
environment select, Hilux logo icon (`icon.png` + `icon/*.png` — identical
to main's, no upload needed). Merged ONLY the UI/icon parts; the
redesign's broken physics values were NOT copied. Port's camera +/−
controls kept (range 0.55–1.8); zoom persistence merged
(`save_manager.gd` `camera.zoom`, port default 1.0, clamped 0.55–1.8;
wired in `main.gd` `_ready` + `set_camera_zoom`).

### 8. Garage test-c fixed

The redesign's `garage.gd` (merged wholesale) already seeds 5000 coins,
matching the test expectations — the pre-existing 8000-vs-5000 test bug
is gone with the merge. All five garage tests PASS (see §9).

## Verification (final constants: PEAK 17, RAMP 0.60, LEVEL 355°, td 2.0)

### Import

`godot --headless --path . --import` exit 0, zero ERROR lines.

### 8 s autotest, all nine, شارع 15 (final)

| vehicle | distance | coins | max air | max air rot | flips |
|---|---|---|---|---|---|
| hilux 81 | 115.2 m | 8 | 1.87 s | 61° | 0 |
| hilux80 | 113.3 m | 8 | 1.91 s | 58° | 0 |
| hilux82 | 115.7 m | 8 | 1.91 s | 65° | 0 |
| hilux83 | 105.4 m | 9 | 2.01 s | 68° | 0 |
| hilux84 | 117.1 m | 8 | 1.93 s | 60° | 0 |
| hyundai | 114.5 m | 8 | 1.63 s | 49° | 0 |
| bluevan | 97.9 m | 8 | 1.31 s | 42° | 0 |
| rosa | 110.2 m | 9 | 2.08 s | 85° | 0 |
| lorry | 115.9 m | 8 | 1.73 s | 51° | 0 |

Baseline (port-patch-v2, pre-solve): Hilux 81 111.1 m, 8 coins,
max air 1.91 s, max rot 65°, 0 flips; all nine ~97–113 m. Distances
and coins are at or above baseline; street-hop rotation is back near
the baseline (rosa 85° is the outlier — long heavy body, still 0 flips).

### Flip table, gas held (target ≥ 7/18) — 16/18 PASS

| vehicle | k=5 | k=11 |
|---|---|---|
| hilux 81 | PASS 392° | PASS 369° |
| hilux80 | PASS 398° | PASS 381° |
| hilux82 | PASS 399° | PASS 395° |
| hilux83 | PASS 400° | PASS 399° |
| hilux84 | PASS 399° | PASS 383° |
| hyundai | PASS (roof, 2 flips, 398°) | 348° (12° short, lands on wheels) |
| bluevan | PASS (roof, 2 flips, 397°) | PASS 398° |
| rosa | PASS 384° | FAIL (fuel — 4 flips completed, 403°, flip-loops and never lands on wheels cleanly) |
| lorry | PASS (roof, 1 flip, 398°) | PASS 401° |

"Roof" passes are a flip completed followed by a roof landing that ends
the run via the detector — the detection works. The two misses land on
their wheels (hyundai k=11) or flip repeatedly (rosa k=11, gas-held
flip-looping). Individual cells swing ±50° between runs (approach-state
sensitivity), but the tally is stable (16/18 in two full tables).

### Finish runs, Hilux 81

| mode | result |
|---|---|
| `--test-finish-mod` (realistic modulation) | **PASS — 3000.0 m, 448 coins** (also 459 coins in an earlier run) |
| `--test-finish-flip` (gas held) | FAIL — flip crash at 1661.2 m, 145 coins |
| `--test-finish` (gas held, no-flip flag) | FAIL — flip crash at 1404.0 m, 101 coins |

The finish IS reachable with realistic play (gas off in the air +
auto-level). Gas-held cannot finish even with the boost disabled: the
port's flights are ~3.5 s, so even base air torque rotates the truck
through a flip if held — the player must modulate over big jumps, which
is the intended HCR-style play. (The old FIXES6 controller passed
`--test-finish`; its flights were ~1 s, so base torque alone could not
complete a flip.)

### Jump-mod probes, Hilux 81 (single-jump survival, modulated gas)

k=5 PASS (471.5 m), k=11 PASS (734.2 m), k=19 PASS (1203.5 m) — all land
nearly level (max rot 12–30°) and keep driving.

### Roof-crash detector

`--test-roofcrash` PASS — game over reason=flip in 1.3 s.

### Test track — 7/9 finished

hilux 16.9 s, hilux80 17.8 s, hilux83 15.3 s, hilux84 16.7 s,
hyundai 15.5 s, bluevan 15.5 s, lorry 24.5 s (all 260 m, uphill cleared).
hilux82 flipped at 189.6 m (14.7 s), rosa flipped at 163.7 m (11.3 s).
NOT 9/9 — explained by the PORT_NOTES scale warning: the track is at the
old scale (built for ~50 km/h and ~1 s flights). The port truck runs it
at 85–103 km/h top speed with max_air 3.78 s and 2129 px air distance —
it overshoots the track's small landing zones and flips. The street
(the real game) works: finish reachable, autotest fine, flips 16/18.

### Garage tests — all PASS

`--test-purchase` PASS, `--test-vehicles` PASS, `--test-vehicles-b` PASS,
`--test-vehicles-c` PASS, `--test-unlock` PASS. (The vehicle tests run
with `TEST_UNLOCK_ALL` flipped to false temporarily, then restored to
true.)

## Screenshots (verified by eye)

- `~/workspace/your_files/solve-menu.png` — redesign green main menu
  (مشوار السودان, Hilux, شارع 15, 3000 m best).
- `~/workspace/your_files/solve-garage.png` — one-screen garage,
  9 vehicles, stats + upgrades.
- `~/workspace/your_files/solve-gameplay.png` — Hilux airborne over a
  kicker at 101 m, full HUD.
- `~/workspace/your_files/solve-flip-81.png` — Hilux upside-down
  mid-flip at 337 m, "انقلبت السيارة!" warning.

## Deploy (staged, NOT deployed)

- Web export rebuilt from the scratch tree (`web-export/`).
- Deploy zip: `~/workspace/mishwar-sudan-port-v2.zip`, 21,039,596 bytes
  (~20.1 MB, under 25 MB), 11 files verified with `unzip -l`
  (`_headers`, `_redirects`, index.html, index.js, index.pck, index.png,
  index.icon.png, index.apple-touch-icon.png, index.audio.worklet.js,
  index.wasm.br, index.wasm.gz). Staging folder
  `~/workspace/mishwar-sudan-deploy/` (clean, 7 files from web-export/ +
  kept `_headers`/`_redirects`; Brotli quality 11, gzip level 9).

## GitHub branch

Branch `port-v2` in pro4plus/mishwar-sudan (see the parent agent's report
for the push status / APK). Changed text files pushed via `push_files`
(16 changed + new docs); the workflow file
`.github/workflows/build-apk.yml` needs browser upload (MCP rejects
`.github/workflows/*` with 403). Icon PNGs are identical to main's — no
upload needed. No dispatch tool exists in the live catalogue, so the APK
build must be triggered from the browser (workflow_dispatch on port-v2)
or by the workflow's push trigger.

## Notes

- The user's save was restored after testing (best 3000.0 m, 1735 coins,
  hilux, upgrades 0/0/0, khartoum). The /tmp backup was lost in a service
  restart; the values were reconstructed from the recorded backup note.
- The flip-test numbers swing between runs (approach-state sensitivity);
  the 16/18 tally is stable across two full tables.
- `save-restore-note.txt` in the scratch tree is a local scratch note,
  not part of the push.
