extends SceneTree

const GameStateScript := preload("res://simulation/core/GameState.gd")
const EnemyScript := preload("res://simulation/entities/Enemy.gd")
const TowerScript := preload("res://simulation/entities/Tower.gd")
const ProjectileScript := preload("res://simulation/entities/Projectile.gd")
const ProgressionScript := preload("res://autoloads/Progression.gd")
const _MAPS := preload("res://data/maps.gd")

var _pass_count: int = 0
var _fail_count: int = 0

func _init() -> void:
	print("--- SIMULATION REGRESSION CHECKS ---")
	_test_command_tools()
	_test_endless()
	_test_expert()
	_test_late_pressure()
	_test_event_queue()
	_test_wave_shop_gate()
	_test_patch_schedule_and_advice()
	_test_frost_vanguard_timing()
	_test_boss_shield_brute_absorbs_damage()
	_test_boss_wave_trash_density()
	_test_invalid_wave_shop_card()
	_test_cannon_shock_stuns_target_and_chills_aoe()
	_test_cannon_siege_splash_and_rapid_cooldown()
	_test_movement_scales_with_sim_delta()
	_test_large_time_gaps_are_clamped()
	_test_flame_burst_density_is_tick_phase_independent()
	_test_burn_dps_is_tick_independent()
	_test_boss_regen_works_at_sixty_fps()
	_test_emp_regeneration()
	_test_campaign_schedule()
	_test_support_units()
	_test_summoned_units_apply_run_hp_multiplier()
	_test_standard_campaign()
	_test_upgrade_projections()
	_test_pause_rebase()
	_test_mage_vulnerability_applies_to_hit()
	_test_projectile_swept_hit_at_high_speed()
	_test_wave_shop_actions_require_pending()
	_test_discount_sell_has_no_profit_loop()
	_test_dead_enemy_does_not_leak()
	_test_spawn_pacing_scales_with_speed()
	_test_projectile_lifetime_is_bounded()
	_test_opening_waves_have_no_stealth_or_flying()
	_test_stealth_vision_paths()
	_test_cannon_can_target_flying()
	_test_incompatible_modifiers_rejected()
	_test_kill_attribution_direct_and_splash()
	_test_kill_attribution_burn()
	_test_kill_not_double_counted()
	_test_vulnerability_expiry_contract()
	_test_wave_shop_offers_authoritative()
	_test_wave_shop_duplicate_action_rejected()
	_test_sudden_death_excludes_healing_everywhere()
	_test_card_effects_match_descriptions()
	_test_buy_sell_has_no_profit_loop()
	_test_early_sell_refunds_paid_not_list_price()
	_test_restart_does_not_bank_progress()
	_test_sell_disabled_is_enforced_authoritatively()
	print("--- RESULTS ---")
	print("PASS: %d" % _pass_count)
	print("FAIL: %d" % _fail_count)
	quit(1 if _fail_count > 0 else 0)

func _make_state() -> GameState:
	return GameStateScript.new(_MAPS.MAPS[0]["path"], {}, 0)

func _check(condition: bool, message: String) -> void:
	if condition:
		_pass_count += 1
		print("[PASS] %s" % message)
	else:
		_fail_count += 1
		push_error("[FAIL] %s" % message)

func _test_event_queue() -> void:
	var state: GameState = _make_state()
	var event := {"type": "screen_shake", "intensity": 4.0, "duration_ms": 300, "ms": 1234}
	state.emit_event(event)
	event["intensity"] = 99.0
	var drained: Array = state.drain_events()
	_check(drained.size() == 1, "drain_events returns one queued event")
	_check(float(drained[0]["intensity"]) == 4.0, "emit_event stores a duplicate event")
	_check(state.pending_events.is_empty(), "drain_events clears the queue")
	_check(state.drain_events().is_empty(), "second drain returns empty")
	state.dispose()

func _test_patch_schedule_and_advice() -> void:
	var gs := _make_state()
	var offers_seen := 0
	for cleared in range(1, 66):
		var rng_before := gs._offer_rng.state
		gs.stat_waves_survived = cleared
		gs._prepare_next_wave()
		var due := cleared % 5 == 0
		_check(gs.wave_shop_pending == due and gs.wave_ready != due, "Patch gate after clear %d" % cleared)
		if not due:
			_check(gs.get_wave_shop_offers().is_empty() and gs._offer_rng.state == rng_before, "No draw on clear %d" % cleared)
			continue
		offers_seen += 1
		var offers := gs.get_wave_shop_offers()
		var ids := {}
		for offer in offers:
			ids[offer.id] = true
		var choice := gs.recommended_patch()
		_check(ids.size() == 3 and ids.has(choice.id), "Three distinct offers and a legal recommendation")
		_check(gs.apply_action({"type":"wave_shop_pick","card_id":choice.id},0).success, "Smart pick uses normal gate")
		_check(gs.recommended_patch().is_empty() and not gs.apply_action({"type":"wave_shop_pick","card_id":choice.id},0).success, "No duplicate Patch")
	_check(offers_seen == 13, "Thirteen milestones through wave 65")
	gs.dispose()

	gs = _make_state()
	gs.wave = 6
	gs.stat_waves_survived = 5
	gs.wave_ready = false
	gs.wave_shop_pending = true
	gs.towers.append(gs._configure_tower(Tower.new(Vector2(300,240), "archer", 1)))
	gs._wave_shop_offers = [{"id":"dmg_wave","label":"Power Surge"},{"id":"windfall","label":"Windfall"},{"id":"life_recover","label":"Repair"}]
	var stream := gs._offer_rng.state
	gs.lives = 1
	gs.gold = 0
	_check(gs.recommended_patch().id == "life_recover", "Critical Integrity outranks an empty wallet")
	gs.lives = gs.starting_capacity
	_check(gs.recommended_patch().id == "windfall", "Low Credits prioritize immediate money")
	gs.gold = 300
	_check(gs.recommended_patch().id == "dmg_wave", "A weak defense gets damage")
	gs.lives -= 1
	gs.towers[0].tracker.path_levels.Top = 4
	_check(gs.recommended_patch().id == "life_recover", "Upgraded defenses can afford a repair")
	_check(gs._offer_rng.state == stream and gs.wave_shop_pending and gs.gold == 300, "Advice cannot reroll or spend")
	gs._active_modifier_ids = ["mod_sudden_death"]
	gs.lives = 1
	_check(gs.recommended_patch().id != "life_recover", "Sudden Death never recommends healing")
	gs.dispose()

func _test_wave_shop_gate() -> void:
	var state: GameState = _make_state()
	state.wave = 2
	state.wave_ready = false
	state.wave_shop_pending = true
	state.next_spawn_ms = 999
	state.start_wave()
	_check(state.wave == 2 and state.wave_ready == false and state.next_spawn_ms == 999,
		"start_wave does not advance while wave_shop_pending gates the run")
	var result: Dictionary = state.apply_action({"type": "wave_shop_skip"}, 2000)
	state.start_wave()
	state.update_simulation(2000)
	_check(result.get("success", false) and not state.wave_shop_pending and state.enemies_spawned > 0,
		"wave_shop_skip clears the gate and allows next wave spawning")
	state.dispose()

func _test_frost_vanguard_timing() -> void:
	var state: GameState = _make_state()
	var now_ms: int = 123456
	state._ws_frost_vanguard_remaining = 1
	state.spawn_enemy(now_ms)
	_check(state.enemies.size() == 1, "frost vanguard test spawned one enemy")
	_check(state.enemies[0].chilled_until == now_ms + 3000,
		"frost vanguard chill duration is based on provided now_ms")
	state.dispose()

func _test_boss_shield_brute_absorbs_damage() -> void:
	var state: GameState = _make_state()
	var boss := EnemyScript.BossShieldBrute.new(state.path)
	var tower := TowerScript.new(Vector2(100.0, 100.0), "archer", 1)
	var initial_health: int = boss.health
	var initial_shield: int = boss.shield_hp
	state.apply_hit(tower, boss, 999, 5000)
	_check(boss.shield_hp == initial_shield - 1, "BossShieldBrute shield absorbs one hit")
	_check(boss.health == initial_health, "BossShieldBrute shield prevents health damage")
	state.dispose()

