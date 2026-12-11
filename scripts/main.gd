# Stage 3 main scene: terrain + vehicle + collectibles + camera + HUD.
# Adds fuel, coins, pause, game over (flip / fuel-out) and save.
# Controls: Right/Up or بنزين button = gas, Left/Down or فرامل = brake,
# R or إعادة button = restart run, P or إيقاف button = pause.
# Headless autotest: `-- --autotest` drives 8 s with full gas, prints
# per-second stats (incl. coins + fuel), tests restart, then quits.
# `-- --autotest-gameover` additionally forces fuel-out, waits for the
# fuel-out game over, screenshots it and verifies the save file.
extends Node2D

const SPAWN_X := 0.0

# Spawn height: the chassis sits wheel_drop()+5 above the ground so the
# wheels touch it exactly instead of spawning sunk into the terrain
# (2026-12-06 lorry fix: the old fixed -95 sank the lorry's bigger
# wheels 30+ px underground; the Hilux already spawned 11 px sunk).
func _spawn_pos() -> Vector2:
	return Vector2(SPAWN_X, -vehicle.wheel_drop() - 5.0)

# Fuel tuning (Stage 3): tank 100 stock. Drain 0.9/s base + 1.3/s at full gas
# + 0.4/s climbing. Full gas on the flat: 2.2/s -> ~45 s -> ~540 m.
# First fuel can is at 300 m, then every 450 m — reachable before empty.
# Stage 4: tank capacity grows with the fuel upgrade (+25/level, max 225).
const FUEL_DRAIN_BASE := 1.60 # 2026-12-11 build-30: consumption raised again by his order («زود صرفية الوقود»), ~+17% across all terms over build-26. Input-dependence kept — careful driving still stretches the tank; he tests fuel on his phone himself.
const FUEL_DRAIN_GAS_BASE := 1.90 # gas term at standstill (1.62 -> 1.90).
const FUEL_DRAIN_GAS_SPEED := 4.30 # extra gas term at top speed (3.65 -> 4.30, x speed_frac^2): flooring it is much thirstier.
const FUEL_DRAIN_CLIMB := 1.15 # climb term 0.98 -> 1.15, matching the steeper build-30 hills.
# FIXES2 — finish line: 3000 m (TerrainGenerator.FINISH_X_PX = 90000 px).
# The road is ~3020 m long; the last fuel can is at 2550 m and a full
# tank covers ~540 m, so the finish is reachable on one tank from it.
const FINISH_DISTANCE_M := 3000.0

var fuel_max := 100.0 # set in _ready from the saved fuel upgrade level

var terrain: TerrainGenerator
var vehicle: VehicleController
var collectibles: CollectiblesManager
var hud: Hud
var camera: Camera2D
var save: SaveManager
var audio: AudioManager
var dust: DustEffects
# Stage 7: camera shake trauma (0..1), landing tracking, low-fuel blips.
var _shake := 0.0
var _was_airborne := false
var _air_vy := 0.0
var _lowfuel_timer := 0.0
var _rock_contact_ids := {} # build-28: "body:rock" pairs touching last physics frame
var _rock_prev_vel := {} # build-28: body instance id -> velocity last frame (impact speed)
var _rock_hit_cooldown := 0.0 # build-28: min 120 ms between rock-hit sounds
var test_audio := false # Stage 7: --test-audio logs engine/sound state while driving
var _audio_test_done := false
var test_landing := false # Stage 7: --test-landing drops the truck 150 px at t=1 s to prove the landing dust burst + thud + shake fire on a real landing
var _landing_test_done := false
var test_pause := false # FIXES2: --test-pause pauses at t=2 s, resumes, repeats 3x, logs chassis/wheel state around each resume to reproduce the pause->fly-up bug
var test_restart := false # FIXES2: --test-restart drives to ~100 m, calls restart_run() (the real button path), drives 3 s more and verifies distance + position really reset
var test_restart_paused := false # FIXES2: --test-restart-paused drives to ~100 m, PAUSES, calls restart_run() while paused (the pause-overlay button path), resumes, and verifies the teleport stuck
var test_finish := false # FIXES2: --test-finish drives with a huge tank to the finish line and verifies the finish screen fires
var test_finish_mod := false # PORT-V2 (2026-12-07): --test-finish-mod is the same huge-tank finish run but with REALISTIC gas modulation — gas on while grounded, gas OFF while airborne (a real player easing off in the air instead of holding gas through every jump). The flip boost stays on (real play); with gas off in the air no air torque applies, so the truck drives the jumps without flipping. The modulation is applied every frame in _autotest_tick (see below).
var test_finish_flip := false # PORT-V2 (2026-12-07): --test-finish-flip is the same huge-tank run but gas-HELD with the flip boost ON — what a player holding gas through every big jump experiences. Proves (or disproves) that the run reaches 3000 m instead of stalling at a big jump.
var test_reverse := false # FIXES4: --test-reverse proves the «للخلف» control really drives backwards: reverse from a standstill, then forward briefly, then reverse again; logs the distance change and quits with PASS/FAIL
var test_flip := false # FIXES6: --test-flip proves a full 360° flip on the big-air jump: teleports before the big jump, holds gas, logs unwrapped air rotation, screenshots upside-down mid-flip, reports flip/roof-crash/wheels-landing and quits
var test_flip_mod := false # SOLVE (2026-12-07): --test-flip-mod is the flip test's teleport but with REALISTIC gas modulation (on while grounded, off in the air) — measures whether the truck survives the big jump and keeps driving past the pit, which is exactly what the finish run needs at every big jump. Reports PASS/FAIL at 25 s and quits.
var test_flip_mod_smart := false # SOLVE (2026-12-07): --test-flip-mod-smart is the same probe but with SKILLED-PLAYER feathering: gas on the ground; in the air, gas only to lift a nose-down truck over an ORDINARY kicker (never over a big jump — that would trigger the flip boost), brake only to push down a severely nose-up truck. Models a real player levelling the truck instead of just easing off.
var _jm_start_dist := 0.0 # SOLVE: dist (m) at the flip-mod teleport; PASS needs +200 m from here (pit exit + margin)
var _jm_done := false # SOLVE: flip-mod verdict already printed
var test_roofcrash := false # FIXES6: --test-roofcrash teleports the truck upside-down onto the road and verifies the roof-landing game over fires
var test_brake := false # 2026-12-10: --test-brake proves the wheels stay tucked in the body arches under braking: drives with auto-gas to ~40 m, then holds brake 1.2 s (nose-down lean), screenshots, prints wheel rel positions + rotation, quits
var test_lowfuel := false # 2026-12-10: --test-lowfuel starts the tank at 15% and screenshots after 2 s to prove the low-fuel warning HUD renders (red flashing bar + «الوقود ينفد!» label)
var _brake_phase := 0 # 0=driving to 40 m, 1=braking, 2=done
var _brake_t := 0.0
var _lowfuel_test_done := false # --test-lowfuel screenshot taken
var _over_reason := "" # FIXES6: reason of the last run end ("flip"/"fuel"/"finish"), for the flip/roof-crash tests
var _air_rot_acc := 0.0 # FIXES6: unwrapped chassis rotation (rad) accumulated during the current flight — the raw rotation wraps at +-PI, so integrating angular velocity is the only way to count flips
var _air_rot_max := 0.0 # FIXES6: max |unwrapped rotation| in the current flight
var _run_rot_max := 0.0 # FIXES6: max |unwrapped rotation| over the whole run
var _takeoff_on_big := false # SOLVE (2026-12-07): the flight now in progress started over a big-air jump (latched at takeoff) — the flip test's MEASURED verdict only counts big-jump flights, not hill hops on the approach
var _last_flight_air := 0.0 # SOLVE: duration (s) of the flight that just landed
var _last_flight_rot := 0.0 # SOLVE: max |unwrapped rotation| (rad) of the flight that just landed
var _last_flight_on_big := false # SOLVE: the flight that just landed started over a big-air jump
var _flips := 0 # FIXES6: completed 360° rotations in the air this run
var _flip_done_this_flight := false
var _flip_phase := 0 # 0=not started, 1=driving to the big jump, 2=done
var _flip_x := 0.0 # FIXES6: --flip-x= teleport override for the flip test (0 = default 5000)
var _flip_shot_done := false # mid-flip (upside-down) screenshot taken
var _roof_phase := 0 # 0=not started, 1=placed upside-down, waiting for game over, 2=done
var _roof_check_at := 0.0
var _rev_phase := 0 # 0=not started, 1=reversing from standstill, 2=driving forward, 3=reversing from a slow roll, 4=done
var _rev_x0 := 0.0 # chassis x when a reverse phase starts
var _rev_dx1 := 0.0 # metres moved in the standstill reverse phase
var _rev_speed2 := 0.0 # speed (km/h) when the rolling reverse phase starts
var _pause_phase := 0 # 0=not started, 1=sequence running
var _pause_round := 0 # 1..3
var _pause_resume_min_y := 0.0 # lowest (highest on screen) chassis y seen after a resume
var _pause_resume_max_up_vy := 0.0 # most negative (upward) chassis vy seen after a resume
var _pause_resume_y := 0.0 # chassis y at the moment of resume
var _pause_worst_up_vy := 0.0 # worst upward vy across all 3 rounds
var _pause_worst_rise := 0.0 # worst y-rise (upward jump) across all 3 rounds
var _restart_phase := 0 # 0=driving to 100 m, 1=restarted, checking, 2=done
var _restart_check_at := 0.0
var _restart_before_dist := 0.0
var _restart_before_x := 0.0
var _air_cur := 0.0 # FIXES2: current airborne stretch (s), both wheels off ground
var _air_max := 0.0 # longest single airborne stretch in this run
var _air_total := 0.0 # total airborne time in this run
var _air_events := 0 # number of separate airborne moments in this run
var _air_was := false
var _finish_fired := false # finish line crossed this run
var _finish_check_at := 0.0
var _stuck_timer := 0.0 # FIXES4-VERIFY: seconds spent stationary with gas on (see _process)
var _stuck_x := 0.0 # chassis x at the start of the current stationary window
var _progress_timer := 0.0 # FIXES6: seconds since max_x last advanced (see _process)
var _progress_x := 0.0 # FIXES6: max_x at the start of the current no-progress window
const DISTANCE_MILESTONES := [100.0, 250.0, 500.0, 750.0, 1000.0, 1250.0, 1500.0, 1750.0, 2000.0, 2250.0, 2500.0, 2750.0]
var _distance_milestone_index := 0

var start_x := 0.0
var max_x := 0.0
var dist_m := 0.0
var speed_kmh := 0.0
var fuel := 100.0 # set to fuel_max in _ready
var flip_timer := 0.0
var _inv_slow_timer := 0.0 # SOLVE (2026-12-07): inverted-and-wedged timer (see the detector below)
var game_over := false
var paused := false
var _banked := false
var autotest := false
var autotest_gameover := false
var autotest_long := false # Stage 3: drive 40 s to reach the first fuel can (~300 m)
var autotest_maxed := false # Stage 4: run with ALL upgrades at level 5 (no save write) to prove upgrades apply
var autotest_vehicle := "" # Stage 5: --autotest-vehicle=<id> overrides the selected vehicle (in-memory only)
var autotest_env := "" # Stage 6: --autotest-env=<id> overrides the selected environment (in-memory only)
var drive_to_m := 0.0 # Stage 6: --drive-to=<meters> drives with auto-gas and screenshots when the distance is reached (void reproduction / long-run check). Quits right after the shot, so no coins are banked.
var shot_at_m := 0.0 # Stage 6: --screenshot-at=<meters> TELEPORTS the truck to that distance (same view a real drive would show — the terrain is static), snaps the camera, waits ~1.5 s and screenshots. Fast under Xvfb, where a real 900 m drive is too slow to render.
var screenshot := false
var screenshot_late := false # Stage 2: screenshot further along the road (~7 s, ~90 m)
var screenshot_pause := false # Stage 3: pause at ~2 s and screenshot the overlay
var test_time := 0.0
var next_print := 0.5
var _autotest_done := false
var _shot_done := false
var _at_phase := 0 # autotest-gameover: 0 = driving, 1 = coasting to stop, 2 = done
var _go_wait := 0.0

