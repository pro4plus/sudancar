# Stage 6 Omdurman market environment (environments/omdurman/omdurman_env.gd)
#
# Code-drawn 2D side-view environment built from the REAL Omdurman market
# reference photos in ~/workspace/kab-al-zogha/references/street_2/ (NOTES.md
# + photos 01-09). Nothing is copied from kab-al-zogha — that is a 3D
# runner; this is a new 2D environment in the same clean detailed style as
# the Hilux and the Stage 2 Khartoum environment, whose code structure it
# mirrors (same layers, same sign-zone avoidance, same far-ground void fix).
#
# Ground truth from the photos: wide dusty red-brown dirt streets (NO
# asphalt inside the market); 2-4 storey brick/brown commercial buildings
# with arched windows, iron balconies and corrugated roofs; big COLOURFUL
# Arabic shop signs (generic only, never real brands); spice stalls with
# green/blue plastic basins heaped with dates, hibiscus, cardamom, grains
# and orange powder; fabric stalls with folded red/turquoise/yellow/pink
# cloth and hanging clothes; a multi-colour umbrella over the dates stall;
# green shade cloth and corrugated-metal roofs on wooden beams with bare
# hanging bulbs; the mosque with its dark dome, green tile roof, arched
# windows with green frames and tall white minaret; green rickshaws,
# wheelbarrows and blue plastic barrels; crowded, busy, dusty — the
# opposite mood from the quiet residential شارع 15.
#
# Layers (parallax): sky / distant skyline / midground market frontage /
# foreground debris. The midground baseline sits at a FIXED screen height
# (motion_scale.y = 0), as in KhartoumEnv. The gameplay road is built by
# TerrainGenerator, which draws a dirt track (not asphalt) for this
# environment — see TerrainGenerator.ROAD_DIRT.
class_name OmdurmanEnv
extends Node2D

const BASELINE := 480.0 # fixed screen height of the market frontage
const TILE := 14400.0 # midground mirror width (px) — two 2400 halves (A/B variants), so the same shop never recurs within ~160 m of driving
const FONT_BOLD_PATH := "res://assets/fonts/NotoSansArabic-Bold.ttf"

# Palette from NOTES.md street_2 §3 (real Omdurman market photos).
const SKY_TOP := Color(0.25, 0.50, 0.72)
const SKY_MID := Color(0.55, 0.70, 0.80)
const SKY_HORIZON := Color(0.85, 0.82, 0.74) # dustier horizon than St 15
const SUN_CORE := Color(1.0, 0.95, 0.70)
const SUN_GLOW := Color(1.0, 0.88, 0.50)
const HILL_COLOR := Color(0.70, 0.60, 0.48)
const FAR_COLORS := [Color(0.60, 0.48, 0.38), Color(0.52, 0.42, 0.36), Color(0.64, 0.55, 0.44)]
const HAZE_COLOR := Color(0.85, 0.82, 0.74, 0.40)
const BRICK := Color(0.54, 0.35, 0.20)
const BRICK_DARK := Color(0.45, 0.28, 0.16)
const CREAM := Color(0.90, 0.86, 0.76)
const BEIGE := Color(0.79, 0.70, 0.55)
const MARKET_DIRT := Color(0.66, 0.44, 0.24) # the market's red-brown dirt
const TILE_ROOF := Color(0.71, 0.33, 0.18)
const MOSQUE_GREEN := Color(0.24, 0.49, 0.36) # green tile roof / window frames
const DOME_DARK := Color(0.32, 0.30, 0.38) # the mosque's dark dome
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
const SIGN_YELLOW := Color(0.95, 0.72, 0.05)
const SIGN_PINK := Color(0.85, 0.15, 0.40)
const SIGN_TEAL := Color(0.0, 0.55, 0.52)
const SPICE_GREEN := Color(0.18, 0.66, 0.31) # spice basins (photo 06/09)
const SPICE_BLUE := Color(0.15, 0.35, 0.65)
const DATES_BROWN := Color(0.48, 0.29, 0.13)
const HIBISCUS := Color(0.56, 0.11, 0.18)
const POWDER_ORANGE := Color(0.78, 0.36, 0.07)
const CARDAMOM := Color(0.48, 0.55, 0.31)
const GRAINS_BEIGE := Color(0.85, 0.75, 0.54)
const SHADE_GREEN := Color(0.18, 0.49, 0.20) # shade cloth / corrugated roofs
const UMBRELLA_CREAM := Color(0.94, 0.89, 0.78)
const RICKSHAW_GREEN := Color(0.12, 0.42, 0.23) # green tuk-tuk (photo 03)
const BARREL_BLUE := Color(0.10, 0.30, 0.65) # blue plastic barrels (photo 01)
const SHADOW := Color(0.0, 0.0, 0.0, 0.22)
# Far-ground fill — the SAME brown as the terrain dirt
# (TerrainGenerator.DIRT_COLOR). Same Stage 6 void fix as KhartoumEnv:
# drawn first in the midground so the buildings sit on it, filling the
# wedge that opens whenever the road descends below the fixed baseline.
const FAR_GROUND := Color(0.42, 0.32, 0.22)

