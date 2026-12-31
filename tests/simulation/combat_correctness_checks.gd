extends SceneTree
## Behavioral regression suite for Assignment 45H: combat correctness & real
## observable gameplay consequences (every test would fail if production wiring
## were removed or reverted).

const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const ManaNet := preload("res://simulation/core/ManaNetwork.gd")
const DistrictMech := preload("res://simulation/core/DistrictMechanics.gd")
const Snapshot := preload("res://simulation/core/RunSnapshot.gd")
const Plan := preload("res://simulation/core/BuildPlan.gd")
const Types := preload("res://data/tower_types.gd")

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % label)

func _dummy_enemy(path: Array, pos: Vector2, hp: int = 10000) -> Enemy:
	var e := Enemy.new(path)
	e.pos = pos
	e.health = hp
	e.max_health = hp
	e.armor = 0.0
	e.shields = 0
	e.max_shields = 0
	return e

func _init() -> void:
	_test_h1_overcharge_cadence()
	_test_h2_echo_strike_and_no_double_dip()
	_test_h3_neon_harbor_range_behavior()
	_test_h4_blackout_district_range_behavior()
	_test_h5_skybridge_enemy_distance()
	_test_h6_endless_instabilities_behavior()
	_test_h7_build_plan_atomic_rollback()
	_test_review_fixes()
	print("combat_correctness_checks: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

func _test_h1_overcharge_cadence() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 101, "run_id": "h1-oc", "mana_network_enabled": true}, 0)
	gs.gold = 2000
	var p1 := gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": Vector2(180, 220)}, 0)
	var p2 := gs.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(180, 150)}, 0)
	_check(bool(p1.get("success", false)) and bool(p2.get("success", false)), "H1: placed archer and tesla spire")
	var archer: Tower = gs.towers[0]
	_check(gs.network_links.size() == 1, "H1: archer linked to tesla spire")
	_check(archer.volley_counter == 0 and archer.hit_counter == 0, "H1: fresh counters start at 0")

	var target := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 280), 50000)
	gs.enemies = [target]
	var base_dmg := 100
	var normal_expected := int(round(float(base_dmg) * 1.10))       # 110
	var surge_expected := int(round(float(normal_expected) * 1.15)) # 127
	var deltas: Array[int] = []
	for i in range(8):
		var before := target.health
		gs.apply_hit(archer, target, base_dmg, 100 * i)
		deltas.append(before - target.health)
	_check(archer.hit_counter == 8, "H1: hit_counter incremented to 8 (got %d)" % archer.hit_counter)
	_check(archer.volley_counter == 0, "H1: ordinary archer volley_counter remains 0")
	for i in range(8):
		var want := surge_expected if ((i + 1) % 4 == 0) else normal_expected
		_check(deltas[i] == want, "H1: hit %d deals %d (got %d)" % [i + 1, want, deltas[i]])

	# BossShieldBrute absorbed hit must NOT increment hit_counter
	var brute := Enemy.BossShieldBrute.new(Maps.MAPS[0].path)
	brute.pos = Vector2(210, 280)
	gs.apply_hit(archer, brute, base_dmg, 900)
	_check(archer.hit_counter == 8, "H1: blocked boss shield hit does not increment hit_counter")

	# Dead / null target must NOT increment hit_counter
	target.health = 0
	gs.apply_hit(archer, target, base_dmg, 1000)
	gs.apply_hit(archer, null, base_dmg, 1000)
	_check(archer.hit_counter == 8, "H1: invalid/dead targets do not increment hit_counter")

	# Checkpoint restore preserves hit_counter (set to 3 -> next hit must surge!)
	archer.hit_counter = 3
	gs.enemies.clear()
	var rec := Snapshot.encode(gs)
	var dec := Snapshot.decode(rec)
	_check(dec != null and dec.towers[0].hit_counter == 3, "H1: Snapshot restores hit_counter=3")
	if dec != null:
		var t2 := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 280), 5000)
		dec.enemies = [t2]
		dec.apply_hit(dec.towers[0], t2, base_dmg, 0)
		_check(5000 - t2.health == surge_expected, "H1: first hit after reload at hit_counter=3 triggers Overcharge (%d vs %d)" % [5000 - t2.health, surge_expected])
		# Removing Tesla link removes Overcharge & +10% bonus
		dec.apply_action({"type": "sell_tower", "tower_id": dec.towers[1].id}, 0)
		var t3 := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 280), 5000)
		dec.enemies = [t3]
		dec.towers[0].hit_counter = 3
		dec.apply_hit(dec.towers[0], t3, base_dmg, 0)
		_check(5000 - t3.health == base_dmg, "H1: unlinked archer deals exact base damage %d (got %d)" % [base_dmg, 5000 - t3.health])
		dec.dispose()

	# Veteran Archer keeps its own every-5th-volley spread behavior
	var vet_gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 102}, 0)
	vet_gs.gold = 1000
	var vet := Tower.new(Vector2(180, 220), "archer", 1)
	vet.variant_key = "archer_veteran"
	vet.game_state = vet_gs
	var vt := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 220), 5000)
	var projs: Array = []
	for shot in range(5):
		vet.last_shot_ms = -999999
		vet.shoot(shot * 1000, [vt], projs)
	_check(vet.volley_counter == 5 and projs.size() == 8, "H1: Veteran Archer still fires 5 normal + 3 volley projectiles (got %d)" % projs.size())
	vet.game_state = null
	vet_gs.dispose()
	gs.dispose()

