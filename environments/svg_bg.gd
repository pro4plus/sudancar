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

var env_id := "khartoum"
var _layer: ParallaxLayer

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or _layer == null:
		return
	var road_screen: Vector2 = get_viewport().get_canvas_transform() * Vector2(cam.global_position.x, TerrainGenerator.ground_y(cam.global_position.x))
	# 2026-12-09 — building bases measured on a gameplay screenshot:
	# bases sat at screen y~490 while the terrain road line was at
	# y~528 (a ~38 px float — the «hanging in the air» look). The strip
	# road (strip y=490) must sit ~35 px lower so the bases land on the
	# terrain road line: offset 45 -> 80. The strip then leaves the top
	# ~35 px of the screen uncovered; the clear colour (set in _ready
	# to this env's sky-top colour) fills that band seamlessly.
	_layer.motion_offset.y = road_screen.y - 490.0 + 80.0

# Sky-top colour per environment (top row of each SVG's sky gradient).
# Used as the viewport clear colour so the band above the shifted strip
# blends into the sky instead of showing a dark gap.
const SKY_TOP := {
	"khartoum": Color("3575b5"),
	"omdurman": Color("3f80b8"),
	"nile": Color("2c82c9"),
	"desert": Color("d97b38"),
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
	layer.motion_mirroring = Vector2(STRIP_W, 0.0)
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
		# Sprite is centred: x = chunk centre, y = 360 so the strip
		# top is at screen y=0 and its road (y=490) sits on the
		# terrain baseline.
		spr.position = Vector2(i * CHUNK_W + CHUNK_W * 0.5, STRIP_H * 0.5)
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
