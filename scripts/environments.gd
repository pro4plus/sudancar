# Stage 6 environment registry: the two drivable environments.
# "khartoum"  = شارع 15 الخرطوم (Stage 2, worn asphalt street)
# "omdurman" = سوق أم درمان (Stage 6, dusty market street)
# Same physics and terrain length in both — the environment is visuals
# only (background layers + road dressing). The selection is stored in
# save.cfg section "environment" (see SaveManager) and applied by
# TerrainGenerator when it builds the background.
class_name Environments
extends RefCounted

const KHARTOUM := "khartoum"
const OMDURMAN := "omdurman"
const IDS: Array[String] = [KHARTOUM, OMDURMAN, "nile", "desert"]
const NAMES := {
	KHARTOUM: "شارع 15 الخرطوم",
	OMDURMAN: "سوق أم درمان",
	"nile": "ضفاف النيل",
	"desert": "صحراء الشمال",
}

static func is_valid(env_id: String) -> bool:
	return env_id in IDS

static func name_for(env_id: String) -> String:
	if env_id in NAMES:
		return NAMES[env_id]
	return NAMES[KHARTOUM]
