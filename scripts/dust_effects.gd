# Stage 7 dust effects: wheel dust while driving, a landing burst after
# a jump, and nothing else — no textures shipped, the puff sprite is a
# code-drawn radial gradient. Particle counts are deliberately modest
# (28 rear + 14 front + 18 burst) for the web build and later Android.
#
# Dust strength follows speed (stepped `amount`, 0..4 levels) and the
# environment: the سوق أم درمان dirt road kicks up ~1.8x the dust of
# the شارع 15 asphalt, and its dust is redder/bigger. setup(dirt) is
# called once by main when the run starts.
class_name DustEffects
extends Node2D

var _rear: CPUParticles2D
var _front: CPUParticles2D
var _burst: CPUParticles2D
var _impact: CPUParticles2D # build-28 rock-hit dust/sparks
var _exhaust: CPUParticles2D # build-28 exhaust puffs while gassing
var _mud: CPUParticles2D # build-30 mud spray from spinning wheels
var _dirt_mult := 1.0
var _rear_level := -1 # quantized emission level, so `amount` is only
	# reassigned when the level actually changes


func _ready() -> void:
	var tex := _make_puff_texture()
	_rear = _make_emitter(tex, 28, 0.7, Vector2(-1, -0.35), 40.0)
	_front = _make_emitter(tex, 14, 0.6, Vector2(-1, -0.3), 30.0)
	_burst = _make_emitter(tex, 18, 0.6, Vector2(0, -1), 55.0)
	_burst.one_shot = true
	_burst.explosiveness = 0.9
	_burst.emitting = false
	_impact = _make_emitter(tex, 16, 0.45, Vector2(0, -1), 80.0)
	_impact.one_shot = true
	_impact.explosiveness = 0.95
	_impact.emitting = false
	_impact.color = Color(0.72, 0.62, 0.48, 0.85)
	_impact.initial_velocity_min = 90.0
	_impact.initial_velocity_max = 240.0
	_impact.gravity = Vector2(0, 260)
	_impact.scale_amount_min = 0.35
	_impact.scale_amount_max = 0.9
	_exhaust = _make_emitter(tex, 12, 0.75, Vector2(-1, 0.18), 18.0)
	_exhaust.emitting = false
	_exhaust.color = Color(0.55, 0.57, 0.60, 0.42)
	_exhaust.initial_velocity_min = 45.0
	_exhaust.initial_velocity_max = 95.0
	_exhaust.gravity = Vector2(0, -35)
	_exhaust.scale_amount_min = 0.45
	_exhaust.scale_amount_max = 1.15
	# Build-30 mud spray: heavy brown droplets flung back/up off the
	# spinning drive wheel, falling under gravity (not drifting dust).
	_mud = _make_emitter(tex, 22, 0.55, Vector2(-1, -0.85), 38.0)
	_mud.emitting = false
	_mud.color = Color(0.30, 0.19, 0.09, 0.95)
	_mud.initial_velocity_min = 130.0
	_mud.initial_velocity_max = 340.0
	_mud.gravity = Vector2(0, 720)
	_mud.damping_min = 0.0
	_mud.damping_max = 20.0
	_mud.scale_amount_min = 0.22
	_mud.scale_amount_max = 0.55
	add_child(_rear)
	add_child(_front)
	add_child(_burst)
	add_child(_impact)
	add_child(_exhaust)
	add_child(_mud)


func setup(dirt: bool) -> void:
	# Dirt road: more dust, redder, slightly larger puffs. Asphalt:
	# lighter grey-tan dust, less of it. The dust is deliberately
	# LIGHTER than the road it sits on, or it vanishes into it (first
	# version used road-coloured puffs and was invisible by eye).
	_dirt_mult = 1.8 if dirt else 1.0
	var col := Color(0.82, 0.68, 0.46, 0.6) if dirt else Color(0.78, 0.72, 0.62, 0.5)
	for e in [_rear, _front, _burst]:
		e.color = col
	_rear.scale_amount_min = 0.6 if dirt else 0.5
	_rear.scale_amount_max = 1.4 if dirt else 1.1
	_front.scale_amount_min = 0.5 if dirt else 0.4
	_front.scale_amount_max = 1.0 if dirt else 0.8
	_burst.scale_amount_min = 0.8 if dirt else 0.6
	_burst.scale_amount_max = 1.6 if dirt else 1.3


