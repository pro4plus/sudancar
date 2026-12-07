# STAGE 1 REPORT — مشوار السودان (Mishwar Sudan)

**Date:** 2026-12-05 · **Goal:** goal_5ea27e27291d · **Scope:** Stage 1 ONLY — one vehicle
(Hilux) + one street (Khartoum) + driving physics. No garage, coins, fuel,
stages, sounds, or other vehicles.

**Project:** `/home/hatch/workspace/mishwar-sudan/`
**Export:** `/home/hatch/workspace/mishwar-sudan/web-export/index.html`
**Godot:** 4.3.stable (`/home/hatch/workspace/tools-godot/godot`), GL Compatibility,
landscape 1280×720, stretch `canvas_items` / `expand`.

## 1. Sprites (visually checked — see §6)

| File | Size | Notes |
|---|---|---|
| `vehicles/hilux/sprites/hilux_body.png` | 2315×660 px, RGBA | White Hilux, black double stripe, `HILUX` on rear fender, chrome bumpers/mirror, empty wheel arches, transparent background, faces RIGHT |
| `vehicles/hilux/sprites/hilux_front_wheel.png` | 512×512 px, RGBA | Steel wheel, chrome hubcap, 5 lug nuts, circular cut-out, transparent background |
| `vehicles/hilux/sprites/hilux_rear_wheel.png` | 512×512 px, RGBA | **Identical copy of the front wheel** — the real truck has identical steel wheels front/rear, so one generated wheel is reused |

Source photos (NOT exported — excluded via `export_presets.cfg`):
`references/hilux_primary.jpg` (primary, front facing left, black stripe — the
sprite is flipped to face right), `references/hilux_secondary.jpg` (orange-stripe
variant, used only to confirm door handle / chrome mirror / bed rails; its orange
stripes were NOT used).

### Sprite pivots (body-image pixels, origin top-left, body 2315×660)

Measured from the wheel-arch crowns (grid overlay + dark-fill analysis):

- **Rear wheel pivot:** `(600, 615)`, **front wheel pivot:** `(1990, 620)`
- **Wheel radius in body pixels:** `185` (arch half-width; verified by compositing
  the wheels onto the body — both sit centred in their arches, bottoms level)
- **In-game scale:** body scale `0.18` → body `417×119 px` on screen;
  wheel radius `33.3 px`; wheelbase `250.2 px`; wheel sprite scale `0.131`
  (512-px texture, tyre radius ≈ 254 px)

Visual check verdict: **PASS**. Body faces right, no wheels baked in, transparent
background (white removed by flood-fill; wheel by circular cut-out), stripe and
`HILUX` present, wheel circular and centred. One cosmetic note: the generator
added a black roll-bar/snorkel behind the cab (present in the reference photos as
a bed roll-bar) and a small red detail in the window — both acceptable.

## 2. Physics (real RigidBody2D physics, not a sliding sprite)

- **Chassis** `RigidBody2D` (mass 16) + body sprite + 4 rectangle collision
  shapes (sill / front overhang / rear overhang / cab). The rectangles are
  placed so they **never overlap the wheels' swept area** — see §5, lesson 2.
- **Two wheel** `RigidBody2D`s (mass 4 each, circle collision r = 33.3,
  friction 1.0), free to rotate — no joint constrains their rotation.
- **Suspension: manual spring-damper forces** (see §5, lesson 1 for why joints
  were rejected). Every physics frame, per wheel:
  - vertical spring along chassis Y: stiffness `2400`, damping `60`
  - lateral spring along chassis X (keeps the wheel under its anchor):
    stiffness `4000`, damping `60`
  - forces applied to the wheel and, equal and opposite, to the chassis at the
    anchor point (correct pitch moment via `apply_torque`).
  - Stability limit for explicit forces: keep `c·dt/m < 1` — damping `250`
    exploded the vehicle within 0.5 s; `60` is stable.
