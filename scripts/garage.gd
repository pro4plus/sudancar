# Stage 4 garage: spend banked coins (total_coins) on three upgrade tracks
# (engine / fuel tank / tires), 5 levels each. The parked Hilux is the same
# frozen showcase as the main menu; the upgrade rows live on the right half.
# Buying deducts coins and persists the level in user://save.cfg immediately.
# Screenshot hook: run with `-- --screenshot-garage` to save /tmp/mishwar-garage.png
# (vehicles tab), or `-- --screenshot-garage-upgrades` for the upgrades tab.
# Purchase test hook: `-- --test-purchase` buys levels on a seeded save,
# verifies persistence across a reload, restores the original save, quits.
extends Node2D

const COIN_TEXTURE := "res://collectibles/coins/coin.png"

var save: SaveManager
var audio: AudioManager
var _balance_label: Label
var _rows := {} # track -> {pips: HBoxContainer, effect: Label, button: Button}
var _showcase: VehicleController # parked vehicle on the left; rebuilt on selection change
var _shot_timer := -1.0
var _shot_upgrades := false # FIXES2: --screenshot-garage-upgrades shoots the upgrades tab
var _camera: Camera2D
# FIXES2 — garage redesign: two separate sections (vehicles / upgrades)
# switched by tabs. The vehicle section is its own screen with a LARGE
# preview (camera zoom 1.5 on the parked vehicle), a big info panel and
# prev/next browsing; the upgrades live on their own tab.
var _section := "vehicles" # "vehicles" | "upgrades"
var _veh_index := 0 # index into Vehicles.IDS of the previewed vehicle
var _vehicles_section: Control
var _upgrades_section: Control
var _tab_vehicles_btn: Button
var _tab_upgrades_btn: Button
var _veh_name: Label
var _veh_desc: Label
var _veh_stats: Label
var _veh_price: Label
var _veh_action_btn: Button
var _veh_counter: Label

func _ready() -> void:
	save = SaveManager.new()
	save.load_from_disk()
	audio = AudioManager.new()
	audio.muted = save.muted
	audio.volume = save.volume
	add_child(audio)
	audio.settings_changed.connect(func(muted_value: bool, volume_value: float) -> void:
		save.muted = muted_value
		save.volume = volume_value
		save.save_to_disk())
	if "--screenshot-garage" in OS.get_cmdline_user_args() \
		or "--screenshot-garage" in OS.get_cmdline_args():
		_shot_timer = 0.7
	if "--screenshot-garage-upgrades" in OS.get_cmdline_user_args() \
		or "--screenshot-garage-upgrades" in OS.get_cmdline_args():
		_shot_timer = 0.7
		_shot_upgrades = true

	var terrain := TerrainGenerator.new()
	add_child(terrain)
	# FIXES2: the preview starts on the SELECTED vehicle.
	_veh_index = Vehicles.IDS.find(save.selected_vehicle)
	if _veh_index < 0:
		_veh_index = 0
	_rebuild_showcase()

	# FIXES2: the camera is stored so the two tabs can frame the world
	# differently — the vehicle tab zooms in on the parked vehicle
	# (large preview), the upgrades tab uses the normal wide view.
	_camera = Camera2D.new()
	_camera.global_position = Vector2(140, -145)
	add_child(_camera)
	_camera.make_current()
	_build_ui()
	# FIXES2: the upgrades-tab screenshot switches to that tab after
	# _build_ui() (which defaults to the vehicles tab).
	if _shot_upgrades:
		_set_section("upgrades")

	if "--test-purchase" in OS.get_cmdline_user_args() \
		or "--test-purchase" in OS.get_cmdline_args():
		_run_purchase_test()
	if "--test-vehicles" in OS.get_cmdline_user_args() \
		or "--test-vehicles" in OS.get_cmdline_args():
		_run_vehicle_test()
	if "--test-vehicles-b" in OS.get_cmdline_user_args() \
		or "--test-vehicles-b" in OS.get_cmdline_args():
		_run_vehicle_test_b()
	if "--test-vehicles-c" in OS.get_cmdline_user_args() \
		or "--test-vehicles-c" in OS.get_cmdline_args():
		_run_vehicle_test_c()
	if "--test-unlock" in OS.get_cmdline_user_args() \
		or "--test-unlock" in OS.get_cmdline_args():
		_run_unlock_test()

func _on_back_pressed() -> void:
	await get_tree().create_timer(0.12).timeout
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")

# (Re)build the parked showcase for the PREVIEWED vehicle (the one the
# user is browsing with prev/next — not necessarily the selected one).
# The old one is freed; the new one is frozen, so the menu/garage stays
# a static showcase.
func _rebuild_showcase() -> void:
	if _showcase != null and is_instance_valid(_showcase):
		_showcase.queue_free()
		_showcase = null
	var vehicle := VehicleController.new()
	vehicle.vehicle_id = Vehicles.IDS[_veh_index]
	add_child(vehicle)
	# Parked showcase on the LEFT of the screen (the info panel lives
	# on the right): truck at world x=-200 renders at screen x≈350
	# with the vehicle-tab camera (zoom 1.5), big and clear. Parked by
	# wheel_drop() so every vehicle's wheels sit exactly on the ground.
	vehicle.reset_to(Vector2(-200, -vehicle.wheel_drop() - 2), true)
	vehicle.chassis.freeze = true
	vehicle.rear_wheel.freeze = true
	vehicle.front_wheel.freeze = true
	_showcase = vehicle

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

func _level_of(track: String) -> int:
	match track:
		"engine":
			return save.engine_level
		"fuel":
			return save.fuel_level
		"tires":
			return save.tires_level
	return 0

func _set_level(track: String, value: int) -> void:
	match track:
		"engine":
			save.engine_level = value
		"fuel":
			save.fuel_level = value
		"tires":
			save.tires_level = value

# Buy the next level of a track. Returns true on success. Guards: maxed
# level, insufficient coins. On success deducts, persists, refreshes UI.
func _buy(track: String) -> bool:
	var level: int = _level_of(track)
	if level >= Upgrades.MAX_LEVEL:
		return false
	var cost: int = Upgrades.cost_for(track, level)
	if save.total_coins < cost:
		return false
	save.total_coins -= cost
	_set_level(track, level + 1)
	save.save_to_disk()
	_refresh_ui()
	print("[GARAGE] bought %s lv %d -> %d for %d coins, balance=%d" % [
		track, level, level + 1, cost, save.total_coins])
	return true

