# Tiny vector icons (star / play / arrows) drawn in code, so the UI never
# depends on emoji or symbol glyphs that the Arabic font may not contain.
class_name MShape
extends Control

var kind := "star"
var color := Color.WHITE
var outline := Color("0a1624")

func _init(k: String = "star", c: Color = Color.WHITE, s: float = 40.0) -> void:
	kind = k
	color = c
	custom_minimum_size = Vector2(s, s)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var sz: Vector2 = size if size != Vector2.ZERO else custom_minimum_size
	var c: Vector2 = sz / 2.0
	var r: float = minf(sz.x, sz.y) / 2.0 - 3.0
	var pts := PackedVector2Array()
	match kind:
		"star":
			for i in 10:
				var a: float = -PI / 2.0 + float(i) * PI / 5.0
				var rr: float = r if i % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
		"play":
			pts = PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.8), c + Vector2(-r * 0.5, r * 0.8), c + Vector2(r * 0.85, 0.0)])
		"left":
			pts = PackedVector2Array([c + Vector2(r * 0.5, -r * 0.8), c + Vector2(r * 0.5, r * 0.8), c + Vector2(-r * 0.7, 0.0)])
		"right":
			pts = PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.8), c + Vector2(-r * 0.5, r * 0.8), c + Vector2(r * 0.7, 0.0)])
	if pts.size() < 3:
		return
	draw_colored_polygon(pts, color)
	var loop: PackedVector2Array = pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, outline, 3.0, true)
