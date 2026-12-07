# Stage 7 — Sounds + Effects (الأصوات والمؤثرات)

**Date:** 2026-12-05 · **Project:** `/home/hatch/workspace/mishwar-sudan/` (Godot 4.3) ·
**Live site:** https://mishwar-sudan.pages.dev (NOT redeployed in this stage) ·
**Tracked item:** `goal_5ea27e27291d`

The game previously had **no audio at all** (`scripts/audio_manager.gd` was a
no-op stub with the comment "real sounds arrive in Stage 7"). This stage
fills it in: a continuous engine hum, event sounds, mute + volume, wheel
dust, landing bursts and crash shake — all original, all synthesized, no
downloaded audio anywhere.

**Do NOT touch (kept):** `~/workspace/mishwar-sudan-web-br.zip` and
`~/workspace/mishwar-sudan-deploy/` were not touched; nothing was deployed.
The web export below went to the project's own `web-export/` directory only
(the separate redeploy running in parallel was left alone).

---

## 1) The sounds — what they are and how each was made

All 8 sounds are synthesized by `tools/gen_audio.py` (numpy sums of sines +
shaped noise, 16-bit mono PCM WAV at 22050 Hz). No recordings, no downloads,
no stock or copyrighted audio. The script is deterministic — re-running it
reproduces byte-identical WAVs (verified with md5sum). Total: **196,150
bytes** for all 8 WAVs.

| File | Length | Recipe |
|---|---|---|
| `audio/engine_loop.wav` | 2.00 s loop | 55 Hz fundamental + harmonics 110/165/220/330 Hz, 11 Hz tremolo. Every frequency completes an integer number of cycles in 2 s, so the loop point is sample-perfect (verified: last sample −0.021 → first sample 0.0 with matching slope, no click). Godot loops it with `LOOP_FORWARD`, `loop_end = mix_rate * 2`. |
| `audio/coin.wav` | 0.30 s | Bright ding: E6 (1318.5 Hz) 0.12 s, then B6 (1975.5 Hz) ringing out. |
| `audio/fuel.wav` | 0.40 s | Soft chime: C5 → E5 → G5, 0.13 s each. |
| `audio/click.wav` | 0.07 s | Soft UI tick: 1150 Hz sine, fast decay, quiet 2300 Hz overtone. |
| `audio/crash.wav` | 0.45 s | Low thud: sine sweeping 95 → 48 Hz + short low-passed noise burst. No harsh highs. |
| `audio/gameover.wav` | 0.95 s | Gentle ascending jingle: C5 → E5 → G5 → C6. |
| `audio/lowfuel.wav` | 0.14 s | Soft warning blip: A5 (880 Hz). |
| `audio/hoof.wav` | 0.13 s | Soft donkey hoof clip: 150 Hz thump + a tiny noise click at the strike. Pitch alternates 0.95 / 1.05 so steps don't sound identical. |

## 2) Engine sound (`scripts/audio_manager.gd`, rewritten from the stub)

- One looping `AudioStreamPlayer` for the engine. Every frame `main.gd`
  calls `update_engine(speed_frac, gas, enabled, delta)`:
  `pitch_scale = base_pitch * (0.88 + 0.45 * speed_frac) * (1.06 if gas)`,
  `volume_db` from −20 dB (slow/coasting) to −9 dB (fast, full gas). The
  engine stops when the tank is empty, the run ends, or the game pauses.
- **Per-vehicle base pitch (heavier = lower/deeper):** Hilux 81 `1.00`,
  80 `0.94`, 82 `0.98`, 83 `1.02`, Hyundai `0.84`, Bluevan `0.92`, Rosa
  `0.74`, Lorry `0.68`.
- **The donkey cart has NO engine.** From its identity (a donkey cart, not
  a motor vehicle) it gets soft clip-clop instead: `hoof.wav` timed to
  ground speed (a step every ~0.55 s crawling → ~0.28 s at speed, same
  ~40 px/step rhythm as the leg cycle). Verified: 18 hoof plays in the
  8 s cart autotest, engine player never started.
