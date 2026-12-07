# Stage 3 main menu: title, Play, best distance, total coins, over the
# Khartoum street with the parked Hilux. The vehicle is frozen (no physics)
# so the menu is a static showcase. Play loads the game scene.
# Screenshot hook: run with `-- --screenshot-menu` to save /tmp/mishwar-menu.png.
extends Node2D

var save: SaveManager
var audio: AudioManager
var _mute_btn: Button
var _shot_timer := -1.0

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
	# truck at world x=-320 renders at screen x≈180, clear of the buttons.
	# Parked by wheel_drop() so the wheels sit exactly on the ground.
	vehicle.reset_to(Vector2(-320, -vehicle.wheel_drop() - 2), true)
	# Parked showcase: freeze all bodies so nothing moves or falls.
	vehicle.chassis.freeze = true
	vehicle.rear_wheel.freeze = true
	vehicle.front_wheel.freeze = true

	var camera := Camera2D.new()
	camera.global_position = Vector2(140, -145)
	add_child(camera)
	camera.make_current()
	_build_ui()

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
	box.corner_radius_top_left = 16
	box.corner_radius_top_right = 16
	box.corner_radius_bottom_left = 16
	box.corner_radius_bottom_right = 16
	box.border_color = Color(1, 1, 1, 0.35)
	box.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", box)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	var pressed := box.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.20)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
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
	# FIXES4 — redesigned menu (the old one scattered Play / الكراج /
	# environment / stats / mute across the screen and the buttons
	# fought the street scene behind them). One clear hierarchy now:
	# (1) a big title on a dark band across the top, readable over any
	# background; (2) ONE card on the right with everything the player
	# needs, top to bottom: Play (big, green, primary), الكراج
	# (secondary), environment choice (two buttons side by side),
	# stats, mute. The parked truck stays unobstructed on the left.
	# Identity/colours unchanged (blue sky, Sudanese street, same
	# green primary as before).
	var ui := CanvasLayer.new()
	add_child(ui)

	# Dark band behind the title + subtitle so they read over the sky
	# and the shop signs, without hiding the street below.
	var band := ColorRect.new()
	band.set_anchors_preset(Control.PRESET_CENTER_TOP)
	band.position = Vector2(-640, 16)
	band.size = Vector2(1280, 190)
	band.color = Color(0.05, 0.12, 0.15, 0.85)
	ui.add_child(band)

	var title := _make_label("مشوار السودان", 64, true)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-400, 36)
	title.size = Vector2(800, 90)
	ui.add_child(title)

	var subtitle := _make_label("لعبة قيادة سودانية", 28, false)
	subtitle.set_anchors_preset(Control.PRESET_CENTER_TOP)
	subtitle.position = Vector2(-400, 132)
	subtitle.size = Vector2(800, 44)
	ui.add_child(subtitle)

	# The card: one opaque panel holding every action, right side.
	# FIXES4b: absolute TOP_LEFT geometry (the TOP_RIGHT-anchored
	# version grew past its set height to its content's minimum size
	# and ran off the bottom of the 720 px screen, cutting off the
	# vehicle line and the mute button). FIXES4-VERIFY: it STILL
	# overflowed (the content measured ~553 px against the 496 px
	# panel), so the buttons/labels below were shrunk until the
	# content fits (~420 px of 496 px) — verified by the menu
	# screenshot, mute button and credit line both visible.
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.position = Vector2(720, 208)
	card.size = Vector2(540, 496)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("142b32")
	card_style.corner_radius_top_left = 16
	card_style.corner_radius_top_right = 16
	card_style.corner_radius_bottom_left = 16
	card_style.corner_radius_bottom_right = 16
	card_style.border_color = Color(1, 1, 1, 0.30)
	card_style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", card_style)
	ui.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	# Primary action: one big green Play button, full card width.
	var play_btn := Button.new()
	play_btn.text = "العب"
	play_btn.focus_mode = Control.FOCUS_NONE
	play_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
	play_btn.add_theme_font_size_override("font_size", 40)
	_apply_opaque_style(play_btn, Color("167b57"))
	play_btn.custom_minimum_size = Vector2(0, 64)
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.pressed.connect(_on_play_pressed)
	audio.bind_click(play_btn)
	box.add_child(play_btn)

	# Secondary action: garage, full width, dark.
	var garage_btn := Button.new()
	garage_btn.text = "الكراج"
	garage_btn.focus_mode = Control.FOCUS_NONE
	garage_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
	garage_btn.add_theme_font_size_override("font_size", 32)
	_apply_opaque_style(garage_btn, Color("24434b"))
	garage_btn.custom_minimum_size = Vector2(0, 52)
	garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_btn.pressed.connect(_on_garage_pressed)
	audio.bind_click(garage_btn)
	box.add_child(garage_btn)

	# Environment choice: label + the two environments side by side.
	# The selected one is green and disabled (greyed = active); tapping
	# the other saves the choice and reloads the menu so the background
	# rebuilds with the new environment.
	var env_label := _make_label("اختر البيئة:", 22, true)
	box.add_child(env_label)
	var env_row := HBoxContainer.new()
	env_row.add_theme_constant_override("separation", 12)
	box.add_child(env_row)
	for i in range(Environments.IDS.size()):
		var env_id: String = Environments.IDS[i]
		var env_btn := Button.new()
		env_btn.text = Environments.name_for(env_id)
		env_btn.focus_mode = Control.FOCUS_NONE
		env_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
		env_btn.add_theme_font_size_override("font_size", 24)
		env_btn.custom_minimum_size = Vector2(0, 48)
		env_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		env_btn.disabled = env_id == save.selected_environment
		var ebox := StyleBoxFlat.new()
		ebox.bg_color = Color("167b57") if env_id == save.selected_environment else Color("24434b")
		ebox.corner_radius_top_left = 16
		ebox.corner_radius_top_right = 16
		ebox.corner_radius_bottom_left = 16
		ebox.corner_radius_bottom_right = 16
		ebox.border_color = Color(1, 1, 1, 0.35)
		ebox.set_border_width_all(2)
		env_btn.add_theme_stylebox_override("normal", ebox)
		env_btn.add_theme_stylebox_override("hover", ebox)
		env_btn.add_theme_stylebox_override("pressed", ebox)
		env_btn.add_theme_stylebox_override("disabled", ebox)
		env_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		env_btn.pressed.connect(_on_env_button.bind(env_id))
		audio.bind_click(env_btn)
		env_row.add_child(env_btn)

	var sep := HSeparator.new()
	box.add_child(sep)

	# Stats, three centred lines at the bottom of the card.
	var best := _make_label("أفضل مسافة: %d م" % int(save.best_distance_m), 20, true)
	box.add_child(best)
	var coins := _make_label("مجموع العملات: %d" % save.total_coins, 20, false)
	box.add_child(coins)
	var vehicle_label := _make_label("المركبة: %s" % Vehicles.name_for(save.selected_vehicle), 18, false)
	box.add_child(vehicle_label)

	# Mute toggle, full width at the bottom of the card.
	_mute_btn = Button.new()
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.add_theme_font_override("font", load("res://assets/fonts/NotoSansArabic-Bold.ttf"))
	_mute_btn.add_theme_font_size_override("font_size", 24)
	_apply_opaque_style(_mute_btn, Color("24434b"))
	_mute_btn.custom_minimum_size = Vector2(0, 44)
	_mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute_btn.pressed.connect(func() -> void: audio.toggle_muted())
	audio.bind_click(_mute_btn)
	box.add_child(_mute_btn)
	# FIXES4 — CC-BY credit for the engine loops (vinish.dev, CC BY 4.0):
	# a small line at the bottom-LEFT of the screen so the licence
	# attribution is visible in the game, not only in the source.
	# It was inside the card first, but the card is exactly full at
	# 720 px — the line spilled below the fold (FIXES4-VERIFY).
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
	credit.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	credit.position = Vector2(24, -30)
	credit.size = Vector2(640, 22)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	credit.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	ui.add_child(credit)
	_refresh_mute_button()

func _on_play_pressed() -> void:
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/gameplay/main.tscn")

func _on_garage_pressed() -> void:
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/garage/garage.tscn")

func _on_env_button(env_id: String) -> void:
	if env_id == save.selected_environment or not Environments.is_valid(env_id):
		return
	save.selected_environment = env_id
	save.save_to_disk()
	print("[ENV] selected environment=%s (%s) — reloading menu" % [
		env_id, Environments.name_for(env_id)])
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")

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
