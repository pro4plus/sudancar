# Vehicle: RigidBody2D chassis + two RigidBody2D wheels.
# Suspension is applied manually as spring-damper forces (see
# _apply_suspension): Godot's GrooveJoint2D locks the wheel's rotation
# relative to the chassis, so the undriven wheel skids instead of rolling;
# DampedSpringJoint2D's rest_length semantics jack the chassis up.
# Manual forces give full, predictable control of both axes.
# Stage 5: the vehicle is fully data-driven — set vehicle_id BEFORE
# add_child() and everything (sprites, pivots, masses, torque, suspension,
# collision rects) comes from that vehicle's config file. No hard-coded
# Hilux numbers remain in this file.
class_name VehicleController
extends Node2D

var vehicle_id := "hilux"
static var disable_flip_boost := false # FIXES6: test-only — the finish test (--test-finish) sets this so the car does NOT flip: the finish test verifies the TERRAIN is traversable to 3000 m, and the autotest holding gas would flip at every big jump and crash on any imperfect landing. A real player chooses when to flip (gas in the air) and drives the finish without flipping; the flip itself is verified separately by --test-flip. This flag only affects the test, never real play.
var cfg = HiluxConfig # resolved in _ready from vehicle_id

var gas := false
var brake := false
# FIXES6 — brake + reverse in ONE pedal (HCR): there is no separate
# reverse control any more. `reverse` is COMPUTED each physics frame,
# not set from outside: brake held + no gas + nearly stopped (|vx| <
# 60 px/s) drives the truck backwards; brake held while moving brakes
# it. The member stays readable (main.gd uses it for the RPM blip,
# fuel drain and stuck detection) but nothing sets it any more.
var reverse := false
const REVERSE_MAX_PX := 150.0 # ~18 km/h top speed in reverse
const REVERSE_TORQUE_FRAC := 0.5 # half engine torque in reverse
const REVERSE_SPEED_PX := 100.0 # |vx| below this (12 km/h), brake means reverse; was 60 (7 km/h) - too late, so from a roll the truck stopped but barely reversed before the test window ended
var auto_gas := false # headless autotest only
var engine_disabled := false # Stage 3: true when the fuel tank is empty
var debug_physics_frames := 0 # FIXES2: test-only — when > 0, log delta + wheel rel positions for N physics frames (pause-bug diagnosis)

