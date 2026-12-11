# SVG environment background (2026-12-09, his zip).
#
# The four environments are now the SVG illustrations he sent
# (sudancar_environments_96000_12_zwxs.zip): each is a 96000x720
# panoramic strip with sky / far / mid / props / road layers.
# They are rasterised to 12 PNG chunks of 8000x720 (assets/env_bg/)
# because a 96000 px texture exceeds the GPU limit.
#
# The strip is shown as ONE parallax layer at motion_scale 0.5
# (midground speed, like the old procedural mid layer) with
# motion_mirroring 96000 so it tiles along the 3000 m track
# (the strip covers ~1012 m at world scale, so it repeats ~3x).
# The strip's road sits at screen y=490, aligned with the
# terrain baseline (~480); the procedural terrain is drawn on
# top, so the SVG road is a backdrop behind the drivable surface.
class_name SvgEnvBg
extends Node2D

const CHUNKS := 12
const CHUNK_W := 8000.0
const STRIP_W := 96000.0
const STRIP_H := 720.0
const MOTION_SCALE := 0.5
# Build-30 (his order: «الفراغ رجع اللي يخلي المباني كانها معلقة في
# الهوا»): the strip is scaled up a little (buildings bigger, less
# empty sky) and a dirt "skirt" fills from the building-base line to
# the bottom of the screen, so where the hilly road dips below the
# flat strip the gap reads as background ground, never as sky under
# floating buildings. The terrain dirt covers the skirt wherever the
# road is higher.
const STRIP_SCALE := 1.12
const BASE_STRIP_Y := 452.0 # building bases in strip coordinates
const SINK := 52.0 # px the strip road sits below the terrain road line

var env_id := "khartoum"
var _layer: ParallaxLayer
var _skirt: ColorRect

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or _layer == null:
		return
	var road_screen: Vector2 = get_viewport().get_canvas_transform() * Vector2(cam.global_position.x, TerrainGenerator.ground_y(cam.global_position.x))
	_layer.motion_offset.y = road_screen.y - 490.0 * STRIP_SCALE + SINK
	if _skirt != null:
		# Skirt top = building-base line on screen.
		# Desert props (tents/stalls) hang below the base line in the
		# strip; dropping the skirt there keeps them whole while palm
		# trunks still read grounded.
		var drop: float = 30.0 if env_id == "desert" else 0.0
		_skirt.offset_top = BASE_STRIP_Y * STRIP_SCALE + _layer.motion_offset.y - 2.0 + drop

# Sky-top colour per environment (top row of each SVG's sky gradient).
# Used as the viewport clear colour so the band above the shifted strip
# blends into the sky instead of showing a dark gap.
const SKY_TOP := {
	"khartoum": Color("3575b5"),
	"omdurman": Color("3f80b8"),
	"nile": Color("2c82c9"),
	"desert": Color("d97b38"),
}

# Dirt skirt colour per environment (terrain dirt, darkened so the
# background ground reads behind the drivable road).
const SKIRT := {
	"khartoum": Color("544636"),
	"omdurman": Color("5f3f24"),
	"nile": Color("46545a"),
	"desert": Color("9a7240"),
}

func _ready() -> void:
	# Fill the band above the shifted strip with this env's sky colour.
	if SKY_TOP.has(env_id):
		RenderingServer.set_default_clear_color(SKY_TOP[env_id])
	var bg := ParallaxBackground.new()
	add_child(bg)
	var layer := ParallaxLayer.new()
	_layer = layer
	layer.motion_scale = Vector2(MOTION_SCALE, 0.0)
	layer.motion_mirroring = Vector2(STRIP_W * STRIP_SCALE, 0.0)
	bg.add_child(layer)
	for i in CHUNKS:
		var path := "res://assets/env_bg/%s/%s_%02d.png" % [env_id, env_id, i]
		# Primary: the imported texture (works in the exported APK,
		# where CI imports the PNGs to .ctex). Fallback: raw PNG via
		# ImageTexture (the sandbox Godot does not import new PNGs,
		# so load() finds nothing there — this path is only for
		# local testing).
		var tex: Texture2D = load(path)
		if tex == null:
			var img := Image.load_from_file(path)
			if img == null:
				continue
			tex = ImageTexture.create_from_image(img)
		var spr := Sprite2D.new()
		spr.texture = tex
		# Sprite is centred; scaled by STRIP_SCALE (build-30) so the
		# buildings are bigger and the sky band smaller.
		spr.scale = Vector2.ONE * STRIP_SCALE
		spr.position = Vector2((i * CHUNK_W + CHUNK_W * 0.5) * STRIP_SCALE,
			STRIP_H * 0.5 * STRIP_SCALE)
		layer.add_child(spr)
	# 2026-12-09 — the SVG sky is mostly empty gradient, so the
	# screen showed a big blank blue band above the road (his
	# «البيئة جاية فيها فراغ»). A slow cloud layer in front of the
	# strip fills the sky: soft white cloud puffs scattered across
	# the upper half, drifting slower than the strip (parallax
	# 0.25), so the sky never looks empty.
	var cloud_layer := ParallaxLayer.new()
	cloud_layer.motion_scale = Vector2(0.25, 0.0)
	cloud_layer.motion_mirroring = Vector2(STRIP_W, 0.0)
	bg.add_child(cloud_layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for ci in range(28):
		var cx: float = rng.randf_range(0.0, STRIP_W)
		var cy: float = rng.randf_range(40.0, 300.0)
		var cw: float = rng.randf_range(120.0, 320.0)
		var ch: float = cw * rng.randf_range(0.28, 0.42)
		var cloud := Polygon2D.new()
		var pts := PackedVector2Array()
		var n: int = 20
		for pi in range(n):
			var a: float = TAU * float(pi) / float(n)
			# Lumpy cloud: radius varies with a low-frequency wobble.
			var r: float = 1.0 + 0.18 * sin(a * 3.0 + float(ci))
			pts.append(Vector2(cos(a) * cw * 0.5 * r, sin(a) * ch * 0.5 * r))
		cloud.polygon = pts
		cloud.position = Vector2(cx, cy)
		cloud.color = Color(1.0, 1.0, 1.0, 0.85)
		cloud_layer.add_child(cloud)
	# Build-30 dirt skirt (see STRIP_SCALE note): fills from the
	# building-base line to the bottom of the screen so buildings
	# never float over sky where the road dips. Added last in the
	# background canvas, so it covers the strip's own road band;
	# the terrain (world canvas) covers it wherever the road is
	# higher. Top edge follows the base line in _process.
	_skirt = ColorRect.new()
	_skirt.color = SKIRT.get(env_id, SKIRT["khartoum"])
	_skirt.anchor_left = 0.0
	_skirt.anchor_right = 1.0
	_skirt.anchor_top = 0.0
	_skirt.anchor_bottom = 1.0
	_skirt.offset_top = 520.0
	_skirt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_skirt)
