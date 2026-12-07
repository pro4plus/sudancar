# REDESIGN (2026-12-06, ui-environment.jpg): environment selection —
# two cards («شارع 15 الخرطوم» and «سوق أم درمان»), each with a
# code-drawn preview thumbnail (never the reference JPGs — those are
# reference only) and a select/active button, plus a green «تأكيد»
# bottom-left. Tapping a card picks a PENDING environment (highlight
# only); «تأكيد» persists it and returns to the menu; «رجوع» returns
# without saving. Screenshot hook: `-- --screenshot-environment`
# saves /tmp/mishwar-environment.png.
extends Node2D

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


var save: SaveManager
var audio: AudioManager
var _pending := "" # environment id picked on this screen (not yet saved)
var _cards := {} # env id -> {button: Button, panel: PanelContainer}
var _shot_timer := -1.0

# Code-drawn preview thumbnail: a miniature of the environment —
# Khartoum street by day (blue sky, buildings, blue water tank,
# minaret, asphalt road, white Hilux) or the Omdurman market at sunset
# (orange sky, low sun, striped stall awnings, dusty road).
class EnvThumb:
	extends Control
	var env_id := ""

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var horizon: float = h * 0.62
		if env_id == Environments.OMDURMAN:
			# Sunset sky in three bands.
			draw_rect(Rect2(0, 0, w, horizon * 0.45), Color(0.95, 0.55, 0.25))
			draw_rect(Rect2(0, horizon * 0.45, w, horizon * 0.30), Color(0.90, 0.45, 0.35))
			draw_rect(Rect2(0, horizon * 0.75, w, horizon * 0.25), Color(0.55, 0.35, 0.45))
			# Low sun.
			draw_circle(Vector2(w * 0.72, horizon - 18), 26, Color(1.0, 0.75, 0.35))
			# Market stalls: striped awnings on poles.
			var awnings := [Color(0.75, 0.15, 0.15), Color(0.10, 0.50, 0.25), Color(0.15, 0.35, 0.75)]
			for i in 3:
				var ax: float = 20.0 + float(i) * (w - 40.0) / 3.0
				var aw: float = (w - 40.0) / 3.0 - 14.0
				draw_rect(Rect2(ax, horizon - 52, aw, 16), awnings[i])
				draw_rect(Rect2(ax + 4, horizon - 36, 4, 36), Color(0.35, 0.25, 0.15))
				draw_rect(Rect2(ax + aw - 8, horizon - 36, 4, 36), Color(0.35, 0.25, 0.15))
				# Goods on the stall counter.
				for j in 4:
					draw_circle(Vector2(ax + 12 + float(j) * (aw - 24) / 3.0, horizon - 8),
						5, [Color(0.95, 0.75, 0.20), Color(0.85, 0.35, 0.15), Color(0.30, 0.65, 0.25), Color(0.90, 0.55, 0.30)][j])
			# Dusty road.
			draw_rect(Rect2(0, horizon, w, h - horizon), Color(0.55, 0.42, 0.28))
			draw_rect(Rect2(0, horizon, w, 4), Color(0.70, 0.58, 0.42))
		else:
			# Day sky.
			draw_rect(Rect2(0, 0, w, horizon), Color(0.55, 0.78, 0.92))
			draw_circle(Vector2(w * 0.85, 34), 20, Color(1.0, 0.95, 0.70))
			# Buildings along the horizon.
			var bcols := [Color(0.85, 0.75, 0.60), Color(0.70, 0.68, 0.62), Color(0.80, 0.70, 0.55)]
			for i in 3:
				var bx: float = 12.0 + float(i) * (w - 24.0) / 3.0
				var bw: float = (w - 24.0) / 3.0 - 10.0
				var bh: float = 46.0 + float(i % 2) * 22.0
				draw_rect(Rect2(bx, horizon - bh, bw, bh), bcols[i])
				for wy in 2:
					for wx in 3:
						draw_rect(Rect2(bx + 10 + float(wx) * (bw - 20) / 3.0,
							horizon - bh + 10 + float(wy) * 20, 8, 10),
							Color(0.25, 0.30, 0.38))
			# Blue water tank on the middle roof + a minaret.
			draw_rect(Rect2(w * 0.46, horizon - 96, 34, 22), Color(0.15, 0.45, 0.85))
			draw_rect(Rect2(w * 0.46 + 4, horizon - 74, 4, 8), Color(0.30, 0.30, 0.30))
			draw_rect(Rect2(w * 0.46 + 26, horizon - 74, 4, 8), Color(0.30, 0.30, 0.30))
			draw_rect(Rect2(w * 0.06, horizon - 118, 10, 118), Color(0.92, 0.90, 0.85))
			draw_polygon(PackedVector2Array([
				Vector2(w * 0.06 - 4, horizon - 118), Vector2(w * 0.06 + 14, horizon - 118),
				Vector2(w * 0.06 + 5, horizon - 138)]), PackedColorArray([Color(0.20, 0.55, 0.35)]))
			# Asphalt road + centre dashes + a white Hilux silhouette.
			draw_rect(Rect2(0, horizon, w, h - horizon), Color(0.23, 0.23, 0.25))
			for i in 6:
				draw_rect(Rect2(10 + float(i) * (w - 20) / 6.0, horizon + (h - horizon) * 0.5 - 2,
					(w - 20) / 12.0, 4), Color(0.85, 0.85, 0.80))
			var tx: float = w * 0.38
			var ty: float = horizon + (h - horizon) * 0.30
			draw_rect(Rect2(tx, ty, 110, 22), Color(0.95, 0.95, 0.95))
			draw_rect(Rect2(tx + 62, ty - 18, 40, 18), Color(0.95, 0.95, 0.95))
			draw_circle(Vector2(tx + 24, ty + 24), 11, Color(0.08, 0.08, 0.08))
			draw_circle(Vector2(tx + 88, ty + 24), 11, Color(0.08, 0.08, 0.08))