# Buy a vehicle with banked coins. Guards: already owned, insufficient
# coins. On success deducts, marks owned, persists immediately.
func _buy_vehicle(vehicle_id: String) -> bool:
	if vehicle_id in save.owned_vehicles:
		return false
	var cost: int = Vehicles.price_for(vehicle_id)
	if save.total_coins < cost:
		return false
	save.total_coins -= cost
	save.owned_vehicles.append(vehicle_id)
	save.save_to_disk()
	_refresh_ui()
	print("[GARAGE] bought vehicle %s for %d coins, balance=%d" % [
		vehicle_id, cost, save.total_coins])
	return true

# Select an owned vehicle to drive. Guards: must be owned (unless the
# Stage 6 TEST_UNLOCK_ALL flag bypasses purchase gating). Persists
# immediately and rebuilds the parked showcase.
func _select_vehicle(vehicle_id: String) -> bool:
	if vehicle_id not in save.owned_vehicles and not Vehicles.TEST_UNLOCK_ALL:
		return false
	if save.selected_vehicle == vehicle_id:
		return false
	save.selected_vehicle = vehicle_id
	save.save_to_disk()
	# FIXES2: keep the preview on the newly selected vehicle, so the
	# showcase rebuild shows what was just selected (the showcase is
	# built from _veh_index, not from save.selected_vehicle).
	_veh_index = Vehicles.IDS.find(vehicle_id)
	_rebuild_showcase()
	_refresh_ui()
	print("[GARAGE] selected vehicle %s" % vehicle_id)
	return true

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)

	var title := _make_label("الكراج", 32, true)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-400, 6)
	title.size = Vector2(800, 62)
	ui.add_child(title)

	# Balance under the title: banknote icon + total coins.
	if ResourceLoader.exists(COIN_TEXTURE):
		var coin_tex := load(COIN_TEXTURE) as Texture2D
		var icon := Sprite2D.new()
		icon.texture = coin_tex
		icon.position = Vector2(505, 97)
		icon.scale = Vector2.ONE * (44.0 / float(coin_tex.get_width()))
		ui.add_child(icon)
	_balance_label = _make_label("", 26, true)
	_balance_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	_balance_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_balance_label.position = Vector2(-300, 72)
	_balance_label.size = Vector2(600, 50)
	ui.add_child(_balance_label)

	# FIXES2: two tabs — the vehicles get their OWN screen with a large
	# preview, the upgrades get their own screen. No more 9 tiny cards
	# squeezed above 3 upgrade rows on one crowded screen.
	_tab_vehicles_btn = _make_tab_button("المركبات")
	_tab_vehicles_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tab_vehicles_btn.position = Vector2(-220, 130)
	_tab_vehicles_btn.size = Vector2(200, 56)
	_tab_vehicles_btn.pressed.connect(func() -> void: _set_section("vehicles"))
	audio.bind_click(_tab_vehicles_btn)
	ui.add_child(_tab_vehicles_btn)
	_tab_upgrades_btn = _make_tab_button("الترقيات")
	_tab_upgrades_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tab_upgrades_btn.position = Vector2(20, 130)
	_tab_upgrades_btn.size = Vector2(200, 56)
	_tab_upgrades_btn.pressed.connect(func() -> void: _set_section("upgrades"))
	audio.bind_click(_tab_upgrades_btn)
	ui.add_child(_tab_upgrades_btn)

	_vehicles_section = Control.new()
	_vehicles_section.set_anchors_preset(Control.PRESET_FULL_RECT)
	# FIX3 — the sections MUST NOT eat clicks: a full-rect Control
	# defaults to MOUSE_FILTER_STOP, and both sections are added to the
	# CanvasLayer AFTER the tab buttons, so they sit above the tabs in
	# GUI picking order and swallow every tap on the tab row — the
	# «الترقيات» button never received a press (reproduced in the web
	# build: identical screenshots before/after the tap, tab highlight
	# never switched). IGNORE lets clicks fall through to the tabs
	# (and to nothing else — there is nothing below the sections but
	# the tab buttons); the sections' CHILDREN (panel, buttons) still
	# receive their own input normally.
	_vehicles_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_vehicles_section)
	_build_vehicles_section(_vehicles_section)

	_upgrades_section = Control.new()
	_upgrades_section.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrades_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_upgrades_section)
	_build_upgrades_section(_upgrades_section)

	var back_btn := Button.new()
	back_btn.text = "رجوع"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.add_theme_font_override("font", _font(true))
	back_btn.add_theme_font_size_override("font_size", 32)
	back_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back_btn.position = Vector2(24, -84)
	back_btn.size = Vector2(180, 64)
	back_btn.pressed.connect(_on_back_pressed)
	audio.bind_click(back_btn)
	ui.add_child(back_btn)

	var hint := _make_label("اجمع أوراق الجنيه في الجولات لتشتري ترقيات", 18, false)
	hint.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.position = Vector2(-560, -60)
	hint.size = Vector2(540, 36)
	ui.add_child(hint)

	_set_section("vehicles")
	_refresh_ui()

func _make_tab_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font(true))
	b.add_theme_font_size_override("font_size", 28)
	return b

func _style_tab(btn: Button, active: bool) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.12, 0.52, 0.29) if active else Color(0.15, 0.24, 0.29)
		bs.corner_radius_top_left = 14
		bs.corner_radius_top_right = 14
		bs.corner_radius_bottom_left = 14
		bs.corner_radius_bottom_right = 14
		bs.border_color = Color(1, 1, 1, 0.35)
		bs.set_border_width_all(2)
		bs.content_margin_top = 4
		bs.content_margin_bottom = 4
		btn.add_theme_stylebox_override(state, bs)

