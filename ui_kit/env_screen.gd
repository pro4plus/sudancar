# Environment picker: one card per environment (+ a "coming soon" card).
class_name MEnvScreen
extends Control

signal selected(env_id: String)
signal closed

const LOOK := {
	"khartoum": [Color("74b9d6"), Color("f3d9a6"), Color("2a292c")],
	"omdurman": [Color("d9663f"), Color("f5b86a"), Color("8a5a30")],
	"nile": [Color("68b9dc"), Color("4c9e91"), Color("347c9b")],
	"desert": [Color("f4b66d"), Color("f6d79a"), Color("bd884c")],
}

var _current := Environments.KHARTOUM
var _coins := 0
var _best := 0.0
var _records: Dictionary = {}
var _row: GridContainer
var _coins_pill: PanelContainer

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = MUI.make_theme()
	add_child(MUI.gradient_bg(Color("55b5df"), Color("b5dba4")))
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 28
	root.offset_right = -28
	root.offset_top = 20
	root.offset_bottom = -24
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	var back := MUI.button("رجوع", "red", 24, Vector2(140, 56))
	back.pressed.connect(func() -> void: closed.emit())
	top.add_child(back)
	var title := MUI.label("اختيار البيئة", 40, MUI.GOLD, 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_coins_pill = MUI.pill("")
	top.add_child(_coins_pill)
	root.add_child(top)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_row = GridContainer.new()
	_row.columns = 4
	_row.add_theme_constant_override("h_separation", 12)
	center.add_child(_row)
	root.add_child(center)

func refresh(current_env: String, coins: int, best_m: float, records: Dictionary = {}) -> void:
	_current = current_env
	_coins = coins
	_best = best_m
	_records = records
	(_coins_pill.get_meta("label") as Label).text = "العملات: %d" % _coins
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	for id in Environments.IDS:
		_row.add_child(_make_card(id))


func _make_card(id: String) -> Control:
	var look: Array = LOOK.get(id, LOOK["khartoum"])
	var card := MUI.card(MUI.NAVY, 24)
	card.custom_minimum_size = Vector2(280, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var pv := Control.new()
	pv.custom_minimum_size = Vector2(244, 140)
	pv.clip_contents = true
	pv.add_child(MUI.gradient_bg(look[0], look[1]))
	var road := ColorRect.new()
	road.color = look[2]
	road.anchor_top = 0.72
	road.anchor_right = 1.0
	road.anchor_bottom = 1.0
	pv.add_child(road)
	pv.add_child(MUI.dune(look[2].lightened(0.28), -0.15, 0.65, 0.55))
	pv.add_child(MUI.dune(look[2], 0.45, 1.15, 0.68))
	v.add_child(pv)
	v.add_child(MUI.label(Environments.name_for(id), 21, MUI.WHITE, 6))
	v.add_child(MUI.label("أفضل مسافة: %d م" % int(_records.get(id, 0.0)), 18, MUI.WHITE, 2))
	var is_cur: bool = id == _current
	var b := MUI.button("مختارة" if is_cur else "اختيار", "green" if not is_cur else "dark", 24, Vector2(200, 56))
	b.disabled = is_cur
	b.pressed.connect(func() -> void: selected.emit(id))
	v.add_child(b)
	if is_cur:
		var sb: StyleBoxFlat = card.get_theme_stylebox("panel").duplicate()
		sb.border_color = MUI.GREEN_TXT
		card.add_theme_stylebox_override("panel", sb)
	return card

func _make_locked() -> Control:
	var card := MUI.card(Color("1d2c3d"), 24)
	card.custom_minimum_size = Vector2(280, 0)
	card.modulate = Color(1, 1, 1, 0.75)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var pv := ColorRect.new()
	pv.color = Color("0f1b29")
	pv.custom_minimum_size = Vector2(244, 140)
	var lk := MUI.label("مغلق", 40, MUI.WHITE, 4)
	lk.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv.add_child(lk)
	v.add_child(pv)
	v.add_child(MUI.label("قريبًا", 26, Color(1, 1, 1, 0.7), 4))
	var b := MUI.button("مغلقة", "dark", 24, Vector2(200, 56))
	b.disabled = true
	v.add_child(b)
	return card