func _test_boss_wave_trash_density() -> void:
	var state: GameState = _make_state()
	state.wave = 5
	state.wave_enemy_total = 20
	# 1 boss + full 20 trash = 21
	_check(state.get_wave_spawn_total() == 21, "boss wave spawn total is 1 + full base (21 for base 20)")
	state.wave = 4
	_check(state.get_wave_spawn_total() == 20, "non-boss wave uses full wave_enemy_total")
	state.wave = 5
	state.enemies_spawned = 0
	state.enemies.clear()
	state.spawn_interval_ms = 500
	state.spawn_enemy(1000)
	_check(state.enemies.size() == 1 and state.enemies[0] is EnemyScript.BossShieldBrute,
		"boss wave first spawn is BossShieldBrute")
	_check(state.next_spawn_ms == 1000 + 500 + GameStateScript.BOSS_POST_SPAWN_EXTRA_MS,
		"boss spawn adds post-boss trash delay")
	while state.enemies_spawned < state.get_wave_spawn_total():
		state.spawn_enemy(state.next_spawn_ms)
	_check(state.enemies_spawned == 21, "boss wave stops at the full wave cap (not a reduced one)")
	_check(state.wave_enemy_total == 20, "base wave_enemy_total progression value unchanged")
	state.dispose()

func _test_invalid_wave_shop_card() -> void:
	var state: GameState = _make_state()
	state.wave_shop_pending = true
	state.wave_ready = false
	var result: Dictionary = state.apply_action({"type": "wave_shop_pick", "card_id": "not_a_real_card"}, 6000)
	_check(result.get("success", true) == false, "invalid wave shop card returns success false")
	_check(state.wave_shop_pending and not state.wave_ready, "invalid wave shop card leaves the gate unchanged")
	state.dispose()

func _test_cannon_shock_stuns_target_and_chills_aoe() -> void:
	var state: GameState = _make_state()
	var cannon := TowerScript.new(Vector2(480.0, 420.0), "cannon", 1)
	cannon.tracker.path_levels["Bottom"] = 2
	# Stun 400 + 150*2 = 700 ms; nearby chill 300 + 100*2 = 500 ms (matches upgrade_paths.gd desc)
	_check(cannon.stun_duration_ms() == 700, "cannon Bottom L2 stun duration is 700ms")
	# Splash path (Top) is 0: shock radius falls back to int(effective_range * 0.35) = int(95 * 0.35) = 33
	var target := EnemyScript.new(state.path)
	var near := EnemyScript.new(state.path)
	var far := EnemyScript.new(state.path)
	target.pos = Vector2(500, 500)
	near.pos = Vector2(520, 500)
	far.pos = Vector2(700, 700)
	state.enemies.append(target)
	state.enemies.append(near)
	state.enemies.append(far)
	var now_ms: int = 7000
	state.apply_hit(cannon, target, 50, now_ms)
	_check(target.frozen_until == now_ms + 700, "shock stuns primary target for 700ms")
	_check(near.chilled_until == now_ms + 500, "shock chills enemies within blast radius for 500ms")
	_check(far.chilled_until < now_ms, "shock does not chill enemies outside radius")
	_check(near.current_speed(now_ms) == near.speed * 0.6, "chilled enemy moves at 60% speed")
	# Control: identical hit from a cannon without Shock applies neither stun nor chill
	var plain := TowerScript.new(Vector2(480.0, 420.0), "cannon", 2)
	var plain_target := EnemyScript.new(state.path)
	var plain_near := EnemyScript.new(state.path)
	plain_target.pos = Vector2(500, 500)
	plain_near.pos = Vector2(520, 500)
	state.enemies.append(plain_target)
	state.enemies.append(plain_near)
	state.apply_hit(plain, plain_target, 50, now_ms)
	_check(plain_target.frozen_until < now_ms and plain_near.chilled_until < now_ms,
		"cannon without Shock applies neither stun nor chill")
	state.dispose()

func _test_cannon_siege_splash_and_rapid_cooldown() -> void:
	var state: GameState = _make_state()
	var base := TowerScript.new(Vector2(480.0, 420.0), "cannon", 1)
	_check(base.splash_radius() == 0, "cannon without Siege has no AoE splash radius")
	_check(base.effective_cooldown() == base.base_cooldown, "cannon without Rapid keeps base cooldown")
	var siege := TowerScript.new(Vector2(480.0, 420.0), "cannon", 1)
	siege.tracker.path_levels["Top"] = 3
	_check(siege.splash_radius() == 106, "Siege L3 grants 106px AoE splash radius")
	var target := EnemyScript.new(state.path)
	var neighbor := EnemyScript.new(state.path)
	var outsider := EnemyScript.new(state.path)
	target.pos = Vector2(500, 500)
	neighbor.pos = Vector2(560, 500)
	outsider.pos = Vector2(900, 900)
	state.enemies.append(target)
	state.enemies.append(neighbor)
	state.enemies.append(outsider)
	var neighbor_health_before: int = neighbor.health
	var outsider_health_before: int = outsider.health
	state.apply_hit(siege, target, 68, 4000)
	_check(neighbor.health == neighbor_health_before - maxi(1, int(68.0 * 0.65)),
		"Siege splash deals 65% hit damage to enemies in radius")
	_check(outsider.health == outsider_health_before, "Siege splash does not reach enemies outside radius")
	var saw_shake := false
	for ev in state.drain_events():
		if ev.get("type") == "screen_shake":
			saw_shake = true
	_check(saw_shake, "Siege splash impact emits screen shake event")
	var rapid := TowerScript.new(Vector2(480.0, 420.0), "cannon", 2)
	rapid.tracker.path_levels["Middle"] = 5
	_check(rapid.effective_cooldown() == int(float(rapid.base_cooldown) * 0.55),
		"Rapid L5 reduces cannon cooldown by 45% (capped)")
	state.dispose()

# --- Frame-rate independence guards (P0 timing fix) --------------------------

# Long straight path so enemies never hit a waypoint inside the test window
# (waypoint snapping is step-size sensitive by design).
func _make_straight_state() -> GameState:
	var straight_path: Array = [Vector2(0, 300), Vector2(4000, 300)]
	return GameStateScript.new(straight_path, {}, 0)

func _inject_enemy(state: GameState) -> Enemy:
	var enemy := EnemyScript.new(state.path)
	state.enemies.append(enemy)
	return enemy

func _run_unpaused(state: GameState, t_start: int, steps: int, dt_ms: int) -> void:
	state.wave_ready = false
	state.next_spawn_ms = 999999999   # isolate from the spawner
	state.update_simulation(t_start)  # prime: consume the cold-start sentinel tick
	for i in range(1, steps + 1):
		state.update_simulation(t_start + i * dt_ms)

func _test_movement_scales_with_sim_delta() -> void:
	var a := _make_straight_state()
	var b := _make_straight_state()
	var c := _make_straight_state()
	var ea := _inject_enemy(a)
	_inject_enemy(b)
	_inject_enemy(c)
	_run_unpaused(a, 100000, 60, 16)    # 960 ms at ~60 fps
	_run_unpaused(b, 100000, 120, 8)    # 960 ms at ~120 fps
	_run_unpaused(c, 100000, 30, 32)    # 960 ms at ~30 fps
	_check(ea.pos.x > 100.0, "enemy actually travels during stepped sim")
	_check(absf(ea.pos.x - 115.2) < 5.0,
		"travel matches analytic px/frame@60 scaling (got %.2f, expect ~115.2)" % ea.pos.x)
	_check(ea.pos.distance_to(b.enemies[0].pos) < 0.05,
		"960 ms of travel matches between 16 ms and 8 ms ticks")
	_check(ea.pos.distance_to(c.enemies[0].pos) < 0.05,
		"960 ms of travel matches between 16 ms and 32 ms ticks")
	a.dispose()
	b.dispose()
	c.dispose()

func _test_large_time_gaps_are_clamped() -> void:
	var state := _make_straight_state()
	var enemy := _inject_enemy(state)
	state.wave_ready = false
	state.update_simulation(100000)
	var before := enemy.pos
	state.update_simulation(110000)   # 10 s hitch in one tick
	var moved: float = before.distance_to(enemy.pos)
	var max_step: float = 2.0 * state.MAX_SIM_STEP_MS / state.SIM_REFERENCE_FRAME_MS + 0.5
	_check(moved > 0.0 and moved <= max_step,
		"10 s hitch advances the enemy by at most one clamped step")
	_check(state._last_sim_ms == 110000, "hitch tick consumes the gap (no repeated catch-up)")
	state.dispose()

