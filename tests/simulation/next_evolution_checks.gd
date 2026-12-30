extends SceneTree
## Focused regression suite for ManaNet Next Evolution systems:
## - Glass Cannon difficulty-aware Integrity penalty across all modes & perks
## - Separated economic accounting & backward-compatible stat_gold_earned
## - RunSnapshot compatibility & Mana Network link recomputation
## - Mana Network determinism, bounded degree, synergy multipliers, undo/sell
## - 8-district Map Expansion metadata & valid placement geometry
## - Endless instabilities (waves > 60)
## - Canonical 12-boss briefing & next-unlock summary

const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const ManaNet := preload("res://simulation/core/ManaNetwork.gd")
const Snapshot := preload("res://simulation/core/RunSnapshot.gd")
const ExplorerData := preload("res://ui/MapExplorerData.gd")
const Brand := preload("res://ui/theme/BrandCopy.gd")

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % label)

func _init() -> void:
	_test_glass_cannon_matrix()
	_test_economy_accounting()
	_test_mana_network()
	_test_map_expansion()
	_test_endless_instabilities()
	_test_legendary_protocols()
	_test_boss_briefings()
	_test_placement_advisor_and_plan()
	_test_onboarding_tracker()
	_test_story_and_breach_compare()
	_test_next_unlock()
	_test_snapshot_compat()
	print("next_evolution_checks: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

func _test_glass_cannon_matrix() -> void:
	var modes := ["beginner", "standard", "hard", "expert"]
	for mode in modes:
		for extra in [0, 1, 2]:
			var base_cfg := {"extra_lives": extra}
			var gc_cfg := {"extra_lives": extra, "lives_penalty": 2}
			var base_s := GameState.resolve_starting_conditions(0, mode, base_cfg)
			var gc_s := GameState.resolve_starting_conditions(0, mode, gc_cfg)
			var expected := maxi(1, int(base_s.lives) - 2)
			_check(int(gc_s.lives) == expected, "Glass Cannon %s +%d => %d (got %d)" % [mode, extra, expected, int(gc_s.lives)])
			_check(int(gc_s.lives) < int(base_s.lives), "Glass Cannon %s +%d strictly lower than base" % [mode, extra])
	# Verify Progression.exercise_config emits lives_penalty=2 for mod_glass_cannon
	var prog = preload("res://autoloads/Progression.gd").new()
	var cfg: Dictionary = prog.exercise_config(["mod_glass_cannon"])
	_check(int(cfg.get("lives_penalty", 0)) == 2, "exercise_config(mod_glass_cannon) sets lives_penalty=2")
	_check(int(cfg.get("starting_lives_override", -1)) == -1, "mod_glass_cannon no longer hard-overrides lives to 5")
	prog.free()

func _test_economy_accounting() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 42}, 0)
	_check(gs.stat_starting_gold == 300, "stat_starting_gold initialized to 300")
	_check(gs.earned_credits() == 0, "earned_credits starts at 0 (excludes starting gold)")
	_check(gs.stat_gold_earned == 300, "stat_gold_earned stays backward-compatible total pool")
	# Place a defender
	var pos := Vector2(180, 220)
	var place := gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": pos}, 0)
	_check(place.get("success", false), "place archer succeeds for economy test")
	_check(gs.stat_gold_spent == 80, "stat_gold_spent records 80 after placing archer")
	# Undo placement cleanly reverses spent gold without inflating refunds
	var undo := gs.apply_action({"type": "undo_placement"}, 0)
	_check(undo.get("success", false), "undo_placement succeeds")
	_check(gs.stat_gold_refunded == 0, "undo_placement leaves stat_gold_refunded at 0")
	_check(gs.stat_gold_spent == 0, "stat_gold_spent resets to 0 on undo")
	var eco_undo := gs.economy_summary()
	_check(int(eco_undo.remaining) == int(eco_undo.starting) + int(eco_undo.earned) - int(eco_undo.spent) + int(eco_undo.refunded), "ledger balances after undo")
	# Re-place and sell
	gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": pos}, 0)
	var tid: int = gs.towers[0].id
	var sell := gs.apply_action({"type": "sell_tower", "tower_id": tid}, 0)
	_check(sell.get("success", false), "sell_tower succeeds")
	_check(gs.stat_gold_refunded == int(sell.get("value", 0)), "stat_gold_refunded records sell value")
	# Windfall patch card increments patch income
	gs._apply_wave_shop_card("windfall", 0)
	_check(gs.stat_patch_gold > 0, "windfall increments stat_patch_gold")
	_check(gs.earned_credits() == gs.stat_patch_gold, "earned_credits equals patch income")
	var eco := gs.economy_summary()
	_check(int(eco.starting) == 300 and int(eco.earned) == gs.stat_patch_gold, "economy_summary matches fields")
	_check(int(eco.remaining) == int(eco.starting) + int(eco.earned) - int(eco.spent) + int(eco.refunded), "ledger balances after sell and windfall")
	gs.dispose()

