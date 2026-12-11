# Vehicle: RigidBody2D chassis + two RigidBody2D wheels, rebuilt to reproduce
# the feel of the browser prototype (mishwar-feel.html), which uses Box2D
# (planck.js) with a real WheelJoint per wheel.
#
# Godot 2D physics has no WheelJoint, so it is re-created here by hand:
#   - vertical spring-damper along the chassis' up axis  (WheelJoint spring)
#   - velocity-level impulse that keeps the wheel on that axis (prismatic part)
#   - velocity-level one-sided impulses for the travel limits
#   - rear-wheel motor: torque = clamp(I * (target - w) / dt, +-max)  (Box2D
#     motor), with the equal and opposite reaction on the chassis
# All tuning numbers below are in METERS / KG / SECONDS (the prototype's
# units). They are converted to Godot pixels with TerrainGenerator.PX_PER_M.
#
# Public API used by main.gd / garage.gd / menu / test track is unchanged:
# vehicle_id, cfg, gas, brake, reverse, auto_gas, engine_disabled,
# chassis, rear_wheel, front_wheel, set_gas, set_brake, apply_upgrades,
# reset_to, wheel_drop, debug_physics_frames, static disable_flip_boost.
class_name VehicleController
extends Node2D

# ------------------------------------------------------------------
# TUNING — same values as the prototype's sliders (hilux reference).
# ------------------------------------------------------------------
const T_CHASSIS_KG := 3.2
const T_WHEEL_KG := 0.67
const T_TORQUE := 48.0          # N*m  rear motor max torque — 55.0 was tried for the harder update but caused an accidental flip in the 8 s autotest (flips=1, max_air_rot 368 deg), so 48.0 is kept
const T_TOP_SPEED_MS := 15.0    # m/s  raised from 12.0 — the truck was too slow for the restored big jump: it arrived at the steep ramp at ~27 km/h and tipped over backward onto its roof at the 957 m jump (modulated finish driver). At 15 m/s it arrives fast enough to launch cleanly instead of tipping, and the flip gets more airtime. Still well below build-17's 26 m/s, so the stable grounded feel is kept.
const T_ACCEL := 82.0           # rad/s^2  quicker throttle response
const T_BRAKE_TORQUE := 40.0    # N*m  both wheels
const T_COAST_TORQUE := 0.8     # N*m  engine drag when no pedal
const T_AIR_TORQUE := 26.0      # N*m  chassis torque in the air — v1.3 flip fix: was 18.0, restored to the SOLVE value
# SOLVE (2026-12-07): flip governor, ported from the redesign's proven
# system (FIXES6/redesign: gated boost + PD levelling at 340 deg) and
# rescaled to the port's units. The plain prototype torque gives only
# ~1.15 rad/s^2 on the Hilux — a 2 s flight rotates ~130 deg, never a
# flip (measured 0/18), and the three Hiluxes that reach ~180 deg land
# on their roofs. The boost starts after a short gate and eases toward
# PEAK; the PD settles the truck near one full flip on a big jump.
# PD gains are inertia-proportional (old controller: KP/I=31.5,
# KD/I=2.0, MAX/I=59) so all nine vehicles keep their relative tuning.
const AIR_BOOST_AFTER := 0.10    # gate on ordinary kickers (s)
const AIR_BOOST_AFTER_BIG := 0.35 # gate on big-air jumps (s)
const AIR_BOOST_RAMP_END := 0.75 # ease into full flip torque rather than snapping into a fast spin
const NORMAL_BOOST_MULT := 2.0   # boost on ordinary kickers / capped big jumps — SOLVE: the 2x on ORDINARY kickers over-rotates in the port (max_air_rot 89 deg vs 65 deg baseline — the torque cuts at 35 deg but momentum coasts the truck to near-vertical). Ordinary kickers now get base torque only (see ORDINARY_BOOST_MULT); 2x is kept as the big-jump ramp start.
const ORDINARY_BOOST_MULT := 1.0 # boost on ordinary kickers (base torque only) — SOLVE (2026-12-07): port flights are long (1.3-3.5 s), so 2x spins the truck up to the 35 deg cap with so much momentum it coasts to ~89 deg on a street hop. Base torque keeps street hops near the baseline 65 deg; flips only happen on big jumps (ramp to PEAK).
const AIR_BOOST_PEAK := 16.0     # v1.3 flip fix (2026-12-08): v1.3 cut this to 5.0 and the flip died — first big flight only 83 deg in 3.46 s (need 360). Restored to the SOLVE value that flips 388 deg; the v1.3 driving feel (torque 35, td 1.65) is kept.
const AIR_MAX_W := 8.0           # rad/s spin cap (prototype units; /td in-game)
const FLIP_LEVEL_AT := 6.196     # 355 deg — PD levelling engages past here. SOLVE (2026-12-07): was 5.934 (340 deg). The PD is a strong servo that CLAMPS the rotation at its target, so a 340 deg target meant the truck landed at 348 deg once the spin-up got fast enough to reach 340 deg early (PEAK 18 made hilux k=5 regress 388 -> 348 deg). 355 deg lets the truck's momentum carry it past 360 deg while the PD still catches it before a roof landing.
const FLIP_LEVEL_KP_PER_I := 31.5
const FLIP_LEVEL_KD_PER_I := 2.0
const FLIP_LEVEL_MAX_PER_I := 59.0
const T_GRAVITY := 15.0         # m/s^2
const T_FRICTION := 1.1
const T_SUS_HZ := 3.6           # suspension frequency
const T_SUS_ZETA := 0.95        # suspension damping ratio
const T_SUS_EFF_KG := 2.2       # effective mass the spring is tuned for
const T_TRAVEL_UP := 0.22       # m  compression limit
const T_TRAVEL_DOWN := 0.30     # m  extension limit
const T_ANG_DAMP := 1.5         # resist runaway pitch after landing and on street hops — was 2.2 (stability update 1) then 1.0. At 2.2 the air spin capped at ~3.7 rad/s and the big-jump flip stalled at 199-227 deg; at 1.0 the flip works (398 deg) but a kicker can launch the truck into an accidental flip in the finish test (upside down at 821 m, run-to-run chaos). 1.5 is the middle: it should damp launch rotation without killing the gas-driven intentional flip. Re-test both.
const T_WHEEL_ANG_DAMP := 0.02
const T_REVERSE_BELOW_MS := 1.2 # brake held below this speed = reverse
const T_REVERSE_FRAC := 0.28    # reverse top speed (fraction of forward)
const T_BAUMGARTE := 0.2
# HCR MODE driving feel (only used while TerrainGenerator.HCR_MODE is true).
# Hill Climb Racing: in the air the pedals steer the car (gas = nose up,
# brake = nose down), on the ground the body is not auto-levelled onto the
# slope and the engine reaction lifts the nose a little on gas.
# HCR_AIR_SPIN is the target spin in rad/s (game seconds, already scaled for
# TIME_DILATION). Build-29 (his order: «خفف القلدة اخليها خفيفة جدا»):
# 3.6 -> 1.1, so the pedals only gently tilt the car in the air
# (nose-up on gas, nose-down on brake) and cannot easily flip it.
const HCR_AIR_SPIN := 1.1
const HCR_GROUND_ASSIST := 0.65      # build-31 (his «اكثر ثابتة في الارض»): 0.45 -> 0.65, body follows the slope more firmly, less crest bounce (1.0 = old behaviour)
const HCR_TORQUE_MULT := 0.90        # engine torque in HCR mode (1.0 = old) — harder climbs: the truck needs momentum
const HCR_REACTION := 0.16           # engine-torque reaction on the chassis on the ground (old: 0.08)
const AIR_SPIN_CAP_DECEL := 24.0 # rad/s^2; ease excess spin instead of snapping angular velocity

