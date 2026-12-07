# Stage 4 upgrade data: three tracks, 5 levels each, bought with banked
# coins (total_coins). All numbers are data — the garage, the vehicle and
# the fuel system read them from here, so tuning stays in one place.
# Costs scale per level; one full track costs 3850 coins (100+250+500+1000+2000).
# A 40 s run banks ~95 coins and a long run to the last fuel can banks
# 300+, so level 1 is one good run away and a full track is a real goal.
class_name Upgrades
extends RefCounted

const MAX_LEVEL := 5
# Cost to buy level N (index N-1): level 1 costs 100, level 5 costs 2000.
const COSTS := [100, 250, 500, 1000, 2000]
const TRACKS := ["engine", "fuel", "tires"]

const TRACK_NAMES := {
	"engine": "المحرك",
	"fuel": "خزان الوقود",
	"tires": "الإطارات",
}
const TRACK_DESCS := {
	"engine": "قوة أكبر وتسارع أفضل على المرتفعات",
	"fuel": "خزان أكبر: مسافة أطول قبل نفاد الوقود",
	"tires": "تماسك أفضل على المنحدرات والتراب",
}

static func cost_for(track: String, level: int) -> int:
	# Cost of the NEXT level (level = current level, 0..4). -1 if maxed.
	if level < 0 or level >= MAX_LEVEL:
		return -1
	return COSTS[level]

static func total_cost_to_max(track: String) -> int:
	var total := 0
	for c in COSTS:
		total += c
	return total

# --- Engine: rear-wheel torque +15%/level, top speed +6%/level. -----------
# Stage 5: the _for() variants take the vehicle's own base values (the
# shared per-account levels scale each vehicle's base torque / top speed).
static func engine_torque_for(base: float, level: int) -> float:
	return base * (1.0 + 0.15 * float(clampi(level, 0, MAX_LEVEL)))

static func engine_torque(level: int) -> float:
	return engine_torque_for(HiluxConfig.ENGINE_TORQUE, level)

static func engine_max_speed_for(base: float, level: int) -> float:
	return base * (1.0 + 0.06 * float(clampi(level, 0, MAX_LEVEL)))

static func engine_max_speed_px(level: int) -> float:
	return engine_max_speed_for(HiluxConfig.MAX_SPEED_PX, level)

# --- Fuel tank: +25 capacity/level (drain is units/s, so range scales). -----
static func fuel_capacity_for(base: float, level: int) -> float:
	return base + 25.0 * float(clampi(level, 0, MAX_LEVEL))

static func fuel_capacity(level: int) -> float:
	return fuel_capacity_for(100.0, level)

# --- Tires: wheel friction 1.0 -> 1.6 (+0.12/level). ------------------------
static func tire_friction_for(base: float, level: int) -> float:
	return base * (1.0 + 0.12 * float(clampi(level, 0, MAX_LEVEL)))

static func tire_friction(level: int) -> float:
	return tire_friction_for(1.0, level)

# Human-readable effect line for the garage row, e.g.
# "قوة المحرك: 300000 إلى 345000" — shows current -> next level value.
# Stage 6: "إلى" instead of the "←" arrow — the arrow is NOT in Noto
# Sans Arabic and rendered as a tofu box on the phone (same for the "—"
# in TRACK_DESCS and the vehicle descriptions).
# Stage 5: effect_text_for() takes the SELECTED vehicle's base values so
# the garage shows that vehicle's real numbers (the vans have different
# base torque and tank size from the Hilux).
static func effect_text_for(track: String, level: int, base_torque: float,
		base_fuel: float, base_friction: float = 1.0) -> String:
	match track:
		"engine":
			if level >= MAX_LEVEL:
				return "قوة المحرك: %d (الأقصى)" % int(engine_torque_for(base_torque, level))
			return "قوة المحرك: %d إلى %d" % [int(engine_torque_for(base_torque, level)), int(engine_torque_for(base_torque, level + 1))]
		"fuel":
			if level >= MAX_LEVEL:
				return "سعة الخزان: %d (الأقصى)" % int(fuel_capacity_for(base_fuel, level))
			return "سعة الخزان: %d إلى %d" % [int(fuel_capacity_for(base_fuel, level)), int(fuel_capacity_for(base_fuel, level + 1))]
		"tires":
			if level >= MAX_LEVEL:
				return "التماسك: %.2f (الأقصى)" % tire_friction_for(base_friction, level)
			return "التماسك: %.2f إلى %.2f" % [
				tire_friction_for(base_friction, level),
				tire_friction_for(base_friction, level + 1)]
	return ""

static func effect_text(track: String, level: int) -> String:
	return effect_text_for(track, level, HiluxConfig.ENGINE_TORQUE, 100.0)
