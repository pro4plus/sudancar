# Stage 3 save manager: best distance + total coins persist in user://save.cfg.
# Banking rule (documented choice): coins collected in a run are banked to
# the total when the run ENDS — game over, manual restart (إعادة / R), or
# quitting to the menu. Best distance is updated on game over only.
class_name SaveManager
extends RefCounted

const SAVE_PATH := "user://save.cfg"

var best_distance_m := 0.0
var total_coins := 0
var environment_records: Dictionary = {}
# Stage 4 upgrade levels (0..5 each), section "upgrades". Old saves without
# the section load as 0 (stock) — the progress section is untouched.
var engine_level := 0
var fuel_level := 0
var tires_level := 0
# Stage 5 vehicles, section "vehicles". Old saves load as Hilux owned +
# selected (the Hilux was the only vehicle before). "hilux" is always owned.
var selected_vehicle := "hilux"
var owned_vehicles: Array = ["hilux"]
# Stage 6 environment, section "environment". Old saves load as Khartoum
# (the only environment before). Validated against Environments.
var selected_environment := Environments.KHARTOUM
# Stage 7 audio, section "audio". Old saves load as sound ON, full volume.
var muted := false
var volume := 1.0
# SOLVE (2026-12-07): camera, section "camera" (merged from the
# redesign). Old saves load as the port's base zoom 1.0. Clamped to the
# port's zoom range 0.55..1.8 (the redesign used 0.9..1.8).
var camera_zoom := 1.0

func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	var err: int = cfg.load(SAVE_PATH)
	if err != OK:
		best_distance_m = 0.0
		total_coins = 0
		environment_records = {}
		engine_level = 0
		fuel_level = 0
		tires_level = 0
		selected_vehicle = "hilux"
		owned_vehicles = ["hilux"]
		selected_environment = Environments.KHARTOUM
		muted = false
		volume = 1.0
		camera_zoom = 1.0
		return
	best_distance_m = float(cfg.get_value("progress", "best_distance_m", 0.0))
	total_coins = int(cfg.get_value("progress", "total_coins", 0))
	var records = cfg.get_value("progress", "environment_records", {})
	environment_records = records if records is Dictionary else {}
	engine_level = clampi(int(cfg.get_value("upgrades", "engine_level", 0)), 0, Upgrades.MAX_LEVEL)
	fuel_level = clampi(int(cfg.get_value("upgrades", "fuel_level", 0)), 0, Upgrades.MAX_LEVEL)
	tires_level = clampi(int(cfg.get_value("upgrades", "tires_level", 0)), 0, Upgrades.MAX_LEVEL)
	selected_vehicle = str(cfg.get_value("vehicles", "selected_vehicle", "hilux"))
	if not Vehicles.is_valid(selected_vehicle):
		selected_vehicle = "hilux"
	owned_vehicles = Array(cfg.get_value("vehicles", "owned_vehicles", ["hilux"]))
	owned_vehicles = owned_vehicles.filter(func(v) -> bool: return Vehicles.is_valid(str(v)))
	if "hilux" not in owned_vehicles:
		owned_vehicles.append("hilux")
	selected_environment = str(cfg.get_value("environment", "selected_environment", Environments.KHARTOUM))
	if not Environments.is_valid(selected_environment):
		selected_environment = Environments.KHARTOUM
	muted = bool(cfg.get_value("audio", "muted", false))
	volume = clampf(float(cfg.get_value("audio", "volume", 1.0)), 0.0, 1.0)
	camera_zoom = clampf(float(cfg.get_value("camera", "zoom", 1.0)), 0.55, 1.8)
	# Stage 6: while TEST_UNLOCK_ALL is on, a selected-but-unowned
	# vehicle is legal (the unlock bypasses purchase) — do not reset it
	# to the Hilux on load, or the unlock could never survive a restart.
	# With the flag off, the old rule applies again.
	if selected_vehicle not in owned_vehicles and not Vehicles.TEST_UNLOCK_ALL:
		selected_vehicle = "hilux"

func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best_distance_m", best_distance_m)
	cfg.set_value("progress", "total_coins", total_coins)
	cfg.set_value("progress", "environment_records", environment_records)
	cfg.set_value("upgrades", "engine_level", engine_level)
	cfg.set_value("upgrades", "fuel_level", fuel_level)
	cfg.set_value("upgrades", "tires_level", tires_level)
	cfg.set_value("vehicles", "selected_vehicle", selected_vehicle)
	cfg.set_value("vehicles", "owned_vehicles", owned_vehicles)
	cfg.set_value("environment", "selected_environment", selected_environment)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("camera", "zoom", camera_zoom)
	cfg.save(SAVE_PATH)