# World scale: 1 m = 94.8 px (a Hilux is 4.4 m = 417 px). Local to the
# vehicle so the terrain / HUD scale (30 px per m) is left untouched.
const PX_PER_M := 94.8
# Slow-motion factor. The prototype's real-time dynamics are fast: the
# car does ~5 body lengths per second. The existing road (kickers every
# ~1500 px) was laid out for a slower car, so the same movement is played
# TIME_DILATION times slower: same shape of motion, lower speed.
# 1.0 = exactly the prototype speed; 2.0 = half speed (default).
const TIME_DILATION := 1.65 # SOLVE (2026-12-07): MEASURED td=1.0 vs 2.0 (Hilux 81). td=1.0: autotest 317.5 m / 41 coins but 45 air events in 8 s (constant bouncing — terrain too short/rough for prototype speed), flip only 47 deg in a 0.67 s flight (the governor, tuned in real seconds, cannot engage), jump-mod crashes at 325.9 m (max_rot 148 deg). td=2.0: 115.2 m / 8 coins, flips 16/18, finish reachable. td=2.0 kept.

# Hilux reference values the per-vehicle ratios are taken against.
const REF_CHASSIS_MASS := 16.0
const REF_ENGINE_TORQUE := 359000.0
const REF_MAX_SPEED_PX := 750.0
const REF_BRAKE_TORQUE := 120000.0
const REF_AIR_TORQUE := 120000.0

var vehicle_id := "hilux"
static var disable_flip_boost := false # kept for test scripts; unused now
var cfg = HiluxConfig # resolved in _ready from vehicle_id

var gas := false
var brake := false
var reverse := false # computed each frame: brake held, no gas, almost stopped
var auto_gas := false # headless autotest only
var engine_disabled := false # true when the fuel tank is empty
var debug_physics_frames := 0 # kept for main.gd; unused

var engine_torque := 359000.0
var max_speed_px := 750.0

var chassis: RigidBody2D
var rear_wheel: RigidBody2D
var front_wheel: RigidBody2D
var _wheel_mats: Array[PhysicsMaterial] = []