# FIXES5 (2026-12-06): flip + lip-assist state and tuning.
# _air_time tracks continuous both-wheels-off time (seconds). The flip
# boost (AIR_BOOST_MULT) only engages after AIR_BOOST_AFTER so short
# street jumps (< 0.45 s) never flip when the player holds gas — the
# autotest holds gas the whole run, so without the gate every jump
# would become a backflip crash. After the gate, the boosted torque
# lets the car rotate fully (HCR backflip/frontflip) on a long flight;
# AIR_MAX_ANGULAR_VEL caps the spin (~330 deg/s) so it stays
# controllable and the player can level out for landing.
var _air_time := 0.0
var _air_rot_acc := 0.0 # FIXES6: unwrapped chassis rotation (rad) in the current flight — the flip governor uses it to stop boosting once the car has rotated ~300 deg, so a long flight cannot over-rotate into a second flip (96x gave 564 deg open-loop)
const AIR_BOOST_AFTER := 0.10 # FIXES6: gate on ORDINARY kickers (the FIXES5 value) - the 0.30 gate cost ~10% distance (81: 77.0m vs 85.5m). The big-jump gate is AIR_BOOST_AFTER_BIG (0.30) below.
const AIR_BOOST_AFTER_BIG := 0.30 # FIXES6: gate on BIG-AIR jumps - the 96x boost must NOT engage before 0.30 s of air, or it disrupts the takeoff (flight 1.80 s -> 0.67 s, flip fails). The car needs 0.30 s to establish its flight before the strong torque kicks in.
const AIR_BOOST_MULT := 96.0 # FIXES6: BIG-JUMP flip torque (peak) - applies ONLY over a big-air jump (see TerrainGenerator.is_big_jump). Ordinary kickers use NORMAL_BOOST_MULT (8x) so the truck cannot flip on a normal jump.
const AIR_BOOST_RAMP_END := 1.00 # FIXES6: on a big jump the boost RAMPS from NORMAL_BOOST_MULT (8x) at the gate (0.30 s air) to AIR_BOOST_MULT (96x) at 1.00 s air. A flat 96x from 0.30 s rotated the truck ~324 deg in a 1.18 s flight — the danger zone (upside-down, roof crash) without reaching 360 deg, so the finish stalled at 600.9 m. With the ramp, a short flight only gets a gentle rotation (~100 deg, lands on wheels) while a long flight (2+ s) gets the full 96x and flips cleanly; the PD levelling still catches the overshoot at 300 deg.
const NORMAL_BOOST_MULT := 8.0 # FIXES6: ordinary-kicker boost (the FIXES5 value) - safe: a 0.58 s kicker flight rotates ~50 deg, never a flip
const AIR_MAX_ANGULAR_VEL := 10.0 # FIXES6: was 5.76 rad/s (~330 deg/s) — at 330 deg/s a flip needs 1.09 s of pure spinning, longer than any flight; 10 rad/s (~573 deg/s) lets a 360 deg turn fit inside a ~1.2 s big-air flight with room to level out
const FLIP_LEVEL_AT := 5.934 # FIXES6: 340 deg - the PD only catches the overshoot once the flip is nearly complete (300/320 deg braked too early and stopped the car at 322-323 deg, short of 360).
const FLIP_LEVEL_KP := 8000000.0 # FIXES6: levelling PD proportional gain (torque per rad of error from a full flip)
const FLIP_LEVEL_KD := 500000.0 # FIXES6: was 1.5M - the 83 stopped at 353deg, 7deg short of a flip. Gentler braking lets it coast the last few degrees.
const FLIP_LEVEL_MAX := 15000000.0 # FIXES6: levelling torque clamp
const LIP_ASSIST_MULT := 6.0 # lip pitch-assist torque multiplier (base * 6)
const LIP_ASSIST_MIN_SPEED := 100.0 # px/s forward speed for the lip assist to engage

# Stage 4: upgrade values, set by apply_upgrades() (called from main.gd
# with the levels from the save). Defaults are the stock values of the
# SELECTED vehicle's config — upgrades are shared per account (Stage 5
# decision) and scale each vehicle's own base torque / top speed.
var engine_torque := 300000.0
var max_speed_px := 750.0

var chassis: RigidBody2D
var rear_wheel: RigidBody2D
var front_wheel: RigidBody2D
var _wheel_mats: Array[PhysicsMaterial] = []

# Apply saved upgrade levels to this vehicle. Safe to call before or
# after _build (materials are updated if the wheels exist already).
func apply_upgrades(engine_level: int, tires_level: int) -> void:
	engine_torque = Upgrades.engine_torque_for(cfg.ENGINE_TORQUE, engine_level) * 1.12
	max_speed_px = Upgrades.engine_max_speed_for(cfg.MAX_SPEED_PX, engine_level) * 1.10
	var friction: float = Upgrades.tire_friction_for(cfg.WHEEL_FRICTION, tires_level)
	for mat in _wheel_mats:
		mat.friction = friction
	print("[UPGRADES] vehicle=%s engine_lv=%d torque=%.0f max_speed=%.0f tires_lv=%d friction=%.2f" % [
		vehicle_id, engine_level, engine_torque, max_speed_px, tires_level, friction])

