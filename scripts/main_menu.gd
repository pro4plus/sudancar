# Stage 3 main menu: title, Play, best distance, total coins, over the
# Khartoum street with the parked Hilux. The vehicle is frozen (no physics)
# so the menu is a static showcase. Play loads the game scene.
# Screenshot hook: run with `-- --screenshot-menu` to save /tmp/mishwar-menu.png.
extends Node2D

var save: SaveManager
var audio: AudioManager
var _mute_btn: Button
var _shot_timer := -1.0
# ANDROID MENU FIX (2026-12-08): on the phone the corner-anchored menu
# controls (coins pill, sound button, Play, card, credit, v1.1) do not
# render while the centre-anchored ones (best pill, band, title) do —
# the same code renders fully in the sandbox at the phone's aspect.
# Suspect: the viewport size is not final when _ready() runs on Android,
# so the position/size set at build time bake a stale size. Every menu
# control is therefore recorded with its layout spec and re-applied from
# the LIVE viewport size once the tree is idle and on every resize.
var _ui_specs: Array = []
var _debug_label: Label
var _coins_pill: PanelContainer
var _best_pill: PanelContainer
var _play_btn: Button
var _card: PanelContainer

func _ready() -> void:
	save = SaveManager.new()
	save.load_from_disk()
	# Stage 7: menu click sounds + the mute toggle (persisted in save.cfg).
	audio = AudioManager.new()
	audio.muted = save.muted
	audio.volume = save.volume
	add_child(audio)
	audio.settings_changed.connect(_on_audio_settings_changed)

	# Stage 6: environment from the save — or the --autotest-env=<id>
	# in-memory override (verification), or --set-env=<id> (dev hook that
	# persists the choice, same as tapping a selector button). Set before
	# the terrain is built: TerrainGenerator picks the background layers
	# and the road dressing from this static.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autotest-env="):
			var env_override: String = arg.split("=", true, 1)[1]
			if Environments.is_valid(env_override):
				save.selected_environment = env_override
				print("[AUTOTEST] environment override: %s" % env_override)
		if arg.begins_with("--set-env="):
			var env_set: String = arg.split("=", true, 1)[1]
			if Environments.is_valid(env_set):
				save.selected_environment = env_set
				save.save_to_disk()
				print("[ENV] saved selected_environment=%s" % env_set)
	TerrainGenerator.environment_id = save.selected_environment
	print("[ENV] environment=%s (%s)" % [
		save.selected_environment, Environments.name_for(save.selected_environment)])
	if "--screenshot-menu" in OS.get_cmdline_user_args() \
		or "--screenshot-menu" in OS.get_cmdline_args():
		_shot_timer = 0.7

	var terrain := TerrainGenerator.new()
	add_child(terrain)
	var vehicle := VehicleController.new()
	vehicle.vehicle_id = save.selected_vehicle
	add_child(vehicle)
	# Parked showcase on the LEFT of the screen (UI lives on the right):
	# x=-220 keeps the full body in frame with clear space before the card.
	# Parked by wheel_drop() so the wheels sit exactly on the ground.
	vehicle.reset_to(Vector2(-220, -vehicle.wheel_drop() - 2), true)
	# Parked showcase: freeze all bodies so nothing moves or falls.
	vehicle.chassis.freeze = true
	vehicle.rear_wheel.freeze = true
	vehicle.front_wheel.freeze = true

	var camera := Camera2D.new()
	camera.global_position = Vector2(140, -145)
	add_child(camera)
	camera.make_current()
	_build_ui()
	get_viewport().size_changed.connect(_relayout_ui)
	# Deferred re-layout: runs once the tree is idle and the Android
	# viewport has its final size.
	_relayout_ui.call_deferred()

func _on_audio_settings_changed(muted_value: bool, volume_value: float) -> void:
	save.muted = muted_value
	save.volume = volume_value
	save.save_to_disk()
	_refresh_mute_button()

