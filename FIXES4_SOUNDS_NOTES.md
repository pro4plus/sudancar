# FIXES4 — Sounds notes (2026-12-06)

Worker: sounds (one of three parallel FIXES4 workers). Scope: audio only.
Did NOT touch: `main.gd`, scenes, vehicle configs, terrain, `vehicles.gd`,
the web build zip, or the live site. Files changed: `scripts/audio_manager.gd`,
`tools/gen_audio.py`, `tools/prepare_engine_loops.py` (new), `audio/*.wav`
(regenerated coin/click, four new engine loops, deleted `engine_loop.wav`).

## 1) Sound sources — what was used, and what was NOT taken

### Used: real engine loops — vinish.dev, CC BY 4.0

| Game file | Source file (vinish.dev) | Source URL | License | Author |
|---|---|---|---|---|
| `audio/engine_hilux.wav` | Car Engine - Old Car Idle (loop) | https://vinish.dev/free-sound-effects/car-engine-loops (file: https://vinish-sounds.pages.dev/car-engine-loops/old_car_idle_loop.wav) | CC BY 4.0 | Vinish Kapoor / vinish.dev |
| `audio/engine_van.wav` | Car Engine - Idle (loop) | same page (file: …/engine_idle_loop.wav) | CC BY 4.0 | Vinish Kapoor / vinish.dev |
| `audio/engine_bus.wav` | Truck Engine - Diesel Idle (loop) | same page (file: …/diesel_truck_idle_loop.wav) | CC BY 4.0 | Vinish Kapoor / vinish.dev |
| `audio/engine_lorry.wav` | Truck Engine - Diesel Driving (loop) | same page (file: …/diesel_truck_drive_loop.wav) | CC BY 4.0 | Vinish Kapoor / vinish.dev |

- License terms (from the page): free for personal **and commercial** games,
  modification allowed, no login/account. The only condition is credit.
  Credit line (kept in `scripts/audio_manager.gd` header and here):
  **"Sound effects by vinish.dev (https://vinish.dev/free-sound-effects), CC BY 4.0"**
  → still needs adding to the game's visible credits/About screen (UI worker
  or parent: one line, e.g. in the About sheet next to the game credits).
  The sounds were trimmed/resampled (see §2), so the credit should note
  "modified (trimmed, resampled to 11025 Hz mono)" if the About screen
  lists per-sound detail — the one-line credit above is sufficient per the
  site ("Used many sounds? One line for the whole library is enough").
- Reproducible: `python3 tools/prepare_engine_loops.py` re-downloads the
  four masters from `vinish-sounds.pages.dev` and rebuilds the loops.

### Checked but NOT used: Freesound

- Freesound has matching CC0 loops (e.g. `engine_idle_loop.wav` by
  ReadeOnly, `IDLE_ENGINE_001.ogg` by pgi, `bus_idle_pullaway.wav` by
  Mihacappy, Routemaster bus idle by mlteenie). All CC0 — legally fine.
- NOT used because every Freesound download requires a logged-in account,
  so they cannot be fetched reproducibly by a script and were not
  downloaded here. The vinish.dev set covers all four classes, so there
  was no need to use them.

### Deliberately NOT taken from social media

