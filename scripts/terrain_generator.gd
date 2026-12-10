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

const STEP := 16.0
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

# ------------------------------------------------------------------
# HCR MODE (2026-12-10, his order: «خلي اللعبة نفس Hill Climb»).
# true  = Hill Climb Racing style road: ONE continuous procedural hill
#         profile whose height and steepness grow with distance, plus
#         small rounded bumps late on. No pits, cliffs, mud, water, oil,
#         washboard, boost pads or big-jump ramp. Hills ARE the obstacle,
#         and the air time comes from steep crests, like the original.
# false = the previous street layout (all the old features, untouched).
# ------------------------------------------------------------------
const HCR_MODE := true
const HCR_FLAT_START_X := 600.0      # flat until here (~20 m)
const HCR_FADE_IN_PX := 1800.0       # hills fade in over this length
const HCR_DIFFICULTY_LEN_PX := 89400.0 # distance over which difficulty rises 0 -> 1 (to ~3000 m)
const HCR_SCALE_START := 0.36        # hill scale at the start (was 0.30 — he said the cars cross too easily)
const HCR_SCALE_GAIN := 0.70         # extra scale reached by the finish (was 0.62)
const HCR_BUMP_FIRST_X := 6000.0     # first small bump (~200 m)
const HCR_BUMP_SPACING := 1250.0     # one slot per ~42 m, ~55% of slots hold a bump
# 2026-12-10 harder pass (his: «السيارات تتخطى العقبات والمرتفعات بسهولة»):
# RIDGES = steep mesa-like climbs (rise 25 deg, plateau, then a 34 deg
# drop-off that launches the truck); ROCKS = solid boulders on the road.
const HCR_RIDGE_FIRST_X := 9000.0    # first ridge (~300 m)
const HCR_RIDGE_SPACING := 3000.0    # one slot per ~100 m, 75% hold a ridge
const HCR_ROCK_FIRST_X := 4500.0     # first boulder (~150 m)
const HCR_ROCK_SPACING := 700.0      # one slot per ~23 m; chance rises 25% -> 65%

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
	if HCR_MODE:
		return _hcr_ground_y(x)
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
	return y * blend * factor * 1.12 + _feature_at(x) # 2026-12-10 build-25: his order after build-24 was hills/heights MUCH harder («المرتفعات والحفر اجعلها اصعععب اصععب»), so the rolling-hill multiplier rises 1.05 -> 1.12 (1.35/150, 1.25/135, 1.20/130 and 1.15/120 were tried first; each beached the finish driver on a big-jump lip/pit exit). This intentionally supersedes the build-21 caution; the real-tank finish test is the guardrail.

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
const FEAT_SPACING := 650.0 # ~22 m between features (was 780 — his «زود عقبات», 2026-12-09: more obstacles, closer together)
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
const RAMP_RISE_LEN := 120.0 # linear ramp length (px) — build-25: 200 -> 250, gentler launch angle into the deeper pit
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
const MUD_HALF_LEN := 270.0 # mud patch half-length (px) — 400 px wide
const WATER_HALF_LEN := 240.0 # water puddle half-length (px) — 350 px wide, flat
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
const SURF_SAND := 3
const SURF_ROCK := 4
const SURF_BOOST := 5 # speed boost pad (green chevrons)
const SURF_SLICK := 6 # oil slick (2026-12-10): low grip, truck slides
const KIND_SAND := 7
const KIND_ROCK := 8
const KIND_HILL := 9
const KIND_BRIDGE := 10
const KIND_BOOST := 11 # speed boost pad (green chevrons, flat road + burst)
const KIND_SLICK := 12 # oil slick (2026-12-10): dark patch, flat road, tyres lose grip — the truck slides (weak drive + weak brakes), no speed cap, no trap
const KIND_WASHBOARD := 13 # washboard bumps (2026-12-10): rapid small bumps that shake the truck and scrub speed — a suspension-control test, not a launch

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
const BIG_RAMP_H := 80.0 # big-air ramp rise (px) — build-25 lowers it 95 -> 80 and lengthens the ramp below so the much harder hills do not tip the truck nose-up/beach it on the lip; the deeper cliff keeps the pit itself harder.
const BIG_RAMP_LEN := 250.0 # linear ramp length (px) — build-25: 200 -> 250, gentler launch angle into the deeper pit
const BIG_CREST_LEN := 0.0 # NO flat crest - the ramp runs straight to the lip: a 60 px crest let the car level out and killed its upward launch velocity, and the car left the lip pitched nose-down. With no crest the car leaves the ramp pitched nose-up (~22 deg) with its vy intact, which is the flip launch.
const BIG_CORNER_LEN := 20.0 # rounded lip corner (px)
const BIG_CORNER_D := 12.0 # corner drop (px)
const BIG_CLIFF_LEN := 40.0 # near-vertical cliff length (px)
const BIG_CLIFF_D := 285.0 # 2026-12-10 build-25: pits MUCH harder by his order — cliff drop 240 -> 285 px (with the 80 px ramp, pit bottom ~197 px below approach; deeper/steeper trials beached the finish driver). This was the old trap depth, so the exit below is tuned/tested explicitly; if the finish driver beaches, ease the exit first.
const BIG_LAND_LEN := 300.0 # flat pit bottom (px)
const BIG_BACK_LEN := 600.0 # 2026-12-10 build-25: rise-back lengthened 550 -> 600 px to keep the much deeper pit climbable; because the pit is 40 px deeper, the smoothstep exit is still steeper at its maximum than build-24 and a bad landing costs more time/fuel.