# Switch sections: tab styles, section visibility, showcase visibility,
# and the camera (the vehicle tab zooms 1.5x onto the parked vehicle so
# it renders ~625 px wide, big and clear; the upgrades tab uses the
# normal wide view). The camera maths: vehicle at world (-200, -wheel_drop)
# renders at screen (351,400) with camera (-7,-122) at zoom 1.5.
func _set_section(section: String) -> void:
	_section = section
	_vehicles_section.visible = section == "vehicles"
	_upgrades_section.visible = section == "upgrades"
	_style_tab(_tab_vehicles_btn, section == "vehicles")
	_style_tab(_tab_upgrades_btn, section == "upgrades")
	if _showcase != null and is_instance_valid(_showcase):
		_showcase.visible = section == "vehicles"
	if section == "vehicles":
		_camera.zoom = Vector2(1.5, 1.5)
		_camera.global_position = Vector2(-7, -122)
	else:
		_camera.zoom = Vector2.ONE
		_camera.global_position = Vector2(140, -145)

# Vehicles section: the world showcase (big, left) + a large info panel
# (right) + prev/next browsing + a counter. Nothing else on this screen.
func _build_vehicles_section(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-520, 210)
	panel.size = Vector2(500, 420)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	_veh_name = _make_label("", 36, true)
	_veh_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_veh_name)
	_veh_desc = _make_label("", 20, false)
	_veh_desc.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	_veh_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_veh_desc)
	_veh_stats = _make_label("", 22, false)
	_veh_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_veh_stats)
	_veh_price = _make_label("", 24, true)
	_veh_price.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	_veh_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_veh_price)
	_veh_action_btn = Button.new()
	_veh_action_btn.focus_mode = Control.FOCUS_NONE
	_veh_action_btn.add_theme_font_override("font", _font(true))
	_veh_action_btn.add_theme_font_size_override("font_size", 28)
	_veh_action_btn.custom_minimum_size = Vector2(0, 64)
	_veh_action_btn.pressed.connect(_on_preview_action)
	audio.bind_click(_veh_action_btn)
	box.add_child(_veh_action_btn)

	# Prev / next browsing under the showcase + a counter.
	var prev_btn := Button.new()
	prev_btn.text = "السابق"
	prev_btn.focus_mode = Control.FOCUS_NONE
	prev_btn.add_theme_font_override("font", _font(true))
	prev_btn.add_theme_font_size_override("font_size", 28)
	prev_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	prev_btn.position = Vector2(120, 560)
	prev_btn.size = Vector2(180, 64)
	prev_btn.pressed.connect(func() -> void: _preview_step(-1))
	audio.bind_click(prev_btn)
	parent.add_child(prev_btn)
	_veh_counter = _make_label("", 24, true)
	_veh_counter.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_veh_counter.position = Vector2(320, 560)
	_veh_counter.size = Vector2(160, 64)
	_veh_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(_veh_counter)
	var next_btn := Button.new()
	next_btn.text = "التالي"
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.add_theme_font_override("font", _font(true))
	next_btn.add_theme_font_size_override("font_size", 28)
	next_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	next_btn.position = Vector2(500, 560)
	next_btn.size = Vector2(180, 64)
	next_btn.pressed.connect(func() -> void: _preview_step(1))
	audio.bind_click(next_btn)
	parent.add_child(next_btn)

# Upgrades section: the three upgrade rows, full-width and roomy, on
# their own screen (the showcase is hidden on this tab). The rows sit
# inside one opaque panel so no street sign shows through the gaps
# between them.
func _build_upgrades_section(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.position = Vector2(-550, 210)
	panel.size = Vector2(1100, 410)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.10, 0.97)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	margin.add_child(rows)
	for track in Upgrades.TRACKS:
		rows.add_child(_build_row(track))

# Browse the preview: step wraps around the nine vehicles.
func _preview_step(delta: int) -> void:
	_veh_index = posmod(_veh_index + delta, Vehicles.IDS.size())
	_rebuild_showcase()
	_refresh_ui()

# The previewed vehicle's action button: buy it if locked and
# affordable, select it if owned, nothing if already selected.
# Stage 6: while TEST_UNLOCK_ALL is on, the button always selects (the
# price is still shown in the info panel, but no purchase is needed).
func _on_preview_action() -> void:
	var vehicle_id: String = Vehicles.IDS[_veh_index]
	if Vehicles.TEST_UNLOCK_ALL:
		_select_vehicle(vehicle_id)
		return
	if vehicle_id not in save.owned_vehicles:
		_buy_vehicle(vehicle_id)
	elif save.selected_vehicle != vehicle_id:
		_select_vehicle(vehicle_id)

func _build_row(track: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1100, 120)
	# Opaque dark panel so the street behind never bleeds through the text.
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14
	style.corner_radius_bottom_right = 14
	panel.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	margin.add_child(box)

	# Top line: name + level pips + "n/5".
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	# Stage 5C: name 20 pt (was 24) — the row's TRUE height is driven by
	# its content, not by custom_minimum_size: at 24 pt the name label
	# alone is ~50 px and the row measured ~118 px, so the third row
	# fell off the 720 px screen (its buy line was cut off).
	var name_l := _make_label(Upgrades.TRACK_NAMES[track], 24, true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name_l)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 6)
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in Upgrades.MAX_LEVEL:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(24, 24)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.color = Color(0.25, 0.25, 0.25)
		pips.add_child(pip)
	top.add_child(pips)
	var lv_l := _make_label("", 22, true)
	lv_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv_l.custom_minimum_size = Vector2(52, 30)
	lv_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lv_l)

	# Line 2: effect text + buy button on ONE line — a separate button row
	# would make each panel ~190 px tall and the third row would fall off
	# the 720 px screen (Arabic line metrics are ~1.9x point size).
	# Insufficient funds is shown as the disabled button's own text.
	var line2 := HBoxContainer.new()
	line2.add_theme_constant_override("separation", 12)
	box.add_child(line2)
	var effect := _make_label("", 20, false)
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line2.add_child(effect)
	var buy_btn := Button.new()
	buy_btn.focus_mode = Control.FOCUS_NONE
	buy_btn.add_theme_font_override("font", _font(true))
	buy_btn.add_theme_font_size_override("font_size", 22)
	buy_btn.custom_minimum_size = Vector2(280, 52)
	# Flat stylebox with 2 px content margins: the default theme button
	# (22 pt font + ~16 px stylebox margins) made this line ~60 px tall
	# and the row ~118 px. At 18 pt + 2 px margins the button is ~44 px,
	# so the row is ~96 px and fits its 100 px panel.
	for state in ["normal", "hover", "pressed", "disabled"]:
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.23, 0.23, 0.25) if state == "normal" else \
			Color(0.30, 0.30, 0.32) if state == "hover" else \
			Color(0.16, 0.16, 0.18) if state == "pressed" else \
			Color(0.16, 0.16, 0.18)
		bs.corner_radius_top_left = 6
		bs.corner_radius_top_right = 6
		bs.corner_radius_bottom_left = 6
		bs.corner_radius_bottom_right = 6
		bs.content_margin_top = 2
		bs.content_margin_bottom = 2
		bs.content_margin_left = 8
		bs.content_margin_right = 8
		buy_btn.add_theme_stylebox_override(state, bs)
	buy_btn.pressed.connect(func() -> void: _buy(track))
	audio.bind_click(buy_btn)
	line2.add_child(buy_btn)

	_rows[track] = {"pips": pips, "level": lv_l, "effect": effect, "button": buy_btn}
	return panel

