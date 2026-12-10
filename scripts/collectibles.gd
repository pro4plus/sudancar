# Stage 3 collectibles: Sudanese-pound banknote pickups + red fuel jerrycans.
# Placement is deterministic along the terrain (same every run): coin lines on
# straights, coin arcs over crests, fuel cans at fixed distances. Collection
# is a plain distance check against the truck position (no physics areas).
# Visuals: generated PNG sprites when present (collectibles/coins/coin.png,
# collectibles/fuel/fuel_can.png), otherwise a code-drawn fallback so the
# game never breaks if a sprite is missing.
class_name CollectiblesManager
extends Node2D

signal coin_collected
signal fuel_collected

const COIN_TEXTURE := "res://collectibles/coins/coin.png"
const FUEL_TEXTURE := "res://collectibles/fuel/fuel_can.png"
const COIN_RADIUS := 75.0 # pickup distance from the truck centre
const FUEL_RADIUS := 85.0
const COIN_SPACING := 1500.0 # px between coin groups (~50 m)
# FIXES4 (2026-12-06) — the gaps were too short: at 750 px (25 m) the
# clear gap between groups was only 750 - 3*74 = 528 px (~17.6 m, ~1.2 s
# at 55 km/h), so the user collected one group and immediately hit the
# next. At 1500 px the clear gap is 1500 - 7*74 = 982 px (~32.7 m,
# ~2.1 s). Groups are bigger to keep the economy whole: 8 coins per
# line group (was 4) and 9 per crest arc (was 5) -> ~486 coins placed
# (was 501), so garage prices up to 2400 still need several runs but a
# full road still pays. The arc step is 18 px (was 26) so the middle
# coin of the 9-coin arc sits 95+72=167 px above the crest ground, i.e.
# 61 px above the truck centre — inside the 75 px pickup radius even
# when the truck stays grounded over the crest.
# 2026-12-09 (reasonable difficulty): fuel cans every 450 m (was every
# 300 m) — reaching the next can before the tank empties is now the
# real tension of a run, the Hill Climb way. 6 cans cover the 3000 m road.
const FUEL_DISTANCES_M := [500.0, 1000.0, 1500.0, 2000.0, 2650.0] # 2026-12-10 build-25: cans further apart by his order («ابعد الوقود اكثثثر»): ground cans 9 -> 5 on a 500 m grid (was 450 m long legs with 225 m split legs). A 600 m grid was tried first with the aggressive drain and the tank emptied at 420.1 m; 500 m is the furthest spacing that keeps the course finishable; the last can sits at 2650 m because a 2500 m last can left a 500 m late-game final leg that emptied the tank at 2891.9 m in testing. The 3 airborne cans below remain as risk/reward relief.
# 2026-12-10 — AIRBORNE FUEL CANS (risk/reward): these cans hang
# ~180 px above the big-jump crests (like the highest coin arcs,
# which the truck provably reaches). A player who jumps well grabs
# the fuel mid-flight; a player who misses it must survive the
# 225 m ground leg to the next ground can. Fuel tension tied to skill.
const FUEL_AIR_JUMPS: Array[int] = [59, 83, 107] # big-jump slots (k%24==11): ~1325 m, ~1845 m, ~2365 m
const FUEL_AIR_HEIGHT := 140.0 # px above the jump crest — was 180: at 180 the truck had to fly extra high to grab the can and sometimes landed badly in the pit (stuck at 1329 m after grabbing it). 140 matches the highest coin arcs, which the truck already reaches on its normal jump flight — the can is grabbed on the way up, not by flying higher.
# 2026-12-10 build-26 (HCR mode): cans further apart by his order
# («بعد مسافات علب الوقود»). HCR has no big jumps, so the airborne
# cans are OFF in HCR mode (on the road they were just extra relief
# splitting legs to 155-365 m); instead one deliberate road grid:
# legs 550/525/475/450/425/325 m + 250 m to the finish. Early legs are
# the longest (gentle hills burn less per metre), late legs shorter
# because the steep HCR climbs burn ~0.20%/m of tank (a 500 m late
# leg empties the tank even at build-25 drain). 8 cans -> 6.
const FUEL_DISTANCES_HCR_M := [550.0, 1075.0, 1550.0, 2000.0, 2425.0, 2750.0]

