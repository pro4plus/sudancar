# Drop-in replacement for scripts/main_menu.gd (scene root is a Node2D).
# Main screen: coins + best distance, logo, the selected vehicle on the
# road (left), and a right column of Environment card / Garage card /
# big "ابدأ المشوار" button. Layout matches the phone screenshots
# خالد sent (2026-12-08): cards with thumbnails on the right, truck
# on the left over a Khartoum skyline, red/white road curb.
extends Node2D

var save: SaveManager
var _layer: CanvasLayer
var _ui: Control
var _env_screen: MEnvScreen
var _coins_pill: PanelContainer
var _best_pill: PanelContainer
var _env_btn: Button
var _garage_btn: Button
var _env_name_lbl: Label
var _garage_name_lbl: Label
var _env_thumb_box: Control
var _garage_thumb_box: Control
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
	# Khartoum skyline backdrop behind the truck (left ~62%).
	_ui.add_child(_skyline())
	var road := ColorRect.new()
	road.color = Color("2a292c")
	road.anchor_top = 0.76
	road.anchor_right = 1.0
	road.anchor_bottom = 1.0
	_ui.add_child(road)
	# red/white dashed curb on the road line.
	_ui.add_child(_curb())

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

	# sun + clouds fill the empty sky between the title and the road.
	_ui.add_child(_sun())
	_ui.add_child(_cloud(0.06, 0.47, 1.0))
	_ui.add_child(_cloud(0.72, 0.46, 0.8))

	# logo — left-aligned over the truck area (not centred: the right
	# column holds the cards, so the title sits above the truck).
	var logo_box := VBoxContainer.new()
	logo_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	logo_box.offset_left = 40
	logo_box.offset_top = 76
	logo_box.offset_right = 720
	logo_box.offset_bottom = 336
	logo_box.add_theme_constant_override("separation", 12)
	logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(logo_box)
	var logo := MUI.label("مشوار السودان", 88, MUI.GOLD, 14)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	logo_box.add_child(logo)
	var sub := MUI.pill("لعبة قيادة سودانية")
	sub.get_meta("label").add_theme_font_size_override("font_size", 30)
	sub.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logo_box.add_child(sub)

	# v1.6 — visible build label so the installed version is identifiable
	# on the phone (Latin text, engine default font — the Arabic font's
	# line height makes the label 50 px tall and it would run off the
	# bottom edge; same pattern as the old menu's version label).
	var ver := Label.new()
	ver.text = "v1.6"
	ver.add_theme_font_override("font", ThemeDB.fallback_font)
	ver.add_theme_font_size_override("font_size", 16)
	ver.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.offset_left = 24
	ver.offset_top = -40
	ver.offset_right = 124
	ver.offset_bottom = -18
	_ui.add_child(ver)

	# vehicle on the road — left side, a VBox band pins the car to the
	# road line (wheels at 0.76) and centres it inside the left ~62%
	# of the screen, so it stays clear of the right column on any
	# viewport. Width 380 keeps the wheels clear of the cards.
	_car_band = VBoxContainer.new()
	_car_band.anchor_left = 0.0
	_car_band.anchor_right = 0.62
	_car_band.anchor_top = 0.50
	_car_band.anchor_bottom = 0.76
	_car_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_car_band)
	var car_spacer := Control.new()
	car_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	car_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_band.add_child(car_spacer)
	_car_center = CenterContainer.new()
	_car_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_band.add_child(_car_center)

	# right column: environment card / garage card / big play button.
	var right := VBoxContainer.new()
	right.anchor_left = 0.63
	right.anchor_right = 1.0
	right.anchor_top = 0.30
	right.anchor_bottom = 0.96
	right.offset_left = -8
	right.offset_right = -28
	right.offset_top = 0
	right.offset_bottom = -24
	right.add_theme_constant_override("separation", 16)
	_ui.add_child(right)
	_env_btn = _menu_card("blue", "البيئة")
	_env_btn.pressed.connect(_open_env)
	right.add_child(_env_btn)
	_garage_btn = _menu_card("orange", "الكراج")
	_garage_btn.pressed.connect(_on_garage)
	right.add_child(_garage_btn)
	var play := MUI.button("ابدأ المشوار", "green", 40, Vector2(340, 110))
	var play_icon := MShape.new("play", MUI.WHITE, 44.0)
	play_icon.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	play_icon.offset_left = -64
	play_icon.offset_right = -20
	play_icon.offset_top = -26
	play_icon.offset_bottom = 18
	play.add_child(play_icon)
	play.pressed.connect(_on_play)
	right.add_child(play)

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