func _test_flame_burst_density_is_tick_phase_independent() -> void:
	# Flame bursts are gated on the authoritative simulation clock, so the same
	# simulated burn duration must produce the same burst cadence regardless of
	# the wall-clock phase the run happens to start at. (The old now_ms % 250
	# gate failed this; the interim wall-clock gate coupled it to the caller's
	# timestamp.) Emissions are reported in sim-clock ms.
	var results := []
	for offset in [123456, 123456 + 137]:
		var state := _make_straight_state()
		state.wave_ready = false
		state.next_spawn_ms = 999999999
		var enemy := _inject_enemy(state)
		enemy.health = 1000000
		enemy.burn_dps = 10
		enemy.burn_until = 999999999
		var emissions: Array = []
		var last_seen: int = -999999
		for i in range(63):   # covers ~992 ms of burn
			state.update_simulation(offset + i * 16)
			if enemy.last_flame_burst_ms != last_seen:
				emissions.append(enemy.last_flame_burst_ms)
				last_seen = enemy.last_flame_burst_ms
		results.append(emissions)
		state.dispose()
	_check(results[0].size() == 4 and results[1].size() == 4,
		"flame bursts fire every ~250 sim ms regardless of wall-clock phase (4 in 1000 ms; got %d vs %d)"
			% [results[0].size(), results[1].size()])
	_check(results[0] == results[1],
		"flame burst cadence identical across wall-clock phases %s vs %s"
			% [str(results[0]), str(results[1])])

# --- Damage-over-time / regen integration ------------------------------------

func _burn_damage_over_one_second(dt_ms: int) -> int:
	var state := _make_straight_state()
	state.wave_ready = false
	state.next_spawn_ms = 999999999
	var enemy := _inject_enemy(state)
	enemy.health = 1000000
	enemy.burn_dps = 30
	enemy.burn_until = 999999999
	state.update_simulation(100000)
	for i in range(1, int(1000.0 / float(dt_ms)) + 1):
		state.update_simulation(100000 + i * dt_ms)
	var lost: int = 1000000 - enemy.health
	state.dispose()
	return lost

func _test_burn_dps_is_tick_independent() -> void:
	# A 30 dps burn must deal ~30 damage per second at any tick size. The old
	# maxi(1, int(dps*dt/1000)) floor made this 22-126 dps depending on ticks.
	var a := _burn_damage_over_one_second(8)
	var b := _burn_damage_over_one_second(16)
	var c := _burn_damage_over_one_second(32)
	_check(absf(float(a) - 30.0) <= 2.0, "30 dps burn deals ~30 dmg/s at 8ms ticks (got %d)" % a)
	_check(absf(float(b) - 30.0) <= 2.0, "30 dps burn deals ~30 dmg/s at 16ms ticks (got %d)" % b)
	_check(absf(float(c) - 30.0) <= 2.0, "30 dps burn deals ~30 dmg/s at 32ms ticks (got %d)" % c)
	_check(absi(a - b) <= 1 and absi(b - c) <= 1,
		"burn damage is tick-size independent (%d/%d/%d)" % [a, b, c])

func _test_pause_rebase() -> void:
	var state := _make_straight_state()
	state.wave_ready = false
	state.next_spawn_ms = 999999999
	state.update_simulation(100000)
	state.update_simulation(100016)
	var before := state.sim_now()
	state.toggle_pause()
	state.toggle_pause()
	state.resume_clock(130016)
	state.update_simulation(130016)
	_check(state.sim_now() == before, "Frozen scene skips 30 seconds without catch-up")
	state.update_simulation(130032)
	_check(state.sim_now() == before + 16, "Combat advances normally after pause")
	state.dispose()

func _test_upgrade_projections() -> void:
	var state := _make_straight_state()
	var gun := TowerScript.new(Vector2.ZERO,"cannon",0)
	var first := _inject_enemy(state)
	var second := _inject_enemy(state)
	first.health = 5
	first.shields = 7
	first.ward_hp = 3
	second.health = 8
	gun.tracker.path_levels.Top = 1
	state.apply_hit(gun,first,200,100)
	_check(gun.damage_done == 23 and gun.kills == 2, "Report includes shields, wards and splash, excludes overkill")
	state._apply_secondary_damage(gun,second,100)
	_check(gun.kills == 2 and gun.wave_damage == 23, "Report ignores repeated contact with defeated targets")
	state.dispose()

	const Paths = preload("res://data/upgrade_paths.gd")
	for kind in Paths.UPGRADE_PATHS:
		var tower := TowerScript.new(Vector2.ZERO, kind, 1)
		for path in _MAPS.PATH_KEYS:
			for tier in range(6):
				tower.tracker.path_levels[path] = tier
				var before := tower.tracker.to_dict()
				var summary: String = Paths.change(tower, path)
				_check(not summary.is_empty() and before == tower.tracker.to_dict(),
					"Projection preserves %s %s %d" % [kind, path, tier])
				if kind == "archer" and path == "Top" and tier == 1:
					_check(summary == "Root 8% → 11% · 1.2s", "Grid-Toxin shows actual root odds")
				if tier == 5:
					_check(Paths.restriction(tower, path) == "Max tier", "Tier five has no sixth price")
			tower.tracker.path_levels[path] = 0

func _test_campaign_schedule() -> void:
	const Director = preload("res://simulation/core/WaveDirector.gd")
	var state := _make_state()
	_check(Director.create("invalid", state.path) == null, "Reject unknown IDs")
	_check(Director.group("Enemy", 0, 0, 1).is_empty(), "Reject nonpositive interval")
	_check(Director.build(1, 0, "invalid", 1, 8, 700).is_empty(), "Reject unknown mode")
	for number in range(1, 16):
		state.wave = number
		state.wave_enemy_total = 8 + 2 * mini(2, number - 1) + 4 * maxi(0, number - 3)
		state.enemies_spawned = 0
		state.enemies.clear()
		var rng_before := state.rng.state
		var groups := state.schedule()
		var replay := Director.build(state.run_seed, state.map_id, state.mode, number,
			state.wave_enemy_total, state.spawn_interval_ms)
		_check(groups.is_read_only() and groups == replay, "Frozen replay %d" % number)
		var expected := 0
		for group in groups:
			_check(group.start == expected and group.is_read_only(), "Group timing %d" % number)
			_check(group.boss == (expected == 0 and number % 5 == 0), "Boss placement %d" % number)
			for i in group.count:
				state.spawn_enemy(expected)
				var spawned: Enemy = state.enemies.back()
				_check(spawned.type_name == group.id, "Scheduled spawn %d" % number)
				if group.id == "Dashling":
					_check(not spawned.stealthed, "Runner is visible")
				expected += group.interval
				_check(state.next_spawn_ms == expected, "Spawn interval matches preview")
		_check(state.enemies_spawned == state.get_wave_spawn_total(), "All groups counted")
		_check(state.rng.state == rng_before, "Schedules and jitter preserve combat RNG")
	state.dispose()

func _test_standard_campaign() -> void:
	var state := GameStateScript.new(_MAPS.MAPS[3].path, {"mode":"standard", "rng_seed":4242}, 3)
	_check(state.goal == 30 and state.lives == 8 and state.gold == 600, "Standard preserves Plaza deployment budget")
	for number in range(16, 31):
		state.wave = number
		state.wave_enemy_total = 42
		state.spawn_interval_ms = state._current_spawn_interval_ms()
		var groups := state.schedule()
		var ids := groups.map(func(g): return g.id)
		_check(not groups.is_empty() and state.get_wave_spawn_total() == 42 + int(number % 5 == 0),
			"Standard counts scheduled escorts and bosses %d" % number)
		if number == 18:
			_check(ids.slice(0, 3) == ["ArmoredTank", "Restorer", "Dashling"], "Convoy healer follows armor before runners")
		if number == 28:
			_check(ids.count("Splitter") == 3, "Fragment Storm has three discrete bursts")
	state.dispose()
	var normal := _convoy_trial(false)
	var interrupted := _convoy_trial(true)
	print("Convoy same seeded formation, measuring post-hit healing, hp restored %d vs %d" % [normal, interrupted])
	_check(normal > interrupted and interrupted == 0, "EMP cuts convoy regeneration before first pulse")

func _convoy_trial(interrupt: bool) -> int:
	var state := GameStateScript.new(_MAPS.MAPS[2].path, {"mode":"standard", "rng_seed":4242}, 2)
	state.wave = 18
	state.wave_enemy_total = 42
	var ids := state.schedule()
	var tank := GameState.Director.create(ids[0].id, state.path)
	var support := GameState.Director.create(ids[1].id, state.path)
	tank.health = 60
	state.enemies.append_array([tank, support])
	state._tick_support(support, 0)
	if interrupt:
		var tower := TowerScript.new(Vector2.ZERO, "lightning", 1)
		tower.tracker.path_levels.Bottom = 1
		state.apply_hit(tower, support, 1, 1200)
	var before := tank.health
	state._tick_support(support, 1800)
	var gain := tank.health - before
	state.dispose()
	return gain