- **No audio was taken from TikTok, Facebook, YouTube, Instagram or any
  other social platform.** I searched for engine sounds as leads only;
  every social clip found was either a random gameplay/music clip with no
  stated license or a re-upload of unknown provenance. Per the task
  constraint (and the project's standing rule): credit alone is not
  permission, and a public video does not grant re-use of its audio.
  Nothing from social media is in the game, and no social sound is
  listed as a "to-do" — the freely-licensed vinish.dev loops + the
  improved synthesized sounds below cover every vehicle, so no social
  sound is needed.

### Still synthesized (no download): everything else

- `coin.wav`, `fuel.wav`, `click.wav`, `crash.wav`, `gameover.wav`,
  `lowfuel.wav` — generated from scratch by `tools/gen_audio.py`
  (numpy sines + shaped noise, 16-bit mono WAV, 22050 Hz). No
  recordings, no stock audio. `crash`/`fuel`/`gameover`/`lowfuel` are
  byte-identical to before (md5-verified); only `coin` and `click`
  changed (see §3, §4).

## 2) Engine sounds — what changed per vehicle type

Before: ONE synthesized 55 Hz putt-putt loop (`engine_loop.wav`, deleted)
for all nine vehicles, differing only by base pitch.

After: four real recordings, one per vehicle class. `set_engine_vehicle()`
in `audio_manager.gd` now swaps the loop when the class changes
(`ENGINE_STREAMS` / `ENGINE_CLASS_FOR_VEHICLE`); the per-vehicle base
pitch still applies on top, so the five Hiluxes still sound distinct
from each other.

| Vehicle(s) | Class | Loop | Character | Base pitch |
|---|---|---|---|---|
| Hilux 81, 80, 82, 83, 84 | `hilux` | `engine_hilux.wav` — "Old Car Idle": tired old car, rough idle, ticking tappets | rough old petrol/diesel idle | 1.00 / 0.94 / 0.98 / 1.02 / 1.02 |
| Hyundai (كريز), blue van (أمجاد) | `van` | `engine_van.wav` — "Car Engine - Idle": lumpy four-cylinder idle | higher-revving small van | 0.84 / 0.92 |
| Rosa bus | `bus` | `engine_bus.wav` — "Truck Engine - Diesel Idle": big diesel, low and clattery | deep diesel bus idle | 0.74 |
| Lorry (old truck) | `lorry` | `engine_lorry.wav` — "Truck Engine - Diesel Driving": heavy diesel pulling under load | deepest, loaded diesel rumble | 0.68 |

- Donkey cart: deleted 2026-12-06, no engine and no hoof sound needed.
  (`tools/gen_audio.py` no longer generates `hoof.wav` or the old
  `engine_loop.wav`; the generator functions stay in the file for
  reference only.)
- Processing (`tools/prepare_engine_loops.py`): stereo → mono, resample
  48000 → 11025 Hz, trim to exactly 2.0 s, peak-normalize to 0.5.
  Why 11025 Hz: the loops carry 99.5–99.9% of their energy below 500 Hz
  and ~0% above 4 kHz, so 11025 Hz (5.5 kHz Nyquist) is sonically
  transparent and each loop is only 44,144 bytes.
- Seamless loop: the sources are already seamless; the script picks the
  2.0 s window (start offset in 1 ms steps, length 0.99–1.01×) with the
  smallest |last − first| step. Measured seam steps after processing:
  hilux 0.0006, van 0.0011, bus 0.0000, lorry 0.0000 (peak 0.5) —
  effectively click-free at the loop point.
  (A first attempt used a 20 ms tail-into-head crossfade splice; it
  CREATED steps of 0.24–0.90 at the wrap and was thrown away — the
  lesson is recorded in the script.)
- Size: audio total was 196,150 bytes → now **278,266 bytes** (+82 KB
  for four real loops). The web build matters, so the loops were kept
  at 11025 Hz mono rather than the 48 kHz stereo masters (384 KB each).

## 3) Coin sound too loud — before / after

| | Before | After |
|---|---|---|
| WAV | `coin.wav` peak 0.555, RMS 0.216 (amp 0.55) | peak **0.404**, RMS 0.157 (amp 0.40) — −2.8 dB |
| Player volume | −6.0 dB (`_make_player(COIN_STREAM, -6.0)`) | **−20.0 dB** (`COIN_VOLUME_DB`, `audio_manager.gd:81,131`) — −14 dB |
| **Combined** | — | **≈ −17 dB, ~7× quieter in amplitude** |

- Same two-note ding (E6 → B6, 0.30 s); only the level changed.
- The 3-player round-robin is unchanged, so rapid coin pickups still
  overlap cleanly — just quietly. If the user still finds it loud/quiet,
  the single knob is `COIN_VOLUME_DB` in `audio_manager.gd`.

## 4) Click sound delayed — root cause and fix

### What the cause was NOT

The task's first hypothesis — "loaded/played on demand, or the player is
created per click" — is **false in this code**. The click player is
created once in `AudioManager._ready()` (`_make_player(CLICK_STREAM, …)`),
its stream is `load()`ed there, and `play_click()` just calls `play()` on
that ready player. Preloading was already in place; nothing to fix there.

### The real causes (two)

1. **Button fires on release, not on press.** Godot `Button` defaults to
   `action_mode = ACTION_MODE_BUTTON_RELEASE`, so the `pressed` signal —
   and the click sound — only fire when the finger/mouse goes UP, i.e.
   ~100–300 ms after the tap lands on touch. That is exactly "the click
   plays late". (The 0.12 s `create_timer` waits in the scene-change
   handlers are AFTER `play_click()`, so they are not the delay.)