func _ready() -> void:
	save = SaveManager.new()
	save.load_from_disk()
	audio = AudioManager.new()
	audio.muted = save.muted
	audio.volume = save.volume
	add_child(audio)
	audio.settings_changed.connect(_on_audio_settings_changed)
	_pending = save.selected_environment
	if "--screenshot-environment" in OS.get_cmdline_user_args() \
		or "--screenshot-environment" in OS.get_cmdline_args():
		_shot_timer = 0.7

	# The street behind, dimmed — the cards are the focus.
	var terrain := TerrainGenerator.new()
	add_child(terrain)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.08, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim_layer := CanvasLayer.new()
	dim_layer.add_child(dim)
	add_child(dim_layer)
	var camera := Camera2D.new()
	camera.global_position = Vector2(140, -145)
	add_child(camera)
	camera.make_current()
	_build_ui()

func _on_audio_settings_changed(muted_value: bool, volume_value: float) -> void:
	save.muted = muted_value
	save.volume = volume_value
	save.save_to_disk()

func _font(bold: bool) -> Font:
	return load("res://assets/fonts/NotoSansArabic-Bold.ttf" if bold else "res://assets/fonts/NotoSansArabic-Regular.ttf")

func _make_label(text: String, size: int, bold: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _panel_style(bg: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.corner_radius_top_left = 16
	box.corner_radius_top_right = 16
	box.corner_radius_bottom_left = 16
	box.corner_radius_bottom_right = 16
	box.border_color = Color(1, 1, 1, 0.30)
	box.set_border_width_all(2)
	return box

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)

	var title := _make_label("اختر البيئة", 44, true)
	_lay(title, Control.PRESET_CENTER_TOP, Vector2(-400, 16), Vector2(800, 64))
	ui.add_child(title)

	# Back button, top-right (returns WITHOUT saving the pending pick).
	var back_btn := Button.new()
	back_btn.text = "رجوع"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.add_theme_font_override("font", _font(true))
	back_btn.add_theme_font_size_override("font_size", 26)
	_lay(back_btn, Control.PRESET_TOP_RIGHT, Vector2(-154, 14), Vector2(130, 52))
	back_btn.pressed.connect(_on_back_pressed)
	audio.bind_click(back_btn)
	ui.add_child(back_btn)

	# Two cards, RTL order: the first environment (Khartoum) on the right.
	# Anchored to the screen edges (not absolute x) so they never clip
	# on a narrower viewport: 530 px each, 40 px outer margins.
	for i in Environments.IDS.size():
		var env_id: String = Environments.IDS[i]
		var card := PanelContainer.new()
		card.layout_direction = Control.LAYOUT_DIRECTION_LTR
		if i == 0:
			card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			card.offset_left = -570
			card.offset_top = 110
			card.offset_right = -40
			card.offset_bottom = 550
		else:
			card.set_anchors_preset(Control.PRESET_TOP_LEFT)
			card.offset_left = 40
			card.offset_top = 110
			card.offset_right = 570
			card.offset_bottom = 550
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.08, 0.11, 0.96)))
		ui.add_child(card)
		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 18)
		margin.add_theme_constant_override("margin_right", 18)
		margin.add_theme_constant_override("margin_top", 14)
		margin.add_theme_constant_override("margin_bottom", 14)
		card.add_child(margin)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 10)
		margin.add_child(box)
		var thumb := EnvThumb.new()
		thumb.env_id = env_id
		thumb.custom_minimum_size = Vector2(494, 240)
		box.add_child(thumb)
		var name_l := _make_label(Environments.name_for(env_id), 34, true)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(name_l)
		var sel_btn := Button.new()
		sel_btn.focus_mode = Control.FOCUS_NONE
		sel_btn.add_theme_font_override("font", _font(true))
		sel_btn.add_theme_font_size_override("font_size", 28)
		sel_btn.custom_minimum_size = Vector2(0, 60)
		sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_btn.pressed.connect(_on_select_pressed.bind(env_id))
		audio.bind_click(sel_btn)
		box.add_child(sel_btn)
		_cards[env_id] = {"button": sel_btn, "panel": card}

	# Green confirm, bottom-left: persists the pending pick, then menu.
	var confirm_btn := Button.new()
	confirm_btn.text = "تأكيد"
	confirm_btn.focus_mode = Control.FOCUS_NONE
	confirm_btn.add_theme_font_override("font", _font(true))
	confirm_btn.add_theme_font_size_override("font_size", 32)
	var cbox := StyleBoxFlat.new()
	cbox.bg_color = Color(0.12, 0.52, 0.29)
	cbox.corner_radius_top_left = 12
	cbox.corner_radius_top_right = 12
	cbox.corner_radius_bottom_left = 12
	cbox.corner_radius_bottom_right = 12
	cbox.border_color = Color(1, 1, 1, 0.35)
	cbox.set_border_width_all(2)
	confirm_btn.add_theme_stylebox_override("normal", cbox)
	confirm_btn.add_theme_stylebox_override("hover", cbox)
	confirm_btn.add_theme_stylebox_override("pressed", cbox)
	confirm_btn.add_theme_stylebox_override("disabled", cbox)
	confirm_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_lay(confirm_btn, Control.PRESET_BOTTOM_LEFT, Vector2(40, -96), Vector2(260, 72))
	confirm_btn.pressed.connect(_on_confirm_pressed)
	audio.bind_click(confirm_btn)
	ui.add_child(confirm_btn)

	_refresh_cards()