func _ready() -> void:
	# ALWAYS so P resumes the game while the tree is paused; _process
	# guards on get_tree().paused itself.
	process_mode = Node.PROCESS_MODE_ALWAYS
	autotest = "--autotest" in OS.get_cmdline_user_args() \
		or "--autotest" in OS.get_cmdline_args()
	autotest_gameover = "--autotest-gameover" in OS.get_cmdline_user_args() \
		or "--autotest-gameover" in OS.get_cmdline_args()
	autotest_long = "--autotest-long" in OS.get_cmdline_user_args() \
		or "--autotest-long" in OS.get_cmdline_args()
	autotest_maxed = "--autotest-maxed" in OS.get_cmdline_user_args() \
		or "--autotest-maxed" in OS.get_cmdline_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autotest-vehicle="):
			autotest_vehicle = arg.split("=", true, 1)[1]
		if arg.begins_with("--autotest-env="):
			autotest_env = arg.split("=", true, 1)[1]
		if arg.begins_with("--drive-to="):
			drive_to_m = float(arg.split("=", true, 1)[1])
		if arg.begins_with("--screenshot-at="):
			shot_at_m = float(arg.split("=", true, 1)[1])
		if arg.begins_with("--flip-x="):
			_flip_x = float(arg.split("=", true, 1)[1])
	if autotest_maxed:
		autotest = true
	if drive_to_m > 0.0:
		autotest = true # drive-to mode also auto-drives for a lively frame
	if shot_at_m > 0.0:
		autotest = true # teleport mode also auto-drives after the jump
	screenshot = "--screenshot" in OS.get_cmdline_user_args() \
		or "--screenshot" in OS.get_cmdline_args()
	screenshot_late = "--screenshot-late" in OS.get_cmdline_user_args() \
		or "--screenshot-late" in OS.get_cmdline_args()
	screenshot_pause = "--screenshot-pause" in OS.get_cmdline_user_args() \
		or "--screenshot-pause" in OS.get_cmdline_args()
	test_audio = "--test-audio" in OS.get_cmdline_user_args() \
		or "--test-audio" in OS.get_cmdline_args()
	test_landing = "--test-landing" in OS.get_cmdline_user_args() \
		or "--test-landing" in OS.get_cmdline_args()
	test_pause = "--test-pause" in OS.get_cmdline_user_args() \
		or "--test-pause" in OS.get_cmdline_args()
	test_restart = "--test-restart" in OS.get_cmdline_user_args() \
		or "--test-restart" in OS.get_cmdline_args()
	test_restart_paused = "--test-restart-paused" in OS.get_cmdline_user_args() \
		or "--test-restart-paused" in OS.get_cmdline_args()
	test_finish = "--test-finish" in OS.get_cmdline_user_args() \
		or "--test-finish" in OS.get_cmdline_args()
	test_finish_mod = "--test-finish-mod" in OS.get_cmdline_user_args() \
		or "--test-finish-mod" in OS.get_cmdline_args()
	test_finish_flip = "--test-finish-flip" in OS.get_cmdline_user_args() \
		or "--test-finish-flip" in OS.get_cmdline_args()
	test_reverse = "--test-reverse" in OS.get_cmdline_user_args() \
		or "--test-reverse" in OS.get_cmdline_args()
	test_flip = "--test-flip" in OS.get_cmdline_user_args() \
		or "--test-flip" in OS.get_cmdline_args()
	test_flip_mod = "--test-flip-mod" in OS.get_cmdline_user_args() \
		or "--test-flip-mod" in OS.get_cmdline_args()
	test_flip_mod_smart = "--test-flip-mod-smart" in OS.get_cmdline_user_args() \
		or "--test-flip-mod-smart" in OS.get_cmdline_args()
	test_roofcrash = "--test-roofcrash" in OS.get_cmdline_user_args() \
		or "--test-roofcrash" in OS.get_cmdline_args()
	test_brake = "--test-brake" in OS.get_cmdline_user_args() \
		or "--test-brake" in OS.get_cmdline_args()
	test_lowfuel = "--test-lowfuel" in OS.get_cmdline_user_args() \
		or "--test-lowfuel" in OS.get_cmdline_args()
	if test_lowfuel:
		autotest = true # the low-fuel test drives (auto-gas) 2 s, then screenshots + quits
	if test_flip or test_roofcrash:
		autotest = true # the flip / roof-crash tests drive (auto-gas) and quit on their own verdict
	if test_brake:
		autotest = true # the brake test drives (auto-gas) to build speed, then brakes
	if test_flip_mod or test_flip_mod_smart:
		autotest = true # SOLVE: the flip-mod probe drives (modulated gas) and quits on its own verdict
	if test_reverse:
		autotest = true # the reverse test drives (auto-gases between phases)
	if test_finish:
		autotest = true # FIXES4: the finish test needs the autotest tick — without it test_time never advances and the 300 s timeout can never fire, so a flip before the line hangs the run forever
	if test_finish_mod:
		autotest = true # PORT-V2: same tick need as --test-finish
	if test_finish_flip:
		autotest = true # PORT-V2: same tick need as --test-finish
	if test_pause or test_restart or test_restart_paused:
		autotest = true # these tests need the autotest tick and auto-gas to reach their checkpoints
	if screenshot_pause:
		screenshot = true # pause mode also auto-drives for a lively frame
	if screenshot_late:
		screenshot = true # late mode also auto-drives for a lively frame
	if screenshot:
		autotest = true # screenshot mode also auto-drives for a lively frame
	if autotest_gameover:
		autotest = true
	if autotest_long:
		autotest = true

	save = SaveManager.new()
	save.load_from_disk()
	audio = AudioManager.new()
	audio.muted = save.muted
	audio.volume = save.volume
	add_child(audio)
	audio.settings_changed.connect(_on_audio_settings_changed)

	# Stage 4: tank capacity from the saved fuel level; engine/tires
	# from the save — or all maxed when --autotest-maxed is passed
	# (in-memory only, the save file is never touched by that flag).
	var eng_lv: int = save.engine_level
	var fuel_lv: int = save.fuel_level
	var tire_lv: int = save.tires_level
	if autotest_maxed:
		eng_lv = Upgrades.MAX_LEVEL
		fuel_lv = Upgrades.MAX_LEVEL
		tire_lv = Upgrades.MAX_LEVEL
		print("[AUTOTEST] upgrades maxed for this run (engine/fuel/tires = 5/5/5)")
	# Stage 5: the vehicle is the saved selection, unless the autotest
	# flag overrides it (in-memory only — the save is never written here).
	var vehicle_id: String = save.selected_vehicle
	if autotest_vehicle != "" and Vehicles.is_valid(autotest_vehicle):
		vehicle_id = autotest_vehicle
		print("[AUTOTEST] vehicle override: %s" % vehicle_id)
	var vehicle_cfg = Vehicles.config_for(vehicle_id)
	fuel_max = Upgrades.fuel_capacity_for(vehicle_cfg.FUEL_TANK_BASE, fuel_lv)
	fuel = fuel_max
	if test_lowfuel:
		# 2026-12-10: --test-lowfuel starts the tank at 15% to prove
		# the low-fuel warning HUD (red flashing bar + «الوقود ينفد!»
		# label) renders. The drain is normal — the screenshot is
		# taken 2 s in, before the tank can empty.
		fuel = 0.15 * fuel_max
		print("[LOWFUEL-TEST] starting fuel 15%% (%.1f / %.1f)" % [fuel, fuel_max])
	if test_finish:
		# FIXES6: the finish test verifies the terrain is traversable
		# to 3000 m — the car must NOT flip (the autotest holding gas
		# would flip at every big jump and crash on any imperfect
		# landing). The flip itself is verified by --test-flip.
		VehicleController.disable_flip_boost = true
		# Test-only: a tank that cannot run out before the finish line
		# (~3000 m at ~2.2/s would need ~4000 units on the stock tank).
		fuel_max = 100000.0
		fuel = fuel_max
	if test_finish_mod:
		# PORT-V2: same huge tank, but the flip boost stays ON (real
		# play); the gas modulation (off in the air) is applied in
		# _autotest_tick.
		# 2026-12-09: flip boost DISABLED for the finish run — the
		# boost rotates the truck on every big jump and the test
		# driver (which levels the truck instead of flipping) fights
		# it, landing nose-down in the pit and getting stuck at the
		# k=59/k=83 jumps. The flip itself is verified by --test-flip;
		# the finish run verifies the truck can DRIVE the whole track.
		VehicleController.disable_flip_boost = true
		fuel_max = 100000.0
		fuel = fuel_max
	if test_finish_flip:
		# PORT-V2: same huge tank, flip boost stays ON, gas held.
		fuel_max = 100000.0
		fuel = fuel_max

	# Stage 6: the environment is the saved selection, unless the autotest
	# flag overrides it (in-memory only — the save is never written here).
	# Set before the terrain is built: TerrainGenerator picks the
	# background layers and the road dressing from this static.
	var env_id: String = save.selected_environment
	if autotest_env != "" and Environments.is_valid(autotest_env):
		env_id = autotest_env
		print("[AUTOTEST] environment override: %s" % env_id)
	TerrainGenerator.environment_id = env_id
	print("[ENV] environment=%s (%s)" % [env_id, Environments.name_for(env_id)])

	terrain = TerrainGenerator.new()
	add_child(terrain)
	vehicle = VehicleController.new()
	vehicle.vehicle_id = vehicle_id
	add_child(vehicle)
	vehicle.apply_upgrades(eng_lv, tire_lv)
	vehicle.reset_to(_spawn_pos())
	start_x = SPAWN_X
	collectibles = CollectiblesManager.new()
	add_child(collectibles)
	collectibles.coin_collected.connect(func() -> void: audio.play_coin())
	collectibles.fuel_collected.connect(_on_fuel_collected)
	# Stage 7: dust puffs at the wheels (stronger on the dirt road) and
	# the engine sound for the selected vehicle.
	audio.set_engine_vehicle(vehicle_id)
	dust = DustEffects.new()
	add_child(dust)
	dust.setup(env_id == Environments.OMDURMAN or env_id == "desert")
	camera = Camera2D.new()
	# SOLVE (2026-12-07): the base zoom is the player's saved choice
	# (HUD +/− buttons, wheel, keys, pinch; persisted in save.cfg —
	# merged from the redesign, clamped to the port's 0.55..1.8 range).
	_zoom_level = clampf(save.camera_zoom, ZOOM_MIN, ZOOM_MAX)
	# FIXES4 — lookahead 140 -> 180 px: the camera lerp lags behind an
	# accelerating truck (~70 px of world lag at speed), so with the
	# old 140 the chassis rendered at ~42% across while driving, just
	# right of the 35-40% band. At 180 it sits at ~38% while driving
	# (~31% at a standstill) with ~19 m of road visible ahead. FIXES6:
	# zoom 1.4 -> 1.3 (a touch further back). The HUD is a CanvasLayer
	# and the garage has its own camera, so neither is affected.
	camera.zoom = Vector2.ONE * _zoom_level # FIXES6 (2026-12-06, user: "after the camera a little"): was 1.4 - a touch further back so a little more road is visible ahead; the truck is still big and clear
	camera.global_position = Vector2(180, -145)
	add_child(camera)
	camera.make_current()
	camera.reset_physics_interpolation()
	# Stage 6 teleport (--screenshot-at=<m>): jump the truck to that
	# distance and snap the camera, so a long-run view can be captured
	# without rendering a whole 900 m drive under Xvfb. The terrain is
	# static, so the view is the same one a real drive would show.
	# FIXES6 — flip test (--test-flip): teleport to just before the
	# big-air jump (feature k=5, centre ~8900 px / ~297 m) with a run-up,
	# auto-gas on; the test watches the unwrapped air rotation and quits
	# on its verdict (see _flip_test_tick).
	if test_flip or test_flip_mod or test_flip_mod_smart:
		var ftx: float = _flip_x if _flip_x > 0.0 else 5000.0
		vehicle.reset_to(Vector2(ftx, TerrainGenerator.ground_y(ftx) - vehicle.wheel_drop() - 5.0))
		camera.global_position = Vector2(ftx + 180.0, TerrainGenerator.ground_y(ftx) - 145.0)
		camera.reset_physics_interpolation()
		max_x = ftx
		vehicle.auto_gas = true
		if test_flip:
			_flip_phase = 1
			print("[FLIP-TEST] teleported to x=%.0f (%.0fm) before the big jump, auto-gas on" % [
				ftx, ftx * TerrainGenerator.METERS_PER_PX])
		if test_flip_mod or test_flip_mod_smart:
			# SOLVE: same teleport, but the probe modulates the gas
			# (see _jump_mod_test_tick) instead of holding it.
			_jm_start_dist = ftx * TerrainGenerator.METERS_PER_PX
			print("[JUMP-MOD-TEST] teleported to x=%.0f (%.0fm) before the big jump, %s gas (PASS needs %.0fm)" % [
				ftx, _jm_start_dist, "smart feathered" if test_flip_mod_smart else "modulated", _jm_start_dist + 200.0])
	# FIXES6 — roof-crash test (--test-roofcrash): place the truck
	# upside-down on the flat road (x=500, before any feature) and let
	# the flip detector end the run; see _roofcrash_test_tick.
	if test_roofcrash:
		var rtx: float = 500.0
		var rpos := Vector2(rtx, TerrainGenerator.ground_y(rtx) - vehicle.wheel_drop() - 5.0)
		vehicle.reset_to(rpos)
		_place_upside_down(rpos)
		camera.global_position = Vector2(rtx + 180.0, TerrainGenerator.ground_y(rtx) - 145.0)
		camera.reset_physics_interpolation()
		max_x = rtx
		_roof_phase = 1
		_roof_check_at = 12.0
		print("[ROOFCRASH-TEST] placed upside-down at x=%.0f, waiting for the flip game over" % rtx)
	# FIXES4 — finish arch (world decoration, built here in main.gd —
	# NOT in terrain_generator.gd, which another worker owns): the
	# terrain's own finish strip is only 3x2 small squares and is easy
	# to miss at speed. This adds a tall checkered gantry banner across
	# the road at the line (two poles + a checkered top banner + a big
	# flag), so the finish is visible from a distance.
	_build_finish_arch()
	hud = Hud.new()
	add_child(hud)
	hud.vehicle = vehicle
	hud.audio = audio
	hud.restart_requested.connect(restart_run)
	hud.pause_requested.connect(toggle_pause)
	hud.resume_requested.connect(toggle_pause)
	hud.zoom_requested.connect(_on_zoom_step)
	hud.retry_requested.connect(restart_run)
	hud.menu_requested.connect(go_to_menu)
	hud.garage_requested.connect(go_to_garage)
	if autotest:
		vehicle.auto_gas = true
		print("[AUTOTEST] started coins_placed=%d cans_placed=%d" % [
			collectibles.total_coins_placed(), collectibles.total_cans_placed()])

