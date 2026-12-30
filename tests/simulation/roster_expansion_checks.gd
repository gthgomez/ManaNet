extends SceneTree
## Behavioral regression suite for Assignment 45K: 12-defender roster expansion.
## Verifies discovery, assets, purchase, placement, distinct combat behavior,
## upgrades, Mana Network synergies, sale, save/restore, and stats for every
## new defender while confirming all 6 classic IDs remain intact.

const Maps := preload("res://data/maps.gd")
const Types := preload("res://data/tower_types.gd")
const Up := preload("res://data/upgrade_paths.gd")
const Guide := preload("res://ui/TowerGuide.gd")
const ManaNet := preload("res://simulation/core/ManaNetwork.gd")
const Snapshot := preload("res://simulation/core/RunSnapshot.gd")

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % label)

func _dummy(path: Array, pos: Vector2, hp: int = 5000) -> Enemy:
	var e := Enemy.new(path)
	e.pos = pos
	e.health = hp
	e.max_health = hp
	e.armor = 0.0
	e.shields = 0
	e.max_shields = 0
	return e

func _init() -> void:
	_test_roster_completeness()
	_test_conduit_mechanics()
	_test_prism_mechanics()
	_test_foundry_mechanics()
	_test_entropy_mechanics()
	_test_chrono_mechanics()
	_test_firewall_mechanics()
	_test_save_restore_all_new_defenders()
	print("roster_expansion_checks: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

func _test_roster_completeness() -> void:
	_check(Types.TOWER_TYPES_LIST.size() == 12, "45K: 12 defenders in TOWER_TYPES_LIST (got %d)" % Types.TOWER_TYPES_LIST.size())
	_check(Types.CORE_TYPES_LIST.size() == 6 and Types.TECH_TYPES_LIST.size() == 6, "45K: 6 Core + 6 Tech split")
	var svg_map := {
		"conduit": "res://assets/sprites/production/towers/mana_conduit.svg",
		"prism": "res://assets/sprites/production/towers/prism_array.svg",
		"foundry": "res://assets/sprites/production/towers/drone_foundry.svg",
		"entropy": "res://assets/sprites/production/towers/entropy_well.svg",
		"chrono": "res://assets/sprites/production/towers/chrono_anchor.svg",
		"firewall": "res://assets/sprites/production/towers/firewall_generator.svg",
	}
	for ttype in Types.TOWER_TYPES_LIST:
		_check(Types.TOWER_TYPES.has(ttype), "45K: %s in TOWER_TYPES" % ttype)
		_check(Up.UPGRADE_PATHS.has(ttype) and Up.UPGRADE_PATHS[ttype].size() == 3, "45K: %s has 3 upgrade paths" % ttype)
		_check(Guide.NOTES.has(ttype), "45K: %s has TowerGuide note" % ttype)
		if svg_map.has(ttype):
			_check(FileAccess.file_exists(svg_map[ttype]), "45K: %s SVG exists at %s" % [ttype, svg_map[ttype]])

func _test_conduit_mechanics() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 45, "mana_network_enabled": true}, 0)
	gs.gold = 3000
	var p1 := gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": Vector2(180, 220)}, 0)
	_check(bool(p1.success), "conduit test: placed archer")
	var base_cd: int = gs.towers[0].effective_cooldown()
	var p2 := gs.apply_action({"type": "place_tower", "tower_type": "conduit", "pos": Vector2(180, 150)}, 0)
	_check(bool(p2.success), "conduit test: placed conduit")
	var conduit: Tower = gs.towers[1]
	_check(gs.towers[0].effective_cooldown() < base_cd, "conduit: accelerates nearby ally cooldown (%d < %d)" % [gs.towers[0].effective_cooldown(), base_cd])
	_check(gs.network_links.size() == 1 and str(gs.network_links[0].synergy) == "conduit_relay", "conduit: creates conduit_relay Mana Network link")
	var e1 := _dummy(Maps.MAPS[0].path, Vector2(180, 200), 1000)
	var e2 := _dummy(Maps.MAPS[0].path, Vector2(210, 200), 1000)
	var projs: Array = []
	conduit.shoot(1000, [e1, e2], projs)
	_check(e1.health < 1000 and e2.health < 1000, "conduit: hits multiple targets in one pulse")
	gs.dispose()

func _test_prism_mechanics() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 46}, 0)
	gs.gold = 2000
	var prism := Tower.new(Vector2(180, 220), "prism", 1)
	prism.game_state = gs
	_check(prism.can_see_stealth(), "prism: detects stealth")
	var e1 := _dummy(Maps.MAPS[0].path, Vector2(220, 220), 1000)
	var e2 := _dummy(Maps.MAPS[0].path, Vector2(260, 220), 1000)
	gs.enemies = [e1, e2]
	gs.apply_hit(prism, e1, 40, 0)
	_check(e1.health < 1000 and e2.health < 1000, "prism: beam refracts to nearby second enemy")
	# Clears PrismGuardian resist
	var pg := Enemy.new(Maps.MAPS[0].path)
	pg.type_name = "PrismGuardian"
	pg.resist_type = "prism"
	pg.resist_until = 5000
	gs.apply_hit(prism, pg, 40, 1000)
	_check(pg.resist_until == 0, "prism: strips PrismGuardian resistance")
	prism.game_state = null
	gs.dispose()