func _test_mana_network() -> void:
	# Symmetric pair lookup
	_check(not ManaNet.describe_pair("frost", "lightning").is_empty(), "frost+lightning synergy exists")
	_check(ManaNet.describe_pair("frost", "lightning").id == ManaNet.describe_pair("lightning", "frost").id, "pair lookup symmetric")
	_check(ManaNet.describe_pair("archer", "sniper").is_empty(), "unrelated pair has no synergy")
	# Multipliers
	_check(is_equal_approx(ManaNet.damage_multiplier(["conductive_chill"], true, "lightning"), 1.15), "conductive_chill +15% on chilled")
	_check(is_equal_approx(ManaNet.damage_multiplier(["conductive_chill"], false, "lightning"), 1.0), "conductive_chill 1.0 on unchilled")
	_check(is_equal_approx(ManaNet.damage_multiplier(["thermal_shock"], true, "cannon"), 1.12), "thermal_shock +12% on chilled")
	_check(is_equal_approx(ManaNet.damage_multiplier(["overcharge"], false, "archer"), 1.10), "overcharge +10% always")
	_check(is_equal_approx(ManaNet.armor_ignore_bonus(["arc_residue"], "mage"), 0.10), "arc_residue +10% armor ignore")
	# Classic Defense leaves links empty
	var classic := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 7, "mana_network_enabled": false}, 0)
	classic.gold = 2000
	classic.apply_action({"type": "place_tower", "tower_type": "frost", "pos": Vector2(180, 220)}, 0)
	classic.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(230, 220)}, 0)
	_check(classic.network_links.is_empty(), "Classic Defense keeps network_links empty")
	classic.dispose()
	# Enabled Mana Network creates bounded deterministic links & cleans up on sell/undo
	var net := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 7, "mana_network_enabled": true}, 0)
	net.gold = 2000
	net.apply_action({"type": "place_tower", "tower_type": "frost", "pos": Vector2(180, 220)}, 0)
	net.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(120, 220)}, 0)
	net.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(180, 170)}, 0)
	net.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(230, 220)}, 0)
	var frost_id: int = net.towers[0].id
	var frost_degree := 0
	for l in net.network_links:
		if l.a == frost_id or l.b == frost_id:
			frost_degree += 1
	_check(frost_degree == ManaNet.MAX_LINKS_PER_TOWER, "ManaNetwork enforces MAX_LINKS_PER_TOWER=2 (got %d)" % frost_degree)
	net.apply_action({"type": "sell_tower", "tower_id": frost_id}, 0)
	_check(net.network_links.is_empty(), "selling hub defender clears stale links")
	# Arc Residue ignores +10% armor for that hit without permanently shredding target.armor
	var arc_gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 12, "mana_network_enabled": true}, 0)
	arc_gs.gold = 2000
	var mp := arc_gs.apply_action({"type": "place_tower", "tower_type": "mage", "pos": Vector2(120, 220)}, 0)
	var cp := arc_gs.apply_action({"type": "place_tower", "tower_type": "cannon", "pos": Vector2(180, 220)}, 0)
	_check(mp.get("success", false) and cp.get("success", false), "arc_residue test placed mage and cannon")
	var mage_t: Tower = arc_gs.towers[0]
	var armored := Enemy.ArmoredTank.new(Maps.MAPS[0].path)
	armored.armor = 0.40
	armored.shields = 0
	armored.max_shields = 0
	armored.health = 500
	armored.max_health = 500
	arc_gs.apply_hit(mage_t, armored, 100, 0)
	_check(is_equal_approx(armored.armor, 0.40), "arc_residue ignores armor for hit without permanent shred (got %.2f)" % armored.armor)
	_check(armored.health == 430, "arc_residue hit deals 70 dmg through 30%% effective armor (got hp %d)" % armored.health)
	arc_gs.dispose()
	net.dispose()