func _refresh_ui() -> void:
	_balance_label.text = "رصيدك: %d" % save.total_coins
	# FIXES2 — the vehicle INFO PANEL for the previewed vehicle (the big
	# showcase). Stats are derived from the vehicle's own config:
	# top speed in km/h (30 px = 1 m, so x0.12), approximate range from
	# the tank size (~5.4 m per tank unit), and the weight class from
	# the chassis mass.
	var vid: String = Vehicles.IDS[_veh_index]
	var cfg = Vehicles.config_for(vid)
	_veh_name.text = Vehicles.name_for(vid)
	_veh_desc.text = Vehicles.desc_for(vid)
	var top_kmh: int = int(round(cfg.MAX_SPEED_PX * 0.12))
	var range_m: int = int(round(cfg.FUEL_TANK_BASE * 5.4 / 10.0)) * 10
	var weight: String = "خفيف" if cfg.CHASSIS_MASS < 14 else ("ثقيل" if cfg.CHASSIS_MASS > 20 else "متوسط")
	_veh_stats.text = "السرعة القصوى: %d كم في الساعة\nالمدى التقريبي: %d م\nالوزن: %s" % [top_kmh, range_m, weight]
	_veh_counter.text = "%d من %d" % [_veh_index + 1, Vehicles.IDS.size()]
	if vid in save.owned_vehicles:
		_veh_price.text = "مملوكة"
	else:
		_veh_price.text = "السعر: %d" % Vehicles.price_for(vid)
	if save.selected_vehicle == vid:
		_veh_action_btn.text = "مختارة"
		_veh_action_btn.disabled = true
	elif vid in save.owned_vehicles or Vehicles.TEST_UNLOCK_ALL:
		_veh_action_btn.text = "اختيار"
		_veh_action_btn.disabled = false
	else:
		var cost: int = Vehicles.price_for(vid)
		if save.total_coins >= cost:
			_veh_action_btn.text = "شراء: %d" % cost
			_veh_action_btn.disabled = false
		else:
			_veh_action_btn.text = "رصيد غير كافٍ"
			_veh_action_btn.disabled = true
	# Upgrade rows show the SELECTED vehicle's real numbers (the vans
	# have different base torque and tank size from the Hilux).
	var sel_cfg = Vehicles.config_for(save.selected_vehicle)
	for track in Upgrades.TRACKS:
		var row: Dictionary = _rows[track]
		var level: int = _level_of(track)
		var pips: HBoxContainer = row["pips"]
		for i in Upgrades.MAX_LEVEL:
			var pip: ColorRect = pips.get_child(i)
			pip.color = Color(1.0, 0.85, 0.30) if i < level else Color(0.25, 0.25, 0.25)
		(row["level"] as Label).text = "%d من 5" % level
		(row["effect"] as Label).text = Upgrades.effect_text_for(
			track, level, sel_cfg.ENGINE_TORQUE, sel_cfg.FUEL_TANK_BASE,
			sel_cfg.WHEEL_FRICTION)
		var btn: Button = row["button"]
		if level >= Upgrades.MAX_LEVEL:
			btn.text = "المستوى الأقصى"
			btn.disabled = true
		else:
			var cost: int = Upgrades.cost_for(track, level)
			if save.total_coins >= cost:
				btn.text = "شراء: %d" % cost
				btn.disabled = false
			else:
				btn.text = "رصيد غير كافٍ"
				btn.disabled = true

func _process(delta: float) -> void:
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_shot_timer = -1.0
			_take_screenshot()

func _take_screenshot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var path := "/tmp/mishwar-garage-upgrades.png" if _shot_upgrades else "/tmp/mishwar-garage.png"
	var tex: Texture2D = get_viewport().get_texture()
	if tex == null:
		print("[SHOT] skipped %s — no viewport texture (headless mode)" % path)
		get_tree().quit()
		return
	var img: Image = tex.get_image()
	if img == null:
		print("[SHOT] skipped %s — get_image() returned null (headless mode)" % path)
		get_tree().quit()
		return
	img.save_png(path)
	print("[SHOT] saved %s size=%s" % [path, img.get_size()])
	get_tree().quit()

