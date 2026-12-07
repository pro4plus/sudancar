# PDF VEHICLES 2026-12-06: body + wheels replaced with the user's PDF art
# (page 4, old blue lorry, empty wooden bed). Pivots/wheel radius measured
# from the new art (arch arcs; composite-verified); torque rescaled to keep
# force/mass; rects refit (lower rects still end at y=+5, the Fix 3 lip fix).
# Lorry physics / sprite configuration (Stage 7, parallel vehicle work).
# Redrawn from the user's photo references/lorry.jpg (old blue lorry with a
# long flatbed, pure side view facing LEFT in the photo). Same conventions as
# hyundai_config.gd: body sprite separate from the two wheel sprites, pivots
# measured from the wheel-arch crowns (see below).
# USER INSTRUCTION (explicit): the lorry is drawn WITHOUT its cargo — the
# flatbed is EMPTY. The photo shows it loaded with stacked orange gas
# cylinders; those are deliberately NOT in the sprite: bare dark flatbed
# with vertical side rails, nothing loaded on it.
# REDRAW 2026-12-05 (user: «اللوري شيل منه بس اسطوانة الغاز وارسمه بشكل
# افضل»): the first drawing had a GREY CYLINDRICAL TANK under the flatbed
# that read exactly like a gas cylinder, a tall boxy cab with a pointed
# fin/peak on the roof, a bulbous short hood and dark-grey rails. The
# redraw removes the cylinder entirely (a FLAT RECTANGULAR grey box under
# the bed instead), drops the roof fin (smooth rounded cab roof), gives it
# the photo's long sloped hood and big round fenders, and wooden TAN
# vertical-slat rails. NO cylinder-like object anywhere on the lorry.
# Wheel arches — LORRY WHEEL FIX 2026-12-06 (user: «الكفرات واقعة»):
# the PDF body art's painted fender arches were measured from the art
# (three-point circle fit on each arch): rear arch centre (198, 304)
# r=91, front arch centre (748, 310) r=90. The old config used pivots
# (162, 263) / (687, 263) with r=52 — both wheels sat ~36 px (rear) and
# ~61 px (front) LEFT of their arch centres and far too small for the
# arches, so the wheels dangled below the body with empty arch beside
# them: exactly the "falling off" look. Pivots/radius below are the
# measured arch centres; the wheels now fill their arches and both
# touch the same ground line.
# The wheel PNG is 512x512 (not 1600 — Stage 5's 1600x1600 wheels bloated
# the pck to 6.1 MB). The coordinator copies lorry_wheel.png to
# lorry_front_wheel.png / lorry_rear_wheel.png.
class_name LorryConfig
extends RefCounted

const BODY_TEXTURE := "res://vehicles/lorry/sprites/lorry_body.png"
const FRONT_WHEEL_TEXTURE := "res://vehicles/lorry/sprites/lorry_front_wheel.png"
const REAR_WHEEL_TEXTURE := "res://vehicles/lorry/sprites/lorry_rear_wheel.png"

# --- Sprite geometry -------------------------------------------------------
# Body 873x314 px (PDF art 2026-12-06). BODY_SCALE is set by on-screen
# length (~461 px, as the first drawing); the wheel radius comes out
# 47.5 game px. ENGINE_TORQUE below is scaled so force/mass stays 374.
const BODY_SCALE := 0.52806 # on-screen length ~461 px
const BODY_SIZE := Vector2(873, 314) # px in the source PNG (PDF art)
# Wheel pivots in body-image pixels (origin top-left) — measured arch
# centres (see header comment): rear (198, 304), front (748, 310).
const REAR_PIVOT_PX := Vector2(198, 304) # rear fender-arch centre (PDF art, circle fit)
const FRONT_PIVOT_PX := Vector2(748, 310) # front fender-arch centre (PDF art, circle fit)
const WHEEL_RADIUS_PX := 90.0 # arch radius, equal for both wheels (PDF art: 91/90)
const WHEEL_TEXTURE_RADIUS_PX := 255.0 # wheel PNG is 512x512, tyre radius ~254

const WHEEL_RADIUS := WHEEL_RADIUS_PX * BODY_SCALE # 47.5 px in game units
const WHEEL_SPRITE_SCALE := BODY_SCALE * WHEEL_RADIUS_PX / WHEEL_TEXTURE_RADIUS_PX # ~0.1864
const WHEELBASE_PX := 290.4 # distance between pivots in game units