func _test_support_units() -> void:
	const Director = preload("res://simulation/core/WaveDirector.gd")
	var state := _make_straight_state()
	var target := EnemyScript.new(state.path)
	target.health = 40
	var healer := Director.create("Restorer", state.path)
	var weaver := Director.create("WardWeaver", state.path)
	state.enemies.append_array([target, healer, weaver])
	state._tick_support(healer, 0)
	state._tick_support(weaver, 0)
	state._tick_support(healer, 1800)
	state._tick_support(weaver, 1800)
	_check(target.health == 52 and target.ward_hp == 0, "One support pulse per recipient")
	healer.disrupt_until = 5200
	state._tick_support(healer, 4000)
	state._tick_support(weaver, 4000)
	_check(target.health == 52 and target.ward_hp == 15, "EMP blocks heal while ward applies")
	state._tick_support(target, 5800)
	_check(target.ward_hp == 0, "Temporary ward expires")
	target.pos += Vector2(160, 0)
	state._tick_support(healer, 7000)
	_check(target.health == 52, "Healing requires proximity")
	state.enemies.clear()
	var splitter := Director.create("Splitter", state.path)
	splitter.health = 0
	state.enemies.append(splitter)
	state.enemies_spawned = state.get_wave_spawn_total()
	state.wave_ready = false
	state.update_simulation(100000)
	_check(state.wave_summons == 3 and state.enemies.size() == 3 and not state.wave_shop_pending,
		"Splitter children must resolve before the Patch")
	var credits := state.gold
	for child in state.enemies:
		_check(child.summoned and child.reward == 0 and child is EnemyScript.SwarmMinion, "No recursive split or reward")
		child.health = 0
	state.enemies_spawned -= 1
	state.next_spawn_ms = 999999
	state.update_simulation(100016)
	_check(state.enemies.is_empty() and state.gold == credits, "Summons cannot farm Credits")
	state.dispose()

func _test_summoned_units_apply_run_hp_multiplier() -> void:
	const Snapshot := preload("res://simulation/core/RunSnapshot.gd")
	var prog := ProgressionScript.new()
	var hardened := prog.get_run_config()
	prog._apply_modifier_to_config("mod_hardened", hardened)
	prog.free()
	for run in [1.0, 1.4, 2.5, 0.00001]:
		var cfg := {"rng_seed": 4242, "run_id": "summons", "mode": "expert"}
		if run == 1.4:
			cfg.merge(hardened, true)
		elif run != 1.0:
			cfg.hp_mult_enemies = run
		var gs := GameStateScript.new(_MAPS.MAPS[0].path, cfg, 0)
		gs.wave = 10
		gs.stat_waves_survived = 9
		if run == 1.4:
			var restored := Snapshot.decode(JSON.parse_string(JSON.stringify(Snapshot.encode(gs))))
			gs.dispose()
			_check(restored != null, "Hardened checkpoint decodes")
			if restored == null:
				continue
			gs = restored
		_check(is_equal_approx(gs._enemy_hp_mult, run), "Summon fixture run multiplier %s" % run)
		_check_summon_pulses(gs, run)
		gs.dispose()
		for source in ["Splitter", "Volatile", "BossSwarmCarrier"]:
			_check_death_summons(cfg, run, source)
		if run == 1.4:
			gs = GameStateScript.new(_MAPS.MAPS[0].path, cfg, 0)
			gs.wave = 60
			gs.stat_waves_survived = 60
			gs.game_state = "won"
			_check(gs.begin_endless(), "Enter generated waves")
			var first := gs._current_enemy_hp_multiplier()
			gs.wave = 66
			gs.wave_shop_pending = false
			gs.stat_waves_survived = 65
			_check(not gs.schedule().is_empty() and is_equal_approx(
				gs._current_enemy_hp_multiplier(), first * 1.08), "Generated wave adds pressure")
			_check_summon_pulses(gs, run)
			gs.dispose()

func _check_summon_pulses(gs: GameState, run: float) -> void:
	var queued := gs.get_wave_spawn_total()
	var total := 0
	for source in ["BroodEngine", "BossBrood", "BossArchon", "BossSingularity"]:
		if gs.endless and source == "BossArchon":
			continue  # The three pod sources together exhaust the 24-summon budget.
		var unit := GameState.Director.create(source, gs.path)
		var times := [1600, 4900]
		if source == "BossSingularity":
			unit.health = unit.max_health / 2
			times = [700, 1600]
		elif source != "BroodEngine":
			times.append(8200)
		var pending := []
		gs._chapter_ability(unit, 0, pending)
		for due in times:
			var label := "%s wave %d x%s at %d" % [source, gs.wave, run, due]
			gs._chapter_ability(unit, due - 1, pending)
			_check(pending.is_empty(), label + " waits for timer")
			gs._chapter_ability(unit, due, pending)
			var expected := {"SwarmMinion": 2 if source == "BroodEngine" else 4}
			if source == "BossArchon":
				expected = {"Restorer": 1, "WardWeaver": 1}
			var counts := {}
			for child in pending:
				counts[child.type_name] = counts.get(child.type_name, 0) + 1
				_check_summon_hp(gs, child, run, label, false)
			_check(counts == expected, label + " composition %s" % counts)
			total += 2 if source in ["BroodEngine", "BossArchon"] else 4
			_check(gs.wave_summons == total and gs.wave_target_count() == queued + total
				and gs.get_wave_spawn_total() == queued and gs.enemies_spawned == 0,
				label + " updates HUD without extending queue")
			gs.enemies.append_array(pending)
			pending.clear()
		gs._chapter_ability(unit, 11500, pending)
		_check(pending.is_empty(), "%s pulse limit" % source)
	if gs.endless:
		var overflow := []
		gs._summon_pod(GameState.Director.create("BroodEngine", gs.path), 2, overflow)
		_check(overflow.is_empty() and total == GameState.Director.SUMMON_LIMIT, "Endless summon limit")
	_check_summon_rewards(gs, false)

func _check_death_summons(cfg: Dictionary, run: float, source: String) -> void:
	var gs := GameStateScript.new(_MAPS.MAPS[0].path, cfg, 0)
	gs.wave = 10
	var carrier := source == "BossSwarmCarrier"
	var parent := GameState.Director.create("Enemy" if source == "Volatile" else source, gs.path)
	if source == "Volatile":
		parent.modifiers.append("Volatile")
	parent.health = 0
	gs.enemies.append(parent)
	gs.wave_ready = false
	var queued := gs.get_wave_spawn_total()
	gs.enemies_spawned = queued
	gs.update_simulation(100000)
	var count := 4 if carrier else (3 if source == "Splitter" else 2)
	var label := "%s x%s" % [source, run]
	_check(gs.enemies.size() == count and gs.wave_summons == count and not gs.wave_shop_pending
		and gs.wave_target_count() == queued + count and gs.enemies_spawned == queued,
		label + " death spawns block completion without changing queue")
	for child in gs.enemies:
		_check(child is EnemyScript.SwarmMinion and (carrier or child.reward == 0), label + " minion")
		_check_summon_hp(gs, child, run, label, carrier)
	_check_summon_rewards(gs, carrier)
	gs.dispose()

func _check_summon_hp(gs: GameState, child: Enemy, run: float, label: String, carrier: bool) -> void:
	var base := GameState.Director.create(child.type_name, gs.path).health
	var wave_hp := float(base) * gs._current_enemy_hp_multiplier()
	# Carrier drops retain their original truncation and reward eligibility.
	var hp := maxi(1, int(wave_hp * run) if carrier else roundi(wave_hp * run))
	if run > 1.0:
		_check(hp != roundi(wave_hp) and hp != roundi(wave_hp * run * run),
			label + " distinguishes omitted and doubled multipliers")
	if gs.wave == 10 and run == 1.4 and child is EnemyScript.SwarmMinion:
		_check(hp == (169 if carrier else 170), label + " distinguishes truncation from rounding")
	_check(child.health == hp and child.max_health == hp and child.summoned == (not carrier),
		"%s %s HP %d/%d expected %d, summoned=%s" % [
			label, child.type_name, child.health, child.max_health, hp, child.summoned])

func _check_summon_rewards(gs: GameState, carrier: bool) -> void:
	var before := gs.gold
	for child in gs.enemies:
		child.health = 0
	gs.wave_ready = false
	gs.enemies_spawned = gs.get_wave_spawn_total() - 1
	gs.next_spawn_ms = 999999
	gs.update_simulation(100016)
	_check(gs.enemies.is_empty() and (gs.gold > before if carrier else gs.gold == before),
		"Only carrier minions award Credits")


