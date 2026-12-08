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
var _car_holder: Control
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
	_mute_btn = MUI.button("الصوت: يعمل", "dark", 18, Vector2(170, 56))
	_mute_btn.pressed.connect(_on_mute_pressed)
	top.add_child(_mute_btn)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0
	_volume_slider.max_value = 100
	_volume_slider.step = 5
	_volume_slider.custom_minimum_size = Vector2(140, 40)
	_volume_slider.value_changed.connect(func(value: float) -> void: audio.set_volume(value / 100.0))
	top.add_child(_volume_slider)

	# logo
	var logo := MUI.label("مشوار السودان", 84, MUI.GOLD, 14)
	logo.anchor_right = 1.0
	logo.anchor_top = 0.0
	logo.offset_top = 80
	logo.offset_bottom = 190
	_ui.add_child(logo)
	var sub := MUI.label("لعبة قيادة سودانية", 28, MUI.WHITE, 6)
	sub.anchor_right = 1.0
	sub.offset_top = 180
	sub.offset_bottom = 225
	_ui.add_child(sub)

	# vehicle on the road
	_car_holder = Control.new()
	_car_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_car_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_car_holder)

	# bottom buttons
	var bottom := HBoxContainer.new()
	bottom.anchor_top = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -190
	bottom.offset_bottom = -26
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 46)
	_ui.add_child(bottom)
	_env_btn = MUI.button("", "blue", 24, Vector2(220, 120))
	_env_btn.pressed.connect(_open_env)
	bottom.add_child(_env_btn)
	var play := MUI.button("", "green", 78, Vector2(170, 170))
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
	_garage_btn = MUI.button("", "orange", 24, Vector2(220, 120))
	_garage_btn.pressed.connect(_on_garage)
	bottom.add_child(_garage_btn)

	_env_screen = MEnvScreen.new()
	_env_screen.visible = false
	_env_screen.closed.connect(func() -> void: _env_screen.visible = false)
	_env_screen.selected.connect(_on_env_selected)
	_ui.add_child(_env_screen)
	_refresh_audio_controls()
	_bind_clicks(_ui)

func _round(c: Color) -> StyleBoxFlat:
	var s := MUI.box(c, 90, 5, 8)
	return s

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
	for c in _car_holder.get_children():
		c.queue_free()
	var car := MUI.vehicle_display(save.selected_vehicle, 460.0)
	car.anchor_left = 0.5
	car.anchor_right = 0.5
	car.anchor_top = 0.70
	car.anchor_bottom = 0.70
	car.offset_left = -230.0
	car.offset_right = 230.0
	car.offset_top = -car.custom_minimum_size.y + 14.0
	car.offset_bottom = 14.0
	_car_holder.add_child(car)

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
