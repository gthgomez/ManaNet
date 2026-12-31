class_name GameState

# Port of GameState from core.py (lines 722-1320).
# Pure simulation — no Nodes, no rendering. Owned by GameScreen.

const _TT   := preload("res://data/tower_types.gd")
const _MAPS := preload("res://data/maps.gd")
const _UP   := preload("res://data/upgrade_paths.gd")

const Director := preload("res://simulation/core/WaveDirector.gd")
const ManaNet := preload("res://simulation/core/ManaNetwork.gd")
const Protocols := preload("res://simulation/core/LegendaryProtocols.gd")
const Reality := preload("res://simulation/core/RealityEngine.gd")
const DistrictMech := preload("res://simulation/core/DistrictMechanics.gd")
const BASE_STARTING_GOLD: int = 300

## Single authoritative resolver for starting resources, campaign length, and
## modifier rules shared by both GameState._init() and pre-game UI previews.
static func resolve_starting_conditions(p_map_id: int, p_mode: String, cfg: Dictionary) -> Dictionary:
	var resolved_mode := p_mode if Director.GOALS.has(p_mode) else "beginner"
	var goal_waves := int(Director.GOALS[resolved_mode])
	var extra_gold := int(cfg.get("extra_gold", 0))
	var extra_lives := int(cfg.get("extra_lives", 0))
	var lives_penalty := maxi(0, int(cfg.get("lives_penalty", 0)))
	var lives_override := int(cfg.get("starting_lives_override", -1))
	var deploy_bonus := 0
	if p_map_id >= 0 and p_map_id < _MAPS.MAPS.size():
		deploy_bonus = int(_MAPS.MAPS[p_map_id].get("deployment_bonus", 0))
	var start_gold := maxi(0, BASE_STARTING_GOLD + extra_gold + deploy_bonus)
	var base_lives := int(Director.LIVES[resolved_mode])
	var start_lives := lives_override if lives_override >= 0 else maxi(1, base_lives + extra_lives - lives_penalty)
	return {
		"mode": resolved_mode,
		"goal": goal_waves,
		"waves": goal_waves,
		"base_gold": BASE_STARTING_GOLD,
		"deployment_bonus": deploy_bonus,
		"extra_gold": extra_gold,
		"gold": start_gold,
		"base_lives": base_lives,
		"extra_lives": extra_lives,
		"lives_penalty": lives_penalty,
		"lives_override": lives_override >= 0,
		"lives": start_lives,
		"rp_mult": float(cfg.get("rp_mult", 1.0)),
		"enemy_hp_mult": float(cfg.get("hp_mult_enemies", 1.0)),
		"enemy_speed_mult": float(cfg.get("speed_mult_enemies", 1.0)),
		"kill_reward_mult": float(cfg.get("kill_reward_mult", 1.0)),
		"wave_bonus_mult": float(cfg.get("wave_bonus_mult", 1.0)),
		"sell_disabled": bool(cfg.get("sell_disabled", false)),
		"disabled_towers": cfg.get("disabled_towers", []).duplicate(),
		"starting_tower": str(cfg.get("starting_tower_type", "")),
	}

var mode := "beginner"
var goal: int = Director.GOALS.beginner
var run_id := ""
var run_seed: int
var starting_capacity := 10
var continued := false
var endless := false
var entry_goal := 0
var encounters := {}
var peak_live := 0
var first_leak := 0
var _groups := []
var _planned_wave := 0
var _planned_count := 0
var _planned_interval := 0
var _planned_total := 0
var _spawn_rng := RandomNumberGenerator.new()

# Simulation collections
var towers: Array      # Array[Tower]
var enemies: Array     # Array[Enemy]
var projectiles: Array # Array[Projectile]
var effects: Array     # Array[Effect]
var particles: Array   # Array[Particle]
var pending_events: Array
# Active deterministic Mana Network tower links (opt-in ruleset; Classic Defense stays unaffected).
var mana_network_enabled: bool = false
var network_links: Array = []
var network_trigger_count: int = 0
var shield_breaks := 0
var network_power_added := 0
var network_pulses := {}
var network_activations := {}
var active_protocols: Array = []
var energy_debt_paid_block: int = -1
var _in_bonus_hit: bool = false
var _mana_storm_last_cycle: int = -1

const MANA_STORM_PERIOD_MS: int = 14000
const MANA_STORM_WARN_START_MS: int = 8000
const MANA_STORM_DISTURB_START_MS: int = 10000

func is_mana_storm_disturbed(sim_ms: int = -1) -> bool:
	if str(active_instability().get("id", "")) != "mana_storm":
		return false
	var t := sim_now() if sim_ms < 0 else sim_ms
	return posmod(t, MANA_STORM_PERIOD_MS) >= MANA_STORM_DISTURB_START_MS

func is_mana_storm_warning(sim_ms: int = -1) -> bool:
	if str(active_instability().get("id", "")) != "mana_storm":
		return false
	var t := sim_now() if sim_ms < 0 else sim_ms
	var phase := posmod(t, MANA_STORM_PERIOD_MS)
	return phase >= MANA_STORM_WARN_START_MS and phase < MANA_STORM_DISTURB_START_MS

func recompute_network_links() -> void:
	# No activity pulses should transfer to links created by a new layout.
	network_pulses.clear()
	if not mana_network_enabled:
		network_links.clear()
		return
	network_links = ManaNet.compute_links(towers)

func active_instability() -> Dictionary:
	return Director.instability_for_wave(wave) if endless else {}

func add_protocol(protocol_id: String) -> bool:
	if not Protocols.can_add(active_protocols, protocol_id):
		return false
	active_protocols.append(protocol_id)
	return true

func has_protocol(protocol_id: String) -> bool:
	return protocol_id in active_protocols

# Run state
var path: Array        # Array[Vector2]
var phase_shifted := false
var map_id: int
var gold: int
var lives: int
var wave: int
var enemies_spawned: int
var wave_enemy_total: int
var wave_summons: int = 0
var spawn_interval_ms: int
var next_spawn_ms: int
var tower_id_counter: int
var game_state: String  # "playing" / "game_over" / "won"
var wave_started: bool
var wave_perfect: bool
var last_message: String
var wave_ready: bool
var paused: bool
var speed_multiplier: float
## Wall-clock ms of the last tick (drives how much sim time to advance).
var _last_sim_ms: int
## Wall-clock ms of the current tick — presentation timestamps only.
var _wall_ms: int
## Authoritative simulation clock in milliseconds. All gameplay timestamps —
## cooldowns, spawn gates, status durations, burn expiry, projectile age — are
## expressed on this clock, which advances by wall_delta * speed_multiplier.
## Presentation-only effects (screen shake, toasts, decorative animation) stay
## on the wall clock. This single clock is what makes 1x/2x/3x inherently equal.
var _sim_ms: float

# Run-config modifiers
var _run_config: Dictionary
var _enemy_hp_mult: float
var _enemy_speed_mult: float
var _kill_reward_mult: float
var _wave_bonus_mult: float
var sell_disabled: bool
var _rp_mult: float
var _disabled_towers: Array
var _tower_damage_mults: Dictionary
var _tower_range_mults: Dictionary
var _tower_cooldown_mults: Dictionary
var _tower_splash_mults: Dictionary
var _variant_deltas: Dictionary
var _default_target_mode: String

const _SPATIAL_CELL_SIZE: float = 120.0
const PROJECTILE_MAX_FLIGHT_MS: int = 2000

# Wave-shop card catalogue. GameState owns offer generation and validation so it
# is the authority; WaveShopModalController renders what GameState offers.
const _WAVE_CARDS_DATA := preload("res://data/wave_shop_cards.gd")

# Legacy entity speeds are px-per-frame at 60 fps (Kivy port units).
const SIM_REFERENCE_FRAME_MS: float = 1000.0 / 60.0
# Upper bound for one *wall-clock* step; pauses, hitches, and debugger stalls
# larger than this advance the sim by at most this much instead of teleporting.
# The value is scaled by speed_multiplier into simulation time.
const MAX_SIM_STEP_MS: float = 50.0

# Run stats
var stat_towers_placed: int
var stat_enemies_killed: int
# Backward-compatible total Credits pool (starting + earned) used by compute_rp().
var stat_gold_earned: int
# Separated economic accounting (excludes starting Credits from earned income).
var stat_starting_gold: int = 0
var stat_kill_gold: int = 0
var stat_wave_bonus_gold: int = 0
var stat_patch_gold: int = 0
var stat_gold_spent: int = 0
var stat_gold_refunded: int = 0
var stat_waves_survived: int
var stat_perfect_waves: int
var stat_tower_use_by_type: Dictionary
var stat_tower_kills_by_type: Dictionary

func earned_credits() -> int:
	return stat_kill_gold + stat_wave_bonus_gold + stat_patch_gold

func economy_summary() -> Dictionary:
	return {
		"starting": stat_starting_gold,
		"combat": stat_kill_gold,
		"wave_bonus": stat_wave_bonus_gold,
		"patch": stat_patch_gold,
		"earned": earned_credits(),
		"spent": stat_gold_spent,
		"refunded": stat_gold_refunded,
		"remaining": gold,
		"total_pool": stat_gold_earned,
	}
var _spatial_grid_cache: Dictionary = {}
var _sim_tick_count: int = 0

# Wave shop bonuses — applied for the current wave, cleared on wave end
var _ws_damage_boost: float = 1.0       # multiplicative damage bonus
var _ws_cost_discount: float = 1.0      # multiplicative cost reduction
var _ws_next_spawn_speed_mult: float = 1.0  # enemy speed multiplier on spawn
var _ws_kill_reward_bonus: int = 0      # flat extra gold per kill
var _ws_armor_ignore: float = 0.0       # fraction of armor ignored this wave
var _ws_spawn_interval_mult: float = 1.0  # spawn interval multiplier
var _ws_frost_vanguard_remaining: int = 0   # pre-chill N enemies on spawn
var _ws_expose_active: bool = false         # strip armor + 10% dmg this wave

# Permanent run bonuses — never cleared between waves
var _perm_cd_mult: float = 1.0       # adrenaline stacks (< 1.0 = faster)
var _perm_range_mult: float = 1.0    # targeting matrix stacks
var _perm_kill_bonus: int = 0        # bounty contract stacks (flat g/kill)

# Wave shop gate — set true when wave ends (non-final); cleared by player card pick
const PATCH_INTERVAL := 5
var wave_shop_pending: bool = false

# The authoritative set of cards offered for the pending wave shop. The UI
# renders exactly these; apply_action only accepts one of them. Generating the
# offer in the simulation (not the view) is what lets validation be strict and
# lets headless full-run harnesses make the same choice a player would.
var _wave_shop_offers: Array = []
## Modifier ids active for this run, used to filter offers and validate picks.
var _active_modifier_ids: Array = []

## Gameplay RNG. Every roll that can change an outcome (spawn type, crits,
## teleport/root procs, alchemy bonus, jitter) draws from here.
var rng := RandomNumberGenerator.new()
## Wave-shop offers. A dedicated stream so offer order does not consume gameplay
## rolls and does not depend on how many particles the frame drew.
var _offer_rng := RandomNumberGenerator.new()
## Presentation RNG. Particle angles, speeds, and lifespans draw from here only.
var _fx_rng := RandomNumberGenerator.new()
## 0 hides combat particles, 1 is the shipped burst, higher values stress FX.
## Scaling this must not change gameplay RNG consumption.
var presentation_particle_scale: int = 1
const SUPPORTED_SPEEDS: Array = [1.0, 2.0, 3.0]

const WAVE_SHOP_OFFER_COUNT: int = 3

# ---------------------------------------------------------------------------
# Construction
# ---------------------------------------------------------------------------

