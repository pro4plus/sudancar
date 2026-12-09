# FIXES4 HUD: HCR-style gameplay HUD — code-drawn METAL pedals
# (steel plate + punched holes + stamped Arabic label, no photos),
# speed + RPM dials bottom-centre, fuel bar + coins top-left, big
# distance + a top progress bar with a finish flag, pause/restart
# top-right. The old «مشوار السودان» title label is gone (it was
# clipped at the left edge in 1280x720 shots and is clutter in play).
# Arabic text is rendered by the engine with Noto Sans Arabic (real
# font, never baked into images). process_mode is ALWAYS so overlay
# buttons work while the tree is paused.
# NOTE: no Latin letters anywhere in HUD text — Latin glyphs are NOT in
# Noto Sans Arabic and render as tofu boxes on the phone (Stage 6).
class_name Hud
extends CanvasLayer

# ANDROID MENU FIX (2026-12-08, same as main_menu.gd): set the four
# offsets directly instead of position/size — offsets are relative to
# the anchor point and stay correct for any viewport size.
static func _lay(c: Control, preset: Control.LayoutPreset, pos: Vector2, size: Vector2) -> void:
	c.set_anchors_preset(preset)
	# RTL FIX (2026-12-08): the phone's Arabic locale mirrors left/right
	# anchors (Play/card swapped, gas/brake swapped in-game). Force LTR
	# so the layout matches the design; children inherit it.
	c.layout_direction = Control.LAYOUT_DIRECTION_LTR
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + size.x
	c.offset_bottom = pos.y + size.y


signal restart_requested
signal pause_requested
signal resume_requested
signal retry_requested
signal zoom_requested(step: int) # +1 closer, -1 farther
signal menu_requested
signal garage_requested

# FIXES4 — a metal pedal: a Button whose whole face is drawn in code
# (steel plate, top highlight, punched grip holes, stamped label).
# The Button itself carries no text (an empty string) so the engine
# draws nothing over the face; the label is drawn in _draw with the
# Arabic bold font. _held tracks the press for the pressed look
# (button_down/up also drive the vehicle; queue_redraw repaints).
class MetalPedal:
	extends Button
	var label_text := ""
	var label_size := 44
	var accent := Color(0.85, 0.87, 0.90)
	var font: Font
	var _held := false
	var _plate: StyleBoxFlat
	var _plate_pressed: StyleBoxFlat

	func setup(text: String, p_font: Font, p_size: int, p_accent: Color) -> void:
		label_text = text
		label_size = p_size
		accent = p_accent
		font = p_font
		_plate = StyleBoxFlat.new()
		_plate.bg_color = Color(0.22, 0.27, 0.31)
		_plate.corner_radius_top_left = 14
		_plate.corner_radius_top_right = 14
		_plate.corner_radius_bottom_left = 14
		_plate.corner_radius_bottom_right = 14
		_plate.border_color = Color(0.10, 0.11, 0.12)
		_plate.set_border_width_all(3)
		_plate_pressed = _plate.duplicate() as StyleBoxFlat
		_plate_pressed.bg_color = accent.darkened(0.35)
		text = ""
		focus_mode = Control.FOCUS_NONE
		add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button_down.connect(func() -> void: _held = true; queue_redraw())
		button_up.connect(func() -> void: _held = false; queue_redraw())

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		# Drop shadow under the plate.
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0, 0, 0, 0.45)
		shadow.corner_radius_top_left = 14
		shadow.corner_radius_top_right = 14
		shadow.corner_radius_bottom_left = 14
		shadow.corner_radius_bottom_right = 14
		draw_style_box(shadow, Rect2(Vector2(3, 6), Vector2(w, h)))
		var oy: float = 3.0 if _held else 0.0
		draw_style_box(_plate_pressed if _held else _plate,
			Rect2(Vector2(0, oy), Vector2(w, h)))
		# Steel sheen: lighter band near the top, darker near the bottom.
		draw_rect(Rect2(10, 8 + oy, w - 20, 18), Color(0.45, 0.50, 0.54))
		draw_rect(Rect2(10, h - 26 + oy, w - 20, 16), Color(0.15, 0.19, 0.22))
		# Accent strip (brake red / gas green / reverse amber) under the
		# top sheen — the quick way to tell the pedals apart at a glance.
		draw_rect(Rect2(10, 28 + oy, w - 20, 5), accent)
		# Punched grip holes: two rows (above and below the label),
		# dark circles with a light crescent underneath, like a drilled
		# steel plate. The rows are computed from the label band so
		# they NEVER cross the lettering — on the short reverse pedal
		# the old fixed rows (52 / h-46) punched straight through the
		# «للخلف» text — and stay clear of the accent strip (ends y~33)
		# and the bottom shade (starts y~h-26).
		var label_mid: float = h * 0.5 + float(label_size) * 0.36
		var top_row: float = maxf(42.0, label_mid - float(label_size) * 1.05)
		var bot_row: float = minf(h - 30.0, label_mid + float(label_size) * 0.85)
		for row_y in [top_row + oy, bot_row + oy]:
			for i in 4:
				var cx: float = 34.0 + float(i) * (w - 68.0) / 3.0
				var c := Vector2(cx, row_y)
				draw_circle(c, 9.0, Color(0.08, 0.08, 0.09))
				draw_arc(c + Vector2(0, 1.5), 9.0, 0.15 * PI, 0.85 * PI,
					10, Color(0.88, 0.90, 0.92), 2.0)
		# Stamped label: light emboss offset, then the dark lettering.
		if font != null:
			var baseline: float = h * 0.5 + float(label_size) * 0.36 + oy
			draw_string(font, Vector2(0, baseline + 2.0), label_text,
				HORIZONTAL_ALIGNMENT_CENTER, w, label_size,
				Color(0.85, 0.87, 0.89))
			draw_string(font, Vector2(0, baseline), label_text,
				HORIZONTAL_ALIGNMENT_CENTER, w, label_size,
				Color(0.10, 0.11, 0.12))