func _refresh_cards() -> void:
	for env_id in _cards:
		var entry: Dictionary = _cards[env_id]
		var btn: Button = entry["button"]
		var card: PanelContainer = entry["panel"]
		var active: bool = env_id == _pending
		btn.text = "مفعّلة" if active else "اختيار"
		btn.disabled = active
		var bstyle := StyleBoxFlat.new()
		bstyle.bg_color = Color(0.12, 0.52, 0.29) if active else Color(0.15, 0.24, 0.29)
		bstyle.corner_radius_top_left = 8
		bstyle.corner_radius_top_right = 8
		bstyle.corner_radius_bottom_left = 8
		bstyle.corner_radius_bottom_right = 8
		bstyle.border_color = Color(1, 1, 1, 0.35)
		bstyle.set_border_width_all(2)
		btn.add_theme_stylebox_override("normal", bstyle)
		btn.add_theme_stylebox_override("hover", bstyle)
		btn.add_theme_stylebox_override("pressed", bstyle)
		btn.add_theme_stylebox_override("disabled", bstyle)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		card.add_theme_stylebox_override("panel", _panel_style(
			Color(0.12, 0.52, 0.29, 0.96) if active else Color(0.07, 0.08, 0.11, 0.96)))

func _on_select_pressed(env_id: String) -> void:
	if not Environments.is_valid(env_id):
		return
	_pending = env_id
	_refresh_cards()

func _on_confirm_pressed() -> void:
	save.selected_environment = _pending
	save.save_to_disk()
	print("[ENV] confirmed environment=%s (%s)" % [_pending, Environments.name_for(_pending)])
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")

func _on_back_pressed() -> void:
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")

func _process(delta: float) -> void:
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_shot_timer = -1.0
			_take_screenshot()

func _take_screenshot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var tex: Texture2D = get_viewport().get_texture()
	if tex == null:
		print("[SHOT] skipped /tmp/mishwar-environment.png — no viewport texture (headless mode)")
		get_tree().quit()
		return
	var img: Image = tex.get_image()
	if img == null:
		print("[SHOT] skipped /tmp/mishwar-environment.png — get_image() returned null (headless mode)")
		get_tree().quit()
		return
	img.save_png("/tmp/mishwar-environment.png")
	print("[SHOT] saved /tmp/mishwar-environment.png size=%s" % img.get_size())
	get_tree().quit()