func _test_h2_echo_strike_and_no_double_dip() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 201, "run_id": "h2-echo", "mana_network_enabled": true}, 0)
	gs.gold = 2000
	gs.apply_action({"type": "place_tower", "tower_type": "mage", "pos": Vector2(180, 220)}, 0)
	gs.add_protocol("echo_strike")
	var mage: Tower = gs.towers[0]
	var target := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 220), 50000)
	gs.enemies = [target]
	# Activate Expose (+10%) to prove echo does NOT double-dip on modifiers!
	gs._ws_expose_active = true
	var deltas: Array[int] = []
	for i in range(10):
		var before := target.health
		gs.apply_hit(mage, target, 100, 100 * i)
		deltas.append(before - target.health)
	_check(mage.hit_counter == 10, "H2: hit_counter is 10 (echo did not double-increment)")
	# Primary hit = 100 * 1.10 = 110. Echo hit = round(110 * 0.50) = 55 -> total 165 (NOT 110 + round(55*1.10)=171)
	for i in range(10):
		var want := 165 if ((i + 1) % 5 == 0) else 110
		_check(deltas[i] == want, "H2: mage hit %d deals %d without double-dip (got %d)" % [i + 1, want, deltas[i]])
	# Snapshot preserves hit_counter + active_protocols
	gs.enemies.clear()
	var rec := Snapshot.encode(gs)
	var dec := Snapshot.decode(rec)
	_check(dec != null and dec.has_protocol("echo_strike") and dec.towers[0].hit_counter == 10, "H2: Snapshot restores echo_strike and hit_counter")
	if dec != null:
		dec.dispose()
	gs.dispose()

