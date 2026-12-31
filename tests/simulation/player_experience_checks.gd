extends SceneTree
## Regression checks for the Player Experience & Independent Discovery follow-up PR.

const Maps := preload("res://data/maps.gd")
const DistrictMech := preload("res://simulation/core/DistrictMechanics.gd")
const Intel := preload("res://ui/controllers/BattlefieldIntel.gd")
const Shortcuts := preload("res://ui/controllers/ShortcutGuide.gd")
const Insights := preload("res://ui/controllers/RunInsights.gd")

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % label)

func _init() -> void:
	# 1. Confirm independently discovered DistrictMechanics gap is fixed
	_check(is_equal_approx(DistrictMech.range_multiplier(4, Vector2(450, 320), false, []), 1.15),
		"Neon Harbor central dock gives +15% range")
	_check(is_equal_approx(DistrictMech.range_multiplier(4, Vector2(100, 100), false, []), 1.0),
		"Neon Harbor outer spot stays 1.0x range")
	_check(is_equal_approx(DistrictMech.range_multiplier(6, Vector2(200, 200), false, []), 0.88),
		"Blackout District penalizes isolated non-detector range to 0.88x")
	_check(is_equal_approx(DistrictMech.range_multiplier(6, Vector2(200, 200), true, []), 1.0),
		"Blackout District never penalizes stealth detectors")
	var det := Tower.new(Vector2(220, 200), "sniper", 99)
	_check(is_equal_approx(DistrictMech.range_multiplier(6, Vector2(200, 200), false, [det]), 1.0),
		"Blackout District lifts penalty inside detector halo")

	# 2. BattlefieldIntel surfaces live mechanics, links, instabilities, bosses
	var gs := GameState.new(Maps.MAPS[5].path, {"mode": "expert", "rng_seed": 12, "mana_network_enabled": true}, 5)
	gs.wave = 5
	var badges := Intel.status_badges(gs, 1000)
	_check("SURGE ACTIVE +20% DMG" in badges, "BattlefieldIntel shows active Crystal Foundry surge")
	_check("NET 0 LINKS" in badges, "BattlefieldIntel shows Mana Network link count")
	_check("BOSS: GATEKEEPER" in badges, "BattlefieldIntel flags boss wave")
	gs.dispose()
	# Verify Fractured Core badge formats cleanly without literal %c bug
	var fc_gs := GameState.new(Maps.MAPS[10].path, {"mode": "beginner", "rng_seed": 13}, 10)
	var fc_badges := Intel.status_badges(fc_gs, 0)
	_check("CORE +15% BONUS" in fc_badges, "BattlefieldIntel formats Fractured Core bonus cleanly")
	fc_gs.dispose()
	# Verify Mana Storm badge switches during storm disturbance window and surfaces before static district badges
	var ms_gs := GameState.new(Maps.MAPS[11].path, {"mode": "expert", "rng_seed": 14, "mana_network_enabled": true}, 11)
	ms_gs.endless = true
	ms_gs.entry_goal = 60
	ms_gs.wave = 61
	var ms_badges := Intel.status_badges(ms_gs, 11000)
	_check("STORM: LINKS DOWN" in ms_badges.slice(0, 2), "P2-8: Mana Storm appears in top 2 badges on Singularity Gate")
	_check("MANA STORM" in ms_badges.slice(0, 2), "P2-8: Endless instability appears in top 2 badges on Singularity Gate")
	ms_gs.dispose()

	# 3. ShortcutGuide returns well-formed accessible lines matching real shortcuts
	var lines := Shortcuts.format_lines()
	_check(lines.size() == 8 and lines[0].contains("1 – 6") and lines[2].contains("Space"), "ShortcutGuide formats all 8 real keyboard shortcuts")

	# 4. RunInsights gives evidence-backed post-run recommendations
	var lost_gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 3, "mana_network_enabled": true}, 0)
	lost_gs.gold = 250
	lost_gs.game_state = "game_over"
	lost_gs.stat_tower_kills_by_type["archer"] = 12
	lost_gs.first_leak = 4
	var insight := Insights.analyze(lost_gs)
	_check(str(insight.top_defender) == "Plasma Repeater" and int(insight.top_kills) == 12,
		"RunInsights identifies top defender accurately")
	_check((insight.recommendations as Array).size() >= 2,
		"RunInsights surfaces unspent Credits and first-leak recommendations")
	for kind in ["Practice", "Daily", "Challenge", "Sandbox"]:
		lost_gs.exercise = kind
		var tips := " ".join(Insights.analyze(lost_gs).recommendations)
		_check(tips.contains("Retry") and not tips.contains("next wave"),
			"%s suggests a replay for a single-wave defense" % kind)
	lost_gs.dispose()

	print("player_experience_checks: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
