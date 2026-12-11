# PDF VEHICLES 2026-12-06: body + wheels replaced with the user's PDF art
# (page 6, black double stripe). Pivots/wheel radius measured from the new art
# (semicircular arches; composite-verified); torque rescaled to keep force/mass;
# collision rects refit. Old Fix-3 body kept in ~/workspace/mishwar-pdfveh-backup/.
# Hilux physics / sprite configuration (Stage 1).
# All values are data: the vehicle controller and terrain read them from here.
# Sprite pivots were measured from vehicles/hilux/sprites/hilux_body.png
# (2315x660 px, origin top-left) by locating the wheel-arch crowns.
class_name HiluxConfig
extends RefCounted

const BODY_TEXTURE := "res://vehicles/hilux/sprites/hilux_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/hilux/sprites/hilux_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/hilux/sprites/hilux_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
const BODY_SCALE := 0.43975 # build-28 new art: scale preserves current wheelbase
const BODY_SIZE := Vector2(955, 288) # build-28 cropped body PNG
# Wheel pivots in body-image pixels (origin top-left).
const REAR_PIVOT_PX := Vector2(244.0, 282.0) # build-28 measured arch centre
const FRONT_PIVOT_PX := Vector2(805.0, 282.0) # build-28 measured arch centre
const WHEEL_RADIUS_PX := 92.00 # build-29: sized to fill the measured arch opening
const WHEEL_TEXTURE_RADIUS_PX := 130.25 # build-28 wheel PNG 265x265, tyre radius ~130.2

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 40.5 px in game units (build-29 arch fit)
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.3106
const WHEELBASE_PX := 246.7 # build-28, preserved from previous art

# --- Physics (tuned and verified in a headless joint test, 2026-12-05) ------
# Stage 5: the full tuning set is exposed here (HCR reference) — same values
# as the Stage 1-4 behaviour, so the Hilux autotest stays 98.8 m / ~54 km/h.
const CHASSIS_MASS := 16.0
const WHEEL_MASS := 4.0
const ENGINE_TORQUE := 673446
const BRAKE_TORQUE := 121680.0 # both wheels, against rotation
const AIR_CONTROL_TORQUE := 120000.0 # chassis torque while airborne.
# Stage 6 tuning: the Stage 5 value (250k, ~120 deg/s) was set for the
# old 0.16 s kicker hop, and it also (measured) sets the valley speed —
# at 250k the truck enters the valley at 76 km/h, at 100k only 65, because
# the strong nose-down torque aligns the chassis with the downslope on
# landing. The new gap jump flies ~0.75 s, and holding gas that long at
# 120 deg/s would rotate the truck ~90 deg nose-down — a flip. 150k gives
# ~72 deg/s, so a held-gas flight rotates ~55 deg and lands ~40 deg
# nose-down on the 10 deg landing DOWNSLOPE (which is built to take a
# nose-down landing, HCR-style). A tap still visibly adjusts the
# attitude. Scaled by mass on the vans, so all three rotate alike.
const MAX_SPEED_PX := 980.0 # build-31: top speed by size
const LAUNCH_MULT := 1.1 # build-31: launch strength by size (1.0 = neutral)
const SUSP_STIFFNESS := 2450.0
const SUSP_DAMP_C := 110.0
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45. (FIXES5 re-tested 70 on the v2 ramp: identical street air 0.17 s, so 45 stands.)
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper (explicit forces: keep c*dt/mu < 1 or it explodes)
const WHEEL_FRICTION := 1.15
const CHASSIS_ANGULAR_DAMP := 5.0 # FIXES6: was 0.5 — the low damping let the truck porpoise (pitch-oscillate) on flat ground at speed, so it arrived at later big jumps nose-down and launched weakly (0.55 s, tumbled in the pit, finish stalled at 600.9 m). 5.0 damps the pitch oscillation so the truck arrives level and flips cleanly at every big jump. The flip torque (96x) overwhelms this damping, so flips still work (81: 401 deg at k=5, 378 deg at k=11).
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity
# makes the car floatier (longer air, more HCR-like) and lets the
# wheels leave the ground over crests instead of tracking them down.
# Street max_air 0.03 -> 0.58 s (Hilux 81); track 0.17 -> 0.30 s.
const FUEL_TANK_BASE := 100.0 # base tank (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 12) # slightly low centre of gravity

# Chassis collision rects [size, position] in chassis-local px — identical
# to the Stage 1 layout (moved here verbatim so every vehicle carries its
# own rects; see the recipe note in hyundai_config.gd).
# Stage 6: the three LOWER rects end at y=+33.4 (not +41.4) — the same
# fix the vans got in Stage 5 for high-centering on the hill crest.
# The jump lip is a sharp convex corner 45 px above the ground under the
# rear wheel while the belly only cleared it by 43 px, so the Hilux
# beached on the lip: front wheel dangling over the cliff, rear wheel
# grazing the ramp, belly resting on the lip corner, going nowhere
# (measured in the test-track debug: stuck at x=5133, rear contact 1,
# front contact 0, rear wheel spinning). +33.4 clears the lip by ~6 px.
# The body visually extends below the rects anyway, so nothing looks
# different.
const COLLISION_RECTS := [
	[Vector2(152.9, 54.4), Vector2(10.2, 6.20)], # sill
	[Vector2(23.1, 38.8), Vector2(188.9, 14.0)], # front overhang
	[Vector2(34.4, 33.4), Vector2(-174.3, 16.7)], # rear overhang
	[Vector2(131.4, 22.5), Vector2(46.4, -32.1)], # cab
]

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