- **Headless / no-audio safety:** every play call guards on `_audio_ok`
  (false when the AudioServer has no buses or a stream failed to load).
  A missing audio server can never crash the game — in headless runs the
  Dummy driver just plays silently and `playing` still reports true.

## 3) Event sounds (wired to the existing call sites)

| Event | Sound | Trigger |
|---|---|---|
| Banknote pickup | `coin.wav` (3 round-robin players, so a line of notes doesn't cut itself off) | `collectibles.coin_collected` (already wired in Stage 3) |
| Fuel jerrycan pickup | `fuel.wav` | `_on_fuel_collected` |
| Button clicks | `click.wav` | menu Play/Garage/env buttons, garage buy/select/back, HUD pause/resume/restart/menu. Scene changes wait 0.12 s so the click is heard before the old scene (and its players) goes away. |
| Crash / flip | `crash.wav` | `_end_run("flip")` |
| Hard landing | `crash.wav` at −18 dB (soft thud) | landing detector, see §5 |
| Game over | `gameover.wav` | `_end_run` (both flip and fuel-out) |
| Low fuel | `lowfuel.wav` | every ~2.5 s while the tank is under 25% |

## 4) Mute + volume (persisted in `save.cfg`)

- New `audio` section in `save.cfg`: `muted` (bool, default **false =
  sound ON**) and `volume` (0.0–1.0, default 1.0). Old saves without the
  section load as sound on, full volume. `SaveManager` reads/writes it;
  `AudioManager` only holds the values and emits `settings_changed`, which
  each scene persists — the manager never writes the save file itself.
- **Main menu:** a «الصوت: يعمل / الصوت: مكتوم» button, bottom-right
  corner (x 1036–1256, y 648–712 — clear of the stats and the Play column).
- **Pause screen:** the same mute toggle button plus a «مستوى الصوت»
  slider (0–100, step 5) in the pause panel (panel grew 360 → 440 px to
  fit; verified by eye, nothing overflows).
- Mute/volume are applied on the Master bus (`linear_to_db`), so they
  silence/scale everything, including the engine loop. The garage has no
  mute UI (not required) but its click sounds respect the saved setting.

## 5) Effects (`scripts/dust_effects.gd`, new)

- **Wheel dust:** two `CPUParticles2D` emitters (rear 28 max, front 14
  max) at the wheel/ground contact points, emitting only while driving
  with that wheel grounded. Strength follows speed in 4 steps
  (`CPUParticles2D` has no `amount_ratio` — that is `GPUParticles2D`
  only; intensity is stepped through `amount`, reassigned only when the
  level changes).
- **Dirt vs asphalt:** سوق أم درمان (dirt road) kicks up **~1.8×** the
  dust of شارع 15 (asphalt) with redder, slightly larger puffs.
- **Landing burst:** a one-shot 18-particle burst at the wheels' midpoint
  when the truck lands after being airborne — small puff above 150 px/s
  fall speed, full burst + soft thud + small camera shake above 260 px/s.
- **Crash shake:** trauma-based camera shake on a flip game-over
  (offset up to 14 px, decaying at 1.6/s). No speed lines were added: the
  landing dust burst covers the "hard landing" feedback, and the game
  reads clean without streaks.
- **Particle counts are modest on purpose** (≤ 60 alive at once) for the
  web build and later Android. No textures shipped — the puff sprite is
  a code-drawn 24×24 radial gradient.

## 6) Verification

### Import + headless autotest (8 s, game scene, شارع 15)
- `godot --headless --path . --import`: exit 0, **zero errors**.
- **Hilux 81: 97.3 m / 13 coins / fuel 82% — exact Stage 5C/6 baseline.
  Cart: 74.2 m / 11 coins / fuel 88% — exact Stage 5C baseline.** Zero
  ERROR lines in every run (6 consecutive runs, 0 errors each).
- **Omdurman, Hilux: 97.3 m / 13 / 82%** — identical by design, 0 errors.
- `--test-audio` (new hook) mid-run, Hilux:
  `[AUDIO-TEST] t=2.0 engine_playing=true pitch=1.15 vol_db=-13.5
  muted=false vehicle=hilux speed=41km/h plays={coin: 1, fuel: 1,
  click: 1, ...}` and at the end `plays={coin: 14, fuel: 1, click: 1}` —
  13 real coin pickups + 1 test play. Cart:
  `engine_playing=false … plays={coin: 12, fuel: 1, click: 1, hoof: 18}`.

### Mute (headless, save seeded `muted=true`)
- `[AUDIO] ready muted=true`, `engine_playing=false`, **all play counts
  0**, distance still 97.3 m, 0 errors. The saved `muted=true` survived
  the run untouched.

### Landing (`--test-landing`, new hook: drops the truck 150 px at t=1 s)
- `land: 1` — the hard-landing path fired exactly once (burst + thud +
  shake), 0 errors. Distance 80.3 m in that run (the drop costs ~1 s of
  driving — expected, it is a test hook, not a regression).

### Game-over flow (`--autotest-gameover --test-audio`)
- Fuel-out at 97.3 m, coasted to **135.7 m, 21 coins, GAMEOVER-FLOW OK**,
  save check passed. `[AUDIO-TEST] GAMEOVER plays={coin: 22, fuel: 1,
  click: 1, gameover: 1, lowfuel: 3}` — the jingle and the low-fuel blips
  are proven played. (The single `ERROR: Parameter "t" is null` line in
  this run is pre-existing — see §7.)

### Web export + headless Chrome (Playwright, `tools/web_verify.py`)
- `godot --headless --path . --export-release Web`: exit 0;
  **`index.pck` = 9,810,496 bytes (9.36 MB)** vs 9,594,256 in Stage 5C
  (**+216,240 bytes** — the 8 WAVs are 196,150 bytes, the rest is code).
  `tools/*.py` are not packed (verified: re-export after adding them
  changed the pck by only 464 bytes of import metadata).
- Served `web-export/` over HTTP, drove the real build in headless
  Chrome (`--autoplay-policy=no-user-gesture-required`): browser console
  shows **`[AUDIO] engine started vehicle=hilux base_pitch=1.00
  pitch=0.96 vol_db=-18.0`** while driving, **0 console errors, 0 page
  errors**. The mute toggle was clicked on the menu (`[AUDIO]
  muted=true`), the page was reloaded and the menu came back with
  **`[AUDIO] ready muted=true`** and the button reading «الصوت: مكتوم»
  (screenshot verified by eye), then unmuted (`muted=false`). The drive
  screenshot shows the truck at 43 m, 39 km/h, 5 coins, HUD intact.

### Screenshots (Xvfb, 1280×720, verified by eye)
- `~/workspace/your_files/mishwar-stage7-menu.png` — menu with the new
  «الصوت: يعمل» mute button bottom-right, readable, no overlap.
- `~/workspace/your_files/mishwar-stage7-dust.png` — mid-run on سوق أم
  درمان (83 m, 49 km/h): a light dust trail behind the rear wheel.
- `~/workspace/your_files/mishwar-stage7-pause.png` — pause overlay with
  the mute button and the volume slider at full, all inside the panel.
- `~/workspace/your_files/mishwar-stage7-garage.png` was NOT re-taken:
  the garage UI did not change in this stage (only its click sounds).

### Save restored
After every verification run that touched it, the save was restored to
its pre-stage values: `best_distance_m=0.0`, `total_coins=196`,
engine/fuel/tires 0/0/0, `selected_vehicle="hilux"`,
`owned_vehicles=["hilux"]`, `selected_environment="khartoum"` (verified
from disk).

## 7) Bugs found and fixed during this stage (honest list)

1. **A function inserted mid-`_ready` swallowed the rest of it** (twice:
   `main.gd` and `main_menu.gd`). The `_on_audio_settings_changed`
   handler was added right after `add_child(audio)` inside `_ready`, so
   the whole remainder of `_ready` (vehicle creation, terrain, HUD…)
   became part of that handler and never ran — `vehicle` stayed null and
   `_process` threw `chassis` errors every frame. Fixed by moving the
   handlers after `_ready`.
2. **`amount_ratio` does not exist on `CPUParticles2D`** (it is
   `GPUParticles2D`-only) — 1,142 script errors in the first autotest.
   Intensity is now stepped through `amount`.
3. **`amount = 0` errors** (`Amount of particles must be greater than
   0`) — floored at 1; emitting is false at level 0 anyway.
4. **Dust was invisible in the first screenshots, twice over:** (a)
   `scale_amount` *multiplies* the 24 px texture, so 5–15 meant
   120–360 px blobs that merged into one smudge; now 0.4–1.6
   (10–38 px puffs). (b) The puff colour matched the road colour, so
   even the blob vanished into the dirt — dust is now deliberately
   lighter than the road it sits on. Proved with a minimal repro scene
   before fixing (the repro showed one giant brown blob).
5. **Freeing the `AudioManager` before quit segfaulted Godot** (signal
   11 in the Dummy audio driver teardown). The players are never freed
   now; only their stream refs are dropped (`release_streams()`).
6. **"N resources still in use at exit" race:** stopping players right
   before the abrupt autotest quit left 0–3 WAV refs alive depending on
   the Dummy driver's thread timing. Fixed with `release_streams()` +
   a 0.5 s wait before quit (6 consecutive runs, 0 errors). This is
   autotest-harness-only; real play never quits this way.
7. **Pre-existing, NOT Stage 7 (left as-is):** the single
   `ERROR: Condition "status < 0" … ERR_CANT_OPEN` line on Xvfb runs
   (noted since Stage 6) and `ERROR: Parameter "t" is null` from
   `get_viewport().get_texture()` in the headless Dummy renderer during
   the game-over screenshot (Stage 3's guard handles the null, but the
   Dummy renderer itself logs the error). Neither comes from new code.
8. **`AudioServer.get_driver_name()` does not exist in Godot 4.3**
   (verified: the string is absent from the binary) — dropped from the
   ready log.

## 8) What is NOT verified — say so plainly

- **Exact sound quality on a phone.** The engine, ding, chime and
  hoofbeat were verified to *play* (player state + console logs) in
  headless Chrome and in headless Godot, and the waveforms were checked
  numerically (peaks, spectra, loop seam) — but nobody has *listened*
  to them on a real phone. Loudness balance (engine vs ding) and the
  loop's putt-putt character are untested by ear; the user should judge
  from the published preview.
- **Crash thud has no logged play.** No real flip has ever been produced
  in testing (pre-existing caveat since Stage 5C: flip game-over was
  never triggered by an actual flip). The crash sound uses the identical
  guarded play path as the counted sounds and the flip branch calls it,
  but there is no `crash: 1` log line anywhere yet.
- **Landing dust on a real jump.** The landing burst/thud/shake were
  proven with the `--test-landing` 150 px drop, not with the test-track
  jump (that scene has no audio/dust wiring — it is a physics-only dev
  scene). The street run's own air moments are too gentle to trigger
  it (0 land plays in normal street runs).
- **Volume slider in the pause screen** was verified visually (renders,
  sits at 100) but its drag-to-change path was exercised only in code
  review + the same `set_volume` path the mute toggle uses — no
  click-drag test was run on it.
- `TEST_UNLOCK_ALL` is still `true` (unchanged from Stage 6).

## Files changed / added

- `scripts/audio_manager.gd` — rewritten (engine loop, events, mute/volume, guards, play counts)
- `scripts/dust_effects.gd` — new (wheel dust, landing burst)
- `scripts/main.gd` — engine/dust/landing/shake/low-fuel wiring, `--test-audio`, `--test-landing`, game-over plays log
- `scripts/hud.gd` — pause overlay mute button + volume slider
- `scripts/main_menu.gd` — AudioManager + mute button + click sounds
- `scripts/garage.gd` — saved mute/volume applied to its clicks
- `scripts/save_manager.gd` — `audio` section (`muted`, `volume`)
- `audio/*.wav` (8 files, 196,150 bytes) + `tools/gen_audio.py` (generator) + `tools/web_verify.py` (Playwright web check)
