# Stage 5 vehicle registry: every drivable vehicle, its config file, Arabic
# name, price in banknotes (0 = owned from the start) and a short line.
# Upgrades stay SHARED per account (decision, Stage 5): a bought engine /
# fuel / tires level applies to whichever vehicle is selected.
class_name Vehicles
extends RefCounted

# Stage 6 — TEST UNLOCK: while this is true, ALL vehicles are selectable
# in the garage WITHOUT purchase (prices stay visible on the cards, but
# buying is bypassed). Set it back to false to restore purchase gating —
# the save file is never touched by the unlock (owned_vehicles stays as
# saved), so flipping the flag restores the old behaviour exactly.
const TEST_UNLOCK_ALL := true

# Stage 5C: nine vehicles — the Hilux family first (81 is the original,
# renamed from "هايلوكس أبيض"; 80/82/83 are the new model-year variants),
# then the 84 (PDF 2026-12-06, ninth PDF vehicle), the vans, Rosa and lorry.
# The donkey cart was deleted 2026-12-06 (PDF order: use only the nine PDF
# vehicles); an old save with the cart selected falls back to the Hilux 81
# via is_valid() in save_manager.gd.
const IDS := ["hilux", "hilux80", "hilux82", "hilux83", "hilux84", "hyundai", "bluevan", "rosa", "lorry"]

static func is_valid(vehicle_id: String) -> bool:
	return vehicle_id in IDS

static func config_for(vehicle_id: String):
	match vehicle_id:
		"hilux80":
			return Hilux80Config
		"hilux82":
			return Hilux82Config
		"hilux83":
			return Hilux83Config
		"hyundai":
			return HyundaiConfig
		"bluevan":
			return BluevanConfig
		"rosa":
			return RosaConfig
		"hilux84":
			return Hilux84Config
		"lorry":
			return LorryConfig
		_:
			return HiluxConfig

# FIXES4 (2026-12-06) — vehicle NAME corrections (labels only): the
# user confirmed the model years were wrong on four Hilux slots and
# the two vans carry Sudanese names. IDs, slots, sprites, physics and
# prices are UNCHANGED — only the display strings below move. The
# save stores the vehicle ID, never the name, so old saves are
# unaffected (see FIXES4_PHYSICS_NOTES.md for the compatibility test).
#   hilux80 slot -> "هايلوكس 82" | hilux82 slot -> "هايلوكس 83"
#   hilux83 slot -> "هايلوكس 80" | hilux84 slot -> "هايلوكس 2005"
#   hyundai -> "كريز" (Hyundai Grace) | bluevan -> "أمجاد"
#   hilux (81), rosa, lorry were already correct.
static func name_for(vehicle_id: String) -> String:
	match vehicle_id:
		"hilux80":
			return "هايلوكس 82"
		"hilux82":
			return "هايلوكس 83"
		"hilux83":
			return "هايلوكس 80"
		"hyundai":
			return "كريز"
		"bluevan":
			return "أمجاد"
		"rosa":
			return "روزا"
		"hilux84":
			return "هايلوكس 2005"
		"lorry":
			return "لوري"
		_:
			return "هايلوكس 81"

static func price_for(vehicle_id: String) -> int:
	match vehicle_id:
		"hilux80":
			return 1200
		"hilux82":
			return 1600
		"hilux83":
			return 2000
		"hyundai":
			return 500
		"bluevan":
			return 1000
		"rosa":
			return 1500
		"hilux84":
			return 2400
		"lorry":
			return 2000
		_:
			return 0

static func desc_for(vehicle_id: String) -> String:
	# Kept to one short phrase: the card's content minimum (thumb +
	# texts + button + margins) must stay under the 400 px card width,
	# and the longer two-part descriptions overflowed the third card.
	match vehicle_id:
		"hilux80":
			return "كريمي بسنوركل"
		"hilux82":
			return "خطوط برتقالية"
		"hilux83":
			return "خطوط حمراء"
		"hyundai":
			return "فان عائلي ثقيل"
		"bluevan":
			return "فان صغير اقتصادي"
		"rosa":
			return "حافلة ركاب كبيرة"
		"hilux84":
			return "خطوط حمراء متعرجة"
		"lorry":
			return "لوري قديم ثقيل"
		_:
			return "خفيف ورشيق: الأسرع"
