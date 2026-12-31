extends RefCounted
## One private pre-wave checkpoint and a bounded timeline of observed positions.
## No profile data, screen captures, live entities or input events in a replay.
const Snapshot := preload("res://simulation/core/RunSnapshot.gd")
const Maps := preload("res://data/maps.gd")
const STEP := 100
const LIMIT := 120
var frames: Array = []
var replay_lane: Array = []
var boundary := {}
var pending := ""
var origin := {}
var original_outcome := {}
var last_sample := -1
var outcome := {}
var started_wave := 0
var opening_kills := 0
var opening_by_type := {}
var opening_credits := 0

func reset() -> void:
	replay_lane = []
	frames.clear()
	outcome.clear()
	boundary = {}
	origin = {}
	pending = ""
	started_wave = 0

func begin(gs: GameState) -> void:
	if not gs.wave_ready or gs.game_state != "playing":
		return
	boundary = Snapshot.encode(gs)
	frames.clear()
	outcome.clear()
	started_wave = gs.wave
	opening_kills = gs.stat_enemies_killed
	opening_by_type = gs.stat_tower_kills_by_type.duplicate()
	opening_credits = gs.stat_gold_earned
	last_sample = -1
	sample(gs,true)

func sample(gs: GameState, force := false) -> void:
	if started_wave == 0 or (not force and gs.sim_now()-last_sample < STEP):
		return
	# Keep the actual combat lane even after a one-wave detour has reverted.
	if (force and frames.is_empty()) or gs.phase_shifted:
		replay_lane = gs.path
	last_sample = gs.sim_now()
	var enemies := []
	var towers := []
	for enemy: Enemy in gs.enemies:
		var link: Vector2 = enemy.link_target.pos if enemy.link_target != null and enemy.link_until > last_sample else Vector2.INF
		enemies.append([enemy.pos, enemy.type_name, float(enemy.health)/maxi(1,enemy.max_health),
			enemy.ward_hp + enemy.shields,enemy.stealthed and enemy.revealed_until < last_sample,link])
	for tower: Tower in gs.towers:
		towers.append([tower.pos,tower.ttype,tower.effective_range(),tower.can_see_stealth()])
	frames.append({"ms":last_sample,"integrity":gs.lives,"enemies":enemies,"towers":towers})
	if frames.size()>LIMIT:
		frames.pop_front()

func finish(gs: GameState) -> void:
	if started_wave == 0:
		return
	sample(gs,true)
	outcome = {"wave":started_wave,"map":gs.map_id,"leaks":gs.leaks.duplicate(true),"credits":gs.gold,
		"kills":gs.stat_enemies_killed-opening_kills,"earned":gs.stat_gold_earned-opening_credits,
		"seed":gs.run_seed,"mode":gs.mode,"kind":gs.exercise,"cleared":gs.stat_waves_survived>=started_wave}
	started_wave = 0

func queue(record: Dictionary, kind: String) -> bool:
	if kind not in ["Practice","Daily","Challenge","Sandbox"]:
		return false
	var gs := Snapshot.decode(record)
	if gs == null:
		return false
	var ready := gs.wave_ready and gs.game_state == "playing"
	gs.dispose()
	if not ready:
		return false
	origin = record.duplicate(true)
	if kind == "Practice" and not outcome.is_empty():
		original_outcome = outcome.duplicate(true)
	pending = kind
	return true

func take() -> GameState:
	var gs := Snapshot.decode(origin)
	if gs != null and not pending.is_empty():
		gs.exercise = pending
		gs.changes_left = -1 if pending in ["Practice", "Sandbox"] else 3
		pending = ""
		return gs
	if gs != null:
		gs.dispose()
	return null

# A single real wave with a fixed seed and a deliberately generous test
# budget. The exercise path cannot save, replace a run or award any Shards.
static func sandbox(map_id: int, wave: int, links: bool) -> Dictionary:
	if map_id < 0 or map_id >= Maps.MAPS.size() or wave < 1 or wave > GameState.Director.CHAPTERS.back():
		return {}
	var cfg := {"rng_seed": 7007, "run_id": "sandbox", "mode": "expert", "mana_network_enabled": links}
	var gs := GameState.new(Maps.MAPS[map_id].path, cfg, map_id)
	for i in range(1, wave):
		gs._prepare_next_wave()
		if gs.wave_shop_pending:
			gs.apply_action({"type":"wave_shop_skip"}, 0)
	gs.stat_waves_survived = wave - 1
	gs.gold = 50000
	gs.stat_starting_gold = gs.gold
	gs.stat_gold_earned = gs.gold
	var record := Snapshot.encode(gs)
	gs.dispose()
	return record

static func daily(date: String) -> Dictionary:
	var day := int(date.replace("-",""))
	var id := posmod(day,Maps.MAPS.size())
	var cfg := {"rng_seed":day,"run_id":"daily-"+date,"mode":"standard"}
	var gs := GameState.new(Maps.MAPS[id].path,cfg,id)
	# Use the same authored wave advancement and spawner as a normal run.
	for i in range(4+posmod(day,5)):
		gs._prepare_next_wave()
		gs.apply_action({"type":"wave_shop_skip"},0)
	gs.stat_waves_survived = gs.wave-1
	gs.gold = 550 + int(Maps.MAPS[id].get("deployment_bonus",0))
	gs.lives = 1
	gs.starting_capacity = 1
	var record := Snapshot.encode(gs)
	gs.dispose()
	return record

## Evidence-based comparison between an original wave outcome and a Breach Lab
## experimental replay. Pure calculation — never mutates profile or checkpoints.
static func compare_outcomes(original: Dictionary, experimental: Dictionary) -> Dictionary:
	var orig_leaks := (original.get("leaks", []) as Array).size()
	var exp_leaks := (experimental.get("leaks", []) as Array).size()
	var orig_kills := int(original.get("kills", 0))
	var exp_kills := int(experimental.get("kills", 0))
	var orig_credits := int(original.get("credits", 0))
	var exp_credits := int(experimental.get("credits", 0))
	var orig_cleared := bool(original.get("cleared", false))
	var exp_cleared := bool(experimental.get("cleared", false))
	return {
		"wave": int(original.get("wave", 0)),
		"leak_delta": exp_leaks - orig_leaks,
		"kill_delta": exp_kills - orig_kills,
		"credit_delta": exp_credits - orig_credits,
		"orig_cleared": orig_cleared,
		"exp_cleared": exp_cleared,
		"improved": (exp_cleared and not orig_cleared) or (exp_leaks < orig_leaks),
	}
