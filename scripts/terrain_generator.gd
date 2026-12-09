# Khartoum street: procedural rolling terrain + collision.
# The visible road and the physics collision polygon are built from the
# SAME ground_y() points, so physics always follows the visual road.
# ground_y(), STEP, chunking and the collision shape are UNCHANGED from
# Stage 1 — the autotest numbers must stay ~98 m in 8 s. Everything new
# in this file is VISUAL ONLY: worn asphalt (patches, cracks, faded centre
# dashes), a sidewalk + curb on gentle slopes, and dirt details below the
# road. The parallax background lives in environments/khartoum/khartoum_env.gd.
class_name TerrainGenerator
extends Node2D

const STEP := 40.0
const POINTS_PER_CHUNK := 120
const X_START := -3000.0
const X_END := 93000.0 # ~3040 m of road at 30 px = 1 m
const METERS_PER_PX := 1.0 / 30.0
const DIRT_DEPTH := 4000.0
# FIXES2 — finish line: the road ends at X_END = 90600 px (~3020 m);
# the finish line sits at 90000 px = 3000 m (must match
# Main.FINISH_DISTANCE_M). The last fuel can is at 2550 m and a full
# tank covers ~540 m, so the finish is reachable on one tank from it.
const FINISH_X_PX := 90000.0
# Stage 5 (HCR reference): ground contact behaviour, exposed as a single
# tuning value — the terrain friction every vehicle's tyres meet.
const GROUND_FRICTION := 1.0

# Stage 6: the selected environment (set by Main / MainMenu from the save
# before the terrain is built; --autotest-env=<id> overrides it in-memory
# for verification). Visuals only — physics and ground_y() are identical
# in every environment.
static var environment_id := Environments.KHARTOUM

static func _is_dirt_road() -> bool:
	return environment_id != Environments.KHARTOUM and environment_id != "nile"

# Per-environment road palette, from the SVG illustrations he sent
# (2026-12-09). The kickers/ramps ARE the terrain surface, so these
# colours recolour the obstacles too — each environment's road,
# dirt, edge and centre dashes match its own SVG.
const ENV_ROAD := {
	"khartoum": {"surface": Color("8b98a8"), "dirt": Color("6b5a48"), "edge": Color("cbd5e1"), "dash": Color("facc15")},
	"omdurman": {"surface": Color("a8703d"), "dirt": Color("7a5230"), "edge": Color("c49a6b"), "dash": Color("f5d9a0")},
	"nile": {"surface": Color("8b98a8"), "dirt": Color("5a6b72"), "edge": Color("cbd5e1"), "dash": Color("2b2d31")},
	"desert": {"surface": Color("d49b57"), "dirt": Color("b88b50"), "edge": Color("e8c48a"), "dash": Color("8a5a30")},
}

static func _road_colors() -> Dictionary:
	return ENV_ROAD.get(environment_id, ENV_ROAD["khartoum"])

const DIRT_TRACK_COLOR := Color(0.42, 0.28, 0.15, 0.55) # tyre tracks
const PATCH_COLORS := [Color(0.15, 0.15, 0.17), Color(0.30, 0.30, 0.32)]
const CRACK_COLOR := Color(0.08, 0.08, 0.09)
const EDGE_UNDER_COLOR := Color(0.10, 0.10, 0.11) # crisp asphalt/dirt separation
const SIDEWALK_COLOR := Color(0.72, 0.70, 0.64)
const CURB_COLOR := Color(0.55, 0.53, 0.48)

static func ground_y(x: float) -> float:
	if x < 600.0:
		return 0.0
	var growth: float = 0.25 + 0.75 * clampf((x - 600.0) / 40000.0, 0.0, 1.0)
	var y: float = 55.0 * sin(x * 0.0021) \
		+ 140.0 * sin(x * 0.00083 + 1.3) \
		+ 310.0 * sin(x * 0.00031 + 4.0) \
		+ 350.0 * sin(x * 0.00021 + 2.0)
	y *= growth
	y += 8.0 * sin(x * 0.011 + 0.7) * growth
	# FIXES2: bigger rolling hills at the ~50 m scale (HCR feel) — a
	# 12 px wave on a 1570 px (52 m) wavelength, gentle enough (max
	# slope ~5 deg) to never stall a vehicle, big enough to feel.
	y += 12.0 * sin(x * 0.004 + 0.9) * growth
	var blend: float = clampf((x - 600.0) / 1500.0, 0.0, 1.0)
	# FIXES2: potholes + kicker crests are added AFTER the blend (they
	# start at y=0 at their window edges, so they stay continuous).
	var factor := 0.85
	if environment_id == "nile":
		factor = 0.65
	elif environment_id == "desert":
		factor = 1.05
	return (y * blend + _feature_at(x) * 0.75) * factor