var _pxm := 94.8
var _mass_k := 1.0
var _chassis_inertia := 1.0
var _wheel_r_px := 40.0
var _wheel_inertia := 1.0
var _mot := 0.0 # ramped engine target (rad/s, Godot sign: + = forward)
var _boost_t := 0.0 # speed-boost pad timer (s) — while > 0 the truck surges
var _pivots := {}
var _air_input := 0.0
var _air_time := 0.0 # SOLVE: continuous both-wheels-off time (s) — flip boost gate
var _air_rot_acc := 0.0 # SOLVE: unwrapped chassis rotation (rad) in this flight — flip governor
var mud_strength := 0.0 # build-30: 0..1 in an omdurman mud pit (main reads it for splash)
var _mud_coat := 0.0 # build-30: brown coating on the tyres, decays after the pit
var _coat_sprites: Array[Sprite2D] = []
var _friction_base := 1.1 # build-30: tyre friction before mud scaling

func apply_upgrades(engine_level: int, tires_level: int) -> void:
	engine_torque = Upgrades.engine_torque_for(cfg.ENGINE_TORQUE, engine_level)
	max_speed_px = Upgrades.engine_max_speed_for(cfg.MAX_SPEED_PX, engine_level)
	var friction: float = Upgrades.tire_friction_for(cfg.WHEEL_FRICTION, tires_level) * T_FRICTION
	_friction_base = friction
	for mat in _wheel_mats:
		mat.friction = friction
	print("[UPGRADES] vehicle=%s engine_lv=%d torque=%.0f max_speed=%.0f tires_lv=%d friction=%.2f" % [
		vehicle_id, engine_level, engine_torque, max_speed_px, tires_level, friction])

func _ready() -> void:
	# Pause safety (see FIXES2): no force accumulation while the tree is paused.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cfg = Vehicles.config_for(vehicle_id)
	engine_torque = cfg.ENGINE_TORQUE
	max_speed_px = cfg.MAX_SPEED_PX
	_pxm = PX_PER_M
	_mass_k = cfg.CHASSIS_MASS / REF_CHASSIS_MASS
	_wheel_r_px = cfg.WHEEL_RADIUS
	_build()
	print("[VEHICLE] id=%s name=%s mass=%.1fkg torque=%.0f max_speed=%.0f wheel_r=%.2fm wheelbase=%.2fm" % [
		vehicle_id, Vehicles.name_for(vehicle_id), T_CHASSIS_KG * _mass_k,
		cfg.ENGINE_TORQUE, cfg.MAX_SPEED_PX, _wheel_r_px / _pxm, cfg.WHEELBASE_PX / _pxm])

func set_gas(value: bool) -> void:
	gas = value

func set_brake(value: bool) -> void:
	brake = value

func _gravity_scale() -> float:
	var default_g: float = float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	return T_GRAVITY * _pxm / default_g / (TIME_DILATION * TIME_DILATION)

func _build() -> void:
	var length_px: float = cfg.BODY_SIZE.x * cfg.BODY_SCALE
	var height_px: float = length_px * 0.31
	var chassis_mass: float = T_CHASSIS_KG * _mass_k
	_chassis_inertia = chassis_mass * (length_px * length_px + height_px * height_px) / 12.0

	chassis = RigidBody2D.new()
	chassis.name = "Chassis"
	chassis.mass = chassis_mass
	chassis.can_sleep = false
	chassis.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	chassis.linear_damp = 0.04
	chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	chassis.center_of_mass = cfg.CENTER_OF_MASS + Vector2(12, 22)
	chassis.inertia = _chassis_inertia
	chassis.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	chassis.linear_damp = 0.0
	chassis.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	chassis.angular_damp = T_ANG_DAMP / TIME_DILATION
	chassis.gravity_scale = _gravity_scale()
	chassis.contact_monitor = true
	chassis.max_contacts_reported = 8
	add_child(chassis)

	var body_sprite := Sprite2D.new()
	body_sprite.name = "BodySprite"
	body_sprite.texture = load(cfg.BODY_TEXTURE)
	body_sprite.scale = Vector2.ONE * cfg.BODY_SCALE
	# Build-28 art: body/fenders draw OVER the wheels so tyre tops stay
	# tucked inside the arches (shallow van/bus/lorry arches included).
	# Gameplay only — the UI vehicle_display must NOT use z_index
	# (build-30 env-screen bug); it orders children instead.
	body_sprite.z_index = 2
	chassis.add_child(body_sprite)

	for i in cfg.COLLISION_RECTS.size():
		var rect: Array = cfg.COLLISION_RECTS[i]
		_add_rect_col(chassis, "Collision%d" % i, rect[0], rect[1])

	rear_wheel = _make_wheel("RearWheel", cfg.REAR_WHEEL_TEXTURE, cfg.pivot_local(cfg.REAR_PIVOT_PX))
	front_wheel = _make_wheel("FrontWheel", cfg.FRONT_WHEEL_TEXTURE, cfg.pivot_local(cfg.FRONT_PIVOT_PX))
	_pivots[rear_wheel] = cfg.pivot_local(cfg.REAR_PIVOT_PX)
	_pivots[front_wheel] = cfg.pivot_local(cfg.FRONT_PIVOT_PX)
	# The wheels never collide with their own chassis (Box2D joint default).
	for w in [rear_wheel, front_wheel]:
		chassis.add_collision_exception_with(w)
		w.add_collision_exception_with(chassis)
	rear_wheel.add_collision_exception_with(front_wheel)
	front_wheel.add_collision_exception_with(rear_wheel)
	# Build-30: mud coating discs over the tyres (alpha driven by
	# _mud_coat in _physics_process; invisible outside mud pits).
	for w in [rear_wheel, front_wheel]:
		var coat := Sprite2D.new()
		coat.name = "MudCoat"
		coat.texture = _make_coat_texture()
		coat.scale = Vector2.ONE * (_wheel_r_px * 2.0 / 48.0)
		coat.z_index = 3 # over the tyre (and the fender lip it overlaps)
		coat.modulate = Color(1, 1, 1, 0)
		w.add_child(coat)
		_coat_sprites.append(coat)