func _test_emp_regeneration() -> void:
	for speed in [1, 2, 3]:
		var state := _make_straight_state()
		state.wave_ready = false
		state.next_spawn_ms = 999999999
		state.speed_multiplier = float(speed)
		var boss := EnemyScript.BossRegenerator.new(state.path)
		boss.health = 300
		boss.max_health = 600
		state.enemies.append(boss)
		var coil := TowerScript.new(Vector2(100, 100), "lightning", 1)
		coil.tracker.path_levels["Bottom"] = 1
		var wall := 100000
		state.update_simulation(wall)
		state.apply_hit(coil, boss, 1, state.sim_now())
		_check(boss.disrupt_until == 1200, "EMP starts on the simulation clock")
		for tick in range(10):
			wall += 10
			state.update_simulation(wall)
		state.apply_hit(coil, boss, 1, state.sim_now())
		_check(boss.disrupt_until == state.sim_now() + 1200, "EMP refreshes without stacking")
		var hp: int = boss.health
		boss.regen_accum = 0.25
		for tick in range(120 / speed):
			wall += 10
			state.update_simulation(wall)
		_check(boss.health == hp and is_equal_approx(boss.regen_accum, 0.25),
			"EMP suppresses healing through expiry at %dx" % speed)
		boss.disrupt_until = state.sim_now() + 5
		state.update_simulation(wall + 10)
		var expected: float = 0.25 + 45.0 * (10 * speed - 5) / 1000.0
		_check(is_equal_approx(float(boss.health - hp) + boss.regen_accum, expected),
			"Only post-expiry fractions heal at %dx" % speed)
		state.dispose()

func _test_boss_regen_works_at_sixty_fps() -> void:
	var state := _make_straight_state()
	state.wave_ready = false
	state.next_spawn_ms = 999999999
	var boss := EnemyScript.BossRegenerator.new(state.path)
	boss.health = 100
	boss.max_health = 600
	state.enemies.append(boss)
	state.update_simulation(100000)
	for i in range(1, 63):  # 1 second at 16ms
		state.update_simulation(100000 + i * 16)
	var gained: int = boss.health - 100
	_check(gained >= 43 and gained <= 47,
		"BossRegenerator heals ~45 HP/s at 60fps (got %d)" % gained)
	state.dispose()

func _test_mage_vulnerability_applies_to_hit() -> void:
	var state := _make_state()
	var mage := TowerScript.new(Vector2(100, 100), "mage", 1)
	mage.tracker.path_levels["Bottom"] = 5
	var target := EnemyScript.new(state.path)
	target.health = 100000
	target.max_health = 100000
	state.enemies.append(target)
	state.apply_hit(mage, target, 100, 1000)
	var lost: int = 100000 - target.health
	_check(lost == 130, "mage Bottom L5 Vulnerability Exploit applies +30%% to the hit (got %d)" % lost)
	# Any other tower also benefits while the debuff is active.
	var archer := TowerScript.new(Vector2(100, 100), "archer", 2)
	state.apply_hit(archer, target, 100, 1100)
	var second_lost: int = 100000 - lost - target.health
	_check(second_lost == 130, "vulnerability applies to other towers too (got %d)" % second_lost)
	state.dispose()

func _test_projectile_swept_hit_at_high_speed() -> void:
	var state := _make_straight_state()
	state.wave_ready = false
	state.next_spawn_ms = 999999999
	state.speed_multiplier = 3.0
	var target := EnemyScript.new(state.path)
	target.pos = Vector2(300, 300)
	target.health = 100000
	target.max_health = 100000
	target.frozen_until = 1 << 40   # stationary target
	state.enemies.append(target)
	var tower := TowerScript.new(Vector2(100, 300), "archer", 1)
	tower.game_state = state
	var projectile := ProjectileScript.new(Vector2(100, 300), target, tower, 10, 100000, 0)
	state.projectiles.append(projectile)
	# A 3x-speed step moves ~81px; the swept segment must register the hit even
	# though the end point can leap past the target's hit radius.
	for i in range(1, 6):
		state.update_simulation(100000 + i * 50)
	_check(target.health < 100000, "swept collision registers a high-speed projectile hit")
	_check(state.projectiles.is_empty(), "high-speed projectile is consumed instead of orbiting")
	state.dispose()

func _test_wave_shop_actions_require_pending() -> void:
	var state := _make_state()
	state.wave_ready = false
	var gold_before: int = state.gold
	var pick: Dictionary = state.apply_action({"type": "wave_shop_pick", "card_id": "war_chest"}, 1000)
	var skip: Dictionary = state.apply_action({"type": "wave_shop_skip"}, 1000)
	_check(not pick.get("success", true), "wave_shop_pick is rejected when no shop is pending")
	_check(not skip.get("success", true), "wave_shop_skip is rejected when no shop is pending")
	_check(state.gold == gold_before and not state.wave_ready,
		"rejected wave-shop actions do not grant cards or start the wave")
	state.dispose()

func _test_discount_sell_has_no_profit_loop() -> void:
	var state := _make_state()
	state.wave = 2
	state.gold = 1000
	state._ws_cost_discount = 0.75
	var placed: Dictionary = state.apply_action(
		{"type": "place_tower", "tower_type": "archer", "pos": Vector2(300, 200)}, 1000)
	_check(placed.get("success", false), "discounted tower placement succeeds")
	var sold: Dictionary = state.apply_action(
		{"type": "sell_tower", "tower_id": placed.get("tower_id", -1)}, 1000)
	_check(sold.get("success", false), "discounted tower can be sold")
	_check(state.gold < 1000, "discount buy + sell does not create gold (got %d)" % state.gold)
	state.dispose()

func _test_dead_enemy_does_not_leak() -> void:
	var state := GameStateScript.new([Vector2(0, 300), Vector2(200, 300)], {}, 0)
	state.wave_ready = false
	state.next_spawn_ms = 999999999
	var enemy := EnemyScript.new(state.path)
	enemy.pos = Vector2(199, 300)
	enemy.health = 1
	enemy.burn_dps = 200
	enemy.burn_until = 999999999
	state.enemies.append(enemy)
	var lives_before: int = state.lives
	state.update_simulation(100000)
	state.update_simulation(100016)
	_check(state.lives == lives_before,
		"an enemy killed by burn does not also leak a life (lives %d -> %d)" % [lives_before, state.lives])
	state.dispose()

func _test_spawn_pacing_scales_with_speed() -> void:
	# Spawn pacing is expressed in simulation time, so the sim-clock gap between
	# spawns must be identical at every speed. Wall time then compresses by the
	# speed multiplier automatically because the sim clock advances faster.
	# (The previous contract divided the interval by speed on the wall clock,
	# which is exactly the dual-time-model bug this refactor removes.)
	var gaps: Dictionary = {}
	for mult in [1.0, 2.0, 3.0]:
		var st := _make_state()
		st.spawn_interval_ms = 600
		st.wave_enemy_total = 100
		st.speed_multiplier = mult
		st._sim_ms = 1000.0
		st.spawn_enemy(1000)
		gaps[mult] = st.next_spawn_ms - 1000
		st.dispose()
	_check(gaps[1.0] == 600, "1x spawn gap is the full interval (got %d)" % gaps[1.0])
	_check(gaps[1.0] == gaps[2.0] and gaps[2.0] == gaps[3.0],
		"2x and 3x use the same sim-clock spawn gap (1x=%d, 2x=%d, 3x=%d)"
			% [gaps[1.0], gaps[2.0], gaps[3.0]])

func _test_projectile_lifetime_is_bounded() -> void:
	var state := _make_straight_state()
	state.wave_ready = false
	state.next_spawn_ms = 999999999
	var target := EnemyScript.new(state.path)
	target.pos = Vector2(300, 300)
	target.health = 100000
	target.max_health = 100000
	target.frozen_until = 1 << 40
	state.enemies.append(target)
	var tower := TowerScript.new(Vector2(100, 300), "archer", 1)
	tower.game_state = state
	var projectile := ProjectileScript.new(Vector2(100, 300), target, tower, 10, -5000, 0)
	state.projectiles.append(projectile)
	state.update_simulation(0)
	state.update_simulation(16)
	_check(state.projectiles.is_empty(),
		"projectiles older than PROJECTILE_MAX_FLIGHT_MS are despawned")
	_check(target.health == 100000, "expired projectile deals no damage")
	state.dispose()

func _test_opening_waves_have_no_stealth_or_flying() -> void:
	for wave_num in [1, 2]:
		var state := _make_state()
		state.wave = wave_num
		state.enemies_spawned = 0
		state.wave_enemy_total = 1000
		state.enemies.clear()
		for i in range(200):
			state.spawn_enemy(1000 + i)
		var bad: int = 0
		for enemy in state.enemies:
			if enemy.stealthed or enemy.flying:
				bad += 1
		_check(bad == 0, "wave %d opening spawns no stealth/flying enemies (got %d)" % [wave_num, bad])
		state.dispose()