# FIX3 — opaque button stylebox (dark bg + white border), the same
# treatment the environment buttons got in Stage 6: the default theme
# button is translucent and the street scene showed through the text.
# One shared stylebox per state; hover/pressed are the same opaque box
# (the button still flashes its font on press via the click sound).
func _apply_opaque_style(btn: Button, bg: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.corner_radius_top_left = 14
	box.corner_radius_top_right = 14
	box.corner_radius_bottom_left = 14
	box.corner_radius_bottom_right = 14
	box.border_color = Color(1, 1, 1, 0.35)
	box.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", box)
	btn.add_theme_stylebox_override("hover", box)
	btn.add_theme_stylebox_override("pressed", box)
	btn.add_theme_stylebox_override("disabled", box)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _refresh_mute_button() -> void:
	if _mute_btn != null:
		_mute_btn.text = "الصوت: مكتوم" if audio.muted else "الصوت: يعمل"

func _make_label(text: String, size: int, bold: bool) -> Label:
	var l := Label.new()
	l.text = text
	var font: Font = load("res://assets/fonts/NotoSansArabic-Bold.ttf" if bold else "res://assets/fonts/NotoSansArabic-Regular.ttf")
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _build_ui() -> void:
	# REDESIGN (2026-12-06, ui-main-menu.jpg): the reference menu puts
	# the stats across the TOP (coins pill, best-distance pill, sound
	# button), a big green «العب» bottom-LEFT, and a card bottom-RIGHT
	# with the current environment + vehicle and the «اختر البيئة» /
	# «الكراج» buttons. The old single card on the right (Play +
	# garage + inline environment buttons + stats + mute, all stacked)
	# is gone. The parked truck stays unobstructed in the centre-left,
	# and the title stays on its dark band at the top.
	var ui := CanvasLayer.new()
	add_child(ui)

	# --- Top bar: coins pill (left), best distance (centre), sound (right). ---
	var coins_pill := PanelContainer.new()
	_coins_pill = coins_pill
	_place(coins_pill, Control.PRESET_TOP_LEFT, Vector2(24, 14), Vector2(240, 56))
	coins_pill.add_theme_stylebox_override("panel", _pill_style())
	ui.add_child(coins_pill)
	var coins_row := HBoxContainer.new()
	coins_row.add_theme_constant_override("separation", 8)
	coins_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	coins_pill.add_child(coins_row)
	if ResourceLoader.exists("res://collectibles/coins/coin.png"):
		var coin_tex := load("res://collectibles/coins/coin.png") as Texture2D
		var coin_icon := TextureRect.new()
		coin_icon.texture = coin_tex
		coin_icon.custom_minimum_size = Vector2(40, 40)
		coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coins_row.add_child(coin_icon)
	var coins_label := _make_label("%d" % save.total_coins, 28, true)
	coins_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	coins_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coins_row.add_child(coins_label)

	var best_pill := PanelContainer.new()
	_best_pill = best_pill
	_place(best_pill, Control.PRESET_CENTER_TOP, Vector2(-180, 14), Vector2(360, 56))
	best_pill.add_theme_stylebox_override("panel", _pill_style())
	ui.add_child(best_pill)
	var best_label := _make_label("أفضل مسافة: %d م" % int(save.best_distance_m), 26, true)
	best_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	best_pill.add_child(best_label)

	_mute_btn = Button.new()
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
	_mute_btn.add_theme_font_size_override("font_size", 24)
	_apply_opaque_style(_mute_btn, Color(0.15, 0.24, 0.29))
	_place(_mute_btn, Control.PRESET_TOP_RIGHT, Vector2(-224, 14), Vector2(200, 56))
	_mute_btn.pressed.connect(func() -> void: audio.toggle_muted())
	audio.bind_click(_mute_btn)
	ui.add_child(_mute_btn)
	_refresh_mute_button()

	# Dark band behind the title + subtitle so they read over the sky
	# and the shop signs, without hiding the street below.
	var band := ColorRect.new()
	_place(band, Control.PRESET_CENTER_TOP, Vector2(-640, 92), Vector2(1280, 150))
	band.color = Color(0.05, 0.08, 0.12, 0.45)
	ui.add_child(band)

	var title := _make_label("مشوار السودان", 64, true)
	_place(title, Control.PRESET_CENTER_TOP, Vector2(-400, 104), Vector2(800, 90))
	ui.add_child(title)

	var subtitle := _make_label("لعبة قيادة سودانية", 28, false)
	_place(subtitle, Control.PRESET_CENTER_TOP, Vector2(-400, 196), Vector2(800, 44))
	ui.add_child(subtitle)

	# --- Bottom-left: big green Play. ---
	var play_btn := Button.new()
	_play_btn = play_btn
	play_btn.text = "العب"
	play_btn.focus_mode = Control.FOCUS_NONE
	play_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
	play_btn.add_theme_font_size_override("font_size", 44)
	_apply_opaque_style(play_btn, Color(0.12, 0.52, 0.29))
	_place(play_btn, Control.PRESET_BOTTOM_LEFT, Vector2(40, -130), Vector2(360, 96))
	play_btn.pressed.connect(_on_play_pressed)
	audio.bind_click(play_btn)
	ui.add_child(play_btn)

	# --- Bottom-right: current environment + vehicle card. ---
	var card := PanelContainer.new()
	_card = card
	# REDESIGN: 240 px tall (was 226) — Arabic line metrics (~1.9x pt)
	# made the two 24 pt labels + two 52 px buttons + margins measure
	# ~234 px, so the «الكراج» button stuck out 8 px past the card.
	_place(card, Control.PRESET_BOTTOM_RIGHT, Vector2(-500, -274), Vector2(460, 240))
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	card_style.corner_radius_top_left = 16
	card_style.corner_radius_top_right = 16
	card_style.corner_radius_bottom_left = 16
	card_style.corner_radius_bottom_right = 16
	card_style.border_color = Color(1, 1, 1, 0.30)
	card_style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", card_style)
	ui.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	var env_label := _make_label("البيئة: %s" % Environments.name_for(save.selected_environment), 24, true)
	env_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(env_label)
	var vehicle_label := _make_label("المركبة: %s" % Vehicles.name_for(save.selected_vehicle), 24, false)
	vehicle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(vehicle_label)
	var env_btn := Button.new()
	env_btn.text = "اختر البيئة"
	env_btn.focus_mode = Control.FOCUS_NONE
	env_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
	env_btn.add_theme_font_size_override("font_size", 28)
	_apply_opaque_style(env_btn, Color(0.15, 0.24, 0.29))
	env_btn.custom_minimum_size = Vector2(0, 52)
	env_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	env_btn.pressed.connect(_on_env_select_pressed)
	audio.bind_click(env_btn)
	box.add_child(env_btn)
	var garage_btn := Button.new()
	garage_btn.text = "الكراج"
	garage_btn.focus_mode = Control.FOCUS_NONE
	garage_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
	garage_btn.add_theme_font_size_override("font_size", 28)
	_apply_opaque_style(garage_btn, Color(0.15, 0.24, 0.29))
	garage_btn.custom_minimum_size = Vector2(0, 52)
	garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_btn.pressed.connect(_on_garage_pressed)
	audio.bind_click(garage_btn)
	box.add_child(garage_btn)

	# FIXES4 — CC-BY credit for the engine loops (vinish.dev, CC BY 4.0):
	# a small line at the bottom-LEFT of the screen so the licence
	# attribution is visible in the game, not only in the source.
	# Latin-only: mixing Arabic + a URL in one label garbled the
	# Latin glyphs (bidi) and clipped the line at the left edge.
	# FIXES4-VERIFY: the Latin-only line was STILL garbled — the
	# bundled NotoSansArabic-Regular.ttf is a SUBSET (1161 glyphs:
	# Arabic + digits only, no Latin letters), so Godot renders
	# missing-glyph boxes with zero advances. The credit label
	# therefore drops the font override and uses the engine's
	# built-in default font, which has full Latin coverage.
	var credit := _make_label("Engine sounds: vinish.dev — CC BY 4.0", 13, false)
	credit.remove_theme_font_override("font")
	_place(credit, Control.PRESET_BOTTOM_LEFT, Vector2(24, -30), Vector2(640, 22))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	credit.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	ui.add_child(credit)

	# V1.2 — visible build label so the installed version is identifiable
	# on the phone (Settings shows 1.2; this label shows it in-game).
	# Latin text, so drop the Arabic-subset font override and use the
	# engine default font (same as the credit line above).
	var version_label := _make_label("v1.2", 16, true)
	version_label.remove_theme_font_override("font")
	_place(version_label, Control.PRESET_BOTTOM_LEFT, Vector2(24, -56), Vector2(120, 22))
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	version_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	ui.add_child(version_label)

	# Optional diagnostic overlay; enable explicitly with --debug-menu.
	if "--debug-menu" in OS.get_cmdline_user_args() \
		or "--debug-menu" in OS.get_cmdline_args():
		_debug_label = _make_label("", 14, false)
		_debug_label.remove_theme_font_override("font")
		_debug_label.layout_direction = Control.LAYOUT_DIRECTION_LTR
		_debug_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_debug_label.position = Vector2(-600, 260)
		_debug_label.size = Vector2(1200, 160)
		_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_debug_label.add_theme_color_override("font_color", Color(1, 1, 0.6))
		ui.add_child(_debug_label)


# Record a control's layout spec and apply it now. Offsets are set
# DIRECTLY (never via position/size setters): the setters' result
# depends on the viewport size at call time, which is what broke the
# menu when the layout was re-applied after a resize. Offsets are
# relative to the anchor point, so they stay correct for any viewport.
func _place(c: Control, preset: Control.LayoutPreset, pos: Vector2, size: Vector2) -> void:
	_ui_specs.append([c, preset, pos, size])
	c.set_anchors_preset(preset)
	# RTL FIX (2026-12-08): the phone's Arabic locale makes Godot mirror
	# left/right anchors, so Play ended up bottom-RIGHT and the card
	# bottom-LEFT (and gas/brake swapped in-game). Force LTR so the
	# layout matches the design on every device. Children inherit it.
	c.layout_direction = Control.LAYOUT_DIRECTION_LTR
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + size.x
	c.offset_bottom = pos.y + size.y

# Re-apply every recorded spec from the LIVE viewport size. Called once
# deferred after _ready() and on every viewport resize. Only the offsets
# are touched (anchors never change), so this is idempotent.
func _relayout_ui() -> void:
	for spec in _ui_specs:
		var c: Control = spec[0]
		if is_instance_valid(c):
			var pos: Vector2 = spec[2]
			var size: Vector2 = spec[3]
			c.offset_left = pos.x
			c.offset_top = pos.y
			c.offset_right = pos.x + size.x
			c.offset_bottom = pos.y + size.y
	_update_debug()

# Temporary diagnostic overlay (remove once the phone menu is confirmed):
# viewport size + each key control's global rect, so one phone screenshot
# shows exactly where the corner controls ended up.
func _update_debug() -> void:
	if _debug_label == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	var txt: String = "DBG vp=%dx%d" % [int(vp.x), int(vp.y)]
	for pair in [[_coins_pill, "coins"], [_best_pill, "best"], [_mute_btn, "mute"], [_play_btn, "play"], [_card, "card"]]:
		var c: Control = pair[0]
		if is_instance_valid(c):
			var r: Rect2 = c.get_global_rect()
			txt += "\n%s rect=(%d,%d %dx%d) vis=%s" % [pair[1], int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y), str(c.visible)]
		else:
			txt += "\n%s MISSING" % pair[1]
	_debug_label.text = txt