# Market shop types: the 12 slots are a market mix — the Stage 3 generic
# shops that also exist in the souq, plus market-specific ones (بهارات،
# عطارة، أقمشة، تمر، ذهب، أحذية). Each appears at most twice per 4800 px
# tile, 2400 mid-px apart = ~160 m of driving.
const SHOP_SIGNS := ["بهارات", "عطارة", "أقمشة", "تمر", "خضار وفاكهة", "ذهب",
	"أحذية", "بقالة", "صيدلية", "مطعم فول", "مخبز", "حلاق"]
const STREET_SIGNS := ["سوق أم درمان", "سوق الذهب"]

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
		var cx: float = 120.0 + float(i) * 270.0 + _hash(i + 50) * 80.0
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
	# Distant mosque: big dark dome + tall white minaret with a small
	# green dome on top (photo 01/02 — the market mosque on the skyline).
	_rect(content, Vector2(1000, -150), Vector2(220, 150), Color(0.82, 0.80, 0.72))
	_disc(content, Vector2(1110, -150), 62, DOME_DARK)
	_poly(content, PackedVector2Array([
		Vector2(1102, -208), Vector2(1118, -208), Vector2(1110, -232)]),
		Color(0.55, 0.55, 0.58))
	_rect(content, Vector2(1270, -300), Vector2(20, 300), Color(0.88, 0.88, 0.84))
	_disc(content, Vector2(1280, -302), 18, Color(0.88, 0.88, 0.84))
	_disc(content, Vector2(1280, -322), 12, MOSQUE_GREEN)
	_poly(content, PackedVector2Array([
		Vector2(1272, -330), Vector2(1288, -330), Vector2(1280, -352)]),
		MOSQUE_GREEN)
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

