# Drop-in replacement for scripts/garage.gd (scene root is a Node2D).
# Vehicle carousel with real sprites, stat bars, three upgrade tracks
# (engine / fuel / tires, shared by all vehicles like the save file), a
# thumbnail strip and a Buy / Select button.
extends Node2D

var save: SaveManager
var _layer: CanvasLayer
var _ui: Control
var _idx := 0
var _coins_pill: PanelContainer
var _car_box: CenterContainer
var _name_lbl: Label
var _price_lbl: Label
var _stats: VBoxContainer
var _ups: VBoxContainer
var _action: Button
var _strip: HBoxContainer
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
	_idx = maxi(0, Vehicles.IDS.find(save.selected_vehicle))
	# Test hook: `-- --test-vehicle=<id>` opens the garage on that vehicle.
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--test-vehicle="):
			_idx = maxi(0, Vehicles.IDS.find(arg.trim_prefix("--test-vehicle=")))
	_layer = CanvasLayer.new()
	add_child(_layer)
	_build()
	_redraw()
	_refresh_audio_controls()
	# Test hook (same convention as the menu): run with
	# `-- --screenshot-garage` to save /tmp/mishwar-garage.png and quit.
	if "--screenshot-garage" in OS.get_cmdline_user_args() \
		or "--screenshot-garage" in OS.get_cmdline_args():
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			var img := get_viewport().get_texture().get_image()
			img.save_png("/tmp/mishwar-garage.png")
			print("[GARAGE-RECTS] vp=%s" % str(get_viewport().get_visible_rect().size))
			for c in _ui.get_children():
				print("[GARAGE-RECTS] %s rect=%s" % [c.name, str(c.get_global_rect())])
				for c2 in c.get_children():
					print("[GARAGE-RECTS]   %s rect=%s min=%s" % [c2.name, str(c2.get_global_rect()), str(c2.get_combined_minimum_size())])
					for c3 in c2.get_children():
						print("[GARAGE-RECTS]     %s rect=%s min=%s" % [c3.name, str(c3.get_global_rect()), str(c3.get_combined_minimum_size())])
			get_tree().quit())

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

func _owned(id: String) -> bool:
	return Vehicles.TEST_UNLOCK_ALL or id in save.owned_vehicles

func _build() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_ui.theme = MUI.make_theme()
	_layer.add_child(_ui)
	_ui.add_child(MUI.gradient_bg(Color("1b3b5f"), Color("0b1623")))
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 28
	root.offset_right = -28
	root.offset_top = 14
	root.offset_bottom = -14
	root.add_theme_constant_override("separation", 12)
	_ui.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	var back := MUI.button("رجوع", "red", 24, Vector2(140, 56))
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn"))
	top.add_child(back)
	var title := MUI.label("الكراج", 32, MUI.GOLD, 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_coins_pill = MUI.pill("")
	top.add_child(_coins_pill)
	_mute_btn = MUI.button("الصوت: يعمل", "dark", 16, Vector2(160, 52))
	_mute_btn.pressed.connect(_on_mute_pressed)
	top.add_child(_mute_btn)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0
	_volume_slider.max_value = 100
	_volume_slider.step = 5
	_volume_slider.custom_minimum_size = Vector2(130, 36)
	_volume_slider.value_changed.connect(func(value: float) -> void: audio.set_volume(value / 100.0))
	top.add_child(_volume_slider)
	root.add_child(top)

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 22)
	root.add_child(mid)

	# left: vehicle + arrows
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 6)
	mid.add_child(left)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 12)
	var prev := MUI.button("", "blue", 40, Vector2(64, 64))
	prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev.add_child(_arrow("left"))
	prev.pressed.connect(func() -> void: _step(-1))
	nav.add_child(prev)
	_car_box = CenterContainer.new()
	_car_box.custom_minimum_size = Vector2(380, 240)
	nav.add_child(_car_box)
	var nxt := MUI.button("", "blue", 40, Vector2(64, 64))
	nxt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nxt.add_child(_arrow("right"))
	nxt.pressed.connect(func() -> void: _step(1))
	nav.add_child(nxt)
	left.add_child(nav)
	_name_lbl = MUI.label("", 36, MUI.GOLD, 8)
	left.add_child(_name_lbl)
	_price_lbl = MUI.label("", 22, MUI.WHITE, 5)
	left.add_child(_price_lbl)

	# right: stats + upgrades
	var panel := MUI.card(Color("14283d"), 22)
	panel.custom_minimum_size = Vector2(430, 0)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	panel.add_child(rv)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 6)
	rv.add_child(_stats)
	var sep := HSeparator.new()
	rv.add_child(sep)
	_ups = VBoxContainer.new()
	_ups.add_theme_constant_override("separation", 8)
	rv.add_child(_ups)
	mid.add_child(panel)

	_action = MUI.button("", "green", 24, Vector2(280, 62))
	_action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(_action)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 84)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 10)
	scroll.add_child(_strip)
	root.add_child(scroll)

func _arrow(kind: String) -> Control:
	var a := MShape.new(kind, MUI.WHITE, 30.0)
	a.set_anchors_preset(Control.PRESET_CENTER)
	a.offset_left = -15
	a.offset_right = 15
	a.offset_top = -19
	a.offset_bottom = 11
	return a