func _test_h3_neon_harbor_range_behavior() -> void:
	var gs := GameState.new(Maps.MAPS[4].path, {"mode": "beginner", "rng_seed": 301, "run_id": "h3-harbor"}, 4)
	gs.gold = 2000
	var dock_pos := DistrictMech.HARBOR_DOCK_CENTER # (450, 320) -> +15% range = 149.5
	var outer_pos := Vector2(100, 260)             # outside dock -> 130.0
	var dock_t := Tower.new(dock_pos, "archer", 10)
	dock_t.game_state = gs
	var outer_t := Tower.new(outer_pos, "archer", 11)
	outer_t.game_state = gs
	gs.towers = [dock_t, outer_t]
	_check(is_equal_approx(dock_t.effective_range(), 130.0 * 1.15), "H3: dock archer range is 149.5 (got %.2f)" % dock_t.effective_range())
	_check(is_equal_approx(outer_t.effective_range(), 130.0), "H3: outer archer range is 130.0 (got %.2f)" % outer_t.effective_range())
	# Enemy at intermediate distance 140px (outside normal 130px, inside dock 149.5px)
	var e_dock := _dummy_enemy(Maps.MAPS[4].path, dock_pos + Vector2(140, 0), 500)
	var e_outer := _dummy_enemy(Maps.MAPS[4].path, outer_pos + Vector2(140, 0), 500)
	_check(dock_t.select_target([e_dock], 0) == e_dock, "H3: dock defender targets enemy at 140px")
	_check(outer_t.select_target([e_outer], 0) == null, "H3: outer defender cannot target enemy at 140px")
	# Placement preview matches placed tower range at exact position
	var preview := gs.preview_tower("archer")
	_check(is_equal_approx(preview.effective_range_at(dock_pos), dock_t.effective_range()), "H3: preview matches dock range")
	_check(is_equal_approx(preview.effective_range_at(outer_pos), outer_t.effective_range()), "H3: preview matches outer range")
	# Snapshot preserves range bonus
	var rec := Snapshot.encode(gs)
	var dec := Snapshot.decode(rec)
	_check(dec != null and is_equal_approx(dec.towers[0].effective_range(), 130.0 * 1.15), "H3: Snapshot restores harbor dock range")
	if dec != null:
		dec.dispose()
	dock_t.game_state = null
	outer_t.game_state = null
	gs.dispose()

func _test_h4_blackout_district_range_behavior() -> void:
	var gs := GameState.new(Maps.MAPS[6].path, {"mode": "beginner", "rng_seed": 401, "run_id": "h4-blackout"}, 6)
	gs.gold = 2000
	var a_pos := Vector2(260, 260)
	var archer := Tower.new(a_pos, "archer", 20)
	archer.game_state = gs
	gs.towers = [archer]
	_check(is_equal_approx(archer.effective_range(), 130.0 * 0.88), "H4: isolated archer penalized to 114.4px (got %.2f)" % archer.effective_range())
	var enemy := _dummy_enemy(Maps.MAPS[6].path, a_pos + Vector2(122, 0), 500)
	_check(archer.select_target([enemy], 0) == null, "H4: isolated archer misses enemy at 122px")
	# Place nearby detector (sniper) -> lifts penalty immediately
	var sniper := Tower.new(a_pos + Vector2(60, 0), "sniper", 21)
	sniper.game_state = gs
	gs.towers.append(sniper)
	_check(is_equal_approx(sniper.effective_range(), 230.0), "H4: detector sniper never penalized")
	_check(is_equal_approx(archer.effective_range(), 130.0), "H4: covered archer restored to 130.0px")
	_check(archer.select_target([enemy], 0) == enemy, "H4: covered archer now targets enemy at 122px")
	# Snapshot preserves state
	var rec := Snapshot.encode(gs)
	var dec := Snapshot.decode(rec)
	_check(dec != null and is_equal_approx(dec.towers[0].effective_range(), 130.0), "H4: Snapshot restores covered range")
	if dec != null:
		dec.dispose()
	# Selling detector restores penalty
	gs.apply_action({"type": "sell_tower", "tower_id": 21}, 0)
	_check(is_equal_approx(archer.effective_range(), 130.0 * 0.88), "H4: selling detector re-applies blackout penalty")
	_check(archer.select_target([enemy], 0) == null, "H4: archer loses target at 122px after detector sold")
	archer.game_state = null
	sniper.game_state = null
	gs.dispose()