# HCR road profile. Four incommensurate sine waves (long swell, main
# hills, small rolls, texture) give endless non-repeating terrain; the
# whole sum is scaled by a difficulty factor that climbs with distance,
# so the first ~300 m are gentle (max ~14 deg) and the last stretch is
# steep (p99 ~35 deg). Measured in Python from this same formula.
static func _hcr_ground_y(x: float) -> float:
	var d: float = clampf((x - HCR_FLAT_START_X) / HCR_DIFFICULTY_LEN_PX, 0.0, 1.0)
	var scale: float = HCR_SCALE_START + HCR_SCALE_GAIN * pow(d, 0.85)
	var y: float = 300.0 * sin(x * 0.00085 + 1.1) \
		+ 175.0 * sin(x * 0.00185 + 2.3) \
		+ 62.0 * sin(x * 0.00390 + 0.4) \
		+ 15.0 * sin(x * 0.00900 + 1.7)
	y *= scale
	y *= smoothstep(0.0, 1.0, (x - HCR_FLAT_START_X) / HCR_FADE_IN_PX)
	return y + _hcr_bump_at(x) + _hcr_ridge_at(x)

# Small rounded humps (rocks / road bumps) — the only discrete obstacle
# in HCR mode. Height 12-28 px, 180-320 px wide, growing a little with
# distance; max local slope ~26 deg so they jolt the truck but never act
# as a wall. Windows never overlap (spacing 1250 +- 250 vs half <= 160).
static func _hcr_bump_at(x: float) -> float:
	if x < HCR_BUMP_FIRST_X:
		return 0.0
	var idx: int = int(round((x - HCR_BUMP_FIRST_X) / HCR_BUMP_SPACING))
	var result := 0.0
	for k in range(maxi(0, idx - 1), idx + 2):
		if _feat_hash(k * 31 + 7) < 0.45:
			continue
		var c: float = HCR_BUMP_FIRST_X + float(k) * HCR_BUMP_SPACING \
			+ (_feat_hash(k * 17 + 3) - 0.5) * 500.0
		var half: float = 90.0 + 70.0 * _feat_hash(k * 23 + 9)
		var u: float = (x - c) / half
		if absf(u) >= 1.0:
			continue
		var env: float = (1.0 + cos(PI * u)) * 0.5
		var grow: float = 0.5 + 0.5 * clampf((c - HCR_BUMP_FIRST_X) / 80000.0, 0.0, 1.0)
		var h: float = (12.0 + 16.0 * _feat_hash(k * 29 + 1)) * grow
		result -= h * env # negative y = raised
	return result