func _make_puff_texture() -> Texture2D:
	# 24x24 soft round puff: white centre fading to transparent edges.
	# CPUParticles2D multiplies it by the emitter colour.
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var d: float = Vector2(x - 11.5, y - 11.5).length() / 12.0
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _make_emitter(tex: Texture2D, amount: int, lifetime: float,
		direction: Vector2, spread_deg: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = amount
	p.lifetime = lifetime
	p.emitting = false
	p.direction = direction
	p.spread = spread_deg
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 140.0
	p.gravity = Vector2(0, -25) # dust drifts up a little, then hangs
	p.damping_min = 30.0
	p.damping_max = 60.0
	# scale_amount MULTIPLIES the 24 px puff texture: 1.0 = 24 px.
	# (5..15 here made 120..360 px blobs that merged into one smudge.)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	# Fade in fast, fade out over the puff's life.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 1.0))
	ramp.add_point(0.25, Color(1, 1, 1, 0.9))
	ramp.add_point(0.7, Color(1, 1, 1, 0.5))
	p.color_ramp = ramp
	return p


# Called every frame by main. contact points are the wheel/ground touch
# points (wheel centre + wheel radius down). speed_frac 0..1.
# NOTE: CPUParticles2D has no amount_ratio (that is GPUParticles2D
# only), so intensity is stepped through `amount` in 4 levels — the
# assignment only happens when the level changes, never every frame.
func update_dust(delta: float, rear_contact: Vector2, front_contact: Vector2,
		rear_grounded: bool, front_grounded: bool, speed_frac: float) -> void:
	var driving: bool = speed_frac > 0.08
	_rear.position = rear_contact
	_front.position = front_contact
	_rear.emitting = driving and rear_grounded
	_front.emitting = driving and front_grounded
	var level: int = clampi(int(speed_frac * _dirt_mult * 4.0), 0, 4)
	if level != _rear_level:
		_rear_level = level
		# CPUParticles2D errors on amount 0, so floor at 1; emitting is
		# false at level 0 anyway (driving is false below 0.08 speed).
		_rear.amount = maxi(1, 7 * level)
		_front.amount = maxi(1, 4 * level)


# One-shot puff cloud at a landing (or any hard impact point).
func burst_at(pos: Vector2, strength: float) -> void:
	_burst.position = pos
	_burst.amount = clampi(int(18.0 * strength), 4, 18)
	_burst.restart()


# Build-28: gritty burst where the car strikes a rock.
func impact_at(pos: Vector2, strength: float) -> void:
	_impact.position = pos
	_impact.amount = clampi(int(6.0 + 14.0 * clampf(strength, 0.0, 1.0)), 6, 20)
	_impact.restart()


# Build-28: exhaust puffs from the tailpipe while gassing. The emitter
# rotates with the chassis so puffs trail backwards on slopes/flips.
func update_exhaust(pos: Vector2, rot: float, gassing: bool, speed_frac: float) -> void:
	_exhaust.position = pos
	_exhaust.rotation = rot
	_exhaust.emitting = gassing
	if gassing:
		_exhaust.amount = clampi(int(6.0 + 10.0 * clampf(speed_frac, 0.0, 1.0)), 6, 16)


# Build-30: mud spray while bogging in an omdurman pit. intensity
# 0..1 follows mud strength x wheel spin (main computes it).
func update_mud(pos: Vector2, intensity: float) -> void:
	_mud.position = pos
	_mud.emitting = intensity > 0.05
	if _mud.emitting:
		_mud.amount = clampi(int(6.0 + 20.0 * clampf(intensity, 0.0, 1.0)), 6, 26)
