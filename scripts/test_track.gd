# Stage 5 physics validation track (HCR reference, PHYSICS_REFERENCE.md).
# A SEPARATE test scene — not the Khartoum street — with exactly the seven
# required features on one 8000 px (~267 m) run:
#   flat road | small bumps | steep uphill | steep downhill | deep valley |
#   large jump | uneven landing surface (+ flat runout).
# Run headless: godot --headless --path . res://scenes/test/test_track.tscn
#   -- --test-track --test-vehicle=<id> [--test-track-shot]
# Stock upgrades are forced (levels 0/0/0) so every vehicle is compared on
# the same footing. The run prints a [TRACK] line on every zone entry and a
# [TRACK] SUMMARY at the end (finish, max distance, top speed, longest
# airtime, max air rotation, max suspension compression, uphill cleared,
# flip). --test-track-shot saves /tmp/mishwar-jump-<id>.png at the apex of
# the flight over the jump zone (Stage 6: was the first airborne frame,
# which caught the truck still on the lip).
# Stage 6: the jump is a REAL GAP now (21.8 deg launch ramp, sharp lip,
# steep cliff down to a valley floor, rising landing slope) — the Stage 5
# kicker (12 deg landing slope) re-contacted the wheels after 0.13-0.21 s.
# Air-control torque was cut to ~48 deg/s so a ~0.9 s held-gas flight
# rotates ~40 deg (landable) instead of ~120 deg (a flip).
extends Node2D

const TRACK_END := 8000.0
const RUN_TIMEOUT := 75.0 # a slow climb of the 18 deg hill takes ~13 s; the full run ~50 s

# Feature zones [name, x_start, x_end] — same order as the reference.
const ZONES := [
	["flat", 0.0, 600.0],
	["bumps", 600.0, 1500.0],
	["uphill", 1500.0, 2400.0],
	["downhill", 2400.0, 3300.0],
	["valley", 3300.0, 4700.0],
	["jump", 4700.0, 6100.0],
	["landing", 6100.0, 7000.0],
	["runout", 7000.0, 8000.0],
]

const ZONE_LABELS := {
	"flat": "طريق مستوٍ",
	"bumps": "مطبات صغيرة",
	"uphill": "طلوع حاد",
	"downhill": "نزول حاد",
	"valley": "وادٍ عميق",
	"jump": "قفزة كبيرة",
	"landing": "هبوط غير مستوٍ",
	"runout": "نهاية المسار",
}

var vehicle: VehicleController
var camera: Camera2D
var vehicle_id := "hilux"
var want_shot := false

var _t := 0.0
var _zone := -1
var _max_x := 0.0
var _top_speed := 0.0
var _air_time := 0.0
var _max_air_time := 0.0
var _max_air_rot := 0.0
var _air_start_x := 0.0 # Stage 6: x where the longest flight took off
var _max_air_dist := 0.0 # Stage 6: horizontal distance of the longest flight
var _max_air_takeoff_x := 0.0 # Stage 6: takeoff x of the longest flight
var _min_rear_rel := 999.0
var _min_front_rel := 999.0
var _uphill_cleared := false
var _flipped := false
var _finished := false
var _done := false
var _shot_done := false
var _last_progress_x := 0.0
var _stuck_time := 0.0