# Ridge: smoothstep rise over 3.8x its height (<= ~15 deg), a plateau,
# then a smoothstep drop over 3.4x its height (<= ~17 deg). Build-29
# (his order: the car must not fly so high the ground disappears):
# height and drop softened from 110-250 px / 34 deg, so a ridge is a
# modest hop, not a launch. Window <= ~1650 px, slot spacing 3000 px.
static func _hcr_ridge_at(x: float) -> float:
	if x < HCR_RIDGE_FIRST_X - 300.0:
		return 0.0
	var idx: int = int(floor((x - HCR_RIDGE_FIRST_X) / HCR_RIDGE_SPACING))
	var result := 0.0
	for k in range(maxi(0, idx - 1), idx + 2):
		if _feat_hash(k * 41 + 5) < 0.25:
			continue
		var c: float = HCR_RIDGE_FIRST_X + float(k) * HCR_RIDGE_SPACING \
			+ (_feat_hash(k * 13 + 8) - 0.5) * 500.0
		var d: float = clampf((c - HCR_FLAT_START_X) / HCR_DIFFICULTY_LEN_PX, 0.0, 1.0)
		var hgt: float = (75.0 + 85.0 * _feat_hash(k * 37 + 2)) * (0.62 + 0.45 * d)
		var l1: float = hgt * 3.8
		var plat: float = 150.0 + 250.0 * _feat_hash(k * 11 + 4)
		var l2: float = hgt * 3.4
		result += hgt * (smoothstep(0.0, 1.0, (x - c) / l1) \
			- smoothstep(0.0, 1.0, (x - (c + l1 + plat)) / l2))
	return -result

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
	if HCR_MODE:
		return KIND_FLAT # the old feature slots are all empty in HCR mode
	# 2026-12-09 (reasonable difficulty) — BIG JUMP restored: one
	# dedicated flip launch every 24 slots (k % 24 == 11, first at
	# k=11, centre ~9980 px / ~333 m), with flat runway slots before
	# it (k % 24 == 8, 9, 10 — three slots, ~78 m, so the truck can
	# build speed; two were not enough, the truck arrived at ~27 km/h
	# and the steep ramp tipped it over backward) and a flat exit
	# after it (k % 24 == 12), so the truck can settle, build speed,
	# launch cleanly and land safely. This is the build-17 flip jump
	# (ramp 85 px, cliff 320 px, flat pit ~1.4 s of air) — without it
	# there is no long-airtime launch, and no air spin can complete
	# a 360 on a regular kicker's short hop. The runway slots are
	# flat so a normal feature never launches the truck off the
	# jump's tail.
	if k % 24 == 11:
		return KIND_BIGJUMP
	# 2026-12-09 (harder + more exciting): 4-slot runway (was 3) —
	# spacing tightened to 650 px, so 3 slots is only ~65 m; the truck
	# needs ~80 m to arrive at the steep ramp fast enough to launch
	# instead of tipping over backward (build-21 fix).
	if k % 24 == 7 or k % 24 == 8 or k % 24 == 9 or k % 24 == 10:
		return KIND_FLAT
	# Speed boost pads (new fun): green chevrons on FLAT ground.
	# They sat just after the big hills (k % 24 == 4, 16) first,
	# but the truck crested the hill, hit the boost while still
	# unsettled, and launched into an accidental flip in the 8 s
	# autotest (flips=1, 370-425 deg) — the boost is too close to
	# the crest. So they move to flat spots: k % 24 == 12 (the
	# flat exit after the big jump — the boost powers the truck
	# out of the pit and up to speed) and k % 24 == 18 (a bridge
	# slot, flat). 2 per 24 slots.
	if k % 24 == 12 or k % 24 == 18:
		return KIND_BOOST
	# 2026-12-10 — OIL SLICKS: 2 per 24 slots on flat spots
	# (k%24==0 was the plainest bump, k%24==19 was a kicker).
	# Flat road with a grip penalty — the truck slides, never traps.
	if k % 24 == 0 or k % 24 == 19:
		return KIND_SLICK
	# 2026-12-10 — WASHBOARD: 1 per 24 slots (k%24==13 was a
	# mud/water slot; mud is frequent enough to spare one). After
	# 1500 m (late game) the sand slot k%24==5 becomes a second
	# washboard — the extra obstacle per stretch in the late game.
	if k % 24 == 13:
		return KIND_WASHBOARD
	if k % 24 == 5 and _center(k) > 45000.0:
		return KIND_WASHBOARD
	match k % 12:
		0: return KIND_BUMP
		1, 8: return KIND_MUD if _is_dirt_road() else KIND_WATER
		# 2026-12-09: slots 2 and 9 are now mud/water instead of
		# potholes (harder mix — potholes were the plainest feature).
		2, 9: return KIND_MUD if _is_dirt_road() else KIND_WATER
		3, 10: return KIND_HILL
		4, 11: return KIND_ROCK
		5: return KIND_SAND
		6: return KIND_BRIDGE
		_: return KIND_KICKER

