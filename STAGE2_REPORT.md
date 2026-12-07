# STAGE 2 REPORT — مشوار السودان (Mishwar Sudan)

**Date:** 2026-12-05 · **Goal:** goal_5ea27e27291d · **Scope:** Stage 2 ONLY — turn the
Stage 1 test street into a detailed Khartoum environment. No coins, fuel,
garage, upgrades, sounds, stages, or other vehicles (Stages 3+). No deployment
(parent publishes after the user approves the preview).

**Project:** `/home/hatch/workspace/mishwar-sudan/`
**Export:** `/home/hatch/workspace/mishwar-sudan/web-export/index.html`
**Godot:** 4.3.stable (`/home/hatch/workspace/tools-godot/godot`), GL Compatibility,
landscape 1280×720, stretch `canvas_items` / `expand`.

## 1. Reference photos used (ground truth)

Studied in `/home/hatch/workspace/kab-al-zogha/references/` — `REFERENCES.md`
plus the photos themselves (`street_1/` Al-Amarat St 15, `street_5/` downtown).
Viewed directly: `street_1/09-khartoum-houses-water-tanks.jpg` (rooftop blue
tanks, brick houses, minarets), `street_1/01-amara-street15-corner.jpg`
(brown balcony towers, AC units, satellite dishes, big Arabic shop signs,
traffic light), `street_1/10-tea-lady-stall.jpg` (green tea cart, light-blue
thermoses, plastic chairs). Palette taken from `REFERENCES.md` §3 (street_1):
sky `#4A90C2`, brick `#A85B38`, dirt `#B5763F`, worn asphalt `#6E6E6E`,
concrete beige `#C9B18C`, cream walls `#EDE6D6`, tanks `#1E7FD1`, tile roof
`#B4552D`, neem `#4E7A3A`, sign red `#C0392B`, tea-cart green `#2E8B57`.
Nothing was copied from kab-al-zogha (a 3D runner): this is a new 2D
environment drawn from the same photo references, in the same clean detailed
style as the Hilux sprite. **Media budget: 0 of 4 image generations used** —
everything is code-drawn, which keeps the style consistent and guarantees no
Arabic text is ever baked into an image.

## 2. What changed

### New file: `environments/khartoum/khartoum_env.gd` (class `KhartoumEnv`)
Builds the whole background in 5 parallax layers. All signs are engine-rendered
`Label` nodes with Noto Sans Arabic Bold — never baked into images, never real
brand names (generic signs only: بقالة، صيدلية، ورشة، مطعم فول، ست الشاي، كشك).

| Layer | Motion | Content |
|---|---|---|
| 1. Sky | 0 (fixed) | 3-band warm daylight sky gradient, sun top-right with glow, 6 drifting clouds (0.08×) |
| 2. Distant skyline | 0.22× | Dusty hills, 12 far buildings with faint window grids, two tall towers with antennae, a white mosque minaret (from photo 09), dust haze over the lower skyline |
| 3. Midground street frontage | 0.5× | The main new work (below) |
| 4. Foreground | 0.85× | Sparse low dry tufts + stones along the very bottom, middle band only (x 330–960) — never under the HUD buttons, never near the truck |
| 5. Road + terrain | 1:1 (world) | `TerrainGenerator` (see §3) |

**Midground frontage** (2400 px mirror tile, one building per 200 px slot,
type by deterministic hash): 1-storey brick houses (arched windows, red tile
roofs or flat parapets), 2-storey cream/beige houses (balconies, shutters,
coloured iron doors), 3-storey brown blocks (balcony slabs, white railings,
ground-floor shop row), and shops as the ground floor of a 2-storey building —
as on real St 15. Details: **blue plastic water tanks on ~70% of roofs** (the
signature of Khartoum roofs), AC units, satellite dishes, left-edge shading
(sun is top-right, so every shadow falls left — one consistent direction),
ground shadows under trees. Specials: tea-lady stall (green metal cart,
3 light-blue thermoses, steel teapots, green/yellow plastic chairs, «ست الشاي»
label) and a red metal kiosk («كشك», slanted roof). Neem trees (round layered
canopy) and palms (curved trunk, 6 fronds) between buildings. Street signs:
dark-blue boards `#1E3A6E` with white text — «شارع 15» and «شارع محمد نجيب».