func _init(p_path: Array = [], run_config: Dictionary = {}, p_map_id: int = 0) -> void:
	phase_shifted = false
	path = p_path if not p_path.is_empty() else _MAPS.MAPS[0]["path"]
	map_id = p_map_id
	_run_config = run_config

	_placement_stack.clear()
	towers = []
	enemies = []
	projectiles = []
	effects = []
	particles = []
	pending_events = []

	var cfg := run_config
	var start_cond := resolve_starting_conditions(map_id, str(cfg.get("mode", "beginner")), cfg)
	mode = start_cond.mode
	goal = start_cond.goal
	mana_network_enabled = bool(cfg.get("mana_network_enabled", false))
	network_links = []
	continued = false
	endless = false
	entry_goal = 0
	encounters = {}
	peak_live = 0
	first_leak = 0
	_planned_wave = 0
	run_id = str(cfg.get("run_id", ""))

	# Short single-pass sectors can budget for a broader opening line.
	# This is a per-run credit grant. Purchases and rewards remain unchanged.
	gold = start_cond.gold
	lives = start_cond.lives
	starting_capacity = maxi(1, lives)

	_enemy_hp_mult       = start_cond.enemy_hp_mult
	_enemy_speed_mult    = start_cond.enemy_speed_mult
	_kill_reward_mult    = start_cond.kill_reward_mult
	_wave_bonus_mult     = start_cond.wave_bonus_mult
	sell_disabled        = start_cond.sell_disabled
	_rp_mult             = start_cond.rp_mult
	_disabled_towers     = start_cond.disabled_towers.duplicate()
	_tower_damage_mults  = cfg.get("tower_damage_mults",  {}).duplicate()
	_tower_range_mults   = cfg.get("tower_range_mults",   {}).duplicate()
	_tower_cooldown_mults= cfg.get("tower_cooldown_mults",{}).duplicate()
	_tower_splash_mults  = cfg.get("tower_splash_mults",  {}).duplicate()
	_default_target_mode  = cfg.get("default_target_mode", "first")
	_variant_deltas = {}

	wave = 1
	enemies_spawned = 0
	wave_summons = 0
	wave_enemy_total = 8
	spawn_interval_ms = _current_spawn_interval_ms()
	next_spawn_ms = 0
	tower_id_counter = 0
	game_state = "playing"
	wave_started = false
	wave_perfect = true
	last_message = "Select a tower from the shop, then place it on the map."
	wave_ready = true
	paused = false
	_last_sim_ms = 0
	_wall_ms = 0
	_sim_ms = 0.0
	speed_multiplier = 1.0
	set_speed(float(cfg.get("default_speed", 1.0)))

	stat_towers_placed = 0
	stat_enemies_killed = 0
	stat_starting_gold = gold
	stat_kill_gold = 0
	stat_wave_bonus_gold = 0
	stat_patch_gold = 0
	stat_gold_spent = 0
	stat_gold_refunded = 0
	stat_gold_earned = gold
	stat_waves_survived = 0
	stat_perfect_waves = 0
	var ttypes := _TT.TOWER_TYPES_LIST
	stat_tower_use_by_type = {}
	stat_tower_kills_by_type = {}
	for t in ttypes:
		stat_tower_use_by_type[t] = 0
		stat_tower_kills_by_type[t] = 0

	_ws_damage_boost = 1.0
	_ws_cost_discount = 1.0
	_ws_next_spawn_speed_mult = 1.0
	_ws_kill_reward_bonus = 0
	_ws_armor_ignore = 0.0
	_ws_spawn_interval_mult = 1.0
	_ws_frost_vanguard_remaining = 0
	_ws_expose_active = false
	_perm_cd_mult = 1.0
	_perm_range_mult = 1.0
	_perm_kill_bonus = 0
	wave_shop_pending = false
	_wave_shop_offers = []
	# Seeding: a caller may pass rng_seed for a reproducible run (tests, harness,
	# replays). Otherwise derive from the global stream, so the established
	# seed(N)-then-construct test convention stays reproducible.
	# One seed fans out into isolated streams. Cosmetic consumption cannot
	# change combat rolls or the cards a wave offers.
	var base_seed: int = int(cfg["rng_seed"]) if cfg.has("rng_seed") else randi()
	run_seed = base_seed
	rng.seed = base_seed
	_offer_rng.seed = base_seed ^ 0x9E3779B9
	_fx_rng.seed = base_seed ^ 0x85EBCA6B
	# The run config carries the resolved modifier list when available; fall back
	# to the single primary id for older callers.
	var mod_ids = cfg.get("modifier_ids", [])
	if mod_ids is Array and not mod_ids.is_empty():
		_active_modifier_ids = mod_ids.duplicate()
	elif cfg.get("modifier_id", "") != "":
		_active_modifier_ids = [cfg.get("modifier_id", "")]

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

func dispose() -> void:
	# Break circular references to avoid memory leaks
	for t in towers:
		if t is Object and "game_state" in t:
			t.game_state = null
	for p in projectiles:
		if p is Object and "tower" in p:
			p.tower = null
	
	towers.clear()
	enemies.clear()
	projectiles.clear()
	effects.clear()
	particles.clear()
	pending_events.clear()
	_spatial_grid_cache.clear()

# ---------------------------------------------------------------------------
# Difficulty curves  (exact mirrors of Python methods)
# ---------------------------------------------------------------------------

func _wave_index() -> int:
	return maxi(0, wave - 1)

## Keep the opening intact. Increase pressure through wave 14 so the last
## boss arrives after a full wave at the new spawn cadence.
func _late_wave_pressure() -> float:
	return clampf(float(wave - 6) / 8.0, 0.0, 1.0)

func _current_enemy_hp_multiplier() -> float:
	var idx: float = float(mini(_wave_index(), 14))
	var base := 1.0 + 0.05 * idx + 0.0035 * (idx * idx)
	var chapter_scale := 1.0 + 0.062 * clampi(wave - 15, 0, 45)
	return base * (1.0 + 1.18 * _late_wave_pressure()) * chapter_scale * Director.pressure(wave)

func _current_enemy_speed_multiplier() -> float:
	return 1.0 + 0.006 * float(mini(28, _wave_index())) + 0.10 * _late_wave_pressure()

func _current_spawn_interval_ms() -> int:
	if wave > 15:
		return maxi(395, 480 - 2 * (wave - 16))
	var idx: int = _wave_index()
	var interval: int = 700 - 9 * idx - int(0.3 * float(idx * idx))
	return int(maxi(500, interval) * (1.0 - 0.13 * _late_wave_pressure()))

# ---------------------------------------------------------------------------
# Wave control
# ---------------------------------------------------------------------------

# Only fresh placements are reversible. A purchase, sale or wave boundary
# closes the undo window so a refund cannot duplicate an upgrade or sale.
var _placement_stack: Array[int] = []
# One-wave exercises are disposable. They cannot become campaign checkpoints.
var exercise := ""
var changes_left := -1
var leaks := []
var escape_points := []
var untouched_leaks := 0

func can_undo_placement() -> bool:
	return wave_ready and game_state == "playing" and not _placement_stack.is_empty() \
		and not towers.is_empty() and towers.back().id == _placement_stack.back()

func preview_tower(kind: String) -> Tower:
	return _configure_tower(Tower.new(Vector2.ZERO, kind, -1))

func start_wave() -> void:
	if wave_ready and game_state == "playing":
		_placement_stack.clear()
		leaks.clear()
		wave_ready = false
		next_spawn_ms = sim_now()
		var inst := active_instability()
		if str(inst.get("id", "")) == "energy_debt":
			var block := int((wave - 61) / 10)
			if block > energy_debt_paid_block:
				energy_debt_paid_block = block
				var adv := int(inst.get("debt_advance", 120))
				gold += adv
				stat_patch_gold += adv
				stat_gold_earned += adv
				add_effect("banner", Vector2(_MAPS.WIDTH / 2.0, 56), sim_now(), 1400, -1, 24,
					Color(1.0, 0.82, 0.25), "ENERGY DEBT +%dc" % adv)

## Authoritative simulation time (ms). Advances by wall_delta * speed_multiplier.
func sim_now() -> int:
	return int(_sim_ms)

## Wall-clock time (ms) of the most recent tick — presentation only.
func wall_now() -> int:
	return _wall_ms

# The screen skips idle combat frames. Rebase before its first resumed tick.
func resume_clock(now_ms: int) -> void:
	_last_sim_ms = now_ms
	_wall_ms = now_ms

func toggle_pause() -> void:
	if game_state == "playing":
		paused = !paused

## Accept only the speeds the HUD offers. Anything else leaves the current
## speed unchanged so a bad payload cannot stop, reverse, or NaN the clock.
func set_speed(multiplier: float) -> bool:
	if not is_finite(multiplier):
		return false
	for allowed in SUPPORTED_SPEEDS:
		if is_equal_approx(float(allowed), multiplier):
			speed_multiplier = float(allowed)
			return true
	return false

func enemies_alive() -> int:
	return enemies.size()

func get_tower_by_id(tower_id: int) -> Tower:
	for t in towers:
		if t.id == tower_id:
			return t
	return null

func _spatial_key_for_pos(p: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(floor(p.x / _SPATIAL_CELL_SIZE)), 0, int(ceil(float(_MAPS.WIDTH) / _SPATIAL_CELL_SIZE))),
		clampi(int(floor(p.y / _SPATIAL_CELL_SIZE)), 0, int(ceil(float(_MAPS.HEIGHT) / _SPATIAL_CELL_SIZE)))
	)

func _build_enemy_spatial_grid() -> Dictionary:
	var grid: Dictionary = {}
	for enemy in enemies:
		if enemy.health <= 0:
			continue
		var key: Vector2i = _spatial_key_for_pos(enemy.pos)
		if not key in grid:
			grid[key] = []
		grid[key].append(enemy)
	return grid

func _query_enemy_spatial_grid(grid: Dictionary, center: Vector2, radius: float) -> Array:
	if grid.is_empty():
		return []
	var min_cell: Vector2i = _spatial_key_for_pos(center - Vector2(radius, radius))
	var max_cell: Vector2i = _spatial_key_for_pos(center + Vector2(radius, radius))
	var result: Array = []
	for cy in range(min_cell.y, max_cell.y + 1):
		for cx in range(min_cell.x, max_cell.x + 1):
			var key := Vector2i(cx, cy)
			if key in grid:
				result.append_array(grid[key])
	return result

# ---------------------------------------------------------------------------
# Path distance helpers
# ---------------------------------------------------------------------------

func _path_distance(point: Vector2) -> float:
	# The bypassed section returns at the wave boundary. Keep it build-free.
	var best: float = _point_to_segment_distance(point, Reality.SOUTH.front(), Reality.SOUTH.back()) if phase_shifted else INF
	for i in range(path.size() - 1):
		best = minf(best, _point_to_segment_distance(point, path[i], path[i + 1]))
	return best

func _point_to_segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq == 0.0:
		return point.distance_to(a)
	var t: float = ((point - a).dot(ab)) / ab_len_sq
	t = clampf(t, 0.0, 1.0)
	return point.distance_to(a + ab * t)

# ---------------------------------------------------------------------------
# Tower placement & configuration
# ---------------------------------------------------------------------------

func _tower_purchase_cost(tower_type: String) -> int:
	var cost: int = _TT.TOWER_TYPES[tower_type]["cost"]
	var variant: Dictionary = _variant_deltas.get(tower_type, {})
	if not variant.is_empty():
		cost += int(variant.get("stat_delta", {}).get("cost", 0))
	return maxi(0, int(float(cost) * _ws_cost_discount))

func _configure_tower(tower: Tower) -> Tower:
	if _default_target_mode in _MAPS.TARGET_MODES:
		tower.target_mode = _default_target_mode

	tower.damage_mult_bonus   *= _tower_damage_mults.get(tower.ttype, 1.0)
	tower.range_mult_bonus    *= _tower_range_mults.get(tower.ttype, 1.0)
	tower.cooldown_mult_bonus *= _tower_cooldown_mults.get(tower.ttype, 1.0)
	tower.splash_mult_bonus   *= _tower_splash_mults.get(tower.ttype, 1.0)

	var variant: Dictionary = _variant_deltas.get(tower.ttype, {})
	if not variant.is_empty():
		var sd: Dictionary = variant.get("stat_delta", {})
		tower.variant_key   = variant.get("variant_key", "")
		tower.variant_label = variant.get("label", "")
		tower.variant_badge = variant.get("badge", "")
		var tint = variant.get("visual_tint", null)
		tower.variant_tint  = tint if tint is Color else Color(0, 0, 0, 0)
		tower.tower_name    = variant.get("label", tower.tower_name)
		tower.damage_mult_bonus   *= 1.0 + float(sd.get("damage", 0.0))
		tower.range_mult_bonus    *= 1.0 + float(sd.get("range", 0.0))
		tower.cooldown_mult_bonus *= maxf(0.5, 1.0 + float(sd.get("cooldown", 0.0)))
		tower.base_cost           += int(sd.get("cost", 0))
		tower.spent_gold          += int(sd.get("cost", 0))
		tower.chill_mult_bonus    *= 1.0 + float(variant.get("chill_bonus", 0.0))
		tower.splash_mult_bonus   *= 1.0 + float(variant.get("splash_bonus", 0.0))
		tower.chain_bonus_flat    += int(variant.get("chain_bonus", 0))
	tower.perm_cd_mult = _perm_cd_mult
	tower.perm_range_mult = _perm_range_mult
	tower.game_state = self
	return tower

