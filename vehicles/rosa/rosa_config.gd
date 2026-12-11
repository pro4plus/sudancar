# PDF VEHICLES 2026-12-06: body + wheels replaced with the user's PDF art
# (page 3, white/blue Rosa). Pivots/wheel radius measured from the new art
# (arch openings; composite-verified); torque rescaled to keep force/mass;
# rects refit.
# Rosa bus physics / sprite configuration.
# Redrawn from the user's photo references/rosa.jpg (white/blue Mitsubishi
# Rosa minibuses, front 3/4 view). Same conventions as hyundai_config.gd:
# body sprite separate from the two wheel sprites, pivots measured from the
# wheel-arch crowns (PIL column scan of the bottom band / arch openings).
# Both arches came out identical (span 215.3 px after the 1920 downscale,
# radius 107.7 px), so one wheel radius serves both wheels; the front pivot
# sits 7 body px higher than the rear (like the Hyundai's 8 px) — the
# suspension absorbs it.
# The sliding door is drawn CLOSED (the photo shows it open with a person
# standing in it — no people in the sprite); no "ROSA" badge (it would
# have rendered garbled at this size), blank number plates.
# NOTE: rosa_front_wheel.png / rosa_rear_wheel.png do not exist yet — the
# coordinator copies rosa_wheel.png (512x512) to both, as for the other
# vehicles.
# DOWNSCALE (coordinator, integration): the generator returned 1920 px
# wide and the worker upscaled 1.5x to 2880x1920 (1.4 MB) for no added
# detail; the body was downscaled back to 1920x1280 and the px constants
# below divided by 1.5, with BODY_SCALE multiplied by 1.5 to compensate —
# all game-unit values (wheel radius 24.7, wheelbase 207.6) are unchanged.
class_name RosaConfig
extends RefCounted

const BODY_TEXTURE := "res://vehicles/rosa/sprites/rosa_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/rosa/sprites/rosa_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/rosa/sprites/rosa_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
const BODY_SCALE := 0.57814 # build-28 new art: scale preserves current wheelbase
const BODY_SIZE := Vector2(724, 305) # build-28 cropped body PNG
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(182.0, 299.0) # build-28 measured arch centre
const FRONT_PIVOT_PX := Vector2(612.0, 299.0) # build-28 measured arch centre
const WHEEL_RADIUS_PX := 55.00 # build-29: sized to fill the measured arch opening
const WHEEL_TEXTURE_RADIUS_PX := 133.50 # build-28 wheel PNG 272x272, tyre radius ~133.5

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 31.8 px in game units (build-29 arch fit)
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.2382
const WHEELBASE_PX := 248.6 # build-28, preserved from previous art

# --- Physics: full tuning set (Stage 5/6, HCR reference) -------------------
# The Rosa is the biggest, heaviest vehicle: a minibus with small wheels
# and long overhangs. Torque is set for its mass (tractive force/mass
# ~405, on par with the blue van, so it still climbs); top speed is the
# lowest of the fleet, as befits a bus. Biggest fuel tank (130 base).
# Wheelbase note: the real Rosa's proportions (wheelbase/length ~0.50,
# long cab-over overhangs) give 207.6 game px at the standard 440 px
# on-screen length — a 320-340 px wheelbase would need a ~700 px long
# bus, half as long again as every other vehicle, so the standard length
# was kept and the shorter wheelbase accepted.
const CHASSIS_MASS := 24.0
const WHEEL_MASS := 5.0
const ENGINE_TORQUE := 927834
const BRAKE_TORQUE := 136279.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 170000.0 # Stage 5B: 250k was tried and the bus BACKFLIPPED (109 deg, flip at 5319 px) — with gas held through the whole test-track flight, 250k over-rotates it nose-up. 170k is correct; the earlier 54 deg nose-down was from the slow launch, not weak air control, and the 380k torque fix addresses the launch speed.
const MAX_SPEED_PX := 760.0 # build-31: top speed by size
const LAUNCH_MULT := 0.80 # build-31: launch strength by size (1.0 = neutral)
const SUSP_STIFFNESS := 3100.0
const SUSP_DAMP_C := 140.0
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.1
const CHASSIS_ANGULAR_DAMP := 5.0 # Stage 5B: was 0.5 like every other vehicle. The bus kept tumbling off the test-track jump lip (164 deg in a 1.17 s flight, flip at 5536 px) — it leaves the lip with a large nose-down angular velocity from tipping over the edge on its rear wheel, and 0.5 damping (2 s time constant) barely slows it in a ~1 s flight. 2.0 (0.5 s time constant) bleeds the tip-over rotation before it becomes a flip. A bus is pitch-stable by nature; it does not need the Hilux's air agility, and the player can still steer it with gas/brake in the air (the air-control torque still applies, just against stronger damping).
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity for real air (see hilux_config.gd).
const FUEL_TANK_BASE := 130.0 # base tank (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 22) # Stage 5B: was (0, 18), then (0, 10) and (20, 10) — all flipped identically at 5319 px, because the flip is a wheelie + lip tip-over, not a COM-height problem. The physics: the drive's nose-up moment is torque/wheel_radius * (97 - COM_y), so a COM closer to the ground (LARGER y, +y is down) SHORTENS the arm. (0, 10) lengthened it to 87 px and (20, 10) also moved the COM further ahead of the rear wheel, worsening the tip-over. (0, 22) is the lowest COM of any vehicle (the bus is tall; its mass is the low chassis/engine, not the shell) and, with the 340k torque, the drive moment (1.03M) stays below the front wheel's resisting moment (~1.22M), so the front wheel stays planted on climbs.

# Chassis collision rects [size, position] in chassis-local px. ONLY the
# sill (between the wheels) and the roof (the flat roof band, high and
# safe). Stage 5B fix: the first build also had a front overhang
# (76x2 at (170, 14)) and a rear overhang (76x2 at (-170, 14)) — long
# thin planes at the very nose and tail, ~82 px above the wheel
# bottoms. They were the flip: the bus arrives at the test-track jump
# lip slow (~25 km/h), tips over it and falls 145 px nose-down; at
# ~23 deg nose-down the front overhang touched the landing downslope
# and ANCHORED the nose, and the bus's momentum pivoted it forward
# over the nose to 109 deg and a flip at 5319 px — identical across
# five torque/COM configurations, because the anchor, not the power,
# caused it. The same defect — a front overhang beaching, then flipping —
# was fixed by removing the overhangs. The sill
# (central, x -75..74) is the lowest point now: on a nose-down landing
# the bus pivots around its middle, not its nose, and rolls on. The
# body visually extends below the rects anyway (Stage 6).
# The lower rect ends at y=+15 (Stage 6 lesson).
const COLLISION_RECTS := [
	[Vector2(182.6, 15.0), Vector2(18.2, 7.50)], # sill
	[Vector2(300, 22), Vector2(-23, -57.4)], # roof
]

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