func _test_stealth_vision_paths() -> void:
	var archer := TowerScript.new(Vector2(100, 100), "archer", 1)
	_check(not archer.can_see_stealth(), "archer at Bottom 0 cannot see stealth")
	archer.tracker.path_levels["Bottom"] = 1
	_check(archer.can_see_stealth(), "archer Bottom L1 can see stealth")
	var frost := TowerScript.new(Vector2(100, 100), "frost", 2)
	_check(frost.can_see_stealth(), "frost can see stealth")
	var mage := TowerScript.new(Vector2(100, 100), "mage", 3)
	_check(not mage.can_see_stealth(), "mage remains stealth-blind")
	var cannon := TowerScript.new(Vector2(100, 100), "cannon", 4)
	_check(not cannon.can_see_stealth(), "cannon remains stealth-blind")

func _test_cannon_can_target_flying() -> void:
	var state := _make_state()
	var cannon := TowerScript.new(Vector2(100, 100), "cannon", 1)
	var drone := EnemyScript.FlyingDrone.new(state.path)
	drone.pos = Vector2(120, 100)
	drone.stealthed = false   # isolate the flying rule
	state.enemies.append(drone)
	var target = cannon.select_target(state.enemies, 1000)
	_check(target == drone, "cannon can target non-stealth flying enemies")
	state.dispose()

func _test_incompatible_modifiers_rejected() -> void:
	var prog = ProgressionScript.new()
	_check(not prog._modifiers_compatible("mod_sudden_death", "mod_glass_cannon"),
		"Sudden Death + Glass Cannon stack is rejected")
	_check(not prog._modifiers_compatible("mod_blitz", "mod_hardened"),
		"Blitz + Hardened stack is rejected")
	_check(prog._modifiers_compatible("mod_blitz", "mod_iron_economy"),
		"compatible modifier pair is allowed")
	prog.free()

# --- Kill attribution (Workstream B3) ---------------------------------------

func _test_kill_attribution_direct_and_splash() -> void:
	var state := _make_state()
	# Cannon with Siege splash (Top L1) kills a neighbor via splash only.
	var cannon := TowerScript.new(Vector2(480.0, 420.0), "cannon", 1)
	cannon.game_state = state
	cannon.tracker.path_levels["Top"] = 1
	var target := EnemyScript.new(state.path)
	target.pos = Vector2(500, 500)
	target.health = 10
	var neighbor := EnemyScript.new(state.path)
	neighbor.pos = Vector2(540, 500)
	neighbor.health = 1          # dies to the 65% splash, not to the direct hit
	state.enemies.append(target)
	state.enemies.append(neighbor)
	state.apply_hit(cannon, target, 100, 1000)
	_check(state.stat_enemies_killed == 2, "direct hit + splash deaths both count (got %d)"
		% state.stat_enemies_killed)
	_check(int(state.stat_tower_kills_by_type.get("cannon", 0)) == 2,
		"splash kills are credited to the cannon (got %d)"
			% int(state.stat_tower_kills_by_type.get("cannon", 0)))
	state.dispose()

func _test_kill_attribution_burn() -> void:
	# A mage applies burn, then an archer keeps attacking; the enemy dies to the
	# burn tick and the kill must go to the mage.
	var state := GameStateScript.new([Vector2(0, 300), Vector2(2000, 300)], {}, 0)
	state.wave_ready = false
	state.next_spawn_ms = 999999999
	var mage := TowerScript.new(Vector2(100, 300), "mage", 1)
	mage.game_state = state
	mage.tracker.path_levels["Top"] = 1
	var enemy := EnemyScript.new(state.path)
	enemy.pos = Vector2(120, 300)
	enemy.speed = 0.0
	enemy.health = 400
	enemy.max_health = 400
	state.enemies.append(enemy)
	# Apply a burn via a real mage hit.
	state.apply_hit(mage, enemy, 10, 1000)
	_check(enemy.burn_source_type == "mage", "burn is attributed to the mage that applied it")
	# Force the enemy to die to its next burn tick.
	enemy.health = 1
	enemy.burn_dps = 1000
	enemy.burn_until = 999999999
	state.update_simulation(1000)
	state.update_simulation(1016)
	_check(state.stat_enemies_killed == 1, "burn death counts exactly one kill (got %d)"
		% state.stat_enemies_killed)
	_check(int(state.stat_tower_kills_by_type.get("mage", 0)) == 1,
		"burn death is credited to the mage (got %d)"
			% int(state.stat_tower_kills_by_type.get("mage", 0)))
	_check(int(state.stat_tower_kills_by_type.get("archer", 0)) == 0,
		"burn death is not credited to an unrelated tower")
	state.dispose()

func _test_kill_not_double_counted() -> void:
	var state := _make_state()
	var tower := TowerScript.new(Vector2(100, 100), "archer", 1)
	tower.game_state = state
	var enemy := EnemyScript.new(state.path)
	enemy.health = 1
	state.enemies.append(enemy)
	state.apply_hit(tower, enemy, 500, 1000)
	_check(enemy.death_processed, "death is marked processed on the killing hit")
	var kills_after_hit: int = state.stat_enemies_killed
	# A second hit on an already-dead enemy must be a no-op.
	state.apply_hit(tower, enemy, 500, 1100)
	_check(state.stat_enemies_killed == kills_after_hit,
		"a second hit on a dead enemy does not add a kill (%d vs %d)"
			% [state.stat_enemies_killed, kills_after_hit])
	# The removal pass must not add another kill either.
	state.update_simulation(1000)
	state.update_simulation(1016)
	_check(state.stat_enemies_killed == kills_after_hit,
		"the dead-enemy removal pass does not double-count (%d vs %d)"
			% [state.stat_enemies_killed, kills_after_hit])
	state.dispose()

# --- Status stacking (Workstream B4) ---------------------------------------

func _test_vulnerability_expiry_contract() -> void:
	var state := _make_state()
	var strong := TowerScript.new(Vector2(100, 100), "mage", 1)
	strong.tracker.path_levels["Bottom"] = 5      # 1.30x
	var weak := TowerScript.new(Vector2(100, 100), "mage", 2)
	weak.tracker.path_levels["Bottom"] = 1        # 1.06x
	var target := EnemyScript.new(state.path)
	target.health = 1000000
	target.max_health = 1000000
	state.enemies.append(target)

	# Strong vulnerability, applied at t=1000, expires at t=3500.
	state.apply_hit(strong, target, 100, 1000)
	_check(is_equal_approx(target.vulnerable_mult, 1.30),
		"strong vulnerability sets 1.30x (got %.2f)" % target.vulnerable_mult)

	# After it expires, a WEAK application must not revive the 1.30x value.
	state.apply_hit(weak, target, 100, 4000)
	_check(is_equal_approx(target.vulnerable_mult, 1.06),
		"an expired strong multiplier does not reactivate on a weak application (got %.2f)"
			% target.vulnerable_mult)
	var lost: int = 1000000 - target.health
	# Both hits at base 100: first 130, second (weak) 106 => 236 total.
	_check(lost == 236, "damage reflects the corrected vulnerability stack (got %d)" % lost)
	state.dispose()

# --- Wave-shop authority (Workstream C1) ------------------------------------

func _test_wave_shop_offers_authoritative() -> void:
	var state := _make_state()
	state.wave_shop_pending = true
	state.wave_ready = false
	var offers: Array = state.get_wave_shop_offers()
	_check(offers.size() == 3, "wave shop offers exactly 3 cards (got %d)" % offers.size())
	var ids: Array = offers.map(func(c): return str(c.get("id", "")))
	_check(ids.size() == 3 and not ids.has(""),
		"every offered card has a real id %s" % str(ids))

	# A card that exists in the catalogue but was NOT offered must be refused.
	var not_offered := ""
	for card in ["windfall", "life_recover", "dmg_wave", "slow_wave", "discount",
			"frost_vanguard", "gold_wave", "expose", "rapid_spawn"]:
		if not ids.has(card):
			not_offered = card
			break
	if not_offered == "":
		_check(true, "all standard cards were offered; skipping un-offered case")
	else:
		var gold_before: int = state.gold
		var lives_before: int = state.lives
		var res: Dictionary = state.apply_action(
			{"type": "wave_shop_pick", "card_id": not_offered}, 1000)
		_check(not res.get("success", true),
			"a catalogue card that was not offered is rejected (%s)" % not_offered)
		_check(state.gold == gold_before and state.lives == lives_before,
			"a rejected un-offered card does not mutate economy")
		_check(state.wave_shop_pending, "a rejected card leaves the shop pending")

	# An offered card is accepted exactly once.
	var chosen: String = ids[0]
	var ok: Dictionary = state.apply_action({"type": "wave_shop_pick", "card_id": chosen}, 1000)
	_check(ok.get("success", false), "an offered card is accepted (%s)" % chosen)
	_check(not state.wave_shop_pending, "accepting a card closes the shop gate")
	_check(state.get_wave_shop_offers().is_empty(), "offers are cleared after a pick")
	state.dispose()

