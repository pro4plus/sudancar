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

# Continuous player-controlled air rotation and progressive throttle.
var _air_time := 0.0
var _throttle := 0.0
const AIR_MAX_ANGULAR_VEL := 4.8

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
	engine_torque = Upgrades.engine_torque_for(cfg.ENGINE_TORQUE, engine_level)
	max_speed_px = Upgrades.engine_max_speed_for(cfg.MAX_SPEED_PX, engine_level)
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
	engine_torque = cfg.ENGINE_TORQUE
	max_speed_px = cfg.MAX_SPEED_PX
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
	chassis.angular_damp = 2.2
	chassis.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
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

	chassis.add_collision_exception_with(rear_wheel)
	chassis.add_collision_exception_with(front_wheel)
	rear_wheel.add_collision_exception_with(front_wheel)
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
	wheel.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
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
		var excess: float = d.y - clampf(d.y, -cfg.SUSP_TRAVEL, cfg.SUSP_TRAVEL)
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
		var fy: float = -cfg.SUSP_STIFFNESS * (d.y + 2.0 * excess) - damp_c * vel_y
		var f_global: Vector2 = (x_axis * fx + y_axis * fy).limit_length(float(cfg.WHEEL_MASS) * 55000.0)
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
	if chassis.freeze:
		return
	_apply_suspension()
	var want_gas: bool = gas or auto_gas \
		or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_UP)
	var want_brake: bool = brake \
		or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_DOWN)
	if chassis.freeze:
		return
	var airborne: bool = _is_airborne()
	_air_time = _air_time + _delta if airborne else 0.0
	var forward_speed: float = chassis.linear_velocity.dot(chassis.transform.x)
	reverse = want_brake and not want_gas and forward_speed < 25.0 and not airborne
	var demand: float = 1.0 if want_gas and not engine_disabled else 0.0
	if reverse and not engine_disabled:
		demand = -REVERSE_TORQUE_FRAC
	_throttle = move_toward(_throttle, demand, _delta * (8.0 if demand != 0.0 else 14.0))
	if not engine_disabled and absf(_throttle) > 0.01:
		var direction: float = signf(_throttle)
		var limit: float = max_speed_px if direction > 0.0 else REVERSE_MAX_PX
		var surface: float = rear_wheel.angular_velocity * cfg.WHEEL_RADIUS * direction
		var falloff: float = clampf(1.0 - maxf(forward_speed * direction, surface) / limit, 0.0, 1.0)
		rear_wheel.apply_torque(engine_torque * _throttle * falloff * (0.25 if airborne else 1.0))
	if want_brake and not reverse and not want_gas and not airborne:
		_throttle = 0.0
		for w in [rear_wheel, front_wheel]:
			w.apply_torque(-clampf(w.angular_velocity * cfg.BRAKE_TORQUE / 5.0, -cfg.BRAKE_TORQUE, cfg.BRAKE_TORQUE))
	# Air control is continuous and independent of terrain markers.
	# Releasing both pedals lets the car coast; opposite pedal counters spin.
	chassis.angular_damp = 0.65 if airborne else 2.2
	if airborne and _air_time > 0.035:
		var direction: float = (1.0 if want_brake else 0.0) - (1.0 if want_gas else 0.0)
		var target_spin: float = direction * AIR_MAX_ANGULAR_VEL
		if disable_flip_boost:
			target_spin *= 0.22
		if direction != 0.0:
			var inertia: float = float(cfg.CHASSIS_MASS) * pow(float(cfg.WHEELBASE_PX), 2.0) / 12.0
			var acceleration: float = clampf((target_spin - chassis.angular_velocity) * 7.0, -18.0, 18.0)
			chassis.apply_torque(inertia * acceleration)

func _is_airborne() -> bool:
	return rear_wheel.get_contact_count() == 0 and front_wheel.get_contact_count() == 0

func reset_to(pos: Vector2, keep_frozen: bool = false) -> void:
	_throttle = 0.0
	_air_time = 0.0
	gas = false
	brake = false
	reverse = false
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