func _test_foundry_mechanics() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 47}, 0)
	var f := Tower.new(Vector2(180, 220), "foundry", 2)
	f.game_state = gs
	f.tracker.path_levels["Top"] = 3
	f.tracker.path_levels["Middle"] = 2
	f.tracker.path_levels["Bottom"] = 1
	_check(f.multi_shot() == 3, "foundry: Swarm Bay L3 launches 3 interceptor drones")
	_check(is_equal_approx(f.armor_ignore(), 0.20), "foundry: Piercing Frames L2 ignores 20%% armor")
	var e := _dummy(Maps.MAPS[0].path, Vector2(220, 220), 1000)
	e.shields = 50
	gs.apply_hit(f, e, 25, 0)
	_check(e.disrupt_until > 0 and e.shields < 50, "foundry: EMP Micro-Pods disrupt and strip shields")
	f.game_state = null
	gs.dispose()

func _test_entropy_mechanics() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 48}, 0)
	var ent := Tower.new(Vector2(180, 220), "entropy", 3)
	ent.game_state = gs
	var e1 := _dummy(Maps.MAPS[0].path, Vector2(220, 220), 1000)
	var e2 := _dummy(Maps.MAPS[0].path, Vector2(250, 220), 1000)
	gs.enemies = [e1, e2]
	gs.apply_hit(ent, e1, 30, 0)
	_check(e1.chilled_until > 0 and e1.vulnerable_until > 0 and e1.vulnerable_mult > 1.1, "entropy: chills and exposes primary target")
	_check(e2.chilled_until > 0 and e2.health < 1000, "entropy: splashes vortex damage and chill to nearby enemy")
	ent.game_state = null
	gs.dispose()

func _test_chrono_mechanics() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 49}, 0)
	var ch := Tower.new(Vector2(180, 220), "chrono", 4)
	ch.game_state = gs
	_check(ch.can_see_stealth(), "chrono: detects stealth")
	_check(ch.freeze_duration_ms() > 0 and ch.teleport_chance() > 0.0, "chrono: provides stasis freeze and rewind")
	var e := _dummy(Maps.MAPS[0].path, Vector2(220, 220), 1000)
	gs.apply_hit(ch, e, 20, 0)
	_check(e.frozen_until > 0, "chrono: hit applies temporal stasis freeze")
	ch.game_state = null
	gs.dispose()

func _test_firewall_mechanics() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 50}, 0)
	var fw := Tower.new(Vector2(180, 220), "firewall", 5)
	fw.game_state = gs
	var e1 := _dummy(Maps.MAPS[0].path, Vector2(220, 220), 1000)
	var e2 := _dummy(Maps.MAPS[0].path, Vector2(240, 220), 1000)
	gs.enemies = [e1, e2]
	gs.apply_hit(fw, e1, 30, 0)
	_check(e1.burn_until > 0 and e1.burn_dps > 0, "firewall: ignites target with burn DoT")
	_check(e2.health < 1000, "firewall: splashes nearby enemy")
	fw.game_state = null
	gs.dispose()

func _test_save_restore_all_new_defenders() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 51, "run_id": "roster-45k", "mana_network_enabled": true}, 0)
	gs.gold = 5000
	var spots := [
		Vector2(100, 180), Vector2(180, 150), Vector2(180, 220),
		Vector2(350, 220), Vector2(350, 320), Vector2(540, 320),
	]
	for i in Types.TECH_TYPES_LIST.size():
		var ttype: String = Types.TECH_TYPES_LIST[i]
		var res := gs.apply_action({"type": "place_tower", "tower_type": ttype, "pos": spots[i]}, 0)
		_check(bool(res.get("success", false)), "45K save: placed %s" % ttype)
		_check(int(gs.stat_tower_use_by_type.get(ttype, 0)) == 1, "45K stats: recorded use for %s" % ttype)
	var rec := Snapshot.encode(gs)
	_check(not rec.is_empty(), "45K save: Snapshot encodes all 6 new defenders")
	var dec := Snapshot.decode(rec)
	_check(dec != null and dec.towers.size() == 6, "45K save: Snapshot restores all 6 new defenders")
	if dec != null:
		# Verify selling works cleanly
		var tid: int = dec.towers[0].id
		var sell := dec.apply_action({"type": "sell_tower", "tower_id": tid}, 0)
		_check(bool(sell.get("success", false)) and dec.towers.size() == 5, "45K sale: sells new defender cleanly")
		dec.dispose()
	gs.dispose()
