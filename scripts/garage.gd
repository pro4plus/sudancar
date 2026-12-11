# Stage 4 garage: spend banked coins (total_coins) on three upgrade tracks
# (engine / fuel tank / tires), 5 levels each. The parked Hilux is the same
# frozen showcase as the main menu; the upgrade rows live on the right half.
# Buying deducts coins and persists the level in user://save.cfg immediately.
# Screenshot hook: run with `-- --screenshot-garage` to save /tmp/mishwar-garage.png
# (vehicles tab), or `-- --screenshot-garage-upgrades` for the upgrades tab.
# Purchase test hook: `-- --test-purchase` buys levels on a seeded save,
# verifies persistence across a reload, restores the original save, quits.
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
var _veh_stats: Label # REDESIGN: unused now (stat bars replace the text stats) — kept so old references do not break.
var _veh_price: Label
var _veh_action_btn: Button
var _veh_counter: Label # REDESIGN: unused now (the card list replaces prev/next + counter) — kept for compatibility.
var _veh_thumb: TextureRect # REDESIGN: body-sprite thumbnail of the previewed vehicle.
var _stat_fills := {} # REDESIGN: stat -> fill ColorRect (speed/torque/stability bars).
var _veh_cards := {} # REDESIGN: vehicle id -> card Button (highlight the previewed one).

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
	# REDESIGN (2026-12-06, ui-garage.jpg): one screen, no tabs — the
	# reference garage has the vehicle on the LEFT (name + stat bars +
	# upgrade buttons + green confirm) and a scrollable «اختر المركبة»
	# card list on the RIGHT. The old two-tab layout (vehicles tab with
	# prev/next browsing, upgrades on a separate tab) is gone; the three
	# upgrade tracks now live in the left panel under the stat bars, and
	# the nine vehicles are cards with body-sprite thumbnails. The
	# workshop feel comes from a muted street backdrop (dark overlay)
	# plus a small code-drawn Sudanese flag; the parked 3D showcase is
	# hidden — the body sprite is the thumbnail now (left panel + cards).
	var ui := CanvasLayer.new()
	add_child(ui)

	# Workshop backdrop: mute the street into a dark backdrop.
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.layout_direction = Control.LAYOUT_DIRECTION_LTR
	backdrop.color = Color(0.05, 0.045, 0.04, 0.62)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(backdrop)
	# Small Sudanese flag, top-right (red/white/black stripes + green
	# triangle), drawn with rects — the workshop in the reference has
	# Sudanese flags on the wall.
	var flag := Control.new()
	_lay(flag, Control.PRESET_TOP_RIGHT, Vector2(-148, 14), Vector2(124, 62))
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flag)
	var stripe_h := 62.0 / 3.0
	for i in 3:
		var stripe := ColorRect.new()
		stripe.position = Vector2(0, i * stripe_h)
		stripe.size = Vector2(124, stripe_h)
		stripe.color = [Color(0.75, 0.08, 0.12), Color(0.95, 0.95, 0.95), Color(0.05, 0.05, 0.05)][i]
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flag.add_child(stripe)
	var tri := Polygon2D.new()
	tri.polygon = PackedVector2Array([Vector2(0, 0), Vector2(52, 31), Vector2(0, 62)])
	tri.color = Color(0.05, 0.45, 0.20)
	flag.add_child(tri)

	# Back button, top-left (moved up from the bottom so the left panel
	# can run the full height of the screen).
	var back_btn := Button.new()
	back_btn.text = "رجوع"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.add_theme_font_override("font", _font(true))
	back_btn.add_theme_font_size_override("font_size", 26)
	_lay(back_btn, Control.PRESET_TOP_LEFT, Vector2(24, 14), Vector2(130, 52))
	back_btn.pressed.connect(_on_back_pressed)
	audio.bind_click(back_btn)
	ui.add_child(back_btn)

	var title := _make_label("الكراج", 32, true)
	_lay(title, Control.PRESET_CENTER_TOP, Vector2(-400, 6), Vector2(800, 62))
	ui.add_child(title)

	# Balance under the title: banknote icon + total coins, in one
	# centred HBox inside the CanvasLayer — the old version put the
	# icon as a world-space Sprite2D and the label in the CanvasLayer,
	# so they drifted apart across viewports and the icon overlapped
	# the text. One HBox keeps them glued together.
	var balance_row := HBoxContainer.new()
	balance_row.add_theme_constant_override("separation", 8)
	_lay(balance_row, Control.PRESET_CENTER_TOP, Vector2(-150, 72), Vector2(300, 50))
	balance_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ui.add_child(balance_row)
	if ResourceLoader.exists(COIN_TEXTURE):
		var coin_tex := load(COIN_TEXTURE) as Texture2D
		var icon := TextureRect.new()
		icon.texture = coin_tex
		icon.custom_minimum_size = Vector2(44, 44)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		balance_row.add_child(icon)
	_balance_label = _make_label("", 26, true)
	_balance_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	_balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	balance_row.add_child(_balance_label)

	# Single screen now: both sections are always visible (left panel +
	# right card list). The old tab buttons are gone.
	_vehicles_section = Control.new()
	_vehicles_section.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vehicles_section.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_vehicles_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_vehicles_section)
	_build_vehicles_section(_vehicles_section)

	_upgrades_section = Control.new()
	_upgrades_section.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrades_section.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_upgrades_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_upgrades_section)
	_build_upgrades_section(_upgrades_section)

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