static func test_ground_y(x: float) -> float:
	if x < 600.0:
		return 0.0
	if x < 1500.0:
		# Small bumps: amplitude 12 px, period 420 px. The first version
		# (15 px / 300 px) resonated with the Hyundai's 279 px wheelbase —
		# both wheels hit the same bump phase at once, the van bounced and
		# lost 14 km/h on the bumps, arriving at the hill too slow to
		# climb it (see STAGE5_REPORT.md). 420 px is clear of every
		# vehicle's wheelbase (250-279 px).
		return 12.0 * sin((x - 600.0) * TAU / 420.0)
	if x < 2400.0:
		# Steep uphill: 0 -> -270 over 900 px (slope 0.30, ~16.7 deg).
		# A sustained climb is limited by torque / (mass * g * sin slope):
		# the first 31 deg version stalled ALL THREE vehicles at the foot,
		# and the 18.4 deg version stalled the heavy Hyundai 8 px short
		# of the crest (see STAGE5_REPORT.md). At 16.7 deg the Hyundai
		# climbs at ~8 km/h and the Hilux at ~16 km/h.
		return -270.0 * (x - 1500.0) / 900.0
	if x < 3300.0:
		# Steep downhill: -270 -> 0.
		return -270.0 + 270.0 * (x - 2400.0) / 900.0
	if x < 4700.0:
		# Deep valley: sine dip to +150 px (5 m) and back. The first
		# version (260 px deep, 1200 px wide) had a 25.6 deg exit slope —
		# steeper than the stock torque can climb under power, so the
		# Hilux bled from 77 to 27 km/h on the exit and could not climb
		# the jump ramp after it (see STAGE5_REPORT.md). At 150/1400 the
		# exit is ~18.6 deg and the vehicle keeps ~45 km/h out.
		return 150.0 * sin(PI * (x - 3300.0) / 1400.0)
	if x < 4900.0:
		# KICKER (Stage 6): 0 -> -65 over 200 px (18 deg). This gave the
		# Hilux 0.58 s of air — the best jump on the track. The vans
		# stalled on it before, but that was before their belly rects
		# were shortened (Hyundai to +15, Bluevan to +25); the stall
		# was the belly catching the crest, not the climb. 18 deg
		# matches the uphill zone the truck already climbs.
		return -65.0 * (x - 4700.0) / 200.0
	if x < 5050.0:
		# Flat crest (-65), 150 px: the truck levels out after the
		# kicker and both wheels leave the lip together.
		return -65.0
	if x < 5070.0:
		# ROUNDED CORNER (Stage 6): -65 -> -50 over 20 px (37 deg).
		# Just takes the sharpness off the crest-to-drop corner —
		# enough for the small wheels (Bluevan 24.9 px) and long
		# wheelbase (Hyundai 278.7 px) to roll over it, short enough
		# that a flying vehicle still launches cleanly off the edge.
		# (A 70 px shoulder here collapsed the air time to 0.19 s.)
		return -65.0 + 15.0 * (x - 5050.0) / 20.0
	if x < 5100.0:
		# STAGE 6 GAP, near-vertical drop: -50 -> +80 over 30 px
		# (77 deg). A 44-54 deg cliff face let the front wheel
		# re-contact and cut the flight short; a near-vertical face
		# cannot be followed by a 33 px wheel, so the truck flies a
		# true gap. 145 px (4.8 m) of drop in total from the crest.
		return -50.0 + 130.0 * (x - 5070.0) / 30.0
	if x < 5450.0:
		# Landing DOWNSLOPE (+80 -> +150, ~10 deg down): the truck
		# lands here nose-down, and a downslope is what a nose-down
		# landing needs — it meets the flight path instead of slamming
		# it flat. HCR jumps land on downslopes; this one does too.
		return 80.0 + 70.0 * (x - 5100.0) / 350.0
	if x < 5800.0:
		# Rise back to the runout level (+150 -> +40, ~17 deg up) into
		# the landing bumps. As steep as the uphill zone, which the
		# truck climbs at ~16 km/h.
		return 150.0 - 110.0 * (x - 5450.0) / 350.0
	# Flat runout into the landing bumps at +40.
	return 40.0
	if x < 7000.0:
		# Uneven landing: two gentle sine mixes over a 40 px baseline.
		# The first version (25 px / 260 px + 12 px / 97 px) had a 38 deg
		# short-wave slope — a wall the Hilux landed against and stuck on
		# at x=5491 (see STAGE5_REPORT.md). Now the steepest slope is ~20 deg.
		return 40.0 + 18.0 * sin((x - 6100.0) * TAU / 320.0) \
			+ 6.0 * sin((x - 6100.0) * TAU / 180.0)
	if x < 7200.0:
		# Blend the landing bumps out to the flat runout level.
		var t: float = (x - 7000.0) / 200.0
		var land: float = 40.0 + 18.0 * sin((x - 6100.0) * TAU / 320.0) \
			+ 6.0 * sin((x - 6100.0) * TAU / 180.0)
		return lerpf(land, 40.0, t)
	return 40.0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-vehicle="):
			vehicle_id = arg.split("=", true, 1)[1]
		if arg == "--test-track-shot":
			want_shot = true
	if not Vehicles.is_valid(vehicle_id):
		vehicle_id = "hilux"

	# Sky.
	var sky := ColorRect.new()
	sky.color = Color(0.45, 0.75, 0.95)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -10
	sky_layer.add_child(sky)
	add_child(sky_layer)

	_build_ground()
	_build_zone_markers()

	vehicle = VehicleController.new()
	vehicle.vehicle_id = vehicle_id
	add_child(vehicle)
	vehicle.apply_upgrades(0, 0) # stock upgrades, always
	vehicle.reset_to(Vector2(0, -vehicle.wheel_drop() - 5))
	vehicle.auto_gas = true

	camera = Camera2D.new()
	camera.global_position = Vector2(140, -145)
	add_child(camera)
	camera.make_current()
	print("[TRACK] start vehicle=%s (%s) stock upgrades" % [
		vehicle_id, Vehicles.name_for(vehicle_id)])