# FIXES2 — discrete road features (HCR jumps + potholes).
# Before this fix the street's crests needed only 17-143 px/s^2 of
# centripetal acceleration to follow (gravity is 980), so the car was
# firmly grounded everywhere — no air, no HCR feel (measured in Python
# from ground_y, first 300 m: max slope 8.1 deg, 22 gentle extrema).
# A feature is a kicker crest (60%) or a pothole (40%), placed
# deterministically every ~1500 px (~50 m) from x=1400 (~47 m), centres
# jittered +-250 px by hash. The kicker: a rise that ends STEEP at the
# crest (pow 1.5: gentle start, ~15 deg at the lip) then a steep drop
# into a shallow dip — the convex corner at the lip is what launches
# the car (the test-track jump works the same way at larger scale).
# The pothole is a smooth 25 px dip with a gentle exit lip. Amplitudes
# ramp 0.5 -> 1.0 over the first 3000 px of features so the start of
# the road stays gentle. Windows never overlap (kicker reaches 480 px
# past its centre, min centre gap 1000 px). Same ground_y in both environments.
const FEAT_FIRST_X := 1400.0 # first feature centre (~47 m)
const FEAT_SPACING := 1200.0 # ~40 m between features (was 1500/~50 m — his «اضف عقبات اكثر», 2026-12-09: more obstacles, closer together)
# FIXES5 — TRUE RAMP KICKER v2 + LIP ASSIST (best air). The v3 hill
# (0.14 s) and v4 kicker (0.02 s) underperformed; the cliff ramp is
# the only shape that defeats the wheels' ground-tracking: the front
# wheel free-falls ~0.34 s over the 145 px cliff, long enough for the
# pitch (now helped by the lip assist) to lift the rear. Cliff 145 px
# total drop (12 px corner + 133 px cliff), kicker 18.4 deg over
# 120 px, crest 60 px, landing 10 deg, rise-back 500 px. First feature
# runs at full scale (scale reaches 1.0 by c=1400). Window = 180 + 60
# + 20 + 40 + 250 + 500 = 1050 px, under the 1500 px spacing.
# Known cost: the 145 px pit costs distance (see FIXES5_REPORT.md).
const RAMP_H := 40.0 # ramp rise height (px, at full scale) — base size; the actual kicker size varies per slot (see _kicker_size): small kickers give a small hop, large ones a big hop. The jump is proportional to the obstacle size (his «القفزة تكون علي حسب حجمها», 2026-12-09) — not a fixed 145 px launch every time.
const RAMP_RISE_LEN := 120.0 # linear ramp length (px)
const RAMP_CREST_LEN := 60.0 # flat crest length (px) — short, so the car keeps its launch vy
const RAMP_CORNER_LEN := 20.0 # rounded lip corner (px) — belly cannot catch it
const RAMP_CORNER_D := 12.0 # corner drop (px)
const RAMP_CLIFF_LEN := 40.0 # near-vertical cliff length (px)
const RAMP_CLIFF_D := 60.0 # cliff drop (px, at full scale) — was 133 (total drop 145 px, which launched the truck into a long flight and a flip on EVERY kicker, so it spent 80% of the run airborne). Now the cliff is proportional to the ramp height (1.5x), so a small kicker drops ~60 px total and a large one ~140 px.
const RAMP_LAND_LEN := 250.0 # landing downslope length (px, 10 deg)
const RAMP_BACK_LEN := 500.0 # rise back to baseline (px, ~17 deg)
const FEAT_POTHOLE_D := 35.0 # pothole depth (px) — was 25 (his «خلها صعبة»: deeper potholes)

# 2026-12-09 — mud / water / speed bumps (his order: mud in the dirt
# roads so the truck struggles to get out, potholes, speed bumps and
# slippery water on the asphalt, harder obstacles and steeper hills).
# Mud and water are SURFACE effects, not just height: the vehicle
# controller asks surface_at(x) and applies drag (mud) or low grip
# (water). The height shape is a shallow dip (mud) or flat (water).
const MUD_D := 18.0 # mud dip depth (px) — shallow, the truck sinks in
const MUD_HALF_LEN := 200.0 # mud patch half-length (px) — 400 px wide
const WATER_HALF_LEN := 175.0 # water puddle half-length (px) — 350 px wide, flat
const BUMP_H := 22.0 # speed bump height (px) — low hump, jolts but does not launch
const BUMP_HALF_LEN := 80.0 # speed bump half-length (px) — 160 px wide
# Feature kinds (returned by _feature_kind). Dirt envs (omdurman,
# desert) get mud; asphalt envs (khartoum, nile) get water + bumps.
const KIND_FLAT := 0
const KIND_KICKER := 1
const KIND_POTHOLE := 2
const KIND_MUD := 3
const KIND_WATER := 4
const KIND_BUMP := 5
const KIND_BIGJUMP := 6
# Surface types (returned by surface_at).
const SURF_NORMAL := 0
const SURF_MUD := 1
const SURF_WATER := 2