2. **The old click was too quiet and soft to notice on time.** 0.07 s,
   1150 Hz sine, 8 ms attack ramp, peak 0.329, played at −10 dB. On a
   phone speaker it was easy to miss, which also reads as "late".

### The fix (all inside the audio system)

- **Sharper + louder click:** `tools/gen_audio.py` `click()` rewritten —
  0.06 s, 1500 Hz + 3000 Hz overtone, **1 ms attack** (near-instant
  onset), a 4 ms filtered-noise "tok" transient at the start, peak
  **0.653** (was 0.329). Player −10 dB → **−6 dB** (`CLICK_VOLUME_DB`,
  `audio_manager.gd:82,135`). It now reads as an immediate tap.
- **New helper `AudioManager.bind_click(button)`** (`audio_manager.gd`,
  after `engine_stream_path()`): sets
  `button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS` so `pressed`
  fires the moment the finger/mouse goes DOWN, and connects `play_click()`
  to `pressed` (guarded against double-connect). The click then comes from
  the preloaded player with no load and no per-click allocation; calling
  `play()` on the already-playing 0.06 s player just restarts it.
- The scene-change handlers that wait 0.12 s after `play_click()` need no
  change: the click now starts on press-down and the scene still changes
  0.12 s later.

### What the UI worker still has to do (integration — I did NOT edit these files)

Rule: bind each button ONCE via `audio.bind_click(btn)` right after it is
created, and REMOVE the `audio.play_click()` call from that button's
handler — otherwise the click sounds twice (harmless in practice: two
`play()` calls in the same frame just restart the 0.06 s player, so it
still sounds like one click — but remove it anyway for cleanliness).

- **`scripts/garage.gd`** — `audio` exists before `_build_ui()`, so
  `audio.bind_click(…)` works at creation:
  - Back button (`_build_ui`, line 272): `audio.bind_click(back_btn)`;
    remove `audio.play_click()` from `_on_back_pressed` (line 95).
  - Tab buttons (`_build_ui`, lines 237/243): `audio.bind_click(_tab_vehicles_btn)` /
    `audio.bind_click(_tab_upgrades_btn)` — these tabs are SILENT today
    (`_set_section` never played a click), so binding only adds the click.
  - Prev/next (`_build_vehicles_section`, lines 383/399):
    `audio.bind_click(prev_btn)` / `audio.bind_click(next_btn)`; remove
    the `play_click()` in `_preview_step` (line 442).
  - Vehicle action button (`_veh_action_btn`, line 374):
    `audio.bind_click(_veh_action_btn)`; remove the `play_click()` calls
    in `_buy` (166), `_buy_vehicle` (183) and `_select_vehicle` (199).
    (Note: `_buy`/`_buy_vehicle` also play the click on a FAILED buy
    attempt today? No — the click is after the guards pass. Binding
    plays the click on every tap including failed buys; acceptable —
    it is the tap feedback, not a success sound.)