# FIXES4 — a round gauge dial, drawn in code: dark face, tick ring,
# red zone, needle, hub, numeric readout + Arabic caption.
class DialGauge:
	extends Control
	var caption := ""
	var readout := "0"
	var max_label := "110"
	var value := 0.0 # 0..1
	var needle_color := Color.WHITE
	var font: Font
	var font_bold: Font

	func setup(p_caption: String, p_max: String, p_needle: Color,
			p_font: Font, p_font_bold: Font) -> void:
		caption = p_caption
		max_label = p_max
		needle_color = p_needle
		font = p_font
		font_bold = p_font_bold
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 6.0)
		var r := 62.0
		# Face + rim.
		draw_circle(c, r + 5.0, Color(0.05, 0.06, 0.08, 0.88))
		draw_arc(c, r + 5.0, 0.0, TAU, 48, Color(0.75, 0.77, 0.80), 3.0)
		draw_circle(c, r, Color(0.10, 0.11, 0.14, 0.92))
		# Sweep: 135 deg (down-left) through the top to 405 deg
		# (down-right) — a 270 deg gauge like HCR's dials.
		var a0 := deg_to_rad(135.0)
		var a1 := deg_to_rad(405.0)
		# Red zone on the last fifth of the sweep.
		draw_arc(c, r - 6.0, lerpf(a0, a1, 0.8), a1, 24,
			Color(0.90, 0.20, 0.15), 5.0)
		# Ticks: 9 majors. Only the TOP number is drawn (the middle of
		# the sweep): the 0 / max numbers sit at the bottom corners of
		# the dial, on the same row as the digital readout, and read as
		# one cluttered line ("0 42 90"). The needle + readout carry
		# the scale on their own.
		for i in 9:
			var f: float = float(i) / 8.0
			var a: float = lerpf(a0, a1, f)
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * (r - 8.0), c + dir * (r - 18.0),
				Color(0.85, 0.87, 0.90), 3.0)
			if i == 4:
				var num := str(int(round(float(max_label) * 0.5)))
				var ts: Vector2 = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
				var np: Vector2 = c + dir * (r - 32.0) - Vector2(ts.x * 0.5, -ts.y * 0.35)
				draw_string(font, np, num, HORIZONTAL_ALIGNMENT_LEFT, -1, 15,
					Color(0.80, 0.82, 0.85))
		# Needle + hub.
		var na: float = lerpf(a0, a1, clampf(value, 0.0, 1.0))
		var nd := Vector2(cos(na), sin(na))
		draw_line(c, c + nd * (r - 22.0), needle_color, 4.0)
		draw_circle(c, 8.0, Color(0.20, 0.21, 0.24))
		draw_circle(c, 3.0, Color(0.85, 0.87, 0.90))
		# Readout number + Arabic caption under the hub.
		if font_bold != null:
			var rs: Vector2 = font_bold.get_string_size(readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
			draw_string(font_bold, c + Vector2(-rs.x * 0.5, 34.0), readout,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
			var cs: Vector2 = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
			draw_string(font, c + Vector2(-cs.x * 0.5, 56.0), caption,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.80, 0.82, 0.85))

# FIXES4 — the top progress bar: dark track, green fill, a white car
# marker at the current distance and a checkered flag at the finish end.
class FinishProgressBar:
	extends Control
	var frac := 0.0
	var font: Font

	func setup(p_font: Font) -> void:
		font = p_font
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0, 0, 0, 0.55)
		track.corner_radius_top_left = 8
		track.corner_radius_top_right = 8
		track.corner_radius_bottom_left = 8
		track.corner_radius_bottom_right = 8
		track.border_color = Color(1, 1, 1, 0.45)
		track.set_border_width_all(2)
		draw_style_box(track, Rect2(Vector2.ZERO, Vector2(w, h)))
		var fill_w: float = maxf(0.0, (w - 8.0) * clampf(frac, 0.0, 1.0))
		if fill_w > 4.0:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(0.25, 0.75, 0.35)
			fill.corner_radius_top_left = 6
			fill.corner_radius_top_right = 6
			fill.corner_radius_bottom_left = 6
			fill.corner_radius_bottom_right = 6
			draw_style_box(fill, Rect2(Vector2(4, 4), Vector2(fill_w, h - 8.0)))
		# Car marker: white dot with a dark ring at the current spot.
		var mx: float = 4.0 + (w - 8.0) * clampf(frac, 0.0, 1.0)
		draw_circle(Vector2(mx, h * 0.5), 7.0, Color.WHITE)
		draw_arc(Vector2(mx, h * 0.5), 7.0, 0.0, TAU, 16, Color(0.10, 0.10, 0.12), 2.0)
		# Checkered flag on a pole at the finish (right) end, above the bar.
		var px: float = w - 6.0
		draw_line(Vector2(px, -16), Vector2(px, 0), Color(0.90, 0.90, 0.92), 3.0)
		for col in 3:
			for row in 2:
				var sq := Rect2(Vector2(px - 20.0 + float(col) * 7.0, -28.0 + float(row) * 7.0), Vector2(7, 7))
				draw_rect(sq, Color(0.05, 0.05, 0.05) if (col + row) % 2 == 0 else Color(0.95, 0.95, 0.95))