- **Drive:** torque on the **rear wheel only** (Hilux RWD). **Brake:** opposite
  torque on both wheels. **Air control:** chassis torque while both wheels are
  airborne (gas = nose down, brake = nose up). Centre of mass lowered
  `(0, 12)`; chassis angular damping `0.5`.

### Tuning values (`vehicles/hilux/hilux_config.gd`)

| Parameter | Value |
|---|---|
| Chassis mass / wheel mass | 16.0 / 4.0 |
| Engine torque (rear) | 300,000 |
| Brake torque (both wheels) | 120,000 |
| Air-control torque (chassis) | 500,000 |
| Max speed (torque falloff) | 750 px/s (~90 km/h at 30 px = 1 m) |
| Suspension stiffness / damping | 2400 / 60 |
| Lateral stiffness / damping | 4000 / 60 |
| Wheel friction / bounce | 1.0 / 0.0 |
| Terrain friction | 1.0 |

## 3. Terrain + Khartoum street

- **Procedural terrain** (`scripts/terrain_generator.gd`, `ground_y(x)`): sine/noise
  mix, flat for the first 600 px, amplitude growing with distance (gentle at
  start, slopes up to ~25° later). **90600 px ≈ 3040 m** of road, built in
  19 chunks of 120 points (40 px step).
- The **visible road and the physics collision are built from the same points**:
  asphalt band (12 px strip + light edge line) over a dirt body, and a
  `StaticBody2D` + `ConcavePolygonShape2D` (segment soup) from the same outline.
- **Parallax background** (code-drawn shapes, no flat background image):
  sky + sun + clouds (fixed/slow), distant Khartoum skyline with two towers
  (0.22×), midground neem trees + electric poles with wires + small houses/shops
  (0.5×). The far/mid layers do **not** scroll vertically (baseline fixed at
  screen y = 480) — an earlier version with vertical parallax put the trees in
  the sky; fixed in the final screenshot.

## 4. HUD + controls

- Top: title `مشوار السودان`, distance `المسافة: N م`, speed `السرعة: N كم/س`,
  `إعادة` (restart) button. Bottom: big `فرامل` (left) / `بنزين` (right) touch
  buttons (work with mouse too; `emulate_touch_from_mouse` on).
- Keyboard: **Right/Up = gas, Left/Down = brake, R = restart**.
- Flip detection: chassis upside-down and (nearly) stopped for 2 s →
  `انقلبت السيارة! اضغط إعادة أو زر R` + restart.
- Arabic rendered by the engine with **Noto Sans Arabic** (Regular + Bold,
  `assets/fonts/` — real font, nothing baked into images).

## 5. Hard-won lessons (read before Stage 2)

1. **GrooveJoint2D locks wheel rotation** (prismatic-style). The undriven wheel
   skids instead of rolling and the truck stalls (~130 px/s plateau, driven
   wheel spinning, free wheel at ~0 rad/s). Verified by swapping drive to the
   front wheel — the fault followed the *undriven* wheel. **Do not use
   GrooveJoint2D for wheels.**
2. **Chassis collision shapes must never overlap the wheels.** Overlap acts as
   a brake on the driven wheel (`disable_collision` on the joints does not
   prevent it). The wheels are squeezed between the sill/front/rear rects with
   several px of clearance in the final layout.
3. **DampedSpringJoint2D `rest_length` semantics:** the spring length is the
   anchor-to-wheel distance, and the force is applied at the joint node's
   position. `rest_length = pivot length` jacks the chassis up until the
   suspension bottoms out. `rest_length = 0` (anchor = wheel rest position) is
   the correct value — but see lesson 1: joints were abandoned anyway.
4. **Manual spring-damper forces are explicit Euler:** keep the per-frame gain
   `(k·dt² + c·dt)/μ < 1` or the vehicle explodes (verified: damping 250 blew
   the truck to 363,969 km/h in < 1 s; damping 60 is stable).
