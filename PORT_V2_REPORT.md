# godot-port-patch-v2 — Verification Report (STOP: no APK)

**Date:** 2026-12-07. **Base:** FIXES6 state (commit 323d3b4) + patch files from
`~/workspace/godot-port-v2/` (4 scripts + `project.godot`).
**Scratch tree:** `~/workspace/mishwar-port-apk/` — the main project
`~/workspace/mishwar-sudan/` was NOT modified. **Nothing pushed, no branch
created, no APK built, live build 2286baff untouched.**

## What was applied
- `scripts/vehicle_controller.gd` — WheelJoint re-implementation (spring-damper +
  prismatic constraint + travel limits + rear motor), prototype values,
  `TIME_DILATION = 2.0` (default), `PX_PER_M = 94.8` (own constant — no
  dependency on `TerrainGenerator.PX_PER_M`).
- `scripts/main.gd` + `scripts/hud.gd` — camera zoom (buttons +/−, wheel,
  keys, pinch; range 0.55–1.8), speed_frac divisor 90 → 125.
- `scripts/audio_manager.gd` — live synth engine (saw + square, low-pass,
  RPM/gear model) replacing the 2 s WAV loops.
- `project.godot` — identical to remote main's except the added `[physics]`
  section (120 ticks/s, solver iterations 12); `etc2_astc=true` kept.
- Test-only additions (inert without flags, same pattern as 95e1dc5):
  `--test-finish-mod` (realistic gas modulation) and `--test-finish-flip`
  (gas-held finish run). No other changes.

## Verification

### Import
`godot --headless --path . --import`: exit 0, zero ERROR lines.

### 8 s autotest, شارع 15 (all nine) — PASS on distance/coins, no errors
| Vehicle | Dist | Coins | Max air | Max rot | Flips |
|---|---|---|---|---|---|
| هايلوكس 81 | 111.1 m | 8 | 1.91 s | 65° | 0 |
| هايلوكس 82 (was 80) | 110.6 m | 8 | 1.95 s | 60° | 0 |
| هايلوكس 83 (was 82) | 111.3 m | 8 | 2.00 s | 70° | 0 |
| هايلوكس 80 (was 83) | 110.0 m | 8 | 2.02 s | 71° | 0 |
| هايلوكس 2005 (was 84) | 109.6 m | 9 | 2.01 s | 64° | 0 |
| كريز | 112.7 m | 8 | 1.66 s | 50° | 0 |
| أمجاد | 97.1 m | 8 | 1.31 s | 42° | 0 |
| روزا | 97.7 m | 8 | 3.52 s | 100° | 0 |
| لوري | 110.7 m | 8 | 1.77 s | 53° | 0 |

Distances are BETTER than the FIXES6 baselines (81: 85.5 → 111.1 m, +30%).
Air times are far longer (1.3–3.5 s vs 0.22–0.78 s before); the truck spends
~half the run airborne with a strong nose-down pitch (up to 100°) but does
not crash in 8 s.

### Flip table, big jumps k=5 / k=11, gas held — 0 of 18
| Vehicle | k=5 (air / rot) | k=11 (air / rot) |
|---|---|---|
| هايلوكس 81 | 1.98 s / 21° | 1.72 s / 26° |
| هايلوكس 82 | 182° — ROOF CRASH, run ends | 0.66 s / 10° |
| هايلوكس 83 | 168° — ROOF CRASH, run ends | 0.83 s / 13° |
| هايلوكس 80 | 179° — ROOF CRASH, run ends | 0.61 s / 5° |
| هايلوكس 2005 | 3.68 s / 93° | 0.61 s / 13° |
| كريز | 2.88 s / 100° | 0.62 s / 10° |
| أمجاد | 2.27 s / 87° | 0.70 s / 7° |
| روزا | 1.99 s / 42° | 0.62 s / 15° |
| لوري | 5.38 s / 102° | 0.69 s / 9° |

No vehicle completes a 360° flip at either jump. At k=5 the three Hiluxes
(80/82/83) rotate ~170–182° and land on their roofs, ending the run.
At k=11 every flight is short (0.61–0.83 s, except 81 at 1.72 s) with
almost no rotation (5–26°).

### Finish line 3000 m — NOT reachable in any mode
| Run | Result |
|---|---|
| `--test-finish-mod` (realistic: gas off in air) | FAIL — 1019.9 m in 300 s. Truck ends upside-down (rot 174.8°), speed 4 km/h, wedged, no game over. |
| `--test-finish-flip` (gas held) | FAIL — 844.7 m in 300 s. Truck ends upside-down (rot 169.3°), speed 11 km/h, wedged, no game over. |
| `--test-finish` (no-flip flag) | FAIL — 844.7 m, byte-identical end state to the gas-held run: `disable_flip_boost` is **unused** in the port controller (code comment says so), so the flag changes nothing. |

Failure mode in all three: the truck ends up inverted (~170–175°) and
wedged, wheels stopped (rear_av 0.0), and the roof-crash game over does
NOT fire — the run just sits there until the 300 s timeout. (In the flip
tests the roof crash DOES fire when the truck lands on its roof from a
flight; here it apparently rolls/flips slowly into the pit and settles
inverted without a landing event.)

### Garage tests
- `--test-purchase`: PASS. `--test-vehicles`: PASS (with flag off).
  `--test-vehicles-b`: PASS. `--test-unlock`: PASS.
- `--test-vehicles-c`: FAIL — **pre-existing test bug, not a patch
  regression**: `garage.gd` seeds 8000 coins but the expectations assume a
  5000 seed (expects 3800 after the 1200 buy; actual 6800 = 8000−1200 is
  correct arithmetic). `garage.gd` was not touched by the patch. Buy math
  and guards work.

## Screenshots (verified by eye)
- `~/workspace/your_files/port-gameplay.png` — Hilux 81 at 97 m, 50 km/h,
  mid-air nose-down ~45°, new +/− zoom buttons visible top-right.
- `~/workspace/your_files/port-flip-81.png` — Hilux 81 at 302 m, 82 km/h,
  level on the road just past the big jump (it does NOT flip; honest shot,
  not a mid-flip).
- `~/workspace/your_files/port-flip-80-mid.png` — Hilux 80 upside-down
  mid-flip at 359 m, 102 km/h, «انقلبت السيارة!» message showing.

## Verdict
**STOP — do not push, do not build an APK.** The port's short-run numbers
look good (longer distances, huge air), but the game cannot be finished:
the finish line is unreachable with realistic play AND gas held, flips are
0/18, and three Hiluxes roof-crash at the first big jump. A player would
get stuck upside-down around 850–1020 m with no game over. The staged
branch/push work (workflow file with a `port-v2` push trigger, remote
`export_presets.cfg` with the Android preset) is prepared in the scratch
tree but was deliberately NOT pushed.

Possible next steps for Khaled (not attempted — need his call):
- Try `TIME_DILATION = 1.0` (prototype speed; PORT_NOTES warns the current
  terrain is short for it).
- Tune the port's air torque / angular damping so the truck can complete
  a flip or at least not invert and wedge.
- Fix the roof-crash detector so an inverted, wedged truck ends the run
  instead of sitting until timeout.

Sandbox save restored from backup (best 3000.0 m, 1727 coins, Hilux,
upgrades 0/0/0, khartoum).