# Blotchy brown disc texture for the mud coating (code-drawn, 48x48).
func _make_coat_texture() -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d: float = Vector2(x - 23.5, y - 23.5).length() / 24.0
			if d >= 1.0:
				continue
			var blotch: float = 0.72 + 0.28 * sin(float(x) * 0.55 + float(y) * 0.83) \
				* sin(float(x) * 0.21 - float(y) * 0.47)
			var a: float = clampf((1.0 - d * d) * blotch, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.30, 0.19, 0.09, a))
	return ImageTexture.create_from_image(img)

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
	wheel.mass = T_WHEEL_KG * _mass_k
	wheel.can_sleep = false
	wheel.inertia = 0.5 * wheel.mass * _wheel_r_px * _wheel_r_px
	_wheel_inertia = wheel.inertia
	wheel.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	wheel.linear_damp = 0.0
	wheel.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	wheel.angular_damp = T_WHEEL_ANG_DAMP / TIME_DILATION
	wheel.gravity_scale = _gravity_scale()
	wheel.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	wheel.contact_monitor = true
	wheel.max_contacts_reported = 4
	wheel.position = pivot
	var mat := PhysicsMaterial.new()
	mat.friction = cfg.WHEEL_FRICTION * T_FRICTION
	_friction_base = mat.friction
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
	circle.radius = _wheel_r_px
	col.shape = circle
	wheel.add_child(col)
	return wheel

# Distance from the chassis centre down to the lowest wheel bottom.
func wheel_drop() -> float:
	return maxf(cfg.pivot_local(cfg.REAR_PIVOT_PX).y,
		cfg.pivot_local(cfg.FRONT_PIVOT_PX).y) + cfg.WHEEL_RADIUS