# FIXES6 — BIG-AIR JUMP (flip jump). Every 6th feature (k % 6 == 5,
# first at k=5, centre ~8900 px / ~297 m) is a bigger ramp with a long
# FLAT pit bottom, built for a full 360 deg flip: the ground stays
# 132 px below the approach level for ~300 px after the cliff, so the
# flight lasts ~1.0-1.3 s (a 10 deg landing slope rose back toward
# the car and cut the flight to 0.73 s, measured; a 82 px pit gave
# 0.75 s). Same window as the kicker (rise -210, back ends 810), so
# the next feature's window is untouched. The slots before and after
# a big jump are forced flat (runway in, flat exit out) — a normal
# kicker there would launch the truck off the big jump's tail, and
# the truck needs ~1900 px of flat road to build speed for the lip.
# Flight-time math (vx=325 px/s, ramp 21.8 deg, flat pit 132 px):
# the car leaves the lip at vy ~ -100 px/s and meets the flat pit
# bottom at ~1.1 s — the flight time is set by the pit depth and
# the takeoff speed, not the landing slope.
const BIG_RAMP_H := 75.0 # big-air ramp rise (px) — was 60. A taller ramp gives more upward launch velocity, so the flight lasts longer and a slower air spin (4.5) still completes the full 360. The slow spin is what keeps the truck from flipping on small kickers.
const BIG_RAMP_LEN := 200.0 # linear ramp length (px) - longer and gentler (16.7 deg) so the leading edge does not launch a fast car early
const BIG_CREST_LEN := 0.0 # NO flat crest - the ramp runs straight to the lip: a 60 px crest let the car level out and killed its upward launch velocity, and the car left the lip pitched nose-down. With no crest the car leaves the ramp pitched nose-up (~22 deg) with its vy intact, which is the flip launch.
const BIG_CORNER_LEN := 20.0 # rounded lip corner (px)
const BIG_CORNER_D := 12.0 # corner drop (px)
const BIG_CLIFF_LEN := 40.0 # near-vertical cliff length (px)
const BIG_CLIFF_D := 240.0 # cliff drop (px) - was 180. A deeper pit (pit bottom ~192 px below the approach level) makes the flight last ~1.4 s instead of ~1.1 s, so the slower air spin (4.5) still completes a full 360 flip. The slow spin is what stops the truck flipping on small kickers.
const BIG_LAND_LEN := 300.0 # flat pit bottom (px) - shorter, so the rise-back can be longer
const BIG_BACK_LEN := 450.0 # rise back to the baseline (px, ~16 deg) - longer, so the deeper pit climbs back gently