func _build_ground() -> void:
	var step := 20.0
	var top := PackedVector2Array()
	var x := -200.0
	while x <= TRACK_END:
		top.append(Vector2(x, test_ground_y(x)))
		x += step
	# Dirt body + asphalt band (same construction as the street).
	var dirt_pts := PackedVector2Array(top)
	dirt_pts.append(Vector2(top[top.size() - 1].x, 1500.0))
	dirt_pts.append(Vector2(top[0].x, 1500.0))
	var dirt := Polygon2D.new()
	dirt.polygon = dirt_pts
	dirt.color = Color(0.42, 0.32, 0.22)
	add_child(dirt)
	var up_pts := PackedVector2Array()
	for i in range(top.size()):
		var prev: Vector2 = top[maxi(i - 1, 0)]
		var nxt: Vector2 = top[mini(i + 1, top.size() - 1)]
		var tangent: Vector2 = (nxt - prev).normalized()
		up_pts.append(top[i] + Vector2(tangent.y, -tangent.x) * 12.0)
	var band := PackedVector2Array(up_pts)
	for i in range(top.size() - 1, -1, -1):
		band.append(top[i])
	var asphalt := Polygon2D.new()
	asphalt.polygon = band
	asphalt.color = Color(0.23, 0.23, 0.25)
	add_child(asphalt)
	var edge := Line2D.new()
	edge.points = up_pts
	edge.width = 3.0
	edge.default_color = Color(0.62, 0.62, 0.62)
	add_child(edge)

	var body := StaticBody2D.new()
	var mat := PhysicsMaterial.new()
	mat.friction = TerrainGenerator.GROUND_FRICTION
	mat.bounce = 0.0
	body.physics_material_override = mat
	var col := CollisionShape2D.new()
	var shape := ConcavePolygonShape2D.new()
	var segments := PackedVector2Array()
	for i in range(dirt_pts.size()):
		segments.append(dirt_pts[i])
		segments.append(dirt_pts[(i + 1) % dirt_pts.size()])
	shape.segments = segments
	col.shape = shape
	body.add_child(col)
	add_child(body)

