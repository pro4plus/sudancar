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

func _ready() -> void:
	var bg := ParallaxBackground.new()
	add_child(bg)
	var layer := ParallaxLayer.new()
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
