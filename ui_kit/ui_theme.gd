# Mishwar Sudan UI kit — shared look (chunky Hill Climb–style buttons, navy
# panels, gold title). Everything is built in code, like the rest of the
# project, and uses the project's Noto Sans Arabic fonts.
class_name MUI
extends RefCounted

const INK := Color("0a1624")
const NAVY := Color("17304a")
const NAVY_L := Color("2c4e73")
const GOLD := Color("ffd23a")
const WHITE := Color("ffffff")
const GREEN_TXT := Color("8cff5a")
const RED_TXT := Color("ff6a5a")

# base, hover, pressed
const KINDS := {
	"green": [Color("168a65"), Color("5fe043"), Color("2f9a1c")],
	"blue": [Color("2566a5"), Color("52a6ff"), Color("1f68c4")],
	"orange": [Color("f59a1e"), Color("ffb23d"), Color("c97410")],
	"red": [Color("e8473a"), Color("ff6a5a"), Color("b3302a")],
	"dark": [Color("2c4e73"), Color("3a6290"), Color("1d3a58")],
}

static func font(bold: bool = true) -> Font:
	return load("res://assets/fonts/NotoSansArabic-Bold.ttf" if bold \
		else "res://assets/fonts/NotoSansArabic-Regular.ttf")

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(true)
	t.default_font_size = 22
	return t

static func box(color: Color, radius: int = 18, border: int = 2, depth: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = INK
	s.set_border_width_all(border)
	s.border_width_bottom = border + depth
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 5)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8 + depth
	return s

# Slimmer box for small in-row buttons (upgrade costs): the Arabic font's
# line height already makes buttons tall, so the default 8+16 px content
# margins push rows past the 720 px canvas. Same look, tighter padding.
static func box_slim(color: Color, radius: int = 14) -> StyleBoxFlat:
	var s := box(color, radius, 3, 4)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4 + 4
	return s

static func label(text: String, size: int = 22, color: Color = WHITE, outline: int = 5) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(true))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

static func button(text: String, kind: String = "green", size: int = 26,
		min_size: Vector2 = Vector2(180, 64)) -> Button:
	var c: Array = KINDS[kind]
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", font(true))
	b.add_theme_font_size_override("font_size", size)
	for col in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(col, WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 2)
	b.add_theme_stylebox_override("normal", box(c[0]))
	b.add_theme_stylebox_override("hover", box(c[1]))
	b.add_theme_stylebox_override("pressed", box(c[2], 18, 4, 2))
	b.add_theme_stylebox_override("disabled", box(Color("6b7480")))
	return b

static func card(color: Color = NAVY, radius: int = 24) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, 4, 6))
	return p

static func pill(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(NAVY_L, 26, 3, 3)
	s.content_margin_top = 4
	s.content_margin_bottom = 4 + 3
	p.add_theme_stylebox_override("panel", s)
	var l := label(text, 26, WHITE, 4)
	p.add_child(l)
	p.set_meta("label", l)
	return p

static func gradient_bg(top: Color, bottom: Color) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([top, bottom])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# A dune / hill: a wide rounded-top panel anchored to the bottom.
static func dune(color: Color, left: float, right: float, top: float) -> Panel:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = 600
	s.corner_radius_top_right = 600
	p.add_theme_stylebox_override("panel", s)
	p.anchor_left = left
	p.anchor_right = right
	p.anchor_top = top
	p.anchor_bottom = 1.0
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

# The vehicle's real sprites (body + two wheels) laid out from its config.
static func vehicle_display(vehicle_id: String, width: float) -> Control:
	var cfg = Vehicles.config_for(vehicle_id)
	var s: float = width / (cfg.BODY_SIZE.x * cfg.BODY_SCALE)
	var body_h: float = cfg.BODY_SIZE.y * cfg.BODY_SCALE * s
	var root := Control.new()
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body := TextureRect.new()
	body.texture = load(cfg.BODY_TEXTURE)
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.stretch_mode = TextureRect.STRETCH_SCALE
	body.layout_direction = Control.LAYOUT_DIRECTION_LTR
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size = Vector2(width, body_h)
	# Build-30 fix (his screenshot: the selected car drawn huge and
	# wheel-less over the environment cards): the body used
	# z_index = 2, which lifts it above EVERY z=0 sibling in the
	# canvas — including the environment picker opened over the
	# menu — while the wheels (z=0) stayed covered. Fenders over
	# tyre tops is now done by tree order instead: wheels are
	# added first, the body last, all at z=0.
	# The wheels hang below the body (Hilux ~33 px, lorry ~44 px at full
	# size), so the display's true height includes them; otherwise
	# containers centre the body only and the wheels overlap whatever
	# sits below (the menu buttons).
	var bottom: float = body_h
	for pair in [[cfg.REAR_WHEEL_TEXTURE, cfg.REAR_PIVOT_PX], [cfg.FRONT_WHEEL_TEXTURE, cfg.FRONT_PIVOT_PX]]:
		var tex: Texture2D = load(pair[0])
		var sz: Vector2 = tex.get_size() * cfg.WHEEL_SPRITE_SCALE * s
		var w := TextureRect.new()
		w.texture = tex
		w.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		w.stretch_mode = TextureRect.STRETCH_SCALE
		w.layout_direction = Control.LAYOUT_DIRECTION_LTR
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.size = sz
		w.position = pair[1] * cfg.BODY_SCALE * s - sz / 2.0
		root.add_child(w)
		bottom = maxf(bottom, w.position.y + sz.y)
	root.add_child(body) # last: fenders over tyre tops (build-30, no z_index)
	root.custom_minimum_size = Vector2(width, bottom)
	return root

static func stars(count: int, total: int = 3, size: int = 54) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	for i in total:
		h.add_child(MShape.new("star", GOLD if i < count else Color(1, 1, 1, 0.22), float(size)))
	return h

static func stat_bar(value: float) -> Control:
	var back := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.set_corner_radius_all(8)
	back.add_theme_stylebox_override("panel", sb)
	back.custom_minimum_size = Vector2(150, 16)
	var fill := ColorRect.new()
	fill.color = GOLD
	fill.custom_minimum_size = Vector2(maxf(6.0, 150.0 * clampf(value, 0.0, 1.0)), 16)
	fill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.add_child(fill)
	return back

static func go_to(tree: SceneTree, path: String) -> void:
	tree.change_scene_to_file(path)