# REDESIGN: the tabs are gone — one screen, both panels always
# visible. _set_section stays as a compatibility stub (the
# --screenshot-garage-upgrades hook still calls it): it only records
# the section and hides the 3D showcase (the body sprite is the
# thumbnail now), keeping the wide camera on the muted street backdrop.
func _set_section(section: String) -> void:
	_section = section
	if _showcase != null and is_instance_valid(_showcase):
		_showcase.visible = false
	if _camera != null:
		_camera.zoom = Vector2.ONE
		_camera.global_position = Vector2(140, -145)

# REDESIGN — left panel: the PREVIEWED vehicle (name + description +
# body-sprite thumbnail + speed/torque/stability bars) with the three
# upgrade rows under it and the green confirm button at the bottom.
# The old prev/next browsing is gone — the right-hand card list picks
# the preview now. Panel: x=24, y=130, 560x570 (full height; the back
# button moved to the top-left).
func _build_vehicles_section(parent: Control) -> void:
	var panel := PanelContainer.new()
	_lay(panel, Control.PRESET_TOP_LEFT, Vector2(24, 120), Vector2(520, 590))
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
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	margin.add_child(box)
	_veh_name = _make_label("", 32, true)
	_veh_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_veh_name)
	_veh_desc = _make_label("", 18, false)
	_veh_desc.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	_veh_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_veh_desc)
	# Body-sprite thumbnail of the previewed vehicle (the showcase is
	# hidden in the redesign; the sprite IS the preview).
	_veh_thumb = TextureRect.new()
	_veh_thumb.custom_minimum_size = Vector2(480, 56)
	_veh_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_veh_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.add_child(_veh_thumb)
	_veh_price = _make_label("", 22, true)
	_veh_price.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	_veh_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_veh_price)
	# Stat bars: speed / torque / stability (fractions computed in
	# _refresh_ui from the vehicle config; see _stat_frac). Each bar is
	# a single 20 px row: the caption is drawn OVER the bar (a child
	# of the bar, not a VBox row) — a separate caption label made the
	# rows ~34 px tall and the panel overflowed. The bar bg is a
	# fixed 360 px; the caption sits on its right end.
	for stat in ["speed", "torque", "stability"]:
		var bg := ColorRect.new()
		bg.custom_minimum_size = Vector2(360, 20)
		bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bg.color = Color(0.22, 0.22, 0.25)
		box.add_child(bg)
		var fill := ColorRect.new()
		fill.color = {"speed": Color(0.25, 0.75, 0.35), "torque": Color(0.95, 0.55, 0.10), "stability": Color(0.25, 0.55, 0.95)}[stat]
		_lay(fill, Control.PRESET_TOP_LEFT, Vector2(0, 0), Vector2(0, 20))
		bg.add_child(fill)
		_stat_fills[stat] = fill
		var cap := _make_label({"speed": "السرعة", "torque": "العزم", "stability": "الثبات"}[stat], 16, true)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cap.position = Vector2(0, -5)
		cap.size = Vector2(360, 30)
		bg.add_child(cap)
	# The three upgrade rows, compact (narrow + one buy line each).
	for track in Upgrades.TRACKS:
		box.add_child(_build_row(track, true))
	# Green confirm: selects/buys the previewed vehicle, then the menu.
	_veh_action_btn = Button.new()
	_veh_action_btn.focus_mode = Control.FOCUS_NONE
	_veh_action_btn.add_theme_font_override("font", _font(true))
	_veh_action_btn.add_theme_font_size_override("font_size", 28)
	_veh_action_btn.custom_minimum_size = Vector2(0, 52)
	_veh_action_btn.pressed.connect(_on_confirm_pressed)
	audio.bind_click(_veh_action_btn)
	box.add_child(_veh_action_btn)

