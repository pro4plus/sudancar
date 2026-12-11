# PDF VEHICLES 2026-12-06: body + wheels replaced with the user's PDF art
# (page 5, orange/red stripes + HILUX text). Now uses its OWN wheel files
# (was reusing the 81's). Pivots/wheel radius measured from the new art;
# torque rescaled to keep force/mass; rects refit.
# Hilux 82 physics / sprite configuration (Stage 5C).
# REDRAWN 2026-12-05 (fix-3, user: the 80/82/83 were badly drawn next
# to the 81): the body is now the 81's rendering at the 81's quality —
# same silhouette, line weight, shading and proportions (the four trucks
# are the same generation single-cab Hilux) — with the 82's own livery
# redrawn piece by piece from the user's photo
# references/hilux82.jpg (white single-cab, three thin orange stripes
# along the body, orange/red geometric pattern on the rear bed side,
# vertical orange/red stripes on the cab rear pillar with a small red
# HILUX badge, black front bumper). The photo is a front-right 3/4 view;
# the drawing is a pure side view facing right, like the 81. The 81's
# snorkel is REMOVED (the photo has none) and the roof edge + bed rail
# it covered are reconstructed; the pillar stripes follow the pillar's
# slant (the cab tapers toward the roof). Same conventions as
# hilux_config.gd. The year-to-photo mapping is the agent's best guess
# (no photo shows a year badge) — see STAGE5C_REPORT.md.
# The 82 is the middle Hilux: between the 81 and the 83 on every number.
# Steel wheels are the Hilux 81's (shared textures, no copies).
class_name Hilux82Config
extends RefCounted

const BODY_TEXTURE := "res://vehicles/hilux82/sprites/hilux82_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/hilux82/sprites/hilux82_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/hilux82/sprites/hilux82_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
# Body 2315x660 px (fix-3 redraw, same canvas as the 81). The arches are
# the 81's, so the pivots are the 81's — verified by circle-fitting the
# arch crowns on the new body (STAGE5C method): rear crown (600, 428),
# front crown (1990, 437); pivot_y = crown + wheel radius gives
# (600, 613)/(1990, 622), within 2 px (the arch outline thickness) of
# the 81's verified pivots below, which are kept. Wheel radius 185 px.
const BODY_SCALE := 0.42584 # build-28 new art: scale preserves current wheelbase
const BODY_SIZE := Vector2(964, 283) # build-28 cropped body PNG
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(239.0, 277.0) # build-28 measured arch centre
const FRONT_PIVOT_PX := Vector2(804.0, 277.0) # build-28 measured arch centre
const WHEEL_RADIUS_PX := 94.00 # build-29: sized to fill the measured arch opening
const WHEEL_TEXTURE_RADIUS_PX := 102.75 # build-28 wheel PNG 212x212, tyre radius ~102.8

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 40.0 px in game units (build-29 arch fit)
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.3896
const WHEELBASE_PX := 240.6 # build-28, preserved from previous art

# --- Physics: small deltas from the Hilux 81, not a new vehicle -----------
# Middle of the four: a touch heavier and weaker than the 81, a touch
# lighter and stronger than the 80. Force/mass (torque / wheel radius /
# total mass) = 362, vs 375 for the 81, 323 for the 80, 396 for the 83.
const CHASSIS_MASS := 16.5
const WHEEL_MASS := 4.0
const ENGINE_TORQUE := 673120
const BRAKE_TORQUE := 117439.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 122000.0 # chassis torque while airborne (mass-scaled from the 81's 120k)
const MAX_SPEED_PX := 990.0 # build-31: top speed by size
const LAUNCH_MULT := 1.1 # build-31: launch strength by size (1.0 = neutral)
const SUSP_STIFFNESS := 2500.0
const SUSP_DAMP_C := 112.0
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.17
const CHASSIS_ANGULAR_DAMP := 5.0
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity for real air (see hilux_config.gd).
const FUEL_TANK_BASE := 100.0 # base tank (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 12) # slightly low centre of gravity

# Chassis collision rects [size, position] in chassis-local px — the 81's
# layout refit to the same pivots, except the three LOWER rects end at
# y=+15 (thin, like the Stage 6 vans), NOT +33.4 like the other
# Hiluxes. That is the Stage 5C jump fix, kept: with +33.4 the 82
# beached nose-down on the jump lip every run (chassis contact, both
# wheels in the air, rear wheel spinning, stuck at x=5079); +15 clears
# the corner. The body visually extends below the rects anyway, so
# nothing looks different. Sill between the wheels, overhangs outside
# them, cab above the wheel tops; every rect clears the wheel swept
# area by the same 3-7 px the 81's rects keep. Pivots (chassis-local):
# rear (-100.35, 51.3), front (149.85, 52.2); wheel radius 33.3.
const COLLISION_RECTS := [
	[Vector2(144.8, 31.6), Vector2(18.5, -0.80)], # sill
	[Vector2(16.8, 20.4), Vector2(192.1, 4.80)], # front overhang
	[Vector2(44.8, 15.0), Vector2(-169.1, 7.50)], # rear overhang
	[Vector2(131.4, 22.5), Vector2(46.4, -27.6)], # cab
]

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