func _test_wave_shop_duplicate_action_rejected() -> void:
	var state := _make_state()
	state.wave_shop_pending = true
	state.wave_ready = false
	var offers: Array = state.get_wave_shop_offers()
	var chosen: String = str(offers[0].get("id", ""))
	var first: Dictionary = state.apply_action({"type": "wave_shop_pick", "card_id": chosen}, 1000)
	_check(first.get("success", false), "first pick succeeds")
	var gold_after: int = state.gold
	var lives_after: int = state.lives
	var second: Dictionary = state.apply_action({"type": "wave_shop_pick", "card_id": chosen}, 1000)
	_check(not second.get("success", true),
		"replaying the same card cannot apply the bonus twice")
	_check(state.gold == gold_after and state.lives == lives_after,
		"duplicate pick does not mutate economy")
	state.dispose()

func _test_sudden_death_excludes_healing_everywhere() -> void:
	var cards = load("res://data/wave_shop_cards.gd")
	var standard: Array = cards.filtered_pool(["mod_sudden_death"])
	var milestone: Array = cards.milestone_pool(["mod_sudden_death"])
	var standard_has_heal: bool = standard.any(func(c): return c["id"] == "life_recover")
	var milestone_has_heal: bool = milestone.any(func(c): return c["id"] == "emergency_protocol")
	_check(not standard_has_heal, "Sudden Death removes life_recover from the standard pool")
	_check(not milestone_has_heal,
		"Sudden Death removes emergency_protocol from the milestone pool")
	# Control: without the modifier both heal cards remain available.
	var std_normal: Array = cards.filtered_pool([])
	var ms_normal: Array = cards.milestone_pool([])
	_check(std_normal.any(func(c): return c["id"] == "life_recover"),
		"life_recover is offered without Sudden Death")
	_check(ms_normal.any(func(c): return c["id"] == "emergency_protocol"),
		"emergency_protocol is offered without Sudden Death")

	# End-to-end: a milestone wave shop under Sudden Death never offers healing.
	var state := GameStateScript.new(_MAPS.MAPS[0]["path"], {"modifier_ids": ["mod_sudden_death"]}, 0)
	state.wave = 5
	state.wave_shop_pending = true
	var offers: Array = state.get_wave_shop_offers()
	var has_heal: bool = offers.any(func(c): return c["id"] == "emergency_protocol")
	_check(not has_heal, "wave-5 Sudden Death shop contains no healing card")
	_check(offers.size() == 3, "milestone shop still offers 3 cards (got %d)" % offers.size())
	state.dispose()

# --- Card/rules truthfulness (Workstream C4) --------------------------------

func _test_card_effects_match_descriptions() -> void:
	var state := _make_state()
	state.wave_shop_pending = true
	state.wave_ready = false

	# Entropy Field claims enemies MOVE slower (not spawn slower). Verify the
	# effect is a movement-speed multiplier applied at spawn.
	state._wave_shop_offers = [{"id": "slow_wave"}]
	state.apply_action({"type": "wave_shop_pick", "card_id": "slow_wave"}, 1000)
	_check(is_equal_approx(state._ws_next_spawn_speed_mult, 0.80),
		"Entropy Field sets an 80% spawn movement-speed multiplier (matches desc)")
	# The description says the card affects the NEXT wave: picking it clears the
	# current multiplier so a second application is not silently doubled.
	_check(is_equal_approx(state._ws_spawn_interval_mult, 1.0),
		"Entropy Field does not also change the spawn interval")
	state.dispose()

	# Prep Time claims a longer spawn interval, not slower enemies.
	var state2 := _make_state()
	state2.wave_shop_pending = true
	state2.wave_ready = false
	state2._wave_shop_offers = [{"id": "rapid_spawn"}]
	state2.apply_action({"type": "wave_shop_pick", "card_id": "rapid_spawn"}, 1000)
	_check(is_equal_approx(state2._ws_spawn_interval_mult, 1.40),
		"Prep Time extends the spawn interval by 40% (matches desc)")
	_check(is_equal_approx(state2._ws_next_spawn_speed_mult, 1.0),
		"Prep Time does not also slow enemy movement")
	state2.dispose()

	# Windfall's credit amount must match its wave-band description.
	for wave_band in [[1, 45], [6, 70], [11, 95]]:
		var s := _make_state()
		s.wave = int(wave_band[0])
		s.wave_shop_pending = true
		s.wave_ready = false
		s._wave_shop_offers = [{"id": "windfall"}]
		var before: int = s.gold
		s.apply_action({"type": "wave_shop_pick", "card_id": "windfall"}, 1000)
		_check(s.gold - before == int(wave_band[1]),
			"Windfall at wave %d grants %d credits (got %d)"
				% [wave_band[0], wave_band[1], s.gold - before])
		s.dispose()

	# Emergency Protocol claims +2 Integrity.
	var s3 := _make_state()
	s3.wave = 5
	s3.wave_shop_pending = true
	s3.wave_ready = false
	s3._wave_shop_offers = [{"id": "emergency_protocol"}]
	var lives_before: int = s3.lives
	s3.apply_action({"type": "wave_shop_pick", "card_id": "emergency_protocol"}, 1000)
	_check(s3.lives - lives_before == 2,
		"Emergency Protocol grants exactly +2 Integrity (got %d)" % (s3.lives - lives_before))
	s3.dispose()

# --- Progression reward exploits (Workstream C3) ----------------------------

func _test_buy_sell_has_no_profit_loop() -> void:
	var state := _make_state()
	state.gold = 1000
	var start_gold: int = state.gold
	var cycles: int = 0
	for i in range(40):
		var placed: Dictionary = state.apply_action(
			{"type": "place_tower", "tower_type": "archer", "pos": Vector2(300, 200)}, 1000)
		if not placed.get("success", false):
			break
		state.apply_action({"type": "sell_tower", "tower_id": placed.get("tower_id", -1)}, 1000)
		cycles += 1
	_check(cycles > 0, "buy/sell cycles actually executed (%d)" % cycles)
	_check(state.gold <= start_gold,
		"repeated buy/sell never creates credits (%d -> %d)" % [start_gold, state.gold])
	state.dispose()

func _test_early_sell_refunds_paid_not_list_price() -> void:
	# On wave 1-3 the sell rate is 90%. Refund must be 90% of what was paid, not
	# of the list price, or a discount card would let a buy/sell cycle profit.
	var state := _make_state()
	state.wave = 2
	state.gold = 500
	state._ws_cost_discount = 0.75
	var placed: Dictionary = state.apply_action(
		{"type": "place_tower", "tower_type": "archer", "pos": Vector2(300, 200)}, 1000)
	var cost_paid: int = 500 - state.gold
	var sold: Dictionary = state.apply_action(
		{"type": "sell_tower", "tower_id": placed.get("tower_id", -1)}, 1000)
	_check(sold.get("success", false), "discounted tower can be sold")
	_check(int(sold.get("value", 0)) <= cost_paid,
		"sell refund (%.0f) never exceeds discounted cost paid (%d)"
			% [float(sold.get("value", 0)), cost_paid])
	state.dispose()

func _test_restart_does_not_bank_progress() -> void:
	var state := _make_state()
	state.gold = 8000
	state.lives = 1
	state.wave = 9
	state.stat_waves_survived = 8
	var r: Dictionary = state.apply_action({"type": "restart_game"}, 1000)
	_check(r.get("success", false), "restart_game succeeds mid-run")
	_check(state.gold == 300 and state.lives == 10 and state.wave == 1,
		"restart resets credits/integrity/wave")
	_check(state.stat_waves_survived == 0, "restart clears the waves-survived counter")
	_check(state.towers.is_empty() and state.enemies.is_empty(),
		"restart clears entities")
	state.dispose()

func _test_sell_disabled_is_enforced_authoritatively() -> void:
	var state := GameStateScript.new(_MAPS.MAPS[0]["path"], {"sell_disabled": true}, 0)
	state.gold = 500
	var placed: Dictionary = state.apply_action(
		{"type": "place_tower", "tower_type": "archer", "pos": Vector2(300, 200)}, 1000)
	var sold: Dictionary = state.apply_action(
		{"type": "sell_tower", "tower_id": placed.get("tower_id", -1)}, 1000)
	_check(not sold.get("success", true), "sell is rejected when sell_disabled is set")
	_check(sold.get("reason", "") == "sell_disabled", "rejection reason is sell_disabled")
	_check(state.towers.size() == 1, "rejected sell leaves the tower in place")
	state.dispose()