func can_place_tower(p: Vector2, tower_type: String) -> Array:  # [bool, String]
	if tower_type in _disabled_towers:
		return [false, "Tower disabled by active modifier"]
	var cost: int = _tower_purchase_cost(tower_type)
	if gold < cost:
		return [false, "Not enough gold"]
	if p.y > _MAPS.HEIGHT - 115:
		return [false, "Cannot place on shop area"]
	if _path_distance(p) <= _MAPS.LANE_CLEARANCE:
		return [false, "Too close to the path"]
	for t in towers:
		if p.distance_to(t.pos) <= _MAPS.TOWER_RADIUS * 2 + 4:
			return [false, "Too close to another tower"]
	if p != p.clamp(_MAPS.BUILD_MIN, _MAPS.BUILD_MAX):
		return [false, "Out of bounds"]
	return [true, "OK"]

# ---------------------------------------------------------------------------
# Effects helper
# ---------------------------------------------------------------------------

func add_effect(kind: String, pos: Vector2, now_ms: int,
				duration: int = 350, until_ms_override: int = -1,
				radius: int = 18, color: Color = Color.WHITE,
				text: String = "", dy: float = 0.0,
				target_pos: Vector2 = Vector2.ZERO) -> void:
	# Effects are presentation-only. They are timestamped on the *wall* clock in
	# the same frame the frame loop renders them, so visual durations do not
	# shrink or balloon when the player selects fast-forward.
	var wall_now: int = _wall_ms if _wall_ms != 0 else now_ms
	var final_until: int = until_ms_override if until_ms_override >= 0 else (wall_now + duration)
	var has_tp: bool = target_pos != Vector2.ZERO
	if effects.size() >= 160:
		return
	effects.append(Effect.new(kind, pos, final_until, radius, color, text, wall_now, dy, target_pos, has_tp))

func emit_event(event: Dictionary) -> void:
	pending_events.append(event.duplicate())

func drain_events() -> Array:
	var drained: Array = pending_events.duplicate()
	pending_events.clear()
	return drained

# ---------------------------------------------------------------------------
# Action dispatch  (mirrors apply_action in core.py)
# ---------------------------------------------------------------------------

func apply_action(action: Dictionary, now_ms: int) -> Dictionary:
	if changes_left < 0:
		return _apply_action(action, now_ms)
	var op: String = action.get("type","")
	var charged := op in ["place_tower","upgrade_base","upgrade_path","confirm_promotion","sell_tower","cycle_target_mode"]
	if charged and changes_left == 0:
		return {"success":false, "reason":"No changes left · Start or restart the challenge"}
	var result := _apply_action(action, now_ms)
	if result.get("success",false):
		if charged and not result.get("preview_promotion",false):
			changes_left -= 1
		elif op == "undo_placement":
			changes_left += 1
	return result

func _apply_action(action: Dictionary, now_ms: int) -> Dictionary:
	if action.is_empty():
		return {"success": false, "reason": "no_action"}
	# `now_ms` is whatever the caller has — the UI passes wall time. Gameplay
	# mutations below use the simulation clock only, so a promotion buff cannot
	# be stamped in a different epoch from the combat checks that expire it.
	var gameplay_ms: int = sim_now()
	var action_type: String = action.get("type", "")
	var result: Dictionary = {"success": true, "action": action_type}

	if action_type == "undo_placement":
		if not can_undo_placement():
			return {"success": false, "reason": "No placement to undo"}
		var placed: Tower = towers.pop_back()
		_placement_stack.pop_back()
		gold += placed.spent_gold
		stat_gold_spent = maxi(0, stat_gold_spent - placed.spent_gold)
		stat_towers_placed -= 1
		if stat_tower_use_by_type.has(placed.ttype):
			stat_tower_use_by_type[placed.ttype] -= 1
		placed.game_state = null
		recompute_network_links()
		return {"success": true, "message": "Returned %d Credits" % placed.spent_gold}
	if action_type == "place_tower":
		var tower_type: String = action["tower_type"]
		var p: Vector2 = action["pos"]
		var check: Array = can_place_tower(p, tower_type)
		if not check[0]:
			return {"success": false, "reason": check[1]}
		var cost: int = _tower_purchase_cost(tower_type)
		var tower := _configure_tower(Tower.new(p, tower_type, tower_id_counter))
		tower_id_counter += 1
		towers.append(tower)
		recompute_network_links()
		gold -= cost
		stat_gold_spent += cost
		# Sell value must be based on what was actually paid, not list price,
		# otherwise a discount card enables a buy/sell profit loop.
		tower.spent_gold = cost
		if wave_ready:
			_placement_stack.append(tower.id)
		stat_towers_placed += 1
		if tower_type in stat_tower_use_by_type:
			stat_tower_use_by_type[tower_type] += 1
		last_message = "Placed %s." % tower.tower_name
		add_effect("flash", p, now_ms, 400, -1, 28, tower.color)
		result.merge({"tower_id": tower.id, "message": last_message})
		return result

	if action_type == "select_tower":
		var tower: Tower = get_tower_by_id(action["tower_id"])
		if tower == null:
			return {"success": false, "reason": "tower_not_found"}
		return {"success": true, "tower_id": tower.id, "message": "Selected %s" % tower.tower_name}

	if action_type == "upgrade_base":
		var tower: Tower = get_tower_by_id(action["tower_id"])
		if tower == null:
			return {"success": false, "reason": "tower_not_found"}
		var res: Dictionary = tower.upgrade_base(gold, gameplay_ms)
		if not res["success"]:
			return res
		_placement_stack.clear()
		gold -= res["cost"]
		stat_gold_spent += res["cost"]
		last_message = res["message"]
		if tower.level >= 5:
			add_effect("banner", tower.pos, now_ms, 900, -1, 34, Color(1.0, 0.843, 0.314), "MAXED")
		return res

	if action_type == "upgrade_path":
		var tower: Tower = get_tower_by_id(action["tower_id"])
		if tower == null:
			return {"success": false, "reason": "tower_not_found"}
		var res: Dictionary = tower.try_path_upgrade(gold, action["path"], gameplay_ms)
		if not res["success"]:
			return res
		_placement_stack.clear()
		if res.get("preview_promotion", false):
			last_message = "Confirm %s as secondary path?" % action["path"]
			return res
		gold -= res["cost"]
		stat_gold_spent += res["cost"]
		last_message = res["message"]
		add_effect("flash", tower.pos, now_ms, 500, -1, 30, tower.color)
		return res

	if action_type == "confirm_promotion":
		var tower: Tower = get_tower_by_id(action["tower_id"])
		if tower == null:
			return {"success": false, "reason": "tower_not_found"}
		var res: Dictionary = tower.confirm_promotion(gold, gameplay_ms)
		if not res["success"]:
			return res
		gold -= res["cost"]
		stat_gold_spent += res["cost"]
		last_message = res["message"]
		add_effect("banner", tower.pos, now_ms, 1150, -1, 44, Color(1.0, 0.843, 0.0), "%s PATH" % res["path"])
		return res

	if action_type == "cancel_promotion":
		var tower: Tower = get_tower_by_id(action["tower_id"])
		if tower == null:
			return {"success": false, "reason": "tower_not_found"}
		var res: Dictionary = tower.cancel_promotion()
		if not res["success"]:
			return res
		last_message = res["message"]
		return res

	if action_type == "sell_tower":
		if sell_disabled:
			return {"success": false, "reason": "sell_disabled"}
		var tower: Tower = get_tower_by_id(action["tower_id"])
		if tower == null:
			return {"success": false, "reason": "tower_not_found"}
		_placement_stack.clear()
		var value: int = tower.sell_value(wave)
		gold += value
		stat_gold_refunded += value
		towers = towers.filter(func(t): return t.id != tower.id)
		recompute_network_links()
		last_message = "Sold %s for %d Credits." % [tower.tower_name, value]
		add_effect("flash", tower.pos, now_ms, 450, -1, 30, Color(1.0, 0.706, 0.275))
		return {"success": true, "sold": true, "value": value, "message": last_message}

	if action_type == "cycle_target_mode":
		var tower: Tower = get_tower_by_id(action["tower_id"])
		if tower == null:
			return {"success": false, "reason": "tower_not_found"}
		var idx: int = _MAPS.TARGET_MODES.find(tower.target_mode)
		tower.target_mode = _MAPS.TARGET_MODES[(idx + 1) % _MAPS.TARGET_MODES.size()]
		last_message = "Target mode: %s" % tower.target_mode.capitalize()
		return {"success": true, "tower_id": tower.id, "mode": tower.target_mode, "message": last_message}

	if action_type == "restart_game":
		_init(_MAPS.MAPS[map_id].path if phase_shifted else path, _run_config, map_id)
		return {"success": true, "message": "Game restarted"}

	if action_type == "start_wave":
		if action.get("phase_shift", false):
			var reason := Reality.obstruction(self)
			if not reason.is_empty():
				return {"success": false, "reason": reason}
			path = Reality.route()
			phase_shifted = true
		start_wave()
		return {"success": true, "message": "Wave %d started!" % wave}

	if action_type == "toggle_pause":
		toggle_pause()
		return {"success": true, "message": "Paused" if paused else "Resumed"}

	if action_type == "set_speed":
		var requested = action.get("multiplier", null)
		if not (requested is float or requested is int) or not set_speed(float(requested)):
			return {"success": false, "reason": "invalid_speed"}
		return {
			"success": true,
			"message": "Speed x%d" % int(speed_multiplier),
			"multiplier": speed_multiplier,
		}

	if action_type == "wave_shop_pick":
		if not wave_shop_pending:
			return {"success": false, "reason": "no_wave_shop_pending"}
		var card_id: String = action.get("card_id", "")
		# Authoritative validation: the card must be one this wave actually
		# offered. Generate the offer set now if nothing has asked for it yet, so
		# a pick can never be rejected merely because no frame rendered the modal.
		var offered_ids: Array = get_wave_shop_offers().map(
			func(c): return str(c.get("id", "")))
		if not offered_ids.has(card_id):
			return {"success": false, "reason": "invalid_wave_shop_card", "card_id": card_id}
		_apply_wave_shop_card(card_id, now_ms)
		wave_shop_pending = false
		_wave_shop_offers = []
		wave_ready = true
		return {"success": true, "card_id": card_id, "message": "Bonus applied!"}

	if action_type == "wave_shop_skip":
		if not wave_shop_pending:
			return {"success": false, "reason": "no_wave_shop_pending"}
		wave_shop_pending = false
		_wave_shop_offers = []
		wave_ready = true
		return {"success": true, "message": ""}

	return {"success": false, "reason": "unknown_action:%s" % action_type}

## Cards offered for the pending wave shop, in display order. Empty when no
## shop is pending. The UI must render exactly these.
func get_wave_shop_offers() -> Array:
	if not wave_shop_pending:
		return []
	if _wave_shop_offers.is_empty():
		_wave_shop_offers = _draw_wave_shop_offers()
	return _wave_shop_offers

## Two milestone rewards and one ordinary tactical card after each five clears.
## Preserve the ordinary pool for older saves that were waiting for a pick.
func _draw_wave_shop_offers() -> Array:
	var ordinary: Array = _WAVE_CARDS_DATA.filtered_pool(_active_modifier_ids)
	var pool: Array = _WAVE_CARDS_DATA.milestone_pool(_active_modifier_ids)
	var capped := {
		"life_recover": lives >= starting_capacity + 2,
		"emergency_protocol": lives > starting_capacity,
		"adrenaline": _perm_cd_mult <= .66,
		"targeting_matrix": _perm_range_mult >= 1.28,
		"bounty_contract": _perm_kill_bonus >= 8
	}
	ordinary = ordinary.filter(func(card): return not capped.get(card.id, false))
	_shuffle_with(ordinary, _offer_rng)
	if (wave - 1) % PATCH_INTERVAL != 0:
		return ordinary.slice(0, WAVE_SHOP_OFFER_COUNT)
	pool = pool.filter(func(card): return not capped.get(card.id, false))
	_shuffle_with(pool, _offer_rng)
	var offers := pool.slice(0, WAVE_SHOP_OFFER_COUNT - 1)
	offers.append_array(ordinary.slice(0, WAVE_SHOP_OFFER_COUNT - offers.size()))
	return offers