# ------------------------------------------------------------------
# Wheel joint, rebuilt by hand (spring + axis constraint + limits).
# ------------------------------------------------------------------
func _solve_wheel(w: RigidBody2D, dt: float) -> void:
	var pivot: Vector2 = _pivots[w]
	var xf: Transform2D = chassis.global_transform
	var axis_up: Vector2 = -xf.y.normalized() # chassis up, in world space
	var axis_x: Vector2 = xf.x.normalized()
	var anchor: Vector2 = xf * pivot
	var com: Vector2 = xf * chassis.center_of_mass
	var r: Vector2 = anchor - com
	var anchor_vel: Vector2 = chassis.linear_velocity \
		+ chassis.angular_velocity * Vector2(-r.y, r.x)
	var rel: Vector2 = w.global_position - anchor
	var rel_vel: Vector2 = w.linear_velocity - anchor_vel
	var apply_at: Vector2 = anchor - chassis.global_position # offset from body origin
	var inv_mw: float = 1.0 / w.mass
	var inv_mc: float = 1.0 / chassis.mass
	var inv_ic: float = 1.0 / _chassis_inertia

	# 1) spring-damper along the axis (translation 0 = rest, + = compressed)
	# 2026-12-09 (his order): weight-transfer lean — the truck leans
	# BACK (nose up) on gas and FORWARD (nose down) on brake, like a
	# real car squatting on launch and diving on braking. Done by
	# shifting the spring rest point per wheel: a NEGATIVE offset
	# here REDUCES the upward spring force at that end, so the
	# chassis drops there (a positive offset would raise it — the
	# sign was verified backwards once and fixed). Gas: rear -14
	# (drops, nose up), front +7. Brake: front -12 (drops, nose
	# down), rear +6. The offset scales with speed (gas lean
	# strongest at launch, brake lean stronger at speed). This is
	# a small pitch (a few degrees), NOT the cancelled flip — it
	# only tilts the truck while grounded and never rotates it in
	# the air.
	var _lgas: bool = gas or auto_gas
	var _lbrake: bool = brake
	var _lspd: float = absf(chassis.linear_velocity.x)
	var _loff: float = 0.0
	if _lgas and not _lbrake:
		var _launch: float = clampf(1.0 - _lspd / 450.0, 0.35, 1.0)
		_loff = -24.0 * _launch if w == rear_wheel else 12.0 * _launch
	elif _lbrake:
		var _dive: float = clampf(0.4 + _lspd / 450.0, 0.4, 1.0)
		_loff = 10.0 * _dive if w == rear_wheel else -20.0 * _dive
	var s: float = rel.dot(axis_up) + _loff
	var vs: float = rel_vel.dot(axis_up)
	var omega: float = TAU * T_SUS_HZ / TIME_DILATION
	var m_eff: float = T_SUS_EFF_KG * _mass_k
	var k: float = m_eff * omega * omega
	var c: float = 2.0 * T_SUS_ZETA * m_eff * omega
	var m_red: float = 1.0 / (inv_mw + inv_mc * 2.0)
	c = minf(c, m_red / dt) # explicit-integration stability cap
	var f: float = -k * s - c * vs
	w.apply_central_force(axis_up * f)
	chassis.apply_force(-axis_up * f, apply_at)

	# 2) keep the wheel on the axis (prismatic part): velocity-level impulse
	var cx: float = rel.dot(axis_x)
	var vx: float = rel_vel.dot(axis_x)
	var rcx: float = r.cross(axis_x)
	var inv_x: float = inv_mw + inv_mc + rcx * rcx * inv_ic
	var lam_x: float = -(vx + T_BAUMGARTE * cx / dt) / inv_x
	w.apply_central_impulse(axis_x * lam_x)
	chassis.apply_impulse(-axis_x * lam_x, apply_at)

	# 3) travel limits (one-sided impulses along the axis)
	# 2026-12-10 (his order: wheels must stay INSIDE the body):
	# the droop limit clamps the RAW wheel-to-pivot displacement
	# (rel.dot(axis_up)), NOT s — the lean offset (_loff) used to
	# extend the droop limit by up to 24 px on top of the 28 px
	# travel, so at full droop + lean the wheel top dropped below
	# the body bottom edge and the wheel looked detached/hanging
	# outside the body. Clamping the raw displacement keeps the
	# wheel top ~15 px inside the arch at all times (pivot is
	# 3.5 px above the body bottom, wheel radius 39.9 px, so a
	# 28 px droop leaves the top 15 px inside). The compression
	# limit still uses s (the spring displacement) as before.
	var up_lim: float = T_TRAVEL_UP * _pxm
	var dn_lim: float = T_TRAVEL_DOWN * _pxm
	var raw_d: float = rel.dot(axis_up)
	var rcy: float = r.cross(axis_up)
	var inv_y: float = inv_mw + inv_mc + rcy * rcy * inv_ic
	if s > up_lim:
		var lam_u: float = minf(-(vs + T_BAUMGARTE * (s - up_lim) / dt) / inv_y, 0.0)
		w.apply_central_impulse(axis_up * lam_u)
		chassis.apply_impulse(-axis_up * lam_u, apply_at)
	elif raw_d < -dn_lim:
		var lam_d: float = maxf(-(vs - T_BAUMGARTE * (-dn_lim - raw_d) / dt) / inv_y, 0.0)
		w.apply_central_impulse(axis_up * lam_d)
		chassis.apply_impulse(-axis_up * lam_d, apply_at)

# Box2D-style motor: reach `target` angular speed using at most `max_t` torque.
# The reaction goes into the chassis (that is what makes wheelies happen).
func _motor(w: RigidBody2D, target: float, max_t: float, dt: float, reaction: float = 0.45) -> void:
	var t: float = clampf(_wheel_inertia * (target - w.angular_velocity) / dt, -max_t, max_t)
	w.apply_torque(t)
	chassis.apply_torque(-t * reaction)