# REDESIGN — confirm: buy/select the previewed vehicle (same rules as
# the old action button), then return to the menu. If the vehicle is
# locked and unaffordable the button is disabled, so this never runs
# in that state.
func _on_confirm_pressed() -> void:
	var vehicle_id: String = Vehicles.IDS[_veh_index]
	if save.selected_vehicle == vehicle_id:
		_on_back_pressed()
		return
	if Vehicles.TEST_UNLOCK_ALL:
		_select_vehicle(vehicle_id)
		_on_back_pressed()
		return
	if vehicle_id in save.owned_vehicles:
		_select_vehicle(vehicle_id)
		_on_back_pressed()
		return
	if _buy_vehicle(vehicle_id):
		_select_vehicle(vehicle_id)
		_on_back_pressed()

# REDESIGN — right panel: the «اختر المركبة» card list (the old
# upgrades tab is gone; the upgrade rows moved into the left panel).
# One card per PDF vehicle: body-sprite thumbnail + name + status /
# price. Tapping a card previews that vehicle in the left panel.
# Panel: x=608, y=130, 648x570. Nine cards × ~64 px scroll inside.
func _build_upgrades_section(parent: Control) -> void:
	var panel := PanelContainer.new()
	# REDESIGN: anchored TOP_RIGHT so the panel hugs the right edge on
	# any viewport (the old absolute TOP_LEFT x=608 overflowed a
	# 1152 px-wide window and clipped the cards).
	_lay(panel, Control.PRESET_TOP_RIGHT, Vector2(-604, 120), Vector2(580, 590))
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
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var header := _make_label("اختر المركبة", 28, true)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in Vehicles.IDS.size():
		var vid: String = Vehicles.IDS[i]
		var card := _build_vehicle_card(vid, i)
		list.add_child(card)
		_veh_cards[vid] = card

# One vehicle card: thumbnail + name + status/price. Tapping previews
# the vehicle (left panel) — buying/selecting happens on «تأكيد».
func _build_vehicle_card(vid: String, index: int) -> Button:
	var cfg = Vehicles.config_for(vid)
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 84)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(func() -> void: _preview_vehicle(index))
	audio.bind_click(card)
	# The button face is empty (text would sit under the children);
	# the card content is a row of child controls instead.
	card.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	card.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	card.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	card.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var name_l := _make_label(Vehicles.name_for(vid), 24, true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(name_l)
	var status_l := _make_label("", 18, false)
	status_l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(status_l)
	var thumb := TextureRect.new()
	thumb.texture = load(cfg.BODY_TEXTURE) as Texture2D
	thumb.custom_minimum_size = Vector2(130, 56)
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb)
	# Stash the styleable parts on the card for _refresh_ui.
	card.set_meta("bg", bg)
	card.set_meta("status", status_l)
	return card

# Preview a vehicle by index (card tap): rebuild the thumbnail + left
# panel. The 3D showcase stays hidden in the redesign.
func _preview_vehicle(index: int) -> void:
	_veh_index = clampi(index, 0, Vehicles.IDS.size() - 1)
	_rebuild_showcase()
	_refresh_ui()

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