# --- layer 3: midground market frontage ---------------------------------------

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
	# post ever crosses sign text (same system as KhartoumEnv).
	var sign_zones: Array = []

	# Stage 6 VOID FIX (same as KhartoumEnv): far-ground fill, drawn
	# FIRST so every building, stall, tree, pole and sign sits on top of
	# it. Without it, whenever the road descends below the fixed baseline
	# a pale-blue wedge opens between the frontage's feet and the road.
	_rect(content, Vector2(0, 0), Vector2(TILE, 4000), FAR_GROUND)

	# Market frontage: one slot per 200 px, type by hash. The mosque is a
	# fixed special at slots 5 and 17 (it spans two slots, so the next
	# slot is skipped). Stalls sit in front of a low back wall so the
	# skyline never shows a gap through a stall slot.
	var skip_next := false
	for i in range(72):
		if skip_next:
			skip_next = false
			continue
		var h: float = _hash(i + 11)
		var x: float = float(i) * 200.0 + _hash(i + 101) * 30.0
		if i == 5 or i == 17:
			_mosque(content, x)
			sign_zones.append(Vector2(x + 8.0, x + 372.0))
			skip_next = true
		elif h < 0.28:
			_shop(content, x, i)
			sign_zones.append(Vector2(x + 8.0, x + 177.0))
		elif h < 0.46:
			_market_block(content, x, 250.0 + _hash(i + 201) * 60.0)
		elif h < 0.66:
			# Freestanding market stall in front of a low back wall.
			_back_wall(content, x)
			var kind: float = _hash(i + 301)
			if kind < 0.34:
				_spice_stall(content, x + 20.0)
				sign_zones.append(Vector2(x + 14.0, x + 166.0))
			elif kind < 0.62:
				_fabric_stall(content, x + 20.0)
				sign_zones.append(Vector2(x + 14.0, x + 166.0))
			elif kind < 0.82:
				_dates_stall(content, x + 20.0)
				sign_zones.append(Vector2(x + 14.0, x + 166.0))
			else:
				_veg_stall(content, x + 20.0)
				sign_zones.append(Vector2(x + 14.0, x + 166.0))
		elif h < 0.78:
			_house(content, x, 0, 165.0, 170.0, CREAM, false)
		elif h < 0.90:
			_house(content, x, 0, 180.0, 95.0, BRICK, _hash(i + 401) < 0.5)
			if _hash(i + 501) < 0.4:
				_rickshaw(content, x + 30.0)
		else:
			_market_block(content, x, 190.0)

	# Street-sign positions first (their posts must clear shop signs).
	var street_xs: Array[float] = []
	for i in range(4):
		var sx: float = _shift_clear(520.0 + float(i) * 1200.0, sign_zones, 12.0)
		street_xs.append(sx)
		sign_zones.append(Vector2(sx - 70.0, sx + 70.0))

	# Electric poles + wires (same heights as KhartoumEnv: poles 280 tall,
	# wires at -272..-258, ~150 px above the truck roof — never crossing
	# the gameplay lane). Poles also shift clear of sign zones.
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

	# Fewer trees than St 15 — the market is denser and shadier. Pad 90:
	# a neem canopy reaches ~85 px from its trunk.
	for i in range(8):
		var tx: float = float(i) * 600.0 + 40.0 + _hash(i + 601) * 40.0
		tx = _shift_clear(tx, sign_zones, 90.0)
		if _hash(i + 701) < 0.7:
			_neem(content, tx, 0.85 + _hash(i + 801) * 0.35)
		else:
			_palm(content, tx, 0.9 + _hash(i + 801) * 0.3)

	# Blue plastic barrels (photo 01) between the stalls.
	for i in range(3):
		var bx: float = _shift_clear(900.0 + float(i) * 1600.0, sign_zones, 30.0)
		_barrel(content, bx)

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
	# Blue plastic water tank(s) on the roof — fewer than St 15, the
	# market roofs are mostly corrugated iron and shade cloth.
	if _hash(int(x) + 3) < 0.5:
		_water_tank(g, Vector2(18.0, -h - 8.0))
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