# Headless purchase test: seeds a known save, buys through the real _buy()
# path, verifies the levels + balance persist across a disk reload, checks
# the insufficient-funds guard, then RESTORES the original save and quits.
func _run_purchase_test() -> void:
	var orig_best: float = save.best_distance_m
	var orig_coins: int = save.total_coins
	var orig_eng: int = save.engine_level
	var orig_fuel: int = save.fuel_level
	var orig_tire: int = save.tires_level
	print("[PURCHASE-TEST] original save best=%.1f coins=%d eng=%d fuel=%d tires=%d" % [
		orig_best, orig_coins, orig_eng, orig_fuel, orig_tire])
	var ok := true

	save.total_coins = 500
	save.engine_level = 0
	save.fuel_level = 0
	save.tires_level = 0
	save.save_to_disk()

	if not _buy("engine"):
		ok = false
		print("[PURCHASE-TEST] FAIL: engine lv1 buy rejected (500 coins, cost 100)")
	if save.engine_level != 1 or save.total_coins != 400:
		ok = false
		print("[PURCHASE-TEST] FAIL: after engine buy level=%d coins=%d (expect 1, 400)" % [save.engine_level, save.total_coins])
	if not _buy("fuel"):
		ok = false
		print("[PURCHASE-TEST] FAIL: fuel lv1 buy rejected (400 coins, cost 100)")
	if save.fuel_level != 1 or save.total_coins != 300:
		ok = false
		print("[PURCHASE-TEST] FAIL: after fuel buy level=%d coins=%d (expect 1, 300)" % [save.fuel_level, save.total_coins])
	if not _buy("engine"):
		ok = false
		print("[PURCHASE-TEST] FAIL: engine lv2 buy rejected (300 coins, cost 250)")
	if save.engine_level != 2 or save.total_coins != 50:
		ok = false
		print("[PURCHASE-TEST] FAIL: after engine lv2 level=%d coins=%d (expect 2, 50)" % [save.engine_level, save.total_coins])
	# Insufficient funds: tires lv1 costs 100, balance is 50 — must refuse.
	if _buy("tires"):
		ok = false
		print("[PURCHASE-TEST] FAIL: tires buy accepted with 50 coins (cost 100)")
	if save.tires_level != 0 or save.total_coins != 50:
		ok = false
		print("[PURCHASE-TEST] FAIL: refused buy changed state level=%d coins=%d" % [save.tires_level, save.total_coins])

	# Persistence: reload from disk and check the bought levels survived.
	var check := SaveManager.new()
	check.load_from_disk()
	if check.engine_level != 2 or check.fuel_level != 1 or check.tires_level != 0 or check.total_coins != 50:
		ok = false
		print("[PURCHASE-TEST] FAIL: reload mismatch eng=%d fuel=%d tires=%d coins=%d (expect 2/1/0/50)" % [
			check.engine_level, check.fuel_level, check.tires_level, check.total_coins])
	if check.best_distance_m != orig_best:
		ok = false
		print("[PURCHASE-TEST] FAIL: reload best=%.1f changed (expect %.1f)" % [check.best_distance_m, orig_best])

	# Restore the original save exactly.
	save.best_distance_m = orig_best
	save.total_coins = orig_coins
	save.engine_level = orig_eng
	save.fuel_level = orig_fuel
	save.tires_level = orig_tire
	save.save_to_disk()
	var restored := SaveManager.new()
	restored.load_from_disk()
	if restored.best_distance_m != orig_best or restored.total_coins != orig_coins \
		or restored.engine_level != orig_eng or restored.fuel_level != orig_fuel \
		or restored.tires_level != orig_tire:
		ok = false
		print("[PURCHASE-TEST] FAIL: original save not restored cleanly")
	print("[PURCHASE-TEST] %s" % ("PASS — buys deduct + persist, insufficient-funds guard works, original save restored" if ok else "FAIL"))
	get_tree().quit()

# Stage 6 unlock test: seeds a FRESH save (0 coins, only the Hilux
# owned), then selects each vehicle through the real _select_vehicle()
# path with no purchase, checks the garage buttons read "اختيار" /
# "مختارة" (never "شراء" / "رصيد غير كافٍ"), verifies the selection
# persists across a disk reload WITHOUT granting ownership, then
# RESTORES the original save and quits.
func _run_unlock_test() -> void:
	var orig_best: float = save.best_distance_m
	var orig_coins: int = save.total_coins
	var orig_eng: int = save.engine_level
	var orig_fuel: int = save.fuel_level
	var orig_tire: int = save.tires_level
	var orig_sel: String = save.selected_vehicle
	var orig_owned: Array = save.owned_vehicles.duplicate()
	print("[UNLOCK-TEST] flag TEST_UNLOCK_ALL=%s original save best=%.1f coins=%d sel=%s owned=%s" % [
		str(Vehicles.TEST_UNLOCK_ALL), orig_best, orig_coins, orig_sel, str(orig_owned)])
	var ok := true
	if not Vehicles.TEST_UNLOCK_ALL:
		print("[UNLOCK-TEST] SKIP — flag is off (test only meaningful with the unlock on)")
		get_tree().quit()
		return

	save.total_coins = 0
	save.owned_vehicles = ["hilux"]
	save.selected_vehicle = "hilux"
	save.save_to_disk()
	_refresh_ui()

	# Stage 5C: all nine must be selectable with zero coins and no purchase.
	for vid in Vehicles.IDS:
		if vid == "hilux":
			continue
		if not _select_vehicle(vid):
			ok = false
			print("[UNLOCK-TEST] FAIL: %s select rejected (0 coins, not owned)" % vid)
		if save.selected_vehicle != vid:
			ok = false
			print("[UNLOCK-TEST] FAIL: selected=%s (expect %s)" % [save.selected_vehicle, vid])
	if not _select_vehicle("hilux"):
		ok = false
		print("[UNLOCK-TEST] FAIL: hilux select rejected")
	# FIXES2: the preview action button must read "اختيار" / "مختارة" —
	# never a buy state — for every vehicle while the unlock is on.
	# The button acts on the PREVIEWED vehicle, so step the preview
	# through all nine and read the button + price label each time.
	_refresh_ui()
	for i in Vehicles.IDS.size():
		_veh_index = i
		_refresh_ui()
		var vid: String = Vehicles.IDS[i]
		var expect: String = "مختارة" if vid == "hilux" else "اختيار"
		if _veh_action_btn.text != expect:
			ok = false
			print("[UNLOCK-TEST] FAIL: action button %s='%s' (expect '%s')" % [vid, _veh_action_btn.text, expect])
		if _veh_counter.text != "%d من %d" % [i + 1, Vehicles.IDS.size()]:
			ok = false
			print("[UNLOCK-TEST] FAIL: counter '%s' (expect '%d من %d')" % [_veh_counter.text, i + 1, Vehicles.IDS.size()])
		if _veh_name.text != Vehicles.name_for(vid):
			ok = false
			print("[UNLOCK-TEST] FAIL: name '%s' (expect '%s')" % [_veh_name.text, Vehicles.name_for(vid)])
	# Prices must still be visible in the info panel's price label for
	# the unowned vehicles (the price is what they cost once the flag
	# is flipped back off).
	for i in Vehicles.IDS.size():
		var vid: String = Vehicles.IDS[i]
		if vid == "hilux":
			continue
		_veh_index = i
		_refresh_ui()
		if not (str(Vehicles.price_for(vid)) in _veh_price.text):
			ok = false
			print("[UNLOCK-TEST] FAIL: price not visible %s='%s'" % [vid, _veh_price.text])

	# Persistence: reload from disk — the selection survives, but the
	# unlock must NOT have granted ownership or spent coins.
	var check := SaveManager.new()
	check.load_from_disk()
	if check.selected_vehicle != "hilux" or check.total_coins != 0 \
		or check.owned_vehicles != ["hilux"]:
		ok = false
		print("[UNLOCK-TEST] FAIL: reload mismatch sel=%s coins=%d owned=%s (expect hilux/0/[hilux])" % [
			check.selected_vehicle, check.total_coins, str(check.owned_vehicles)])

	# Restore the original save exactly.
	save.best_distance_m = orig_best
	save.total_coins = orig_coins
	save.engine_level = orig_eng
	save.fuel_level = orig_fuel
	save.tires_level = orig_tire
	save.selected_vehicle = orig_sel
	save.owned_vehicles = orig_owned
	save.save_to_disk()
	var restored := SaveManager.new()
	restored.load_from_disk()
	if restored.best_distance_m != orig_best or restored.total_coins != orig_coins \
		or restored.selected_vehicle != orig_sel or restored.owned_vehicles != orig_owned:
		ok = false
		print("[UNLOCK-TEST] FAIL: original save not restored cleanly")
	print("[UNLOCK-TEST] %s" % ("PASS — all nine selectable with 0 coins, prices visible, no ownership granted, original save restored" if ok else "FAIL"))
	get_tree().quit()