## Pure ranking over the current offer. Use only checkpointed state so a reload
## gives the same answer. Equal scores keep the first displayed card.
func recommended_patch() -> Dictionary:
	if not wave_shop_pending or _wave_shop_offers.is_empty():
		return {}
	var cheapest := 2147483647
	for kind in _TT.TOWER_TYPES_LIST:
		if kind not in _disabled_towers:
			cheapest = mini(cheapest, _tower_purchase_cost(kind))
	var short_on_gold := gold < cheapest * 2
	var missing := starting_capacity - lives
	var critical := missing > 0 and (lives <= 2 or lives * 2 <= starting_capacity)
	var investment := 0
	for tower: Tower in towers:
		investment += tower.level
		for tier in tower.tracker.path_levels.values():
			investment += int(tier)
	# A sparse or under-upgraded defense falls behind as waves get harder.
	var weak := not towers.is_empty() and investment < 2 + ceili(float(wave) / 3.)
	var best := {}
	var best_score := -1
	for card in _wave_shop_offers:
		var id := str(card.id)
		var score := 0
		var reason := ""
		match id:
			"life_recover", "emergency_protocol":
				if "mod_sudden_death" in _active_modifier_ids:
					continue
				score = (120 if critical else (76 if missing > 0 else 25)) + (2 if id == "emergency_protocol" else 1)
				reason = "Low Integrity" if missing > 0 else "Extra Integrity"
			"windfall", "war_chest":
				score = (100 if short_on_gold or towers.is_empty() else 30) + int(patch_preview(id).gain / 10)
				reason = "Low Credits" if short_on_gold else "Build funds"
			"adrenaline", "dmg_wave", "expose":
				score = (90 if weak else 60) + int({"adrenaline": 3, "dmg_wave": 2, "expose": 1}[id])
				reason = "Low firepower" if weak else "More damage"
			"bounty_contract", "gold_wave":
				score = (94 if short_on_gold and not towers.is_empty() else 45) + (5 if id == "bounty_contract" else 0)
				reason = "Kill income"
			"discount":
				score = 99 if short_on_gold and gold >= int(cheapest * 0.75) else 32
				reason = "Cheaper builds"
			"targeting_matrix":
				score = 58
				reason = "More coverage"
			"slow_wave", "rapid_spawn", "frost_vanguard":
				score = 70 if critical or weak else 39
				reason = "More time to fire"
			_:
				continue
		if score > best_score:
			best_score = score
			best = {"id": id, "label": card.label, "reason": reason}
	return best

func _shuffle_with(pool: Array, stream: RandomNumberGenerator) -> void:
	for i in range(pool.size() - 1, 0, -1):
		var j: int = stream.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

func _is_valid_wave_shop_card(card_id: String) -> bool:
	for card in _WAVE_CARDS_DATA.CARDS:
		if str(card.get("id", "")) == card_id:
			return true
	for card in _WAVE_CARDS_DATA.MILESTONE_CARDS:
		if str(card.get("id", "")) == card_id:
			return true
	return false

func windfall_amount() -> int:
	return 45 if wave <= 5 else (70 if wave <= 10 else 95)

func scaled_kill_payout(raw: int) -> int:
	return mini(14, ceili(raw * 0.26)) if wave > 15 else raw

## Amounts are computed before the player commits. A cap can reduce even
## a permanent upgrade's marginal benefit to zero.
func patch_preview(id: String) -> Dictionary:
	match id:
		"windfall", "war_chest":
			var amount := windfall_amount() if id == "windfall" else 80
			return {"gain": amount, "balance": gold + amount}
		"life_recover", "emergency_protocol":
			return {"integrity": lives + (2 if id == "emergency_protocol" else 1)}
		"targeting_matrix":
			return {"range": minf(1.28, _perm_range_mult * 1.05)}
		"adrenaline":
			return {"cooldown": maxf(0.66, _perm_cd_mult * 0.92)}
		"gold_wave", "bounty_contract":
			var bonus := 3 if id == "gold_wave" else mini(2, 8 - _perm_kill_bonus)
			var low := bonus
			var high := 0
			# All higher raw amounts have reached the late-game limit.
			for raw in range(1, 55):
				var diff := scaled_kill_payout(raw + bonus) - scaled_kill_payout(raw)
				low = mini(low, diff)
				high = maxi(high, diff)
			return {"bonus": bonus, "low": low, "high": high}
	return {}

func _apply_wave_shop_card(card_id: String, now_ms: int) -> void:
	var mid := Vector2(_MAPS.WIDTH / 2.0, 90.0)
	match card_id:
		# ── Standard wave cards ──────────────────────────────────────────────
		"windfall":
			var amount := windfall_amount()
			gold += amount
			stat_patch_gold += amount
			stat_gold_earned += amount
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(1.0, 0.843, 0.0), "+%d CREDITS" % amount)
		"life_recover":
			lives += 1
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(0.4, 1.0, 0.4), "+1 INTEGRITY")
		"dmg_wave":
			_ws_damage_boost = 1.15
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(1.0, 0.4, 0.4), "POWER SURGE")
		"slow_wave":
			_ws_next_spawn_speed_mult = 0.80
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(0.4, 0.8, 1.0), "ENTROPY FIELD")
		"discount":
			_ws_cost_discount = 0.75
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(0.6, 1.0, 0.6), "SUPPLY DROP -25%")
		"frost_vanguard":
			_ws_frost_vanguard_remaining = 10
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(0.4, 0.8, 1.0), "FROST VANGUARD")
		"gold_wave":
			_ws_kill_reward_bonus = patch_preview(card_id).bonus
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(1.0, 0.843, 0.0), "PROSPECTOR ACTIVE")
		"expose":
			_ws_expose_active = true
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(1.0, 0.6, 0.2), "EXPOSE!")
		"rapid_spawn":
			_ws_spawn_interval_mult = 1.40
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(0.9, 0.9, 0.4), "PREP TIME")
		# ── Milestone cards (boss waves 5 / 10 / 15) ─────────────────────────
		"adrenaline":
			_perm_cd_mult = patch_preview(card_id).cooldown
			for t in towers:
				t.perm_cd_mult = _perm_cd_mult
			add_effect("banner", mid, now_ms, 1100, -1, 28, Color(1.0, 0.6, 0.2), "ADRENALINE!")
		"war_chest":
			gold += 80
			stat_patch_gold += 80
			stat_gold_earned += 80
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(1.0, 0.843, 0.0), "+80 CREDITS")
		"emergency_protocol":
			lives += 2
			add_effect("banner", mid, now_ms, 900, -1, 26, Color(0.4, 1.0, 0.4), "+2 INTEGRITY")
		"targeting_matrix":
			_perm_range_mult = patch_preview(card_id).range
			for t in towers:
				t.perm_range_mult = _perm_range_mult
			add_effect("banner", mid, now_ms, 1100, -1, 28, Color(0.3, 0.9, 1.0), "TARGETING MATRIX!")
		"bounty_contract":
			_perm_kill_bonus += int(patch_preview(card_id).bonus)
			add_effect("banner", mid, now_ms, 1100, -1, 28, Color(1.0, 0.843, 0.0), "BOUNTY ACTIVE")

# ---------------------------------------------------------------------------
# Enemy spawning
# ---------------------------------------------------------------------------

func _is_boss_wave() -> bool:
	return wave % 5 == 0 if wave > 60 else Director.BOSSES.has(wave)

func featured() -> String:
	if wave <= 60:
		return Director.FEATURE[wave-1]
	return schedule()[0].id

func boss_name() -> String:
	return Director.ROSTER[featured()][0] if _is_boss_wave() else ""

## Boss waves: 1 boss + the usual non-boss wave count as trash.
## Boss waves must be peaks, not the easiest waves in the run.
const BOSS_TRASH_DENSITY: float = 1.0
## Extra pause after the boss enters before trash spawns (readability).
const BOSS_POST_SPAWN_EXTRA_MS: int = Director.BOSS_GAP

func schedule() -> Array:
	if wave != _planned_wave or _planned_count != wave_enemy_total or _planned_interval != spawn_interval_ms:
		_planned_wave = wave
		_planned_count = wave_enemy_total
		_planned_interval = spawn_interval_ms
		_groups = Director.build(run_seed, map_id, mode, wave, wave_enemy_total, spawn_interval_ms)
		_planned_total = 0
		for group in _groups:
			_planned_total += group.count
	return _groups

func get_wave_spawn_total() -> int:
	schedule()
	return _planned_total

func next_group(index: int) -> Dictionary:
	for group in schedule():
		if index < group.count:
			return group
		index -= group.count
	return {}

## Summons count for the HUD but must never extend the spawn queue.
func wave_target_count() -> int:
	return get_wave_spawn_total() + wave_summons

func wave_resolved_count() -> int:
	return maxi(0, enemies_spawned + wave_summons - enemies.size())

func _scaled_summon_health(base_hp: int) -> int:
	return maxi(1, roundi(
		float(base_hp) * _current_enemy_hp_multiplier() * _enemy_hp_mult
	))

func _release_fragments(source: Enemy, amount: int) -> void:
	for i in mini(amount, maxi(0, Director.LIMIT - enemies.size())):
		if endless and wave_summons >= Director.SUMMON_LIMIT:
			break
		var child := Enemy.SwarmMinion.new(path)
		child.pos = source.pos + Vector2((i - 1) * 4, 0)
		child.path_index = source.path_index
		child.summoned = true
		child.reward = 0
		child.health = _scaled_summon_health(child.health)
		child.max_health = child.health
		enemies.append(child)
		_encounter(child.type_name)
		wave_summons += 1

func _encounter(id: String) -> void:
	if not encounters.has(id):
		encounters[id] = 0

func _summon_pod(unit: Enemy, count: int, pending: Array) -> void:
	for i in mini(count, maxi(0, Director.LIMIT - enemies.size() - pending.size())):
		if endless and wave_summons >= Director.SUMMON_LIMIT:
			break
		var child := Enemy.SwarmMinion.new(path)
		child.pos = unit.pos + Vector2((i - 1) * 5, 0)
		child.path_index = unit.path_index
		child.summoned = true
		child.health = _scaled_summon_health(child.health)
		child.max_health = child.health
		pending.append(child)
		wave_summons += 1
		_encounter(child.type_name)

func _finale(unit: Enemy, now: int, pending: Array) -> void:
	var ratio := float(unit.health) / unit.max_health
	if unit.stage == 1 and ratio <= .67:
		unit.stage = 2
		unit.pulse_due = now + 700
		unit.cue_start = now
		add_effect("banner", unit.pos, _wall_ms, 1000, -1, 36, Color.GOLD, "SWARM • SPLASH")
	if unit.stage == 2 and now >= unit.pulse_due:
		_summon_pod(unit, 4, pending)
		unit.pulses += 1
		unit.pulse_due = now + 900
		unit.cue_start = now + 200
		if unit.pulses >= 2:
			unit.stage = 3
			unit.pulse_due = 0
			add_effect("banner", unit.pos, _wall_ms, 1200, -1, 36, Color.GOLD, "CORE • FOCUS")

func _chapter_ability(unit: Enemy, now: int, pending: Array) -> void:
	if unit.type_name == "BossSingularity":
		_finale(unit, now, pending)
		return
	if unit.type_name not in ["PhaseRunner", "ManaLeech", "BossArchon", "BossPhantom",
			"Nullcaster", "BossNull", "BroodEngine", "BossBrood", "Chronophage", "BossTime",
			"VoidSentinel", "BossEmperor", "BossDragon"]:
		return
	if unit.type_name == "BossPhantom":
		unit.stealthed = now < unit.link_until and now >= unit.disrupt_until
	if now < unit.disrupt_until or unit.pulse_due == 0:
		unit.phase_until = 0
		unit.pulse_due = maxi(unit.disrupt_until, now) + 1600
		unit.cue_start = unit.pulse_due - 750
		return
	if now < unit.pulse_due:
		return
	unit.pulse_due = now + 3300
	unit.cue_start = unit.pulse_due - 750
	unit.pulses += 1
	match unit.type_name:
		"Nullcaster", "BossNull":
			var radius := 145.0 if unit.type_name == "BossNull" else 108.0
			for tower: Tower in towers:
				if tower.pos.distance_to(unit.pos) <= radius:
					tower.suppressed_until = now + 520
		"BroodEngine", "BossBrood":
			var queen := unit.type_name == "BossBrood"
			if unit.pulses <= (3 if queen else 2):
				_summon_pod(unit, 4 if queen else 2, pending)
		"Chronophage", "BossTime":
			var radius := 195.0 if unit.type_name == "BossTime" else 125.0
			var budget := 4 if unit.type_name == "BossTime" else 2
			for ally: Enemy in enemies:
				if ally != unit and not ally.type_name.begins_with("Boss") and ally.pos.distance_to(unit.pos) <= radius:
					ally.haste_until = now + 1400
					budget -= 1
					if budget == 0:
						break
		"VoidSentinel", "BossEmperor":
			unit.armor = 0.0 if unit.pulses % 2 else 0.32
			unit.max_shields = 450 if unit.type_name == "BossEmperor" else 125
			unit.shields = unit.max_shields if unit.armor == 0.0 else 0
		"BossDragon":
			unit.flying = not unit.flying
			unit.stealthed = unit.flying
			unit.armor = 0.0 if unit.flying else 0.32
		"PhaseRunner":
			unit.phase_until = now + 450
		"ManaLeech":
			for tower: Tower in towers:
				if tower.pos.distance_squared_to(unit.pos) <= 125.0 * 125.0:
					tower.drained_until = now + 1200
		"BossPhantom":
			unit.link_until = now + 1500
		"BossArchon":
			if unit.pulses <= 3:
				for id in ["Restorer", "WardWeaver"]:
					if enemies.size() + pending.size() >= 80:
						break
					var escort := Director.create(id, path)
					escort.pos = unit.pos
					escort.path_index = unit.path_index
					escort.health = _scaled_summon_health(escort.health)
					escort.max_health = escort.health
					escort.summoned = true
					pending.append(escort)
					_encounter(escort.type_name)
					wave_summons += 1

