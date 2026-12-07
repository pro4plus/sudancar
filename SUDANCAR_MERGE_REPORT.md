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