- **`scripts/main_menu.gd`** — `audio` exists before the UI is built:
  - Play button (created ~line 125, handler `_on_play_pressed` line 233):
    `audio.bind_click(play_btn)`; remove line 233's `play_click()`.
  - Garage button (~line 142, handler `_on_garage_pressed` line 238):
    `audio.bind_click(garage_btn)`; remove line 238's `play_click()`.
  - Environment buttons (~line 186, handler `_on_env_button` line 249):
    `audio.bind_click(env_btn)`; remove line 249's `play_click()`.
  - Mute button (~line 156): binds to `audio.toggle_muted()` directly
    and plays no click today — OPTIONAL: `audio.bind_click(_mute_btn)`
    (click sounds on un-mute; on mute it is silenced by the mute guard).
- **`scripts/hud.gd` + `scripts/main.gd` (HUD buttons) — different timing,
  do it this cheaper way:** in `main.gd`, `hud = Hud.new(); add_child(hud)`
  runs `hud._ready()`/`_build()` BEFORE `hud.audio = audio` on the next
  line, so `audio` is null while HUD buttons are created and
  `bind_click()` cannot be called there. Instead, add ONE line in
  `hud.gd` `_make_button()` (~line 65–71, the factory every HUD button
  goes through):
  `b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS`
  That flips pause / restart / resume / menu / retry / mute to fire on
  press-down with no audio reference needed, and the existing
  `audio.play_click()` calls in `main.gd` (`toggle_pause` resume branch
  line 390, `restart_run` line 393, `go_to_menu` line 478) then fire on
  press-down too — no handler changes, no double-play risk. (Gas/brake
  pedals use `button_down`, not `pressed`, so the flip does not affect
  them. `main.gd:512` is the `--test-audio` hook's own `play_click()` —
  test code, leave it.)
- After binding, spot-check on the phone: tap a garage tab and the
  back button — the click should sound the instant the finger lands,
  before the finger lifts.

## 5) Audio API — stable for the UI worker

Nothing was removed; two functions were added. All existing call sites
(`main.gd`, `garage.gd`, `main_menu.gd`, `hud.gd`) keep working unchanged.

| Function | Purpose / notes |
|---|---|
| `play_click()` | UI tap sound. Preloaded player, instant. Prefer `bind_click(btn)` (see §4) over calling this in handlers. |
| `bind_click(button: BaseButton)` | **NEW.** One call per button at creation: press-down firing + connects `play_click()`. Remove the handler's own `play_click()` when you bind. |
| `play_coin()` | Coin pickup (round-robin over 3 players). Now −20 dB (see §3). |
| `play_fuel()` / `play_crash()` / `play_land()` / `play_gameover()` / `play_low_fuel()` | Unchanged (same streams, same levels: fuel −6, crash −4, land −18, gameover −6, lowfuel −10 dB). |
| `set_engine_vehicle(vehicle_id)` | Unchanged signature. Now ALSO swaps the engine loop to the vehicle's class (hilux/van/bus/lorry). Call it whenever the selected vehicle changes, as today. |
| `update_engine(speed_frac, gas, enabled, delta)` | Unchanged. Pitch/volume still follow speed + throttle every frame; base pitch per vehicle unchanged. |
| `stop_engine()` / `stop_all()` / `release_streams()` | Unchanged (autotest quit path). |
| `engine_playing()` / `engine_pitch()` / `engine_volume_db()` | Unchanged. |
| `engine_class()` / `engine_stream_path()` | **NEW.** Return the current class (`"hilux"`/`"van"`/`"bus"`/`"lorry"`) and loop path — for logs / the `--test-audio` hook. |
| `set_muted(v)` / `toggle_muted()` / `set_volume(v)` / `muted` / `volume` / `settings_changed` | Unchanged. |
| `plays` dict | Unchanged (`coin/fuel/click/crash/gameover/lowfuel/land` counts for `--test-audio`). |

Volume changes summary: coin −6 → **−20 dB** (WAV also 0.55 → 0.40 peak);
click −10 → **−6 dB** (WAV also sharper, peak 0.33 → 0.65). Everything
else unchanged. Master-bus mute/volume behaviour unchanged.