# Headless vehicle test: seeds a known save, buys + selects through the
# real _buy_vehicle() / _select_vehicle() paths, checks the insufficient-
# funds and not-owned guards, verifies persistence across a disk reload,
# then RESTORES the original save and quits.
func _run_vehicle_test() -> void:
	var orig_best: float = save.best_distance_m
	var orig_coins: int = save.total_coins
	var orig_eng: int = save.engine_level
	var orig_fuel: int = save.fuel_level
	var orig_tire: int = save.tires_level
	var orig_sel: String = save.selected_vehicle
	var orig_owned: Array = save.owned_vehicles.duplicate()
	print("[VEHICLE-TEST] original save best=%.1f coins=%d sel=%s owned=%s" % [
		orig_best, orig_coins, orig_sel, str(orig_owned)])
	var ok := true

	save.total_coins = 1400
	save.owned_vehicles = ["hilux"]
	save.selected_vehicle = "hilux"
	save.save_to_disk()

	# Buy the Hyundai van (500) — balance 1400 -> 900, now owned.
	if not _buy_vehicle("hyundai"):
		ok = false
		print("[VEHICLE-TEST] FAIL: hyundai buy rejected (1400 coins, cost 500)")
	if "hyundai" not in save.owned_vehicles or save.total_coins != 900:
		ok = false
		print("[VEHICLE-TEST] FAIL: after hyundai buy owned=%s coins=%d (expect [hilux, hyundai], 900)" % [
			str(save.owned_vehicles), save.total_coins])
	# Blue van costs 1000, balance is 900 — must refuse.
	if _buy_vehicle("bluevan"):
		ok = false
		print("[VEHICLE-TEST] FAIL: bluevan buy accepted with 900 coins (cost 1000)")
	if "bluevan" in save.owned_vehicles or save.total_coins != 900:
		ok = false
		print("[VEHICLE-TEST] FAIL: refused buy changed state owned=%s coins=%d" % [
			str(save.owned_vehicles), save.total_coins])
	# Select the owned Hyundai; selecting the unowned blue van must refuse.
	if not _select_vehicle("hyundai"):
		ok = false
		print("[VEHICLE-TEST] FAIL: hyundai select rejected (owned)")
	if save.selected_vehicle != "hyundai":
		ok = false
		print("[VEHICLE-TEST] FAIL: selected=%s (expect hyundai)" % save.selected_vehicle)
	if _select_vehicle("bluevan"):
		ok = false
		print("[VEHICLE-TEST] FAIL: bluevan select accepted (not owned)")
	if save.selected_vehicle != "hyundai":
		ok = false
		print("[VEHICLE-TEST] FAIL: refused select changed selected=%s" % save.selected_vehicle)

	# Persistence: reload from disk and check the bought/selected state.
	var check := SaveManager.new()
	check.load_from_disk()
	if check.selected_vehicle != "hyundai" or "hyundai" not in check.owned_vehicles \
		or "bluevan" in check.owned_vehicles or check.total_coins != 900:
		ok = false
		print("[VEHICLE-TEST] FAIL: reload mismatch sel=%s owned=%s coins=%d (expect hyundai/[hilux,hyundai]/900)" % [
			check.selected_vehicle, str(check.owned_vehicles), check.total_coins])
	if check.best_distance_m != orig_best:
		ok = false
		print("[VEHICLE-TEST] FAIL: reload best=%.1f changed (expect %.1f)" % [check.best_distance_m, orig_best])

	# Restore the original save exactly.
	save.best_distance_m = orig_best
	save.total_coins = orig_coins
	save.engine_level = orig_eng
	save.fuel_level = orig_fuel
	save.tires_level = orig_tire
	save.selected_vehicle = orig_sel
	save.owned_vehicles = orig_owned
	save.save_to_disk()
	var restored := SaveManager.new()
	restored.load_from_disk()
	if restored.best_distance_m != orig_best or restored.total_coins != orig_coins \
		or restored.selected_vehicle != orig_sel or restored.owned_vehicles != orig_owned:
		ok = false
		print("[VEHICLE-TEST] FAIL: original save not restored cleanly")
	print("[VEHICLE-TEST] %s" % ("PASS — buy/select persist, guards work, original save restored" if ok else "FAIL"))
	get_tree().quit()

