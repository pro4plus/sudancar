# PDF VEHICLES 2026-12-06: body + wheels replaced with the user's PDF art
# (page 2, silver H-1, red roof). Pivots/wheel radius measured from the new art
# (arch openings; composite-verified); torque rescaled to keep force/mass;
# rects refit (lower rects still end at y=0, the Fix 3 lip fix).
# Hyundai van physics / sprite configuration (Stage 5).
# Redrawn from the user's photo references/hyundai_van.jpg (silver Hyundai
# H-1/Starex minivan, pure side view). Same conventions as hilux_config.gd:
# body sprite separate from the two wheel sprites, pivots measured from the
# wheel-arch crowns (see STAGE5_REPORT.md for the measurement).
# Wheel arches: the generator drew the front arch bigger (radius 234 px)
# than the rear (171 px). Both wheels use ONE radius (202 px, the average)
# so the van does not end up with visibly mismatched wheels; the pivots
# stay as measured, so the front wheel sits ~8 game px lower — the
# suspension absorbs it at rest.
class_name HyundaiConfig
extends RefCounted

const BODY_TEXTURE := "res://vehicles/hyundai/sprites/hyundai_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/hyundai/sprites/hyundai_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/hyundai/sprites/hyundai_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
const BODY_SCALE := 0.46613 # build-28 new art: scale preserves current wheelbase
const BODY_SIZE := Vector2(888, 329) # build-28 cropped body PNG
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(171.0, 323.0) # build-28 measured arch centre
const FRONT_PIVOT_PX := Vector2(726.0, 323.0) # build-28 measured arch centre
const WHEEL_RADIUS_PX := 76.00 # build-29: sized to fill the measured arch opening
const WHEEL_TEXTURE_RADIUS_PX := 167.00 # build-28 wheel PNG 339x339, tyre radius ~167.0

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 35.4 px in game units (build-29 arch fit)
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.2121
const WHEELBASE_PX := 258.7 # build-28, preserved from previous art

# --- Physics: full tuning set (Stage 5, HCR reference) ---------------------
# The van is heavier than the Hilux: slower acceleration, lower top speed,
# slightly bigger fuel tank. Torque was raised 240k -> 300k after the first
# test-track runs: on a sustained 18 deg climb the tractive force
# (torque / wheel radius) must beat mass * g * sin(slope), and at 240k the
# Hyundai stalled at the hill foot (see STAGE5_REPORT.md). Even at 300k it
# is still the slowest climber (force/mass 347 vs the Hilux's 375).
const CHASSIS_MASS := 20.0
const WHEEL_MASS := 4.5
const ENGINE_TORQUE := 695126
const BRAKE_TORQUE := 132848.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 150000.0 # chassis torque while airborne.
# Stage 6 tuning: scaled from the Hilux's 150k by mass (20/16) so the
# heavier van rotates at a similar rate (see hilux_config.gd) — the old
# 300k (~120 deg/s) would flip the van on the new ~0.75 s gap jump.
const MAX_SPEED_PX := 880.0 # build-31: top speed by size
const LAUNCH_MULT := 0.96 # build-31: launch strength by size (1.0 = neutral)
const SUSP_STIFFNESS := 2750.0
const SUSP_DAMP_C := 125.0
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.12
const CHASSIS_ANGULAR_DAMP := 5.0
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity for real air (see hilux_config.gd).
const FUEL_TANK_BASE := 110.0 # base tank (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 12) # slightly low centre of gravity

# Chassis collision rects [size, position] in chassis-local px. Same recipe
# as the Hilux: sill between the wheels, overhangs outside them, roof rect
# above the wheel tops (y=-7 at full compression) — no rect overlaps the
# wheels' swept area (overlap acts as a brake — Stage 1 lesson).
# Stage 5 tuning: the three LOWER rects end at y=+33.4 (not +41.4 as the
# Hilux's) — the van's smaller wheels give it less ground clearance, and
# with the Hilux's +41.4 bottom the blue van high-centred on the test
# track's hill crest (peak 37.5 px above the wheel line vs 36.5 px of
# clearance) and beached 17 px short of the top. The body visually extends
# below the rects anyway, so nothing looks different.
# Stage 6: the three LOWER rects end at y=+15 (was +33.4, then +25)
# — the longest (278.7 px) and heaviest (20 kg) vehicle, it pitches
# nose-down the most and its belly caught the jump drop edge (beached
# at x=5080, hanging 2.57 s with the wheels off the ground). +25 was
# not enough; +15 clears the edge. The body visually extends below
# the rects anyway.
const COLLISION_RECTS := [
	[Vector2(174.7, 27.6), Vector2(5.00, -13.8)], # sill
	[Vector2(27.2, 2.00), Vector2(179.9, -1.00)], # front overhang
	[Vector2(16.1, 2.00), Vector2(-192.4, -1.00)], # rear overhang
	[Vector2(236, 22), Vector2(-82, -64.7)], # roof
] # Fix 3: the lower rects end at y=0 (not +15). At +15 the sill clipped
# the test-track jump lip: the Fix 3 pivots sit shallower (pivot y 32.6,
# wheel r 28.4 — clearance only 46 px), so at 13 deg nose-down the sill's
# front end dipped onto the lip corner (measured: chassis contact with
# both wheels airborne, rear wheel spinning, vehicle beached at x=4994).
# Ending at 0 gives ~13 px clearance at the lip; the street autotest
# shows no chassis contacts either way (c=0).

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