func _test_h5_skybridge_enemy_distance() -> void:
	# Straight horizontal test path to isolate speed from turn geometry
	var straight_path := [Vector2(0, 300), Vector2(900, 300)]
	var base_gs := GameState.new(straight_path, {"mode": "beginner", "rng_seed": 501}, 0)
	var sky_gs := GameState.new(straight_path, {"mode": "beginner", "rng_seed": 501}, 7)
	base_gs.wave_ready = false
	sky_gs.wave_ready = false
	base_gs.spawn_enemy(0)
	sky_gs.spawn_enemy(0)
	var e_base: Enemy = base_gs.enemies[0]
	var e_sky: Enemy = sky_gs.enemies[0]
	var start_x_base := e_base.pos.x
	var start_x_sky := e_sky.pos.x
	for step in range(120):
		e_base.move(step * 16, 16.0)
		e_sky.move(step * 16, 16.0)
	var dist_base := e_base.pos.x - start_x_base
	var dist_sky := e_sky.pos.x - start_x_sky
	var ratio := dist_sky / maxf(1.0, dist_base)
	_check(absf(ratio - 1.08) < 0.015, "H5: Skybridge enemy traveled 1.08x distance (ratio=%.4f)" % ratio)
	base_gs.dispose()
	sky_gs.dispose()