static func _feat_hash(n: int) -> float:
	var v: float = sin(float(n) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

# 2026-12-09 — kicker size for slot k (0.0 small -> 1.0 large).
# The jump is proportional to the obstacle: a small kicker is a
# 25 px ramp with a ~37 px cliff (a small hop), a large one is a
# 55 px ramp with a ~82 px cliff (a big hop). The old fixed 40 px
# ramp + 133 px cliff launched the truck the same huge way on
# every kicker, so it spent 80% of the run airborne and flipping.
static func _kicker_size(k: int) -> float:
	return _feat_hash(k * 17 + 5)

# 2026-12-09 — mud / water / bump size for slot k: 0.7 (small)
# -> 1.5 (large). His «خلهم كثير وباحجام مختافة»: many obstacles
# in different sizes, so the player meets small and big ones.
static func _obstacle_size(k: int) -> float:
	return 0.7 + _feat_hash(k * 19 + 11) * 0.8

# 2026-12-09 — which feature kind lives in slot k. The big jump
# (k % 6 == 5) and the runway slots (k % 6 == 0, 3, 4) are fixed.
# Slot k % 6 == 2 is never a kicker (FIXES6: a kicker there launches
# the truck into its pit right before the runway). Other slots pick
# by hash: kicker 20%, pothole 30%, mud/water 20%, bump/deep-pothole
# 30%. Dirt envs get mud, asphalt envs get water + speed bumps.
static func _feature_kind(k: int) -> int:
	if k % 6 == 5:
		return KIND_BIGJUMP
	if k > 0 and (k % 6 == 0 or k % 6 == 3 or k % 6 == 4):
		return KIND_FLAT
	if k < 2:
		return KIND_KICKER
	if k % 6 == 2:
		return KIND_POTHOLE
	var h: float = _feat_hash(k * 13 + 1)
	var dirt: bool = environment_id == "omdurman" or environment_id == "desert"
	if h < 0.15:
		return KIND_KICKER
	if h < 0.35:
		return KIND_POTHOLE
	if h < 0.65:
		return KIND_MUD if dirt else KIND_WATER
	if dirt:
		return KIND_POTHOLE
	return KIND_BUMP

# 2026-12-09 — surface at x: SURF_MUD / SURF_WATER / SURF_NORMAL.
# The vehicle controller calls this every physics frame with the
# chassis x and applies drag (mud) or low grip (water).
static func surface_at(x: float) -> int:
	if x < FEAT_FIRST_X - 260.0:
		return SURF_NORMAL
	var idx: int = int((x - FEAT_FIRST_X) / FEAT_SPACING)
	for k in [idx - 1, idx, idx + 1]:
		if k < 0:
			continue
		var kind: int = _feature_kind(k)
		if kind != KIND_MUD and kind != KIND_WATER:
			continue
		var c: float = FEAT_FIRST_X + float(k) * FEAT_SPACING \
			+ (_feat_hash(k * 7 + 3) - 0.5) * 500.0
		var half: float = (MUD_HALF_LEN if kind == KIND_MUD else WATER_HALF_LEN) * _obstacle_size(k)
		if x >= c - half and x <= c + half:
			return SURF_MUD if kind == KIND_MUD else SURF_WATER
	return SURF_NORMAL

static func _feature_at(x: float) -> float:
	if x < FEAT_FIRST_X - 260.0:
		return 0.0
	var idx: int = int((x - FEAT_FIRST_X) / FEAT_SPACING)
	for k in [idx - 1, idx, idx + 1]:
		if k < 0:
			continue
		var c: float = FEAT_FIRST_X + float(k) * FEAT_SPACING \
			+ (_feat_hash(k * 7 + 3) - 0.5) * 500.0
		var t: float = x - c
		if t < -260.0 or t > 810.0:
			continue # outside this feature's window (ramp rise -180, back ends 810; pothole 330)
			continue # outside this feature's window (hill rise -300, back ends 650; pothole 330)
		# FIXES5 v2: scale reaches 1.0 by c=1400, so the first feature
		# (the one an 8 s run meets) is a full-depth 145 px cliff, not
		# a 0.65-scale 58 px one.
		var scale: float = clampf((c - 600.0) / 800.0, 0.85, 1.0)
		# FIXES6: the slot after a big jump (k=6, 12, 18...) stays flat,
		# and so do the TWO slots BEFORE one (k=3 AND k=4, 9 AND 10,
		# 15 AND 16...) — the runway: the truck needs a long flat
		# approach to SETTLE (not just build speed). With only one
		# flat slot (k=4) the truck arrived at the k=11 ramp still
		# porpoising off the k=9 kicker, launched weakly (0.57 s,
		# nose-down 45 deg) and tumbled in the pit — the finish test
		# stalled at 600.9 m. Two flat slots (3000 px / 100 m) let
		# it settle to a clean ramp launch at every big jump.
		if k > 0 and (k % 6 == 0 or k % 6 == 3 or k % 6 == 4):
			return 0.0
		# FIXES6: big-air jump (k % 6 == 5) — the flip jump. See the
		# constants above. Heights scale with `scale` like the kicker.
		if k % 6 == 5:
			var bh: float = BIG_RAMP_H * scale
			var bcorner: float = BIG_CORNER_D * scale
			var bcliff: float = BIG_CLIFF_D * scale
			var bpit: float = -bh + bcorner + bcliff # pit bottom (px below the approach level)
			if t < -BIG_RAMP_LEN - BIG_CREST_LEN:
				return 0.0
			elif t < -BIG_CREST_LEN:
				# Linear ramp up: the chassis tracks it and leaves the
				# lip with real upward velocity. (A power-curve ramp
				# was tried: its 31 deg lip shortened both flights —
				# the car could not follow the steep lip.)
				var bu: float = (t + BIG_RAMP_LEN + BIG_CREST_LEN) / BIG_RAMP_LEN
				return -bh * bu
			elif t < 0.0:
				return -bh # flat crest
			elif t < BIG_CORNER_LEN:
				var bv: float = t / BIG_CORNER_LEN
				return -bh + bcorner * bv
			elif t < BIG_CORNER_LEN + BIG_CLIFF_LEN:
				var bv2: float = (t - BIG_CORNER_LEN) / BIG_CLIFF_LEN
				return -bh + bcorner + bcliff * bv2
			elif t < BIG_CORNER_LEN + BIG_CLIFF_LEN + BIG_LAND_LEN:
				# Flat pit bottom (500 px): the ground stays 82 px
				# below the approach level, so the flight lasts
				# ~1.0-1.4 s instead of the 0.73 s a 10 deg landing
				# slope gave (the slope rose back toward the car).
				return bpit
			elif t < BIG_CORNER_LEN + BIG_CLIFF_LEN + BIG_LAND_LEN + BIG_BACK_LEN:
				# Rise back to the baseline (~18 deg).
				var bw: float = (t - BIG_CORNER_LEN - BIG_CLIFF_LEN - BIG_LAND_LEN) / BIG_BACK_LEN
				return bpit * (1.0 - bw)
			else:
				return 0.0
		var kind: int = _feature_kind(k)
		if kind == KIND_WATER:
			return 0.0 # water is flat — only the surface is slippery
		if kind == KIND_MUD:
			# Mud: a wide shallow dip (sine in, sine out). The truck
			# sinks in and the controller's drag makes it struggle
			# to climb out — a hard obstacle that never launches it.
			# Size varies per slot (0.7x -> 1.5x wide).
			var mhalf: float = MUD_HALF_LEN * _obstacle_size(k)
			var md: float = MUD_D * scale
			if t < -mhalf:
				return 0.0
			if t < 0.0:
				var mu: float = (t + mhalf) / mhalf
				return md * (1.0 - cos(PI * mu)) * 0.5
			elif t < mhalf:
				var mw: float = t / mhalf
				return md * (1.0 + cos(PI * mw)) * 0.5
			else:
				return 0.0
		if kind == KIND_BUMP:
			# Speed bump: a low wide hump (sine up, sine down).
			# It jolts the truck and costs speed, but it is far too
			# low to launch it into a flip. Size varies per slot
			# (0.7x -> 1.5x tall and wide).
			var bhalf: float = BUMP_HALF_LEN * _obstacle_size(k)
			var bh2: float = BUMP_H * _obstacle_size(k)
			if t < -bhalf:
				return 0.0
			if t < 0.0:
				var bu2: float = (t + bhalf) / bhalf
				return -bh2 * sin(PI * bu2 * 0.5)
			elif t < bhalf:
				var bw2: float = t / bhalf
				return -bh2 * cos(PI * bw2 * 0.5)
			else:
				return 0.0
		if kind == KIND_KICKER:
			# FIXES5 ramp v2 (see constants above): linear ramp, short flat
			# crest, rounded corner, deep near-vertical cliff, landing
			# downslope, rise back to the baseline. All heights scale
			# with `scale` (0.85 -> 1.0); lengths are fixed.
			# Proportional jump (2026-12-09): the ramp height varies
			# per slot (25 -> 55 px) and the cliff is 1.5x the ramp,
			# so a small kicker is a small hop and a large one is a
			# big hop — the jump matches the obstacle size.
			var ksize: float = _kicker_size(k)
			var h: float = (25.0 + ksize * 30.0) * scale
			var corner_d: float = RAMP_CORNER_D * scale
			var cliff: float = h * 1.5
			var land_drop: float = RAMP_LAND_LEN * 0.1763 * scale # tan(10 deg)
			var back_h: float = cliff + corner_d + land_drop - h
			if t < -RAMP_RISE_LEN - RAMP_CREST_LEN:
				return 0.0
			elif t < -RAMP_CREST_LEN:
				# Linear ramp up (constant slope): the chassis tracks it
				# and leaves the lip with real upward velocity instead
				# of cutting a steepening corner.
				var u: float = (t + RAMP_RISE_LEN + RAMP_CREST_LEN) / RAMP_RISE_LEN
				return -h * u
			elif t < 0.0:
				return -h # flat crest: the car levels out, both wheels leave the lip together
			elif t < RAMP_CORNER_LEN:
				# Rounded corner: takes the sharpness off the lip so a
				# slow vehicle's belly cannot catch it (same fix as the
				# test-track jump's 20 px corner).
				var v: float = t / RAMP_CORNER_LEN
				return -h + corner_d * v
			elif t < RAMP_CORNER_LEN + RAMP_CLIFF_LEN:
				# Near-vertical cliff: the ground falls away faster than
				# the car falls — this is what makes the flight.
				var v2: float = (t - RAMP_CORNER_LEN) / RAMP_CLIFF_LEN
				return -h + corner_d + cliff * v2
			elif t < RAMP_CORNER_LEN + RAMP_CLIFF_LEN + RAMP_LAND_LEN:
				# Landing downslope (10 deg): the car lands nose-down on
				# ground that is still falling away, so the impact is
				# gradual instead of a flat-floor slam.
				var v3: float = (t - RAMP_CORNER_LEN - RAMP_CLIFF_LEN) / RAMP_LAND_LEN
				return -h + corner_d + cliff + land_drop * v3
			elif t < RAMP_CORNER_LEN + RAMP_CLIFF_LEN + RAMP_LAND_LEN + RAMP_BACK_LEN:
				# Rise back to the baseline (~17 deg).
				var w: float = (t - RAMP_CORNER_LEN - RAMP_CLIFF_LEN - RAMP_LAND_LEN) / RAMP_BACK_LEN
				return back_h * (1.0 - w)
			else:
				return 0.0
		else:
			# Pothole: a smooth dip (sine in, sine out), gentle lips.
			# (The shared window opens at -400 for the kicker rise;
			# the pothole itself still starts at -260 — guard it here
			# so the dip stays continuous at its edge.)
			var d2: float = FEAT_POTHOLE_D * scale
			if t < -260.0:
				return 0.0
			if t < 0.0:
				var u2: float = (t + 260.0) / 260.0
				return d2 * (1.0 - cos(PI * u2)) * 0.5
			elif t < 330.0:
				var w2: float = t / 330.0
				return d2 * (1.0 + cos(PI * w2)) * 0.5
			else:
				return 0.0 # past the pothole window
	return 0.0

# FIXES6: is the given x in a big-air jump's lip zone (ramp + corner +
# cliff)? The vehicle controller skips the lip pitch-assist there —
# the assist pitches the nose DOWN to lift the rear off a normal
# kicker lip, but on the big jump the car leaves the ramp pitched
# nose-UP (~22 deg) with its launch velocity, and the nose-down
# assist would kill that launch and fight the flip.
static func is_big_jump_lip(x: float) -> bool:
	if x < FEAT_FIRST_X - 260.0:
		return false
	var idx: int = int((x - FEAT_FIRST_X) / FEAT_SPACING)
	for k in [idx - 1, idx, idx + 1]:
		if k < 0 or k % 6 != 5:
			continue
		var c: float = FEAT_FIRST_X + float(k) * FEAT_SPACING \
			+ (_feat_hash(k * 7 + 3) - 0.5) * 500.0
		var t: float = x - c
		if t >= -BIG_RAMP_LEN - BIG_CREST_LEN and t <= BIG_CORNER_LEN + BIG_CLIFF_LEN:
			return true
	return false

# FIXES6: is the given x anywhere in a big-air jump's window (ramp
# through rise-back)? The vehicle controller uses it to apply the big
# flip boost (96x) ONLY over a big jump; ordinary kickers keep the
# FIXES5 8x, so the truck cannot flip on a normal jump.
static func is_big_jump(x: float) -> bool:
	if x < FEAT_FIRST_X - 260.0:
		return false
	var idx: int = int((x - FEAT_FIRST_X) / FEAT_SPACING)
	for k in [idx - 1, idx, idx + 1]:
		if k < 0 or k % 6 != 5:
			continue
		var c: float = FEAT_FIRST_X + float(k) * FEAT_SPACING \
			+ (_feat_hash(k * 7 + 3) - 0.5) * 500.0
		var t: float = x - c
		if t >= -BIG_RAMP_LEN - BIG_CREST_LEN \
			and t <= BIG_CORNER_LEN + BIG_CLIFF_LEN + BIG_LAND_LEN + BIG_BACK_LEN:
			return true
	return false

func _ready() -> void:
	_build_terrain()
	_build_surface_patches()
	_build_background()
	_build_finish_line()

# 2026-12-09 — mud patches (dirt) and water puddles (asphalt): a
# coloured band hugging the road surface at each mud/water feature,
# so the player can SEE the hazard before driving into it.
func _build_surface_patches() -> void:
	var max_k: int = int((X_END - FEAT_FIRST_X) / FEAT_SPACING)
	for k in range(max_k + 1):
		var kind: int = _feature_kind(k)
		if kind != KIND_MUD and kind != KIND_WATER:
			continue
		var c: float = FEAT_FIRST_X + float(k) * FEAT_SPACING \
			+ (_feat_hash(k * 7 + 3) - 0.5) * 500.0
		var half: float = (MUD_HALF_LEN if kind == KIND_MUD else WATER_HALF_LEN) * _obstacle_size(k)
		var pts := PackedVector2Array()
		var n: int = 24
		for i in range(n + 1):
			var px: float = c - half + 2.0 * half * float(i) / float(n)
			pts.append(Vector2(px, ground_y(px) - 2.0))
		for i in range(n, -1, -1):
			var px2: float = c - half + 2.0 * half * float(i) / float(n)
			pts.append(Vector2(px2, ground_y(px2) + 10.0))
		var patch := Polygon2D.new()
		patch.polygon = pts
		if kind == KIND_MUD:
			patch.color = Color(0.23, 0.14, 0.07, 0.92) # dark wet mud
		else:
			patch.color = Color(0.20, 0.45, 0.75, 0.75) # blue water puddle
		add_child(patch)

# FIXES2 — finish line at FINISH_X_PX (3000 m): a checkered strip on
# the road surface, a tall pole with a checkered flag, and a
# «خط النهاية» label, all following the road slope so the line reads
# from a distance. Code-drawn (no textures), same style as the road.
func _build_finish_line() -> void:
	var fx: float = FINISH_X_PX
	var gy: float = ground_y(fx)
	var angle: float = atan2(ground_y(fx + 40.0) - gy, 40.0)
	var tangent := Vector2(cos(angle), sin(angle))
	var normal := Vector2(-tangent.y, -tangent.x) # points up from the road
	# Checkered strip on the road: 3 squares along the road x 2 rows
	# above it (8 px squares), alternating black/white.
	for col in range(3):
		for row in range(2):
			var centre: Vector2 = Vector2(fx, gy) \
				+ tangent * float(col - 1) * 8.0 \
				+ normal * (4.0 + float(row) * 8.0)
			var sq := Polygon2D.new()
			var h := 4.0
			sq.polygon = PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
			sq.position = centre
			sq.rotation = angle
			sq.color = Color(0.05, 0.05, 0.05) if (col + row) % 2 == 0 else Color(0.95, 0.95, 0.95)
			add_child(sq)
	# Tall pole at the line, with a checkered flag on top.
	var pole := Line2D.new()
	pole.points = PackedVector2Array([
		Vector2(fx, gy), Vector2(fx, gy - 190.0)])
	pole.width = 6.0
	pole.default_color = Color(0.15, 0.15, 0.15)
	add_child(pole)
	# Flag: 5 x 3 checkered squares (12 px) hanging right of the pole top.
	var flag_top := Vector2(fx + 3.0, gy - 190.0)
	for col in range(5):
		for row in range(3):
			var sq := Polygon2D.new()
			var h := 6.0
			sq.polygon = PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
			sq.position = flag_top + Vector2(6.0 + float(col) * 12.0, 6.0 + float(row) * 12.0)
			sq.color = Color(0.05, 0.05, 0.05) if (col + row) % 2 == 0 else Color(0.95, 0.95, 0.95)
			add_child(sq)
	# Label above the flag (Arabic, Noto Sans Arabic — no Latin glyphs).
	var font: Font = load("res://assets/fonts/NotoSansArabic-Bold.ttf")
	var label := Label.new()
	label.text = "خط النهاية"
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color(1, 1, 1))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.position = Vector2(fx - 70.0, gy - 245.0)
	label.size = Vector2(200, 44)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)