# REDESIGN: shared dark pill style for the top-bar stats.
func _pill_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.08, 0.11, 0.90)
	box.corner_radius_top_left = 12
	box.corner_radius_top_right = 12
	box.corner_radius_bottom_left = 12
	box.corner_radius_bottom_right = 12
	box.border_color = Color(1, 1, 1, 0.30)
	box.set_border_width_all(2)
	return box

func _on_play_pressed() -> void:
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/gameplay/main.tscn")

func _on_garage_pressed() -> void:
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/garage/garage.tscn")

# REDESIGN: «اختر البيئة» opens the environment selection screen
# (the inline two-button choice is gone with the old card).
func _on_env_select_pressed() -> void:
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/menu/environment_select.tscn")

func _process(delta: float) -> void:
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_shot_timer = -1.0
			_take_menu_screenshot()

func _take_menu_screenshot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var tex: Texture2D = get_viewport().get_texture()
	if tex == null:
		print("[SHOT] skipped /tmp/mishwar-menu.png — no viewport texture (headless mode)")
		get_tree().quit()
		return
	var img: Image = tex.get_image()
	if img == null:
		print("[SHOT] skipped /tmp/mishwar-menu.png — get_image() returned null (headless mode)")
		get_tree().quit()
		return
	img.save_png("/tmp/mishwar-menu.png")
	print("[SHOT] saved /tmp/mishwar-menu.png size=%s" % img.get_size())
	get_tree().quit()
