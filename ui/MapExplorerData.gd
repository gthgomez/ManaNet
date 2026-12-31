extends RefCounted
## Pure presentation-model helpers for Map Explorer, difficulty selection,
## completion medals, route geometry metrics, and device-local preferences.
## Reads authoritative values from Maps, WaveDirector, Progression and TowerGuide.
## Never duplicates gameplay constants or modifies the campaign save schema.

const Maps := preload("res://data/maps.gd")
const Towers := preload("res://data/tower_types.gd")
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
	4: ["cannon", "frost", "archer"],
	5: ["mage", "lightning", "cannon"],
	6: ["sniper", "frost", "lightning"],
	7: ["archer", "sniper", "lightning"],
	8: ["cannon", "frost", "mage"],
	9: ["archer", "sniper", "mage"],
	10: ["lightning", "cannon", "frost"],
	11: ["sniper", "cannon", "lightning"],
}
const MAP_TAGS := {
	0: "Tactical · Tight bends",
	1: "Tactical · Parallel lanes",
	2: "Forgiving · Long route",
	3: "Demanding · Short route",
	4: "Tactical · Harbor piers",
	5: "Tactical · Foundry surges",
	6: "Demanding · Blackout grid",
	7: "Demanding · Elevated deck",
	8: "Tactical · Undergrid tunnel",
	9: "Tactical · Amp nodes",
	10: "Demanding · Fractured core",
	11: "Apex · Singularity gate",
}
const MAP_RECOMMEND_REASON := {
	0: "Balanced bends reward long sightlines and cross-lane fire.",
	1: "Double switchbacks let one defender hit the same wave twice.",
	2: "Best first district: long overlapping loops give time to react.",
	3: "Short run with bonus starting Credits — build your core early.",
	4: "Waterfront piers boost central dock defender range by +15%.",
	5: "Periodic Energy Surges boost all defender damage by +20%.",
	6: "Blackout grid limits non-detector range — overlap detection early.",
	7: "Elevated deck grants +150c bonus against faster incoming packs.",
	8: "Central subterranean tunnel conceals threats — place detectors at exits.",
	9: "Sacred amplification nodes grant +20% damage to nearby defenders.",
	10: "Unstable reactor awards +15% extra wave-clear Credits.",
	11: "Apex arena combines Energy Surges with a central Amp Node.",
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
		"show_overlays": false,
	}
	var path := _prefs_path()
	if not FileAccess.file_exists(path):
		return defaults
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return defaults
	var parser := JSON.new()
	var result := parser.parse(f.get_as_text())
	f.close()
	if result != OK:
		return defaults
	var parsed: Variant = parser.data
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
## Delegates directly to GameState.resolve_starting_conditions so preview
## values cannot diverge from the actual run.
static func starting_summary(map_id: int, mode: String, cfg: Dictionary) -> Dictionary:
	return GameState.resolve_starting_conditions(map_id, mode, cfg)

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
		var display := str(Towers.TOWER_TYPES.get(ttype, {}).get("name", ttype.capitalize()))
		if note != "":
			lines.append("%s — %s" % [display, note])
	return lines

## Dynamic ordered list of maps derived from data/maps.gd so adding districts
## never breaks gallery ordering or requires manual duplication.
static func ordered_map_ids() -> Array:
	var out: Array = []
	for id in MAP_ORDER:
		if id >= 0 and id < Maps.MAPS.size():
			out.append(id)
	for id in Maps.MAPS.size():
		if id not in out:
			out.append(id)
	return out

## Offer only cards that the Cyber-Deck can actually sell. The choice starter
## is reserved and Geomancer comes from defender mastery.
static func next_unlock_summary(profile: Dictionary, group := "") -> Dictionary:
	var banked := int(profile.get("banked_rp", 0))
	var unlocked: Array = profile.get("unlocked", [])
	var prog_data := preload("res://autoloads/Progression.gd")
	var candidates: Array = []
	for entry in prog_data.STARTING_TOWER_CHAIN:
		if entry[0] not in unlocked and entry[2] != "choice" and group in ["", "shop"]:
			candidates.append({"key": entry[0], "group": "shop", "label": entry[3], "cost": entry[1], "category": "Starter"})
			break
	for entry in prog_data.CONVENIENCE_UPGRADES:
		if entry[0] in unlocked or entry[0] == "unlock_geomancer" or group not in ["", "perks"]:
			continue
		if (entry[0] == "bonus_gold_10" and "bonus_gold_25" in unlocked) or (entry[0] == "bonus_life_1" and "bonus_life_2" in unlocked):
			continue
		candidates.append({"key": entry[0], "group": "perks", "label": entry[2], "cost": entry[1], "category": "Upgrade"})
	for entry in prog_data.MAP_MODIFIERS:
		if entry[0] not in unlocked and group in ["", "mods"]:
			candidates.append({"key": entry[0], "group": "mods", "label": entry[2], "cost": entry[1], "category": "Challenge"})
	if candidates.is_empty():
		return {"label": "All Shard upgrades owned", "cost": 0, "banked": banked, "ready": false, "progress": 1.0}
	candidates.sort_custom(func(a, b): return a.cost < b.cost)
	var pick: Dictionary = candidates[0]
	var cost: int = maxi(1, int(pick.cost))
	return {
		"key": str(pick.key),
		"group": str(pick.group),
		"label": str(pick.label),
		"cost": int(pick.cost),
		"category": str(pick.category),
		"banked": banked,
		"ready": banked >= int(pick.cost),
		"progress": clampf(float(banked) / float(cost), 0.0, 1.0),
	}