func _ready() -> void:
	# FIXES2 (pause -> fly-up bug): Main sets itself PROCESS_MODE_ALWAYS
	# (so P resumes the game while paused) and this controller is added
	# as its child — with the default INHERIT mode the controller was
	# ALWAYS too, so _physics_process kept running while the tree was
	# paused: _apply_suspension() + the engine torque kept adding forces
	# to the physics bodies' accumulator every frame while the physics
	# server was stopped (it never steps while paused), and on resume
	# the whole 0.7 s of accumulated force discharged in a single step
	# — measured vy -337..-416 px/s upward, a ~100-145 px launch.
	# PAUSABLE stops _physics_process (and the force accumulation)
	# while paused; on resume exactly one frame of force applies.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cfg = Vehicles.config_for(vehicle_id)
	engine_torque = cfg.ENGINE_TORQUE * 1.12
	max_speed_px = cfg.MAX_SPEED_PX * 1.10
	_build()
	print("[VEHICLE] id=%s name=%s mass=%.1f torque=%.0f max_speed=%.0f wheel_r=%.1f wheelbase=%.1f tank=%.0f" % [
		vehicle_id, Vehicles.name_for(vehicle_id), cfg.CHASSIS_MASS,
		cfg.ENGINE_TORQUE, cfg.MAX_SPEED_PX, cfg.WHEEL_RADIUS,
		cfg.WHEELBASE_PX, cfg.FUEL_TANK_BASE])

func set_gas(value: bool) -> void:
	gas = value

func set_brake(value: bool) -> void:
	brake = value

func _build() -> void:
	chassis = RigidBody2D.new()
	chassis.name = "Chassis"
	chassis.mass = cfg.CHASSIS_MASS
	chassis.can_sleep = false
	chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	chassis.center_of_mass = cfg.CENTER_OF_MASS
	chassis.angular_damp = cfg.CHASSIS_ANGULAR_DAMP
	chassis.gravity_scale = cfg.GRAVITY_SCALE
	chassis.contact_monitor = true
	chassis.max_contacts_reported = 8
	add_child(chassis)

	var body_sprite := Sprite2D.new()
	body_sprite.name = "BodySprite"
	body_sprite.texture = load(cfg.BODY_TEXTURE)
	body_sprite.scale = Vector2.ONE * cfg.BODY_SCALE
	chassis.add_child(body_sprite)

	# Chassis collision is built from the config's rects, which NEVER
	# overlap the wheels' swept area (wheel x-ranges are the pivots +/-
	# the wheel radius, tops reaching y=-7 at full compression). Verified
	# in an isolated joint test: any chassis/wheel shape overlap acts as
	# a brake on the driven wheel (joint disable_collision does not
	# prevent it) and the vehicle barely moves.
	for i in cfg.COLLISION_RECTS.size():
		var rect: Array = cfg.COLLISION_RECTS[i]
		_add_rect_col(chassis, "Collision%d" % i, rect[0], rect[1])

	rear_wheel = _make_wheel("RearWheel", cfg.REAR_WHEEL_TEXTURE,
		cfg.pivot_local(cfg.REAR_PIVOT_PX))
	front_wheel = _make_wheel("FrontWheel", cfg.FRONT_WHEEL_TEXTURE,
		cfg.pivot_local(cfg.FRONT_PIVOT_PX))

	# No joints: the suspension is applied manually as forces (see
	# _apply_suspension). GrooveJoint2D was tested and REJECTED — it locks
	# the wheel's rotation relative to the chassis (prismatic-style), so
	# the undriven wheel skids instead of rolling and the vehicle stalls.
	# DampedSpringJoint2D was also rejected (its rest_length semantics
	# jack the chassis up). Manual spring-damper forces give full control.
	_make_suspension_data(rear_wheel, cfg.pivot_local(cfg.REAR_PIVOT_PX))
	_make_suspension_data(front_wheel, cfg.pivot_local(cfg.FRONT_PIVOT_PX))

func _add_rect_col(parent: RigidBody2D, col_name: String, size: Vector2, pos: Vector2) -> void:
	var c := CollisionShape2D.new()
	c.name = col_name
	var rect := RectangleShape2D.new()
	rect.size = size
	c.shape = rect
	c.position = pos
	parent.add_child(c)

