# PDF VEHICLES 2026-12-06: body + wheels replaced with the user's PDF art
# (page 1, blue microvan, roof rack). Pivots/wheel radius measured from the
# new art (arch openings; composite-verified); torque rescaled to keep
# force/mass; rects refit (lower rects still end at y=0, the Fix 3 lip fix).
# Blue small van physics / sprite configuration (Stage 5).
# Redrawn from the user's photo references/bluevan.jpg (small blue
# Suzuki-Carry-style microvan, pure side view — the uploaded file was a
# 300x225 JPEG mislabelled .webp). Same conventions as
# hilux_config.gd. Note: the source photo is low resolution (13 KB webp);
# fine details (door handles, badges) follow the Hilux conventions rather
# than the blurry photo — see STAGE5_REPORT.md.
# The microvan is light with small wheels: the lightest vehicle, but its
# small engine makes it the slowest; its tank is the biggest of the three.
class_name BluevanConfig
extends RefCounted

const BODY_TEXTURE := "res://vehicles/bluevan/sprites/bluevan_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/bluevan/sprites/bluevan_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/bluevan/sprites/bluevan_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
const BODY_SCALE := 0.49020 # on-screen length ~400 px (Fix 3 redraw)
const BODY_SIZE := Vector2(816, 433) # px in the source PNG (Fix 3 redraw)
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(155, 406) # rear wheel-arch centre (Fix 3, by construction)
const FRONT_PIVOT_PX := Vector2(598, 406) # front wheel-arch centre (Fix 3, by construction)
const WHEEL_RADIUS_PX := 66.0 # arch radius, equal for both wheels (Fix 3)
const WHEEL_TEXTURE_RADIUS_PX := 254.0 # wheel PNG is 512x512, tyre radius ~254 (Fix 3)

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 32.4 px in game units
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.0984
const WHEELBASE_PX := 217.2 # distance between pivots in game units (Fix 3)

# --- Physics: full tuning set (Stage 5, HCR reference) ---------------------
# Torque was raised 210k -> 240k after the first test-track runs, for the
# same sustained-climb reason as the Hyundai (see its config + the report).
# The microvan stays the slowest on top speed, but its light body and small
# wheels give it the highest tractive force per mass, so it climbs well.
# (260k was tried first: the street gap to the Hilux shrank to 3.8 m, so
# 240k keeps a clearer hierarchy while still climbing the 18 deg hill.)
const CHASSIS_MASS := 17.0
const WHEEL_MASS := 3.5
const ENGINE_TORQUE := 312000 # rear wheel only (RWD) [Fix 3: rescaled from 240000 at wheel r 24.9 to keep force/mass]
const BRAKE_TORQUE := 120000.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 128000.0 # chassis torque while airborne.
# Stage 6 tuning: scaled from the Hilux's 150k by mass (17/16) so the
# rotation rate matches (see hilux_config.gd) — the old 260k (~120
# deg/s) would flip the van on the new ~0.75 s gap jump.
const MAX_SPEED_PX := 600.0 # wheel angular-speed cap (~72 km/h at 30 px = 1 m)
const SUSP_STIFFNESS := 2400.0 # vertical spring
const SUSP_DAMP_C := 100.0 # vertical damper (Stage 6: was 60 — the light damping let the truck porpoise up the jump ramp, bounce airborne before the lip and stall in a wheelie; 100 keeps the wheels planted. Explicit-force limit is c<240 for a 4 kg wheel, so 100 is stable.)
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.0 # tyre friction (tire upgrade multiplies this)
const CHASSIS_ANGULAR_DAMP := 5.0 # FIXES4-VERIFY (2026-12-06): was 2.0 (PDF).
# At 2.0 the van got STUCK on the test track (reproduced 3x: 183.2 m /
# 30.8 s, max_air_rot 99 deg): it crosses the jump lip slowly (~28 km/h)
# and nose-up, tips nose-down over the lip pivoting on the rear wheel,
# then keeps rotating on the front wheel down the landing slope until it
# stands at 98 deg — a nose-stand with the rear (drive) wheel in the air
# (contacts r=0 f=1) and zero traction, wedged at x=5495. At 4.0 the
# tip-over is damped enough to peak at 48 deg and recover: the van
# finishes the track in 31.1 s (PDF report said 30.9 s) with no flip.
# Street distance unchanged (81.6 m before and after). The player can
# still steer it with gas/brake in the air.
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity for real air (see hilux_config.gd).
const FUEL_TANK_BASE := 115.0 # base tank — biggest of the three (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 82) # PDF 2026-12-06: was (0, 12). The new
# PDF body is much taller relative to its length (816x433 vs the old
# 2800x800), so the pivot sits far below the body centre: ground at local
# y ~125, COM (0, 12) gave a drive nose-up moment arm of ~113 px (old van:
# ~43 px) and the van backflipped off the test-track lip (164 deg in a
# 1.52 s flight). y=82 restores the old ~43 px arm and the van finishes
# the test track (no flip, max air 0.15 s). y=60 was tried: it got STUCK
# at 179.7 m on the track (and no faster on the street, 83.3 vs 82.9 m),
# so 82 stays. (Rosa precedent: a COM closer to the ground, LARGER y,
# SHORTENS the arm); the mass is the low chassis/engine, not the tall shell.

# Chassis collision rects [size, position] in chassis-local px. Same recipe
# as the Hilux (see hyundai_config.gd). The roof rect sits at the roof line
# (the roof rack above it has no collision — nothing to hit up there).
# The three LOWER rects end at y=+33.4, not +41.4: with the Hilux's depth
# the microvan high-centred on the test track's hill crest and beached
# 17 px short of the top (see the Hyundai config note).
# Stage 6: the three LOWER rects end at y=+15 (was +33.4, then +25)
# — it beached on the test track's jump crest front edge at x=5044
# on the 18 deg kicker (nose-down, belly on the edge), the same
# high-centering the Hyundai needed +15 to clear. The body visually
# extends below the rects anyway.
const COLLISION_RECTS := [
	[Vector2(132.5, 56.6), Vector2(-15.4, -28.3)], # sill
	[Vector2(54.6, 2.00), Vector2(152.8, -1.00)], # front overhang
	[Vector2(20.0, 2.00), Vector2(-176.4, -1.00)], # rear overhang
	[Vector2(240, 22), Vector2(-50, -81.0)], # roof
] # Fix 3: the lower rects end at y=0 (not +15) — same jump-lip clip as
# the Hyundai (Fix 3 pivots sit shallow: pivot y 30.3, wheel r 25.0,
# clearance only 40 px, so the sill's front end dipped onto the lip
# corner and beached the van at x~5023). Ending at 0 clears the lip.

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