func _test_map_expansion() -> void:
	const DistrictMech := preload("res://simulation/core/DistrictMechanics.gd")
	_check(Maps.MAPS.size() == 12, "MAPS roster expanded to 12 districts (got %d)" % Maps.MAPS.size())
	var ordered := ExplorerData.ordered_map_ids()
	_check(ordered.size() == Maps.MAPS.size(), "ordered_map_ids includes all %d maps" % Maps.MAPS.size())
	for id in Maps.MAPS.size():
		var m: Dictionary = Maps.MAPS[id]
		_check(int(m.id) == id, "map %d id matches index" % id)
		_check((m.path as Array).size() >= 2, "map %d has valid path" % id)
		_check(ExplorerData.MAP_TAGS.has(id), "map %d has strategic MAP_TAGS" % id)
		_check(ExplorerData.MAP_RECOMMEND_REASON.has(id), "map %d has MAP_RECOMMEND_REASON" % id)
		_check(ExplorerData.MAP_ROLES.has(id), "map %d has MAP_ROLES" % id)
		var gs := GameState.new(m.path, {"mode": "beginner", "rng_seed": 11}, id)
		var legal := false
		for y in range(80, 520, 40):
			for x in range(80, 820, 40):
				if gs.can_place_tower(Vector2(x, y), "archer")[0]:
					legal = true
					break
			if legal:
				break
		_check(legal, "map %d (%s) has at least one legal placement" % [id, m.name])
		gs.dispose()
	# Verify real simulation consequences of DistrictMechanics
	_check(is_equal_approx(DistrictMech.damage_multiplier(5, Vector2(100, 100), 1000), 1.20), "Crystal Foundry surge boosts dmg +20%")
	_check(is_equal_approx(DistrictMech.damage_multiplier(5, Vector2(100, 100), 5000), 1.0), "Crystal Foundry inactive outside surge window")
	_check(is_equal_approx(DistrictMech.damage_multiplier(9, Vector2(330, 260), 5000), 1.20), "Data Cathedral Amp Node boosts nearby dmg +20%")
	_check(is_equal_approx(DistrictMech.damage_multiplier(9, Vector2(50, 50), 5000), 1.0), "Data Cathedral far position stays 1.0x")
	_check(is_equal_approx(DistrictMech.wave_bonus_multiplier(10), 1.15), "Fractured Core grants +15% wave bonus")
	_check(is_equal_approx(DistrictMech.enemy_speed_multiplier(7), 1.08), "Skybridge elevates enemy speed +8%")
	_check(DistrictMech.mechanic_summary(11).contains("Singularity Gate"), "Singularity Gate reports combined mechanic")

func _test_endless_instabilities() -> void:
	_check(Director.instability_for_wave(1).is_empty(), "wave 1 has no instability")
	_check(Director.instability_for_wave(60).is_empty(), "wave 60 has no instability")
	var seen := {}
	for w in [61, 71, 81, 91, 101, 111]:
		var inst := Director.instability_for_wave(w)
		_check(not inst.is_empty(), "wave %d has instability" % w)
		seen[inst.get("id", "")] = true
	_check(seen.size() == 6, "all 6 Endless instabilities cycle deterministically (got %d)" % seen.size())
	# Verify real gameplay consequences in generated encounters
	var ghost_groups := Director.generate(42, 0, "expert", 71) # block 1 -> ghost_signal
	var has_stealth := false
	for g in ghost_groups:
		if str(g.id) == "FastScout":
			has_stealth = true
	_check(has_stealth, "ghost_signal injects FastScout stealth group into wave 71")
	var frac_groups := Director.generate(42, 0, "expert", 101) # block 4 -> fracture
	var has_tank := false
	for g in frac_groups:
		if str(g.id) == "ArmoredTank":
			has_tank = true
	_check(has_tank, "fracture injects ArmoredTank escort group into wave 101")
	var econ_groups := Director.generate(42, 0, "expert", 91) # block 3 -> corrupted_economy
	var has_brute := false
	for g in econ_groups:
		if str(g.id) == "HeavyBrute":
			has_brute = true
	_check(has_brute, "corrupted_economy injects HeavyBrute elite group into wave 91")
	# Energy Debt grants +120 Credits once per block on wave start
	var debt_gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 42}, 0)
	debt_gs.endless = true
	debt_gs.entry_goal = 60
	debt_gs.wave = 111 # block 5 -> energy_debt
	debt_gs.wave_ready = true
	var gold_before := debt_gs.gold
	debt_gs.start_wave()
	_check(debt_gs.gold == gold_before + 120, "energy_debt grants +120 Credits on block start")
	debt_gs.wave_ready = true
	debt_gs.start_wave()
	_check(debt_gs.gold == gold_before + 120, "energy_debt does not duplicate advance within same block")
	debt_gs.dispose()