func _build_row(track: String, compact: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	# REDESIGN: compact rows live in the 520 px left panel — ONE line
	# (name + pips + buy button), ~48 px tall, so all three tracks fit
	# under the stat bars (the old two-line row was ~96 px and the
	# third row fell off the screen). The level label and effect text
	# are dropped in compact mode (the pips show the level); the labels
	# are still created so _refresh_ui can set their text safely.
	panel.custom_minimum_size = Vector2(0, 0) if compact else Vector2(1100, 120)
	# Opaque dark panel so the street behind never bleeds through the text.
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14
	style.corner_radius_bottom_right = 14
	panel.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	panel.add_child(margin)

	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 5)
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pip_size := 18.0 if compact else 24.0
	for i in Upgrades.MAX_LEVEL:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(pip_size, pip_size)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.color = Color(0.25, 0.25, 0.25)
		pips.add_child(pip)
	var lv_l := _make_label("", 22, true)
	lv_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv_l.custom_minimum_size = Vector2(52, 30)
	lv_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var effect := _make_label("", 18 if compact else 20, false)
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var buy_btn := Button.new()
	buy_btn.focus_mode = Control.FOCUS_NONE
	buy_btn.add_theme_font_override("font", _font(true))
	buy_btn.add_theme_font_size_override("font_size", 18 if compact else 22)
	buy_btn.custom_minimum_size = Vector2(150, 40) if compact else Vector2(280, 52)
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

	if compact:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		margin.add_child(line)
		var name_l := _make_label(Upgrades.TRACK_NAMES[track], 22, true)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(name_l)
		line.add_child(pips)
		line.add_child(buy_btn)
	else:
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
		top.add_child(pips)
		top.add_child(lv_l)
		# Line 2: effect text + buy button on ONE line — a separate button row
		# would make each panel ~190 px tall and the third row would fall off
		# the 720 px screen (Arabic line metrics are ~1.9x point size).
		# Insufficient funds is shown as the disabled button's own text.
		var line2 := HBoxContainer.new()
		line2.add_theme_constant_override("separation", 12)
		box.add_child(line2)
		line2.add_child(effect)
		line2.add_child(buy_btn)

	_rows[track] = {"pips": pips, "level": lv_l, "effect": effect, "button": buy_btn}
	return panel

# REDESIGN — stat-bar fractions, normalised across the nine vehicles:
# speed from top speed (520..760 px/s), torque from engine torque
# (312k..711k), stability from chassis mass (heavier = more planted,
# 15.5..28). All clamp to 0..1.
static func _stat_frac(cfg, stat: String) -> float:
	match stat:
		"speed":
			return clampf(float(cfg.MAX_SPEED_PX) / 1100.0, 0.0, 1.0)
		"torque":
			# Build-31: launch force per mass (see garage_scene.gd).
			return clampf(float(cfg.ENGINE_TORQUE) * float(cfg.LAUNCH_MULT) \
				/ float(cfg.CHASSIS_MASS) / 60000.0, 0.0, 1.0)
		"stability":
			return clampf(float(cfg.CHASSIS_MASS) / 28.0, 0.0, 1.0)
	return 0.5