# Stage 5B vehicle test for the three NEW vehicles (rosa / hilux84 / lorry):
# buys + selects through the real paths, checks the insufficient-funds
# and not-owned guards, verifies persistence across a disk reload, then
# RESTORES the original save and quits. Run with TEST_UNLOCK_ALL flipped
# to false in vehicles.gd (temporarily — restore true afterwards), so the
# select-of-unowned guard is actually exercised. (The donkey cart was
# deleted 2026-12-06; hilux84 took its place in this test.)
func _run_vehicle_test_b() -> void:
	var orig_best: float = save.best_distance_m
	var orig_coins: int = save.total_coins
	var orig_eng: int = save.engine_level
	var orig_fuel: int = save.fuel_level
	var orig_tire: int = save.tires_level
	var orig_sel: String = save.selected_vehicle
	var orig_owned: Array = save.owned_vehicles.duplicate()
	print("[VEHICLE-TEST-B] flag TEST_UNLOCK_ALL=%s original save best=%.1f coins=%d sel=%s owned=%s" % [
		str(Vehicles.TEST_UNLOCK_ALL), orig_best, orig_coins, orig_sel, str(orig_owned)])
	var ok := true
	if Vehicles.TEST_UNLOCK_ALL:
		print("[VEHICLE-TEST-B] SKIP — flag is on; flip it to false to exercise the buy/select guards")
		get_tree().quit()
		return

	save.total_coins = 8000
	save.owned_vehicles = ["hilux"]
	save.selected_vehicle = "hilux"
	save.save_to_disk()

	# Buy rosa (1500) -> 6500, lorry (2000) -> 4500, hilux84 (2400) -> 2100.
	if not _buy_vehicle("rosa"):
		ok = false
		print("[VEHICLE-TEST-B] FAIL: rosa buy rejected (8000 coins, cost 1500)")
	if "rosa" not in save.owned_vehicles or save.total_coins != 6500:
		ok = false
		print("[VEHICLE-TEST-B] FAIL: after rosa buy owned=%s coins=%d (expect rosa owned, 6500)" % [
			str(save.owned_vehicles), save.total_coins])
	if not _buy_vehicle("lorry"):
		ok = false
		print("[VEHICLE-TEST-B] FAIL: lorry buy rejected (6500 coins, cost 2000)")
	if "lorry" not in save.owned_vehicles or save.total_coins != 4500:
		ok = false
		print("[VEHICLE-TEST-B] FAIL: after lorry buy owned=%s coins=%d (expect lorry owned, 4500)" % [
			str(save.owned_vehicles), save.total_coins])
	if not _buy_vehicle("hilux84"):
		ok = false
		print("[VEHICLE-TEST-B] FAIL: hilux84 buy rejected (4500 coins, cost 2400)")
	if "hilux84" not in save.owned_vehicles or save.total_coins != 2100:
		ok = false
		print("[VEHICLE-TEST-B] FAIL: after hilux84 buy owned=%s coins=%d (expect hilux84 owned, 2100)" % [
			str(save.owned_vehicles), save.total_coins])
	# Insufficient funds: reset to 200 coins with only the Hilux owned —
	# rosa (1500) must refuse.
	save.total_coins = 200
	save.owned_vehicles = ["hilux"]
	save.save_to_disk()
	if _buy_vehicle("rosa"):
		ok = false
		print("[VEHICLE-TEST-B] FAIL: rosa buy accepted with 200 coins (cost 1500)")
	if "rosa" in save.owned_vehicles or save.total_coins != 200:
		ok = false
		print("[VEHICLE-TEST-B] FAIL: refused buy changed state owned=%s coins=%d" % [
			str(save.owned_vehicles), save.total_coins])
	# Not-owned select guard: rosa is not owned now — must refuse.
	if _select_vehicle("rosa"):
		ok = false
		print("[VEHICLE-TEST-B] FAIL: rosa select accepted (not owned)")
	if save.selected_vehicle != "hilux":
		ok = false
		print("[VEHICLE-TEST-B] FAIL: refused select changed selected=%s" % save.selected_vehicle)

	# Select path: restore the bought state, select the lorry.
	save.total_coins = 2100
	save.owned_vehicles = ["hilux", "rosa", "lorry", "hilux84"]
	save.save_to_disk()
	if not _select_vehicle("lorry"):
		ok = false
		print("[VEHICLE-TEST-B] FAIL: lorry select rejected (owned)")
	if save.selected_vehicle != "lorry":
		ok = false
		print("[VEHICLE-TEST-B] FAIL: selected=%s (expect lorry)" % save.selected_vehicle)

	# Persistence: reload from disk and check the state survived.
	var check := SaveManager.new()
	check.load_from_disk()
	if check.selected_vehicle != "lorry" or check.total_coins != 2100 \
		or not ("rosa" in check.owned_vehicles and "lorry" in check.owned_vehicles \
		and "hilux84" in check.owned_vehicles):
		ok = false
		print("[VEHICLE-TEST-B] FAIL: reload mismatch sel=%s owned=%s coins=%d (expect lorry/[hilux,rosa,lorry,hilux84]/2100)" % [
			check.selected_vehicle, str(check.owned_vehicles), check.total_coins])
	if check.best_distance_m != orig_best:
		ok = false
		print("[VEHICLE-TEST-B] FAIL: reload best=%.1f changed (expect %.1f)" % [check.best_distance_m, orig_best])

	# Restore the original save exactly.
	save.best_distance_m = orig_best
	save.total_coins = orig_coins
	save.engine_level = orig_eng
	save.fuel_level = orig_fuel
	save.tires_level = orig_tire
	save.selected_vehicle = orig_sel
	save.owned_vehicles = orig_owned
	save.save_to_disk()
	var restored := SaveManager.new()
	restored.load_from_disk()
	if restored.best_distance_m != orig_best or restored.total_coins != orig_coins \
		or restored.selected_vehicle != orig_sel or restored.owned_vehicles != orig_owned:
		ok = false
		print("[VEHICLE-TEST-B] FAIL: original save not restored cleanly")
	print("[VEHICLE-TEST-B] %s" % ("PASS — new-vehicle buy/select persist, guards work, original save restored" if ok else "FAIL"))
	get_tree().quit()