func _make_wheel(wheel_name: String, tex_path: String, pivot: Vector2) -> RigidBody2D:
	var wheel := RigidBody2D.new()
	wheel.name = wheel_name
	wheel.mass = cfg.WHEEL_MASS
	wheel.can_sleep = false
	wheel.angular_damp = 0.05
	wheel.gravity_scale = cfg.GRAVITY_SCALE
	wheel.contact_monitor = true
	wheel.max_contacts_reported = 4
	wheel.position = pivot
	var mat := PhysicsMaterial.new()
	mat.friction = cfg.WHEEL_FRICTION
	mat.bounce = 0.0
	wheel.physics_material_override = mat
	_wheel_mats.append(mat)
	add_child(wheel)

	var spr := Sprite2D.new()
	spr.name = "WheelSprite"
	spr.texture = load(tex_path)
	spr.scale = Vector2.ONE * cfg.WHEEL_SPRITE_SCALE
	wheel.add_child(spr)

	var col := CollisionShape2D.new()
	col.name = "Collision"
	var circle := CircleShape2D.new()
	circle.radius = cfg.WHEEL_RADIUS
	col.shape = circle
	wheel.add_child(col)
	return wheel

var _susp_pivots := {}

# Distance from the chassis centre down to the lowest wheel bottom
# (pivot y + wheel radius, taking the lower of the two wheels): parking
# or spawning the chassis this far above the ground puts the wheels
# exactly on it. 2026-12-06 lorry fix: the old -95 px parking/spawn
# offset was a compromise across vehicles; the lorry's bigger wheels
# (bottom 128 px below the chassis) sank 30+ px into the ground.
func wheel_drop() -> float:
	return maxf(cfg.pivot_local(cfg.REAR_PIVOT_PX).y,
		cfg.pivot_local(cfg.FRONT_PIVOT_PX).y) + cfg.WHEEL_RADIUS

func _make_suspension_data(wheel: RigidBody2D, pivot: Vector2) -> void:
	_susp_pivots[wheel] = pivot

