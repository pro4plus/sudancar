# PDF VEHICLES 2026-12-06: body + wheels replaced with the user's PDF art
# (page 7, red double stripe + red door swoosh). Now uses its OWN wheel files
# (was reusing the 81's). Pivots/wheel radius measured from the new art;
# torque rescaled to keep force/mass; rects refit.
# Hilux 83 physics / sprite configuration (Stage 5C).
# REDRAWN 2026-12-05 (fix-3, user: the 80/82/83 were badly drawn next
# to the 81): the body is now the 81's rendering at the 81's quality —
# same silhouette, line weight, shading and proportions (the four trucks
# are the same generation single-cab Hilux) — with the 83's own livery
# redrawn piece by piece from the user's photo
# references/hilux83.jpg (white single-cab, two thin red stripes along
# the body, red swoosh on the door). The old drawing's swoosh was three
# giant red blades spanning door + fender; the redraw is one slim leaf
# on the door plus one thin echo curve below it, as the photo shows.
# The 81's snorkel is REMOVED (the photo has none) and the roof edge +
# bed rail it covered are reconstructed; the 81's black louver band on
# the cab rear pillar is kept (the photo shows it). Same conventions as
# hilux_config.gd. The year-to-photo mapping is the agent's best guess
# (no photo shows a year badge) — see STAGE5C_REPORT.md.
# The 83 is the newest/nimblest of the four Hiluxes: lightest chassis, a
# touch more torque, highest top speed. Steel wheels are the Hilux 81's
# (shared textures, no copies).
class_name Hilux83Config
extends RefCounted

const BODY_TEXTURE := "res://vehicles/hilux83/sprites/hilux83_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/hilux83/sprites/hilux83_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/hilux83/sprites/hilux83_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
# Body 2315x660 px (fix-3 redraw, same canvas as the 81). The arches are
# the 81's, so the pivots are the 81's — verified by circle-fitting the
# arch crowns on the new body (STAGE5C method): rear crown (600, 428),
# front crown (1990, 437); pivot_y = crown + wheel radius gives
# (600, 613)/(1990, 622), within 2 px (the arch outline thickness) of
# the 81's verified pivots below, which are kept. Wheel radius 185 px.
const BODY_SCALE := 0.43145 # build-28 new art: scale preserves current wheelbase
const BODY_SIZE := Vector2(955, 309) # build-28 cropped body PNG
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(230.0, 303.0) # build-28 measured arch centre
const FRONT_PIVOT_PX := Vector2(796.0, 303.0) # build-28 measured arch centre
const WHEEL_RADIUS_PX := 95.00 # build-29: sized to fill the measured arch opening
const WHEEL_TEXTURE_RADIUS_PX := 114.25 # build-28 wheel PNG 234x234, tyre radius ~114.2

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 41.0 px in game units (build-29 arch fit)
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.3588
const WHEELBASE_PX := 244.2 # build-28, preserved from previous art

# --- Physics: small deltas from the Hilux 81, not a new vehicle -----------
# Newest of the four: lightest chassis, a touch more torque, highest top
# speed. Force/mass (torque / wheel radius / total mass) = 396, vs 375
# for the 81, 362 for the 82, 323 for the 80.
const CHASSIS_MASS := 15.5
const WHEEL_MASS := 3.8
const ENGINE_TORQUE := 676585
const BRAKE_TORQUE := 123577.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 116000.0 # chassis torque while airborne (mass-scaled from the 81's 120k)
const MAX_SPEED_PX := 960.0 # build-31: top speed by size
const LAUNCH_MULT := 1.12 # build-31: launch strength by size (1.0 = neutral)
const SUSP_STIFFNESS := 2350.0
const SUSP_DAMP_C := 105.0
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.15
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
	[Vector2(150.5, 49.5), Vector2(10.6, 8.60)], # sill
	[Vector2(23.9, 38.8), Vector2(188.5, 14.0)], # front overhang
	[Vector2(36.2, 33.4), Vector2(-173.4, 16.7)], # rear overhang
	[Vector2(131.4, 22.5), Vector2(46.4, -27.2)], # cab
]

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