var vehicle: VehicleController
var audio: AudioManager # Stage 7: set by main; pause overlay mute/volume talk to it

var _distance_label: Label
var _remain_label: Label
var _coin_label: Label
var _coin_pop_timer := 0.0
var _fuel_icon: Sprite2D
var _fuel_bg: ColorRect
var _fuel_fg: ColorRect
var _fuel_warn_label: Label # 2026-12-10: low-fuel warning («الوقود ينفد!»)
var _fuel_frac := 1.0 # last fuel fraction, for the flash in _process
var _fuel_flash_t := 0.0
var _flip_label: Label
var _pause_overlay: Control
var _mute_btn: Button
var _vol_slider: HSlider
var _gameover_overlay: Control
var _go_title: Label
var _go_distance: Label
var _go_coins: Label
var _go_best: Label
var _go_total: Label
var _go_newbest: Label
var _finish_overlay: Control # FIXES2: win screen for crossing the finish line
var _fin_distance: Label
var _fin_coins: Label
var _fin_best: Label
var _fin_total: Label
var _fin_newbest: Label
var _speed_dial: DialGauge
var _rpm_dial: DialGauge
var _progress: FinishProgressBar
var _distance_milestone_label: Label
var _milestone_tween: Tween
var _result_overlay: MResultOverlay
var _hud_draw_elapsed := 0.0
var _speed_target := 0.0
var _speed_shown := 0.0
var _rpm_target := 0.22
var _rpm_shown := 0.22
var _font: Font
var _font_bold: Font

const COIN_TEXTURE := "res://collectibles/coins/coin.png"
const FUEL_TEXTURE := "res://collectibles/fuel/fuel_can.png"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_font_bold = load("res://assets/fonts/NotoSansArabic-Bold.ttf")
	_build()