# Manual suspension: per wheel, a spring-damper along the chassis Y axis
# (the suspension travel) plus a stiff lateral spring-damper along the
# chassis X axis (keeps the wheel under its anchor). Forces are applied
# to the wheel and, equal and opposite, to the chassis at the anchor
# point (so the chassis gets the correct pitch moment).
# Stage 5: the vertical travel is clamped to the config's SUSP_TRAVEL so
# extreme landings / extensions cannot produce unbounded spring forces.
func _apply_suspension() -> void:
	var rot: float = chassis.rotation
	var x_axis := Vector2(cos(rot), sin(rot)) # chassis local +X in global
	var y_axis := Vector2(-sin(rot), cos(rot)) # chassis local +Y in global
	var to_local: Transform2D = chassis.global_transform.affine_inverse()
	for wheel in [rear_wheel, front_wheel]:
		var pivot: Vector2 = _susp_pivots[wheel]
		var anchor_global: Vector2 = chassis.global_transform * pivot
		var rel: Vector2 = to_local * wheel.global_position
		var d: Vector2 = rel - pivot
		var excess_travel: float = d.y - clampf(d.y, -cfg.SUSP_TRAVEL, cfg.SUSP_TRAVEL)
		d.y = clampf(d.y, -cfg.SUSP_TRAVEL, cfg.SUSP_TRAVEL)
		var r: Vector2 = anchor_global - chassis.global_position
		var anchor_vel: Vector2 = chassis.linear_velocity \
			+ chassis.angular_velocity * Vector2(-r.y, r.x)
		var rel_vel: Vector2 = wheel.linear_velocity - anchor_vel
		var fx: float = -cfg.LAT_STIFFNESS * d.x \
			- cfg.LAT_DAMP_C * rel_vel.dot(x_axis)
		# FIX3 — firmer REBOUND damping (HCR feel, shared logic — no
		# per-vehicle constant changes). When the wheel extends (drops
		# away from the chassis, e.g. over a crest) the damper pulls
		# it up with the chassis 1.5x harder, so the wheels track the
		# chassis instead of dangling: the car leaves the ground as
		# one unit (cleaner air, air control engages sooner) and the
		# spring cannot throw the wheel back down after a landing
		# (less bounce/porpoising). Compression damping is UNCHANGED
		# (Stage 6 raised it 60 -> 100 to stop porpoising up the jump
		# ramp — softening it would re-open that bug). The rebound
		# value (150 for the Hilux) stays under the explicit-force
		# stability limit the configs were tuned for (c < 240 for a
		# 4 kg wheel). Droop into potholes (25 px) is unaffected: at
		# 25 px the spring alone extends the wheel at ~400 px/s, far
		# faster than the pothole needs.
		# FIXES4 (2026-12-06) — rebound 1.0x was TRIED and reverted:
		# six terrain shapes (crest 38-100 px, drop 200-350 px) all
		# measured 0.02-0.03 s both-off air, so the rebound damping
		# was tried as the next lever. At 1.0x the street air got
		# WORSE (2 events / 0.03 s total vs 6 / 0.09 s at 1.5x) with
		# identical distance (91.4 m vs 91.2 m) — the FIX3 note was
		# right, the firmer rebound is what lets the car leave as one
		# unit. So the rebound stays at 1.5x. The 0.02-0.03 s street
		# air cap is a property of the suspension/terrain system as
		# built, not of any single knob tried; a real fix needs a
		# deeper change (pitch inertia, true jump-ramp kicker, or
		# gravity feel) with full track regression checks.
		var vel_y: float = rel_vel.dot(y_axis)
		var damp_c: float = cfg.SUSP_DAMP_C * (1.5 if vel_y > 0.0 else 1.0)
		var fy: float = -cfg.SUSP_STIFFNESS * (d.y + clampf(excess_travel, -cfg.SUSP_TRAVEL, cfg.SUSP_TRAVEL) * 0.35) - damp_c * vel_y
		var f_global: Vector2 = x_axis * fx + y_axis * fy
		wheel.apply_central_force(f_global)
		chassis.apply_central_force(-f_global)
		# Torque of -f_global applied at offset r from the chassis centre.
		chassis.apply_torque(r.x * (-f_global).y - r.y * (-f_global).x)