func _refresh_ui() -> void:
	_balance_label.text = "رصيدك: %d" % save.total_coins
	# REDESIGN — left panel for the PREVIEWED vehicle: name, description,
	# body-sprite thumbnail, price, and the three stat bars. Stat
	# fractions are normalised across the nine (see _stat_frac): speed
	# from top speed, torque from engine torque, stability from chassis
	# mass (heavier = more planted). Bars are 400 px wide, fixed.
	var vid: String = Vehicles.IDS[_veh_index]
	var cfg = Vehicles.config_for(vid)
	_veh_name.text = Vehicles.name_for(vid)
	_veh_desc.text = Vehicles.desc_for(vid)
	_veh_thumb.texture = load(cfg.BODY_TEXTURE) as Texture2D
	for stat in ["speed", "torque", "stability"]:
		var fill: ColorRect = _stat_fills[stat]
		fill.size = Vector2(clampf(_stat_frac(cfg, stat), 0.05, 1.0) * 360.0, 20)
	if vid in save.owned_vehicles:
		_veh_price.text = "مملوكة"
	else:
		_veh_price.text = "السعر: %d" % Vehicles.price_for(vid)
	# REDESIGN — the green confirm button: its label is the action it
	# will take (confirm / select+confirm / buy+confirm); disabled
	# only when the vehicle is locked and unaffordable.
	var confirm_style := StyleBoxFlat.new()
	confirm_style.bg_color = Color(0.10, 0.42, 0.22)
	confirm_style.corner_radius_top_left = 8
	confirm_style.corner_radius_top_right = 8
	confirm_style.corner_radius_bottom_left = 8
	confirm_style.corner_radius_bottom_right = 8
	confirm_style.border_color = Color(1, 1, 1, 0.35)
	confirm_style.set_border_width_all(2)
	for state in ["normal", "hover", "pressed"]:
		_veh_action_btn.add_theme_stylebox_override(state, confirm_style)
	var disabled_style := StyleBoxFlat.new()
	disabled_style.bg_color = Color(0.16, 0.16, 0.18)
	disabled_style.corner_radius_top_left = 8
	disabled_style.corner_radius_top_right = 8
	disabled_style.corner_radius_bottom_left = 8
	disabled_style.corner_radius_bottom_right = 8
	disabled_style.border_color = Color(1, 1, 1, 0.20)
	disabled_style.set_border_width_all(2)
	_veh_action_btn.add_theme_stylebox_override("disabled", disabled_style)
	_veh_action_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if save.selected_vehicle == vid:
		_veh_action_btn.text = "تأكيد"
		_veh_action_btn.disabled = false
	elif vid in save.owned_vehicles or Vehicles.TEST_UNLOCK_ALL:
		_veh_action_btn.text = "اختيار وتأكيد"
		_veh_action_btn.disabled = false
	else:
		var cost: int = Vehicles.price_for(vid)
		if save.total_coins >= cost:
			_veh_action_btn.text = "شراء وتأكيد: %d" % cost
			_veh_action_btn.disabled = false
		else:
			_veh_action_btn.text = "رصيد غير كافٍ"
			_veh_action_btn.disabled = true
	# REDESIGN — card list: highlight the previewed card (green tint)
	# and show each card's status (selected / owned / price).
	for card_vid in _veh_cards:
		var card: Button = _veh_cards[card_vid]
		var card_bg: PanelContainer = card.get_meta("bg")
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.10, 0.42, 0.22, 0.95) if card_vid == vid \
			else Color(0.08, 0.09, 0.12, 0.95)
		card_style.corner_radius_top_left = 8
		card_style.corner_radius_top_right = 8
		card_style.corner_radius_bottom_left = 8
		card_style.corner_radius_bottom_right = 8
		card_style.border_color = Color(1, 1, 1, 0.35) if card_vid == vid \
			else Color(1, 1, 1, 0.15)
		card_style.set_border_width_all(2)
		card_bg.add_theme_stylebox_override("panel", card_style)
		var status_l: Label = card.get_meta("status")
		if save.selected_vehicle == card_vid:
			status_l.text = "مختارة"
		elif card_vid in save.owned_vehicles:
			status_l.text = "مملوكة"
		else:
			status_l.text = "السعر: %d" % Vehicles.price_for(card_vid)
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
			track, level, sel_cfg.ENGINE_TORQUE, sel_cfg.FUEL_TANK_BASE)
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
	# REDESIGN (2026-12-06): the confirm button now reads «تأكيد» for the
	# selected vehicle and «اختيار وتأكيد» for the others while the
	# unlock is on — never a buy state. The old prev/next counter is
	# gone (card list replaces it), so there is no counter to check.
	# The button acts on the PREVIEWED vehicle, so step the preview
	# through all nine and read the button + name each time.
	_refresh_ui()
	for i in Vehicles.IDS.size():
		_veh_index = i
		_refresh_ui()
		var vid: String = Vehicles.IDS[i]
		var expect: String = "تأكيد" if vid == "hilux" else "اختيار وتأكيد"
		if _veh_action_btn.text != expect:
			ok = false
			print("[UNLOCK-TEST] FAIL: action button %s='%s' (expect '%s')" % [vid, _veh_action_btn.text, expect])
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
	# Same precondition as test-b/c: the select-of-unowned guard is
	# bypassed while TEST_UNLOCK_ALL is on, so this test only runs
	# with the flag off (flip it temporarily, restore true after).
	if Vehicles.TEST_UNLOCK_ALL:
		print("[VEHICLE-TEST] SKIP — flag is on; flip it to false to exercise the buy/select guards")
		get_tree().quit()
		return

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