func _make_label(text: String, size: int, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	# FIXES4 (click latency): HUD buttons fire on press-down, not on
	# release, so the click in the handler sounds the instant the finger
	# lands (see AudioManager.bind_click — the HUD is built before
	# main.gd assigns hud.audio, so the factory flips the mode here
	# instead of binding through the audio manager).
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.add_theme_font_override("font", _font_bold)
	b.add_theme_font_size_override("font_size", 40)
	return b

func _add_hud_panel(preset: Control.LayoutPreset, pos: Vector2, panel_size: Vector2) -> void:
	var panel := Panel.new()
	_lay(panel, preset, pos, panel_size)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.055, 0.075, 0.76)
	style.border_color = Color(0.82, 0.88, 0.90, 0.38)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 16
	style.corner_radius_top_right = 16
	style.corner_radius_bottom_left = 16
	style.corner_radius_bottom_right = 16
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

func _style_action_button(btn: Button, color: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.border_color = Color(1, 1, 1, 0.32)
	normal.set_border_width_all(1)
	normal.corner_radius_top_left = 12
	normal.corner_radius_top_right = 12
	normal.corner_radius_bottom_left = 12
	normal.corner_radius_bottom_right = 12
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color.darkened(0.18)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _build() -> void:
	# A compact instrument-panel treatment groups the HUD into clear zones:
	# fuel/coins, trip progress, quick actions, and the two gauges.
	_add_hud_panel(Control.PRESET_TOP_LEFT, Vector2(10, 7), Vector2(310, 100))
	_add_hud_panel(Control.PRESET_CENTER_TOP, Vector2(-250, -4), Vector2(500, 120))
	_add_hud_panel(Control.PRESET_TOP_RIGHT, Vector2(-310, 4), Vector2(300, 136))
	_add_hud_panel(Control.PRESET_CENTER_BOTTOM, Vector2(-154, -162), Vector2(308, 150))
	# --- Top-left: fuel bar (icon + bar + %) over the coin counter. ---
	# Sprite2D for the icons (see the TextureRect note in the old HUD:
	# TextureRect auto-resizes to its texture, so icons are Sprite2Ds).
	if ResourceLoader.exists(FUEL_TEXTURE):
		var fuel_tex := load(FUEL_TEXTURE) as Texture2D
		_fuel_icon = Sprite2D.new()
		_fuel_icon.texture = fuel_tex
		_fuel_icon.scale = Vector2.ONE * (30.0 / float(fuel_tex.get_height()))
		_fuel_icon.position = Vector2(30, 26)
		add_child(_fuel_icon)
	_fuel_bg = ColorRect.new()
	_lay(_fuel_bg, Control.PRESET_TOP_LEFT, Vector2(52, 14), Vector2(250, 24))
	_fuel_bg.color = Color(0, 0, 0, 0.55)
	add_child(_fuel_bg)
	_fuel_fg = ColorRect.new()
	_lay(_fuel_fg, Control.PRESET_TOP_LEFT, Vector2(52, 14), Vector2(250, 24))
	_fuel_fg.color = Color(0.95, 0.55, 0.10)
	add_child(_fuel_fg)
	# 2026-12-10 — LOW-FUEL WARNING: red flashing label to the RIGHT
	# of the fuel bar («الوقود ينفد!»), visible below 25% fuel. The
	# bar itself already turns red below 25%; the label + flash make
	# the new fuel tension VISIBLE and dramatic. (Placed right of
	# the bar, not below it — below it overlaps the coin counter.)
	_fuel_warn_label = _make_label("الوقود ينفد!", 26, _font_bold)
	_fuel_warn_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_fuel_warn_label.position = Vector2(310, 12)
	_fuel_warn_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.15))
	_fuel_warn_label.visible = false
	add_child(_fuel_warn_label)
	# FIXES4: no "%" text next to the bar — "%" is not guaranteed in
	# Noto Sans Arabic (tofu risk, Stage 6) and the bar reads on its own.

	# Coin counter under the fuel bar: banknote icon + count (gold).
	# Stage 6: the count is a bare number (no "×" prefix) — "×" (U+00D7)
	# is NOT in Noto Sans Arabic, so on the phone it rendered as a tofu
	# box next to the count. The banknote icon already says "coins".
	if ResourceLoader.exists(COIN_TEXTURE):
		var coin_tex := load(COIN_TEXTURE) as Texture2D
		var coin_icon := Sprite2D.new()
		coin_icon.texture = coin_tex
		coin_icon.position = Vector2(30, 66)
		coin_icon.scale = Vector2.ONE * (44.0 / float(coin_tex.get_width()))
		add_child(coin_icon)
	else:
		var coin_dot := ColorRect.new()
		coin_dot.position = Vector2(16, 54)
		coin_dot.size = Vector2(28, 26)
		coin_dot.color = Color(0.95, 0.75, 0.20)
		add_child(coin_dot)
	_coin_label = _make_label("0", 28, _font_bold)
	_coin_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_coin_label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_coin_label.position = Vector2(62, 48)
	_coin_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	add_child(_coin_label)

	# --- Top-centre: big distance, progress bar to the finish, remaining. ---
	_distance_label = _make_label("المسافة: 0 م", 36, _font_bold)
	_lay(_distance_label, Control.PRESET_CENTER_TOP, Vector2(-220, 4), Vector2(440, 48))
	_distance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_distance_label)
	_progress = FinishProgressBar.new()
	_progress.setup(_font)
	_lay(_progress, Control.PRESET_CENTER_TOP, Vector2(-220, 56), Vector2(440, 18))
	add_child(_progress)
	_remain_label = _make_label("المتبقي للنهاية: 3000 م", 20, _font)
	_lay(_remain_label, Control.PRESET_CENTER_TOP, Vector2(-220, 78), Vector2(440, 30))
	_remain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_remain_label)

	# --- Top-right: pause / restart (unchanged positions, still 56 px). ---
	var pause_btn := _make_button("إيقاف")
	_lay(pause_btn, Control.PRESET_TOP_RIGHT, Vector2(-296, 12), Vector2(134, 56))
	pause_btn.add_theme_font_size_override("font_size", 28)
	_style_action_button(pause_btn, Color(0.12, 0.24, 0.31))
	pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	add_child(pause_btn)

	var restart_btn := _make_button("إعادة")
	_lay(restart_btn, Control.PRESET_TOP_RIGHT, Vector2(-150, 12), Vector2(134, 56))
	restart_btn.add_theme_font_size_override("font_size", 28)
	_style_action_button(restart_btn, Color(0.48, 0.24, 0.12))
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	add_child(restart_btn)

	# Camera zoom: closer (+) and farther (-), under pause / restart.
	var zoom_in_btn := _make_button("+")
	_lay(zoom_in_btn, Control.PRESET_TOP_RIGHT, Vector2(-150, 76), Vector2(134, 56))
	zoom_in_btn.add_theme_font_size_override("font_size", 34)
	_style_action_button(zoom_in_btn, Color(0.14, 0.28, 0.34))
	zoom_in_btn.pressed.connect(func() -> void: zoom_requested.emit(1))
	add_child(zoom_in_btn)
	var zoom_out_btn := _make_button("−")
	_lay(zoom_out_btn, Control.PRESET_TOP_RIGHT, Vector2(-296, 76), Vector2(134, 56))
	zoom_out_btn.add_theme_font_size_override("font_size", 34)
	_style_action_button(zoom_out_btn, Color(0.14, 0.28, 0.34))
	zoom_out_btn.pressed.connect(func() -> void: zoom_requested.emit(-1))
	add_child(zoom_out_btn)

	# Stage 6: no Latin "R" — no Latin letter is in Noto Sans Arabic, so
	# the "R" rendered as a tofu box on the phone.
	_flip_label = _make_label("انقلبت السيارة!\nاضغط زر إعادة", 38, _font_bold)
	_lay(_flip_label, Control.PRESET_CENTER, Vector2(-350, -220), Vector2(700, 120))
	_flip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flip_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	_flip_label.visible = false
	add_child(_flip_label)

	# --- Bottom-left: BRAKE metal pedal. FIXES6: brake + reverse are
	# ONE pedal now (HCR) — pressing brake at a standstill reverses,
	# so the separate «للخلف» pedal above it is removed. ---
	var brake_btn := MetalPedal.new()
	brake_btn.setup("فرامل", _font_bold, 46, Color(0.85, 0.25, 0.20))
	_lay(brake_btn, Control.PRESET_BOTTOM_LEFT, Vector2(24, -180), Vector2(224, 150))
	brake_btn.button_down.connect(func() -> void: vehicle.set_brake(true))
	brake_btn.button_up.connect(func() -> void: vehicle.set_brake(false))
	add_child(brake_btn)

	# --- Bottom-right: GAS metal pedal. ---
	var gas_btn := MetalPedal.new()
	gas_btn.setup("بنزين", _font_bold, 46, Color(0.25, 0.75, 0.35))
	_lay(gas_btn, Control.PRESET_BOTTOM_RIGHT, Vector2(-248, -180), Vector2(224, 150))
	gas_btn.button_down.connect(func() -> void: vehicle.set_gas(true))
	gas_btn.button_up.connect(func() -> void: vehicle.set_gas(false))
	add_child(gas_btn)

	# --- Bottom-centre: speed + RPM dials (HCR-style, between the pedals). ---
	_speed_dial = DialGauge.new()
	_speed_dial.setup("السرعة", "150", Color.WHITE, _font, _font_bold)
	_lay(_speed_dial, Control.PRESET_CENTER_BOTTOM, Vector2(-150, -156), Vector2(140, 140))
	add_child(_speed_dial)
	_rpm_dial = DialGauge.new()
	_rpm_dial.setup("المحرك", "8", Color(0.95, 0.30, 0.25), _font, _font_bold)
	_lay(_rpm_dial, Control.PRESET_CENTER_BOTTOM, Vector2(10, -156), Vector2(140, 140))
	add_child(_rpm_dial)
	_distance_milestone_label = _make_label("", 36, _font_bold)
	_lay(_distance_milestone_label, Control.PRESET_CENTER_TOP, Vector2(-320, 112), Vector2(640, 60))
	_distance_milestone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_distance_milestone_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	_distance_milestone_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08, 0.95))
	_distance_milestone_label.add_theme_constant_override("outline_size", 5)
	_distance_milestone_label.visible = false
	add_child(_distance_milestone_label)

	_build_pause_overlay()
	_result_overlay = MResultOverlay.new()
	_result_overlay.retry.connect(func() -> void: retry_requested.emit())
	_result_overlay.garage.connect(func() -> void: garage_requested.emit())
	_result_overlay.menu.connect(func() -> void: menu_requested.emit())
	add_child(_result_overlay)