func _test_legendary_protocols() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 77, "run_id": "proto-test-1", "mana_network_enabled": true}, 0)
	_check(gs.add_protocol("ricochet_matrix"), "add ricochet_matrix succeeds")
	_check(not gs.add_protocol("ricochet_matrix"), "duplicate protocol rejected")
	_check(gs.add_protocol("echo_strike"), "add echo_strike succeeds")
	_check(not gs.add_protocol("cryo_shatter"), "3rd protocol rejected (MAX_ACTIVE=2)")
	_check(gs.has_protocol("ricochet_matrix") and gs.has_protocol("echo_strike"), "active_protocols tracks both")
	# Ricochet bounces damage to nearby enemy
	gs.gold = 1000
	gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": Vector2(180, 220)}, 0)
	var t: Tower = gs.towers[0]
	var e1 := Enemy.new(Maps.MAPS[0].path)
	e1.pos = Vector2(200, 300)
	e1.health = 500
	e1.max_health = 500
	var e2 := Enemy.new(Maps.MAPS[0].path)
	e2.pos = Vector2(240, 300)
	e2.health = 500
	e2.max_health = 500
	gs.enemies = [e1, e2]
	gs.apply_hit(t, e1, 100, 0)
	_check(e1.health < 500 and e2.health < 500, "ricochet_matrix damages both primary and nearby target")
	# Snapshot preserves active_protocols
	gs.enemies.clear()
	var rec := Snapshot.encode(gs)
	var dec := Snapshot.decode(rec)
	_check(dec != null and dec.has_protocol("ricochet_matrix") and dec.has_protocol("echo_strike"), "Snapshot restores active_protocols")
	if dec != null:
		dec.dispose()
	gs.dispose()

func _test_placement_advisor_and_plan() -> void:
	const Advisor := preload("res://ui/controllers/PlacementAdvisor.gd")
	const Plan := preload("res://simulation/core/BuildPlan.gd")
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 42, "mana_network_enabled": true}, 0)
	gs.gold = 500
	var info := Advisor.analyze(gs, Vector2(200, 220), "frost")
	_check(int(info.get("covered_px", 0)) > 0, "PlacementAdvisor computes positive route coverage")
	_check(int(info.get("remaining_credits", -1)) == gs.gold - int(preload("res://data/tower_types.gd").TOWER_TYPES["frost"].cost),
		"PlacementAdvisor computes accurate remaining Credits")
	# BuildPlan atomic validation, undo/redo, overlap guard, and commit
	var plan := Plan.new()
	_check(plan.add_ghost("frost", Vector2(180, 220)), "BuildPlan adds ghost 1")
	_check(plan.add_ghost("lightning", Vector2(185, 220)), "BuildPlan adds overlapping ghost 2")
	var bad := plan.validate(gs)
	_check(not bool(bad.get("ok", true)), "BuildPlan rejects overlapping ghosts without spending Credits")
	_check(gs.gold == 500, "BuildPlan validation leaves Credits untouched")
	_check(plan.undo(), "BuildPlan undo removes ghost 2")
	_check(plan.add_ghost("lightning", Vector2(180, 150)), "BuildPlan adds non-overlapping ghost 2")
	var links := plan.preview_links(gs)
	_check(links.size() == 1, "BuildPlan previews Mana Network link between planned ghosts")
	var ok := plan.commit(gs)
	_check(bool(ok.get("ok", false)) and int(ok.get("placed", 0)) == 2, "BuildPlan commits both ghosts atomically")
	_check(gs.towers.size() == 2 and gs.network_links.size() == 1, "committed plan produces real linked towers")
	gs.dispose()