func _tick_support(unit: Enemy, now: int) -> void:
	if unit.ward_hp > 0 and now >= unit.ward_until:
		unit.ward_hp = 0
	if unit.type_name != "Restorer" and unit.type_name != "WardWeaver":
		return
	if now >= unit.link_until:
		unit.link_target = null
	if now < unit.disrupt_until or unit.pulse_due == 0:
		unit.pulse_due = maxi(now, unit.disrupt_until) + 1800
		unit.cue_start = unit.pulse_due - 650
		return
	if now < unit.pulse_due:
		return
	unit.pulse_due = now + 2200
	unit.cue_start = unit.pulse_due - 650
	var heal := unit.type_name == "Restorer"
	var closest := 125.0 * 125.0
	var recipient: Enemy
	for ally: Enemy in enemies:
		if ally.health <= 0 or ally.summoned or ally.supported_until > now:
			continue
		if ally.type_name in ["Restorer", "WardWeaver"] or ally.type_name.begins_with("Boss"):
			continue
		if (heal and ally.health >= ally.max_health) or (not heal and ally.ward_hp > 0):
			continue
		var distance := ally.pos.distance_squared_to(unit.pos)
		if distance <= closest:
			closest = distance
			recipient = ally
	if recipient == null:
		return
	recipient.supported_until = now + 1600
	if heal:
		recipient.health = mini(recipient.max_health, recipient.health + mini(80, ceili(recipient.max_health * 0.12)))
	else:
		recipient.ward_hp = mini(90, ceili(recipient.max_health * 0.15))
		recipient.ward_until = now + 1800
	unit.link_target = recipient
	unit.link_until = now + 400

func spawn_enemy(now_ms: int) -> void:
	var group := next_group(enemies_spawned)
	if group.is_empty():
		return
	if enemies_spawned == 0:
		_spawn_rng.seed = hash([run_seed, map_id, mode, wave, "positions"])
	var enemy := Director.create(group.id, path)
	var spawned_boss: bool = group.boss
	_encounter(enemy.type_name)
	enemy.modifiers = group.modifiers.duplicate()
	for tag in enemy.modifiers:
		match tag:
			"Veiled": enemy.stealthed = true
			"Fortified": enemy.armor = minf(.4, enemy.armor + .18)
			"Barrier":
				enemy.shields = maxi(95, enemy.shields)
				enemy.max_shields = enemy.shields
			"Overclocked": enemy.speed *= 1.15
	var wave_hp_mult: float    = _current_enemy_hp_multiplier()
	var wave_speed_mult: float = _current_enemy_speed_multiplier()
	var dist_speed_mult: float = DistrictMech.enemy_speed_multiplier(map_id)
	var inst_speed_mult: float = float(active_instability().get("speed_mult", 1.0))
	enemy.health     = maxi(1, int(round(float(enemy.health) * wave_hp_mult * _enemy_hp_mult)))
	if spawned_boss and wave <= 15:
		enemy.health = int(round(enemy.health * (1.0 + 0.5 * _late_wave_pressure())))
	enemy.max_health = enemy.health
	enemy.speed = minf(4.6, enemy.speed * wave_speed_mult * _enemy_speed_mult * _ws_next_spawn_speed_mult * dist_speed_mult * inst_speed_mult)

	if _ws_frost_vanguard_remaining > 0:
		enemy.chilled_until = maxi(enemy.chilled_until, now_ms + 3000)
		_ws_frost_vanguard_remaining -= 1

	var jitter: int = _spawn_rng.randi_range(-5, 5)
	enemy.pos.x += float(jitter)
	enemy.pos.y += float(jitter)

	enemies.append(enemy)
	enemies_spawned += 1
	# Clear per-spawn speed mult once all enemies for this wave are queued
	if enemies_spawned >= get_wave_spawn_total():
		_ws_next_spawn_speed_mult = 1.0
	# Spawn pacing is expressed in simulation time, so it needs no speed
	# correction at all: the sim clock itself runs faster at 2x/3x. This is what
	# makes the number of concurrent enemies per unit of simulated distance
	# identical at every speed.
	var interval := maxi(1, roundi(float(group.interval) * _ws_spawn_interval_mult))
	next_spawn_ms = now_ms + interval
	wave_started = true

# ---------------------------------------------------------------------------
# Hit logic  (mirrors apply_hit in core.py)
# ---------------------------------------------------------------------------

func apply_projectile_hit(projectile: Projectile, now_ms: int) -> void:
	apply_hit(projectile.tower, projectile.target, projectile.damage, now_ms)

## Apply damage from a secondary source (splash, chain, storm) owned by `tower`.
## Attribution still belongs to that tower, so a splash kill credits the splash
## tower rather than whichever tower happened to fire the triggering shot.
func _apply_secondary_damage(tower: Tower, enemy: Enemy, damage: int) -> void:
	if enemy == null or enemy.health <= 0:
		return
	enemy.last_damage_type = tower.ttype
	var before := enemy.durability()
	var killed: bool = enemy.take_damage(damage)
	tower.record_damage(before, enemy)
	if killed and not enemy.death_processed:
		_credit_kill(enemy, tower.ttype)

## Credit exactly one kill to `tower_type`. Idempotent via death_processed so a
## burn tick, splash, and removal pass can never count the same death twice.
func _credit_kill(enemy: Enemy, tower_type: String) -> void:
	if enemy.death_processed:
		return
	enemy.death_processed = true
	encounters[enemy.type_name] = int(encounters.get(enemy.type_name, 0)) + 1
	stat_enemies_killed += 1
	if tower_type in stat_tower_kills_by_type:
		stat_tower_kills_by_type[tower_type] += 1