func _overlay_dim() -> ColorRect:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	return dim

func _overlay_panel(parent: Control, size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	_lay(panel, Control.PRESET_CENTER, Vector2(-size.x * 0.5, -size.y * 0.5), size)
	panel.add_theme_stylebox_override("panel", MUI.box(Color("14283d"), 20, 2, 2))
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	return box

func _overlay_button(box: VBoxContainer, text: String) -> Button:
	var b := MUI.button(text, "blue", 24, Vector2(320, 48))
	b.add_theme_font_size_override("font_size", 24)
	b.custom_minimum_size = Vector2(320, 52)
	box.add_child(b)
	return b

func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)
	_pause_overlay.add_child(_overlay_dim())
	var box := _overlay_panel(_pause_overlay, Vector2(480, 520))
	var title := _make_label("إيقاف مؤقت", 40, _font_bold)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume_btn := _overlay_button(box, "استئناف")
	resume_btn.pressed.connect(func() -> void: resume_requested.emit())
	var restart_btn := _overlay_button(box, "إعادة")
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	var menu_btn := _overlay_button(box, "القائمة الرئيسية")
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	# Stage 7: mute toggle + volume slider, persisted in save.cfg by main
	# (the audio manager emits settings_changed; main writes the save).
	_mute_btn = _overlay_button(box, "الصوت: يعمل")
	_mute_btn.pressed.connect(_on_mute_pressed)
	var vol_label := _make_label("مستوى الصوت", 24, _font)
	vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(vol_label)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0
	_vol_slider.max_value = 100
	_vol_slider.step = 5
	_vol_slider.value = 100
	_vol_slider.custom_minimum_size = Vector2(320, 30)
	_vol_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_vol_slider.value_changed.connect(func(v: float) -> void:
		if audio != null:
			audio.set_volume(v / 100.0))
	box.add_child(_vol_slider)