# A menu card: a tappable button with a thumbnail on the left and a
# title + name label on the right. The thumbnail box and name label
# are rebuilt in _refresh() when the selection changes.
func _menu_card(kind: String, title: String) -> Button:
	var b := MUI.button("", kind, 26, Vector2(340, 120))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var thumb := Control.new()
	thumb.custom_minimum_size = Vector2(150, 88)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.add_theme_constant_override("separation", 2)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(labels)
	var t := MUI.label(title, 22, MUI.GOLD, 4)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	labels.add_child(t)
	var n := MUI.label("", 22, MUI.WHITE, 4)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	labels.add_child(n)
	if title == "البيئة":
		_env_thumb_box = thumb
		_env_name_lbl = n
	else:
		_garage_thumb_box = thumb
		_garage_name_lbl = n
	return b

# Khartoum skyline backdrop: muted building silhouettes, a water
# tower (left) and a minaret (centre), sitting on the road line.
# One muted tone, low contrast — a backdrop, not the focus.
func _skyline() -> Control:
	var sky := Control.new()
	sky.anchor_right = 0.62
	sky.anchor_top = 0.42
	sky.anchor_bottom = 0.76
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tone := Color("a8875e")
	var tone2 := Color("96744e")
	var buildings: Array = [
		[0.02, 0.16, 0.40, tone], [0.18, 0.30, 0.22, tone2],
		[0.32, 0.44, 0.48, tone], [0.46, 0.58, 0.30, tone2],
		[0.60, 0.72, 0.52, tone], [0.74, 0.86, 0.36, tone2],
		[0.88, 0.99, 0.46, tone],
	]
	for b in buildings:
		var p := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = b[3]
		p.add_theme_stylebox_override("panel", st)
		p.anchor_left = b[0]
		p.anchor_right = b[1]
		p.anchor_top = b[2]
		p.anchor_bottom = 1.0
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky.add_child(p)
	# water tower (left): post + round tank.
	var post := Panel.new()
	var pst := StyleBoxFlat.new()
	pst.bg_color = tone2
	post.add_theme_stylebox_override("panel", pst)
	post.anchor_left = 0.09
	post.anchor_right = 0.105
	post.anchor_top = 0.30
	post.anchor_bottom = 1.0
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(post)
	var tank := Panel.new()
	var tst := StyleBoxFlat.new()
	tst.bg_color = tone2
	tst.set_corner_radius_all(22)
	tank.add_theme_stylebox_override("panel", tst)
	tank.anchor_left = 0.055
	tank.anchor_right = 0.14
	tank.anchor_top = 0.12
	tank.anchor_bottom = 0.34
	tank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(tank)
	# minaret (centre): thin tower + small dome.
	var tower := Panel.new()
	var tst2 := StyleBoxFlat.new()
	tst2.bg_color = tone
	tower.add_theme_stylebox_override("panel", tst2)
	tower.anchor_left = 0.50
	tower.anchor_right = 0.515
	tower.anchor_top = 0.05
	tower.anchor_bottom = 1.0
	tower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(tower)
	var dome := Panel.new()
	var dst := StyleBoxFlat.new()
	dst.bg_color = tone
	dst.set_corner_radius_all(12)
	dome.add_theme_stylebox_override("panel", dst)
	dome.anchor_left = 0.492
	dome.anchor_right = 0.523
	dome.anchor_top = 0.0
	dome.anchor_bottom = 0.08
	dome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(dome)
	return sky

# Red/white dashed curb along the road line.
func _curb() -> Control:
	var c := HBoxContainer.new()
	c.anchor_top = 0.76
	c.anchor_right = 1.0
	c.anchor_bottom = 0.76
	c.offset_bottom = 8
	c.add_theme_constant_override("separation", 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 32:
		var seg := ColorRect.new()
		seg.color = Color("c0392b") if i % 2 == 0 else Color("f5f0e6")
		seg.custom_minimum_size = Vector2(40, 8)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(seg)
	return c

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
	# environment card: name + preview thumbnail (same LOOK as the
	# environment picker).
	if _env_name_lbl != null:
		_env_name_lbl.text = Environments.name_for(save.selected_environment)
	if _env_thumb_box != null:
		for c in _env_thumb_box.get_children():
			c.queue_free()
		var look: Array = MEnvScreen.LOOK.get(save.selected_environment, MEnvScreen.LOOK["khartoum"])
		_env_thumb_box.add_child(MUI.gradient_bg(look[0], look[1]))
		var road := ColorRect.new()
		road.color = look[2]
		road.anchor_top = 0.72
		road.anchor_right = 1.0
		road.anchor_bottom = 1.0
		_env_thumb_box.add_child(road)
	# garage card: name + vehicle thumbnail.
	if _garage_name_lbl != null:
		_garage_name_lbl.text = Vehicles.name_for(save.selected_vehicle)
	if _garage_thumb_box != null:
		for c in _garage_thumb_box.get_children():
			c.queue_free()
		_garage_thumb_box.add_child(MUI.vehicle_display(save.selected_vehicle, 150.0))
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