static func _center(k: int) -> float:
	return FEAT_FIRST_X + float(k) * FEAT_SPACING + (_feat_hash(k * 7 + 3) - 0.5) * 100.0

static func _difficulty(k: int) -> float:
	# 2026-12-09 (reasonable difficulty): stronger ramp — the start is
	# gentle (0.70) and it gets clearly harder after ~1500 m (k~56),
	# up to 1.05 at k>=100 (~2600 m). Was 0.75 -> 1.00 (build-20);
	# 1.10 was tried first but the finish test went flaky (one run
	# stalled at 2845 m in 300 s — the late obstacles were too deep
	# for the 12 m/s top speed), so the cap is 1.05 for a safe margin.
	return 0.70 + 0.35 * clampf(float(k) / 100.0, 0.0, 1.0)

static func _half(k: int) -> float:
	# 2026-12-10 (difficulty progression): after 1500 m
	# (x > 45000 px) mud/water patches are 30% wider — the slow
	# zones last longer in the late game.
	var h: float = 285.0 + 45.0 * _feat_hash(k * 19 + 11)
	var kind: int = _feature_kind(k)
	if (kind == KIND_MUD or kind == KIND_WATER) and _center(k) > 45000.0:
		h *= 1.3
	return h

# 2026-12-10 (difficulty progression): late-game multiplier.
# 1.0 for the first 1500 m (x < 45000 px, learnable early game),
# ramping to 1.25 by the finish — mud/water/hill amplitudes grow,
# so the late game punishes careless driving. Kept modest: the
# base difficulty ramp already caps at 1.05, and this stacks to
# ~1.3x on the late features, not on the whole road.
static func _late_mult(x: float) -> float:
	return 1.0 + 0.25 * clampf((x - 45000.0) / 45000.0, 0.0, 1.0)

static func surface_at(x: float) -> int:
	if HCR_MODE:
		return SURF_NORMAL # no mud / water / oil / boost surfaces in HCR mode
	var idx: int = int(round((x - FEAT_FIRST_X) / FEAT_SPACING))
	for k in range(maxi(0, idx - 1), idx + 2):
		if absf(x - _center(k)) > _half(k):
			continue
		match _feature_kind(k):
			KIND_MUD: return SURF_MUD
			KIND_WATER: return SURF_WATER
			KIND_SAND: return SURF_SAND
			KIND_BOOST: return SURF_BOOST
			KIND_SLICK: return SURF_SLICK
			KIND_ROCK, KIND_BRIDGE, KIND_BUMP, KIND_POTHOLE: return SURF_ROCK
	return SURF_NORMAL