## 6) Verification

- `godot --headless --path . --import` (godot at
  `~/workspace/tools-godot/godot`, via `flock -w 900 /tmp/mishwar-godot.lock`):
  **exit 0, zero ERROR lines**. `.import` files generated for all four new
  loops; `audio/engine_loop.wav(.import)` deleted.
- `--test-audio` headless autotest (8 s, full gas), one run per engine
  class — **all exit 0, zero ERROR lines**:
  - Hilux: `[AUDIO] engine started vehicle=hilux class=hilux stream=res://audio/engine_hilux.wav base_pitch=1.00 pitch=0.93 vol_db=-18.5` →
    `[AUDIO-TEST] t=2.0 engine_playing=true pitch=1.15 vol_db=-13.5 … plays={coin: 1, fuel: 1, click: 1}` →
    DONE distance=94.9 m coins=16 fuel=82%, `plays={coin: 17, fuel: 1, click: 1}`.
  - Lorry: `vehicle=lorry class=lorry stream=res://audio/engine_lorry.wav base_pitch=0.68` →
    `engine_playing=true pitch=0.77` → DONE 79.9 m, 12 coins, `plays={coin: 13, fuel: 1, click: 1}`.
  - Rosa: `vehicle=rosa class=bus stream=res://audio/engine_bus.wav base_pitch=0.74` →
    `engine_playing=true pitch=0.86` → DONE 95.8 m, 16 coins, `plays={coin: 17, fuel: 1, click: 1}`.
  - Hyundai: `vehicle=hyundai class=van stream=res://audio/engine_van.wav base_pitch=0.84` →
    `engine_playing=true pitch=0.95` → DONE 86.4 m, 14 coins, `plays={coin: 15, fuel: 1, click: 1}`.
  - So all four loops load, loop, and pitch-follow; coin/fuel/click all
    log as playing. (The full 9-vehicle autotest suite was NOT run —
    left for the final verifier, as instructed.)
- Coin volume in place: `COIN_VOLUME_DB = -20.0` (`audio_manager.gd:81`)
  wired to the coin players (line 131); regenerated `coin.wav` peak
  0.404 (was 0.555). Click: `CLICK_VOLUME_DB = -6.0` (lines 82, 135);
  `click.wav` peak 0.653, 0.06 s, 1 ms attack.
- Unchanged sounds verified byte-identical by md5 before/after regen:
  `crash.wav`, `fuel.wav`, `gameover.wav`, `lowfuel.wav`.
- Distances in these runs (94.9 / 79.9 / 95.8 / 86.4 m) differ slightly
  from the Stage 7 Hilux baseline (97.3 m); audio cannot affect physics
  (it only sets pitch/volume on a player), and headless frame timing
  varies run to run — flagged for the final verifier's 9-vehicle run,
  not treated as a regression.
- NOT verified here (needs the phone / live web build): how the real
  loops and the quieter coin actually sound on the device speaker, and
  the tap-timing feel of `bind_click` — the UI worker's bindings in §4
  are still pending, so the press-down click has not yet been exercised
  through a real button. No deploy was done (instructed).

## Files

- `scripts/audio_manager.gd` — per-class engine streams, coin −20 dB,
  click −6 dB, `bind_click()`, `engine_class()`/`engine_stream_path()`.
- `tools/prepare_engine_loops.py` — NEW: downloads the four CC BY 4.0
  masters, builds the 11025 Hz mono 2.0 s loops.
- `tools/gen_audio.py` — coin softer (0.55→0.40), click sharper/louder,
  no longer generates `engine_loop.wav` / `hoof.wav`.
- `audio/engine_{hilux,van,bus,lorry}.wav` — NEW (44,144 bytes each).
- `audio/coin.wav`, `audio/click.wav` — regenerated (quieter / sharper).
- `audio/engine_loop.wav` (+ `.import`) — DELETED (replaced).
- `FIXES4_SOUNDS_NOTES.md` — this file.
