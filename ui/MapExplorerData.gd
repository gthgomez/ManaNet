extends RefCounted
## Pure presentation-model helpers for Map Explorer, difficulty selection,
## completion medals, route geometry metrics, and device-local preferences.
## Reads authoritative values from Maps, WaveDirector, Progression and TowerGuide.
## Never duplicates gameplay constants or modifies the campaign save schema.

const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const TowerGuide := preload("res://ui/TowerGuide.gd")

const DIFFICULTY_ORDER := ["beginner", "standard", "hard", "expert"]
const DIFFICULTY_LABEL := {
	"beginner": "Beginner",
	"standard": "Standard",
	"hard": "Hard",
	"expert": "Expert",
}
const DIFFICULTY_SHORT := {
	"beginner": "B",
	"standard": "S",
	"hard": "H",
	"expert": "E",
}
const DIFFICULTY_RANK := {
	"beginner": "Bronze",
	"standard": "Silver",
	"hard": "Gold",
	"expert": "Platinum",
}
const DIFFICULTY_DESC := {
	"beginner": "Opening sector breach. Learn the lane and secure Wave 15.",
	"standard": "Full mid-campaign pressure with splitters, healers and shields.",
	"hard": "Extended assault introducing modified formations and elites.",
	"expert": "Complete 60-wave campaign culminating in The Singularity.",
}
const COMPLEXITY_LABEL := {
	1: "LOW",
	2: "MODERATE",
	3: "HIGH",
}
const COMPLEXITY_HINT := {
	1: "Long overlapping loops reward central defenders.",
	2: "Switchback lanes create strong multi-pass corners.",
	3: "Tight turns or a short run demand early coverage.",
}
const MAP_ROLES := {
	0: ["sniper", "archer", "frost"],
	1: ["cannon", "frost", "lightning"],
	2: ["archer", "mage", "sniper"],
	3: ["lightning", "frost", "cannon"],
}
const MAP_TAGS := {
	0: "Multi-Bend Corridor",
	1: "Double Switchback",
	2: "Concentric Loop",
	3: "Short Approach",
}
const MAP_ORDER := [2, 1, 0, 3]

## Preferences file lives beside the active profile when MANANET_PROFILE_PATH is set
## so automated tests remain fully isolated from the player's device file.
static func _prefs_path() -> String:
	var override := OS.get_environment("MANANET_PROFILE_PATH")
	if override != "":
		return override.get_base_dir().path_join("map_preferences.json")
	return "user://map_preferences.json"

static func load_prefs() -> Dictionary:
	var defaults := {
		"favorites": [],
		"last_map_id": -1,
		"last_mode": "beginner",
		"recent_maps": [],
		"show_overlays": true,
	}
	var path := _prefs_path()
	if not FileAccess.file_exists(path):
		return defaults
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return defaults
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary:
		return defaults
	var favs := []
	if parsed.get("favorites") is Array:
		for v in parsed["favorites"]:
			var id := int(v)
			if id >= 0 and id < Maps.MAPS.size() and id not in favs:
				favs.append(id)
	defaults.favorites = favs
	var last_id := int(parsed.get("last_map_id", -1))
	defaults.last_map_id = last_id if last_id >= 0 and last_id < Maps.MAPS.size() else -1
	var mode := str(parsed.get("last_mode", "beginner"))
	defaults.last_mode = mode if Director.GOALS.has(mode) else "beginner"
	var recent := []
	if parsed.get("recent_maps") is Array:
		for v in parsed["recent_maps"]:
			var rid := int(v)
			if rid >= 0 and rid < Maps.MAPS.size() and rid not in recent:
				recent.append(rid)
	defaults.recent_maps = recent.slice(0, 4)
	if parsed.get("show_overlays") is bool:
		defaults.show_overlays = parsed["show_overlays"]
	return defaults

static func save_prefs(prefs: Dictionary) -> bool:
	var path := _prefs_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(prefs, "\t"))
	f.flush()
	var err := f.get_error()
	f.close()
	return err == OK

static func toggle_favorite(map_id: int) -> bool:
	var prefs := load_prefs()
	var favs: Array = prefs.favorites
	var now_fav := false
	if map_id in favs:
		favs.erase(map_id)
	else:
		favs.append(map_id)
		now_fav = true
	prefs.favorites = favs
	save_prefs(prefs)
	return now_fav

static func is_favorite(map_id: int, prefs: Dictionary = {}) -> bool:
	var p := load_prefs() if prefs.is_empty() else prefs
	return map_id in p.get("favorites", [])

static func remember_selection(map_id: int, mode: String) -> void:
	if map_id < 0 or map_id >= Maps.MAPS.size() or not Director.GOALS.has(mode):
		return
	var prefs := load_prefs()
	prefs.last_map_id = map_id
	prefs.last_mode = mode
	var recent: Array = prefs.recent_maps
	recent.erase(map_id)
	recent.push_front(map_id)
	prefs.recent_maps = recent.slice(0, 4)
	save_prefs(prefs)

static func set_overlay_pref(enabled: bool) -> void:
	var prefs := load_prefs()
	prefs.show_overlays = enabled
	save_prefs(prefs)

