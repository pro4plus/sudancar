# Drop-in replacement for scripts/main_menu.gd (scene root is a Node2D).
# Main screen: coins + best distance, logo, the selected vehicle on the
# road, and three big buttons: Environment / PLAY / Garage.
extends Node2D

var save: SaveManager
var _layer: CanvasLayer
var _ui: Control
var _env_screen: MEnvScreen
var _coins_pill: PanelContainer
var _best_pill: PanelContainer
var _env_btn: Button
var _garage_btn: Button
var _car_band: VBoxContainer
var _car_center: CenterContainer
var audio: AudioManager
var _mute_btn: Button
var _volume_slider: HSlider

func _ready() -> void:
	save = SaveManager.new()
	save.load_from_disk()
	audio = AudioManager.new()
	audio.muted = save.muted
	audio.volume = save.volume
	add_child(audio)
	audio.settings_changed.connect(_on_audio_settings_changed)
	TerrainGenerator.environment_id = save.selected_environment
	_layer = CanvasLayer.new()
	add_child(_layer)
	_build()
	_refresh()

func _build() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_ui.theme = MUI.make_theme()
	_layer.add_child(_ui)

	_ui.add_child(MUI.gradient_bg(Color("5fb2e0"), Color("f6d9a0")))
	_ui.add_child(MUI.dune(Color("d9a566"), -0.2, 0.7, 0.55))
	_ui.add_child(MUI.dune(Color("c4894a"), 0.35, 1.25, 0.62))
	var road := ColorRect.new()
	road.color = Color("2a292c")
	road.anchor_top = 0.70
	road.anchor_right = 1.0
	road.anchor_bottom = 1.0
	_ui.add_child(road)
	var curb := ColorRect.new()
	curb.color = Color("e9e2cf")
	curb.anchor_top = 0.70
	curb.anchor_right = 1.0
	curb.anchor_bottom = 0.70
	curb.offset_bottom = 8
	_ui.add_child(curb)

	# top bar
	var top := HBoxContainer.new()
	top.anchor_right = 1.0
	top.offset_left = 28
	top.offset_right = -28
	top.offset_top = 20
	top.add_theme_constant_override("separation", 14)
	_ui.add_child(top)
	_coins_pill = MUI.pill("")
	top.add_child(_coins_pill)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_best_pill = MUI.pill("")
	top.add_child(_best_pill)
	_mute_btn = MUI.button("الصوت: يعمل", "dark", 22, Vector2(190, 60))
	_mute_btn.pressed.connect(_on_mute_pressed)
	top.add_child(_mute_btn)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0
	_volume_slider.max_value = 100
	_volume_slider.step = 5
	_volume_slider.custom_minimum_size = Vector2(120, 40)
	_volume_slider.value_changed.connect(func(value: float) -> void: audio.set_volume(value / 100.0))
	top.add_child(_volume_slider)

	# sun + clouds fill the empty sky between the title and the dunes.
	_ui.add_child(_sun())
	_ui.add_child(_cloud(0.06, 0.47, 1.0))
	_ui.add_child(_cloud(0.72, 0.46, 0.8))

	# logo — stacked in a VBox so the title and subtitle never overlap.
	# Measured (2026-12-08): the Arabic font's line height makes both
	# labels taller than their offset boxes (title min 179 px at 84 pt,
	# subtitle min 61 px at 28 pt), so the old absolute offsets put the
	# subtitle on top of the title's lower edge.
	var logo_box := VBoxContainer.new()
	logo_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	logo_box.offset_top = 76
	logo_box.offset_bottom = 336
	logo_box.add_theme_constant_override("separation", 2)
	logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(logo_box)
	var logo := MUI.label("مشوار السودان", 88, MUI.GOLD, 14)
	logo_box.add_child(logo)
	var sub := MUI.label("لعبة قيادة سودانية", 32, MUI.WHITE, 6)
	logo_box.add_child(sub)

	# v1.2 — visible build label so the installed version is identifiable
	# on the phone (Latin text, engine default font — the Arabic font's
	# line height makes the label 50 px tall and it would run off the
	# bottom edge; same pattern as the old menu's version label).
	var ver := Label.new()
	ver.text = "v1.2"
	ver.add_theme_font_override("font", ThemeDB.fallback_font)
	ver.add_theme_font_size_override("font_size", 16)
	ver.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.offset_left = 24
	ver.offset_top = -40
	ver.offset_right = 124
	ver.offset_bottom = -18
	_ui.add_child(ver)

	# vehicle on the road — a VBox band pins the car to the road line
	# (wheels at 0.70) and centres it horizontally through containers,
	# so it stays centred on any viewport (the old manual anchors put
	# the car left of centre on the phone). Width 380 keeps the wheels
	# clear of the buttons below.
	_car_band = VBoxContainer.new()
	_car_band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_car_band.anchor_top = 0.48
	_car_band.anchor_bottom = 0.70
	_car_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_car_band)
	var car_spacer := Control.new()
	car_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	car_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_band.add_child(car_spacer)
	_car_center = CenterContainer.new()
	_car_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_band.add_child(_car_center)

	# bottom buttons
	var bottom := HBoxContainer.new()
	bottom.anchor_top = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -200
	bottom.offset_bottom = -26
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 46)
	_ui.add_child(bottom)
	_env_btn = MUI.button("", "blue", 30, Vector2(260, 140))
	_env_btn.pressed.connect(_open_env)
	bottom.add_child(_env_btn)
	var play := MUI.button("", "green", 78, Vector2(180, 180))
	var play_icon := MShape.new("play", MUI.WHITE, 84.0)
	play_icon.set_anchors_preset(Control.PRESET_CENTER)
	play_icon.offset_left = -42
	play_icon.offset_right = 42
	play_icon.offset_top = -48
	play_icon.offset_bottom = 36
	play.add_child(play_icon)
	play.add_theme_stylebox_override("normal", _round(MUI.KINDS["green"][0]))
	play.add_theme_stylebox_override("hover", _round(MUI.KINDS["green"][1]))
	play.add_theme_stylebox_override("pressed", _round(MUI.KINDS["green"][2]))
	play.pressed.connect(_on_play)
	bottom.add_child(play)
	_garage_btn = MUI.button("", "orange", 30, Vector2(260, 140))
	_garage_btn.pressed.connect(_on_garage)
	bottom.add_child(_garage_btn)

	_env_screen = MEnvScreen.new()
	_env_screen.visible = false
	_env_screen.closed.connect(func() -> void: _env_screen.visible = false)
	_env_screen.selected.connect(_on_env_selected)
	_ui.add_child(_env_screen)
	_refresh_audio_controls()
	_bind_clicks(_ui)
	# Test hooks (same convention as the old menu): run with
	# `-- --screenshot-menu` to save /tmp/mishwar-menu2.png and quit,
	# or `-- --screenshot-env` to open the environment picker first.
	if "--screenshot-env" in OS.get_cmdline_user_args() \
		or "--screenshot-env" in OS.get_cmdline_args():
		_open_env()
	if "--screenshot-menu" in OS.get_cmdline_user_args() \
		or "--screenshot-menu" in OS.get_cmdline_args() \
		or "--screenshot-env" in OS.get_cmdline_user_args() \
		or "--screenshot-env" in OS.get_cmdline_args():
		var shot_path := "/tmp/mishwar-env.png" if "--screenshot-env" in OS.get_cmdline_user_args() or "--screenshot-env" in OS.get_cmdline_args() else "/tmp/mishwar-menu2.png"
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			var img := get_viewport().get_texture().get_image()
			img.save_png(shot_path)
			print("[MENU-RECTS] vp=%s" % str(get_viewport().get_visible_rect().size))
			for c in _ui.get_children():
				print("[MENU-RECTS] %s rect=%s vis=%s min=%s off=(%s,%s,%s,%s)" % [c.name, str(c.get_global_rect()), str(c.visible), str(c.get_combined_minimum_size()), str(c.offset_left), str(c.offset_top), str(c.offset_right), str(c.offset_bottom)])
			get_tree().quit())