5. **Godot 4.3 class names:** `PhysicsMaterial` (not `PhysicsMaterial2D`),
   `ConcavePolygonShape2D` (segments) for concave terrain,
   `ConvexPolygonShape2D`/rectangles for the moving chassis (no
   `PolygonShape2D` in 2D). `GrooveJoint2D` has `length`/`initial_offset`
   (groove along local +Y), not `groove_a`/`groove_b`.
6. **Indentation bug risk:** GDScript silently absorbs following lines into a
   helper function — one edit duplicated the wheels ×4 and the truck exploded
   at spawn. Always re-read the file after an edit.

## 6. Verification (all commands run, all pass)

1. **Import** — `godot --headless --path . --import` → exit 0, no errors.
2. **Headless drive autotest** — `godot --headless --path . --quit-after 1500
   -- --autotest` (auto-gas 8 s, prints per-second stats, tests restart):
   - 8 s: **98.8 m**, top speed **~54 km/h**, both wheels rolling at identical
     angular velocity (13.5 rad/s = rolling speed, no slip), suspension
     settled at rel y ≈ 46–52 px (rest 51.3), pitch within ±7°, climbs hills
     (ground y 0 → −56 px) without stalling.
   - Restart: chassis back at `(0, -94.7)` (expect `(0, -95)`), wheels exactly
     at their pivots. No script errors.
3. **Web export** — `godot --headless --path . --export-release Web` → exit 0;
   `web-export/index.html` + `index.pck` (**1,073,888 B ≈ 1.0 MB**,
   limit was 30 MB) + `index.js` + `index.wasm` (35 MB engine).
   Export log stores **31 files, none from `references/`**; the pck contains
   zero JPEG data blocks (the `references/` path strings in the pck come only
   from `.godot/uid_cache.bin` metadata).
4. **Real rendered screenshot** — `xvfb-run -a -s "-screen 0 1280x800x24"
   godot --path . --quit-after 600 -- --screenshot` → `/tmp/mishwar-shot.png`
   (1280×720). Verified by eye: Hilux on the asphalt with wheels in the
   arches, stripe + HILUX visible, sun/clouds/skyline/trees/houses/poles in
   place, Arabic HUD correct (title, 34 m, 53 km/h, إعادة / فرامل / بنزين).
   (ALSA "no sound device" errors in the VM are harmless.)

## 7. How to run

- **Editor:** open the project in Godot 4.3 and press Play (main scene
  `scenes/gameplay/main.tscn`).
- **Headless autotest:** `godot --headless --path . --quit-after 1500 -- --autotest`
- **Screenshot (Xvfb):** `xvfb-run -a -s "-screen 0 1280x800x24" godot --path .
  --quit-after 600 -- --screenshot` → `/tmp/mishwar-shot.png`
- **Web export:** `godot --headless --path . --export-release Web`
  (output `web-export/index.html`; serve the folder over HTTP).
- **Android APK:** not built in Stage 1 (no Android preset was requested for
  this stage; the web preset was the verification target).

## 8. Known limitations / Stage 2 needs

- No coins, fuel, garage, upgrades, stage select, sounds, or game-over flow
  (all out of scope for Stage 1 by design).
- The truck tops out at ~54 km/h on the flat with the current torque; the
  torque falloff (`MAX_SPEED_PX = 750`) is barely reached — climbing the
  steepest late hills at full gas still needs a longer play-test; consider
  raising engine torque slightly if hills feel too hard.
- Suspension damping is deliberately light (stability limit of explicit
  forces); if the ride feels bouncy on rough terrain, raise damping in small
  steps and re-run the autotest (watch for the frame-by-frame velocity
  doubling seen in §5.4).
- Background is simple flat-colour shapes; the pole wires cross the truck at
  roof height in some frames (cosmetic).
- Flip recovery is restart-only (no self-righting); the flip message was
  implemented but not exercised in the autotest (no flip occurred in 8 s).
- `main.gd` keeps the `--autotest` / `--screenshot` dev hooks — useful for
  Stage 2 verification; remove before a public release if desired.
- The `.godot/` import cache is in the project folder (normal for Godot);
  `references/` and `web-export/` are excluded from the export.