func _physics_process(dt: float) -> void:
	if chassis.freeze:
		return
	_solve_wheel(rear_wheel, dt)
	_solve_wheel(front_wheel, dt)

	var want_gas: bool = gas or auto_gas \
		or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_UP)
	var want_brake: bool = brake \
		or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_DOWN)
	want_gas = want_gas and not engine_disabled

	var td: float = TIME_DILATION
	var td2: float = td * td
	var px2: float = _pxm * _pxm
	var vx_ms: float = chassis.linear_velocity.x / _pxm * td # in prototype m/s
	var wheel_r_m: float = _wheel_r_px / _pxm
	var top_ms: float = T_TOP_SPEED_MS * max_speed_px / REF_MAX_SPEED_PX / td
	var top_w: float = top_ms / wheel_r_m
	var torque_px: float = T_TORQUE * (engine_torque / REF_ENGINE_TORQUE) * px2 / td2
	if TerrainGenerator.HCR_MODE:
		torque_px *= HCR_TORQUE_MULT
	var brake_px: float = T_BRAKE_TORQUE * (cfg.BRAKE_TORQUE / REF_BRAKE_TORQUE) * px2 / td2
	var coast_px: float = T_COAST_TORQUE * px2 / td2
	# Build-31 (his «كل سيارة سرعتها حسب حجمها وبداية تحركها حسب
	# حجمها»): launch strength by size. cfg.LAUNCH_MULT scales the
	# drive torque and the motor ramp at low speed (small/light =
	# quick off the line, big/heavy = lazy), fading to neutral by
	# 45% of top speed so cruising/climbing torque is unchanged.
	# Reverse stays neutral (mud escape depends on it).
	var speed_frac_top: float = clampf(absf(chassis.linear_velocity.x) \
		/ maxf(top_ms * _pxm, 1.0), 0.0, 1.0)
	var launch_k: float = lerpf(cfg.LAUNCH_MULT, 1.0,
		clampf(speed_frac_top / 0.45, 0.0, 1.0))

	var airborne: bool = _is_airborne()
	# Build-31 (his «قلل الطيران خلها اكثر ثابتة في الارض»): aero
	# downforce — up to ~55% of gravity at top speed, nothing at a
	# crawl, so launches/climbs are untouched but crests and ridge
	# drops keep the tyres planted instead of floating. It keeps
	# acting at 65% while airborne (aero load does not vanish when
	# the wheels leave the road), so a hop falls back to the road
	# quickly instead of sailing — measured max_air 1.26 s -> target
	# under build-30's 0.97 s with steeper hills than build-30.
	var g_px: float = T_GRAVITY * _pxm / td2
	var aero_k: float = 1.0 if not airborne else 0.65
	chassis.apply_central_force(Vector2(0.0,
		0.55 * aero_k * g_px * speed_frac_top * speed_frac_top * chassis.mass))
	# Build-31 launch-by-size, part 2: measured launch is grip/
	# geometry-limited (أمجاد's very low COM gives it the WORST
	# launch of the nine despite the strongest torque scaling), so
	# torque/ramp scaling alone cannot order it. This direct
	# low-speed drive force can: (launch_k - 1) * ~350 px/s^2 of
	# extra accel for small/light, the same as drag for big/heavy,
	# grounded + gas only, fading out with launch_k by 45% of top
	# speed. Reverse and cruising are untouched. It also fades out
	# in mud (mud_strength from last frame): the pit's own torque
	# cut governs there, and stacking launch drag on it bogged the
	# lorry in omdurman (drive-to 700 stuck at 520 m).
	if want_gas and not airborne:
		chassis.apply_central_force(chassis.global_transform.x.normalized() \
			* (launch_k - 1.0) * 500.0 * chassis.mass * (1.0 - mud_strength))
	reverse = false
	var target := 0.0
	var tr := 0.0 # rear motor max torque
	var tf := 0.0 # front motor max torque
	if want_gas:
		target = top_w
		tr = torque_px * launch_k # build-31 launch-by-size (fades with speed)
	elif want_brake:
		if not airborne and vx_ms < T_REVERSE_BELOW_MS:
			reverse = true
			target = -top_w * T_REVERSE_FRAC
			tr = torque_px * 0.6
			if engine_disabled:
				tr = 0.0
		else:
			target = 0.0
			tr = brake_px
			tf = brake_px
	else:
		# SOLVE (2026-12-07): no engine braking while airborne. With
		# gas off in the air the coast torque braked the rear wheel to
		# a dead stop (measured 13.3 -> 0 rad/s over one flight), so
		# the truck landed on a dead drive wheel and tipped forward
		# over its nose (the k=19 kicker wedge at ~1000 m). In the
		# air the wheel free-spins (HCR feel); on the ground the
		# engine braking still applies.
		tr = 0.0 if _is_airborne() else coast_px

	if want_gas:
		# Build-31: motor spin-up ramp scales with launch_k^2 (the
		# ramp, not the torque cap, is what limits the first second —
		# measured: torque-only scaling barely moved أمجاد's launch),
		# so small cars jump off the line and the lorry rolls away
		# slowly.
		var ramp: float = T_ACCEL * launch_k * launch_k / td2 * dt
		_mot += clampf(target - _mot, -ramp, ramp)
	else:
		_mot = target
	# Hill Climb wheelie (2026-12-09, his video + corrections):
	# in HCR the jeep's nose lifts when you press gas, but it
	# does it SLOWLY and stays STABLE — it does not flip over
	# quickly. His corrections: «لازم يكون في ثبات» then
	# «لا تزال تتشقلب بسهولة وترتفع العجلات الامامية بسهولة
	# خففها اكثر». So the reaction keeps coming down: 1.0
	# flipped it over backwards, 0.7 was worse, 0.55 still
	# lifts the front wheels too easily. 0.40 is the balance:
	# the truck stays planted on gas (only a faint nose lift)
	# yet still leaves the big jump with enough nose-up to
	# complete the 360 (0.30 left it 8 deg short at 352 deg).
	# In the air the reaction stays 0.0 (manual pitch owns it).
	var reaction: float = 0.0 if airborne else (HCR_REACTION if TerrainGenerator.HCR_MODE else 0.08)
	# 2026-12-09 — mud / water surfaces (his order). Mud (dirt roads):
	# heavy drag + weak engine, so the truck struggles to climb out.
	# Water (asphalt): the tyres slip, so the drive torque drops and
	# the truck slides instead of gripping. Only on the ground.
	# Progressive resistance applies across the entire obstacle, including short hops.
	var surface: int = TerrainGenerator.surface_at(chassis.global_position.x)
	var speed: float = absf(chassis.linear_velocity.x)
	var limit: float = max_speed_px * 0.70
	var resistance := 0.0
	# 2026-12-09 (reasonable difficulty): limits softened +10 pts vs
	# balanced challenge 3 (mud 40->50, sand 48->58, water 55->65,
	# rock 60->70) and drag reduced — the truck was averaging only
	# ~9-10 m/s and the finish test went flaky (2 passes at 261-271 s,
	# 2 fails at ~2845 m in 300 s). The obstacles still slow it
	# clearly, but it now holds enough speed to finish reliably.
	# Fuel was ruled out (diagnostic run: all 6 cans collected, never
	# ran dry) — the bottleneck was pure speed through the zones.
	match surface:
		# 2026-12-09 (harder + more exciting): limits at build-21
		# values (mud 50, sand 58, water 65, rock 70) — loosening
		# them to 58/64/70/76 did NOT help leg 5 (the truck ran dry
		# at 2114 m vs 2133 m before: the bottleneck is the big
		# jump pit climb, not the surface caps), so the build-21
		# limits are kept and the pit is fixed instead. The
		# surfaces are still harder than build-21 overall because
		# they are far more frequent (spacing 650 vs 780, more
		# mud/water slots) and the hills/fuel are harder.
		TerrainGenerator.SURF_MUD:
			# Build-30 omdurman mud pits (his «قلل عزم السيارة وخلها
			# توحل فيها علي حسب حجم حفرة الوحل»): everything scales
			# with pit size/depth via mud_strength — engine torque
			# cut, heavy drag, low speed cap, tyres lose grip and
			# spin, wheels sink. Reverse is cut less, so rocking
			# gas/brake is the way out of a big pit.
			mud_strength = TerrainGenerator.mud_strength_at(chassis.global_position.x)
			limit *= lerpf(0.75, 0.32, mud_strength)
			resistance = lerpf(1.2, 3.0, mud_strength)
			if want_gas: tr *= lerpf(0.92, 0.52, mud_strength)
			if reverse: tr *= lerpf(0.95, 0.72, mud_strength)
			if not airborne:
				var sink: float = mud_strength \
					* clampf(1.0 - speed / 280.0, 0.25, 1.0)
				for w in [rear_wheel, front_wheel]:
					w.apply_central_impulse(
						Vector2(0.0, 220.0 * sink * w.mass * dt))
		TerrainGenerator.SURF_SAND:
			# Build-30 desert soft sand: stronger drag than the old
			# generic sand so patches between the rocks really slow
			# the truck (Hill Climb desert character).
			var ss: float = TerrainGenerator.sand_strength_at(chassis.global_position.x)
			limit *= lerpf(0.72, 0.48, ss)
			resistance = lerpf(1.1, 2.0, ss)
			if want_gas: tr *= lerpf(0.94, 0.82, ss)
		TerrainGenerator.SURF_WATER:
			limit *= 0.65
			resistance = 1.6
			if want_gas: tr *= 0.85
		TerrainGenerator.SURF_ROCK:
			limit *= 0.70
			resistance = 1.2
			if want_gas: tr *= 0.90
		TerrainGenerator.SURF_SLICK:
			# 2026-12-10 — OIL SLICK: tyres lose grip. Weak drive
			# AND weak brakes, so the truck slides through it instead
			# of gripping. No speed cap and no resistance impulse:
			# momentum carries it across, and it cannot get stuck
			# here — the slick is flat road, the only penalty is
			# control (longer braking, slower launch).
			tr *= 0.45
			tf *= 0.40
		TerrainGenerator.SURF_BOOST:
			# Green chevron pad: arm a 1.5 s burst (refreshed every
			# frame while the truck is on the pad). Applied below.
			if not airborne:
				_boost_t = 1.5
	# Build-30: mud grip loss + tyre coating. Friction scales down in
	# the pit (wheels spin and throw mud instead of gripping); the
	# brown coating builds up in the pit and wears off slowly after.
	if surface != TerrainGenerator.SURF_MUD:
		mud_strength = 0.0
	var fric_mult: float = lerpf(1.0, 0.45, mud_strength)
	for mat in _wheel_mats:
		mat.friction = _friction_base * fric_mult
	if mud_strength > _mud_coat:
		_mud_coat = move_toward(_mud_coat, mud_strength, 2.5 * dt)
	else:
		_mud_coat = move_toward(_mud_coat, mud_strength, 0.06 * dt)
	for coat in _coat_sprites:
		coat.modulate.a = 0.78 * _mud_coat
	if resistance > 0.0 and speed > limit:
		var excess: float = speed - limit
		var dv: float = minf(excess, excess * resistance * dt)
		for body in [chassis, rear_wheel, front_wheel]:
			body.apply_central_impulse(Vector2(-signf(chassis.linear_velocity.x) * dv * body.mass, 0.0))
		if want_gas:
			tr *= clampf(limit / maxf(speed, 1.0), 0.65, 1.0)
	# Speed boost: while the timer runs, raise the motor target
	# (+35% top speed) and the torque (+60%) so the truck actually
	# surges instead of just spinning harder against the same cap.
	# Only while gassing (a coasting truck is not pushed); the timer
	# still ticks down so the burst cannot be saved up. (The pads
	# sit just past the hill crests, so the burst fires on the
	# landing, not into a launch.)
	if _boost_t > 0.0:
		_boost_t -= dt
		if want_gas:
			_mot = top_w * 1.35
			tr *= 1.6
	# Follow the local road pitch while either tyre is in contact.
	# (2026-12-09: three variants were tried to stop the assist
	# slamming the truck nose-down on the big jump's cliff lip —
	# a slope clamp, a both-wheels condition, and a cliff-edge
	# skip — but ALL of them caused an accidental flip in the 8 s
	# autotest (flips=1, 370-425 deg), while the original
	# unclamped assist had flips=0. So the original assist is
	# restored; the big jump crash is handled by the lip geometry,
	# not by weakening the assist.)
	if not airborne:
		var x: float = chassis.global_position.x
		var slope: float = atan2(TerrainGenerator.ground_y(x + 100.0) - TerrainGenerator.ground_y(x - 100.0), 200.0)
		var error: float = wrapf(slope - chassis.rotation, -PI, PI)
		var assist_k: float = HCR_GROUND_ASSIST if TerrainGenerator.HCR_MODE else 1.0
		chassis.apply_torque(_chassis_inertia * clampf(error * 9.0 * assist_k - chassis.angular_velocity * 4.0, -8.0, 8.0))
	# Low-speed traction recovery: front axle assists only when struggling.
	if not airborne and (want_gas or reverse) and speed < 120.0:
		var assist: float = 1.0 - speed / 120.0
		_motor(front_wheel, _mot, tr * 0.45 * assist, dt, 0.0)
	else:
		_motor(front_wheel, 0.0, tf, dt, reaction)
	_motor(rear_wheel, _mot, tr, dt, reaction)

	# Manual pitch control — Hill Climb style (v1.6, kept exactly as
	# خالد asked): the pedals steer the truck in the air, on ANY jump.
	# Gas = nose-up (backflip), brake = nose-down (frontflip).
	# Positive rotation is nose-down in Godot. No gating, no
	# auto-levelling, no forced flip — the player controls it, like HCR.
	# (The agent's earlier big-jump-only gating was removed on his
	# order; it made the truck faster in a straight line but it is not
	# how Hill Climb works.)
	# 2026-12-09 (his order «الغيي القلدة»): the flip is CANCELLED.
	# Target spin is 0.0: the pedals no longer rotate the truck in
	# the air, and the torque below DAMPENS any launch rotation back
	# to level, so the truck flies flat and lands on its wheels
	# instead of flipping. The big jump is still a jump (airtime +
	# landing), just not a flip. Stunt rewards for full turns are
	# unearnable now — they pay only on a completed flip, which
	# cannot happen. Do not re-enable the spin without his explicit
	# order. (The flip returned as a skill move in build-21/22 at
	# spin 5.5-6.5, but his phone verdict on build-22 was that the
	# car flies/flips too easily again, so it is off.)
	if airborne and chassis.get_contact_count() == 0:
		_air_time += dt
		var direction: float = float(want_brake) - float(want_gas)
		_air_input = move_toward(_air_input, direction, 12.0 * dt)
		var agility: float = clampf(cfg.AIR_CONTROL_TORQUE / REF_AIR_TORQUE / _mass_k, 0.80, 1.20)
		var spin_rate: float = HCR_AIR_SPIN if TerrainGenerator.HCR_MODE else 0.0
		var target_spin: float = _air_input * spin_rate * agility
		var acceleration: float = clampf((target_spin - chassis.angular_velocity) * 5.0, -8.0, 8.0)
		# No forced flip or automatic upright snap; release gently damps spin.
		if direction == 0.0 and absf(_air_input) < 0.01:
			acceleration = -chassis.angular_velocity * 3.0
		chassis.apply_torque(_chassis_inertia * acceleration)
	else:
		_air_time = 0.0
		_air_input = 0.0
		_air_rot_acc = 0.0