func apply_hit(tower: Tower, target: Enemy, damage: int, now_ms: int) -> void:
	if target == null or target.health <= 0:
		return

	# Boss shield absorption — BossShieldBrute absorbs entire hits until shield_hp reaches 0
	if target is Enemy.BossShieldBrute and target.shield_hp > 0:
		target.shield_hp -= 1
		if target.shield_hp == 0:
			shield_breaks += 1
			add_effect("ring", target.pos, now_ms, 440, -1, 40, Color("66fdee"))
		add_effect("banner", target.pos, now_ms, 500, -1, 26, Color(0.5, 0.75, 1.0),
				   "SHIELD %d" % target.shield_hp if target.shield_hp > 0 else "GUARD DOWN")
		add_effect("ring", target.pos, now_ms, 320, -1, target.radius + 10, Color(0.5, 0.75, 1.0))
		_add_particle_burst(target.pos, "spark", Color(0.6, 0.85, 1.0), 14, now_ms)
		return

	# Dedicated primary landed-hit counter (independent from Veteran Archer volley_counter).
	if not _in_bonus_hit:
		tower.hit_counter += 1

	_add_particle_burst(target.pos, "spark", Color(1.0, 0.902, 0.588), 6, now_ms)
	_add_particle_burst(target.pos, "smoke", Color(0.392, 0.392, 0.471), 3, now_ms)

	# Wave-shop armor ignore
	if _ws_armor_ignore > 0.0:
		target.armor = maxf(0.0, target.armor - _ws_armor_ignore)

	# Expose — strip all armor and deal +10% damage this wave
	if _ws_expose_active:
		target.armor = 0.0
		damage = int(float(damage) * 1.10)

	# Marked bonus — any tower hitting a marked enemy deals +15% damage
	if target.marked_until > now_ms:
		damage = int(float(damage) * 1.15)
		add_effect("dmg_num", target.pos + Vector2(0, -10), now_ms, 400, -1, 0,
				   Color(0.9, 0.5, 1.0), "MARKED!")

	# Wave-shop damage boost
	if _ws_damage_boost != 1.0:
		damage = int(float(damage) * _ws_damage_boost)

	# Mage Vulnerability Exploit — debuff the target so ALL towers (including
	# this mage's own hit) deal the advertised bonus while it is active.
	#
	# Stacking contract: a vulnerability is (multiplier, deadline). Re-applying
	# takes the stronger multiplier and the later deadline *only while the
	# current one is still live*. Once it has expired its multiplier must be
	# discarded, otherwise a weaker follow-up application would silently revive
	# the old, stronger value past its own expiry.
	# Mage/Entropy Vulnerability Exploit — debuff the target so ALL towers deal bonus dmg.
	if tower.ttype == "mage" or tower.ttype == "entropy":
		var leak: float = tower.mana_leak_bonus()
		if leak > 1.0:
			if target.vulnerable_until <= now_ms:
				target.vulnerable_mult = 1.0
			target.vulnerable_mult = maxf(target.vulnerable_mult, leak)
			target.vulnerable_until = maxi(target.vulnerable_until, now_ms + 2500)
	if target.vulnerable_until > now_ms:
		damage = int(round(float(damage) * target.vulnerable_mult))

	# 1. Fragile Check (Nearby Frost or Entropy Towers)
	var frag_mult: float = 1.0
	for t in towers:
		if t.ttype in ["frost", "entropy"] and t.fragile_multiplier() > 1.0:
			if t.pos.distance_to(target.pos) <= t.effective_range() + 10.0:
				frag_mult = 1.15
				break
	damage = int(float(damage) * frag_mult)

	# 2. Shatter Check (Physical/Earth vs Frozen)
	if target.frozen_until > now_ms:
		var is_physical: bool = tower.ttype in ["archer", "cannon", "sniper"]
		var is_earth: bool = tower.variant_key == "mage_geomancer"
		if is_physical or is_earth:
			damage *= 2
			add_effect("banner", target.pos, now_ms, 380, -1, 24, Color(0.0, 0.9, 1.0), "SHATTER!")
			_add_particle_burst(target.pos, "spark", Color(0.6, 1.0, 1.0), 10, now_ms)

	if tower.ttype == "archer":
		damage = int(round(float(damage) * tower.focus_bonus()))

	if tower.ttype == "sniper":
		if tower.tracker.path_levels["Top"] >= 1:
			var crit_chance: float = tower.critical_chance()
			if rng.randf() < crit_chance:
				damage = int(float(damage) * 2.5)
				add_effect("banner", target.pos, now_ms, 420, -1, 24, Color(1.0, 0.157, 0.157), "CRIT!")
				_add_particle_burst(target.pos, "spark", Color(1.0, 0.235, 0.157), 12, now_ms)
		if tower.tracker.path_levels["Middle"] >= 2:
			var flare_ms: int = 2500 + 500 * tower.tracker.path_levels["Middle"]
			tower.reveals += 1
			target.revealed_until = maxi(target.revealed_until, now_ms + flare_ms)
			if effects.size() < 36 and now_ms >= target.last_radar + 500:
				target.last_radar = now_ms
				add_effect("radar_pulse", target.pos, now_ms, 420, -1, 65, Color(0.784, 0.902, 0.196))
		target.armor = maxf(0.0, target.armor - tower.armor_ignore())
		# Longshot Sniper variant — Mark the target for 3s
		if tower.variant_key == "sniper_longshot":
			target.marked_until = maxi(target.marked_until, now_ms + 3000)
			add_effect("ring", target.pos, now_ms, 450, -1, target.radius + 6, Color(0.9, 0.5, 1.0))

	if tower.ttype == "lightning" and target.revealed_until > now_ms:
		damage = int(round(float(damage) * 1.18))
	var _arc_residue_saved_armor: float = -1.0
	var _t_syns: Array[String] = []
	var _chilled: bool = target.chilled_until > now_ms
	if mana_network_enabled and not network_links.is_empty() and not is_mana_storm_disturbed(now_ms):
		_t_syns = ManaNet.synergies_for_tower(network_links, tower.id)
		if not _t_syns.is_empty():
			var initial_power := damage
			var syn_scale := Protocols.synergy_scale(active_protocols)
			var net_mult := ManaNet.damage_multiplier(_t_syns, _chilled, tower.ttype)
			if not is_equal_approx(net_mult, 1.0):
				var scaled_bonus := (net_mult - 1.0) * syn_scale
				damage = maxi(1, int(round(float(damage) * (1.0 + scaled_bonus))))
				network_trigger_count += 1
			# Overcharge periodic surge: every 4th landed hit from a linked Plasma Repeater
			if tower.ttype == "archer" and "overcharge" in _t_syns and tower.hit_counter > 0 and (tower.hit_counter % 4 == 0):
				damage = maxi(1, int(round(float(damage) * (1.0 + 0.15 * syn_scale))))
				add_effect("ring", target.pos, now_ms, 260, -1, target.radius + 10, Color(0.32, 0.90, 1.0))
				network_trigger_count += 1
			var arm_bonus := ManaNet.armor_ignore_bonus(_t_syns, tower.ttype)
			if arm_bonus > 0.0:
				_arc_residue_saved_armor = target.armor
				target.armor = maxf(0.0, target.armor - arm_bonus * syn_scale)
				network_trigger_count += 1
			# EMP Swarm synergy: linked Drone Foundry drains shields & clears ward.
			if tower.ttype == "foundry" and "emp_swarm" in _t_syns and (target.shields > 0 or target.ward_hp > 0):
				var drain := maxi(1, int(round(12.0 * syn_scale)))
				target.shields = maxi(0, target.shields - drain)
				target.ward_hp = 0
				add_effect("ring", target.pos, now_ms, 240, -1, target.radius + 9, Color(0.32, 0.90, 1.0))
				network_trigger_count += 1
			# Report pre-mitigation attack power, never award it as dealt damage.
			network_power_added += maxi(0, damage - initial_power)
			for sid in _t_syns:
				var ids := [sid]
				if ManaNet.damage_multiplier(ids, _chilled, tower.ttype) > 1.0 or (
						_arc_residue_saved_armor > 0 and ManaNet.armor_ignore_bonus(ids, tower.ttype) > 0):
					if not network_pulses.has(tower.id):
						network_pulses[tower.id] = {}
					network_pulses[tower.id][sid] = now_ms
					network_activations[sid] = int(network_activations.get(sid, 0)) + 1
	var dist_dmg_mult := DistrictMech.damage_multiplier(map_id, tower.pos, now_ms)
	if not is_equal_approx(dist_dmg_mult, 1.0):
		damage = maxi(1, int(round(float(damage) * dist_dmg_mult)))
	if target.type_name == "PrismGuardian":
		if target.resist_type == tower.ttype and now_ms < target.resist_until and now_ms >= target.disrupt_until:
			damage = maxi(1, roundi(damage * .57))
		target.resist_type = tower.ttype
		target.resist_until = now_ms + 1000
	if target.type_name == "BossSingularity" and target.stage == 3:
		damage = roundi(damage * 1.35)
	var before := target.durability()
	var _plates_before := target.plates
	var killed: bool = target.take_damage(damage)
	if _arc_residue_saved_armor >= 0.0 and target.plates == _plates_before:
		target.armor = _arc_residue_saved_armor
	tower.record_damage(before, target)
	target.last_damage_type = tower.ttype
	if killed:
		_credit_kill(target, tower.ttype)
	target.last_damage_time = now_ms
	target.flash_until = now_ms + 100
	add_effect("hit_flash", target.pos, now_ms, 90, -1, target.radius + 3, Color.WHITE)
	var num_color: Color = tower.variant_tint if tower.variant_tint.a > 0.0 else tower.color
	add_effect("dmg_num", target.pos, now_ms, 700, -1, 0, num_color, str(damage), 0.038)
	add_effect("hit", target.pos, now_ms, 220, -1, 15, tower.color)
	# Bounded secondary synergy & protocol effects (never recurse or double-dip modifiers).
	if not _in_bonus_hit:
		_in_bonus_hit = true
		if _chilled and tower.ttype == "lightning" and "conductive_chill" in _t_syns:
			for other: Enemy in enemies:
				if other != target and other.health > 0 and other.chilled_until > now_ms and target.pos.distance_to(other.pos) <= 95.0:
					add_effect("arc", target.pos, now_ms, 180, -1, 0, Color(0.45, 0.92, 1.0))
					var arc_dmg := maxi(1, int(round(float(damage) * 0.40)))
					_apply_secondary_damage(tower, other, arc_dmg)
					add_effect("dmg_num", other.pos + Vector2(0, -8), now_ms, 520, -1, 0, Color(0.45, 0.92, 1.0), str(arc_dmg), 0.035)
					network_trigger_count += 1
					break
		if _chilled and tower.ttype == "cannon" and "thermal_shock" in _t_syns:
			add_effect("ring", target.pos, now_ms, 340, -1, 56, Color(1.0, 0.62, 0.25))
		if killed and _chilled and has_protocol("cryo_shatter"):
			add_effect("ring", target.pos, now_ms, 380, -1, 72, Color(0.55, 0.90, 1.0))
			for other: Enemy in enemies:
				if other != target and other.health > 0 and target.pos.distance_to(other.pos) <= 72.0:
					var sh_dmg := maxi(1, int(round(float(damage) * 0.25)))
					_apply_secondary_damage(tower, other, sh_dmg)
					add_effect("dmg_num", other.pos + Vector2(0, -8), now_ms, 500, -1, 0, Color(0.55, 0.90, 1.0), str(sh_dmg), 0.032)
		if has_protocol("ricochet_matrix") and not killed:
			for other: Enemy in enemies:
				if other != target and other.health > 0 and target.pos.distance_to(other.pos) <= 110.0:
					var ric_dmg := maxi(1, int(round(float(damage) * 0.45)))
					_apply_secondary_damage(tower, other, ric_dmg)
					add_effect("dmg_num", other.pos + Vector2(0, -8), now_ms, 520, -1, 0, tower.color.lightened(0.25), str(ric_dmg), 0.035)
					break
		if has_protocol("echo_strike") and tower.hit_counter > 0 and (tower.hit_counter % 5 == 0) and not killed and target.health > 0:
			var echo_dmg := maxi(1, int(round(float(damage) * 0.50)))
			_apply_secondary_damage(tower, target, echo_dmg)
			add_effect("ring", target.pos, now_ms, 280, -1, target.radius + 14, Color(1.0, 0.85, 0.35))
			add_effect("dmg_num", target.pos + Vector2(0, -16), now_ms, 620, -1, 0, Color(1.0, 0.85, 0.35), "ECHO %d" % echo_dmg, 0.04)
		_in_bonus_hit = false

	# Mage Alchemy & Arcanist Leak
	if tower.ttype == "mage":
		var t_bonus: int = tower.transmute_bonus()
		if t_bonus > 0:
			target.transmute_until = maxi(target.transmute_until, now_ms + 2500)
			add_effect("ring", target.pos, now_ms, 250, -1, 15, Color(1.0, 0.843, 0.0))
			
		var b_dps: int = tower.burn_dps(damage)
		if b_dps > 0:
			# Burn attribution: the mage that applied the burn owns its kills.
			if b_dps >= target.burn_dps:
				target.burn_source_type = tower.ttype
				target.burn_tower_id = tower.id
			# Runic Mage — Resonance: reset burn timer on already-burning enemies
			var is_resonance: bool = tower.variant_key == "mage_runic"
			if is_resonance and target.burn_until > now_ms:
				# Never shorten an existing burn left by another mage.
				target.burn_until = maxi(target.burn_until, now_ms + tower.burn_duration_ms())
				add_effect("banner", target.pos, now_ms, 420, -1, 20, Color(1.0, 0.45, 0.0), "RESONANCE!")
			else:
				target.burn_until = maxi(target.burn_until, now_ms + tower.burn_duration_ms())
			target.burn_dps = maxi(target.burn_dps, b_dps)
			add_effect("flash", target.pos, now_ms, 250, -1, 15, Color(1.0, 0.4, 0.0))

	# Mage splash
	if tower.ttype == "mage" and tower.tracker.path_levels["Top"] > 0:
		var r: int = tower.splash_radius()
		for e in enemies:
			if e == target or e.health <= 0:
				continue
			if target.pos.distance_to(e.pos) <= float(r):
				_apply_secondary_damage(tower, e, maxi(1, int(float(damage) * 0.55)))
		add_effect("explosion", target.pos, now_ms, 320, -1, r, Color(0.392, 0.627, 1.0))

	if tower.ttype == "cannon":
		var aoe_r: int = tower.splash_radius() if tower.tracker.path_levels["Top"] > 0 else 0
		if aoe_r > 0:
			emit_event({"type": "screen_shake", "intensity": 4.0, "duration_ms": 300, "ms": now_ms})
			for e in enemies:
				if e == target or e.health <= 0:
					continue
				if target.pos.distance_to(e.pos) <= float(aoe_r):
					_apply_secondary_damage(tower, e, maxi(1, int(float(damage) * 0.65)))
			var eff_kind: String = "siege_shockwave" if tower.variant_key == "cannon_siege_mk2" else "explosion"
			add_effect(eff_kind, target.pos, now_ms, 420, -1, aoe_r, Color(1.0, 0.471, 0.157))
		
		var stun_ms: int = tower.stun_duration_ms()
		if stun_ms > 0:
			tower.stops += 1
			target.frozen_until = maxi(target.frozen_until, now_ms + stun_ms)
			add_effect("ring", target.pos, now_ms, 200, -1, 12, Color(1.0, 1.0, 0.0))
			# Shock path (Bottom): chill all enemies inside the AoE radius too
			var shock_r: int = aoe_r if aoe_r > 0 else int(tower.effective_range() * 0.35)
			var chill_ms: int = 300 + 100 * tower.tracker.path_levels["Bottom"]
			for e in enemies:
				if e == target or e.health <= 0:
					continue
				if target.pos.distance_to(e.pos) <= float(shock_r):
					tower.slows += 1
					e.chilled_until = maxi(e.chilled_until, now_ms + chill_ms)

	# Frost chill / freeze / rewind / spike AoE
	if tower.ttype == "frost":
		tower.slows += 1
		target.chilled_until = maxi(target.chilled_until, now_ms + tower.chill_duration_ms())
		var f_ms: int = tower.freeze_duration_ms()
		if f_ms > 0:
			tower.stops += 1
			target.frozen_until = maxi(target.frozen_until, now_ms + f_ms)
		
		var t_chance: float = tower.teleport_chance()
		if t_chance > 0.0 and rng.randf() < t_chance:
			target.rewind_by_distance(0.18, now_ms)
			add_effect("vortex", target.pos, now_ms, 450, -1, 32, Color(0.0, 0.8, 1.0))
			_add_particle_burst(target.pos, "spark", Color(0.2, 0.8, 1.0), 15, now_ms)

		if tower.tracker.path_levels["Bottom"] >= 2:
			var frac: float = 0.35 + 0.05 * float(tower.tracker.path_levels["Bottom"] - 2)
			if target.rewind_by_distance(frac, now_ms):
				add_effect("ice_rewind", target.pos, now_ms, 400, -1, 24, Color(0.627, 0.902, 1.0))
		var spike_r: int = tower.splash_radius()
		if spike_r > 0:
			for e in enemies:
				if e == target or e.health <= 0:
					continue
				if target.pos.distance_to(e.pos) <= float(spike_r):
					_apply_secondary_damage(tower, e, maxi(1, int(float(damage) * 0.45)))
			add_effect("ice_spikes", target.pos, now_ms, 420, -1, spike_r, Color(0.588, 0.902, 1.0))

	# Lightning flare + EMP
	if tower.ttype == "lightning":
		var flare_ms: int = tower.flare_duration_ms()
		if flare_ms > 0:
			tower.reveals += 1
			target.revealed_until = maxi(target.revealed_until, now_ms + flare_ms)
			add_effect("banner", target.pos, now_ms, 340, -1, 18, Color(1.0, 0.922, 0.275), "FLARE")
			
		var disrupt_ms: int = tower.disrupt_duration_ms()
		if disrupt_ms > 0:
			tower.interrupts += 1
			target.disrupt_until = maxi(target.disrupt_until, now_ms + disrupt_ms)
			target.ward_hp = 0
			target.shields = maxi(0, target.shields - 10 * tower.tracker.path_levels["Bottom"])
			add_effect("ring", target.pos, now_ms, 300, -1, 24, Color(0.47, 1.0, 1.0))

		var storm_r: int = tower.splash_radius() if tower.tracker.path_levels["Bottom"] > 0 else 0
		if storm_r > 0:
			for e in enemies:
				if e == target or e.health <= 0:
					continue
				if target.pos.distance_to(e.pos) <= float(storm_r):
					_apply_secondary_damage(tower, e, maxi(1, int(float(damage) * 0.35)))
			add_effect("ring", target.pos, now_ms, 180, -1, storm_r, Color(0.8, 1.0, 0.0))

	# Prism Array — refracts beam across nearby enemies, reveals stealth & marks targets
	if tower.ttype == "prism":
		var splits := tower.prism_splits()
		var bounced := 0
		for e in enemies:
			if e == target or e.health <= 0:
				continue
			if target.pos.distance_to(e.pos) <= 105.0:
				add_effect("sniper_shot", target.pos, now_ms, 110, -1, 12, tower.color, "", 0.0, e.pos)
				_apply_secondary_damage(tower, e, maxi(1, int(round(float(damage) * 0.50))))
				bounced += 1
				if bounced >= splits:
					break
		var p_flare := tower.flare_duration_ms()
		if p_flare > 0:
			tower.reveals += 1
			target.revealed_until = maxi(target.revealed_until, now_ms + p_flare)
			target.marked_until = maxi(target.marked_until, now_ms + 2800)
		if target.type_name == "PrismGuardian":
			target.resist_until = 0

	# Conduit / Foundry / Firewall armor ignore
	if tower.ttype in ["conduit", "foundry", "firewall"] and tower.armor_ignore() > 0.0:
		target.armor = maxf(0.0, target.armor - tower.armor_ignore())

	# Foundry EMP Micro-Pods & Chrono Null Clock
	if tower.ttype in ["foundry", "chrono"] and tower.disrupt_duration_ms() > 0:
		tower.interrupts += 1
		target.disrupt_until = maxi(target.disrupt_until, now_ms + tower.disrupt_duration_ms())
		target.ward_hp = 0
		target.shields = maxi(0, target.shields - 10 * maxi(1, tower.tracker.path_levels["Bottom"]))
		add_effect("ring", target.pos, now_ms, 260, -1, 20, tower.color)

	# Entropy Well — AoE gravity vortex chill + splash
	if tower.ttype == "entropy":
		tower.slows += 1
		var ent_r: int = tower.splash_radius()
		target.chilled_until = maxi(target.chilled_until, now_ms + tower.chill_duration_ms())
		for e in enemies:
			if e == target or e.health <= 0:
				continue
			if target.pos.distance_to(e.pos) <= float(ent_r):
				e.chilled_until = maxi(e.chilled_until, now_ms + tower.chill_duration_ms())
				_apply_secondary_damage(tower, e, maxi(1, int(round(float(damage) * 0.45))))
		add_effect("vortex", target.pos, now_ms, 340, -1, ent_r, tower.color)

	# Chrono Anchor — stasis freeze + temporal rewind
	if tower.ttype == "chrono":
		var cf_ms := tower.freeze_duration_ms()
		if cf_ms > 0:
			tower.stops += 1
			target.frozen_until = maxi(target.frozen_until, now_ms + cf_ms)
		if rng.randf() < tower.teleport_chance():
			if target.rewind_by_distance(0.22, now_ms):
				add_effect("ice_rewind", target.pos, now_ms, 380, -1, 24, tower.color)

	# Firewall Generator — thermal splash, burn DoT, and brief cinder root
	if tower.ttype == "firewall":
		var fw_r: int = tower.splash_radius()
		for e in enemies:
			if e == target or e.health <= 0:
				continue
			if target.pos.distance_to(e.pos) <= float(fw_r):
				_apply_secondary_damage(tower, e, maxi(1, int(round(float(damage) * 0.45))))
		var fw_dps: int = tower.burn_dps(damage)
		if fw_dps >= target.burn_dps:
			target.burn_source_type = tower.ttype
			target.burn_tower_id = tower.id
		target.burn_dps = maxi(target.burn_dps, fw_dps)
		target.burn_until = maxi(target.burn_until, now_ms + tower.burn_duration_ms())
		add_effect("explosion", target.pos, now_ms, 280, -1, fw_r, tower.color)
		if tower.root_chance() > 0.0 and rng.randf() < tower.root_chance():
			tower.stops += 1
			target.rooted_until = maxi(target.rooted_until, now_ms + Tower.ROOT_DURATION_MS)
			add_effect("banner", target.pos, now_ms, 380, -1, 16, tower.color, "LOCKED")

	# Archer Rooting
	if tower.ttype == "archer" and tower.root_chance() > 0.0:
		if rng.randf() < tower.root_chance():
			tower.stops += 1
			target.rooted_until = maxi(target.rooted_until, now_ms + Tower.ROOT_DURATION_MS)
			add_effect("banner", target.pos, now_ms, 400, -1, 16, Color(0.4, 0.9, 0.4), "ROOTED")

	if killed:
		add_effect("death_pop", target.pos, now_ms, 380, -1, target.radius, Color.WHITE)
		var shard_color: Color = tower.variant_tint if tower.variant_tint.a > 0.0 else tower.color
		add_effect("shards", target.pos, now_ms, 360, -1, target.radius + 12, shard_color)
		add_effect("banner", target.pos, now_ms, 260, -1, 16, Color.WHITE, "KO")

		match target.type_name:
			"FlyingDrone":
				_add_particle_burst(target.pos, "spark", Color(0.588, 0.902, 1.0), 18, now_ms)
				_add_particle_burst(target.pos, "smoke", Color(0.706, 0.784, 0.863), 6, now_ms)
			"ArmoredTank", "HeavyBrute":
				_add_particle_burst(target.pos, "debris", Color(0.392, 0.314, 0.275), 20, now_ms)
				_add_particle_burst(target.pos, "smoke", Color(0.157, 0.157, 0.176), 12, now_ms)
			_:
				var dcolor: Color = tower.variant_tint if tower.variant_tint.a > 0.0 else tower.color
				_add_particle_burst(target.pos, "debris", dcolor, 10, now_ms)
				_add_particle_burst(target.pos, "smoke", Color(0.235, 0.235, 0.275), 8, now_ms)
		# Kill credit happened exactly once, above, when take_damage returned
		# true (or when a secondary source finished the enemy).