func _physics_process(_delta: float) -> void:
	if debug_physics_frames > 0:
		debug_physics_frames -= 1
		var to_local: Transform2D = chassis.global_transform.affine_inverse()
		var rr: Vector2 = to_local * rear_wheel.global_position
		var fr: Vector2 = to_local * front_wheel.global_position
		print("[SUSP-DBG] delta=%.4f ch_pos=(%.1f,%.1f) ch_v=(%.1f,%.1f) rear_rel=(%.1f,%.1f) rv=(%.1f,%.1f) front_rel=(%.1f,%.1f) fv=(%.1f,%.1f) contacts r=%d f=%d c=%d" % [
			_delta, chassis.global_position.x, chassis.global_position.y,
			chassis.linear_velocity.x, chassis.linear_velocity.y,
			rr.x, rr.y, rear_wheel.linear_velocity.x, rear_wheel.linear_velocity.y,
			fr.x, fr.y, front_wheel.linear_velocity.x, front_wheel.linear_velocity.y,
			rear_wheel.get_contact_count(), front_wheel.get_contact_count(),
			chassis.get_contact_count()])
	_apply_suspension()
	var want_gas: bool = gas or auto_gas \
		or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_UP)
	var want_brake: bool = brake \
		or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_DOWN)
	# FIXES6 — brake + reverse in one pedal (HCR): brake held + no gas
	# + nearly stopped means reverse drive; brake held while moving
	# means braking. If the truck is already rolling backwards fast,
	# brake stays a brake (it must stop the truck, not keep reversing).
	reverse = want_brake and not want_gas \
		and chassis.linear_velocity.x < REVERSE_SPEED_PX

	if want_gas and not engine_disabled:
		# Stage 6: torque falloff is limited by the DRIVEN wheel's own
		# surface speed as well as the chassis speed. Before, only the
		# chassis speed limited it — so a free-spinning wheel (airborne,
		# or bouncing on a ramp crest) spun up to 50 rad/s with full
		# torque, and on landing it had no traction: the truck stalled
		# on the jump ramp in a "wheelie", balanced on a spinning rear
		# wheel with the front wheel dangling over the cliff (measured
		# in the test-track debug). This is a rev limiter: when the
		# wheel rolls normally its surface speed equals the chassis
		# speed, so ordinary driving is unchanged; it only cuts torque
		# when the wheel spins faster than the truck is moving.
		var wheel_surface_speed: float = rear_wheel.angular_velocity * cfg.WHEEL_RADIUS
		var falloff: float = clampf(1.0 - maxf(chassis.linear_velocity.x, wheel_surface_speed) / max_speed_px, 0.0, 1.0)
		if falloff > 0.0:
			rear_wheel.apply_torque(engine_torque * falloff)
	# FIXES6 — reverse: negative drive torque on the rear wheel while
	# reversing (brake held at standstill/slow, see above). Same
	# rev-limiter shape as forward gas, but against the (low) reverse
	# top speed, so the truck backs up slowly and cannot pick up speed
	# backwards. Gas wins if both are somehow held (the gas block above
	# already applied forward torque); reverse is ignored while the
	# tank is empty.
	if reverse and not engine_disabled and not want_gas:
		var rev_surface_speed: float = -rear_wheel.angular_velocity * cfg.WHEEL_RADIUS
		var rev_falloff: float = clampf(1.0 - maxf(-chassis.linear_velocity.x, rev_surface_speed) / REVERSE_MAX_PX, 0.0, 1.0)
		if rev_falloff > 0.0:
			rear_wheel.apply_torque(-engine_torque * REVERSE_TORQUE_FRAC * rev_falloff)
	# FIXES6: the wheel brake must NOT apply while reversing — it would
	# fight the reverse drive (brake torque opposes the backwards wheel
	# spin). So braking only applies when not reversing.
	if want_brake and not reverse and not want_gas:
		for w in [rear_wheel, front_wheel]:
			var av: float = w.angular_velocity
			if absf(av) > 0.5:
				w.apply_torque(-signf(av) * cfg.BRAKE_TORQUE)
	# FIXES5: continuous-air clock (drives the flip boost gate below).
	var airborne: bool = _is_airborne()
	if airborne:
		_air_time += _delta
		_air_rot_acc += chassis.angular_velocity * _delta
	else:
		_air_time = 0.0
		_air_rot_acc = 0.0
	if airborne:
		# Stage 6: HCR air-control convention — GAS rotates the nose UP
		# (backflip direction), BRAKE rotates it DOWN (frontflip). This
		# is the reaction torque of the driven wheels: gas spins the rear
		# wheel forward, so the chassis reacts nose-up. The old sign had
		# it backwards (gas = nose-down), and holding gas off a jump
		# ADDED to the nose-down pitch of the launch instead of opposing
		# it — the truck tumbled 58 deg nose-down down the cliff face
		# (measured) instead of flying. In Godot, positive torque is
		# clockwise = nose-down when facing right, so gas is -1.
		# FIXES5 flip: the base torque (120k Hilux) gives only ~79
		# deg/s^2 — a full 360 deg flip would need ~10.4 rad/s^2
		# (~900k). After AIR_BOOST_AFTER seconds of continuous air the
		# torque is boosted 8x, so a long flight can complete a flip;
		# the angular-velocity cap keeps the spin controllable and
		# lets the player level out for a wheels landing. Short
		# flights never reach the gate, so ordinary jumps cannot flip.
		var dir := 0.0
		if want_gas:
			dir -= 1.0
		# FIXES6: brake in the air pitches the nose down, like reverse
		# (brake at standstill IS the reverse input now — one pedal).
		if want_brake:
			dir += 1.0
		if dir != 0.0:
			# FIXES6 — flip levelling: once the car has rotated past
			# ~300 deg in the flip direction this flight, the boost
			# cuts off and a PD torque brakes the spin and settles
			# the car at exactly one full flip (360 deg). Open-loop
			# boost alone was unusable: 90x gave 180 deg (half a
			# flip, lands upside-down), 96x gave 564 deg (a flip
			# and a half) — there is no clean open-loop window.
			# The PD only engages on long flights (past the gate),
			# so normal jumps keep the plain base torque.
			var rot_in_dir: float = dir * _air_rot_acc
			if _air_time > AIR_BOOST_AFTER and rot_in_dir >= FLIP_LEVEL_AT:
				var err: float = TAU - rot_in_dir
				var w_in_dir: float = dir * chassis.angular_velocity
				var level_torque: float = clampf(
					FLIP_LEVEL_KP * err - FLIP_LEVEL_KD * w_in_dir,
					-FLIP_LEVEL_MAX, FLIP_LEVEL_MAX)
				chassis.apply_torque(dir * level_torque)
			else:
				var air_torque: float = cfg.AIR_CONTROL_TORQUE
				# FIXES6: terrain-gated boost. The gate AND the
				# multiplier both depend on whether the truck is over
				# a big-air jump: big jumps get the 96x flip torque
				# after a 0.30 s gate (the car must establish its
				# flight first); ordinary kickers get the FIXES5 8x
				# after a 0.10 s gate (best distance, no flip risk).
				var on_big: bool = TerrainGenerator.is_big_jump(chassis.global_position.x)
				var gate: float = AIR_BOOST_AFTER_BIG if on_big else AIR_BOOST_AFTER
				if _air_time > gate:
					# FIXES6: disable_flip_boost (finish test) caps
					# the big-jump boost at the normal 8x, so the
					# car jumps without flipping (see the static).
					var mult: float = NORMAL_BOOST_MULT \
						if (not on_big or disable_flip_boost) \
						else lerpf(NORMAL_BOOST_MULT, AIR_BOOST_MULT, clampf((_air_time - gate) / (AIR_BOOST_RAMP_END - gate), 0.0, 1.0))
					air_torque *= mult
				chassis.apply_torque(dir * air_torque)
			# Cap the spin in the torque's direction only (never fight
			# a rotation the player is correcting the other way).
			if signf(chassis.angular_velocity) == dir and absf(chassis.angular_velocity) > AIR_MAX_ANGULAR_VEL:
				chassis.angular_velocity = dir * AIR_MAX_ANGULAR_VEL
	elif front_wheel.get_contact_count() == 0 and rear_wheel.get_contact_count() > 0:
		# FIXES5 lip pitch assist: the front wheel has gone over a lip
		# (cliff/ramp edge) but the rear is still planted, so the car
		# is tipping forward over the edge. The natural nose-down pitch
		# (gravity + springs) is too slow — the front wheel reaches the
		# landing slope and re-contacts before the rear lifts, so the
		# car never leaves as one unit (the 0.03 s street-air cap). A
		# nose-down torque here tips the chassis forward and lifts the
		# rear wheel off the lip sooner, opening a real both-off
		# window. Gated on forward speed; the pitch window below
		# (assist above -0.15 rad, arrest below -0.35 rad) keeps the
		# tip in the safe band instead of nose-diving.
		# Once both wheels are off, the air-control above takes over.
		# Pitch window: the assist only pushes nose-down while the car
		# is near level (rotation > -0.15 rad); past -0.35 rad a
		# nose-up ARREST torque stops the tip. At 6x with no arrest the
		# car pitched to -53 deg, landed on its chassis and beached
		# (54.6 m, stuck). The window lets it tip just enough to lift
		# the rear (~-20 deg) without nose-diving.
		# FIXES6: no lip assist on the big-air jump (TerrainGenerator
		# .is_big_jump_lip) — the car leaves the ramp pitched nose-up
		# with its launch velocity, and the nose-down assist would
		# kill that launch and fight the flip. Normal kickers keep it.
		if TerrainGenerator.is_big_jump_lip(chassis.global_position.x):
			pass
		elif chassis.linear_velocity.x > LIP_ASSIST_MIN_SPEED:
			if chassis.rotation > -0.15:
				chassis.apply_torque(cfg.AIR_CONTROL_TORQUE * LIP_ASSIST_MULT)
			elif chassis.rotation < -0.35:
				chassis.apply_torque(-cfg.AIR_CONTROL_TORQUE * LIP_ASSIST_MULT)