func is_in_air() -> bool:
	return _air_time > 0.08

func _is_airborne() -> bool:
	return rear_wheel.get_contact_count() == 0 and front_wheel.get_contact_count() == 0

func stop_for_result() -> void:
	# A run result is a hard stop, not just a UI overlay: clear held inputs
	# and freeze the complete vehicle so it cannot roll away behind the card.
	gas = false
	brake = false
	reverse = false
	auto_gas = false
	for body in [chassis, rear_wheel, front_wheel]:
		body.linear_velocity = Vector2.ZERO
		body.angular_velocity = 0.0
		body.freeze = true

func reset_to(pos: Vector2, keep_frozen: bool = false) -> void:
	# Teleport through the physics server (FIXES2: setting global_position
	# on a RigidBody2D from an input callback gets reverted on the web build).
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
		w.reset_physics_interpolation()
	chassis.reset_physics_interpolation()
	_mot = 0.0
	_air_input = 0.0
	_air_time = 0.0
	if not keep_frozen:
		_unfreeze_after_physics_frame()

func _set_body_state(body: RigidBody2D, pos: Vector2) -> void:
	var rid: RID = body.get_rid()
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, pos))
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)

func _unfreeze_after_physics_frame() -> void:
	await get_tree().physics_frame
	if not is_instance_valid(chassis) or not is_instance_valid(rear_wheel) \
		or not is_instance_valid(front_wheel):
		return
	chassis.freeze = false
	rear_wheel.freeze = false
	front_wheel.freeze = false