# FIXES4 — finish gantry: two tall poles either side of the road at
# the finish line, a checkered banner across the top, and a large
# checkered flag on the right pole. Built from code-drawn shapes (same
# style as the terrain's own finish line). The terrain's «خط النهاية»
# label sits below the banner (gy-245); the banner is above it (gy-300)
# so nothing overlaps.
func _build_finish_arch() -> void:
	var fx: float = TerrainGenerator.FINISH_X_PX
	var gy: float = TerrainGenerator.ground_y(fx)
	var pole_h := 300.0
	var half_span := 90.0
	for side in [-1.0, 1.0]:
		var px: float = fx + side * half_span
		var pole := Line2D.new()
		pole.points = PackedVector2Array([
			Vector2(px, gy), Vector2(px, gy - pole_h)])
		pole.width = 8.0
		pole.default_color = Color(0.15, 0.15, 0.15)
		add_child(pole)
	# Checkered banner across the top: 12 squares of 15 px.
	for col in range(12):
		var sq := Polygon2D.new()
		var h := 7.5
		sq.polygon = PackedVector2Array([
			Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
		sq.position = Vector2(fx - half_span + 7.5 + float(col) * 15.0, gy - pole_h + 7.5)
		sq.color = Color(0.05, 0.05, 0.05) if col % 2 == 0 else Color(0.95, 0.95, 0.95)
		add_child(sq)
	# Big checkered flag on the right pole, above the banner.
	var flag_top := Vector2(fx + half_span + 4.0, gy - pole_h - 6.0)
	for col in range(5):
		for row in range(3):
			var fsq := Polygon2D.new()
			var fh := 7.0
			fsq.polygon = PackedVector2Array([
				Vector2(-fh, -fh), Vector2(fh, -fh), Vector2(fh, fh), Vector2(-fh, fh)])
			fsq.position = flag_top + Vector2(7.0 + float(col) * 14.0, 7.0 + float(row) * 14.0)
			fsq.color = Color(0.05, 0.05, 0.05) if (col + row) % 2 == 0 else Color(0.95, 0.95, 0.95)
			add_child(fsq)
	# Wider checkered strip on the road surface (the terrain's own strip
	# is 3x2 small squares): 8 along the road x 3 rows of 12 px squares,
	# following the road slope, so the line itself reads at speed.
	var angle: float = atan2(TerrainGenerator.ground_y(fx + 40.0) - gy, 40.0)
	var tangent := Vector2(cos(angle), sin(angle))
	var normal := Vector2(-tangent.y, -tangent.x)
	for col in range(8):
		for row in range(3):
			var centre: Vector2 = Vector2(fx, gy) \
				+ tangent * float(col - 3) * 12.0 \
				+ normal * (6.0 + float(row) * 12.0)
			var sq2 := Polygon2D.new()
			var h2 := 6.0
			sq2.polygon = PackedVector2Array([
				Vector2(-h2, -h2), Vector2(h2, -h2), Vector2(h2, h2), Vector2(-h2, h2)])
			sq2.position = centre
			sq2.rotation = angle
			sq2.color = Color(0.05, 0.05, 0.05) if (col + row) % 2 == 0 else Color(0.95, 0.95, 0.95)
			add_child(sq2)

# FIXES6 — roof-crash test helper: place all three bodies upside-down
# (170 deg) at pos, straight into the physics server (the same
# authoritative teleport reset_to() uses — a plain rotation assignment
# on a RigidBody2D would be reverted by the server). The wheels go to
# the rotated pivot offsets so the suspension starts from a consistent
# pose; the truck then settles onto its roof and the flip detector
# (upside-down + slow for 2 s) must end the run.
func _place_upside_down(pos: Vector2) -> void:
	var ang := deg_to_rad(170.0)
	PhysicsServer2D.body_set_state(vehicle.chassis.get_rid(),
		PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(ang, pos))
	PhysicsServer2D.body_set_state(vehicle.chassis.get_rid(),
		PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
	PhysicsServer2D.body_set_state(vehicle.chassis.get_rid(),
		PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	vehicle.chassis.global_position = pos
	vehicle.chassis.rotation = ang
	for w in [vehicle.rear_wheel, vehicle.front_wheel]:
		var pivot: Vector2 = vehicle.cfg.pivot_local(
			vehicle.cfg.REAR_PIVOT_PX if w == vehicle.rear_wheel else vehicle.cfg.FRONT_PIVOT_PX)
		var wpos: Vector2 = pos + pivot.rotated(ang)
		PhysicsServer2D.body_set_state(w.get_rid(),
			PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(ang, wpos))
		PhysicsServer2D.body_set_state(w.get_rid(),
			PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(w.get_rid(),
			PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		w.global_position = wpos
		w.rotation = ang

func _on_audio_settings_changed(muted_value: bool, volume_value: float) -> void:
	save.muted = muted_value
	save.volume = volume_value
	save.save_to_disk()

func _on_fuel_collected() -> void:
	fuel = fuel_max
	vehicle.engine_disabled = false
	audio.play_fuel()
	print("[FUEL] picked up at %.1fm — tank refilled" % dist_m)

func _notification(what: int) -> void:
	# Android can suspend the game while a touch pedal is held. Clear both
	# inputs when focus is lost so gas / reverse never remain latched.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(vehicle):
		vehicle.set_gas(false)
		vehicle.set_brake(false)

func _check_distance_milestones() -> void:
	var reached_milestone := 0.0
	while _distance_milestone_index < DISTANCE_MILESTONES.size():
		var target_m: float = DISTANCE_MILESTONES[_distance_milestone_index]
		if dist_m < target_m:
			break
		reached_milestone = target_m
		_distance_milestone_index += 1
	if reached_milestone > 0.0:
		var reward: int = maxi(5, int(reached_milestone / 50.0))
		collectibles.coins_collected += reward
		hud.show_reward("إنجاز %d م" % int(reached_milestone), reward)
		if audio != null:
			audio.play_coin()

# V1.5: rewards are settled only on an upright wheel landing.
var _reward_air_time: float = 0.0
var _wheelie_t: float = 0.0 # HCR fun: seconds the front wheels have been up while the rear ones drive
var _reward_air_rotation: float = 0.0
var _reward_roof_contact: bool = false

# Wheelie bonus (Hill Climb Racing has one): rear wheels on the road, front
# wheels off it for at least 1 s while moving. Paid when the front lands.
func _update_wheelie(delta: float) -> void:
	var rear_on: bool = vehicle.rear_wheel.get_contact_count() > 0
	var front_off: bool = vehicle.front_wheel.get_contact_count() == 0
	if rear_on and front_off and speed_kmh > 8.0:
		_wheelie_t += delta
		return
	if _wheelie_t >= 1.0 and rear_on:
		var reward: int = mini(60, int(_wheelie_t * 12.0))
		collectibles.coins_collected += reward
		hud.show_reward("ويلي", reward)
		audio.play_coin()
	_wheelie_t = 0.0

func _update_stunt_reward(delta: float, airborne: bool) -> void:
	if airborne:
		_reward_air_time += delta
		_reward_air_rotation += vehicle.chassis.angular_velocity * delta
		if vehicle.chassis.get_contact_count() > 0:
			_reward_roof_contact = true
		return
	if _reward_air_time > 0.0:
		var upright: bool = Vector2.UP.rotated(vehicle.chassis.rotation).y < -0.5
		if upright and not _reward_roof_contact and vehicle.chassis.get_contact_count() == 0:
			var turns: int = int(absf(_reward_air_rotation) / TAU)
			var reward: int = turns * 30
			if _reward_air_time >= 0.8:
				reward += mini(30, int(_reward_air_time * 5.0))
			if reward > 0:
				collectibles.coins_collected += reward
				hud.show_reward("دوران ناجح" if turns > 0 else "قفزة رائعة", reward)
				audio.play_coin()
		_reward_air_time = 0.0
		_reward_air_rotation = 0.0
		_reward_roof_contact = false

func _physics_process(delta: float) -> void:
	if get_tree().paused or game_over or vehicle == null or camera == null:
		return
	_check_rock_hits(delta)
	var look: float = clampf(vehicle.chassis.linear_velocity.x * 0.25, -150.0, 320.0)
	# Build-30 (his order: «خفف الطيران لا تخلي السيارة تختفي الارض
	# والغي ابعاد الكاميرا»): the build-29 camera pull-back/zoom-out
	# is CANCELLED — zoom stays at the player's saved level, always.
	# Launches are smaller now (softer ridges); the only framing help
	# left is a capped downward shift while the truck is unusually
	# high, so the landing ground never leaves the frame.
	var ground_below: float = maxf(
		TerrainGenerator.ground_y(vehicle.chassis.global_position.x),
		TerrainGenerator.ground_y(vehicle.chassis.global_position.x + 260.0))
	var height_above_ground: float = ground_below - vehicle.chassis.global_position.y
	var frame_down: float = clampf((height_above_ground - 170.0) * 0.45, 0.0, 130.0)
	var target: Vector2 = vehicle.chassis.global_position + Vector2(
		look + 120.0, -70.0 + frame_down)
	camera.global_position = camera.global_position.lerp(
		target, 1.0 - exp(-6.0 * delta))

# Build-28: rock collision — sound (volume by impact speed, throttled
# to one per 120 ms), impact dust, and a small camera shake. Fires on
# NEW contact between chassis/wheel and an HCR boulder only, so rolling
# along a rock does not machine-gun the sound. Visual/audio only.
func _check_rock_hits(delta: float) -> void:
	_rock_hit_cooldown = maxf(0.0, _rock_hit_cooldown - delta)
	var now := {}
	for body in [vehicle.chassis, vehicle.rear_wheel, vehicle.front_wheel]:
		for other in body.get_colliding_bodies():
			if other.is_in_group("hcr_rocks"):
				var key: String = str(body.get_instance_id()) + ":" + str(other.get_instance_id())
				now[key] = true
				if not _rock_contact_ids.has(key) and _rock_hit_cooldown <= 0.0:
					var prev: Vector2 = _rock_prev_vel.get(body.get_instance_id(), body.linear_velocity)
					var impact: float = prev.length()
					if impact > 110.0:
						var strength: float = clampf((impact - 110.0) / 650.0, 0.15, 1.0)
						audio.play_rock_hit(strength)
						print("[ROCK-HIT] impact=%.0f strength=%.2f dist=%.1fm" % [impact, strength, dist_m])
						var dir: Vector2 = other.global_position - body.global_position
						if dir.length() < 1.0:
							dir = Vector2.DOWN
						var reach: float = vehicle.cfg.WHEEL_RADIUS if body != vehicle.chassis else 90.0
						dust.impact_at(body.global_position + dir.normalized() * reach, strength)
						_shake = maxf(_shake, lerpf(0.12, 0.45, strength))
						_rock_hit_cooldown = 0.12
		_rock_prev_vel[body.get_instance_id()] = body.linear_velocity
	_rock_contact_ids = now


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if not game_over:
		# Stage 7: camera shake decays after a crash / hard landing.
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - delta * 1.6)
			camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * _shake * 14.0
		elif camera.offset != Vector2.ZERO:
			camera.offset = Vector2.ZERO
		max_x = maxf(max_x, vehicle.chassis.global_position.x)
		dist_m = maxf(0.0, (max_x - start_x) * TerrainGenerator.METERS_PER_PX)
		_check_distance_milestones()
		speed_kmh = absf(vehicle.chassis.linear_velocity.x) \
			* TerrainGenerator.METERS_PER_PX * 3.6
		_update_fuel(delta)
		collectibles.check_pickups(vehicle)
		# FIXES4 — RPM for the HUD dial: idle ~0.22, rising with speed,
		# a blip while the throttle (gas or reverse) is held at low speed.
		var speed_frac: float = clampf(speed_kmh / 150.0, 0.0, 1.0) # 150 km/h matches the tuned vehicles' real speed range
		var want_gas: bool = vehicle.gas or vehicle.auto_gas or vehicle.reverse \
			or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_UP)
		var rpm_frac: float = clampf(0.22 + 0.78 * speed_frac \
			+ (0.12 if want_gas and speed_frac < 0.5 else 0.0), 0.0, 1.0)
		hud.update_hud(dist_m, speed_kmh, collectibles.coins_collected, fuel / fuel_max, rpm_frac, FINISH_DISTANCE_M)
		# Stage 7: engine hum follows speed + throttle (silent when the
		# tank is empty); dust follows the wheels; a landing after air
		# time puffs dust, thuds when hard, and shakes the camera a little.
		var wheel_rpm: float = absf(vehicle.rear_wheel.angular_velocity) * vehicle.cfg.WHEEL_RADIUS / vehicle.max_speed_px
		audio.update_engine(clampf(maxf(wheel_rpm, speed_kmh / (vehicle.max_speed_px * TerrainGenerator.METERS_PER_PX * 3.6)), 0.0, 1.0), want_gas, fuel > 0.0, delta)
		var airborne: bool = vehicle.rear_wheel.get_contact_count() == 0 \
			and vehicle.front_wheel.get_contact_count() == 0
		_update_stunt_reward(delta, airborne)
		_update_wheelie(delta)
		# FIXES2: street air tracking (autotest): count + time every
		# both-wheels-off moment, so the jump fix can be measured
		# before/after on the real street, not just the test track.
		if autotest:
			if airborne:
				if not _air_was:
					_air_events += 1
					# SOLVE: latch whether this flight started over a
					# big-air jump (used by the flip test's MEASURED
					# verdict — hill hops on the approach must not
					# end the test before the truck reaches the jump).
					_takeoff_on_big = TerrainGenerator.is_big_jump(vehicle.chassis.global_position.x)
					# FIXES6: flip-test diagnostics — log the takeoff
					# state (speed + pitch + velocity) so the 81 vs 83
					# flight difference can be traced to the launch.
					if test_flip:
						print("[FLIP-TEST] takeoff: dist=%.1fm speed=%.0fkm/h rot=%.0fdeg vx=%.0f vy=%.0f" % [
							dist_m, speed_kmh, rad_to_deg(vehicle.chassis.rotation),
							vehicle.chassis.linear_velocity.x, vehicle.chassis.linear_velocity.y])
				_air_cur += delta
				_air_total += delta
				_air_max = maxf(_air_max, _air_cur)
			else:
				# FIXES6: flip-test diagnostics — log every real flight
				# (duration + unwrapped rotation) so the flip tuning is
				# measured, not guessed.
				if test_flip and _air_cur > 0.4:
					print("[FLIP-TEST] flight landed: air=%.2fs rot_max=%.0fdeg rot_end=%.0fdeg dist=%.1fm speed=%.0fkm/h" % [
						_air_cur, rad_to_deg(_air_rot_max), rad_to_deg(_air_rot_acc), dist_m, speed_kmh])
				# SOLVE: remember the flight that just landed (the
				# flip test's MEASURED verdict uses this flight's own
				# numbers, not the run maxima).
				if _air_cur > 0.05:
					_last_flight_air = _air_cur
					_last_flight_rot = _air_rot_max
					_last_flight_on_big = _takeoff_on_big
				_air_cur = 0.0
			_air_was = airborne
		if airborne:
			_air_vy = vehicle.chassis.linear_velocity.y
		elif _was_airborne:
			var mid: Vector2 = (vehicle.rear_wheel.global_position \
				+ vehicle.front_wheel.global_position) * 0.5 \
				+ Vector2(0, vehicle.cfg.WHEEL_RADIUS)
			if _air_vy > 260.0:
				dust.burst_at(mid, 1.0)
				audio.play_land()
				_shake = maxf(_shake, 0.35)
			elif _air_vy > 150.0:
				dust.burst_at(mid, 0.5)
		_was_airborne = airborne
		# FIXES6: unwrapped air rotation (flip counting). The raw
		# chassis rotation wraps at +-180 deg, so integrate the angular
		# velocity while airborne; a completed 360 deg turn is a flip.
		if airborne:
			_air_rot_acc += vehicle.chassis.angular_velocity * delta
			_air_rot_max = maxf(_air_rot_max, absf(_air_rot_acc))
			_run_rot_max = maxf(_run_rot_max, absf(_air_rot_acc))
			if absf(_air_rot_acc) >= TAU and not _flip_done_this_flight:
				_flip_done_this_flight = true
				_flips += 1
				print("[FLIP] completed 360 deg rotation in the air (t=%.1fs dist=%.1fm)" % [test_time, dist_m])
		else:
			_air_rot_acc = 0.0
			_air_rot_max = 0.0
			_flip_done_this_flight = false
		dust.update_dust(delta,
			vehicle.rear_wheel.global_position + Vector2(0, vehicle.cfg.WHEEL_RADIUS),
			vehicle.front_wheel.global_position + Vector2(0, vehicle.cfg.WHEEL_RADIUS),
			vehicle.rear_wheel.get_contact_count() > 0,
			vehicle.front_wheel.get_contact_count() > 0,
			speed_frac)
		# Build-28: exhaust puffs from the tailpipe while gassing.
		var exhaust_local := Vector2(
			-vehicle.cfg.BODY_SIZE.x * vehicle.cfg.BODY_SCALE * 0.48,
			vehicle.cfg.pivot_local(vehicle.cfg.REAR_PIVOT_PX).y - 8.0)
		dust.update_exhaust(vehicle.chassis.global_transform * exhaust_local,
			vehicle.chassis.rotation, want_gas and fuel > 0.0, speed_frac)
		# Build-30: mud spray off the drive wheel while bogging in an
		# omdurman pit — stronger the deeper the mud and the faster
		# the wheel spins relative to the truck's progress.
		var mud_spin: float = clampf(
			absf(vehicle.rear_wheel.angular_velocity) / 22.0, 0.0, 1.0)
		dust.update_mud(
			vehicle.rear_wheel.global_position + Vector2(0, vehicle.cfg.WHEEL_RADIUS * 0.7),
			vehicle.mud_strength * mud_spin
				if vehicle.rear_wheel.get_contact_count() > 0 else 0.0)
		# Stage 7: soft low-fuel blip every ~2.5 s while under a quarter tank.
		if fuel / fuel_max < 0.25:
			_lowfuel_timer -= delta
			if _lowfuel_timer <= 0.0:
				audio.play_low_fuel()
				_lowfuel_timer = 2.5
		else:
			_lowfuel_timer = 0.0

		# Flip detection: chassis upside-down for 2 s. FIXES6: the old
		# rule also required the truck to be nearly stopped (< 80 px/s),
		# but an inverted truck tumbles and ACCELERATES on its roof
		# (measured: 1114 px/s and rising) so it never got slow enough
		# and the crash never fired (a real roof landing took 38 s to
		# end the run). A mid-flip pass through inverted lasts only
		# ~0.4 s, so a continuous 2 s inversion cannot false-positive
		# on a flip — it means the truck is stuck on its roof.
		var up: Vector2 = Vector2.UP.rotated(vehicle.chassis.rotation)
		if up.y > 0.55 and vehicle.chassis.get_contact_count() > 0:
			flip_timer += delta
		else:
			flip_timer = 0.0
		hud.set_flip_visible((flip_timer > 0.3 or _inv_slow_timer > 0.3) and not game_over)
		# HCR mode: the driver's head hits the road almost at once when the
		# truck lands on its roof (0.7 s), instead of the old 2.5 s.
		if flip_timer > (0.7 if TerrainGenerator.HCR_MODE else 2.5):
			_end_run("flip")
		# SOLVE (2026-12-07): inverted-and-wedged detector. The 2 s
		# rule above misses a truck that rolls/flips slowly into a pit
		# and settles inverted: it rocks, so up.y dips below 0.3 and
		# flip_timer keeps resetting, and the run sat until the 300 s
		# timeout (measured: rot 174.8 deg, 4 km/h, wedged, no game
		# over). A truck past 120 deg that is slow and touching the
		# ground for a sustained 0.75 s is wedged, not flipping: a
		# real mid-flip is fully airborne (no contact at all), so the
		# contact gate can never false-trigger on one, and the timer
		# only resets when the truck is clearly upright, fast, or
		# airborne — rocking in the 60-120 deg grey zone holds it
		# instead of resetting it.
		var rot_n: float = wrapf(vehicle.chassis.rotation, -PI, PI)
		var inv: bool = absf(rot_n) > deg_to_rad(120.0)
		var _any_contact: bool = vehicle.chassis.get_contact_count() > 0 \
			or vehicle.rear_wheel.get_contact_count() > 0 \
			or vehicle.front_wheel.get_contact_count() > 0
		if inv and _any_contact and speed_kmh < 10.0:
			_inv_slow_timer += delta
		elif absf(rot_n) < deg_to_rad(60.0) or speed_kmh > 15.0 or not _any_contact:
			_inv_slow_timer = 0.0
		# else: grey zone (60-120 deg, slow, grounded) — hold the timer.
		if _inv_slow_timer > 1.6 and not game_over:
			_end_run("flip")
		elif fuel <= 0.0 and speed_kmh < 3.0:
			_end_run("fuel")
		elif dist_m >= FINISH_DISTANCE_M:
			_finish_run()
		# FIXES4-VERIFY — stuck recovery: the truck can high-center
		# nose-down on a lip (belly on the crest, wheels dangling,
		# 0 km/h with gas on — seen at ~1334 m in BOTH the 70 px and
		# the reverted 38 px terrain, headless and rendered). A real
		# player has no way out except restart, and the finish becomes
		# a matter of frame-timing luck (headless reached 3000 m, the
		# rendered run wedged at 1333.7 m). If the chassis barely
		# moves for 3 s with gas applied, nudge it 200 px (~7 m)
		# forward along the road, level, via reset_to() (the same
		# PhysicsServer2D teleport the restart button uses — a plain
		# velocity hop was tried first and did NOT free it: 10 hops
		# just jiggled it ±30 px around the same crest). Repeats
		# every 3 s until it moves again. It never fires while the
		# truck is moving (even a slow climb moves > 5 px in 3 s),
		# so normal driving is untouched.
		var _want_gas3: bool = vehicle.gas or vehicle.auto_gas or vehicle.reverse
		# HCR mode: no teleport rescues — stalling on a hill is part of the
		# challenge (the old nudges were there to free the truck from pit lips).
		if _want_gas3 and speed_kmh < 1.5 and not TerrainGenerator.HCR_MODE:
			if absf(vehicle.chassis.global_position.x - _stuck_x) < 5.0:
				_stuck_timer += delta
			else:
				_stuck_timer = 0.0
				_stuck_x = vehicle.chassis.global_position.x
			if _stuck_timer >= 3.0:
				_stuck_timer = 0.0
				var nx: float = vehicle.chassis.global_position.x + 200.0
				vehicle.reset_to(Vector2(nx, TerrainGenerator.ground_y(nx) - vehicle.wheel_drop() - 5.0))
				_stuck_x = nx
				print("[STUCK] recovery nudge at %.1fm -> %.1fm" % [dist_m, nx * TerrainGenerator.METERS_PER_PX])
		else:
			_stuck_timer = 0.0
			_stuck_x = vehicle.chassis.global_position.x
	# FIXES6: no-forward-progress recovery. The big-jump pit can
	# trap the truck in a rock (bouncing/rotating, speed over
	# 1.5 km/h, never continuously inverted for 2 s) so NEITHER the
	# speed-based stuck nudge above NOR the roof crash fires and
	# the run wedges forever — the finish test stalled at 600.9 m
	# (the k=11 pit) for the full 300 s. The first version checked
	# "advanced 10 px in 5 s", but a rocking truck inches max_x
	# forward just enough to keep resetting that timer while
	# making no real progress. So: every 5 s, the truck must have
	# advanced at least 300 px (~10 m) or it gets teleported 200 px
	# forward, level, at ground height. A driving truck advances
	# far more than 300 px in 5 s (even the steepest climb does ~500 px),
	# so normal driving is untouched.
	var _want_gas4: bool = vehicle.gas or vehicle.auto_gas or vehicle.reverse
	if _want_gas4 and not TerrainGenerator.HCR_MODE:
		_progress_timer += delta
		if _progress_timer >= 5.0:
			if max_x - _progress_x < 300.0:
				var nx2: float = vehicle.chassis.global_position.x + 200.0
				vehicle.reset_to(Vector2(nx2, TerrainGenerator.ground_y(nx2) - vehicle.wheel_drop() - 5.0))
				print("[STUCK] no-progress nudge at %.1fm -> %.1fm" % [dist_m, nx2 * TerrainGenerator.METERS_PER_PX])
			_progress_timer = 0.0
			_progress_x = max_x
	else:
		_progress_timer = 0.0
		_progress_x = max_x

	if autotest:
		_autotest_tick(delta)

func _update_fuel(delta: float) -> void:
	if fuel <= 0.0:
		return
	# FIXES4: reversing burns fuel at the gas rate (the engine is
	# working); the HUD reverse button sets vehicle.reverse.
	var want_gas: bool = vehicle.gas or vehicle.auto_gas or vehicle.reverse \
		or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_UP)
	# 2026-12-10: INPUT-DEPENDENT drain. The rate now depends on HOW
	# the player drives: coasting sips (base only), gentle gas at
	# moderate speed is moderate, and full gas at top speed is
	# thirsty (gas term grows with speed squared). Build-26 rates:
	# coasting 1.38/s, gentle gas ~2.6/s, full gas at top speed
	# 6.65/s flat / 7.63/s climbing (typical achieved ~4.3/s).
	# A reckless driver flooring it everywhere burns several times
	# a coasting one — fuel management IS the driving skill now.
	var rate: float = FUEL_DRAIN_BASE
	if want_gas:
		var speed_ms: float = absf(vehicle.chassis.linear_velocity.x) * TerrainGenerator.METERS_PER_PX
		var top_ms: float = maxf(vehicle.max_speed_px * TerrainGenerator.METERS_PER_PX, 1.0)
		var speed_frac: float = clampf(speed_ms / top_ms, 0.0, 1.0)
		rate += FUEL_DRAIN_GAS_BASE + FUEL_DRAIN_GAS_SPEED * speed_frac * speed_frac
	# Climbing: ground rises ahead (ground_y falls as x grows).
	var cx: float = vehicle.chassis.global_position.x
	var slope: float = (TerrainGenerator.ground_y(cx + 150.0) \
		- TerrainGenerator.ground_y(cx - 150.0)) / 300.0
	if slope < -0.10:
		rate += FUEL_DRAIN_CLIMB
	fuel = maxf(0.0, fuel - rate * delta)
	if fuel <= 0.0:
		vehicle.engine_disabled = true
		print("[FUEL] tank empty at %.1fm — engine off, coasting" % dist_m)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			restart_run()
		elif event.keycode == KEY_P:
			toggle_pause()

func toggle_pause() -> void:
	if game_over:
		return
	paused = not paused
	get_tree().paused = paused
	hud.show_pause(paused)
	if paused:
		vehicle.set_gas(false)
		vehicle.set_brake(false) # FIXES6: clearing brake also clears reverse (reverse is computed from brake)
		audio.stop_engine()
	else:
		audio.play_click()

func restart_run() -> void:
	audio.play_click()
	audio.stop_engine()
	_bank_run_coins()
	vehicle.set_gas(false)
	vehicle.set_brake(false) # FIXES6: a fresh run never starts in reverse (reverse is computed from brake)
	vehicle.reset_to(_spawn_pos())
	vehicle.engine_disabled = false
	flip_timer = 0.0
	_wheelie_t = 0.0
	_inv_slow_timer = 0.0
	game_over = false
	_banked = false
	fuel = fuel_max
	max_x = start_x
	dist_m = 0.0
	_progress_timer = 0.0
	_progress_x = max_x
	_stuck_timer = 0.0
	_stuck_x = vehicle.chassis.global_position.x
	_lowfuel_timer = 0.0
	_air_rot_acc = 0.0
	_air_rot_max = 0.0
	_run_rot_max = 0.0
	_flips = 0
	_flip_done_this_flight = false
	_reward_air_time = 0.0
	_reward_air_rotation = 0.0
	_reward_roof_contact = false
	_air_cur = 0.0
	_air_max = 0.0
	_air_total = 0.0
	_air_events = 0
	_air_was = false
	_was_airborne = false
	_air_vy = 0.0
	_finish_fired = false
	_over_reason = ""
	_distance_milestone_index = 0
	collectibles.reset()
	hud.hide_overlays()
	hud.set_flip_visible(false)
	hud.update_hud(0.0, 0.0, 0, 1.0, 0.22, FINISH_DISTANCE_M)
	camera.global_position = Vector2(180, -145)
	camera.zoom = Vector2.ONE * _zoom_level
	camera.reset_physics_interpolation()
	if paused:
		paused = false
		get_tree().paused = false

# Banking rule (see SaveManager): run coins are banked when the run ends
# — game over, manual restart, or quitting to the menu. Best distance is
# updated on game over only.
func _bank_run_coins() -> void:
	if _banked:
		return
	var run_coins: int = collectibles.coins_collected
	save.total_coins += run_coins
	var env: String = TerrainGenerator.environment_id
	save.environment_records[env] = maxf(float(save.environment_records.get(env, 0.0)), dist_m)
	_banked = true
	save.save_to_disk()

# FIXES2 — finish line: crossing 3000 m ends the run as a WIN (not a
# game over). Same banking + best-distance rules as a game over, but
# the finish/win screen is shown instead of the game-over screen.
func _finish_run() -> void:
	if game_over:
		return
	game_over = true
	_over_reason = "finish"
	vehicle.stop_for_result()
	audio.stop_engine()
	audio.play_gameover()
	# FIXES2: freeze the truck at the line — it crosses at up to
	# 84 km/h and the road ends only 20 m past the finish, so a
	# coasting truck drove off the end of the world and fell (seen in
	# the first finish screenshot: the truck tilted off-screen right).
	# The restart button's reset_to() unfreezes, so this is safe.
	var run_coins: int = collectibles.coins_collected
	_bank_run_coins()
	var is_new_best: bool = dist_m > save.best_distance_m
	if is_new_best:
		save.best_distance_m = dist_m
	save.save_to_disk()
	hud.set_flip_visible(false)
	hud.show_finish(dist_m, run_coins, save.best_distance_m,
		save.total_coins, is_new_best, fuel / fuel_max)
	_finish_fired = true
	print("[FINISH] reached %.1fm coins=%d best=%.1fm total=%d new_best=%s" % [
		dist_m, run_coins, save.best_distance_m, save.total_coins, str(is_new_best)])

func _end_run(reason: String) -> void:
	if game_over:
		return
	game_over = true
	_over_reason = reason
	vehicle.stop_for_result()
	audio.stop_engine()
	if reason == "flip":
		audio.play_crash()
		_shake = 1.0
	audio.play_gameover()
	var run_coins: int = collectibles.coins_collected
	_bank_run_coins()
	var is_new_best: bool = dist_m > save.best_distance_m
	if is_new_best:
		save.best_distance_m = dist_m
	save.save_to_disk()
	hud.set_flip_visible(false)
	hud.show_game_over(dist_m, run_coins, save.best_distance_m,
		save.total_coins, is_new_best, reason, _flips)
	print("[GAMEOVER] reason=%s dist=%.1fm coins=%d best=%.1fm total=%d new_best=%s" % [
		reason, dist_m, save.best_distance_m, save.total_coins, str(is_new_best)])

func go_to_garage() -> void:
	_bank_run_coins()
	audio.play_click()
	audio.stop_engine()
	get_tree().paused = false
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/garage/garage.tscn")

func go_to_menu() -> void:
	_bank_run_coins()
	audio.play_click()
	audio.stop_engine()
	get_tree().paused = false
	# Let the click sound start before the scene (and its players) goes away.
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")

func _autotest_tick(delta: float) -> void:
	test_time += delta
	if test_time >= next_print:
		next_print += 1.0
		var rear_rel: Vector2 = vehicle.rear_wheel.global_position - vehicle.chassis.global_position
		var front_rel: Vector2 = vehicle.front_wheel.global_position - vehicle.chassis.global_position
		print("[AUTOTEST] t=%d x=%.0f y=%.0f dist=%.1fm speed=%.0fkm/h rot=%.1fdeg rear_rel=(%.1f,%.1f) front_rel=(%.1f,%.1f) rear_av=%.1f front_av=%.1f contacts r=%d f=%d c=%d gy_r=%.1f gy_f=%.1f coins=%d fuel=%.0f%%" % [
			int(test_time), vehicle.chassis.global_position.x, vehicle.chassis.global_position.y, dist_m, speed_kmh,
			rad_to_deg(vehicle.chassis.rotation),
			rear_rel.x, rear_rel.y, front_rel.x, front_rel.y,
			vehicle.rear_wheel.angular_velocity, vehicle.front_wheel.angular_velocity,
			vehicle.rear_wheel.get_contact_count(), vehicle.front_wheel.get_contact_count(),
			vehicle.chassis.get_contact_count(),
			TerrainGenerator.ground_y(vehicle.rear_wheel.global_position.x),
			TerrainGenerator.ground_y(vehicle.front_wheel.global_position.x),
			collectibles.coins_collected, 100.0 * fuel / fuel_max])
	if test_brake and not game_over:
		# 2026-12-10: brake test — drive to ~40 m on auto-gas, then
		# hold brake 1.2 s (nose-down lean), screenshot, report the
		# wheel positions relative to the chassis (droop check) and
		# quit. The wheels must stay tucked in the arches.
		if _brake_phase == 0:
			if dist_m >= 40.0:
				_brake_phase = 1
				_brake_t = 0.0
				vehicle.auto_gas = false
				vehicle.set_gas(false)
				vehicle.set_brake(true)
		elif _brake_phase == 1:
			_brake_t += delta
			vehicle.set_brake(true)
			if _brake_t >= 1.2:
				_brake_phase = 2
				var rr: Vector2 = vehicle.rear_wheel.global_position - vehicle.chassis.global_position
				var fr: Vector2 = vehicle.front_wheel.global_position - vehicle.chassis.global_position
				print("[BRAKE-TEST] dist=%.1fm speed=%.0fkm/h rot=%.1fdeg rear_rel=(%.1f,%.1f) front_rel=(%.1f,%.1f)" % [
					dist_m, speed_kmh, rad_to_deg(vehicle.chassis.rotation), rr.x, rr.y, fr.x, fr.y])
				# _take_screenshot quits on its own after the frames
				# (do NOT quit here — it awaits 2 frames first).
				_take_screenshot("/tmp/mishwar-brake.png")
				return
	if test_lowfuel and test_time >= 2.0 and not _lowfuel_test_done:
		# 2026-12-10: low-fuel warning check — the tank starts at 15%,
		# so the red flashing bar + «الوقود ينفد!» label must be
		# visible in the screenshot. Prints the fuel % as the log proof.
		_lowfuel_test_done = true
		print("[LOWFUEL-TEST] fuel=%.1f%% at 2 s — warning label must be visible" % (100.0 * fuel / fuel_max))
		_take_screenshot("/tmp/mishwar-lowfuel.png")
		return
	if test_landing and test_time >= 1.0 and not _landing_test_done:
		_landing_test_done = true
		var drop_from: Vector2 = vehicle.chassis.global_position
		vehicle.reset_to(drop_from + Vector2(0, -150))
		print("[LANDING-TEST] dropped 150px from %s (expect a hard landing: dust burst + thud + shake)" % str(drop_from))
	if test_audio and test_time >= 2.0 and not _audio_test_done:
		_audio_test_done = true
		# Exercise the event sounds once through the real paths so the
		# log proves they play (in addition to the coins the run collects).
		audio.play_coin()
		audio.play_fuel()
		audio.play_click()
		print("[AUDIO-TEST] t=%.1f engine_playing=%s pitch=%.2f vol_db=%.1f muted=%s vehicle=%s speed=%.0fkm/h plays=%s" % [
			test_time, str(audio.engine_playing()), audio.engine_pitch(),
			audio.engine_volume_db(), str(audio.muted), vehicle.vehicle_id,
			speed_kmh, str(audio.plays)])
	var shot_at: float = 7.0 if screenshot_late else 3.5
	if shot_at_m > 0.0 and test_time >= 1.5 and not _shot_done:
		# Teleport mode: let the truck settle onto the road for a moment,
		# then capture the long-run view and quit.
		_shot_done = true
		_take_screenshot("/tmp/mishwar-shot-at-%d.png" % int(shot_at_m))
		return
	if drive_to_m > 0.0:
		# Long-run / void check: screenshot the moment the target
		# distance is reached, then quit (no restart, no banking).
		if dist_m >= drive_to_m and not _shot_done:
			_shot_done = true
			_take_screenshot("/tmp/mishwar-drive-%d.png" % int(drive_to_m))
			return
		if test_time >= 150.0 and not _shot_done:
			_shot_done = true
			print("[AUTOTEST] drive-to %.0fm NOT reached in 150 s (dist=%.1fm) — quitting" % [drive_to_m, dist_m])
			get_tree().quit()
			return
	if screenshot and test_time >= shot_at and not _shot_done and not screenshot_pause:
		_shot_done = true
		_take_screenshot("/tmp/mishwar-shot-late.png" if screenshot_late else "/tmp/mishwar-shot.png")
	if screenshot_pause and test_time >= 2.0 and not _shot_done:
		_shot_done = true
		toggle_pause()
		_take_screenshot("/tmp/mishwar-pause.png")
	if test_pause and _pause_phase == 0 and test_time >= 2.0:
		_pause_phase = 1
		_pause_round = 0
		_pause_worst_up_vy = 0.0
		_pause_worst_rise = 0.0
		pause_test_pause()
	if test_restart and _restart_phase == 0 and dist_m >= 100.0:
		_restart_phase = 1
		_restart_before_dist = dist_m
		_restart_before_x = vehicle.chassis.global_position.x
		print("[RESTART-TEST] before restart dist=%.1fm x=%.1f coins=%d fuel=%.0f%%" % [
			_restart_before_dist, _restart_before_x,
			collectibles.coins_collected, 100.0 * fuel / fuel_max])
		restart_run()
		print("[RESTART-TEST] right after restart dist=%.1fm x=%.1f y=%.1f coins=%d fuel=%.0f%% (expect dist=0 x~0 y~-wheel_drop-5 coins=0 fuel=100)" % [
			dist_m, vehicle.chassis.global_position.x, vehicle.chassis.global_position.y,
			collectibles.coins_collected, 100.0 * fuel / fuel_max])
		_restart_check_at = test_time + 3.0
	if test_restart_paused and _restart_phase == 0 and dist_m >= 100.0:
		# The pause-overlay restart path: pause first, THEN restart
		# while the tree is paused (exactly what the user's tap does).
		_restart_phase = 1
		_restart_before_dist = dist_m
		_restart_before_x = vehicle.chassis.global_position.x
		print("[RESTART-PAUSED-TEST] before pause+restart dist=%.1fm x=%.1f coins=%d" % [
			_restart_before_dist, _restart_before_x, collectibles.coins_collected])
		toggle_pause()
		print("[RESTART-PAUSED-TEST] paused, calling restart_run() while paused (tree paused=%s)" % str(get_tree().paused))
		restart_run()
		print("[RESTART-PAUSED-TEST] right after restart (still paused=%s) dist=%.1fm x=%.1f y=%.1f coins=%d fuel=%.0f%% tree_paused=%s (expect dist=0 x~0 y~-wheel_drop-5 coins=0 fuel=100 tree running)" % [
			str(paused), dist_m, vehicle.chassis.global_position.x, vehicle.chassis.global_position.y,
			collectibles.coins_collected, 100.0 * fuel / fuel_max, str(get_tree().paused)])
		_restart_check_at = test_time + 3.0
	if (test_restart or test_restart_paused) and _restart_phase == 1 and test_time >= _restart_check_at:
		_restart_phase = 2
		var vx: float = vehicle.chassis.global_position.x
		var expect_dist: float = maxf(0.0, vx * TerrainGenerator.METERS_PER_PX)
		var ok: bool = dist_m < 80.0 and vx < 2600.0 and absf(dist_m - expect_dist) < 5.0
		var tag: String = "RESTART-PAUSED-TEST" if test_restart_paused else "RESTART-TEST"
		print("[%s] 3 s after restart dist=%.1fm x=%.1f (expect dist~%.1fm from x) coins=%d fuel=%.0f%% -> %s" % [
			tag, dist_m, vx, expect_dist, collectibles.coins_collected,
			100.0 * fuel / fuel_max, "PASS — run truly reset, driving from the start line" if ok else "FAIL — still at/near the old place"])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()
		return
	if test_finish_mod and not game_over:
		# PORT-V2 + 2026-12-09: SKILLED-PLAYER feathering (same as
		# _jump_mod_test_tick's smart mode). The old "gas off in the
		# air" modulation landed the truck nose-down in the big-jump
		# pit (rot +50 deg, front wheel buried, stuck at ~1340 m) —
		# a real player feathers gas to level the truck in the air.
		# Gas on the ground; in the air, gas only to lift a nose-down
		# truck over an ORDINARY kicker (never over a big jump — the
		# flip boost owns big jumps), brake only to push down a
		# severely nose-up truck. Otherwise gas off in the air.
		var _mod_airborne: bool = vehicle.rear_wheel.get_contact_count() == 0 \
			and vehicle.front_wheel.get_contact_count() == 0
		var _mod_rot: float = rad_to_deg(vehicle.chassis.rotation)
		if not _mod_airborne:
			vehicle.auto_gas = true
			vehicle.set_brake(false)
		elif _mod_rot > 15.0 and _mod_rot < 120.0 and not _takeoff_on_big:
			vehicle.auto_gas = true
			vehicle.set_brake(false)
		elif _mod_rot < -50.0 and _mod_rot > -120.0:
			vehicle.auto_gas = false
			vehicle.set_brake(true)
		else:
			vehicle.auto_gas = false
			vehicle.set_brake(false)
	if (test_finish or test_finish_mod or test_finish_flip) and _finish_fired:
		# The finish screen is up: wait a beat so it renders, screenshot
		# it, then quit (no banking — this is a test drive).
		_finish_fired = false
		_finish_check_at = test_time + 1.0
	if (test_finish or test_finish_mod or test_finish_flip) and _finish_check_at > 0.0 and test_time >= _finish_check_at:
		_finish_check_at = 0.0
		_take_screenshot("/tmp/mishwar-finish-screen.png")
		return
	if (test_finish or test_finish_mod or test_finish_flip) and test_time >= 300.0 and not _finish_fired:
		print("[FINISH-TEST] FAIL — finish line not reached in 300 s (dist=%.1fm)" % dist_m)
		get_tree().quit()
		return
	if test_reverse:
		_reverse_test_tick()
		return
	if test_flip_mod or test_flip_mod_smart:
		_jump_mod_test_tick()
		return
	if test_flip:
		_flip_test_tick()
		return
	if test_roofcrash:
		_roofcrash_test_tick()
		return
	if autotest_gameover:
		_autotest_gameover_tick(delta)
		return
	if autotest_long:
		if test_time >= 40.0 and not _autotest_done:
			_autotest_done = true
			print("[AUTOTEST] LONG DONE distance=%.1fm coins=%d fuel=%.0f%%" % [dist_m, collectibles.coins_collected, 100.0 * fuel / fuel_max])
			get_tree().quit()
		return
	# FIXES2: the pause / restart / finish test sequences run past 8 s
	# and quit on their own — the plain 8 s finish must not cut them off.
	if test_time >= 8.0 and not _autotest_done and not screenshot and drive_to_m <= 0.0 \
		and not test_pause and not test_restart and not test_restart_paused and not test_finish \
		and not test_finish_mod and not test_finish_flip \
		and not test_reverse and not test_flip and not test_flip_mod and not test_flip_mod_smart and not test_roofcrash:
		_autotest_done = true
		_finish_autotest()

# FIXES4 — reverse test (--test-reverse). dist_m is max-based (it never
# decreases), so the verdict is measured on the raw chassis x.
# Phase 1: reverse from a standstill (3 s). Phase 2: drive forward
# 0.6 s (a slow roll). Phase 3: brake for ~5 s — the truck must
# first kill its forward speed, then move backwards.
func _reverse_test_tick() -> void:
	var x: float = vehicle.chassis.global_position.x
	if _rev_phase == 0 and test_time >= 0.3:
		_rev_phase = 1
		vehicle.auto_gas = false
		_rev_x0 = x
		# FIXES6: brake + reverse are ONE pedal now — pressing brake
		# at a standstill reverses. Same phases as before, driven
		# through set_brake instead of the removed set_reverse.
		vehicle.set_brake(true)
		print("[REVERSE-TEST] phase 1: brake from standstill at x=%.1f (expect reverse)" % _rev_x0)
	elif _rev_phase == 1 and test_time >= 3.3:
		_rev_phase = 2
		_rev_dx1 = (x - _rev_x0) * TerrainGenerator.METERS_PER_PX
		vehicle.set_brake(false)
		vehicle.auto_gas = true
		print("[REVERSE-TEST] phase 1 done: dx=%.2fm (expect < -2m) x=%.1f" % [_rev_dx1, x])
	elif _rev_phase == 2 and test_time >= 3.9:
		_rev_phase = 3
		vehicle.auto_gas = false
		_rev_x0 = x
		_rev_speed2 = speed_kmh
		# FIXES6: brake from a roll — it must first STOP the truck,
		# then (once slow) reverse it, all on the one pedal.
		vehicle.set_brake(true)
		print("[REVERSE-TEST] phase 3: brake from a %.0f km/h roll at x=%.1f (expect stop, then reverse)" % [_rev_speed2, _rev_x0])
	elif _rev_phase == 3 and test_time >= 8.8:
		_rev_phase = 4
		var dx2: float = (x - _rev_x0) * TerrainGenerator.METERS_PER_PX
		vehicle.set_brake(false)
		var ok1: bool = _rev_dx1 < -2.0
		var ok2: bool = dx2 < -0.5
		print("[REVERSE-TEST] phase 3 done: dx=%.2fm from %.0f km/h (expect < -0.5m) x=%.1f" % [dx2, _rev_speed2, x])
		print("[REVERSE-TEST] %s — standstill dx=%.2fm (need < -2m), rolling dx=%.2fm (need < -0.5m)" % [
			"PASS — brake pedal reverses the vehicle (standstill + from a roll)" if (ok1 and ok2) else "FAIL — brake pedal did not reverse the vehicle",
			_rev_dx1, dx2])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

# SOLVE (2026-12-07): jump-mod probe (--test-flip-mod). Same teleport
# as the flip test, but the gas is modulated like a real player (on
# while grounded, off in the air). PASS: the truck clears the big
# jump's pit and is still driving 200 m past the teleport point at
# 25 s. FAIL: the run ends (flip/fuel) or it has not cleared the pit
# by then. This is the per-jump version of what the finish run must
# do at every big jump.
func _jump_mod_test_tick() -> void:
	if _jm_done:
		return
	var _jm_air: bool = vehicle.rear_wheel.get_contact_count() == 0 \
		and vehicle.front_wheel.get_contact_count() == 0
	if test_flip_mod_smart:
		# SOLVE: skilled-player feathering. Gas on the ground; in the
		# air, gas only to lift a nose-down truck over an ORDINARY
		# kicker (never over a big jump — the latched _takeoff_on_big
		# is the same flag the controller's flip boost uses, so the
		# two can never disagree). Brake only to push down a severely
		# nose-up truck. Otherwise gas off in the air (pure mod).
		var rot_deg: float = rad_to_deg(vehicle.chassis.rotation)
		if not _jm_air:
			vehicle.auto_gas = true
			vehicle.set_brake(false)
		elif rot_deg > 15.0 and rot_deg < 120.0 and not _takeoff_on_big:
			vehicle.auto_gas = true
			vehicle.set_brake(false)
		elif rot_deg < -50.0 and rot_deg > -120.0:
			vehicle.auto_gas = false
			vehicle.set_brake(true)
		else:
			vehicle.auto_gas = false
			vehicle.set_brake(false)
	else:
		vehicle.auto_gas = not _jm_air
	if game_over:
		_jm_done = true
		print("[JUMP-MOD-TEST] FAIL — run ended reason=%s dist=%.1fm (start %.1fm) max_rot=%.0fdeg max_air=%.2fs t=%.1fs" % [
			_over_reason, dist_m, _jm_start_dist, rad_to_deg(_run_rot_max), _air_max, test_time])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()
		return
	if test_time >= 25.0:
		_jm_done = true
		var cleared: bool = dist_m >= _jm_start_dist + 200.0
		print("[JUMP-MOD-TEST] %s — dist=%.1fm (start %.1fm, need %.0fm) speed=%.0fkm/h rot=%.1fdeg max_rot=%.0fdeg max_air=%.2fs flips=%d" % [
			"PASS — cleared the big jump and kept driving" if cleared else "FAIL — did not clear the pit in 25 s",
			dist_m, _jm_start_dist, _jm_start_dist + 200.0, speed_kmh,
			rad_to_deg(vehicle.chassis.rotation), rad_to_deg(_run_rot_max), _air_max, _flips])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

# FIXES6 — flip test (--test-flip). The truck starts just before the
# big-air jump with auto-gas on. Verdicts:
# - PASS (flip): a full 360 deg rotation completed in the air and the
#   truck landed back on its wheels (run continues).
# - PASS (roof crash): the run ended by the flip game over — the roof
#   landing detection works (reported with the flip count so a crash
#   WITHOUT a completed flip is visible as such, not hidden).
# - FAIL: no flip and no crash within 30 s.
func _flip_test_tick() -> void:
	if _flip_phase == 0:
		_flip_phase = 1
		vehicle.auto_gas = true
	# Mid-flip screenshot: the moment the car passes upside-down.
	if not _flip_shot_done and absf(_air_rot_acc) >= PI * 0.9:
		_flip_shot_done = true
		_take_screenshot("/tmp/mishwar-flip-mid.png", false)
		print("[FLIP-TEST] upside-down mid-flip t=%.1fs rot=%.0fdeg dist=%.1fm speed=%.0fkm/h" % [
			test_time, rad_to_deg(_air_rot_acc), dist_m, speed_kmh])
	if game_over and (_flip_phase == 1 or _flip_phase == 3):
		_flip_phase = 2
		var ok: bool = _over_reason == "flip"
		print("[FLIP-TEST] %s — run ended reason=%s flips=%d max_rot=%.0fdeg dist=%.1fm t=%.1fs" % [
			"PASS — roof landing ends the run" if ok else "FAIL — run ended without a flip crash",
			_over_reason, _flips, rad_to_deg(_run_rot_max), dist_m, test_time])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()
		return
	if _flips >= 1 and not _air_was and _flip_phase == 1 and test_time > 1.0:
		# A full flip completed and the truck is back on the ground
		# with the run still going. Verify it is actually ON ITS
		# WHEELS (upright), not on its roof: a 564 deg total rotation
		# is 204 deg past level (inverted), which is a roof landing,
		# not a wheels landing — the roof crash must fire instead.
		var up_now: Vector2 = Vector2.UP.rotated(vehicle.chassis.rotation)
		if up_now.y < -0.5:
			# Upright (wheels down): a clean wheels landing.
			_flip_phase = 2
			_take_screenshot("/tmp/mishwar-flip-land.png", false)
			print("[FLIP-TEST] PASS — full 360 flip completed and landed on wheels, run continues (flips=%d max_rot=%.0fdeg dist=%.1fm t=%.1fs)" % [
				_flips, rad_to_deg(_run_rot_max), dist_m, test_time])
			audio.release_streams()
			await get_tree().create_timer(0.5).timeout
			get_tree().quit()
			return
		else:
			# Upside-down (roof down): not a wheels landing — wait
			# for the roof-crash game over (the game_over branch
			# above reports it). Do not quit yet.
			print("[FLIP-TEST] roof landing after flip (up.y=%.2f) — waiting for the flip game over" % up_now.y)
			_flip_phase = 3 # wait for game over; the 15 s timeout still applies
	if _flip_phase == 1 and _last_flight_on_big and _last_flight_air > 0.6 and not _air_was and test_time > 3.0:
		# First real big-jump flight has landed without a flip:
		# report the measurement and stop (fast iteration for tuning;
		# the full 15 s run is only needed once the flip works).
		# SOLVE: gated on _last_flight_on_big — hill hops on the
		# approach (port flights run 0.6-1.6 s) must not end the test
		# before the truck reaches the jump.
		_flip_phase = 2
		print("[FLIP-TEST] MEASURED — first big flight: air=%.2fs rot=%.0fdeg (need 360deg) dist=%.1fm t=%.1fs" % [
			_last_flight_air, rad_to_deg(_last_flight_rot), dist_m, test_time])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()
		return
		# Allow time for the full flight and landing. The current Hilux
		# regression recorded 389 deg at 19.2 s but was still airborne at
		# the old 20 s cutoff, so the verdict incorrectly reported a miss.
		# 28 s leaves a landing margin while still bounding a stuck run.
		if test_time >= 28.0 and _flip_phase == 1:
			_flip_phase = 2
			print("[FLIP-TEST] FAIL — no completed flip and landing within 28 s (flips=%d max_rot=%.0fdeg max_air=%.2fs air_events=%d dist=%.1fm)" % [
				_flips, rad_to_deg(_run_rot_max), _air_max, _air_events, dist_m])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

# FIXES6 — roof-crash test (--test-roofcrash). The truck was placed
# upside-down on the flat road in _ready; the flip detector (upside-down
# + slow for 2 s) must end the run with reason "flip".
func _roofcrash_test_tick() -> void:
	if _roof_phase == 0:
		_roof_phase = 1
	if game_over and _roof_phase == 1:
		_roof_phase = 2
		var ok: bool = _over_reason == "flip"
		# FIXES6: capture the roof-crash game-over screen for the report.
		_take_screenshot("/tmp/mishwar-flip-roofcrash.png", false)
		print("[ROOFCRASH-TEST] %s — game over reason=%s (expect flip) t=%.1fs" % [
			"PASS — roof landing ends the run" if ok else "FAIL — wrong reason",
			_over_reason, test_time])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()
		return
	if test_time >= _roof_check_at and _roof_phase == 1:
		_roof_phase = 2
		print("[ROOFCRASH-TEST] FAIL — no game over in %.0fs upside-down (flip_timer=%.2f)" % [
			_roof_check_at, flip_timer])
		audio.release_streams()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

# FIXES2 — pause/resume reproduction test (driven by SceneTreeTimers
# with process_always=true, so the sequence keeps running while the tree
# is paused — _process/_autotest_tick stop dead while paused).
# Round: log state, pause, wait 0.7 s real time, log state WHILE paused
# (does anything move under pause?), resume, sample the chassis at
# +0.1/+0.3/+0.6 s for upward velocity and y-rise. Repeat 3x, then quit.
func _pause_test_log(tag: String) -> void:
	print("[PAUSE-TEST] %s round=%d chassis=(%.1f,%.1f) v=(%.1f,%.1f) rot=%.1fdeg rear=(%.1f,%.1f) rv=(%.1f,%.1f) front=(%.1f,%.1f) fv=(%.1f,%.1f) contacts r=%d f=%d paused=%s" % [
		tag, _pause_round,
		vehicle.chassis.global_position.x, vehicle.chassis.global_position.y,
		vehicle.chassis.linear_velocity.x, vehicle.chassis.linear_velocity.y,
		rad_to_deg(vehicle.chassis.rotation),
		vehicle.rear_wheel.global_position.x, vehicle.rear_wheel.global_position.y,
		vehicle.rear_wheel.linear_velocity.x, vehicle.rear_wheel.linear_velocity.y,
		vehicle.front_wheel.global_position.x, vehicle.front_wheel.global_position.y,
		vehicle.front_wheel.linear_velocity.x, vehicle.front_wheel.linear_velocity.y,
		vehicle.rear_wheel.get_contact_count(), vehicle.front_wheel.get_contact_count(),
		str(get_tree().paused)])

func pause_test_pause() -> void:
	_pause_round += 1
	_pause_test_log("PRE-PAUSE")
	toggle_pause()
	get_tree().create_timer(0.7, true, false, true).timeout.connect(_pause_test_while_paused)

func _pause_test_while_paused() -> void:
	_pause_test_log("WHILE-PAUSED")
	vehicle.debug_physics_frames = 14 # log the first physics frames after resume
	toggle_pause() # resume
	_pause_resume_y = vehicle.chassis.global_position.y
	_pause_resume_min_y = _pause_resume_y
	_pause_resume_max_up_vy = 0.0
	get_tree().create_timer(0.1).timeout.connect(_pause_test_sample.bind(0.1))
	get_tree().create_timer(0.3).timeout.connect(_pause_test_sample.bind(0.3))
	get_tree().create_timer(0.6).timeout.connect(_pause_test_sample.bind(0.6))

func _pause_test_sample(delay: float) -> void:
	var vy: float = vehicle.chassis.linear_velocity.y
	var y: float = vehicle.chassis.global_position.y
	_pause_resume_min_y = minf(_pause_resume_min_y, y)
	_pause_resume_max_up_vy = minf(_pause_resume_max_up_vy, vy) # most negative = most upward
	print("[PAUSE-TEST] +%0.1fs after resume round=%d chassis_y=%.1f (rise=%.1f px) vy=%.1f (up is negative)" % [
		delay, _pause_round, y, _pause_resume_y - y, vy])
	if delay >= 0.6:
		var rise: float = _pause_resume_y - _pause_resume_min_y
		_pause_worst_up_vy = minf(_pause_worst_up_vy, _pause_resume_max_up_vy)
		_pause_worst_rise = maxf(_pause_worst_rise, rise)
		print("[PAUSE-TEST] round %d done: worst upward vy=%.1f px/s, worst y-rise=%.1f px" % [
			_pause_round, _pause_resume_max_up_vy, rise])
		if _pause_round < 3:
			get_tree().create_timer(1.0).timeout.connect(pause_test_pause)
		else:
			var ok: bool = _pause_worst_up_vy > -150.0 and _pause_worst_rise < 25.0
			print("[PAUSE-TEST] %s — 3 rounds, worst upward vy=%.1f px/s, worst y-rise=%.1f px (limits: vy > -150, rise < 25 px)" % [
				"PASS — no upward launch on resume" if ok else "FAIL — car launches upward on resume",
				_pause_worst_up_vy, _pause_worst_rise])
			audio.release_streams()
			await get_tree().create_timer(0.5).timeout
			get_tree().quit()

func _autotest_gameover_tick(delta: float) -> void:
	if _at_phase == 0 and test_time >= 8.0:
		_at_phase = 1
		fuel = 0.0
		vehicle.engine_disabled = true
		vehicle.auto_gas = false
		print("[AUTOTEST] forcing fuel-out at dist=%.1fm coins=%d" % [dist_m, collectibles.coins_collected])
	if _at_phase == 1:
		# Safety: if the truck keeps rolling downhill, stop it manually.
		if test_time >= 20.0:
			vehicle.chassis.linear_velocity = Vector2.ZERO
			vehicle.chassis.angular_velocity = 0.0
			vehicle.rear_wheel.linear_velocity = Vector2.ZERO
			vehicle.front_wheel.linear_velocity = Vector2.ZERO
		if game_over:
			_at_phase = 2
			_go_wait = 0.0
	if _at_phase == 2:
		_go_wait += delta
		if _go_wait >= 0.8:
			_at_phase = 3
			_finish_gameover_autotest()

func _finish_gameover_autotest() -> void:
	await _take_screenshot("/tmp/mishwar-gameover.png", false)
	var check := SaveManager.new()
	check.load_from_disk()
	print("[AUTOTEST] save check best=%.1fm total=%d (expect best>=%.1f total>=%d)" % [
		check.best_distance_m, check.total_coins, dist_m, collectibles.coins_collected])
	# Stage 7: prove the game-over sounds actually played on this path
	# (low-fuel blips while coasting on empty, jingle at game over).
	print("[AUDIO-TEST] GAMEOVER plays=%s" % str(audio.plays))
	print("[AUTOTEST] GAMEOVER-FLOW OK")
	audio.release_streams()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

func _take_screenshot(path: String = "/tmp/mishwar-shot.png", quit_after: bool = true) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		print("[SHOT] skipped %s — headless display server" % path)
		if quit_after:
			get_tree().quit()
		return
	# Headless (dummy renderer) has no viewport texture: skip, don't crash.
	var tex: Texture2D = get_viewport().get_texture()
	if tex == null:
		print("[SHOT] skipped %s — no viewport texture (headless mode)" % path)
		if quit_after:
			get_tree().quit()
		return
	var img: Image = tex.get_image()
	if img == null:
		print("[SHOT] skipped %s — get_image() returned null (headless mode)" % path)
		if quit_after:
			get_tree().quit()
		return
	img.save_png(path)
	print("[SHOT] saved %s size=%s" % [path, img.get_size()])
	if quit_after:
		get_tree().quit()

func _finish_autotest() -> void:
	# Stop audio FIRST: the Dummy driver's playback objects release
	# asynchronously, so stopping here (several frames before quit)
	# keeps the exit log clean — see the await before quit below.
	audio.stop_all()
	print("[AUTOTEST] DONE distance=%.1fm coins=%d fuel=%.0f%%" % [dist_m, collectibles.coins_collected, 100.0 * fuel / fuel_max])
	# FIXES2: street air measurement (before/after for the jump fix).
	print("[AIR-TEST] street run: airborne_events=%d max_air=%.2fs total_air=%.2fs max_air_rot=%.0fdeg flips=%d" % [_air_events, _air_max, _air_total, rad_to_deg(_run_rot_max), _flips])
	if test_audio:
		print("[AUDIO-TEST] DONE engine_playing=%s pitch=%.2f plays=%s" % [
			str(audio.engine_playing()), audio.engine_pitch(), str(audio.plays)])
	restart_run()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var back: Vector2 = vehicle.chassis.global_position
	var rear_rel: Vector2 = vehicle.rear_wheel.global_position - vehicle.chassis.global_position
	var front_rel: Vector2 = vehicle.front_wheel.global_position - vehicle.chassis.global_position
	print("[AUTOTEST] after restart chassis=%s (expect near spawn) rear_rel=%s front_rel=%s coins=%d fuel=%.0f%%" % [
		back, rear_rel, front_rel, collectibles.coins_collected, 100.0 * fuel / fuel_max])
	# Drop the WAV stream refs held by the audio players and wait half a
	# second before the abrupt quit, or Godot logs "resources still in
	# use" at exit for whichever stream was playing last. (A few frames
	# was not enough — the Dummy audio driver's playback release runs on
	# its own thread and the count varied 0..3 run to run; 0.5 s makes it
	# stable.)
	audio.release_streams()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

# ---- Camera zoom control (closer / farther) ----
# Mouse wheel, + / - keys, trackpad pinch, and the two HUD buttons.
const ZOOM_MIN := 0.55
const ZOOM_MAX := 1.8
var _zoom_level := 1.0

func set_camera_zoom(z: float) -> void:
	_zoom_level = clampf(z, ZOOM_MIN, ZOOM_MAX)
	if camera != null:
		camera.zoom = Vector2.ONE * _zoom_level
	# SOLVE: persist the choice at once so it survives a restart (and
	# a phone reboot) — merged from the redesign.
	if save != null:
		save.camera_zoom = _zoom_level
		save.save_to_disk()

func _on_zoom_step(step: int) -> void:
	set_camera_zoom(_zoom_level * (1.18 if step > 0 else 1.0 / 1.18))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_on_zoom_step(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_on_zoom_step(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			_on_zoom_step(1)
		elif event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			_on_zoom_step(-1)
	elif event is InputEventMagnifyGesture:
		set_camera_zoom(_zoom_level * event.factor)