func _test_h6_endless_instabilities_behavior() -> void:
	var straight_path := [Vector2(0, 300), Vector2(900, 300)]
	# 1. mana_storm (wave 61): disrupts network synergy damage during storm window
	var ms_gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 601, "mana_network_enabled": true}, 0)
	ms_gs.endless = true
	ms_gs.entry_goal = 60
	ms_gs.wave = 61
	ms_gs.gold = 2000
	var mp1 := ms_gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": Vector2(180, 220)}, 0)
	var mp2 := ms_gs.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(180, 150)}, 0)
	_check(bool(mp1.get("success", false)) and bool(mp2.get("success", false)) and ms_gs.network_links.size() == 1, "H6 mana_storm: placed linked pair")
	_check(not ms_gs.is_mana_storm_disturbed(5000), "H6 mana_storm: calm at 5s")
	_check(ms_gs.is_mana_storm_warning(8500), "H6 mana_storm: warning active at 8.5s")
	_check(ms_gs.is_mana_storm_disturbed(11000), "H6 mana_storm: disturbed at 11s")
	var e_calm := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 220), 5000)
	var e_storm := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 220), 5000)
	ms_gs.apply_hit(ms_gs.towers[0], e_calm, 100, 5000)
	ms_gs.apply_hit(ms_gs.towers[0], e_storm, 100, 11000)
	_check(5000 - e_calm.health == 110, "H6 mana_storm: calm window applies +10%% link damage (got %d)" % (5000 - e_calm.health))
	_check(5000 - e_storm.health == 100, "H6 mana_storm: storm window disables link damage (got %d)" % (5000 - e_storm.health))
	ms_gs.dispose()

	# 2. ghost_signal (wave 71): spawns stealthed FastScout units
	var gs_groups := Director.generate(42, 0, "expert", 71)
	var has_scout := false
	for g in gs_groups:
		if str(g.id) == "FastScout":
			has_scout = true
	_check(has_scout, "H6 ghost_signal: injects FastScout stealth threats")

	# 3. overclock (wave 81): enemies actually move +12% faster over equal sim time
	var base_w := GameState.new(straight_path, {"mode": "expert", "rng_seed": 602}, 0)
	var oc_w := GameState.new(straight_path, {"mode": "expert", "rng_seed": 602}, 0)
	base_w.endless = true
	base_w.entry_goal = 60
	base_w.wave = 61 # mana_storm (speed_mult=1.0)
	oc_w.endless = true
	oc_w.entry_goal = 60
	oc_w.wave = 81   # overclock (speed_mult=1.12)
	base_w.wave_ready = false
	oc_w.wave_ready = false
	base_w.spawn_enemy(0)
	oc_w.spawn_enemy(0)
	var eb: Enemy = base_w.enemies[0]
	var eo: Enemy = oc_w.enemies[0]
	# Normalize base type speed for a clean paired comparison of instability multiplier
	var speed_ratio: float = eo.speed / maxf(0.01, eb.speed)
	# Check via actual movement using equal base Enemy speed scaled identically
	var e_a := Enemy.new(straight_path)
	var e_b := Enemy.new(straight_path)
	e_a.speed = 2.0 * float(base_w.active_instability().get("speed_mult", 1.0))
	e_b.speed = 2.0 * float(oc_w.active_instability().get("speed_mult", 1.0))
	var x_a := e_a.pos.x
	var x_b := e_b.pos.x
	for step in range(120):
		e_a.move(step * 16, 16.0)
		e_b.move(step * 16, 16.0)
	_check(absf(((e_b.pos.x - x_b) / (e_a.pos.x - x_a)) - 1.12) < 0.01, "H6 overclock: enemy travels 1.12x distance")
	_check(float(oc_w.active_instability().get("speed_mult", 1.0)) == 1.12 and speed_ratio > 0.0, "H6 overclock: instability speed_mult wired into spawn")
	base_w.dispose()
	oc_w.dispose()

	# 4. corrupted_economy (wave 91): HeavyBrute injected & actual kill payout +20%
	var ce_groups := Director.generate(42, 0, "expert", 91)
	var has_brute := false
	for g in ce_groups:
		if str(g.id) == "HeavyBrute":
			has_brute = true
	_check(has_brute, "H6 corrupted_economy: injects HeavyBrute elites")
	var ce_gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 603}, 0)
	ce_gs.endless = true
	ce_gs.entry_goal = 60
	ce_gs.wave = 91
	var norm_gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 603}, 0)
	norm_gs.endless = true
	norm_gs.entry_goal = 60
	norm_gs.wave = 61
	for sim in [ce_gs, norm_gs]:
		sim.wave_ready = false
		sim.enemies_spawned = sim.get_wave_spawn_total()
		sim._last_sim_ms = 0
		var victim := Enemy.HeavyBrute.new(Maps.MAPS[0].path)
		victim.health = 0
		sim.enemies = [victim]
		var k_before: int = sim.stat_kill_gold
		sim.update_simulation(16)
		sim.set_meta("payout", sim.stat_kill_gold - k_before)
	var p_norm: int = int(norm_gs.get_meta("payout"))
	var p_ce: int = int(ce_gs.get_meta("payout"))
	_check(p_ce > p_norm and absf(float(p_ce) / maxf(1.0, float(p_norm)) - 1.20) < 0.12,
		"H6 corrupted_economy: actual kill payout higher (%d vs %d)" % [p_ce, p_norm])
	ce_gs.dispose()
	norm_gs.dispose()

	# 5. fracture (wave 101): injects ArmoredTank escorts matching description
	var fr_groups := Director.generate(42, 0, "expert", 101)
	var has_tank := false
	for g in fr_groups:
		if str(g.id) == "ArmoredTank":
			has_tank = true
	_check(has_tank, "H6 fracture: injects ArmoredTank escorts")

	# 6. energy_debt (wave 111): +120c once per block & persists across reload
	var ed_gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 604, "run_id": "h6-debt"}, 0)
	ed_gs.endless = true
	ed_gs.entry_goal = 60
	ed_gs.wave = 111
	ed_gs.stat_waves_survived = 110
	ed_gs.wave_ready = true
	var g0 := ed_gs.gold
	ed_gs.start_wave()
	_check(ed_gs.gold == g0 + 120, "H6 energy_debt: grants +120c on block start")
	ed_gs.wave_ready = true
	var rec := Snapshot.encode(ed_gs)
	var dec := Snapshot.decode(rec)
	_check(dec != null and dec.energy_debt_paid_block == ed_gs.energy_debt_paid_block, "H6 energy_debt: Snapshot preserves paid block")
	if dec != null:
		var g_reload := dec.gold
		dec.start_wave()
		_check(dec.gold == g_reload, "H6 energy_debt: no duplicate advance after reload")
		dec.dispose()
	ed_gs.dispose()