func _build_zone_markers() -> void:
	var font: Font = load("res://assets/fonts/NotoSansArabic-Bold.ttf")
	for zone in ZONES:
		var label := Label.new()
		label.text = ZONE_LABELS[zone[0]]
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 30)
		label.add_theme_color_override("font_color", Color(1, 1, 1))
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.position = Vector2(zone[1] + 30.0, test_ground_y(zone[1] + 30.0) - 120.0)
		label.size = Vector2(300, 44)
		add_child(label)
		# Small flag pole at the zone start.
		var pole := Line2D.new()
		pole.points = PackedVector2Array([
			Vector2(zone[1], test_ground_y(zone[1])),
			Vector2(zone[1], test_ground_y(zone[1]) - 90.0)])
		pole.width = 4.0
		pole.default_color = Color(1.0, 0.85, 0.3)
		add_child(pole)

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var cx: float = vehicle.chassis.global_position.x
	var speed: float = absf(vehicle.chassis.linear_velocity.x) * TerrainGenerator.METERS_PER_PX * 3.6
	_max_x = maxf(_max_x, cx)
	_top_speed = maxf(_top_speed, speed)
	if cx > 2400.0:
		_uphill_cleared = true

	# Zone entry logging.
	for i in ZONES.size():
		if cx >= ZONES[i][1] and cx < ZONES[i][2] and _zone != i:
			_zone = i
			print("[TRACK] zone=%s t=%.1fs speed=%.0f km/h rot=%.0f deg x=%.0f" % [
				ZONES[i][0], _t, speed, rad_to_deg(vehicle.chassis.rotation), cx])
			break


	# Airtime / air rotation / air distance / suspension compression.
	var airborne: bool = vehicle.rear_wheel.get_contact_count() == 0 \
		and vehicle.front_wheel.get_contact_count() == 0
	if airborne:
		if _air_time == 0.0:
			_air_start_x = cx # just took off (both wheels left the ground)
		_air_time += delta
		_max_air_time = maxf(_max_air_time, _air_time)
		_max_air_rot = maxf(_max_air_rot, absf(rad_to_deg(vehicle.chassis.rotation)))
	else:
		if _air_time > 0.0:
			# Just landed: if this was the longest flight so far, record
			# how far it carried (takeoff -> landing x).
			if _air_time >= _max_air_time - 0.001:
				_max_air_dist = cx - _air_start_x
				_max_air_takeoff_x = _air_start_x
		_air_time = 0.0
	var to_local: Transform2D = vehicle.chassis.global_transform.affine_inverse()
	var rear_rel: Vector2 = to_local * vehicle.rear_wheel.global_position
	var front_rel: Vector2 = to_local * vehicle.front_wheel.global_position
	_min_rear_rel = minf(_min_rear_rel, rear_rel.y)
	_min_front_rel = minf(_min_front_rel, front_rel.y)

	# Flip: upside-down and (nearly) stopped.
	var up: Vector2 = Vector2.UP.rotated(vehicle.chassis.rotation)
	if up.y > 0.3 and vehicle.chassis.linear_velocity.length() < 80.0:
		if not _flipped:
			_flipped = true
			print("[TRACK] FLIP at x=%.0f t=%.1fs" % [cx, _t])

	# Jump screenshot: the apex of the flight over the jump zone — the
	# moment the chassis starts descending again (vy > 0) after at
	# least 0.08 s airborne. The apex is just past the lip (takeoff
	# ~x=5014, apex ~x=5044), so the cx gate must be low: an earlier
	# 5150 gate never fired at the apex and the 5250 fallback caught
	# the truck already on the landing slope. Fallback: if the flight
	# is too short to have a real apex, take it once the truck is well
	# past the lip (x >= 5200) while still airborne.
	if want_shot and not _shot_done and airborne and cx >= 5030.0 and cx <= 6100.0:
		if (vehicle.chassis.linear_velocity.y > 0.0 and _air_time >= 0.08) \
			or (cx >= 5200.0 and _air_time >= 0.05):
			_shot_done = true
			_take_screenshot("/tmp/mishwar-jump-%s.png" % vehicle_id)

	# Camera follows.
	var target: Vector2 = vehicle.chassis.global_position + Vector2(140, -50)
	camera.global_position = camera.global_position.lerp(
		target, 1.0 - exp(-5.0 * delta))

	if cx >= TRACK_END - 200.0:
		_finished = true
		_finish("finished")
	elif _t >= RUN_TIMEOUT:
		_finish("timeout")
	elif _flipped and vehicle.chassis.linear_velocity.length() < 20.0:
		_finish("flip")
	# Stuck: no forward progress for 10 s while barely moving (e.g. the
	# vehicle rolled back into the valley and cannot climb out) — end the
	# run with a summary instead of idling until the timeout.
	if cx > _last_progress_x + 50.0:
		_last_progress_x = cx
		_stuck_time = 0.0
	elif speed < 5.0:
		_stuck_time += delta
		if _stuck_time >= 10.0:
			_finish("stuck")

func _finish(reason: String) -> void:
	if _done:
		return
	_done = true
	# Suspension rest position is the pivot local y (~51); compression is
	# how far the wheel rose above it (rest - min rel y).
	var cfg = Vehicles.config_for(vehicle_id)
	var rest_y: float = cfg.pivot_local(cfg.REAR_PIVOT_PX).y
	print("[TRACK] SUMMARY vehicle=%s reason=%s time=%.1fs max_x=%.1fm (%.0f px) top_speed=%.0f km/h uphill_cleared=%s max_air=%.2fs max_air_dist=%.0f px (takeoff x=%.0f) max_air_rot=%.0f deg susp_compress_rear=%.0f px front=%.0f px flip=%s" % [
		vehicle_id, reason, _t, _max_x * TerrainGenerator.METERS_PER_PX, _max_x,
		_top_speed, str(_uphill_cleared), _max_air_time, _max_air_dist, _max_air_takeoff_x, _max_air_rot,
		rest_y - _min_rear_rel, rest_y - _min_front_rel, str(_flipped)])
	get_tree().quit()

func _take_screenshot(path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var tex: Texture2D = get_viewport().get_texture()
	if tex == null or tex.get_image() == null:
		print("[SHOT] skipped %s — no viewport texture (headless mode)" % path)
		return
	tex.get_image().save_png(path)
	print("[SHOT] saved %s" % path)
