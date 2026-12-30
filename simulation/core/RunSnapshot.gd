extends RefCounted
## Versioned, object-free save at a build, Patch or secured victory boundary.
## Variant encoding keeps 64-bit RNG state, vectors and colors lossless in JSON.
const Maps := preload("res://data/maps.gd")
const Types := preload("res://data/tower_types.gd")
const VERSION := 1
const FIELDS := [
	"wave", "wave_enemy_total", "spawn_interval_ms", "enemies_spawned", "wave_summons",
	"wave_shop_pending", "wave_ready", "_wave_shop_offers", "game_state", "tower_id_counter",
	"goal", "endless", "entry_goal", "continued", "starting_capacity", "gold", "lives", "_sim_ms", "speed_multiplier",
	"_ws_damage_boost", "_ws_cost_discount", "_ws_next_spawn_speed_mult", "_ws_kill_reward_bonus",
	"_ws_armor_ignore", "_ws_spawn_interval_mult", "_ws_frost_vanguard_remaining", "_ws_expose_active",
	"_perm_cd_mult", "_perm_range_mult", "_perm_kill_bonus", "_variant_deltas",
	"stat_towers_placed", "stat_enemies_killed", "stat_gold_earned", "stat_waves_survived",
	"stat_starting_gold", "stat_kill_gold", "stat_wave_bonus_gold", "stat_patch_gold",
	"stat_gold_spent", "stat_gold_refunded",
	"active_protocols", "energy_debt_paid_block",
	"stat_perfect_waves", "stat_tower_use_by_type", "stat_tower_kills_by_type", "first_leak", "peak_live", "encounters"
]
const TOWER_FIELDS := ["level", "spent_gold", "target_mode", "last_shot_ms", "burst_until",
	"volley_counter", "hit_counter", "drained_until", "suppressed_until"]

static func encode(gs: GameState) -> Dictionary:
	if gs.run_id.is_empty() or not gs.enemies.is_empty() or gs.lives <= 0:
		return {}
	if not gs.wave_ready and not gs.wave_shop_pending and gs.game_state != "won":
		return {}
	var config := gs._run_config.duplicate(true)
	config.rng_seed = gs.run_seed
	config.run_id = gs.run_id
	config.mode = gs.mode
	var state := {}
	for key in FIELDS:
		state[key] = gs.get(key)
	var towers := []
	for tower: Tower in gs.towers:
		if tower.tracker.has_pending_promotion():
			return {}
		var data := {"pos": tower.pos, "type": tower.ttype, "id": tower.id, "paths": tower.tracker.to_dict()}
		for key in TOWER_FIELDS:
			data[key] = tower.get(key)
		towers.append(data)
	var payload := Marshalls.variant_to_base64([config, gs.map_id, state, towers, gs.rng.state,
		gs._offer_rng.state, gs._fx_rng.state], false)
	return {"version": VERSION, "rules": GameState.Director.RULES, "seed": str(gs.run_seed), "endless": gs.endless, "id": gs.run_id, "wave": gs.wave, "map": gs.map_id, "mode": gs.mode,
		"checkpoint": "%s/%d/%s" % [gs.run_id, gs.wave, "pick" if gs.wave_shop_pending else gs.game_state],
		"payload": payload, "checksum": payload.sha256_text()}

static func decode(record: Dictionary) -> GameState:
	if record.get("rules", 1) != GameState.Director.RULES:
		return null
	if record.get("version") != VERSION or not record.get("payload") is String:
		return null
	var payload: String = record.payload
	if payload.length() > 1048576 or payload.sha256_text() != record.get("checksum"):
		return null
	var data = Marshalls.base64_to_variant(payload, false)
	if not data is Array or data.size() != 7 or not data[0] is Dictionary or not data[1] is int:
		return null
	var config: Dictionary = data[0]
	var map_id: int = data[1]
	if map_id < 0 or map_id >= Maps.MAPS.size() or map_id != record.get("map"):
		return null
	if not GameState.Director.GOALS.has(config.get("mode")) or config.get("run_id") != record.get("id"):
		return null
	if not data[2] is Dictionary or not data[3] is Array or data[3].size() > 256:
		return null
	if not data[4] is int or not data[5] is int or not data[6] is int:
		return null
	var state: Dictionary = data[2]
	var gs := GameState.new(Maps.MAPS[map_id].path, config, map_id)
	for key in FIELDS:
		if key in ["encounters", "endless", "entry_goal", "stat_starting_gold", "stat_kill_gold", "stat_wave_bonus_gold", "stat_patch_gold", "stat_gold_spent", "stat_gold_refunded", "active_protocols", "energy_debt_paid_block"] and not state.has(key):
			continue
		if not state.has(key) or typeof(state[key]) != typeof(gs.get(key)):
			gs.dispose()
			return null
		gs.set(key, state[key])
	# Backfill missing keys from old 6-tower checkpoints so Tech tower stats stay valid.
	for ttype in Types.TOWER_TYPES_LIST:
		if not gs.stat_tower_use_by_type.has(ttype):
			gs.stat_tower_use_by_type[ttype] = 0
		if not gs.stat_tower_kills_by_type.has(ttype):
			gs.stat_tower_kills_by_type[ttype] = 0
	if gs.wave != record.get("wave") or gs.wave < 1 or (not gs.endless and gs.wave > gs.goal) or gs.lives < 1 or gs.gold < 0:
		gs.dispose()
		return null
	if not GameState.Director.CHAPTERS.has(gs.goal) or gs.speed_multiplier not in gs.SUPPORTED_SPEEDS:
		gs.dispose()
		return null
	if gs.endless and (gs.entry_goal != gs.goal or gs.wave <= gs.entry_goal or gs.game_state == "won"):
		gs.dispose()
		return null
	if gs.game_state == "won":
		if gs.wave != gs.goal or gs.stat_waves_survived != gs.goal:
			gs.dispose()
			return null
	elif gs.game_state != "playing" or gs.wave_ready == gs.wave_shop_pending or gs.wave != gs.stat_waves_survived + 1:
		gs.dispose()
		return null
	for item in data[3]:
		if not item is Dictionary or not Types.TOWER_TYPES.has(item.get("type")) or not item.get("pos") is Vector2:
			gs.dispose()
			return null
		if not item.get("id") is int or not item.get("paths") is Dictionary or not item.paths.get("path_levels") is Dictionary:
			gs.dispose()
			return null
		for branch in Maps.PATH_KEYS:
			if item.paths.path_levels.get(branch) not in [0, 1, 2, 3, 4, 5]:
				gs.dispose()
				return null
		var tower := Tower.new(item.pos, item.type, item.id)
		for key in TOWER_FIELDS:
			if key in ["suppressed_until", "hit_counter"] and not item.has(key):
				item[key] = 0
			if not item.has(key) or typeof(tower.get(key)) != typeof(item[key]):
				gs.dispose()
				return null
		if item.level < 1 or item.level > 5 or not item.pos.is_finite() or item.target_mode not in Maps.TARGET_MODES:
			gs.dispose()
			return null
		gs._configure_tower(tower)
		for key in TOWER_FIELDS:
			tower.set(key, item[key])
		tower.tracker.from_dict(item.paths)
		gs.towers.append(tower)
	gs.rng.state = data[4]
	gs._offer_rng.state = data[5]
	gs._fx_rng.state = data[6]
	gs.recompute_network_links()
	return gs