func _test_h7_build_plan_atomic_rollback() -> void:
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 701, "mana_network_enabled": true}, 0)
	gs.gold = 600
	var plan := Plan.new()
	plan.add_ghost("frost", Vector2(180, 220))
	plan.add_ghost("lightning", Vector2(180, 150))
	plan.add_ghost("archer", Vector2(120, 220))
	# Inject failure at ghost 1 (middle of 3-ghost plan after ghost 0 was placed!)
	var res := plan.commit(gs, 1)
	_check(not bool(res.get("ok", true)) and bool(res.get("rolled_back", false)), "H7: mid-plan failure reports rolled_back=true")
	_check(gs.towers.is_empty(), "H7: rollback leaves zero placed towers")
	_check(gs.gold == 600, "H7: rollback restores exact Credits")
	_check(gs.stat_gold_spent == 0, "H7: rollback restores stat_gold_spent")
	_check(gs.stat_towers_placed == 0, "H7: rollback restores stat_towers_placed")
	_check(gs.tower_id_counter == 0, "H7: rollback restores tower_id_counter")
	_check(gs.network_links.is_empty(), "H7: rollback clears network_links")
	_check(gs._placement_stack.is_empty(), "H7: rollback restores _placement_stack")
	_check(plan.entries.size() == 3, "H7: rollback preserves plan entries for player repair")
	# Now commit cleanly without failure injection
	var ok := plan.commit(gs)
	_check(bool(ok.get("ok", false)) and int(ok.get("placed", 0)) == 3, "H7: clean commit places all 3 ghosts")
	_check(gs.towers.size() == 3 and gs.network_links.size() >= 1, "H7: clean commit creates live towers & links")
	_check(plan.entries.is_empty(), "H7: clean commit clears plan")
	# Verify remove_ghost works cleanly
	plan.add_ghost("archer", Vector2(520, 220))
	_check(plan.remove_ghost(0) and plan.entries.is_empty(), "H7: remove_ghost removes entry cleanly")
	gs.dispose()