# Big-air jump shape (restored from build-17, 2026-12-09): a linear
# ramp up to the lip, a rounded corner, a near-vertical cliff into a
# long flat pit, then a gentle rise back to the baseline. The pit
# bottom sits ~192 px below the approach level, so the flight lasts
# ~1.4 s — long enough for a full 360 flip at a moderate air spin.
# t is the distance past the jump centre (the lip is at t=0).
static func _big_jump_at(x: float, k: int) -> float:
	var c: float = _center(k)
	var t: float = x - c
	var scale: float = clampf((c - 600.0) / 800.0, 0.85, 1.0)
	var bh: float = BIG_RAMP_H * scale
	var bcorner: float = BIG_CORNER_D * scale
	var bcliff: float = BIG_CLIFF_D * scale
	var bpit: float = -bh + bcorner + bcliff # pit bottom (px below the approach level)
	if t < -BIG_RAMP_LEN - BIG_CREST_LEN:
		return 0.0
	elif t < -BIG_CREST_LEN:
		# Linear ramp up: the chassis tracks it and leaves the lip
		# with real upward velocity, pitched nose-up (~22 deg).
		var bu: float = (t + BIG_RAMP_LEN + BIG_CREST_LEN) / BIG_RAMP_LEN
		return -bh * bu
	elif t < 0.0:
		return -bh # flat crest (BIG_CREST_LEN is 0 — no crest)
	elif t < BIG_CORNER_LEN:
		var bv: float = t / BIG_CORNER_LEN
		return -bh + bcorner * bv
	elif t < BIG_CORNER_LEN + BIG_CLIFF_LEN:
		var bv2: float = (t - BIG_CORNER_LEN) / BIG_CLIFF_LEN
		return -bh + bcorner + bcliff * bv2
	elif t < BIG_CORNER_LEN + BIG_CLIFF_LEN + BIG_LAND_LEN:
		return bpit # flat pit bottom — the flight lasts ~1.4 s
	elif t < BIG_CORNER_LEN + BIG_CLIFF_LEN + BIG_LAND_LEN + BIG_BACK_LEN:
		# Rise back to the baseline — SMOOTHSTEP, not linear.
		# A linear rise meets the flat pit with a sharp convex corner,
		# and the truck's belly high-centres on it (wheels in the air,
		# chassis on the corner, stuck at ~1340 m, fuel burned out
		# while stuck — the finish test failed there 5 times).
		# Smoothstep starts flat (no corner for the belly to catch)
		# and steepens in the middle, so the truck rolls out of the
		# pit instead of beaching on the edge.
		var bw: float = (t - BIG_CORNER_LEN - BIG_CLIFF_LEN - BIG_LAND_LEN) / BIG_BACK_LEN
		var s: float = bw * bw * (3.0 - 2.0 * bw)
		return bpit * (1.0 - s)
	else:
		return 0.0