func _test_onboarding_tracker() -> void:
	const Onboarding := preload("res://ui/controllers/OnboardingTracker.gd")
	var ob := Onboarding.new()
	ob.start()
	_check(ob.active and str(ob.current_step().get("id", "")) == "place_defender", "onboarding starts at place_defender")
	_check(not ob.advance_for_event("boss_encounter"), "onboarding rejects out-of-order event")
	for step in Onboarding.STEPS:
		_check(ob.advance_for_event(str(step.id)), "onboarding advances %s" % str(step.id))
	_check(ob.completed and not ob.active, "onboarding completes after all 10 steps")
	_check(ob.can_claim_reward(), "tutorial reward claimable once")
	_check(ob.mark_reward_claimed(), "first reward claim succeeds")
	_check(not ob.mark_reward_claimed(), "duplicate tutorial reward prevented")

func _test_story_and_breach_compare() -> void:
	const Story := preload("res://simulation/core/StoryCampaign.gd")
	const Lab := preload("res://simulation/core/BreachLab.gd")
	_check(Story.CHAPTERS.size() == 5, "StoryCampaign has 5 authored chapters")
	var missions := Story.all_missions()
	_check(missions.size() == 11, "StoryCampaign has 11 playable missions (got %d)" % missions.size())
	for m in missions:
		_check(int(m.map_id) >= 0 and int(m.map_id) < Maps.MAPS.size(), "mission %s references valid district %d" % [m.id, int(m.map_id)])
	_check(Story.mission_complete(missions[1], 15, 3, true), "mission 1-2 completes with 3+ Integrity")
	_check(not Story.mission_complete(missions[1], 15, 2, true), "mission 1-2 rejects <3 Integrity")
	var cmp := Lab.compare_outcomes(
		{"wave": 10, "leaks": [{}, {}], "kills": 8, "credits": 100, "cleared": false},
		{"wave": 10, "leaks": [], "kills": 10, "credits": 140, "cleared": true}
	)
	_check(bool(cmp.improved) and int(cmp.leak_delta) == -2 and int(cmp.kill_delta) == 2 and int(cmp.credit_delta) == 40,
		"BreachLab.compare_outcomes accurately computes delta improvements")

func _test_boss_briefings() -> void:
	for w in Director.BOSSES.keys():
		var brief := Brand.boss_briefing(int(w))
		_check(brief.contains("Counter:"), "boss wave %d briefing includes counter tip" % int(w))

func _test_next_unlock() -> void:
	var fresh := {"banked_rp": 0, "unlocked": []}
	var n1 := ExplorerData.next_unlock_summary(fresh)
	_check(int(n1.cost) == 30 and not bool(n1.ready), "fresh profile next unlock is 30 Shards and not ready")
	var funded := {"banked_rp": 30, "unlocked": []}
	var n2 := ExplorerData.next_unlock_summary(funded)
	_check(bool(n2.ready), "profile with 30 Shards shows next unlock ready")

func _test_snapshot_compat() -> void:
	var gs := GameState.new(Maps.MAPS[4].path, {"mode": "standard", "rng_seed": 99, "run_id": "snap-test-1", "mana_network_enabled": true}, 4)
	gs.gold = 800
	var p1 := gs.apply_action({"type": "place_tower", "tower_type": "frost", "pos": Vector2(100, 260)}, 0)
	var p2 := gs.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(155, 260)}, 0)
	_check(p1.get("success", false) and p2.get("success", false), "snapshot test placed both linked defenders")
	var rec := Snapshot.encode(gs)
	_check(not rec.is_empty(), "Snapshot encodes new map 4 + Mana Network cleanly")
	var decoded := Snapshot.decode(rec)
	_check(decoded != null, "Snapshot decodes new map 4 + Mana Network cleanly")
	if decoded != null:
		_check(decoded.map_id == 4, "decoded map_id == 4")
		_check(decoded.stat_gold_spent == gs.stat_gold_spent, "decoded stat_gold_spent preserved")
		_check(decoded.network_links.size() == 1, "decoded network_links recomputed on load")
		decoded.dispose()
	gs.dispose()