func _test_late_pressure() -> void:
	var state: GameState = _make_state()
	state.wave = 6
	_check(is_equal_approx(state._current_enemy_hp_multiplier(), 1.3375), "opening HP stays unchanged")
	_check(state._current_spawn_interval_ms() == 648, "opening cadence stays unchanged")
	for wave in range(7, 16):
		var hp := state._current_enemy_hp_multiplier()
		var speed := state._current_enemy_speed_multiplier()
		var delay := state._current_spawn_interval_ms()
		state.wave = wave
		_check(state._current_enemy_hp_multiplier() > hp and state._current_enemy_speed_multiplier() > speed
			and state._current_spawn_interval_ms() < delay, "pressure increases on wave %d" % wave)
	_check(state._current_spawn_interval_ms() >= 440, "final spawns leave reaction time")
	state.wave = 10
	state.start_wave()
	state.spawn_enemy(0)
	var carrier: Enemy = state.enemies[0]
	_check(carrier is Enemy.BossSwarmCarrier, "wave ten opens with the Carrier")
	carrier.health = 0
	state.update_simulation(16)
	_check(state.wave_summons == 4 and state.wave_resolved_count() == 1, "Carrier death advances the HUD count")
	_check(state.wave_target_count() == state.get_wave_spawn_total() + 4, "summons never extend the spawn queue")
	state.dispose()

func _test_expert() -> void:
	const D := preload("res://simulation/core/WaveDirector.gd")
	var seen := {}
	_check(D.FORMATIONS.size() == 60 and D.BOSSES.size() == 12, "Campaign length")
	for wave in range(1,61):
		var groups := D.build(913, 2, "expert", wave, 65, 470)
		_check(groups == D.build(913, 2, "expert", wave, 65, 470), "Expert replay")
		var tags := []
		var preview := false
		for entry in groups:
			preview = preview or entry.id == D.FEATURE[wave-1]
			seen[entry.id] = true
			tags.append_array(entry.modifiers)
			_check(D.compatible(entry.id, entry.modifiers), "Legal modifier")
		_check(preview, "Featured enemy present %d" % wave)
		if wave >= 31 and wave <= 36:
			_check(tags == [D.MODIFIERS[wave-31]], "Single introduction")
	_check(seen.size() == 30 and D.ROSTER.size() == 30, "All 18 units and 12 bosses")
	_check(not D.compatible("Enemy", ["Volatile","Veiled"]), "No invisible brood")
	var state := _make_state()
	state.lives = state.starting_capacity + 2
	state._perm_cd_mult = .66
	state._perm_range_mult = 1.28
	state._perm_kill_bonus = 8
	for number in range(31,61):
		state.wave = number
		var offers := state._draw_wave_shop_offers()
		_check(offers.size() == 3, "Three meaningful options after permanent caps")
		for card in offers:
			_check(card.id not in ["life_recover","emergency_protocol","targeting_matrix","adrenaline","bounty_contract"], "No wasted offer")
	var core := D.create("BossSingularity",state.path)
	var pending := []
	core.shields = 0
	core.health = roundi(core.max_health * .66)
	state._chapter_ability(core,0,pending)
	_check(core.stage == 2 and pending.is_empty(), "Warn before swarm")
	for ms in [700,1600,3100]:
		state._chapter_ability(core,ms,pending)
	_check(core.stage == 3 and pending.size() == 8, "Two pods then exposed core")
	for child in pending:
		_check(child.summoned and child.modifiers.is_empty(), "No recursive modifiers")
	state.dispose()

func _test_command_tools() -> void:
	var gs := GameStateScript.new(_MAPS.MAPS[2].path, {"rng_seed": 310, "tower_range_mults":{"sniper":1.25}}, 2)
	gs.gold = 742
	gs.wave = 42
	var offer := gs.patch_preview("windfall")
	_check(offer.balance == 837 and gs.gold == 742, "Windfall quotes spendable Credits without a purchase")
	gs._apply_wave_shop_card("windfall",0)
	_check(gs.gold == offer.balance, "Windfall preview matches actual payout")
	var earnings := gs.patch_preview("gold_wave")
	_check(earnings.low == 0 and earnings.high == 1, "Prospector preview includes late scaling and cap")
	gs.wave = 10
	_check(gs.patch_preview("gold_wave").low == 3 and gs.windfall_amount() == 70, "early wave offers preserved")
	gs._ws_cost_discount = .75
	var pos := Vector2(406,267)
	var result := gs.apply_action({"type":"place_tower","tower_type":"sniper","pos":pos},0)
	_check(result.success and gs.can_undo_placement(), "fresh placement can be reversed")
	if result.success:
		var tower: Tower = gs.towers.back()
		var preview := gs.preview_tower("sniper")
		_check(preview.effective_range() == tower.effective_range() and preview.effective_range() > preview.base_range, "placement uses run range")
		_check(gs.apply_action({"type":"undo_placement"},0).success and gs.gold == 837 and gs.stat_towers_placed == 0 and gs.stat_tower_use_by_type.sniper == 0, "undo returns discounted price and reverses mastery")
		_check(not gs.apply_action({"type":"undo_placement"},0).success, "cannot duplicate an undo refund")
		gs.apply_action({"type":"place_tower","tower_type":"sniper","pos":pos},0)
		gs.start_wave()
		_check(not gs.can_undo_placement(), "wave start seals previous placement")
	gs.dispose()

func _test_endless() -> void:
	const D := preload("res://simulation/core/WaveDirector.gd")
	var valid := true
	var varied := {}
	var peak := 0
	for seed_value in range(8):
		for index in range(160):
			var wave := 61 + index if index < 159 else 9000000000000000000
			var groups := D.generate(seed_value,2,"expert",wave)
			if groups.is_empty() or groups != D.generate(seed_value,2,"expert",wave) or not groups.is_read_only():
				valid = false
				continue
			if index == 0:
				varied[hash(groups)] = true
			var start := 0
			var supports := 0
			var count := 0
			for g in groups:
				valid = valid and g.start == start and g.interval > 0 and g.count > 0 and D.compatible(g.id,g.modifiers)
				start += g.interval*g.count
				count += g.count
				if g.id in D.SUPPORT:
					supports += g.count
			peak = maxi(peak,start)
			valid = valid and groups[0].boss == (wave%5 == 0) and D.spend(groups) <= D.budget(wave)
			valid = valid and supports <= 2 and count <= 64 and start <= 27000 and is_finite(D.pressure(wave)) and D.pressure(wave) < 102.0
	_check(valid and varied.size() > 1,"1280 bounded schedules, eight seeds and extreme indices. Longest spawn window %d ms" % peak)
	# Independent combat fixture, from the end-of-Expert boundary. Oversized
	# reserve lets the soak finish even if the fixture leaks every attacker.
	var gs := GameStateScript.new(_MAPS.MAPS[0].path, {"mode":"expert","rng_seed":912},0)
	gs.wave = 60
	gs.stat_waves_survived = 60
	gs.game_state = "won"
	gs.lives = 5000
	_check(gs.begin_endless() and gs.wave == 61, "Endless follows the authored finale")
	for point in [Vector2(360,240),Vector2(520,245),Vector2(380,370),Vector2(655,250),Vector2(245,365),Vector2(590,445),Vector2(140,230),Vector2(665,400)]:
		var t := gs._configure_tower(Tower.new(point,"sniper",gs.towers.size()+1))
		t.level = 5
		t.tracker.path_levels.Top = 5
		gs.towers.append(t)
	var memory := OS.get_static_memory_usage()
	var started := Time.get_ticks_usec()
	var steps := 0
	var max_tick := 0
	var max_children := 0
	gs.speed_multiplier = 3.0
	while gs.wave <= 85 and steps < 60000 and gs.game_state == "playing":
		if gs.wave_shop_pending:
			gs.apply_action({"type":"wave_shop_skip"},steps*16)
		if gs.wave_ready:
			gs.start_wave()
		steps += 1
		var before := Time.get_ticks_usec()
		gs.update_simulation(steps*16)
		max_tick = maxi(max_tick,Time.get_ticks_usec()-before)
		max_children = maxi(max_children,gs.wave_summons)
		gs.drain_events()
	var elapsed := Time.get_ticks_usec()-started
	print("ENDLESS SOAK wave=%d sim_ms=%d steps=%d elapsed_us=%d mean_us=%d max_us=%d memory_delta=%d peak_live=%d max_children=%d leaks=%d" % [gs.wave,gs.sim_now(),steps,elapsed,elapsed/maxi(steps,1),max_tick,OS.get_static_memory_usage()-memory,gs.peak_live,max_children,5000-gs.lives])
	_check(gs.wave == 86 and gs.peak_live <= D.LIMIT and max_children <= D.SUMMON_LIMIT,"25 generated combat waves including five bosses")
	gs.dispose()