static func _feature_at(x: float) -> float:
	var idx: int = int(round((x - FEAT_FIRST_X) / FEAT_SPACING))
	var result := 0.0
	for k in range(maxi(0, idx - 1), idx + 2):
		# Big jump: its own ramp/cliff/pit shape (not an envelope
		# bump). Runway/exit slots are flat and contribute nothing.
		var fkind: int = _feature_kind(k)
		if fkind == KIND_BIGJUMP:
			result += _big_jump_at(x, k)
			continue
		if fkind == KIND_FLAT:
			continue
		# Boost pads are flat road (the burst is the effect, not a shape).
		if fkind == KIND_BOOST:
			continue
		# Oil slicks are flat road (the grip loss is the effect).
		if fkind == KIND_SLICK:
			continue
		var u: float = (x - _center(k)) / _half(k)
		if absf(u) >= 1.0:
			continue
		var envelope: float = (1.0 + cos(PI * u)) * 0.5
		var d: float = _difficulty(k) * (0.85 + 0.30 * _feat_hash(k * 13 + 2))
		var lm: float = _late_mult(x)
		match fkind:
			KIND_MUD: result += 38.0 * d * envelope * lm
			KIND_WATER: result += 20.0 * d * envelope * lm
			KIND_POTHOLE: result += 120.0 * d * envelope
			KIND_HILL: result -= 115.0 * d * envelope * lm # 2026-12-10 build-25: hill features deepened 100 -> 115 (150/135/130/120 were tried with steeper rolling hills and beached the finish driver on big-jump lips) by his «اصعععب اصععب» order; combined with rolling hills x1.12 for much taller/steeper climbs.
			KIND_SAND: result += 30.0 * d * envelope
			KIND_ROCK: result -= 12.0 * d * envelope * (0.55 + 0.45 * cos(u * PI * 4.0))
			KIND_BRIDGE: result -= 30.0 * d * envelope + 3.0 * envelope * cos(u * PI * 8.0)
			KIND_KICKER: result -= 42.0 * d * envelope
			# Washboard: rapid small bumps (10 cycles across the
			# ~600 px feature = ~60 px wavelength, 12 px amplitude).
			# Shakes the truck and scrubs speed; too small to launch
			# it. The envelope keeps the ends smooth.
			KIND_WASHBOARD: result += 12.0 * d * envelope * sin(u * PI * 10.0)
			_: result -= 24.0 * d * envelope
	return result

static func is_big_jump_lip(x: float) -> bool:
	return is_big_jump(x)

static func is_big_jump(x: float) -> bool:
	var k: int = int(round((x - FEAT_FIRST_X) / FEAT_SPACING))
	return k >= 0 and _feature_kind(k) == KIND_BIGJUMP

func _ready() -> void:
	_build_terrain()
	_build_surface_patches()
	_build_boost_pads()
	_build_warning_signs()
	_build_rocks()
	_build_background()
	_build_finish_line()

# HCR mode boulders: solid StaticBody2D rocks (convex polygon) standing
# on the road. Height 26-64 px (the wheel radius is ~40 px), more frequent
# and bigger with distance, never on a steep slope, never near a fuel can.
# Some come as a pair with a smaller second rock ~150 px later.
func _build_rocks() -> void:
	if not HCR_MODE:
		return
	var keep_clear: Array[float] = []
	# Build-27 merge: keep rocks clear of the actual build-26 HCR can grid,
	# not the zip's older build-25 grid.
	for dm in CollectiblesManager.FUEL_DISTANCES_HCR_M:
		keep_clear.append(float(dm) / METERS_PER_PX)
	var max_k: int = int((FINISH_X_PX - 1500.0 - HCR_ROCK_FIRST_X) / HCR_ROCK_SPACING)
	for k in range(max_k + 1):
		var d: float = clampf((HCR_ROCK_FIRST_X + float(k) * HCR_ROCK_SPACING - HCR_FLAT_START_X) / HCR_DIFFICULTY_LEN_PX, 0.0, 1.0)
		if _feat_hash(k * 53 + 9) > 0.25 + 0.40 * d:
			continue
		var x: float = HCR_ROCK_FIRST_X + float(k) * HCR_ROCK_SPACING + (_feat_hash(k * 59 + 2) - 0.5) * 300.0
		var near_can := false
		for cx in keep_clear:
			if absf(x - cx) < 350.0:
				near_can = true
		if near_can:
			continue
		var slope: float = (ground_y(x + 60.0) - ground_y(x - 60.0)) / 120.0
		if absf(slope) > 0.42:
			continue
		var w: float = 90.0 + 70.0 * _feat_hash(k * 61 + 4)
		var h: float = (26.0 + 26.0 * _feat_hash(k * 67 + 6)) * (0.8 + 0.4 * d)
		_add_rock(x, w, minf(h, 64.0))
		if _feat_hash(k * 71 + 1) > 0.72:
			var x2: float = x + 150.0 + 40.0 * _feat_hash(k * 73 + 3)
			if absf((ground_y(x2 + 60.0) - ground_y(x2 - 60.0)) / 120.0) <= 0.42:
				_add_rock(x2, w * 0.7, minf(h * 0.75, 64.0))