# 2-4 storey brick commercial block: arched windows, iron balconies,
# corrugated roof, ground-floor shop row with roller shutters (photo 02/05).
func _market_block(parent: Node, x: float, h: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	var w := 185.0
	_rect(g, Vector2(0, -h), Vector2(w, h), BRICK)
	_rect(g, Vector2(0, -h), Vector2(9, h), Color(0, 0, 0, 0.14))
	# Corrugated iron roof on wooden beams (photo 06).
	_rect(g, Vector2(-6, -h - 10), Vector2(w + 12, 10), Color(0.45, 0.47, 0.48))
	for b in range(5):
		_rect(g, Vector2(8 + b * 36, -h - 10), Vector2(3, 10), Color(0.30, 0.31, 0.32))
	_water_tank(g, Vector2(24, -h - 10))
	# Floors: arched windows + iron balcony rails.
	var floors: int = 2 if h < 220.0 else 3
	for f in range(floors):
		var fy: float = -h + 24.0 + float(f) * ((h - 40.0) / float(floors))
		for c in range(3):
			var wx: float = 16.0 + float(c) * 56.0
			_rect(g, Vector2(wx, fy), Vector2(30, 34), WINDOW_DARK)
			_disc(g, Vector2(wx + 15, fy), 15, WINDOW_DARK)
			_rect(g, Vector2(wx, fy), Vector2(30, 5), WINDOW_LIGHT)
		# Iron balcony rail below the windows.
		_line(g, PackedVector2Array([Vector2(8, fy + 42), Vector2(w - 8, fy + 42)]),
			2.0, Color(0.15, 0.15, 0.15))
		for c in range(9):
			_line(g, PackedVector2Array([
				Vector2(10 + c * 20, fy + 42), Vector2(10 + c * 20, fy + 52)]),
				1.5, Color(0.15, 0.15, 0.15))
	# Ground-floor shops with roller shutters (some down, some up).
	_rect(g, Vector2(14, -46), Vector2(60, 46), Color(0.55, 0.55, 0.52))
	_rect(g, Vector2(100, -46), Vector2(60, 46), Color(0.20, 0.16, 0.14))
	for s in range(5):
		_line(g, PackedVector2Array([
			Vector2(16, -42 + s * 9), Vector2(72, -42 + s * 9)]),
			1.5, Color(0.35, 0.35, 0.33))

# Low back wall behind a freestanding stall slot, so the skyline never
# shows a gap through the stall.
func _back_wall(parent: Node, x: float) -> void:
	_rect(parent, Vector2(x, -64), Vector2(190, 64), BRICK_DARK)
	_rect(parent, Vector2(x, -64), Vector2(190, 6), BRICK.darkened(0.2))
	_rect(parent, Vector2(x + 20, -44), Vector2(28, 30), WINDOW_DARK)
	_rect(parent, Vector2(x + 130, -44), Vector2(28, 30), WINDOW_DARK)

# The market mosque (photo 01): cream walls, dark dome, green tile roof
# band, arched windows with green frames, arched gate, green iron fence,
# and a tall white minaret with a small green dome. Spans two slots.
func _mosque(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	var w := 380.0
	# Main hall.
	_rect(g, Vector2(0, -190), Vector2(w, 190), CREAM)
	_rect(g, Vector2(0, -190), Vector2(9, 190), Color(0, 0, 0, 0.12))
	# Green tile roof band under the dome.
	_rect(g, Vector2(-6, -196), Vector2(w + 12, 14), MOSQUE_GREEN)
	for t in range(24):
		_line(g, PackedVector2Array([
			Vector2(2 + t * 16, -196), Vector2(2 + t * 16, -182)]),
			1.5, MOSQUE_GREEN.darkened(0.25))
	# Dark dome on a drum.
	_rect(g, Vector2(w * 0.5 - 62, -252), Vector2(124, 56), Color(0.80, 0.78, 0.70))
	_disc(g, Vector2(w * 0.5, -252), 62, DOME_DARK)
	_poly(g, PackedVector2Array([
		Vector2(w * 0.5 - 7, -310), Vector2(w * 0.5 + 7, -310),
		Vector2(w * 0.5, -330)]), Color(0.55, 0.55, 0.58))
	# Arched windows with green frames.
	for c in range(4):
		var wx: float = 26.0 + float(c) * 88.0
		_rect(g, Vector2(wx, -160), Vector2(44, 84), WINDOW_DARK)
		_disc(g, Vector2(wx + 22, -160), 22, WINDOW_DARK)
		_rect(g, Vector2(wx - 3, -163), Vector2(50, 6), MOSQUE_GREEN)
		_rect(g, Vector2(wx - 3, -79), Vector2(50, 5), MOSQUE_GREEN)
		_rect(g, Vector2(wx + 19, -160), Vector2(6, 84), MOSQUE_GREEN)
	# Arched gate in the middle.
	_rect(g, Vector2(w * 0.5 - 30, -96), Vector2(60, 96), DOOR_GREEN.darkened(0.15))
	_disc(g, Vector2(w * 0.5, -96), 30, DOOR_GREEN.darkened(0.15))
	_rect(g, Vector2(w * 0.5 - 22, -88), Vector2(44, 88), Color(0.10, 0.30, 0.20))
	# Green iron fence in front.
	for f in range(12):
		_line(g, PackedVector2Array([
			Vector2(6 + f * 32, -34), Vector2(6 + f * 32, 0)]),
			2.0, MOSQUE_GREEN.darkened(0.2))
	_line(g, PackedVector2Array([Vector2(0, -34), Vector2(w, -34)]),
		2.0, MOSQUE_GREEN.darkened(0.2))
	# Tall white minaret beside the hall, small green dome on top.
	_rect(g, Vector2(w - 6, -330), Vector2(20, 330), Color(0.88, 0.88, 0.84))
	_disc(g, Vector2(w + 4, -332), 16, Color(0.88, 0.88, 0.84))
	_disc(g, Vector2(w + 4, -350), 11, MOSQUE_GREEN)
	_poly(g, PackedVector2Array([
		Vector2(w - 4, -358), Vector2(w + 12, -358), Vector2(w + 4, -378)]),
		MOSQUE_GREEN)
	for s in range(4):
		_rect(g, Vector2(w - 1, -300 + s * 62), Vector2(10, 16), WINDOW_DARK)
	var label := _sign_label("مسجد السوق", 20, Color.WHITE)
	label.position = Vector2(8, -232)
	label.size = Vector2(150, 28)
	g.add_child(label)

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
		"بهارات":
			board_color = SIGN_YELLOW
			text_color = Color(0.45, 0.10, 0.10)
		"عطارة":
			board_color = SIGN_GREEN
		"أقمشة":
			board_color = SIGN_PINK
		"تمر":
			board_color = Color(0.55, 0.38, 0.18)
		"خضار وفاكهة":
			board_color = SIGN_GREEN
		"ذهب":
			board_color = Color(0.10, 0.10, 0.10)
			text_color = SIGN_YELLOW
		"أحذية":
			board_color = SIGN_TEAL
		"صيدلية":
			board_color = Color.WHITE
			text_color = SIGN_GREEN
		"ورشة":
			board_color = SIGN_NAVY
		"مطعم فول":
			board_color = SIGN_ORANGE
		"مخبز":
			board_color = Color(0.55, 0.38, 0.18)
		"حلاق":
			board_color = Color.WHITE
			text_color = Color(0.15, 0.35, 0.75)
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

	# Distinct goods per shop type — drawn inside the shopfront.
	match name:
		"بهارات":
			# Three spice basins heaped with hibiscus, orange powder, cardamom.
			var spices: Array[Color] = [HIBISCUS, POWDER_ORANGE, CARDAMOM]
			for b in range(3):
				var bx: float = 28.0 + float(b) * 48.0
				_rect(g, Vector2(bx, -34), Vector2(38, 14), SPICE_GREEN)
				_disc(g, Vector2(bx + 19, -34), 16, spices[b])
				_disc(g, Vector2(bx + 10, -40), 9, spices[b])
				_disc(g, Vector2(bx + 28, -40), 9, spices[b])
		"عطارة":
			# Sacks of dried herbs + yellow oil bottles on a shelf.
			_rect(g, Vector2(20, -40), Vector2(60, 40), Color(0.80, 0.72, 0.55))
			_disc(g, Vector2(50, -40), 24, CARDAMOM)
			_rect(g, Vector2(96, -40), Vector2(60, 40), Color(0.80, 0.72, 0.55))
			_disc(g, Vector2(126, -40), 24, GRAINS_BEIGE)
			for b in range(3):
				var bx: float = 100.0 + float(b) * 20.0
				_rect(g, Vector2(bx, -72), Vector2(10, 22), Color(0.95, 0.75, 0.10))
				_rect(g, Vector2(bx + 2, -76), Vector2(6, 5), Color(0.85, 0.15, 0.10))
		"أقمشة":
			# Stacks of folded fabric: red, turquoise, yellow, pink.
			var fabrics: Array[Color] = [
				Color(0.83, 0.18, 0.18), SIGN_TEAL, SIGN_YELLOW, SIGN_PINK]
			for f in range(4):
				var fy: float = -66.0 + float(f) * 16.0
				_rect(g, Vector2(24, fy), Vector2(120, 13), fabrics[f])
				_rect(g, Vector2(24, fy), Vector2(120, 3), Color(1, 1, 1, 0.25))
		"تمر":
			# Bowls heaped with dates + a sack.
			for b in range(3):
				var bx: float = 28.0 + float(b) * 48.0
				_rect(g, Vector2(bx, -34), Vector2(38, 14), SPICE_BLUE)
				_disc(g, Vector2(bx + 19, -34), 16, DATES_BROWN)
				_disc(g, Vector2(bx + 10, -40), 9, DATES_BROWN)
				_disc(g, Vector2(bx + 28, -40), 9, DATES_BROWN)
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
		"ذهب":
			# Dark counter with gold glints (jewellery display).
			_rect(g, Vector2(20, -44), Vector2(130, 10), Color(0.85, 0.70, 0.25))
			for j in range(6):
				_disc(g, Vector2(30 + j * 21, -50), 5, Color(1.0, 0.85, 0.25))
				_disc(g, Vector2(30 + j * 21, -50), 2, Color(1.0, 1.0, 0.75))
		"أحذية":
			# Two shelves of shoes.
			_line(g, PackedVector2Array([Vector2(20, -46), Vector2(150, -46)]), 3.0, Color(0.40, 0.40, 0.42))
			_line(g, PackedVector2Array([Vector2(20, -22), Vector2(150, -22)]), 3.0, Color(0.40, 0.40, 0.42))
			var shoe_cols: Array[Color] = [
				Color(0.85, 0.20, 0.20), Color(0.15, 0.35, 0.75),
				Color(0.20, 0.65, 0.25), Color(0.95, 0.75, 0.15)]
			for s in range(4):
				var sx: float = 28.0 + float(s) * 32.0
				_rect(g, Vector2(sx, -62), Vector2(22, 16), shoe_cols[s])
				_rect(g, Vector2(sx, -38), Vector2(22, 16), shoe_cols[(s + 2) % 4])
		"مخبز":
			# Bread shelf with three loaves.
			_rect(g, Vector2(20, -40), Vector2(140, 4), Color(0.40, 0.28, 0.15))
			_rect(g, Vector2(24, -54), Vector2(34, 14), Color(0.85, 0.65, 0.35))
			_rect(g, Vector2(70, -54), Vector2(34, 14), Color(0.78, 0.55, 0.28))
			_rect(g, Vector2(116, -54), Vector2(34, 14), Color(0.85, 0.65, 0.35))
		"حلاق":
			# Barber pole + chair.
			_rect(g, Vector2(148, -70), Vector2(14, 50), Color.WHITE)
			_rect(g, Vector2(148, -62), Vector2(14, 6), Color(0.85, 0.15, 0.20))
			_rect(g, Vector2(148, -48), Vector2(14, 6), Color(0.15, 0.35, 0.75))
			_rect(g, Vector2(148, -34), Vector2(14, 6), Color(0.85, 0.15, 0.20))
			_rect(g, Vector2(28, -58), Vector2(10, 28), Color(0.20, 0.20, 0.22))
			_rect(g, Vector2(28, -30), Vector2(44, 10), Color(0.20, 0.20, 0.22))

# --- freestanding market stalls (photo 06/08/09) -----------------------------

# Corrugated-metal roof on wooden beams with a bare hanging bulb — shared
# by the spice and dates stalls (photo 06).
func _stall_roof(parent: Node, w: float, h: float) -> void:
	_rect(parent, Vector2(-8, -h - 8), Vector2(w + 16, 8), Color(0.45, 0.47, 0.48))
	for b in range(4):
		_rect(parent, Vector2(10 + b * 40, -h - 8), Vector2(4, 8), Color(0.30, 0.31, 0.32))
	_line(parent, PackedVector2Array([Vector2(w * 0.5, -h - 8), Vector2(w * 0.5, -h + 6)]),
		2.0, Color(0.20, 0.20, 0.20))
	_disc(parent, Vector2(w * 0.5, -h + 12), 5, Color(1.0, 0.95, 0.70))

func _spice_stall(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_stall_roof(g, 150.0, 118.0)
	# Counter table with basins heaped with spices (photo 06/09).
	_rect(g, Vector2(0, -34), Vector2(150, 34), Color(0.45, 0.32, 0.18))
	var spices: Array[Color] = [DATES_BROWN, HIBISCUS, POWDER_ORANGE, CARDAMOM, GRAINS_BEIGE]
	var basins: Array[Color] = [SPICE_GREEN, SPICE_BLUE, SPICE_GREEN, SPICE_BLUE, SPICE_GREEN]
	for b in range(5):
		var bx: float = 4.0 + float(b) * 30.0
		_rect(g, Vector2(bx, -48), Vector2(26, 14), basins[b])
		_disc(g, Vector2(bx + 13, -48), 11, spices[b])
		_disc(g, Vector2(bx + 7, -53), 6, spices[b])
		_disc(g, Vector2(bx + 19, -53), 6, spices[b])
	# Sacks of grain in front.
	_rect(g, Vector2(8, -18), Vector2(30, 18), Color(0.85, 0.78, 0.60))
	_disc(g, Vector2(23, -18), 12, GRAINS_BEIGE)
	_rect(g, Vector2(44, -18), Vector2(30, 18), Color(0.85, 0.78, 0.60))
	_disc(g, Vector2(59, -18), 12, CARDAMOM)
	var label := _sign_label("بهارات", 18, Color.WHITE)
	label.position = Vector2(20, -142)
	label.size = Vector2(110, 26)
	g.add_child(label)

func _fabric_stall(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	# Green shade cloth over the stall (photo 08).
	_poly(g, PackedVector2Array([
		Vector2(-8, -118), Vector2(158, -118), Vector2(146, -96), Vector2(4, -96)]),
		SHADE_GREEN)
	_line(g, PackedVector2Array([Vector2(0, -118), Vector2(0, 0)]), 3.0, TRUNK)
	_line(g, PackedVector2Array([Vector2(150, -118), Vector2(150, 0)]), 3.0, TRUNK)
	# Hanging clothes on a line.
	_line(g, PackedVector2Array([Vector2(6, -96), Vector2(144, -96)]), 2.0, Color(0.30, 0.30, 0.30))
	var hanging: Array[Color] = [
		Color(0.83, 0.18, 0.18), SIGN_TEAL, SIGN_YELLOW, SIGN_PINK, Color(0.15, 0.35, 0.75)]
	for c in range(5):
		var cx: float = 14.0 + float(c) * 27.0
		_rect(g, Vector2(cx, -96), Vector2(20, 30), hanging[c])
	# Folded fabric stacks on the table.
	_rect(g, Vector2(0, -34), Vector2(150, 34), Color(0.45, 0.32, 0.18))
	var fabrics: Array[Color] = [
		Color(0.83, 0.18, 0.18), SIGN_TEAL, SIGN_YELLOW, SIGN_PINK]
	for f in range(4):
		var fx: float = 8.0 + float(f) * 36.0
		_rect(g, Vector2(fx, -58), Vector2(30, 24), fabrics[f])
		_rect(g, Vector2(fx, -58), Vector2(30, 4), Color(1, 1, 1, 0.25))
	var label := _sign_label("أقمشة", 18, Color.WHITE)
	label.position = Vector2(20, -142)
	label.size = Vector2(110, 26)
	g.add_child(label)

func _dates_stall(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	# Multi-colour umbrella over the dates (photo 08: cream/green/red).
	_line(g, PackedVector2Array([Vector2(75, -150), Vector2(75, -34)]), 4.0, Color(0.55, 0.50, 0.45))
	_poly(g, PackedVector2Array([
		Vector2(75, -168), Vector2(0, -142), Vector2(150, -142)]),
		UMBRELLA_CREAM)
	_poly(g, PackedVector2Array([
		Vector2(75, -168), Vector2(0, -142), Vector2(50, -142)]),
		SHADE_GREEN)
	_poly(g, PackedVector2Array([
		Vector2(75, -168), Vector2(100, -142), Vector2(150, -142)]),
		SIGN_RED)
	# Table with bowls heaped with dates.
	_rect(g, Vector2(0, -34), Vector2(150, 34), Color(0.45, 0.32, 0.18))
	for b in range(4):
		var bx: float = 6.0 + float(b) * 37.0
		_rect(g, Vector2(bx, -48), Vector2(30, 14), SPICE_GREEN if b % 2 == 0 else SPICE_BLUE)
		_disc(g, Vector2(bx + 15, -48), 13, DATES_BROWN)
		_disc(g, Vector2(bx + 8, -54), 7, DATES_BROWN)
		_disc(g, Vector2(bx + 22, -54), 7, DATES_BROWN)
	var label := _sign_label("تمر", 18, Color.WHITE)
	label.position = Vector2(20, -142)
	label.size = Vector2(110, 26)
	g.add_child(label)

func _veg_stall(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_stall_roof(g, 150.0, 118.0)
	# Wooden cart with produce crates (photo 03: hand cart).
	_rect(g, Vector2(0, -34), Vector2(150, 34), Color(0.45, 0.32, 0.18))
	_disc(g, Vector2(18, 0), 12, Color(0.10, 0.10, 0.10))
	_disc(g, Vector2(132, 0), 12, Color(0.10, 0.10, 0.10))
	var produce: Array[Color] = [
		Color(0.90, 0.45, 0.10), Color(0.30, 0.60, 0.20), Color(0.95, 0.85, 0.20)]
	for b in range(3):
		var bx: float = 8.0 + float(b) * 48.0
		_rect(g, Vector2(bx, -58), Vector2(40, 24), Color(0.45, 0.30, 0.15))
		_disc(g, Vector2(bx + 12, -60), 8, produce[b])
		_disc(g, Vector2(bx + 28, -60), 8, produce[b])
		_disc(g, Vector2(bx + 20, -70), 8, produce[b])
	var label := _sign_label("خضار", 18, Color.WHITE)
	label.position = Vector2(20, -142)
	label.size = Vector2(110, 26)
	g.add_child(label)

# --- market props ---------------------------------------------------------------

# Parked green rickshaw / tuk-tuk (photo 03 — the market's signature
# vehicle): canvas roof, green body, one visible front wheel + rear wheel.
func _rickshaw(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_ground_shadow(g, Vector2(55, 0), 55.0)
	# Canvas roof on thin posts.
	_rect(g, Vector2(8, -78), Vector2(104, 8), Color(0.30, 0.28, 0.24))
	_line(g, PackedVector2Array([Vector2(12, -70), Vector2(12, -34)]), 3.0, Color(0.20, 0.20, 0.20))
	_line(g, PackedVector2Array([Vector2(104, -70), Vector2(104, -34)]), 3.0, Color(0.20, 0.20, 0.20))
	# Body: green cab + open rear.
	_rect(g, Vector2(10, -46), Vector2(96, 32), RICKSHAW_GREEN)
	_rect(g, Vector2(10, -46), Vector2(96, 6), RICKSHAW_GREEN.darkened(0.2))
	_rect(g, Vector2(76, -70), Vector2(28, 26), Color(0.75, 0.82, 0.85)) # windshield
	_disc(g, Vector2(30, -14), 12, Color(0.10, 0.10, 0.10))
	_disc(g, Vector2(30, -14), 5, Color(0.60, 0.60, 0.60))
	_disc(g, Vector2(88, -14), 12, Color(0.10, 0.10, 0.10))
	_disc(g, Vector2(88, -14), 5, Color(0.60, 0.60, 0.60))
	# Headlight.
	_disc(g, Vector2(108, -38), 4, Color(1.0, 0.95, 0.70))

# Big blue plastic barrel (photo 01).
func _barrel(parent: Node, x: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, 0)
	parent.add_child(g)
	_rect(g, Vector2(0, -52), Vector2(34, 52), BARREL_BLUE)
	_rect(g, Vector2(0, -52), Vector2(34, 5), BARREL_BLUE.darkened(0.25))
	_rect(g, Vector2(0, -30), Vector2(34, 4), BARREL_BLUE.darkened(0.2))
	_rect(g, Vector2(0, -14), Vector2(34, 4), BARREL_BLUE.darkened(0.2))
	_disc(g, Vector2(17, -52), 17, BARREL_BLUE.lightened(0.15))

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

# --- layer 4: foreground (market floor debris, middle band only) -------------

func _build_foreground(bg: ParallaxBackground) -> void:
	var fg := ParallaxLayer.new()
	fg.motion_scale = Vector2(0.85, 0.0)
	fg.motion_mirroring = Vector2(1280, 0)
	bg.add_child(fg)
	# Sacks, crates and stones along the very bottom of the screen, in the
	# middle band only — never under the HUD buttons, never near the truck.
	for i in range(7):
		var fx: float = 330.0 + float(i) * 95.0 + _hash(i + 701) * 30.0
		var fy: float = 700.0 + _hash(i + 801) * 14.0
		var kind: float = _hash(i + 901)
		if kind < 0.4:
			# Grain sack.
			_rect(fg, Vector2(fx, fy - 18), Vector2(34, 18), Color(0.85, 0.78, 0.60))
			_disc(fg, Vector2(fx + 17, fy - 18), 13, GRAINS_BEIGE)
		elif kind < 0.7:
			# Wooden crate.
			_rect(fg, Vector2(fx, fy - 16), Vector2(26, 16), Color(0.45, 0.30, 0.15))
			_line(fg, PackedVector2Array([Vector2(fx, fy - 8), Vector2(fx + 26, fy - 8)]),
				2.0, Color(0.30, 0.20, 0.10))
		else:
			# Dry tuft + stone.
			for b in range(3):
				_line(fg, PackedVector2Array([
					Vector2(fx + float(b) * 7.0, fy),
					Vector2(fx + float(b) * 7.0 - 3.0, fy - 16.0 - _hash(i * 3 + b) * 10.0)]),
					2.5, Color(0.35, 0.32, 0.18, 0.85))
			_disc(fg, Vector2(fx + 40.0, fy - 2.0), 5.0, Color(0.30, 0.26, 0.20, 0.9))