var coins_collected := 0

var _coins: Array = [] # {node, base_y, phase, taken}
var _cans: Array = [] # {node, base_y, phase, taken}
var _sparkles: Array = [] # {node, t}
var _time := 0.0
var _coin_tex: Texture2D
var _fuel_tex: Texture2D

func _ready() -> void:
	# FIXES2 (same pause root cause as VehicleController): this manager
	# is a child of Main (PROCESS_MODE_ALWAYS), so with the default
	# INHERIT mode its _process kept spinning/bobbing the coins while
	# the game was paused. PAUSABLE freezes the coin animation with the
	# rest of the world; the HUD (ALWAYS, on purpose) still works.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if ResourceLoader.exists(COIN_TEXTURE):
		_coin_tex = load(COIN_TEXTURE)
	if ResourceLoader.exists(FUEL_TEXTURE):
		_fuel_tex = load(FUEL_TEXTURE)
	_build()

func _hash(n: int) -> float:
	var v: float = sin(float(n) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

func _build() -> void:
	# Coins: groups every 1500 px from x=600. Every 4th group is an arc
	# over a nearby crest; the rest are flat lines of 8.
	var group_x := 600.0
	var k := 0
	while group_x < TerrainGenerator.X_END - 1500.0:
		if k % 4 == 3:
			# Find the crest (lowest ground_y) near this group.
			var crest_x := group_x
			var crest_y := TerrainGenerator.ground_y(group_x)
			var sx: float = group_x - 250.0
			while sx <= group_x + 250.0:
				var gy: float = TerrainGenerator.ground_y(sx)
				if gy < crest_y:
					crest_y = gy
					crest_x = sx
				sx += 25.0
			for i in range(9):
				var px: float = crest_x + float(i - 4) * 74.0
				var py: float = crest_y - 95.0 - float(4 - absi(i - 4)) * 18.0
				_add_coin(Vector2(px, py))
		else:
			for i in range(8):
				var px: float = group_x + float(i) * 74.0
				_add_coin(Vector2(px, TerrainGenerator.ground_y(px) - 70.0))
		group_x += COIN_SPACING
		k += 1
	# 2026-12-09 (reasonable difficulty) — RISK COINS: high arcs over
	# HILL crests, every 15th feature slot. The middle coin sits ~200 px
	# above the crest (normal crest arcs peak at ~167 px), so the truck
	# must catch real air off the hill to grab it. A skilled player
	# earns more; a cautious one can skip them — pure bonus, the road
	# still pays on its own.
	var max_k: int = int((TerrainGenerator.X_END - TerrainGenerator.FEAT_FIRST_X) / TerrainGenerator.FEAT_SPACING)
	# Step 12 from 3: every one of these slots is a HILL (k % 12 == 3),
	# so ~10 clusters across the road instead of the 2 that a step of
	# 15 happened to land on. None is a big-jump/runway slot (9-12 mod 24).
	for rk in range(3, max_k + 1, 12):
		if TerrainGenerator._feature_kind(rk) != TerrainGenerator.KIND_HILL:
			continue
		var rcx: float = TerrainGenerator._center(rk)
		var rcrest_x := rcx
		var rcrest_y := TerrainGenerator.ground_y(rcx)
		var rsx: float = rcx - 250.0
		while rsx <= rcx + 250.0:
			var rgy: float = TerrainGenerator.ground_y(rsx)
			if rgy < rcrest_y:
				rcrest_y = rgy
				rcrest_x = rsx
			rsx += 25.0
		for i in range(5):
			var rpx: float = rcrest_x + float(i - 2) * 74.0
			var rpy: float = rcrest_y - 140.0 - float(2 - absi(i - 2)) * 30.0
			_add_coin(Vector2(rpx, rpy))
	# Fuel cans at fixed distances along the road.
	var fuel_distances: Array = FUEL_DISTANCES_HCR_M if TerrainGenerator.HCR_MODE else FUEL_DISTANCES_M
	for d in fuel_distances:
		var px: float = d / TerrainGenerator.METERS_PER_PX
		_add_can(Vector2(px, TerrainGenerator.ground_y(px) - 70.0))
	# Airborne fuel cans above the big-jump crests (risk/reward).
	# HCR mode: no big jumps and no air cans — the road grid above
	# is the whole fuel layout (build-26, cans further apart).
	if not TerrainGenerator.HCR_MODE:
		for jk in FUEL_AIR_JUMPS:
			var jx: float = TerrainGenerator._center(jk)
			_add_can(Vector2(jx, TerrainGenerator.ground_y(jx) - FUEL_AIR_HEIGHT))

func _disc(parent: Node, pos: Vector2, radius: float, color: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in range(24):
		var a: float = TAU * float(i) / 24.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	var p := Polygon2D.new()
	p.polygon = pts
	p.position = pos
	p.color = color
	parent.add_child(p)
	return p

func _add_coin(pos: Vector2) -> void:
	var node := Node2D.new()
	node.position = pos
	add_child(node)
	if _coin_tex != null:
		var spr := Sprite2D.new()
		spr.texture = _coin_tex
		spr.scale = Vector2.ONE * (70.0 / float(_coin_tex.get_width()))
		node.add_child(spr)
	else:
		# Fallback: code-drawn gold coin (rim + face + centre).
		_disc(node, Vector2.ZERO, 23.0, Color(0.65, 0.45, 0.05))
		_disc(node, Vector2.ZERO, 18.0, Color(0.95, 0.75, 0.20))
		_disc(node, Vector2.ZERO, 7.0, Color(0.85, 0.60, 0.10))
	_coins.append({"node": node, "base_y": pos.y, "phase": _hash(_coins.size() * 13) * TAU, "taken": false})

func _add_can(pos: Vector2) -> void:
	var node := Node2D.new()
	node.position = pos
	add_child(node)
	if _fuel_tex != null:
		var spr := Sprite2D.new()
		spr.texture = _fuel_tex
		spr.scale = Vector2.ONE * (56.0 / float(_fuel_tex.get_height()))
		node.add_child(spr)
	else:
		# Fallback: code-drawn red jerrycan (body + handle + cap + ridges).
		var body := Polygon2D.new()
		body.polygon = PackedVector2Array([
			Vector2(-18, -26), Vector2(18, -26), Vector2(18, 26), Vector2(-18, 26)])
		body.color = Color(0.75, 0.12, 0.10)
		node.add_child(body)
		var handle := Polygon2D.new()
		handle.polygon = PackedVector2Array([
			Vector2(-10, -34), Vector2(10, -34), Vector2(10, -26), Vector2(-10, -26)])
		handle.color = Color(0.60, 0.10, 0.08)
		node.add_child(handle)
		_disc(node, Vector2(12, -22), 5, Color(0.45, 0.08, 0.06))
	_cans.append({"node": node, "base_y": pos.y, "phase": _hash(_cans.size() * 29) * TAU, "taken": false})

func _process(delta: float) -> void:
	_time += delta
	# Spin (scale-x oscillation) + gentle bob on coins; bob on cans.
	for c in _coins:
		if c["taken"]:
			continue
		var node: Node2D = c["node"]
		node.scale.x = 0.30 + 0.70 * absf(cos(_time * 3.0 + float(c["phase"])))
		node.position.y = float(c["base_y"]) + sin(_time * 2.0 + float(c["phase"])) * 5.0
	for c in _cans:
		if c["taken"]:
			continue
		var node: Node2D = c["node"]
		node.position.y = float(c["base_y"]) + sin(_time * 1.6 + float(c["phase"])) * 4.0
	# Sparkles: quick starburst + fade, then free. The star is small
	# (14 px) and gone in 0.25 s — it reads as a pickup sparkle, never as
	# a ring stamped on the truck (the old 0.4 s expanding gold ring was
	# caught mid-animation on the truck's door in the Hilux 80 preview
	# and read as two yellow circles painted on the body — verified by
	# reproducing it in Xvfb at 70 m).
	for i in range(_sparkles.size() - 1, -1, -1):
		var s: Dictionary = _sparkles[i]
		s["t"] = float(s["t"]) + delta
		var node: Node2D = s["node"]
		var t: float = float(s["t"])
		node.scale = Vector2.ONE * (0.5 + t * 3.2)
		node.modulate.a = clampf(1.0 - t / 0.25, 0.0, 1.0)
		if t >= 0.25:
			node.queue_free()
			_sparkles.remove_at(i)

# Test the actual rotated chassis rectangles and both wheel circles.
func _touches_vehicle(vehicle: VehicleController, point: Vector2, radius: float) -> bool:
	for body in [vehicle.chassis, vehicle.rear_wheel, vehicle.front_wheel]:
		for child in body.get_children():
			if not child is CollisionShape2D:
				continue
			var col := child as CollisionShape2D
			var local_point: Vector2 = col.to_local(point)
			if col.shape is RectangleShape2D:
				var half: Vector2 = (col.shape as RectangleShape2D).size * 0.5
				var nearest := Vector2(clampf(local_point.x, -half.x, half.x), clampf(local_point.y, -half.y, half.y))
				if local_point.distance_squared_to(nearest) <= radius * radius:
					return true
			elif col.shape is CircleShape2D:
				var reach: float = (col.shape as CircleShape2D).radius + radius
				if local_point.length_squared() <= reach * reach:
					return true
	return false

func check_pickups(vehicle: VehicleController) -> void:
	for c in _coins:
		if c["taken"]:
			continue
		var node: Node2D = c["node"]
		if absf(vehicle.chassis.global_position.x - node.global_position.x) < 450.0 and _touches_vehicle(vehicle, node.global_position, 35.0):
			c["taken"] = true
			node.visible = false
			coins_collected += 1
			_spawn_sparkle(node.global_position, Color(1.0, 0.85, 0.25))
			coin_collected.emit()
	for c in _cans:
		if c["taken"]:
			continue
		var node: Node2D = c["node"]
		# 2026-12-10: pickup radius 30 -> 50 px. The truck often
		# lands from the big jump right at a can (bouncing, still
		# in the air) and missed it with the 30 px radius — with
		# the higher drain a single missed can kills the run
		# (failed at 1065 m after missing the 900 m can). 50 px
		# still requires driving through the can, it just forgives
		# a landing bounce.
		if absf(vehicle.chassis.global_position.x - node.global_position.x) < 450.0 and _touches_vehicle(vehicle, node.global_position, 50.0):
			c["taken"] = true
			node.visible = false
			_spawn_sparkle(node.global_position, Color(1.0, 0.35, 0.20))
			fuel_collected.emit()

func _spawn_sparkle(pos: Vector2, color: Color) -> void:
	# Small 4-point starburst (not a ring — see _process note above).
	var node := Node2D.new()
	node.position = pos
	add_child(node)
	var r := 14.0
	var ir := 4.0
	var star := Polygon2D.new()
	star.polygon = PackedVector2Array([
		Vector2(0, -r), Vector2(ir * 0.7071, -ir * 0.7071),
		Vector2(r, 0), Vector2(ir * 0.7071, ir * 0.7071),
		Vector2(0, r), Vector2(-ir * 0.7071, ir * 0.7071),
		Vector2(-r, 0), Vector2(-ir * 0.7071, -ir * 0.7071)])
	star.color = color
	node.add_child(star)
	_sparkles.append({"node": node, "t": 0.0})

func reset() -> void:
	coins_collected = 0
	for c in _coins:
		c["taken"] = false
		(c["node"] as Node2D).visible = true
	for c in _cans:
		c["taken"] = false
		(c["node"] as Node2D).visible = true

func total_coins_placed() -> int:
	return _coins.size()

func total_cans_placed() -> int:
	return _cans.size()