func _on_mute_pressed() -> void:
	if audio == null:
		return
	audio.toggle_muted()
	_refresh_audio_controls()

func _refresh_audio_controls() -> void:
	if audio == null:
		return
	if _mute_btn != null:
		_mute_btn.text = "الصوت: مكتوم" if audio.muted else "الصوت: يعمل"
	if _vol_slider != null:
		_vol_slider.value = audio.volume * 100.0

func _build_gameover_overlay() -> void:
	_gameover_overlay = Control.new()
	_gameover_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.visible = false
	add_child(_gameover_overlay)
	_gameover_overlay.add_child(_overlay_dim())
	var box := _overlay_panel(_gameover_overlay, Vector2(560, 420))
	_go_title = _make_label("انتهت الجولة!", 36, _font_bold)
	_go_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_go_title)
	_go_distance = _make_label("المسافة: 0 م", 28, _font_bold)
	_go_distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_go_distance)
	_go_coins = _make_label("العملات: 0", 28, _font_bold)
	_go_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_go_coins)
	_go_best = _make_label("أفضل مسافة: 0 م", 24, _font)
	_go_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_go_best)
	_go_newbest = _make_label("رقم قياسي جديد!", 26, _font_bold)
	_go_newbest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go_newbest.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	box.add_child(_go_newbest)
	_go_total = _make_label("مجموع العملات: 0", 24, _font)
	_go_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_go_total)
	var retry_btn := _overlay_button(box, "إعادة اللعب")
	retry_btn.pressed.connect(func() -> void: retry_requested.emit())
	var menu_btn := _overlay_button(box, "القائمة الرئيسية")
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())