### `scripts/terrain_generator.gd` — visual-only road dressing
`ground_y()`, `STEP`, chunking and the collision shape are **unchanged** —
driving is byte-identical to Stage 1 (see §5). New, all visual:
- Worn asphalt: colour lightened from near-black to worn grey `#3A3A3E`;
  3 darker/lighter patches, 2 jagged cracks and faded centre dashes per chunk
  (dashes made taller/more opaque after the first screenshots showed them too
  subtle: 4 px, alpha 0.65).
- Crisp road edge kept (3 px light line) plus a new dark line where asphalt
  meets dirt, so the edge stays readable against the dirt below.
- Sidewalk + curb: a pale pavement strip raised behind the road (above the
  surface line; the truck draws on top of it), only on gentle slopes
  (max slope < 0.05 per chunk) — visible in the screenshots on the flat start.
- Dirt details below the road (world-space, 5 per chunk): stones, dry bushes,
  sand piles.

### `scripts/main.gd` — one dev hook
`--screenshot-late`: takes the screenshot at t≈7.0 s (~85 m) instead of 3.5 s,
saved to `/tmp/mishwar-shot-late.png`, for a second view further along the road.

### NOT changed (as instructed)
Hilux sprites, `hilux_config.gd` physics values, HUD layout, controls,
terrain collision shape. No new gameplay systems.

## 3. The wire fix (Stage 1 cosmetic bug)

Old: poles 150 px tall, wires at baseline−144 (screen ~336) — only ~35 px
above the truck roof, so wires crossed the truck in some frames.
New: poles 280 px tall, crossarm at −276, wires sagging −272…−258
(screen ~208–222) — **~150 px above the truck roof at all times**, in the
midground layer only, behind the road, never in the gameplay lane.
Verified in both screenshots: the wire line runs high across the sky, well
clear of the cab.

## 4. Bugs found and fixed during Stage 2

1. **Double `add_child` on clouds** (`khartoum_env.gd`): the cloud discs were
   built with `_disc(clouds, …)` (which already adds the child) and then
   wrapped in `clouds.add_child(…)` again — 18 `ERROR: Can't add child …
   already has a parent` lines in the autotest log. Fixed by calling
   `_disc(clouds, …)` directly. Autotest is now error-free.
2. **Negative modulo on the first chunk** (`terrain_generator.gd`):
   `PATCH_COLORS[(chunk_id + k) % 2]` with `chunk_id = −15` for the first
   chunk would index `−1` in GDScript (no negative indexing). Fixed with
   `posmod(chunk_id + k, 2)`. (Caught by code review before running.)
3. **Sign text crossed by foreground elements** (found by eye in the first
   screenshots): a street-sign post cut through «ورشة» and a palm trunk
   through «بقالة». Fixed with a sign-zone system in `_build_mid`: every
   sign board/label registers its x-range; trees, palms, poles and
   street-sign posts are shifted clear of those zones (`_shift_clear`).
   First attempt used pad 45 for trees — a neem canopy still reached the
   sign edge — raised to pad 90 (canopy reaches ~85 px from the trunk).
   Final screenshots: «شارع 15»، «شارع محمد نجيب»، «صيدلية» (+ green cross)،
   «ورشة»، «بقالة» all fully readable, no trunk/post crossing any text.
   (The truck itself still passes in front of background signs — that is
   correct parallax, not a defect.)

## 5. Verification (all commands run, all pass)

