# Win / lose result screen. Instantiate once in the HUD and call
# show_result(). Signals: retry, garage, menu.
class_name MResultOverlay
extends Control

signal retry
signal garage
signal menu

var _card: PanelContainer
var _box: VBoxContainer

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = MUI.make_theme()
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.1, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_card = MUI.card(MUI.NAVY_L, 28)
	_card.custom_minimum_size = Vector2(560, 0)
	center.add_child(_card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	_card.add_child(_box)

# data: distance_m, coins, best_m, total_coins, is_new_best, flips (optional),
#       reason (lose), fuel_left 0..1 (win; used for stars)
func show_result(win: bool, data: Dictionary) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var title := MUI.label("فزت بالمشوار!" if win else "انتهى المشوار", 36,
		MUI.GREEN_TXT if win else MUI.RED_TXT, 10)
	_box.add_child(title)
	if not win and str(data.get("reason", "")) != "":
		_box.add_child(MUI.label(str(data["reason"]), 22, MUI.WHITE, 4))
	if win:
		var coins: int = int(data.get("coins", 0))
		var st := 1 + (1 if coins >= 45 else 0) + (1 if float(data.get("fuel_left", 0.0)) > 0.3 else 0)
		_box.add_child(MUI.stars(st, 3, 40))
	_box.add_child(_row("المسافة", "%d م" % int(data.get("distance_m", 0.0))))
	_box.add_child(_row("العملات", "%d" % int(data.get("coins", 0))))
	if data.has("flips"):
		_box.add_child(_row("الدورات الهوائية", str(int(data["flips"]))))
		_box.add_child(_row("أفضل مسافة", "%d م" % int(data.get("best_m", 0.0))))
		if data.has("total_coins"):
			_box.add_child(_row("مجموع العملات", str(int(data["total_coins"]))))
		if bool(data.get("is_new_best", false)):
			_box.add_child(MUI.label("رقم قياسي جديد!", 26, MUI.GOLD, 6))
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	var again := MUI.button("إعادة", "green", 26, Vector2(150, 62))
	again.pressed.connect(func() -> void: retry.emit())
	btns.add_child(again)
	var gar := MUI.button("الكراج", "orange", 26, Vector2(150, 62))
	gar.pressed.connect(func() -> void: garage.emit())
	btns.add_child(gar)
	var mn := MUI.button("القائمة", "dark", 22, Vector2(130, 62))
	mn.pressed.connect(func() -> void: menu.emit())
	btns.add_child(mn)
	_box.add_child(btns)
	visible = true

func hide_result() -> void:
	visible = false

func _row(k: String, v: String) -> Control:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.09, 0.14, 0.55)
	s.set_corner_radius_all(12)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	var a := MUI.label(k, 18, MUI.WHITE, 3)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(MUI.label(v, 20, MUI.GOLD, 4))
	p.add_child(h)
	return p