# FIXES2 — finish/win screen (same layout as the game-over screen, its
# own overlay so the two never show together). Title is gold; the
# buttons are the same "play again / main menu" pair.
func _build_finish_overlay() -> void:
	_finish_overlay = Control.new()
	_finish_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_overlay.visible = false
	add_child(_finish_overlay)
	_finish_overlay.add_child(_overlay_dim())
	var box := _overlay_panel(_finish_overlay, Vector2(560, 420))
	var title := _make_label("وصلت إلى خط النهاية!", 36, _font_bold)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	box.add_child(title)
	_fin_distance = _make_label("المسافة: 0 م", 28, _font_bold)
	_fin_distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_fin_distance)
	_fin_coins = _make_label("العملات: 0", 28, _font_bold)
	_fin_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_fin_coins)
	_fin_best = _make_label("أفضل مسافة: 0 م", 24, _font)
	_fin_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_fin_best)
	_fin_newbest = _make_label("رقم قياسي جديد!", 26, _font_bold)
	_fin_newbest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fin_newbest.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	box.add_child(_fin_newbest)
	_fin_total = _make_label("مجموع العملات: 0", 24, _font)
	_fin_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_fin_total)
	var retry_btn := _overlay_button(box, "العب مجدداً")
	retry_btn.pressed.connect(func() -> void: retry_requested.emit())
	var menu_btn := _overlay_button(box, "القائمة الرئيسية")
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())

func _process(delta: float) -> void:
	_hud_draw_elapsed += delta
	# 2026-12-10 — LOW-FUEL FLASH: below 25% the red bar and the
	# warning label pulse (~2 Hz); below 10% they pulse faster
	# (~5 Hz). Uses a sine on elapsed time so the flash is smooth.
	if _fuel_frac < 0.25 and _fuel_frac > 0.0:
		_fuel_flash_t += delta
		var hz: float = 5.0 if _fuel_frac < 0.10 else 2.0
		var a: float = 0.45 + 0.55 * (0.5 + 0.5 * sin(TAU * hz * _fuel_flash_t))
		_fuel_fg.modulate = Color(1.0, 1.0, 1.0, a)
		_fuel_warn_label.modulate = Color(1.0, 1.0, 1.0, a)
	elif _fuel_fg.modulate != Color.WHITE:
		_fuel_fg.modulate = Color.WHITE
		_fuel_warn_label.modulate = Color.WHITE
	# Ease the needles toward the latest physics values instead of snapping
	# on each physics tick; redraw at 60 Hz even on 120 Hz physics.
	var needle_blend: float = 1.0 - exp(-12.0 * delta)
	_speed_shown = lerpf(_speed_shown, _speed_target, needle_blend)
	_rpm_shown = lerpf(_rpm_shown, _rpm_target, needle_blend)
	_speed_dial.value = clampf(_speed_shown / 150.0, 0.0, 1.0)
	_speed_dial.readout = "%d" % int(round(_speed_shown))
	_rpm_dial.value = clampf(_rpm_shown, 0.0, 1.0)
	_rpm_dial.readout = "%d" % int(round(_rpm_shown * 8.0))
	if _hud_draw_elapsed >= 1.0 / 60.0:
		_hud_draw_elapsed = 0.0
		_speed_dial.queue_redraw()
		_rpm_dial.queue_redraw()
		_progress.queue_redraw()
	# Coin counter pop: brief scale-up after a pickup.
	if _coin_pop_timer > 0.0:
		_coin_pop_timer -= delta
		var s: float = 1.0 + 0.35 * (_coin_pop_timer / 0.25)
		_coin_label.scale = Vector2(s, s)
	elif _coin_label.scale != Vector2.ONE:
		_coin_label.scale = Vector2.ONE