1. **Import** — `godot --headless --path . --import` → exit 0, no errors.
2. **Headless drive autotest** — `godot --headless --path . --quit-after 1500
   -- --autotest` (run 3×, last run after all fixes):
   - **98.8 m in 8 s, top speed ~54 km/h** — identical to Stage 1, as required
     (terrain collision untouched). Per-second: 8.5 m @36 km/h (t=1),
     34.0 m @53 km/h (t=3), 63.7 m @51 km/h (t=5), 91.6 m @51 km/h (t=7).
   - Both wheels rolling together (13.4–13.6 rad/s at t=3–4, no slip),
     suspension settled rel y ≈ 46–52 px, pitch within ±7°, climbs hills
     (ground y 0 → −56 px) without stalling, no flip.
   - Restart: chassis back at `(0, −94.73)` (expect `(0, −95)`), wheels
     exactly at their pivots.
   - **Zero ERROR / WARNING / SCRIPT ERROR lines** in the final runs.
3. **Real rendered screenshots** — `xvfb-run -a -s "-screen 0 1280x800x24"
   godot --path . --quit-after 600 -- --screenshot` and `--screenshot-late`:
   - `/tmp/mishwar-shot.png` (1280×720, 35 m, 53 km/h) and
     `/tmp/mishwar-shot-late.png` (1280×720, 85 m, 50 km/h).
   - Also copied for the preview: `~/workspace/your_files/mishwar-stage2-preview.png`
     and `~/workspace/your_files/mishwar-stage2-preview-late.png`.
   - Verified by eye (including 2–4× crops of the sign and road bands):
     shops/buildings readable with correct Arabic signs, blue roof tanks
     everywhere, wires high above the truck, road edge crisp, centre dashes
     and sidewalk visible, HUD unclipped (title, distance, speed, إعادة /
     فرامل / بنزين), truck and wheels correct. (The `ERR_CANT_OPEN`
     line in the Xvfb runs is the known harmless headless-environment noise;
     both PNGs saved fine, as in Stage 1 with the ALSA lines.)
4. **Web export** — `godot --headless --path . --export-release Web` →
   exit 0; `web-export/index.html` + `index.pck` (**1,091,184 B ≈ 1.0 MB**)
   + `index.js` + `index.wasm` (35 MB engine). Pck contains **zero JPEG
   data blocks**; the 2 `references/` strings are `.godot/uid_cache.bin`
   metadata only (same as Stage 1) — no reference photos are exported.

## 6. How to run

- **Editor:** open the project in Godot 4.3 and press Play (main scene
  `scenes/gameplay/main.tscn`).
- **Headless autotest:** `godot --headless --path . --quit-after 1500 -- --autotest`
- **Screenshots (Xvfb):** `xvfb-run -a -s "-screen 0 1280x800x24" godot --path .
  --quit-after 600 -- --screenshot` → `/tmp/mishwar-shot.png`;
  `-- --screenshot-late` → `/tmp/mishwar-shot-late.png` (~85 m in).
- **Web export:** `godot --headless --path . --export-release Web`
  (output `web-export/index.html`; serve the folder over HTTP).
- **Android APK:** not built (web was the verification target, as in Stage 1).

## 7. Known limitations / Stage 3 needs

- No coins, fuel, garage, upgrades, stage select, sounds, or game-over flow
  (all out of scope for Stage 2 by design — Stage 3 per the plan).
- The midground pattern repeats every 2400 px (~80 m) — buildings, trees,
  poles and signs recur. Noticeable on a long drive; a second tile variant
  or a longer mirror would break the repetition.
- Background is still flat-colour code-drawn shapes (no textures); the
  far skyline is intentionally muted/dusty, which can read as plain at a
  glance. The 3-storey block's ground-floor shop row has no signs.
- Patches/cracks are subtle at gameplay scale (12 px asphalt band) — visible
  on close inspection, faint at a glance.
- The tea stall and kiosk appear only where the hash puts them (~2 slots per
  2400 px tile); on some stretches neither is visible.
- Node count grew: ~19 terrain chunks × ~24 dressing nodes + ~450
  environment nodes ≈ 900 canvas items. Fine for web now; Stage 8
  (optimisation) should profile this on Android.
- `main.gd` keeps the `--autotest` / `--screenshot` / `--screenshot-late`
  dev hooks — useful for Stage 3 verification; remove before a public release
  if desired.
- Nothing was deployed to any hosting and the user was not messaged (per
  instructions — parent publishes after the user approves the preview).