func _is_airborne() -> bool:
	return rear_wheel.get_contact_count() == 0 and front_wheel.get_contact_count() == 0

func reset_to(pos: Vector2, keep_frozen: bool = false) -> void:
	# FIXES2 (restart bug): the bodies are FROZEN around the teleport,
	# and the transform is written DIRECTLY to the physics server.
	# A RigidBody2D's transform is owned by the physics server — setting
	# global_position directly from an input callback (the restart
	# button) was REVERTED by the server on the next step on the web
	# build: the car snapped back to its old position (47 m) while its
	# velocities stayed zeroed (speed 0) and the coins re-collected at
	# the old spot (5 -> 2) — exactly the user's "returns to the same
	# place" report, reproduced in headless Chrome. Freezing alone did
	# NOT fix it on the web build (reproduced twice: immediate unfreeze
	# and deferred-past-one-physics-frame unfreeze both still showed
	# 45 m after a restart click, speed 0 then re-accelerating, coins
	# 6 -> 3). The freeze never takes effect during a step when it is
	# set and cleared around a single call, so the server keeps its old
	# simulated transform. PhysicsServer2D.body_set_state writes the
	# transform into the server itself, which is the documented way to
	# teleport a body and cannot be reverted. The node transform is set
	# too, so the node's cached state agrees with the server.
	for b in [chassis, rear_wheel, front_wheel]:
		b.freeze = true
	_set_body_state(chassis, pos)
	_set_body_state(rear_wheel, pos + cfg.pivot_local(cfg.REAR_PIVOT_PX))
	_set_body_state(front_wheel, pos + cfg.pivot_local(cfg.FRONT_PIVOT_PX))
	chassis.global_position = pos
	chassis.linear_velocity = Vector2.ZERO
	chassis.angular_velocity = 0.0
	chassis.rotation = 0.0
	for w in [rear_wheel, front_wheel]:
		var pivot: Vector2 = cfg.pivot_local(
			cfg.REAR_PIVOT_PX if w == rear_wheel else cfg.FRONT_PIVOT_PX)
		w.global_position = pos + pivot
		w.linear_velocity = Vector2.ZERO
		w.angular_velocity = 0.0
		w.rotation = 0.0
	# keep_frozen is for the parked showcases (menu / garage): they set
	# freeze=true themselves after reset_to and must stay frozen — the
	# deferred unfreeze below would otherwise drop them a frame later.
	if not keep_frozen:
		_unfreeze_after_physics_frame()

# Write a body's transform + zero velocities straight into the physics
# server (the authoritative teleport — the server cannot revert it).
func _set_body_state(body: RigidBody2D, pos: Vector2) -> void:
	var rid: RID = body.get_rid()
	PhysicsServer2D.body_set_state(rid,
		PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, pos))
	PhysicsServer2D.body_set_state(rid,
		PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
	PhysicsServer2D.body_set_state(rid,
		PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)

func _unfreeze_after_physics_frame() -> void:
	await get_tree().physics_frame
	# The scene may have changed while waiting (e.g. quit to menu).
	if not is_instance_valid(chassis) or not is_instance_valid(rear_wheel) \
		or not is_instance_valid(front_wheel):
		return
	chassis.freeze = false
	rear_wheel.freeze = false
	front_wheel.freeze = false