# ---------------------------------------------------------------------------
# Main simulation step  (mirrors update_simulation in core.py)
# ---------------------------------------------------------------------------

func update_simulation(now_ms: int) -> void:
	_wall_ms = now_ms
	if not is_finite(speed_multiplier) or speed_multiplier <= 0.0:
		speed_multiplier = 1.0
	if game_state != "playing":
		effects = effects.filter(func(e): return e.until_ms > now_ms)
		_last_sim_ms = now_ms
		return

	if paused or wave_ready or wave_shop_pending:
		effects = effects.filter(func(e): return e.until_ms > now_ms)
		# Idle, paused, and shop time must not become a catch-up step later.
		_last_sim_ms = now_ms
		return

	# One authoritative clock. The wall delta is clamped (so a hitch cannot
	# teleport entities) and multiplied by speed to obtain simulation time. Every
	# gameplay timestamp below reads _sim_ms, so 1x/2x/3x differ only in how fast
	# wall time passes — never in what happens per unit of simulated time.
	if _last_sim_ms == 0:
		_last_sim_ms = now_ms
	var raw_step_ms: float = clampf(float(now_ms - _last_sim_ms), 0.0, MAX_SIM_STEP_MS)
	var sim_dt_ms: float = raw_step_ms * speed_multiplier
	if not is_finite(sim_dt_ms) or sim_dt_ms < 0.0:
		sim_dt_ms = 0.0
	_last_sim_ms = now_ms
	# Fast-forward must not skip target windows or quantize every cooldown
	# to 48 ms. Keep one wall timestamp for feedback across all substeps.
	var steps := clampi(ceili(sim_dt_ms / 16.0), 1, 24)
	for index in steps:
		_advance_combat(now_ms, sim_dt_ms / steps)
		if game_state != "playing" or wave_ready or wave_shop_pending:
			break