func _add_rock(x: float, w: float, h: float) -> void:
	var gy: float = ground_y(x)
	var pts := PackedVector2Array([
		Vector2(-w * 0.5, 0.0), Vector2(-w * 0.35, -h * 0.8), Vector2(-w * 0.1, -h),
		Vector2(w * 0.25, -h * 0.9), Vector2(w * 0.5, 0.0),
		Vector2(w * 0.5, 16.0), Vector2(-w * 0.5, 16.0)])
	var body := StaticBody2D.new()
	body.name = "HCRRock"
	body.add_to_group("hcr_rocks") # build-28: rock-hit sound/dust/shake
	body.position = Vector2(x, gy)
	body.rotation = atan2(ground_y(x + w * 0.5) - ground_y(x - w * 0.5), w)
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	mat.bounce = 0.0
	body.physics_material_override = mat
	var col := CollisionShape2D.new()
	var shape := ConvexPolygonShape2D.new()
	shape.points = pts
	col.shape = shape
	body.add_child(col)
	var vis := Polygon2D.new()
	vis.polygon = pts
	vis.color = Color(0.40, 0.38, 0.36)
	body.add_child(vis)
	var hl := Polygon2D.new()
	hl.polygon = PackedVector2Array([
		pts[1], pts[2], pts[3], Vector2(w * 0.2, -h * 0.55), Vector2(-w * 0.25, -h * 0.5)])
	hl.color = Color(0.55, 0.53, 0.50)
	body.add_child(hl)
	add_child(body)

# 2026-12-09 — mud patches (dirt) and water puddles (asphalt): a
# coloured band hugging the road surface at each mud/water feature,
# so the player can SEE the hazard before driving into it.
func _build_surface_patches() -> void:
	var max_k: int = int((X_END - FEAT_FIRST_X) / FEAT_SPACING)
	for k in range(max_k + 1):
		var kind: int = _feature_kind(k)
		if kind not in [KIND_MUD, KIND_WATER, KIND_SAND, KIND_ROCK, KIND_BRIDGE, KIND_SLICK, KIND_WASHBOARD]:
			continue
		var c: float = _center(k)
		var half: float = _half(k)
		var pts := PackedVector2Array()
		var n: int = 24
		for i in range(n + 1):
			var px: float = c - half + 2.0 * half * float(i) / float(n)
			pts.append(Vector2(px, ground_y(px) - 2.0))
		for i in range(n, -1, -1):
			var px2: float = c - half + 2.0 * half * float(i) / float(n)
			pts.append(Vector2(px2, ground_y(px2) + 20.0))
		var patch := Polygon2D.new()
		patch.polygon = pts
		if kind == KIND_MUD:
			patch.color = Color(0.23, 0.14, 0.07, 0.92) # dark wet mud
		elif kind == KIND_WATER:
			patch.color = Color(0.20, 0.45, 0.75, 0.75)
		elif kind == KIND_SAND:
			patch.color = Color("e6c080")
		elif kind == KIND_BRIDGE:
			patch.color = Color("80502e")
		elif kind == KIND_SLICK:
			patch.color = Color(0.05, 0.05, 0.10, 0.92) # near-black oil with a dark blue sheen
		elif kind == KIND_WASHBOARD:
			patch.color = Color(0.45, 0.38, 0.28, 0.55) # dusty washboard strip
		else:
			patch.color = Color("77716b")
		add_child(patch)

