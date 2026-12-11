# Hilux 84 physics / sprite configuration — NEW 2026-12-06 (PDF vehicles).
# The user's PDF (vehicles_hill_climb_2d_v6_13_9ke8.pdf) has NINE vehicles and
# the garage had only eight non-cart slots, so this ninth slot was created for
# PDF page 9: white Hilux, red/black zigzag stripes. Physics cloned from the
# Hilux 83 (lightest chassis, most torque, highest top speed); geometry
# measured from the PDF art (semicircular arches; composite-verified); torque
# rescaled to keep force/mass; collision rects refit on the 81/83 recipe.
# Price 2400 (one step above the 83's 2000). Own wheel files.
class_name Hilux84Config
extends RefCounted

const BODY_TEXTURE := "res://vehicles/hilux84/sprites/hilux84_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/hilux84/sprites/hilux84_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/hilux84/sprites/hilux84_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
# Body 2315x660 px (fix-3 redraw, same canvas as the 81). The arches are
# the 81's, so the pivots are the 81's — verified by circle-fitting the
# arch crowns on the new body (STAGE5C method): rear crown (600, 428),
# front crown (1990, 437); pivot_y = crown + wheel radius gives
# (600, 613)/(1990, 622), within 2 px (the arch outline thickness) of
# the 81's verified pivots below, which are kept. Wheel radius 185 px.
const BODY_SCALE := 0.44378 # build-28 new art: scale preserves current wheelbase
const BODY_SIZE := Vector2(945, 285) # build-28 cropped body PNG
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(247.0, 275.9) # build-28 measured arch centre
const FRONT_PIVOT_PX := Vector2(786.0, 275.9) # build-28 measured arch centre
const WHEEL_RADIUS_PX := 90.00 # build-29: sized to fill the measured arch opening
const WHEEL_TEXTURE_RADIUS_PX := 153.50 # build-28 wheel PNG 313x313, tyre radius ~153.5

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 39.9 px in game units (build-29 arch fit)
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.2602
const WHEELBASE_PX := 239.2 # build-28, preserved from previous art

# --- Physics: small deltas from the Hilux 81, not a new vehicle -----------
# Newest of the four: lightest chassis, a touch more torque, highest top
# speed. Force/mass (torque / wheel radius / total mass) = 396, vs 375
# for the 81, 362 for the 82, 323 for the 80.
const CHASSIS_MASS := 15.5
const WHEEL_MASS := 3.8
const ENGINE_TORQUE := 730731
const BRAKE_TORQUE := 120120.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 116000.0 # chassis torque while airborne (mass-scaled from the 81's 120k)
const MAX_SPEED_PX := 1080.0 # build-31: top speed by size
const LAUNCH_MULT := 1.14 # build-31: launch strength by size (1.0 = neutral)
const SUSP_STIFFNESS := 2550.0
const SUSP_DAMP_C := 115.0
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.2
const CHASSIS_ANGULAR_DAMP := 5.0
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity for real air (see hilux_config.gd).
const FUEL_TANK_BASE := 100.0 # base tank (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 12) # slightly low centre of gravity

# Chassis collision rects [size, position] in chassis-local px — the 81's
# rects verbatim (same pivots, same wheel radius, so the same 3-7 px
# clearances hold: sill between the wheels, overhangs outside them, cab
# above the wheel tops). The three LOWER rects end at y=+33.4 (Stage 6
# belly-clearance fix). Pivots (chassis-local): rear (-100.35, 51.3),
# front (149.85, 52.2); wheel radius 33.3.
const COLLISION_RECTS := [
	[Vector2(145.5, 49.7), Vector2(12.6, 8.60)], # sill
	[Vector2(24.4, 38.8), Vector2(188.3, 14.0)], # front overhang
	[Vector2(40.7, 33.4), Vector2(-171.2, 16.7)], # rear overhang
	[Vector2(131.4, 22.5), Vector2(46.4, -27.4)], # cab
]

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
