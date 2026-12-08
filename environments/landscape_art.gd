extends Node2D
var desert := false
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	var s := get_viewport_rect().size
	var camera := get_viewport().get_camera_2d()
	var travel: float = camera.global_position.x if camera != null else 0.0
	var horizon := s.y * 0.58
	draw_rect(Rect2(Vector2.ZERO, s), Color("f5ce91") if desert else Color("83c5e1"))
	draw_circle(Vector2(s.x * 0.78, s.y * 0.19), 45, Color("fff0b1"))
	for i in range(-2, int(s.x / 220.0) + 3):
		var x := float(i) * 220.0 - fposmod(travel * 0.12, 220.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x-100,horizon),Vector2(x+60,horizon-110),Vector2(x+260,horizon),Vector2(x+260,s.y),Vector2(x-100,s.y)]), Color("d8a66b") if desert else Color("8cae9a"))
	draw_rect(Rect2(0,horizon,s.x,s.y-horizon), Color("bd884c") if desert else Color("387e9d"))
	if not desert:
		draw_rect(Rect2(0,horizon+75,s.x,s.y), Color("a38c56"))
	for i in range(-1,int(s.x/290.0)+2):
		var x := float(i)*290.0-fposmod(travel*0.35,290.0)
		var y := horizon+90.0
		if desert:
			draw_colored_polygon(PackedVector2Array([Vector2(x-45,y),Vector2(x+20,y-45),Vector2(x+90,y)]),Color("9d714b"))
		else:
			draw_line(Vector2(x,y),Vector2(x+8,y-85),Color("775438"),8)
			for j in range(7):
				var a := PI+float(j)*PI/6.0
				draw_line(Vector2(x+8,y-85),Vector2(x+8,y-85)+Vector2(cos(a),sin(a))*38,Color("34734d"),7)