# --- Physics: full tuning set (Stage 5 HCR reference, lorry values) --------
# The lorry is the heaviest vehicle: biggest chassis/wheel mass, strongest
# engine, lowest top speed, biggest fuel tank. Tractive force/mass
# (torque / wheel radius / total mass) = 374 — on par with the Hilux
# (375), so it climbs about as well as the Hilux despite its weight, but
# its low top speed and long wheelbase make it the slowest, most stable
# vehicle. Fix 3: ENGINE_TORQUE is 474k (rescaled from 506k):
# 474000 / 31.7 / 40 = 374, the same force/mass as before, so the lorry
# still drives the same distance.
const CHASSIS_MASS := 28.0
const WHEEL_MASS := 6.0
const ENGINE_TORQUE := 711000 # rear wheel only (RWD, as the real lorry) [2026-12-06 wheel fix: rescaled from 411000 at wheel r 27.5 to keep force/mass 374 at r 47.5]
const BRAKE_TORQUE := 242000.0 # both wheels, against rotation [2026-12-06: rescaled x90/52 with the wheel radius to keep the same stopping force]
const AIR_CONTROL_TORQUE := 190000.0 # chassis torque while airborne.
# Scaled from the Hilux's 150k by mass (28/16 = 1.75 -> 262k would match
# the Hilux's rotation rate); 190k is deliberately lower so the long,
# heavy lorry rotates more slowly in the air and is harder to flip.
const MAX_SPEED_PX := 520.0 # wheel angular-speed cap (~62 km/h at 30 px = 1 m)
const SUSP_STIFFNESS := 3000.0 # vertical spring (heaviest body needs the most)
const SUSP_DAMP_C := 100.0 # vertical damper (Stage 6: 100 keeps the wheels
# planted on the jump ramp; explicit-force limit is c<240 for a 6 kg wheel,
# so 100 is stable.)
const SUSP_TRAVEL := 45.0 # FIXES4 (2026-12-06): was 70 — the long droop let the wheels track the ground down the far side of a crest, so the car never left the ground (street max_air 0.01-0.03 s). At 45 px the wheels run out of travel sooner and the car leaves as one unit; still > the 25 px pothole droop and > the 24 px max landing compression measured on the test track, so potholes and landings are unaffected. Max spring yank on the chassis also drops from k*70 to k*45.
const LAT_STIFFNESS := 4000.0 # lateral spring keeping the wheel under its anchor
const LAT_DAMP_C := 60.0 # lateral damper
const WHEEL_FRICTION := 1.0 # tyre friction (tire upgrade multiplies this)
const CHASSIS_ANGULAR_DAMP := 5.0
const GRAVITY_SCALE := 0.5 # FIXES5 (2026-12-06): was 1.0 — half gravity for real air (see hilux_config.gd).
const FUEL_TANK_BASE := 140.0 # base tank (fuel upgrade adds +25/level)
const CENTER_OF_MASS := Vector2(0, 15) # low centre of gravity for the long bed

# Chassis collision rects [size, position] in chassis-local px. Same recipe
# as the Hyundai: sill between the wheels, overhangs outside them, roof rect
# above the wheel tops — no rect overlaps the wheels' swept area (overlap
# acts as a brake — Stage 1 lesson). 2026-12-06 wheel fix: the bigger wheels
# (r 47.5) sweep x -173..-78 (rear) and x +117..+212 (front) at full
# compression, so the sill is shortened to x -70..+95 (was -107..+95) and
# the front overhang sliver is deleted (it sat inside the front wheel's
# swept area); the rear overhang and roof rect already clear the wheels.
# Wheel tops sit at y ~+30..+33 local, so the lower rects (ending at y=+5)
# clear them by ~25 px at rest. Pivots (chassis-local): rear (-125.9,
# 77.6), front (164.5, 80.8); wheel radius 47.5. The roof rect covers the
# cab top (cab top local y -80, cab x local +50..+229).
const COLLISION_RECTS := [
	[Vector2(165, 11.7), Vector2(12.5, -0.90)], # sill (shortened 2026-12-06: ends x=-70, clears the rear wheel sweep)
	[Vector2(29.0, 2.00), Vector2(-204.5, 4.00)], # rear overhang
	[Vector2(195, 22), Vector2(127.5, -52.1)], # roof (cab top)
] # Fix 3: the lower rects end at y=+5 (not +15) — same jump-lip clip as
# the vans (the long sill + far-forward front pivot put its front end on
# the lip corner and beached the lorry at x~4979). Ending at +5 clears
# the lip.

static func pivot_local(pivot_px: Vector2) -> Vector2:
	return (pivot_px - BODY_SIZE * 0.5) * BODY_SCALE