## Authoritative progression summary for a single map derived from profile.records
## and profile.run_history (never fabricates historical stats).
static func map_progress(profile: Dictionary, map_id: int) -> Dictionary:
	var medals := {
		"beginner": false,
		"standard": false,
		"hard": false,
		"expert": false,
	}
	var best_by_mode := {
		"beginner": 0,
		"standard": 0,
		"hard": 0,
		"expert": 0,
	}
	var best_wave := 0
	var endless_best := 0
	var records: Dictionary = profile.get("records", {})
	var prefix := "%d/" % map_id
	for key in records:
		var ks := str(key)
		if not ks.begins_with(prefix):
			continue
		var bits := ks.split("/")
		if bits.size() < 3:
			continue
		var mode := bits[1]
		if not Director.GOALS.has(mode):
			continue
		var waves := int(records[key])
		best_wave = maxi(best_wave, waves)
		best_by_mode[mode] = maxi(int(best_by_mode[mode]), waves)
		if waves >= int(Director.GOALS[mode]):
			medals[mode] = true
		if bits[2] == "endless":
			endless_best = maxi(endless_best, waves)
	var earned_count := 0
	for m in DIFFICULTY_ORDER:
		if medals[m]:
			earned_count += 1
	var runs := 0
	var wins := 0
	for entry in profile.get("run_history", []):
		if entry is Dictionary and int(entry.get("map_id", -1)) == map_id:
			runs += 1
			if bool(entry.get("won", false)):
				wins += 1
	return {
		"medals": medals,
		"earned_count": earned_count,
		"mastered": earned_count == DIFFICULTY_ORDER.size(),
		"best_by_mode": best_by_mode,
		"best_wave": best_wave,
		"endless_best": endless_best,
		"has_endless": endless_best > 0,
		"runs": runs,
		"wins": wins,
	}

## Compute objective geometry characteristics from the canonical path array.
static func route_metrics(map_def: Dictionary) -> Dictionary:
	var path: Array = map_def.get("path", [])
	var length := 0.0
	var turns := 0
	var prev_dir := Vector2.ZERO
	for i in range(1, path.size()):
		var seg: Vector2 = path[i] - path[i - 1]
		var seg_len := seg.length()
		if seg_len < 0.001:
			continue
		length += seg_len
		var dir := seg / seg_len
		if prev_dir != Vector2.ZERO and prev_dir.dot(dir) < 0.94:
			turns += 1
		prev_dir = dir
	var speed_label := "Short" if length < 1350.0 else ("Standard" if length < 2200.0 else "Long")
	return {
		"length_px": roundi(length),
		"turns": turns,
		"length_label": speed_label,
		"deployment_bonus": int(map_def.get("deployment_bonus", 0)),
	}

## Authoritative starting resources for a map + mode + active run_config.
static func starting_summary(map_id: int, mode: String, cfg: Dictionary) -> Dictionary:
	var map_def: Dictionary = Maps.MAPS[map_id]
	var extra_gold := int(cfg.get("extra_gold", 0))
	var deploy_bonus := int(map_def.get("deployment_bonus", 0))
	var start_gold := maxi(0, 300 + extra_gold + deploy_bonus)
	var lives_override := int(cfg.get("starting_lives_override", -1))
	var extra_lives := int(cfg.get("extra_lives", 0))
	var base_lives := int(Director.LIVES.get(mode, 10))
	var start_lives := lives_override if lives_override >= 0 else (base_lives + extra_lives)
	var goal_waves := int(Director.GOALS.get(mode, 15))
	var rp_mult := float(cfg.get("rp_mult", 1.0))
	return {
		"gold": start_gold,
		"base_gold": 300,
		"deployment_bonus": deploy_bonus,
		"extra_gold": extra_gold,
		"lives": start_lives,
		"base_lives": base_lives,
		"lives_override": lives_override >= 0,
		"waves": goal_waves,
		"rp_mult": rp_mult,
		"enemy_hp_mult": float(cfg.get("hp_mult_enemies", 1.0)),
		"enemy_speed_mult": float(cfg.get("speed_mult_enemies", 1.0)),
		"kill_reward_mult": float(cfg.get("kill_reward_mult", 1.0)),
		"wave_bonus_mult": float(cfg.get("wave_bonus_mult", 1.0)),
		"sell_disabled": bool(cfg.get("sell_disabled", false)),
		"disabled_towers": cfg.get("disabled_towers", []),
		"starting_tower": str(cfg.get("starting_tower_type", "")),
	}

## Saved-run descriptor derived from Progression.checkpoint(), or {} if none.
static func checkpoint_info(saved: Dictionary) -> Dictionary:
	if saved.is_empty():
		return {}
	var map_id := int(saved.get("map", -1))
	if map_id < 0 or map_id >= Maps.MAPS.size():
		return {}
	var mode := str(saved.get("mode", "beginner"))
	var wave := int(saved.get("wave", 0))
	var is_won := str(saved.get("checkpoint", "")).ends_with("/won")
	var is_endless := bool(saved.get("endless", false))
	var goal := int(saved.get("goal", Director.GOALS.get(mode, 15)))
	return {
		"map_id": map_id,
		"map_name": str(Maps.MAPS[map_id].name),
		"mode": mode,
		"wave": wave,
		"goal": goal,
		"is_won": is_won,
		"is_endless": is_endless,
		"resume_kind": "endless" if (is_won and wave == Director.CHAPTERS.back() and not is_endless) else "next",
		"label": "Victory · W%d" % wave if is_won else ("Endless · W%d" % wave if is_endless else "Wave %d" % wave),
	}

static func recommended_intel(map_id: int) -> Array[String]:
	var roles: Array = MAP_ROLES.get(map_id, ["archer", "frost", "cannon"])
	var lines: Array[String] = []
	for ttype in roles:
		var note := str(TowerGuide.NOTES.get(ttype, ""))
		if note != "":
			lines.append("%s — %s" % [ttype.capitalize(), note])
	return lines