func _step(d: int) -> void:
	_idx = (_idx + d + Vehicles.IDS.size()) % Vehicles.IDS.size()
	_redraw()

func _norm(v: float, hi: float) -> float:
	return clampf(v / hi, 0.0, 1.0)

func _redraw() -> void:
	var id: String = Vehicles.IDS[_idx]
	var cfg = Vehicles.config_for(id)
	var owned := _owned(id)
	(_coins_pill.get_meta("label") as Label).text = "العملات: %d" % save.total_coins
	for c in _car_box.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	_car_box.add_child(MUI.vehicle_display(id, 350.0))
	_name_lbl.text = Vehicles.name_for(id)
	_price_lbl.text = Vehicles.desc_for(id) if owned else "السعر: %d عملة" % Vehicles.price_for(id)

	for c in _stats.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	# Build-31: bars tell the size story — speed from top speed
	# (renormalised /1100 so the fast cars no longer all saturate),
	# power from launch force per mass (torque x LAUNCH_MULT / mass:
	# small cars jump, the lorry is lazy), stability from mass.
	for row in [["السرعة", _norm(cfg.MAX_SPEED_PX, 1100.0)], ["القوة", _norm(cfg.ENGINE_TORQUE * cfg.LAUNCH_MULT / cfg.CHASSIS_MASS, 60000.0)], ["الثبات", _norm(cfg.CHASSIS_MASS, 28.0)]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var l := MUI.label(row[0], 20, MUI.WHITE, 4)
		l.custom_minimum_size = Vector2(90, 0)
		h.add_child(l)
		h.add_child(MUI.stat_bar(row[1]))
		_stats.add_child(h)

	for c in _ups.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for track in Upgrades.TRACKS:
		_ups.add_child(_upgrade_row(track))

	_action.disabled = false
	if owned:
		var is_sel: bool = save.selected_vehicle == id
		_action.text = "مختارة" if is_sel else "اختيار"
		_action.disabled = is_sel
		for sig in _action.pressed.get_connections():
			_action.pressed.disconnect(sig["callable"])
		_action.pressed.connect(func() -> void: _select(id))
	else:
		var price := Vehicles.price_for(id)
		_action.text = "شراء  %d" % price
		_action.disabled = save.total_coins < price
		for sig in _action.pressed.get_connections():
			_action.pressed.disconnect(sig["callable"])
		_action.pressed.connect(func() -> void: _buy(id, price))

	for c in _strip.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for i in Vehicles.IDS.size():
		var vid: String = Vehicles.IDS[i]
		var b := MUI.button("", "blue" if i == _idx else "dark", 18, Vector2(112, 72))
		b.pressed.connect(func() -> void:
			_idx = i
			_redraw())
		var thumb := MUI.vehicle_display(vid, 96.0)
		thumb.position = Vector2(12, 18)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(thumb)
		if not _owned(vid):
			var lk := MUI.label("مغلق", 14, MUI.WHITE, 3)
			lk.position = Vector2(60, 2)
			b.add_child(lk)
		_strip.add_child(b)
	_bind_clicks(_ui)

func _level(track: String) -> int:
	match track:
		"engine":
			return save.engine_level
		"fuel":
			return save.fuel_level
		_:
			return save.tires_level

func _set_level(track: String, v: int) -> void:
	match track:
		"engine":
			save.engine_level = v
		"fuel":
			save.fuel_level = v
		_:
			save.tires_level = v

func _upgrade_row(track: String) -> Control:
	var lv := _level(track)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var name_l := MUI.label(Upgrades.TRACK_NAMES[track], 22, MUI.WHITE, 4)
	name_l.custom_minimum_size = Vector2(130, 0)
	h.add_child(name_l)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	for i in Upgrades.MAX_LEVEL:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(22, 14)
		r.color = Color("43c32b") if i < lv else MUI.INK
		pips.add_child(r)
	h.add_child(pips)
	var cost := Upgrades.cost_for(track, lv)
	if cost < 0:
		h.add_child(MUI.label("أقصى", 20, MUI.GOLD, 4))
	else:
		var b := MUI.button("%d" % cost, "orange", 18, Vector2(96, 38))
		b.disabled = save.total_coins < cost
		for kind in ["normal", "hover", "pressed", "disabled"]:
			var c: Color = MUI.KINDS["orange"][0] if kind == "normal" else MUI.KINDS["orange"][1] if kind == "hover" else MUI.KINDS["orange"][2] if kind == "pressed" else Color("6b7480")
			b.add_theme_stylebox_override(kind, MUI.box_slim(c))
		b.pressed.connect(func() -> void: _upgrade(track, cost))
		h.add_child(b)
	return h

func _upgrade(track: String, cost: int) -> void:
	if save.total_coins < cost:
		return
	save.total_coins -= cost
	_set_level(track, _level(track) + 1)
	save.save_to_disk()
	_redraw()

func _select(id: String) -> void:
	save.selected_vehicle = id
	save.save_to_disk()
	_redraw()

func _buy(id: String, price: int) -> void:
	if save.total_coins < price:
		return
	save.total_coins -= price
	if id not in save.owned_vehicles:
		save.owned_vehicles.append(id)
	save.selected_vehicle = id
	save.save_to_disk()
	_redraw()