# 2026-12-09 (harder + more exciting) — SPEED BOOST PADS: a green
# strip with three chevrons (>>>) painted on the road at each boost
# slot, so the player SEES the burst coming and aims for it. Purely
# visual here; the effect lives in VehicleController (surface
# SURF_BOOST -> 1.5 s of +35% target speed and +60% torque).
func _build_boost_pads() -> void:
	var max_k: int = int((X_END - FEAT_FIRST_X) / FEAT_SPACING)
	for k in range(max_k + 1):
		if _feature_kind(k) != KIND_BOOST:
			continue
		var c: float = _center(k)
		# Green strip on the road under the chevrons.
		var strip := Polygon2D.new()
		var spts := PackedVector2Array()
		var n: int = 12
		for i in range(n + 1):
			var px: float = c - 150.0 + 300.0 * float(i) / float(n)
			spts.append(Vector2(px, ground_y(px) - 2.0))
		for i in range(n, -1, -1):
			var px2: float = c - 150.0 + 300.0 * float(i) / float(n)
			spts.append(Vector2(px2, ground_y(px2) + 16.0))
		strip.polygon = spts
		strip.color = Color(0.10, 0.55, 0.25, 0.55)
		add_child(strip)
		# Three chevrons pointing forward (+x).
		for j in range(3):
			var cx: float = c - 90.0 + float(j) * 90.0
			var cy: float = ground_y(cx) - 8.0
			var chev := Polygon2D.new()
			chev.polygon = PackedVector2Array([
				Vector2(-20.0, -18.0), Vector2(14.0, 0.0), Vector2(-20.0, 18.0),
				Vector2(-8.0, 18.0), Vector2(2.0, 0.0), Vector2(-8.0, -18.0)])
			chev.position = Vector2(cx, cy)
			chev.color = Color(0.15, 0.85, 0.35, 0.95)
			add_child(chev)

# 2026-12-09 (reasonable difficulty) — DANGER WARNING SIGNS: a small
# yellow triangle on a pole, planted on the road ~650 px (~22 m) before
# every big HILL, so the player SEES the drop coming and tenses up
# before it — anticipation instead of a blind launch. Purely visual
# (no collision, no physics change); the terrain draws behind the truck,
# so the truck passes in front of the sign like a roadside marker.
func _build_warning_signs() -> void:
	var max_k: int = int((X_END - FEAT_FIRST_X) / FEAT_SPACING)
	for k in range(max_k + 1):
		if _feature_kind(k) != KIND_HILL:
			continue
		var sx: float = _center(k) - 650.0
		var sy: float = ground_y(sx) - 2.0
		var sign := Node2D.new()
		sign.position = Vector2(sx, sy)
		add_child(sign)
		# Pole.
		var pole := Polygon2D.new()
		pole.polygon = PackedVector2Array([
			Vector2(-2.5, -42.0), Vector2(2.5, -42.0),
			Vector2(2.5, 0.0), Vector2(-2.5, 0.0)])
		pole.color = Color(0.25, 0.25, 0.25)
		sign.add_child(pole)
		# Yellow triangle with a dark border (border = larger dark
		# triangle behind the yellow one).
		var border := Polygon2D.new()
		border.polygon = PackedVector2Array([
			Vector2(0.0, -78.0), Vector2(24.0, -38.0), Vector2(-24.0, -38.0)])
		border.color = Color(0.15, 0.15, 0.15)
		sign.add_child(border)
		var tri := Polygon2D.new()
		tri.polygon = PackedVector2Array([
			Vector2(0.0, -74.0), Vector2(20.0, -40.0), Vector2(-20.0, -40.0)])
		tri.color = Color(0.98, 0.80, 0.10)
		sign.add_child(tri)
		# Exclamation mark inside the triangle.
		var mark := Polygon2D.new()
		mark.polygon = PackedVector2Array([
			Vector2(-2.5, -68.0), Vector2(2.5, -68.0),
			Vector2(1.5, -52.0), Vector2(-1.5, -52.0)])
		mark.color = Color(0.15, 0.15, 0.15)
		sign.add_child(mark)
		var dot := Polygon2D.new()
		var dpts := PackedVector2Array()
		for i in range(12):
			var a: float = TAU * float(i) / 12.0
			dpts.append(Vector2(cos(a), sin(a)) * 2.5)
		dot.polygon = dpts
		dot.position = Vector2(0.0, -46.0)
		dot.color = Color(0.15, 0.15, 0.15)
		sign.add_child(dot)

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
