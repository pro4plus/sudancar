# Stage 2 Khartoum environment (environments/khartoum/khartoum_env.gd)
#
# Code-drawn 2D side-view environment built from the REAL Khartoum reference
# photos in ~/workspace/kab-al-zogha/references/ (street_1 Al-Amarat St 15 and
# street_5 downtown, plus REFERENCES.md palettes). Nothing is copied from
# kab-al-zogha — that is a 3D runner; this is a new 2D environment drawn from
# the same photo references, in the same clean detailed style as the Hilux.
#
# Ground truth from the photos: brown concrete towers with balconies, AC
# units and satellite dishes; flat roofs crowded with BLUE plastic water
# tanks (#1E7FD1) — the signature of the skyline; brick houses with red
# tile roofs and arched windows; neem trees and palms; wooden electric
# poles with tangled wires; dusty worn asphalt; small shops with big
# GENERIC Arabic signs (engine-rendered text, never baked into images,
# never real brands); tea-lady cart with light-blue thermoses; dark-blue
# street signs with white text.
#
# Layers (parallax): sky / distant skyline / midground street frontage /
# foreground tufts. The gameplay road is built by TerrainGenerator.
# The midground baseline sits at a FIXED screen height (motion_scale.y = 0):
# with vertical parallax the buildings floated into the sky (Stage 1).
#
# WIRE FIX (Stage 1 bug): the old wires ran at baseline-144 (screen ~336),
# only ~35 px above the truck roof, so they crossed the truck. Poles are
# now 280 px tall and the wires run at baseline-272..-258 (screen ~208-222),
# ~150 px above the truck roof at all times. Wires live only in the
# midground layer, behind the road, never in the gameplay lane.
class_name KhartoumEnv
extends Node2D

const BASELINE := 480.0 # fixed screen height of the street frontage
const TILE := 14400.0 # midground mirror width (px) — Stage 3: two 2400 halves (A/B variants), so the same shop never recurs within ~160 m of driving
const FONT_BOLD_PATH := "res://assets/fonts/NotoSansArabic-Bold.ttf"

# Palette from REFERENCES.md street_1 (real Khartoum photos).
const SKY_TOP := Color(0.29, 0.56, 0.76)
const SKY_MID := Color(0.55, 0.72, 0.84)
const SKY_HORIZON := Color(0.82, 0.87, 0.88)
const SUN_CORE := Color(1.0, 0.95, 0.70)
const SUN_GLOW := Color(1.0, 0.88, 0.50)
const HILL_COLOR := Color(0.68, 0.60, 0.52)
const FAR_COLORS := [Color(0.58, 0.47, 0.44), Color(0.50, 0.42, 0.40), Color(0.62, 0.55, 0.48)]
const HAZE_COLOR := Color(0.82, 0.83, 0.80, 0.35)
const BRICK := Color(0.66, 0.36, 0.22)
const CREAM := Color(0.93, 0.90, 0.84)
const BEIGE := Color(0.79, 0.70, 0.55)
const BROWN_BLOCK := Color(0.54, 0.42, 0.31)
const GREY_BLUE := Color(0.48, 0.54, 0.58)
const TILE_ROOF := Color(0.71, 0.33, 0.18)
const TANK_BLUE := Color(0.12, 0.50, 0.82)
const TANK_BLUE_DARK := Color(0.08, 0.38, 0.66)
const NEEM_DARK := Color(0.24, 0.42, 0.20)
const NEEM := Color(0.31, 0.48, 0.23)
const NEEM_LIGHT := Color(0.37, 0.54, 0.26)
const PALM_GREEN := Color(0.35, 0.48, 0.24)
const TRUNK := Color(0.40, 0.30, 0.20)
const POLE_WOOD := Color(0.54, 0.43, 0.29)
const WIRE_COLOR := Color(0.12, 0.12, 0.12)
const WINDOW_DARK := Color(0.16, 0.20, 0.25)
const WINDOW_LIGHT := Color(0.75, 0.82, 0.85)
const DOOR_GREEN := Color(0.12, 0.48, 0.32)
const DOOR_MAROON := Color(0.45, 0.16, 0.16)
const SIGN_BLUE := Color(0.12, 0.23, 0.43)
const SIGN_RED := Color(0.75, 0.22, 0.17)
const SIGN_GREEN := Color(0.12, 0.55, 0.30)
const SIGN_ORANGE := Color(0.85, 0.45, 0.10)
const SIGN_NAVY := Color(0.16, 0.22, 0.38)
const TEA_GREEN := Color(0.18, 0.55, 0.34)
const THERMOS_BLUE := Color(0.50, 0.77, 0.91)
const KIOSK_RED := Color(0.64, 0.20, 0.15)
const SHADOW := Color(0.0, 0.0, 0.0, 0.22)
# Stage 6 (void fix): far-ground fill — the same brown as the terrain
# dirt (TerrainGenerator.DIRT_COLOR). Drawn from the street baseline down
# past the bottom of the screen (see _build_mid).
const FAR_GROUND := Color(0.42, 0.32, 0.22)