# Stage 5C vehicle test for the three NEW Hilux variants (hilux80 / hilux82
# / hilux83): buys + selects through the real paths, checks the
# insufficient-funds and not-owned guards, verifies persistence across a
# disk reload, then RESTORES the original save and quits. Run with
# TEST_UNLOCK_ALL flipped to false in vehicles.gd (temporarily — restore
# true afterwards), so the select-of-unowned guard is actually exercised.
func _run_vehicle_test_c() -> void:
	var orig_best: float = save.best_distance_m
	var orig_coins: int = save.total_coins
	var orig_eng: int = save.engine_level
	var orig_fuel: int = save.fuel_level
	var orig_tire: int = save.tires_level
	var orig_sel: String = save.selected_vehicle
	var orig_owned: Array = save.owned_vehicles.duplicate()
	print("[VEHICLE-TEST-C] flag TEST_UNLOCK_ALL=%s original save best=%.1f coins=%d sel=%s owned=%s" % [
		str(Vehicles.TEST_UNLOCK_ALL), orig_best, orig_coins, orig_sel, str(orig_owned)])
	var ok := true
	if Vehicles.TEST_UNLOCK_ALL:
		print("[VEHICLE-TEST-C] SKIP — flag is on; flip it to false to exercise the buy/select guards")
		get_tree().quit()
		return

	save.total_coins = 5000
	save.owned_vehicles = ["hilux"]
	save.selected_vehicle = "hilux"
	save.save_to_disk()

	# Buy hilux80 (1200) -> 3800, hilux82 (1600) -> 2200, hilux83 (2000) -> 200.
	if not _buy_vehicle("hilux80"):
		ok = false
		print("[VEHICLE-TEST-C] FAIL: hilux80 buy rejected (5000 coins, cost 1200)")
	if "hilux80" not in save.owned_vehicles or save.total_coins != 3800:
		ok = false
		print("[VEHICLE-TEST-C] FAIL: after hilux80 buy owned=%s coins=%d (expect hilux80 owned, 3800)" % [
			str(save.owned_vehicles), save.total_coins])
	if not _buy_vehicle("hilux82"):
		ok = false
		print("[VEHICLE-TEST-C] FAIL: hilux82 buy rejected (3800 coins, cost 1600)")
	if "hilux82" not in save.owned_vehicles or save.total_coins != 2200:
		ok = false
		print("[VEHICLE-TEST-C] FAIL: after hilux82 buy owned=%s coins=%d (expect hilux82 owned, 2200)" % [
			str(save.owned_vehicles), save.total_coins])
	if not _buy_vehicle("hilux83"):
		ok = false
		print("[VEHICLE-TEST-C] FAIL: hilux83 buy rejected (2200 coins, cost 2000)")
	if "hilux83" not in save.owned_vehicles or save.total_coins != 200:
		ok = false
		print("[VEHICLE-TEST-C] FAIL: after hilux83 buy owned=%s coins=%d (expect hilux83 owned, 200)" % [
			str(save.owned_vehicles), save.total_coins])
	# Insufficient funds: reset to 200 coins with only the Hilux owned —
	# hilux83 (2000) must refuse.
	save.total_coins = 200
	save.owned_vehicles = ["hilux"]
	save.save_to_disk()
	if _buy_vehicle("hilux83"):
		ok = false
		print("[VEHICLE-TEST-C] FAIL: hilux83 buy accepted with 200 coins (cost 2000)")
	if "hilux83" in save.owned_vehicles or save.total_coins != 200:
		ok = false
		print("[VEHICLE-TEST-C] FAIL: refused buy changed state owned=%s coins=%d" % [
			str(save.owned_vehicles), save.total_coins])
	# Not-owned select guard: hilux83 is not owned now — must refuse.
	if _select_vehicle("hilux83"):
		ok = false
		print("[VEHICLE-TEST-C] FAIL: hilux83 select accepted (not owned)")
	if save.selected_vehicle != "hilux":
		ok = false
		print("[VEHICLE-TEST-C] FAIL: refused select changed selected=%s" % save.selected_vehicle)

	# Select path: restore the bought state, select hilux82.
	save.total_coins = 200
	save.owned_vehicles = ["hilux", "hilux80", "hilux82", "hilux83"]
	save.save_to_disk()
	if not _select_vehicle("hilux82"):
		ok = false
		print("[VEHICLE-TEST-C] FAIL: hilux82 select rejected (owned)")
	if save.selected_vehicle != "hilux82":
		ok = false
		print("[VEHICLE-TEST-C] FAIL: selected=%s (expect hilux82)" % save.selected_vehicle)

	# Persistence: reload from disk and check the state survived.
	var check := SaveManager.new()
	check.load_from_disk()
	if check.selected_vehicle != "hilux82" or check.total_coins != 200 \
		or not ("hilux80" in check.owned_vehicles and "hilux82" in check.owned_vehicles \
		and "hilux83" in check.owned_vehicles):
		ok = false
		print("[VEHICLE-TEST-C] FAIL: reload mismatch sel=%s owned=%s coins=%d (expect hilux82/[hilux,hilux80,hilux82,hilux83]/200)" % [
			check.selected_vehicle, str(check.owned_vehicles), check.total_coins])
	if check.best_distance_m != orig_best:
		ok = false
		print("[VEHICLE-TEST-C] FAIL: reload best=%.1f changed (expect %.1f)" % [check.best_distance_m, orig_best])

	# Restore the original save exactly.
	save.best_distance_m = orig_best
	save.total_coins = orig_coins
	save.engine_level = orig_eng
	save.fuel_level = orig_fuel
	save.tires_level = orig_tire
	save.selected_vehicle = orig_sel
	save.owned_vehicles = orig_owned
	save.save_to_disk()
	var restored := SaveManager.new()
	restored.load_from_disk()
	if restored.best_distance_m != orig_best or restored.total_coins != orig_coins \
		or restored.selected_vehicle != orig_sel or restored.owned_vehicles != orig_owned:
		ok = false
		print("[VEHICLE-TEST-C] FAIL: original save not restored cleanly")
	print("[VEHICLE-TEST-C] %s" % ("PASS — new-Hilux buy/select persist, guards work, original save restored" if ok else "FAIL"))
	get_tree().quit()