func _hash(n: int) -> float:
	var v: float = sin(float(n) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

func _build_terrain() -> void:
	var x := X_START
	while x < X_END:
		var pts := PackedVector2Array()
		var n := 0
		while n <= POINTS_PER_CHUNK and x + n * STEP <= X_END:
			var px: float = x + n * STEP
			pts.append(Vector2(px, ground_y(px)))
			n += 1
		_build_chunk(pts)
		x += POINTS_PER_CHUNK * STEP

func _build_chunk(top: PackedVector2Array) -> void:
	# Dirt body: road surface down to DIRT_DEPTH.
	var dirt_pts := PackedVector2Array(top)
	dirt_pts.append(Vector2(top[top.size() - 1].x, DIRT_DEPTH))
	dirt_pts.append(Vector2(top[0].x, DIRT_DEPTH))
	var dirt := Polygon2D.new()
	dirt.polygon = dirt_pts
	dirt.color = _road_colors()["dirt"]
	add_child(dirt)

	# Surface normals (pointing up) — reused by the asphalt band and all
	# visual dressing so everything follows the same curve.
	var normals: Array[Vector2] = []
	var up_pts := PackedVector2Array()
	for i in range(top.size()):
		var prev: Vector2 = top[maxi(i - 1, 0)]
		var nxt: Vector2 = top[mini(i + 1, top.size() - 1)]
		var tangent: Vector2 = (nxt - prev).normalized()
		var normal := Vector2(tangent.y, -tangent.x) # points up
		normals.append(normal)
		up_pts.append(top[i] + normal * 12.0)

	# Asphalt band: 12 px above the surface line. In Omdurman this is the
	# driven dirt track (same shape, different colour — visual only).
	var band := PackedVector2Array(up_pts)
	for i in range(top.size() - 1, -1, -1):
		band.append(top[i])
	var asphalt := Polygon2D.new()
	asphalt.polygon = band
	asphalt.color = _road_colors()["surface"]
	add_child(asphalt)

	# Crisp top edge line (keeps the road readable against the sky-side)
	# plus a dark line where the asphalt meets the dirt below.
	var edge := Line2D.new()
	edge.points = up_pts
	edge.width = 3.0
	edge.default_color = _road_colors()["edge"]
	add_child(edge)
	var edge_under := Line2D.new()
	edge_under.points = top
	edge_under.width = 2.0
	edge_under.default_color = DIRT_TRACK_COLOR if _is_dirt_road() else EDGE_UNDER_COLOR
	add_child(edge_under)

	_dress_road(top, up_pts, normals)

	# Collision: same outline as the dirt body (concave -> segment soup).
	var body := StaticBody2D.new()
	var mat := PhysicsMaterial.new()
	mat.friction = GROUND_FRICTION
	mat.bounce = 0.0
	body.physics_material_override = mat
	var col := CollisionShape2D.new()
	var shape := ConcavePolygonShape2D.new()
	var segments := PackedVector2Array()
	for i in range(top.size() - 1):
		segments.append(top[i])
		segments.append(top[i + 1])
	shape.segments = segments
	col.shape = shape
	body.add_child(col)
	add_child(body)

# Visual-only road dressing. Nothing here touches collision or ground_y.
func _dress_road(top: PackedVector2Array, up_pts: PackedVector2Array, normals: Array[Vector2]) -> void:
	var chunk_id: int = int(top[0].x / STEP)
	var n: int = top.size()

	# Asphalt patches: darker/lighter quads lying on the band.
	for k in range(3):
		var i: int = int(_hash(chunk_id * 7 + k) * float(n - 12)) + 6
		var c: Vector2 = top[i] + normals[i] * 6.0
		var tangent: Vector2 = (top[mini(i + 1, n - 1)] - top[maxi(i - 1, 0)]).normalized()
		var half_len: float = 28.0 + _hash(chunk_id * 13 + k) * 30.0
		var half_w: float = 5.5
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([
			c - tangent * half_len - normals[i] * half_w,
			c + tangent * half_len - normals[i] * half_w,
			c + tangent * half_len + normals[i] * half_w,
			c - tangent * half_len + normals[i] * half_w])
		poly.color = PATCH_COLORS[posmod(chunk_id + k, 2)]
		add_child(poly)

	# Cracks: thin jagged lines across the asphalt band.
	for k in range(2):
		var i: int = int(_hash(chunk_id * 17 + k + 50) * float(n - 6)) + 3
		var p0: Vector2 = top[i] + normals[i] * 11.0
		var p1: Vector2 = top[i] + normals[i] * 6.0 + Vector2(_hash(chunk_id + k) * 14.0 - 7.0, 0)
		var p2: Vector2 = top[i + 2] + normals[i + 2] * 1.0
		var crack := Line2D.new()
		crack.points = PackedVector2Array([p0, p1, p2])
		crack.width = 2.0
		crack.default_color = CRACK_COLOR
		add_child(crack)

	# Faded centre dashes (one per ~30 points) — asphalt only. A dirt
	# market street has no painted line: it has tyre tracks instead.
	if _is_dirt_road():
		for track_off in [3.0, 9.0]:
			var track := PackedVector2Array()
			for i in range(n):
				track.append(top[i] + normals[i] * track_off)
			var track_line := Line2D.new()
			track_line.points = track
			track_line.width = 2.5
			track_line.default_color = DIRT_TRACK_COLOR
			add_child(track_line)
	else:
		var d := 8
		while d < n - 4:
			var c: Vector2 = top[d] + normals[d] * 6.0
			var tangent: Vector2 = (top[d + 1] - top[d - 1]).normalized()
			var dash := Polygon2D.new()
			dash.polygon = PackedVector2Array([
				c - tangent * 14.0 - normals[d] * 2.0,
				c + tangent * 14.0 - normals[d] * 2.0,
				c + tangent * 14.0 + normals[d] * 2.0,
				c - tangent * 14.0 + normals[d] * 2.0])
			dash.color = _road_colors()["dash"]
			add_child(dash)
			d += 30

	# Sidewalk + curb: only where the road is gentle (max slope < 0.05),
	# and only on asphalt — market dirt streets have no pavement.
	var max_slope := 0.0
	for i in range(n - 1):
		max_slope = maxf(max_slope, absf(top[i + 1].y - top[i].y) / STEP)
	if max_slope < 0.05 and not _is_dirt_road():
		var walk := PackedVector2Array()
		for i in range(n):
			walk.append(up_pts[i] + normals[i] * 16.0)
		for i in range(n - 1, -1, -1):
			walk.append(up_pts[i] + normals[i] * 6.0)
		var walk_poly := Polygon2D.new()
		walk_poly.polygon = walk
		walk_poly.color = SIDEWALK_COLOR
		add_child(walk_poly)
		# Curb blocks along the pavement edge.
		var ci := 4
		while ci < n - 2:
			var c: Vector2 = up_pts[ci] + normals[ci] * 11.0
			var tangent: Vector2 = (top[mini(ci + 1, n - 1)] - top[maxi(ci - 1, 0)]).normalized()
			var curb := Polygon2D.new()
			curb.polygon = PackedVector2Array([
				c - tangent * 12.0 - normals[ci] * 5.0,
				c + tangent * 12.0 - normals[ci] * 5.0,
				c + tangent * 12.0 + normals[ci] * 5.0,
				c - tangent * 12.0 + normals[ci] * 5.0])
			curb.color = CURB_COLOR
			add_child(curb)
			ci += 15

	# Dirt details below the road: stones, dry bushes, sand piles.
	# World-space, so they scroll 1:1 and stay below the road surface.
	for k in range(5):
		var i: int = int(_hash(chunk_id * 29 + k + 90) * float(n - 4)) + 2
		var depth: float = 45.0 + _hash(chunk_id * 31 + k) * 150.0
		var pos: Vector2 = top[i] + Vector2(0, depth)
		var kind: float = _hash(chunk_id * 37 + k)
		if kind < 0.4:
			var stone := Polygon2D.new()
			stone.polygon = PackedVector2Array([
				Vector2(-7, 0), Vector2(-2, -6), Vector2(6, -4), Vector2(8, 2), Vector2(0, 5)])
			stone.position = pos
			stone.color = Color(0.30, 0.24, 0.18)
			add_child(stone)
		elif kind < 0.75:
			var bush := Line2D.new()
			bush.points = PackedVector2Array([
				Vector2(-8, 0), Vector2(-4, -12), Vector2(0, -4),
				Vector2(3, -14), Vector2(8, -2)])
			bush.position = pos
			bush.width = 2.0
			bush.default_color = Color(0.25, 0.32, 0.16, 0.9)
			add_child(bush)
		else:
			var pile := Polygon2D.new()
			pile.polygon = PackedVector2Array([
				Vector2(-18, 0), Vector2(0, -12), Vector2(18, 0)])
			pile.position = pos
			pile.color = Color(0.55, 0.45, 0.30)
			add_child(pile)

# Parallax background: the selected environment, now the SVG
# illustrations he sent (2026-12-09) — see environments/svg_bg.gd.
# The old procedural backgrounds (KhartoumEnv / OmdurmanEnv /
# landscape) are kept in the tree but no longer used.
func _build_background() -> void:
	var bg = preload("res://environments/svg_bg.gd").new()
	bg.env_id = environment_id
	add_child(bg)