# Stage 3: 12 shop types (4 from Stage 2 + 8 new). Each appears at most
# twice per 4800 px tile, 2400 mid-px apart = ~160 m of driving.
const SHOP_SIGNS := ["بقالة", "صيدلية", "ورشة", "مطعم فول", "مخبز",
	"خضار وفاكهة", "عصير", "حلاق", "مكتبة", "جزارة", "سوبر ماركت", "بنشر"]
const STREET_SIGNS := ["شارع 15", "شارع محمد نجيب"]

var _font_bold: Font

func _ready() -> void:
	_font_bold = load(FONT_BOLD_PATH)
	var bg := ParallaxBackground.new()
	add_child(bg)
	_build_sky(bg)
	_build_far(bg)
	_build_mid(bg)
	_build_foreground(bg)

# --- deterministic variation -------------------------------------------------

func _hash(n: int) -> float:
	var v: float = sin(float(n) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

# --- drawing helpers ----------------------------------------------------------

func _circle_points(radius: float, count: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(count):
		var a: float = TAU * float(i) / float(count)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts

func _rect(parent: Node, pos: Vector2, size: Vector2, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([
		pos, pos + Vector2(size.x, 0), pos + size, pos + Vector2(0, size.y)])
	p.color = color
	parent.add_child(p)
	return p

func _poly(parent: Node, points: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	parent.add_child(p)
	return p

func _disc(parent: Node, pos: Vector2, radius: float, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = _circle_points(radius)
	p.position = pos
	p.color = color
	parent.add_child(p)
	return p

func _line(parent: Node, points: PackedVector2Array, width: float, color: Color) -> Line2D:
	var l := Line2D.new()
	l.points = points
	l.width = width
	l.default_color = color
	parent.add_child(l)
	return l

func _sign_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font_bold)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

# Sun is top-right, so every shadow falls to the LEFT. One direction, always.
func _ground_shadow(parent: Node, pos: Vector2, width: float) -> void:
	var s := Polygon2D.new()
	s.polygon = PackedVector2Array([
		Vector2(-width, 0), Vector2(0, -width * 0.18),
		Vector2(width, 0), Vector2(0, width * 0.18)])
	s.position = pos + Vector2(-width * 0.35, 0)
	s.color = SHADOW
	parent.add_child(s)

# --- layer 1: sky -------------------------------------------------------------

func _build_sky(bg: ParallaxBackground) -> void:
	var sky := ParallaxLayer.new()
	sky.motion_scale = Vector2.ZERO
	bg.add_child(sky)
	_rect(sky, Vector2(-4000, -4000), Vector2(12000, 4220), SKY_TOP)
	_rect(sky, Vector2(-4000, 220), Vector2(12000, 150), SKY_MID)
	_rect(sky, Vector2(-4000, 370), Vector2(12000, 4000), SKY_HORIZON)
	_disc(sky, Vector2(1050, 110), 62, SUN_GLOW)
	_disc(sky, Vector2(1050, 110), 42, SUN_CORE)

	var clouds := ParallaxLayer.new()
	clouds.motion_scale = Vector2(0.08, 0.0)
	clouds.motion_mirroring = Vector2(1600, 0)
	bg.add_child(clouds)
	for i in range(6):
		var cx: float = 120.0 + float(i) * 270.0 + _hash(i) * 80.0
		var cy: float = 60.0 + float((i * 53) % 100)
		_disc(clouds, Vector2(cx, cy), 40, Color(1, 1, 1, 0.9))
		_disc(clouds, Vector2(cx + 44, cy + 8), 28, Color(1, 1, 1, 0.9))
		_disc(clouds, Vector2(cx - 44, cy + 10), 26, Color(1, 1, 1, 0.9))

# --- layer 2: distant skyline -------------------------------------------------

func _build_far(bg: ParallaxBackground) -> void:
	var far := ParallaxLayer.new()
	far.motion_scale = Vector2(0.22, 0.0)
	far.motion_mirroring = Vector2(2400, 0)
	bg.add_child(far)
	var content := Node2D.new()
	content.position = Vector2(0, BASELINE)
	far.add_child(content)

	_poly(content, PackedVector2Array([
		Vector2(0, 0), Vector2(0, -50), Vector2(300, -95), Vector2(650, -55),
		Vector2(1000, -110), Vector2(1400, -60), Vector2(1800, -100),
		Vector2(2100, -55), Vector2(2400, -80), Vector2(2400, 0)]), HILL_COLOR)
	for i in range(12):
		var bx: float = float(i) * 200.0 + float((i * 29) % 40)
		var bw: float = 150.0 + float((i * 37) % 40)
		var bh: float = 60.0 + float((i * 53) % 130)
		_rect(content, Vector2(bx, -bh), Vector2(bw, bh), FAR_COLORS[i % 3])
		# Window grid: dusty, faint.
		var rows: int = int(bh / 34.0)
		for r in range(rows):
			for c in range(int(bw / 34.0)):
				_rect(content, Vector2(bx + 10 + c * 34, -bh + 12 + r * 34),
					Vector2(16, 20), Color(0.35, 0.30, 0.28, 0.7))
	# Two taller towers with antennae.
	for tx in [520.0, 1750.0]:
		_rect(content, Vector2(tx, -260), Vector2(90, 260), Color(0.55, 0.48, 0.46))
		_line(content, PackedVector2Array([Vector2(tx + 45, -260), Vector2(tx + 45, -300)]),
			4.0, Color(0.45, 0.4, 0.38))
	# White mosque minaret (visible in the real skyline, photo 09).
	_rect(content, Vector2(1150, -210), Vector2(18, 210), Color(0.88, 0.88, 0.84))
	_disc(content, Vector2(1159, -212), 16, Color(0.88, 0.88, 0.84))
	_poly(content, PackedVector2Array([
		Vector2(1151, -226), Vector2(1167, -226), Vector2(1159, -252)]),
		Color(0.75, 0.78, 0.72))
	# Dust haze over the lower skyline.
	_rect(content, Vector2(0, -40), Vector2(2400, 40), HAZE_COLOR)

# Shift x clear of every sign zone (with pad), jumping just past a zone
# it falls inside. Used so no tree, pole or sign post ever crosses text.
func _shift_clear(x: float, zones: Array, pad: float) -> float:
	var v: float = x
	for _attempt in range(4):
		var inside := false
		for z in zones:
			if v > z.x - pad and v < z.y + pad:
				v = z.y + pad + 8.0
				inside = true
				break
		if not inside:
			return v
		if v > TILE - 60.0:
			v = 40.0
	return v

# --- layer 3: midground street frontage ---------------------------------------

func _build_mid(bg: ParallaxBackground) -> void:
	var mid := ParallaxLayer.new()
	mid.motion_scale = Vector2(0.5, 0.0)
	mid.motion_mirroring = Vector2(TILE, 0)
	bg.add_child(mid)
	var content := Node2D.new()
	content.position = Vector2(0, BASELINE)
	mid.add_child(content)

	# Sign zones: x-ranges where a sign board/label sits. Trees, poles and
	# street-sign posts are shifted clear of them, so no trunk, pole or
	# post ever crosses sign text (first screenshots: a street-sign post
	# cut through "ورشة", a palm trunk through "بقالة").
	var sign_zones: Array = []

	# Stage 6 (VOID FIX): far-ground fill, drawn FIRST so every building,
	# tree, pole and sign sits on top of it. The midground baseline is a
	# FIXED screen height (480) and the layer draws nothing below it,
	# while the terrain dirt only fills BELOW the road surface — so
	# whenever the road descends below screen y=480 (a hill crest, as in
	# the user's 887 m screenshot), a pale-blue wedge opened between the
	# buildings' feet and the road: sky/clear colour where ground should
	# be. This band (baseline -> past the screen bottom, same brown as
	# the terrain dirt, in the 0.5x layer so it moves with the street
	# frontage) fills exactly that wedge. It lives in the parallax
	# background (layer -100, BEHIND the terrain), so the terrain dirt
	# still covers it wherever the road is higher — the two meet at the
	# road line in the same colour and the seam is invisible.
	_rect(content, Vector2(0, 0), Vector2(TILE, 4000), FAR_GROUND)

	# Buildings: one per 200 px slot, type by hash. Shops are the ground
	# floor of a 2-storey building, as on real St 15.
	# Stage 3: 24 slots over the 4800 px tile (two 2400 halves with
	# different hashes, so the pattern only repeats every ~320 m).
	for i in range(72):
		var h: float = _hash(i + 11)
		var x: float = float(i) * 200.0 + _hash(i + 101) * 30.0
		if h < 0.16:
			_house(content, x, 0, 150.0 + _hash(i + 201) * 20.0, 95.0, BRICK, true)
			if int(i) % 2 == 0:
				_tea_stall(content, x + 30.0)
				sign_zones.append(Vector2(x + 24.0, x + 134.0))
			else:
				_kiosk(content, x + 40.0)
				sign_zones.append(Vector2(x + 44.0, x + 110.0))
		elif h < 0.46:
			_shop(content, x, i)
			sign_zones.append(Vector2(x + 8.0, x + 177.0))
		elif h < 0.70:
			_house(content, x, 0, 165.0, 170.0, CREAM, false)
		elif h < 0.88:
			_house(content, x, 0, 180.0, 95.0, BRICK, _hash(i + 301) < 0.5)
		else:
			_block(content, x, 250.0)

	# Street-sign positions first (their posts must clear shop signs).
	var street_xs: Array[float] = []
	for i in range(4):
		var sx: float = _shift_clear(520.0 + float(i) * 1200.0, sign_zones, 12.0)
		street_xs.append(sx)
		sign_zones.append(Vector2(sx - 70.0, sx + 70.0))

	# Electric poles + wires (WIRE FIX: poles 280 tall, wires at -272..-258,
	# ~150 px above the truck roof — never crossing the gameplay lane).
	# Poles also shift clear of sign zones.
	var pole_xs: Array[float] = []
	for i in range(8):
		var px: float = _shift_clear(float(i) * 600.0 + 180.0, sign_zones, 12.0)
		pole_xs.append(px)
		_pole(content, px)
	for i in range(8):
		var a: float = pole_xs[i]
		var b: float = pole_xs[(i + 1) % 8] + (TILE if i == 7 else 0.0)
		for side in [-38.0, 38.0]:
			var mid_x: float = (a + b) * 0.5
			_line(content, PackedVector2Array([
				Vector2(a + side, -272), Vector2(mid_x + side, -258),
				Vector2(b + side, -272)]), 2.0, WIRE_COLOR)

	# Neem trees and palms between the buildings, shifted clear of signs.
	# Pad 90: a neem canopy reaches ~85 px from its trunk, so a smaller
	# pad still let a canopy edge cover sign text (seen in screenshots).
	for i in range(16):
		var tx: float = float(i) * 300.0 + 40.0 + _hash(i + 401) * 40.0
		tx = _shift_clear(tx, sign_zones, 90.0)
		if _hash(i + 501) < 0.7:
			_neem(content, tx, 0.85 + _hash(i + 601) * 0.35)
		else:
			_palm(content, tx, 0.9 + _hash(i + 601) * 0.3)

	# Street signs: dark blue boards, white engine-rendered Arabic text.
	# Drawn last so their boards sit on top of anything behind them.
	for i in range(4):
		_street_sign(content, street_xs[i], STREET_SIGNS[i % 2])

func _house(parent: Node, x: float, _y: float, w: float, h: float, wall: Color, tile_roof: bool) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	# Sun from the top-right: left edge shaded.
	_rect(g, Vector2(0, -h), Vector2(w, h), wall)
	_rect(g, Vector2(0, -h), Vector2(9, h), Color(0, 0, 0, 0.14))
	# Flat-roof parapet, or a red tile roof.
	if tile_roof:
		_poly(g, PackedVector2Array([
			Vector2(-6, -h), Vector2(w + 6, -h),
			Vector2(w - 14, -h - 26), Vector2(14, -h - 26)]), TILE_ROOF)
	else:
		_rect(g, Vector2(-4, -h - 8), Vector2(w + 8, 8), wall.darkened(0.25))
	# Blue plastic water tank(s) on the roof — the signature of Khartoum roofs.
	var tanks: int = 1 if _hash(int(x)) < 0.75 else 2
	for t in range(tanks):
		_water_tank(g, Vector2(18.0 + float(t) * 48.0, -h - 8.0))
	# Windows: dark glass with a light top strip; arched on brick houses.
	var rows: int = 1 if h < 120.0 else 2
	for r in range(rows):
		for c in range(2):
			var wx: float = 20.0 + float(c) * (w - 58.0)
			var wy: float = -h + 26.0 + float(r) * 62.0
			_rect(g, Vector2(wx, wy), Vector2(34, 38), WINDOW_DARK)
			_rect(g, Vector2(wx, wy), Vector2(34, 7), WINDOW_LIGHT)
			if wall == BRICK:
				_disc(g, Vector2(wx + 17, wy), 17, WINDOW_DARK)
	# Coloured iron door.
	_rect(g, Vector2(w * 0.5 - 14, -42), Vector2(28, 42),
		DOOR_GREEN if _hash(int(x) + 7) < 0.5 else DOOR_MAROON)
	# AC unit + satellite dish on some houses.
	if _hash(int(x) + 13) < 0.6:
		_rect(g, Vector2(w - 34, -h + 60), Vector2(20, 14), Color(0.75, 0.75, 0.72))
		_disc(g, Vector2(w - 24, -h + 67), 5, Color(0.45, 0.45, 0.45))
	if _hash(int(x) + 23) < 0.5:
		_line(g, PackedVector2Array([Vector2(14, -h - 8), Vector2(14, -h - 26)]),
			3.0, Color(0.4, 0.4, 0.4))
		_disc(g, Vector2(14, -h - 28), 9, Color(0.85, 0.85, 0.82))

func _block(parent: Node, x: float, h: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	var w := 185.0
	_rect(g, Vector2(0, -h), Vector2(w, h), BROWN_BLOCK)
	_rect(g, Vector2(0, -h), Vector2(9, h), Color(0, 0, 0, 0.14))
	_rect(g, Vector2(-4, -h - 8), Vector2(w + 8, 8), BROWN_BLOCK.darkened(0.25))
	_water_tank(g, Vector2(24, -h - 8))
	_water_tank(g, Vector2(120, -h - 8))
	# 3 floors: balcony slabs with white railings + window grids.
	for f in range(3):
		var fy: float = -h + 22.0 + float(f) * ((h - 30.0) / 3.0)
		_rect(g, Vector2(-6, fy + 34), Vector2(w + 12, 7), BEIGE)
		_line(g, PackedVector2Array([Vector2(0, fy + 34), Vector2(w, fy + 34)]),
			2.0, Color(0.9, 0.9, 0.88))
		for c in range(3):
			var wx: float = 16.0 + float(c) * 56.0
			_rect(g, Vector2(wx, fy), Vector2(30, 30), WINDOW_DARK)
			_rect(g, Vector2(wx, fy), Vector2(30, 6), WINDOW_LIGHT)
	# AC units on two floors.
	for f in [0, 2]:
		var fy: float = -h + 22.0 + float(f) * ((h - 30.0) / 3.0)
		_rect(g, Vector2(w - 30, fy + 36), Vector2(18, 12), Color(0.75, 0.75, 0.72))
	# Ground-floor shops row.
	_rect(g, Vector2(14, -46), Vector2(60, 46), Color(0.20, 0.16, 0.14))
	_rect(g, Vector2(100, -46), Vector2(60, 46), Color(0.20, 0.16, 0.14))

func _shop(parent: Node, x: float, slot: int) -> void:
	# 2-storey building with a shop on the ground floor.
	_house(parent, x, 0, 185.0, 175.0, CREAM if slot % 2 == 0 else BEIGE, false)
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	var name: String = SHOP_SIGNS[slot % SHOP_SIGNS.size()]
	# Board colour + text colour per shop type (all generic, no real brands).
	var board_color: Color = SIGN_RED
	var text_color := Color.WHITE
	match name:
		"صيدلية":
			board_color = Color.WHITE
			text_color = SIGN_GREEN
		"ورشة":
			board_color = SIGN_NAVY
		"مطعم فول":
			board_color = SIGN_ORANGE
		"مخبز":
			board_color = Color(0.55, 0.38, 0.18)
		"خضار وفاكهة":
			board_color = SIGN_GREEN
		"عصير":
			board_color = Color(0.10, 0.55, 0.55)
		"حلاق":
			board_color = Color.WHITE
			text_color = Color(0.15, 0.35, 0.75)
		"مكتبة":
			board_color = Color(0.25, 0.25, 0.45)
		"جزارة":
			board_color = Color(0.55, 0.12, 0.12)
		"سوبر ماركت":
			board_color = Color(0.10, 0.35, 0.65)
		"بنشر":
			board_color = Color(0.20, 0.20, 0.20)
			text_color = Color(0.95, 0.80, 0.15)
	# Sign board above the shopfront.
	_rect(g, Vector2(8, -108), Vector2(169, 30), board_color)
	_rect(g, Vector2(8, -108), Vector2(169, 4), Color(0, 0, 0, 0.2))
	var label := _sign_label(name, 22, text_color)
	label.position = Vector2(8, -108)
	label.size = Vector2(169, 30)
	g.add_child(label)
	if name == "صيدلية":
		# Green cross on the board.
		_rect(g, Vector2(16, -102), Vector2(6, 18), SIGN_GREEN)
		_rect(g, Vector2(11, -97), Vector2(16, 6), SIGN_GREEN)
	# Shopfront: dark opening + striped awning.
	_rect(g, Vector2(14, -76), Vector2(157, 76), Color(0.16, 0.13, 0.11))
	_rect(g, Vector2(30, -66), Vector2(40, 30), Color(0.55, 0.42, 0.25))
	_rect(g, Vector2(90, -66), Vector2(40, 30), Color(0.35, 0.45, 0.30))
	for s in range(6):
		var sc: Color = Color.WHITE if s % 2 == 0 else board_color
		_rect(g, Vector2(10 + s * 28, -80), Vector2(28, 10), sc)

	# Distinct goods per shop type (Stage 3) — drawn inside the shopfront.
	match name:
		"مخبز":
			# Bread shelf with three loaves.
			_rect(g, Vector2(20, -40), Vector2(140, 4), Color(0.40, 0.28, 0.15))
			_rect(g, Vector2(24, -54), Vector2(34, 14), Color(0.85, 0.65, 0.35))
			_rect(g, Vector2(70, -54), Vector2(34, 14), Color(0.78, 0.55, 0.28))
			_rect(g, Vector2(116, -54), Vector2(34, 14), Color(0.85, 0.65, 0.35))
		"خضار وفاكهة":
			# Three crates of produce: oranges, greens, lemons.
			var produce: Array = [
				[18.0, Color(0.90, 0.45, 0.10)], [70.0, Color(0.30, 0.60, 0.20)],
				[122.0, Color(0.95, 0.85, 0.20)]]
			for crate in produce:
				_rect(g, Vector2(crate[0], -30), Vector2(40, 30), Color(0.45, 0.30, 0.15))
				_disc(g, Vector2(crate[0] + 12, -32), 7, crate[1])
				_disc(g, Vector2(crate[0] + 28, -32), 7, crate[1])
				_disc(g, Vector2(crate[0] + 20, -42), 7, crate[1])
		"عصير":
			# Three juice cups with straws on the counter.
			var juices: Array[Color] = [Color(0.95, 0.55, 0.10), Color(0.85, 0.15, 0.20), Color(0.95, 0.85, 0.15)]
			for j in range(3):
				var jx: float = 34.0 + float(j) * 42.0
				_rect(g, Vector2(jx, -58), Vector2(16, 26), juices[j])
				_line(g, PackedVector2Array([Vector2(jx + 12, -58), Vector2(jx + 18, -72)]),
					3.0, Color(0.95, 0.95, 0.95))
		"حلاق":
			# Barber pole + chair.
			_rect(g, Vector2(148, -70), Vector2(14, 50), Color.WHITE)
			_rect(g, Vector2(148, -62), Vector2(14, 6), Color(0.85, 0.15, 0.20))
			_rect(g, Vector2(148, -48), Vector2(14, 6), Color(0.15, 0.35, 0.75))
			_rect(g, Vector2(148, -34), Vector2(14, 6), Color(0.85, 0.15, 0.20))
			_rect(g, Vector2(28, -58), Vector2(10, 28), Color(0.20, 0.20, 0.22))
			_rect(g, Vector2(28, -30), Vector2(44, 10), Color(0.20, 0.20, 0.22))
		"مكتبة":
			# Bookshelf with colourful book spines.
			_rect(g, Vector2(20, -70), Vector2(130, 70), Color(0.30, 0.20, 0.12))
			_line(g, PackedVector2Array([Vector2(20, -46), Vector2(150, -46)]), 3.0, Color(0.45, 0.32, 0.18))
			_line(g, PackedVector2Array([Vector2(20, -22), Vector2(150, -22)]), 3.0, Color(0.45, 0.32, 0.18))
			var book_cols: Array[Color] = [Color(0.85, 0.20, 0.20), Color(0.15, 0.45, 0.85), Color(0.20, 0.65, 0.25), Color(0.95, 0.75, 0.15)]
			for b in range(8):
				var bx: float = 26.0 + float(b) * 15.0
				_rect(g, Vector2(bx, -66), Vector2(11, 20), book_cols[b % 4])
				_rect(g, Vector2(bx, -42), Vector2(11, 20), book_cols[(b + 2) % 4])
		"جزارة":
			# White tiles + hanging meat cuts on hooks.
			_rect(g, Vector2(20, -70), Vector2(130, 70), Color(0.88, 0.86, 0.82))
			for m in range(3):
				var mx: float = 32.0 + float(m) * 42.0
				_line(g, PackedVector2Array([Vector2(mx + 12, -70), Vector2(mx + 12, -62)]),
					3.0, Color(0.40, 0.40, 0.40))
				_rect(g, Vector2(mx, -62), Vector2(24, 32), Color(0.65, 0.15, 0.15))
				_rect(g, Vector2(mx, -62), Vector2(24, 8), Color(0.80, 0.30, 0.25))
		"سوبر ماركت":
			# Two shelves of colourful boxes.
			_line(g, PackedVector2Array([Vector2(20, -48), Vector2(150, -48)]), 3.0, Color(0.40, 0.40, 0.42))
			_line(g, PackedVector2Array([Vector2(20, -24), Vector2(150, -24)]), 3.0, Color(0.40, 0.40, 0.42))
			var box_cols: Array[Color] = [Color(0.90, 0.25, 0.25), Color(0.15, 0.55, 0.90), Color(0.25, 0.70, 0.30), Color(0.95, 0.80, 0.15)]
			for b in range(6):
				var bx: float = 26.0 + float(b) * 21.0
				_rect(g, Vector2(bx, -66), Vector2(16, 18), box_cols[b % 4])
				_rect(g, Vector2(bx, -42), Vector2(16, 18), box_cols[(b + 1) % 4])
		"بنشر":
			# Stack of three tyres with hubs.
			for t in range(3):
				var ty: float = -16.0 - float(t) * 22.0
				_disc(g, Vector2(26, ty), 11, Color(0.10, 0.10, 0.10))
				_disc(g, Vector2(26, ty), 5, Color(0.60, 0.60, 0.60))

func _tea_stall(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	# Green metal tea cart with light-blue thermoses (photo 10).
	_rect(g, Vector2(0, -58), Vector2(86, 58), TEA_GREEN)
	_rect(g, Vector2(0, -58), Vector2(86, 6), TEA_GREEN.darkened(0.2))
	_line(g, PackedVector2Array([Vector2(0, -30), Vector2(86, -30)]), 3.0, TEA_GREEN.darkened(0.25))
	for t in range(3):
		var tx: float = 10.0 + float(t) * 26.0
		_rect(g, Vector2(tx, -84), Vector2(18, 26), THERMOS_BLUE)
		_disc(g, Vector2(tx + 9, -84), 9, THERMOS_BLUE.lightened(0.15))
		_rect(g, Vector2(tx + 7, -58), Vector2(4, 8), Color(0.85, 0.85, 0.85))
	# Steel teapots on the lower shelf.
	_disc(g, Vector2(20, -44), 8, Color(0.75, 0.75, 0.75))
	_disc(g, Vector2(48, -44), 8, Color(0.65, 0.65, 0.65))
	# Plastic chairs beside the cart.
	for c in range(2):
		var cx: float = 96.0 + float(c) * 26.0
		var chair: Color = Color(0.25, 0.65, 0.30) if c == 0 else Color(0.95, 0.80, 0.15)
		_rect(g, Vector2(cx, -22), Vector2(20, 6), chair)
		_rect(g, Vector2(cx, -40), Vector2(20, 18), chair)
		_rect(g, Vector2(cx + 2, -16), Vector2(3, 16), chair.darkened(0.3))
		_rect(g, Vector2(cx + 15, -16), Vector2(3, 16), chair.darkened(0.3))
	var label := _sign_label("ست الشاي", 18, Color.WHITE)
	label.position = Vector2(-6, -112)
	label.size = Vector2(110, 26)
	g.add_child(label)

func _kiosk(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	# Small red metal kiosk with a slanted roof (photo 07).
	_rect(g, Vector2(0, -72), Vector2(74, 72), KIOSK_RED)
	_poly(g, PackedVector2Array([
		Vector2(-6, -72), Vector2(80, -72), Vector2(70, -88), Vector2(4, -88)]),
		KIOSK_RED.darkened(0.3))
	_rect(g, Vector2(10, -58), Vector2(26, 24), WINDOW_DARK)
	_rect(g, Vector2(44, -58), Vector2(22, 24), Color(0.85, 0.75, 0.55))
	_rect(g, Vector2(28, -34), Vector2(20, 34), DOOR_MAROON)
	var label := _sign_label("كشك", 20, Color.WHITE)
	label.position = Vector2(4, -108)
	label.size = Vector2(66, 26)
	g.add_child(label)

func _water_tank(parent: Node, pos: Vector2) -> void:
	# Blue plastic water tank: cylinder body + domed top + darker band.
	_rect(parent, pos + Vector2(0, -26), Vector2(28, 26), TANK_BLUE)
	_rect(parent, pos + Vector2(0, -10), Vector2(28, 5), TANK_BLUE_DARK)
	_disc(parent, pos + Vector2(14, -26), 14, TANK_BLUE.lightened(0.12))
	_disc(parent, pos + Vector2(14, -28), 6, TANK_BLUE_DARK)

func _neem(parent: Node, x: float, s: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_ground_shadow(g, Vector2(0, 0), 55.0 * s)
	_rect(g, Vector2(-7 * s, -78 * s), Vector2(14 * s, 78 * s), TRUNK)
	_disc(g, Vector2(0, -105 * s), 40 * s, NEEM_DARK)
	_disc(g, Vector2(-34 * s, -84 * s), 28 * s, NEEM)
	_disc(g, Vector2(36 * s, -86 * s), 30 * s, NEEM)
	_disc(g, Vector2(0, -128 * s), 30 * s, NEEM_LIGHT)
	_disc(g, Vector2(-18 * s, -112 * s), 22 * s, NEEM_LIGHT)

func _palm(parent: Node, x: float, s: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_ground_shadow(g, Vector2(0, 0), 40.0 * s)
	_line(g, PackedVector2Array([Vector2(0, 0), Vector2(6 * s, -90 * s), Vector2(2 * s, -165 * s)]),
		9.0 * s, TRUNK)
	for f in range(6):
		var a: float = -PI * 0.15 - float(f) * PI / 7.0
		var tip := Vector2(2 * s, -165 * s) + Vector2(cos(a), sin(a)) * 52.0 * s
		var mid := Vector2(2 * s, -165 * s) + Vector2(cos(a), sin(a)) * 26.0 * s + Vector2(0, -14 * s)
		_line(g, PackedVector2Array([
			Vector2(2 * s, -165 * s), mid, tip]), 3.5 * s, PALM_GREEN)

func _pole(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_rect(g, Vector2(-5, -280), Vector2(10, 280), POLE_WOOD)
	_rect(g, Vector2(-5, -280), Vector2(3, 280), Color(0, 0, 0, 0.18))
	_rect(g, Vector2(-42, -276), Vector2(84, 8), POLE_WOOD.darkened(0.15))
	for sx in [-38.0, 38.0]:
		_disc(g, Vector2(sx, -272), 5, Color(0.08, 0.08, 0.08))

func _street_sign(parent: Node, x: float, text: String) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_rect(g, Vector2(-3, -150), Vector2(6, 150), Color(0.55, 0.55, 0.55))
	_rect(g, Vector2(-70, -186), Vector2(140, 36), SIGN_BLUE)
	_rect(g, Vector2(-70, -186), Vector2(140, 4), Color(0, 0, 0, 0.25))
	var label := _sign_label(text, 19, Color.WHITE)
	label.position = Vector2(-70, -186)
	label.size = Vector2(140, 36)
	g.add_child(label)

# --- layer 4: foreground (sparse, low, middle band only) -----------------------

func _build_foreground(bg: ParallaxBackground) -> void:
	var fg := ParallaxLayer.new()
	fg.motion_scale = Vector2(0.85, 0.0)
	fg.motion_mirroring = Vector2(1280, 0)
	bg.add_child(fg)
	# Low dry tufts and stones along the very bottom of the screen, in the
	# middle band only — never under the HUD buttons, never near the truck.
	for i in range(7):
		var fx: float = 330.0 + float(i) * 95.0 + _hash(i + 701) * 30.0
		var fy: float = 700.0 + _hash(i + 801) * 14.0
		for b in range(3):
			_line(fg, PackedVector2Array([
				Vector2(fx + float(b) * 7.0, fy),
				Vector2(fx + float(b) * 7.0 - 3.0, fy - 16.0 - _hash(i * 3 + b) * 10.0)]),
				2.5, Color(0.35, 0.32, 0.18, 0.85))
		if _hash(i + 901) < 0.5:
			_disc(fg, Vector2(fx + 40.0, fy - 2.0), 5.0, Color(0.30, 0.26, 0.20, 0.9))
