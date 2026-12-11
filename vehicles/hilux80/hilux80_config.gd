# PDF VEHICLES 2026-12-06: body + wheel replaced with the user's PDF art
# (page 8, orange stripes + HILUX text). Pivots/wheel radius measured from the
# new art; torque rescaled to keep force/mass; rects refit. Own wheel file kept.
# Hilux 80 physics / sprite configuration (Stage 5C, redrawn 2026-12-05).
# REDRAWN 2026-12-05 (fix-3, user: the 80/82/83 were badly drawn next
# to the 81): the body is now the 81's rendering at the 81's quality —
# same silhouette, line weight, shading and proportions (the four trucks
# are the same generation single-cab Hilux) — with the 80's own livery
# redrawn piece by piece from the user's photo
# references/hilux80.jpg (cream off-white single-cab): body paint tinted
# cream; flat thin parallel orange/black/red stripes along the 81's
# shoulder line; a modest flat red-orange leaf swoosh on the door,
# pointing forward; the 81's thick ribbed snorkel hugging the rear
# pillar and curving forward over the roof edge is kept — the photo
# shows exactly that snorkel; whitewall wheels (own texture).
# The year-to-photo mapping is the agent's best guess (no photo shows a
# year badge) — see STAGE5C_REPORT.md.
# The 80 is the oldest/heaviest/slowest of the four Hiluxes: heavier
# chassis, less torque, lower top speed, smaller tank than the 81.
class_name Hilux80Config
extends RefCounted

const BODY_TEXTURE := "res://vehicles/hilux80/sprites/hilux80_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/hilux80/sprites/hilux80_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/hilux80/sprites/hilux80_wheel.png"

# --- Sprite geometry -------------------------------------------------------
# Body 2315x660 px (fix-3 redraw, same canvas as the 81). The arches are
# the 81's, so the pivots are the 81's — verified by circle-fitting the
# arch crowns on the new body (STAGE5C method): rear crown (600, 428),
# front crown (1990, 437); pivot_y = crown + wheel radius gives
# (600, 613)/(1990, 622), within 2 px (the arch outline thickness) of
# the 81's verified pivots below, which are kept. Wheel radius 185 px.
const BODY_SCALE := 0.43956 # build-28 new art: scale preserves current wheelbase
const BODY_SIZE := Vector2(939, 284) # build-28 cropped body PNG
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(218.0, 275.2) # build-28 measured arch centre
const FRONT_PIVOT_PX := Vector2(769.0, 275.2) # build-28 measured arch centre
const WHEEL_RADIUS_PX := 92.00 # build-29: sized to fill the measured arch opening
const WHEEL_TEXTURE_RADIUS_PX := 129.00 # build-28 wheel PNG 262x262, tyre radius ~129.0

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 40.4 px in game units (build-29 arch fit)
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.3135
const WHEELBASE_PX := 242.2 # build-28, preserved from previous art

# --- Physics: small deltas from the Hilux 81, not a new vehicle -----------
# Oldest of the four: heaviest chassis, least torque, lowest top speed,
# smallest tank. Force/mass (torque / wheel radius / total mass) = 323,
# vs 375 for the 81, 362 for the 82, 396 for the 83. ENGINE_TORQUE is
# 285k (not the 338k of the 2026-12-05 redraw) ONLY because the wheel
# radius is back to 33.3 px (was 39.5): 285000 / 33.3 / 26.5 = 323, the
# same force/mass as before, so the 80 still drives the same distance.
const CHASSIS_MASS := 17.5
const WHEEL_MASS := 4.5
const ENGINE_TORQUE := 641556
const BRAKE_TORQUE := 128045.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 130000.0 # chassis torque while airborne (mass-scaled from the 81's 120k)
const MAX_SPEED_PX := 940.0 # build-31: top speed by size
const LAUNCH_MULT := 1.06 # build-31: launch strength by size (1.0 = neutral)
const SUSP_STIFFNESS := 2500.0
const SUSP_DAMP_C := 115.0
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.14
const CHASSIS_ANGULAR_DAMP := 5.0
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity for real air (see hilux_config.gd).
const FUEL_TANK_BASE := 95.0 # base tank (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 12) # slightly low centre of gravity

# Chassis collision rects [size, position] in chassis-local px — the 81's
# layout refit to the same pivots, except the three LOWER rects end at
# y=+15 (thin, like the Stage 6 vans and the 82), NOT +33.4 like the 81
# and 83. That is the Stage 5C jump fix, kept from the 82: with +33.4
# the 80 beached nose-down on the test-track jump lip every run (the
# 80 is the heaviest and slowest, so it reaches the lip at ~74 km/h and
# its belly catches the corner — stuck at x=5008, max_air 0.48 s, no
# flip); +15 clears the corner. The body visually extends below the
# rects anyway, so nothing looks different. Sill between the wheels,
# overhangs outside them, cab above the wheel tops; every rect clears
# the wheel swept area by the same 3-7 px the 81's rects keep. Pivots
# (chassis-local): rear (-100.35, 51.3), front (149.85, 52.2); wheel
# radius 33.3.
const COLLISION_RECTS := [
	[Vector2(152.3, 29.9), Vector2(11.5, 0.0)], # sill
	[Vector2(26.0, 20.4), Vector2(187.5, 4.80)], # front overhang
	[Vector2(40.0, 15.0), Vector2(-171.5, 7.50)], # rear overhang
	[Vector2(131.4, 22.5), Vector2(46.4, -26.0)], # cab
]

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