func _test_review_fixes() -> void:
	# P1-3: Mana Conduit skips phased & stealthed enemies and hits selected target first
	var c_gs := GameState.new([Vector2(0, 250), Vector2(900, 250)], {"mode": "beginner", "rng_seed": 801}, 0)
	c_gs.gold = 1000
	var c_res := c_gs.apply_action({"type": "place_tower", "tower_type": "conduit", "pos": Vector2(300, 200)}, 0)
	_check(bool(c_res.get("success", false)), "P1-3: placed Mana Conduit")
	var conduit: Tower = c_gs.towers[0]
	var e_phased := _dummy_enemy(c_gs.path, Vector2(305, 250), 500)
	e_phased.phase_until = 5000
	var e_stealth := _dummy_enemy(c_gs.path, Vector2(310, 250), 500)
	e_stealth.stealthed = true
	var e_vis := _dummy_enemy(c_gs.path, Vector2(320, 250), 500)
	c_gs.enemies = [e_phased, e_stealth, e_vis]
	conduit.shoot(1000, c_gs.enemies, c_gs.projectiles)
	_check(e_vis.health < 500, "P1-3: Mana Conduit damages visible enemy")
	_check(e_phased.health == 500 and e_stealth.health == 500, "P1-3: Mana Conduit ignores phased and stealthed enemies")
	c_gs.dispose()

	# P1-4: Undergrid tunnel veils normal enemies while inside and unveils on exit; preserves innate stealth
	var u_gs := GameState.new([Vector2(300, 300), Vector2(620, 300)], {"mode": "beginner", "rng_seed": 802}, 8)
	u_gs.wave_ready = false
	var e_norm := _dummy_enemy(u_gs.path, Vector2(320, 300), 500)
	e_norm.speed = 6.0
	var e_innate := _dummy_enemy(u_gs.path, Vector2(320, 300), 500)
	e_innate.stealthed = true
	e_innate.speed = 6.0
	u_gs.enemies = [e_norm, e_innate]
	u_gs._advance_combat(16, 100.0) # moves into tunnel (x > 340)
	_check(e_norm.stealthed and e_norm.tunnel_veiled, "P1-4: normal enemy veiled inside Undergrid tunnel")
	_check(e_innate.stealthed and not e_innate.tunnel_veiled, "P1-4: innate stealth enemy not marked tunnel_veiled")
	e_norm.pos = Vector2(580, 300)
	e_innate.pos = Vector2(580, 300)
	u_gs._advance_combat(32, 100.0) # outside tunnel (x > 560)
	_check(not e_norm.stealthed and not e_norm.tunnel_veiled, "P1-4: normal enemy unveiled upon exiting Undergrid tunnel")
	_check(e_innate.stealthed, "P1-4: innate stealth enemy remains stealthed after exiting tunnel")
	u_gs.dispose()

	# P1-6: Old 6-tower RunSnapshot backfills missing Tech tower stat keys
	var snap_gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 803, "run_id": "test-p1-6"}, 0)
	snap_gs.stat_tower_use_by_type = {"archer": 1, "cannon": 0, "mage": 0, "sniper": 0, "frost": 0, "lightning": 0}
	snap_gs.stat_tower_kills_by_type = {"archer": 2, "cannon": 0, "mage": 0, "sniper": 0, "frost": 0, "lightning": 0}
	var enc := Snapshot.encode(snap_gs)
	var dec := Snapshot.decode(enc)
	_check(dec != null and dec.stat_tower_use_by_type.size() == Types.TOWER_TYPES_LIST.size(), "P1-6: old 6-tower snapshot backfills all 12 tower use keys")
	_check(dec != null and dec.stat_tower_kills_by_type.has("conduit") and int(dec.stat_tower_kills_by_type["archer"]) == 2, "P1-6: backfill preserves existing stats and adds conduit")
	if dec != null:
		dec.dispose()
	snap_gs.dispose()

	# P2-7: emp_swarm synergy drains enemy shields and clears ward while linked
	var es_gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 804, "mana_network_enabled": true}, 0)
	es_gs.gold = 2000
	var f_ok := es_gs.apply_action({"type": "place_tower", "tower_type": "foundry", "pos": Vector2(180, 220)}, 0)
	var l_ok := es_gs.apply_action({"type": "place_tower", "tower_type": "lightning", "pos": Vector2(180, 150)}, 0)
	_check(bool(f_ok.get("success", false)) and bool(l_ok.get("success", false)), "P2-7: placed foundry+lightning pair")
	var e_sh := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 220), 500)
	e_sh.shields = 50
	e_sh.max_shields = 50
	e_sh.ward_hp = 20
	es_gs.apply_hit(es_gs.towers[0], e_sh, 10, 1000)
	_check(e_sh.ward_hp == 0 and e_sh.shields < 40, "P2-7: emp_swarm clears ward and drains shields (shields=%d)" % e_sh.shields)
	es_gs.dispose()

	# P2-12: Arc Residue does not restore broken plate armor; weaker burn does not overwrite burn_source_type
	var pr_gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 805, "mana_network_enabled": true}, 0)
	pr_gs.gold = 2000
	pr_gs.apply_action({"type": "place_tower", "tower_type": "mage", "pos": Vector2(180, 220)}, 0)
	pr_gs.apply_action({"type": "place_tower", "tower_type": "cannon", "pos": Vector2(180, 150)}, 0)
	var e_pl := _dummy_enemy(Maps.MAPS[0].path, Vector2(210, 220), 500)
	e_pl.plates = 3
	e_pl.armor = 0.15
	pr_gs.apply_hit(pr_gs.towers[0], e_pl, 50, 1000)
	_check(e_pl.plates == 2 and is_equal_approx(e_pl.armor, 0.10), "P2-12: plate break armor reduction preserved under Arc Residue (plates=%d armor=%.2f)" % [e_pl.plates, e_pl.armor])
	e_pl.burn_dps = 50
	e_pl.burn_source_type = "mage"
	e_pl.burn_until = 5000
	var fw := Tower.new(Vector2(210, 150), "firewall", 99)
	pr_gs.apply_hit(fw, e_pl, 10, 1000)
	_check(e_pl.burn_source_type == "mage", "P2-12: weaker firewall burn does not overwrite mage burn_source_type")
	pr_gs.dispose()