# FIXES4 — new signature: rpm_frac (0..1, engine revs for the RPM dial)
# and finish_m (the finish-line distance for the progress bar).
func update_hud(distance_m: float, speed_kmh: float, coins: int, fuel_frac: float, rpm_frac: float, finish_m: float) -> void:
	var distance_text := "المسافة: %d م" % int(distance_m)
	if _distance_label.text != distance_text:
		_distance_label.text = distance_text
	var new_text := "%d" % coins
	if new_text != _coin_label.text:
		_coin_label.text = new_text
		_coin_pop_timer = 0.25
	# Fuel and engine gauges are independent from the coin counter.
	var f: float = clampf(fuel_frac, 0.0, 1.0)
	_fuel_frac = f
	_fuel_fg.size.x = 250.0 * f
	_fuel_fg.color = Color(0.90, 0.20, 0.15) if f < 0.25 else Color(0.95, 0.55, 0.10)
	# Low-fuel warning label (flashing handled in _process).
	_fuel_warn_label.visible = f < 0.25 and f > 0.0
	_speed_target = clampf(speed_kmh, 0.0, 150.0)
	_rpm_target = clampf(rpm_frac, 0.0, 1.0)
	# Progress to the finish line.
	var frac: float = clampf(distance_m / maxf(finish_m, 1.0), 0.0, 1.0)
	_progress.frac = frac
	var remain: int = int(maxf(0.0, finish_m - distance_m))
	var remain_text := "المتبقي للنهاية: %d م" % remain
	if _remain_label.text != remain_text:
		_remain_label.text = remain_text

func show_distance_milestone(meters: int) -> void:
	_show_banner("إنجاز المسافة: %d م" % meters)

func show_reward(message: String, coins: int) -> void:
	_show_banner("%s  +%d" % [message, coins])

func _show_banner(message: String) -> void:
	if _distance_milestone_label == null:
		return
	if _milestone_tween != null and _milestone_tween.is_running():
		_milestone_tween.kill()
	_distance_milestone_label.text = message
	_distance_milestone_label.visible = true
	_distance_milestone_label.modulate = Color.WHITE
	_distance_milestone_label.scale = Vector2(0.82, 0.82)
	_distance_milestone_label.pivot_offset = _distance_milestone_label.size * 0.5
	_milestone_tween = create_tween()
	_milestone_tween.tween_property(_distance_milestone_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_milestone_tween.tween_interval(1.05)
	_milestone_tween.tween_property(_distance_milestone_label, "modulate:a", 0.0, 0.35)
	_milestone_tween.tween_callback(func() -> void: _distance_milestone_label.visible = false)

func set_flip_visible(value: bool) -> void:
	_flip_label.visible = value

func show_pause(value: bool) -> void:
	_pause_overlay.visible = value
	if value:
		_refresh_audio_controls()

func show_game_over(distance_m: float, coins: int, best_m: float, total_coins: int, is_new_best: bool, reason: String, flips: int = 0) -> void:
	var reason_text := "انقلبت المركبة" if reason == "flip" else "نفد الوقود" if reason == "fuel" else "انتهت الجولة"
	_result_overlay.show_result(false, {
		"reason": reason_text,
		"distance_m": distance_m,
		"coins": coins,
		"best_m": best_m,
		"total_coins": total_coins,
		"is_new_best": is_new_best,
		"flips": flips,
	})

func show_finish(distance_m: float, coins: int, best_m: float, total_coins: int, is_new_best: bool, fuel_left: float = 1.0) -> void:
	_result_overlay.show_result(true, {
		"distance_m": distance_m,
		"coins": coins,
		"best_m": best_m,
		"total_coins": total_coins,
		"is_new_best": is_new_best,
		"fuel_left": fuel_left,
	})

func hide_overlays() -> void:
	_pause_overlay.visible = false
	if _gameover_overlay != null:
		_gameover_overlay.visible = false
	if _finish_overlay != null:
		_finish_overlay.visible = false
	if _result_overlay != null:
		_result_overlay.hide_result()
