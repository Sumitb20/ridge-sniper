extends Node
## Global career state, settings, quality presets, and save/load for Ridge Sniper.

signal settings_changed
signal profile_changed

const SAVE_PATH := "user://profile.cfg"

enum Quality { LOW = 0, MEDIUM = 1, HIGH = 2 }

var current_world_id: int = 0
var quality: int = Quality.MEDIUM
var mouse_sensitivity: float = 0.0024
var touch_sensitivity: float = 0.0042
var force_touch_controls: bool = false
var sound_enabled: bool = true

# Career progression
var credits: int = 0
var xp: int = 0
var best_scores: Dictionary = {}
var best_stars: Dictionary = {}
var unlocked_worlds: int = 1
var upgrades: Dictionary = {}

const UPGRADE_DEFS: Array[Dictionary] = [
	{"id": "damage", "name": "Rifle Damage", "desc": "+15% weapon damage per level", "cost": 120, "max": 5},
	{"id": "scope", "name": "High-Zoom Scope", "desc": "Unlocks tighter 12x zoom mode", "cost": 150, "max": 2},
	{"id": "mag", "name": "Extended Magazine", "desc": "+1 sniper / +4 carbine rounds per level", "cost": 110, "max": 4},
	{"id": "reload", "name": "Fast Reload", "desc": "12% faster reload per level", "cost": 100, "max": 4},
	{"id": "health", "name": "Toughness", "desc": "+20 max health per level", "cost": 100, "max": 5},
	{"id": "armour", "name": "Armour Vest", "desc": "+15 starting armour per level", "cost": 110, "max": 4},
	{"id": "grenades", "name": "Grenade Pouch", "desc": "+1 starting grenade per level", "cost": 90, "max": 4},
	{"id": "medkits", "name": "Field Medic", "desc": "+1 starting medkit per level", "cost": 90, "max": 4},
	{"id": "missiles", "name": "Missile Rack", "desc": "+1 starting missile per level", "cost": 140, "max": 4},
]

func get_upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))

func get_upgrade_cost(id: String) -> int:
	for d in UPGRADE_DEFS:
		if String(d["id"]) == id:
			var lvl := get_upgrade_level(id)
			return int(d["cost"]) * (lvl + 1)
	return 999999

func buy_upgrade(id: String) -> bool:
	for d in UPGRADE_DEFS:
		if String(d["id"]) == id:
			var lvl := get_upgrade_level(id)
			var max_lvl := int(d["max"])
			var cost := int(d["cost"]) * (lvl + 1)
			if lvl >= max_lvl or credits < cost:
				return false
			credits -= cost
			upgrades[id] = lvl + 1
			save_profile()
			profile_changed.emit()
			return true
	return false

func _ready() -> void:
	load_profile()
	# Auto-enable touch controls on Android/iOS
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		force_touch_controls = true
		quality = clampi(quality, Quality.LOW, Quality.MEDIUM)

func is_touch_active() -> bool:
	return force_touch_controls or DisplayServer.is_touchscreen_available()

func get_rank() -> int:
	return mini(30, 1 + int(xp / 250))

func get_rank_title() -> String:
	var titles: Array[String] = [
		"Recruit", "Scout", "Marksman", "Sharpshooter", "Sniper",
		"Ranger", "Phantom", "Warden", "Vanguard", "Ghost"
	]
	var idx: int = clampi(int((get_rank() - 1) / 3), 0, titles.size() - 1)
	return "%s %d" % [titles[idx], get_rank()]

func record_mission_result(world_id: int, score: int, stars: int, won: bool) -> void:
	var earned_xp: int = int(score / 10) + (200 if won else 40)
	var earned_credits: int = int(score / 20) + (stars * 50 if won else 0)
	xp += earned_xp
	credits += earned_credits
	var key := str(world_id)
	best_scores[key] = maxi(int(best_scores.get(key, 0)), score)
	best_stars[key] = maxi(int(best_stars.get(key, 0)), stars)
	if won and world_id + 1 >= unlocked_worlds:
		unlocked_worlds = mini(7, world_id + 2)
	save_profile()
	profile_changed.emit()

func set_quality(q: int) -> void:
	quality = clampi(q, Quality.LOW, Quality.HIGH)
	save_profile()
	settings_changed.emit()

func save_profile() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "touch_sensitivity", touch_sensitivity)
	cfg.set_value("settings", "force_touch", force_touch_controls)
	cfg.set_value("settings", "sound_enabled", sound_enabled)
	cfg.set_value("career", "credits", credits)
	cfg.set_value("career", "xp", xp)
	cfg.set_value("career", "unlocked_worlds", unlocked_worlds)
	cfg.set_value("career", "best_scores", best_scores)
	cfg.set_value("career", "best_stars", best_stars)
	cfg.set_value("career", "upgrades", upgrades)
	cfg.save(SAVE_PATH)

func load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	quality = int(cfg.get_value("settings", "quality", Quality.MEDIUM))
	mouse_sensitivity = float(cfg.get_value("settings", "mouse_sensitivity", 0.0024))
	touch_sensitivity = float(cfg.get_value("settings", "touch_sensitivity", 0.0042))
	force_touch_controls = bool(cfg.get_value("settings", "force_touch", false))
	sound_enabled = bool(cfg.get_value("settings", "sound_enabled", true))
	credits = int(cfg.get_value("career", "credits", 0))
	xp = int(cfg.get_value("career", "xp", 0))
	unlocked_worlds = int(cfg.get_value("career", "unlocked_worlds", 1))
	best_scores = cfg.get_value("career", "best_scores", {})
	best_stars = cfg.get_value("career", "best_stars", {})
	upgrades = cfg.get_value("career", "upgrades", {})

func reset_career() -> void:
	credits = 0
	xp = 0
	best_scores = {}
	best_stars = {}
	upgrades = {}
	unlocked_worlds = 1
	save_profile()
	profile_changed.emit()