func _advance_combat(now_ms: int, sim_dt_ms: float) -> void:
	_sim_ms += sim_dt_ms
	var sim_ms: int = sim_now()

	# Mana Storm instability warning telegraph (once per disturbance cycle)
	if is_mana_storm_warning(sim_ms):
		var cycle := int(sim_ms / MANA_STORM_PERIOD_MS)
		if cycle != _mana_storm_last_cycle:
			_mana_storm_last_cycle = cycle
			add_effect("banner", Vector2(_MAPS.WIDTH / 2.0, 62), now_ms, 1400, -1, 24,
				Color(1.0, 0.72, 0.24), "MANA STORM: LINKS DISRUPTING IN 2s")

	# Step 1: spawn
	if enemies_spawned < get_wave_spawn_total() and sim_ms >= next_spawn_ms and enemies.size() < Director.LIMIT:
		spawn_enemy(sim_ms)

	# Step 2: move enemies, detect leaks
	peak_live = maxi(peak_live, enemies.size())
	var reinforcements := []
	var leaked_enemies: Array = []
	for enemy in enemies:
		# Apply DOT effects. Carry the fractional remainder on the enemy so the
		# damage rate is identical at any tick size (no per-tick int() flooring).
		if sim_ms < enemy.burn_until:
			enemy.burn_accum += float(enemy.burn_dps) * sim_dt_ms / 1000.0
			var dot: int = int(floor(enemy.burn_accum))
			if dot > 0:
				enemy.burn_accum -= float(dot)
				var before_dot: int = enemy.durability()
				if enemy.type_name == "BossSingularity":
					enemy.take_damage(dot)
				else:
					enemy.health -= dot
				var source := get_tower_by_id(enemy.burn_tower_id)
				if source != null:
					source.record_damage(before_dot, enemy)
				# A killing burn tick is still a mage kill, not an unattributed
				# death picked up by whichever tower's attack ran later.
				if enemy.health <= 0 and not enemy.death_processed:
					_credit_kill(enemy, enemy.burn_source_type)
					enemy.last_damage_type = enemy.burn_source_type
			# Timer-gated (not sim_ms % 250): burst density no longer depends
			# on clock phase or frame quantization.
			if sim_ms - enemy.last_flame_burst_ms >= 250:
				enemy.last_flame_burst_ms = sim_ms
				_add_particle_burst(enemy.pos, "flame", Color(1.0, 0.4, 0.2), 3, sim_ms)
		else:
			enemy.burn_accum = 0.0

		# BossRegenerator — same fractional integration so regen is real at 60fps.
		if (enemy is Enemy.BossRegenerator or "Regenerating" in enemy.modifiers) and enemy.health > 0 and enemy.health < enemy.max_health:
			# Keep already earned fractions. Disrupted time earns nothing,
			# even when expiry falls inside a multi-speed simulation step.
			var active_ms := clampf(_sim_ms - enemy.disrupt_until, 0.0, sim_dt_ms)
			var healing_rate: float = enemy.regen_dps if enemy is Enemy.BossRegenerator else 22.0
			enemy.regen_accum += healing_rate * active_ms / 1000.0
			var regen_amount: int = int(floor(enemy.regen_accum))
			if regen_amount > 0:
				enemy.regen_accum -= float(regen_amount)
				enemy.health = mini(enemy.max_health, enemy.health + regen_amount)

		# A DoT/splash kill must not also walk the last step and count as a leak.
		if enemy.health <= 0:
			continue

		_tick_support(enemy, sim_ms)
		_chapter_ability(enemy, sim_ms, reinforcements)
		var leaked: bool = enemy.move(sim_ms, sim_dt_ms)
		# The Undergrid: central subterranean tunnel conceals unrevealed threats
		# only while inside; non-innate stealth clears immediately upon exit.
		if not leaked:
			if DistrictMech.in_undergrid_tunnel(map_id, enemy.pos):
				if enemy.revealed_until < sim_ms and not enemy.stealthed:
					enemy.tunnel_veiled = true
					enemy.stealthed = true
			elif enemy.tunnel_veiled:
				enemy.tunnel_veiled = false
				enemy.stealthed = false
		if leaked:
			leaked_enemies.append(enemy)
	enemies.append_array(reinforcements)
	for enemy in leaked_enemies:
		if first_leak == 0:
			first_leak = wave
		if enemy.last_contact.is_finite():
			if escape_points.size() >= 64:
				escape_points.pop_front()
			escape_points.append(enemy.last_contact)
		else:
			untouched_leaks += 1
		leaks.append({"ms":sim_ms,"kind":enemy.type_name,"hp":enemy.health,"shield":enemy.ward_hp+enemy.shields,
			"veiled":enemy.stealthed and enemy.revealed_until < sim_ms,"supported":enemy.supported_until > sim_ms})
		enemies.erase(enemy)
		lives -= 1
		wave_perfect = false
		emit_event({"type": "screen_shake", "intensity": 12.0, "duration_ms": 500, "ms": now_ms})
		add_effect("banner", path[-1], now_ms, 350, -1, 18, Color(1.0, 0.314, 0.314), "LEAK")
		add_effect("ring",   path[-1], now_ms, 420, -1, 28, Color(1.0, 0.353, 0.353))
		if lives <= 0:
			game_state = "game_over"
			last_message = "Base destroyed."

	# Step 3: tower shooting (spatial grid rebuilt once per tick)
	_sim_tick_count += 1
	_spatial_grid_cache = _build_enemy_spatial_grid()
	var enemy_grid := _spatial_grid_cache

	for tower in towers:
		# Query only when the tower can actually fire; most towers are on
		# cooldown on any given frame (measured ~14% of total sim CPU).
		tower.combat_ms += sim_dt_ms
		if not tower.can_shoot(sim_ms):
			if sim_ms >= tower.suppressed_until:
				tower.active_ms += sim_dt_ms
			continue
		var nearby_enemies: Array = _query_enemy_spatial_grid(enemy_grid, tower.pos, tower.effective_range() + 4.0)
		tower.shoot(sim_ms, nearby_enemies, projectiles)

	# Step 4: projectile movement + swept hit detection
	var dead_projectiles: Array = []
	for projectile in projectiles:
		if projectile.target == null or projectile.target.health <= 0:
			dead_projectiles.append(projectile)
			continue
		# Bound lifetime so no projectile can orbit or drift forever.
		if sim_ms - projectile.created_ms > PROJECTILE_MAX_FLIGHT_MS:
			dead_projectiles.append(projectile)
			continue
		projectile.move(sim_dt_ms)
		var hit_dist: float = float(projectile.target.radius + projectile.radius)
		# Test the swept segment, not just the end point: at 2x/3x speed a
		# fast projectile can straddle the target and enter a stable orbit.
		var swept_dist: float = _point_to_segment_distance(
			projectile.target.pos, projectile.prev_pos, projectile.pos)
		if swept_dist <= hit_dist:
			apply_projectile_hit(projectile, sim_ms)
			dead_projectiles.append(projectile)
		elif projectile.out_of_bounds():
			dead_projectiles.append(projectile)
	for p in dead_projectiles:
		projectiles.erase(p)

	# Step 5: remove dead enemies, award gold
	var dead_enemies: Array = []
	for enemy in enemies:
		if enemy.health <= 0:
			dead_enemies.append(enemy)
	for enemy in dead_enemies:
		var reward: int = maxi(1, int(round(float(enemy.reward) * _kill_reward_mult)))

		# Alchemy Bonus
		if enemy.transmute_until > sim_ms:
			var bonus: int = rng.randi_range(1, 3)
			reward += bonus
			add_effect("banner", enemy.pos, now_ms, 350, -1, 24, Color(1.0, 1.0, 0.4), "CREDITS++")

		# Wave-shop Prospector bonus + permanent Bounty Contract
		reward += _ws_kill_reward_bonus + _perm_kill_bonus

		reward = scaled_kill_payout(reward)
		var inst_reward_mult: float = float(active_instability().get("reward_mult", 1.0))
		if not is_equal_approx(inst_reward_mult, 1.0):
			reward = maxi(1, int(round(float(reward) * inst_reward_mult)))
		if enemy.summoned:
			reward = 0
		gold += reward
		stat_kill_gold += reward
		stat_gold_earned += reward
		# Attribute the kill to whoever actually did the damage. Direct hits and
		# splash already credited themselves; a burn/DOT death is credited here
		# to the tower that applied the burn. Either way _credit_kill is
		# idempotent, so this can never double-count.
		if not enemy.death_processed:
			_credit_kill(enemy, enemy.burn_source_type if enemy.burn_source_type != "" else enemy.last_damage_type)
		enemies.erase(enemy)
		if reward > 0:
			add_effect("banner", enemy.pos, now_ms, 260, -1, 18, Color(1.0, 0.843, 0.0), "+%d" % reward)
		if enemy.type_name.begins_with("Boss"):
			add_effect("collapse", enemy.pos, now_ms, 720, -1, 66, Color("ffbc51"))
		elif effects.size() < 90:
			var tint := Color("c493ff") if enemy.stealthed else Color("63e3fb")
			if enemy.armor > 0.:
				tint = Color("ff935e")
			add_effect("packet", enemy.pos, now_ms, 310, -1, 19, tint)

		if "Volatile" in enemy.modifiers and not enemy.summoned and sim_ms >= enemy.disrupt_until:
			_release_fragments(enemy, 2)
		if enemy.type_name == "Splitter" and not enemy.summoned and sim_ms >= enemy.disrupt_until:
			_release_fragments(enemy, 3)

		# BossSwarmCarrier — spawn 4 SwarmMinions on death
		if enemy is Enemy.BossSwarmCarrier and not enemy.spawned_swarm:
			enemy.spawned_swarm = true
			add_effect("explosion", enemy.pos, now_ms, 700, -1, 90, Color(1.0, 0.5, 0.1, 0.55))
			for _i in range(4):
				if enemies.size() >= Director.LIMIT:
					break
				var minion := Enemy.SwarmMinion.new(path)
				minion.health = maxi(1, int(float(minion.health) * _current_enemy_hp_multiplier() * _enemy_hp_mult))
				minion.max_health = minion.health
				minion.pos = Vector2(
					enemy.pos.x + float(rng.randi_range(-20, 20)),
					enemy.pos.y + float(rng.randi_range(-20, 20))
				)
				minion.path_index = enemy.path_index
				enemies.append(minion)
				_encounter(minion.type_name)
				wave_summons += 1

	# Step 6: expire effects (Optimized frequency)
	if _sim_tick_count % 4 == 0:
		effects = effects.filter(func(e): return e.until_ms > now_ms)

	# Step 7: particle physics (frame-rate-independent exponential friction)
	# Particles live entirely on the simulation clock: they are stamped with
	# sim_ms, advance by sim_dt, and expire against sim_ms. That keeps debris
	# travelling with the action at whatever speed the player selected.
	var dt: float = sim_dt_ms

	var alive_particles: Array = []
	for p in particles:
		if sim_ms >= p.start_ms + p.lifespan_ms:
			continue
		p.pos.x += p.vel.x * dt
		p.pos.y += p.vel.y * dt
		var friction_factor: float = pow(p.friction, dt / 16.0)
		p.vel.x *= friction_factor
		p.vel.y *= friction_factor
		p.vel.y += p.gravity * dt
		alive_particles.append(p)
	particles = alive_particles

	# Step 8: wave completion check (skip if wave shop is already pending)
	if not wave_shop_pending and enemies_spawned >= get_wave_spawn_total() and enemies.is_empty() and game_state == "playing":
		if phase_shifted:
			path = _MAPS.MAPS[map_id].path
			phase_shifted = false
		var base_clear := 50 + wave * 15 if wave <= 15 else 110
		var inst_bonus_mult := float(active_instability().get("bonus_mult", 1.0))
		var dist_bonus_mult := DistrictMech.wave_bonus_multiplier(map_id)
		var wave_bonus: int = int(round(float(base_clear) * _wave_bonus_mult * inst_bonus_mult * dist_bonus_mult))
		gold += wave_bonus
		stat_wave_bonus_gold += wave_bonus
		stat_gold_earned += wave_bonus
		stat_waves_survived += 1
		for defender in towers:
			defender.previous_damage = defender.wave_damage
			defender.wave_damage = 0
		if wave_perfect:
			var perf_bonus: int = int(round(20.0 * _wave_bonus_mult))
			gold += perf_bonus
			stat_wave_bonus_gold += perf_bonus
			stat_gold_earned += perf_bonus
			stat_perfect_waves += 1
			add_effect("banner", Vector2(_MAPS.WIDTH / 2.0, 48), now_ms, 1000, -1, 30,
					   Color(0.471, 1.0, 0.471), "PERFECT WAVE")
		if not endless and wave >= goal:
			game_state = "won"
			last_message = "All %d waves cleared." % goal
			return
		_prepare_next_wave()

func begin_endless() -> bool:
	if game_state != "won" or not Director.CHAPTERS.has(goal) or wave != goal:
		return false
	entry_goal = goal
	endless = true
	game_state = "playing"
	_prepare_next_wave()
	return true

func continue_chapter() -> bool:
	if game_state != "won" or not Director.CHAPTERS.has(goal) or goal == Director.CHAPTERS.back():
		return false
	goal = Director.CHAPTERS[Director.CHAPTERS.find(goal) + 1]
	continued = true
	game_state = "playing"
	_prepare_next_wave()
	return true

func _prepare_next_wave() -> void:
	wave += 1
	enemies_spawned = 0
	wave_summons = 0
	# Smooth early scaling: +2 for waves 2-3, +4 thereafter
	var jump = 2 if wave <= 3 else 4
	wave_enemy_total = wave_enemy_total + jump if wave <= 15 else 38 + 2 * ((wave - 16) % 5) + mini(12, (wave - 16) / 5 * 2)
	spawn_interval_ms = _current_spawn_interval_ms()
	next_spawn_ms = sim_now() + 1200
	wave_ready = false
	wave_started = false
	_ws_next_spawn_speed_mult = 1.0
	wave_perfect = true
	# Clear per-wave shop bonuses before offering next wave shop
	_ws_damage_boost = 1.0
	_ws_cost_discount = 1.0
	_ws_kill_reward_bonus = 0
	_ws_armor_ignore = 0.0
	_ws_spawn_interval_mult = 1.0
	_ws_frost_vanguard_remaining = 0
	_ws_expose_active = false
	wave_shop_pending = (wave - 1) % PATCH_INTERVAL == 0 and exercise.is_empty()
	wave_ready = not wave_shop_pending
	_wave_shop_offers = _draw_wave_shop_offers() if wave_shop_pending else []
	last_message = "Wave %d ready" % wave

# ---------------------------------------------------------------------------
# Particle burst helper
# ---------------------------------------------------------------------------

func _add_particle_burst(pos: Vector2, kind: String, color: Color, count: int, now_ms: int) -> void:
	# Hard cap: boss waves with full trash density can otherwise push 800+ live
	# particles, which becomes both the sim and the mobile fill-rate spike.
	const MAX_PARTICLES: int = 300
	var scaled: int = count * maxi(0, presentation_particle_scale)
	if scaled <= 0:
		return
	# Particles are simulation-time objects: stamp them on the sim clock so the
	# expiry test in step 7 (sim_ms >= start_ms + lifespan_ms) is meaningful.
	# Every random draw is the presentation stream — never the global RNG and
	# never the gameplay RNG.
	var stamp: int = sim_now() if _sim_ms > 0.0 else now_ms
	var remaining: int = MAX_PARTICLES - particles.size()
	if remaining <= 0:
		return
	scaled = mini(scaled, remaining)
	for _i in range(scaled):
		var angle: float = _fx_rng.randf() * TAU
		var spd: float
		var lifespan: int
		var size: float
		var gravity: float
		var friction: float

		match kind:
			"spark":
				spd      = _fx_rng.randf_range(0.12, 0.45)
				lifespan = _fx_rng.randi_range(150, 450)
				size     = _fx_rng.randf_range(1.2, 2.8)
				gravity  = 0.004
				friction = 0.94
			"smoke":
				spd      = _fx_rng.randf_range(0.01, 0.06)
				lifespan = _fx_rng.randi_range(800, 1600)
				size     = _fx_rng.randf_range(4.0, 14.0)
				gravity  = -0.003
				friction = 0.96
			"flame":
				spd      = _fx_rng.randf_range(0.04, 0.12)
				lifespan = _fx_rng.randi_range(300, 700)
				size     = _fx_rng.randf_range(3.5, 7.0)
				gravity  = -0.008 # Rises
				friction = 0.95
			_:  # debris
				spd      = _fx_rng.randf_range(0.08, 0.28)
				lifespan = _fx_rng.randi_range(500, 1000)
				size     = _fx_rng.randf_range(2.5, 5.0)
				gravity  = 0.014
				friction = 0.95

		particles.append(Particle.new(
			kind,
			pos,
			Vector2(cos(angle) * spd, sin(angle) * spd),
			color, size, lifespan, stamp, friction, gravity
		))