func _round(c: Color) -> StyleBoxFlat:
	var s := MUI.box(c, 90, 5, 8)
	return s

# A gold sun (circle) for the sky, anchored top-right.
func _sun() -> Panel:
	var sun := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("ffd23a")
	st.set_corner_radius_all(45)
	st.border_color = Color("e8a91c")
	st.set_border_width_all(4)
	sun.add_theme_stylebox_override("panel", st)
	sun.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sun.offset_left = -190
	sun.offset_top = 110
	sun.offset_right = -100
	sun.offset_bottom = 200
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sun

# A soft white cloud from three overlapping circles, placed by
# fractional anchors so it scales with the viewport.
func _cloud(ax: float, ay: float, sc: float) -> Control:
	var c := Control.new()
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var puffs: Array = [[Vector2(0, 18), 26.0], [Vector2(28, 0), 34.0], [Vector2(62, 16), 24.0]]
	for pair in puffs:
		var p := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1, 1, 1, 0.88)
		st.set_corner_radius_all(int(pair[1] * sc))
		p.add_theme_stylebox_override("panel", st)
		p.position = pair[0] * sc
		p.size = Vector2(pair[1] * 2.0, pair[1] * 2.0) * sc
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(p)
	return c

func _on_audio_settings_changed(muted_value: bool, volume_value: float) -> void:
	save.muted = muted_value
	save.volume = volume_value
	save.save_to_disk()
	_refresh_audio_controls()

func _on_mute_pressed() -> void:
	audio.toggle_muted()
	_refresh_audio_controls()

func _refresh_audio_controls() -> void:
	if _mute_btn != null:
		_mute_btn.text = "الصوت: مكتوم" if audio.muted else "الصوت: يعمل"
	if _volume_slider != null:
		_volume_slider.set_value_no_signal(audio.volume * 100.0)

func _bind_clicks(node: Node) -> void:
	if node is BaseButton:
		audio.bind_click(node)
	for child in node.get_children():
		_bind_clicks(child)

func _refresh() -> void:
	(_coins_pill.get_meta("label") as Label).text = "العملات: %d" % save.total_coins
	(_best_pill.get_meta("label") as Label).text = "أفضل مسافة: %d م" % int(save.best_distance_m)
	_env_btn.text = "البيئة\n%s" % Environments.name_for(save.selected_environment)
	_garage_btn.text = "الكراج\n%s" % Vehicles.name_for(save.selected_vehicle)
	for c in _car_center.get_children():
		c.queue_free()
	_car_center.add_child(MUI.vehicle_display(save.selected_vehicle, 380.0))

func _open_env() -> void:
	_env_screen.refresh(save.selected_environment, save.total_coins, save.best_distance_m)
	_env_screen.visible = true
	_bind_clicks(_env_screen)

func _on_env_selected(env_id: String) -> void:
	if not Environments.is_valid(env_id):
		return
	save.selected_environment = env_id
	save.save_to_disk()
	TerrainGenerator.environment_id = env_id
	_env_screen.refresh(save.selected_environment, save.total_coins, save.best_distance_m)
	_refresh()

func _on_play() -> void:
	TerrainGenerator.environment_id = save.selected_environment
	get_tree().change_scene_to_file("res://scenes/gameplay/main.tscn")

func _on_garage() -> void:
	get_tree().change_scene_to_file("res://scenes/garage/garage.tscn")
