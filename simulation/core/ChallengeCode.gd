extends RefCounted
## A challenge is public game data. Never import a player profile, engine
## Variant payload or arbitrary configuration through the clipboard.
const Maps := preload("res://data/maps.gd")
const Types := preload("res://data/tower_types.gd")
const Snapshot := preload("res://simulation/core/RunSnapshot.gd")
const PREFIX := "MN1."
const MAX_LENGTH := 65536
const EFFECTS := {
	"_ws_damage_boost":[1.,1.15], "_ws_cost_discount":[.75,1.],
	"_ws_next_spawn_speed_mult":[.8,1.], "_ws_kill_reward_bonus":[0,3],
	"_ws_armor_ignore":[0.,1.], "_ws_spawn_interval_mult":[1.,1.4],
	"_ws_frost_vanguard_remaining":[0,10], "_perm_cd_mult":[.66,1.],
	"_perm_range_mult":[1.,1.28], "_perm_kill_bonus":[0,8],
}

static func export_code(record: Dictionary) -> String:
	var gs := Snapshot.decode(record)
	if gs == null:
		return ""
	var towers := []
	for t: Tower in gs.towers:
		var levels := t.tracker.path_levels
		towers.append([t.ttype, t.pos.x,t.pos.y,t.level,t.spent_gold,t.target_mode,
			levels.Top,levels.Middle,levels.Bottom,t.tracker.primary_path,t.tracker.secondary_path,
			t.last_shot_ms,t.burst_until,t.volley_counter,t.drained_until,t.suppressed_until])
	var effects := []
	for key in EFFECTS:
		effects.append(gs.get(key))
	var variants := []
	for key in gs._variant_deltas:
		variants.append(gs._variant_deltas[key].variant_key)
	var fields := [GameState.Director.RULES,gs.map_id,gs.mode,gs.wave,gs.goal,gs.endless,
		gs.wave_enemy_total,gs.spawn_interval_ms,gs.gold,gs.lives,gs.starting_capacity,gs._sim_ms,
		str(gs.run_seed),str(gs.rng.state),gs._active_modifier_ids,variants,gs._default_target_mode,
		gs._ws_expose_active,effects,towers]
	# Keep the original twenty-field code byte-compatible with classic games.
	if not gs.active_protocols.is_empty() or (gs.mana_network_enabled and not towers.is_empty()):
		var counts := []
		for tower in gs.towers:
			counts.append(tower.hit_counter)
		fields.append(gs.mana_network_enabled)
		fields.append([1, counts, gs.active_protocols.duplicate()])
	elif gs.mana_network_enabled:
		fields.append(true)
	var body := JSON.stringify(fields,"",true,true)
	gs.dispose()
	return PREFIX + body.sha256_text().left(12) + "." + body

static func _number(v, low: float, high: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= low and v <= high

static func _whole(v, low: int, high: int) -> bool:
	return _number(v,low,high) and int(v)==v

static func _tower_ok(row) -> bool:
	if not row is Array or row.size()!=16 or not row[0] is String or not Types.TOWER_TYPES.has(row[0]):
		return false
	if not _number(row[1],0,900) or not _number(row[2],0,600) or not _whole(row[3],1,5) or not _whole(row[4],0,100000):
		return false
	if not row[5] is String or not row[9] is String or not row[10] is String:
		return false
	if row[5] not in Maps.TARGET_MODES or row[9] not in ["","Top","Middle","Bottom"] or row[10] not in ["","Top","Middle","Bottom"]:
		return false
	if row[10] != "" and (row[9] == "" or row[10] == row[9]):
		return false
	var branches := 0
	for i in Maps.PATH_KEYS.size():
		var branch: String = Maps.PATH_KEYS[i]
		if row[9] == "":
			if not _whole(row[6+i],0,5):
				return false
			branches += int(row[6+i] > 0)
			if branches > 1:
				return false
			continue
		var high := 5 if branch == row[9] else (2 if branch == row[10] else 0)
		if not _whole(row[6+i],1 if high>0 else 0, high):
			return false
	for i in range(11,16):
		if not _whole(row[i],-1000000,1000000000):
			return false
	return true

static func parse(code: String, progression: Object) -> Dictionary:
	var text := code.strip_edges()
	if text.length()>MAX_LENGTH or not text.begins_with(PREFIX):
		return {}
	var body := text.substr(PREFIX.length()+13)
	if text != PREFIX+body.sha256_text().left(12)+"."+body:
		return {}
	var v = JSON.parse_string(body)
	if not v is Array or v.size() not in [20, 21, 22] or not _whole(v[0],GameState.Director.RULES,GameState.Director.RULES):
		return {}
	if v.size() >= 21 and not v[20] is bool:
		return {}
	if not _whole(v[1],0,Maps.MAPS.size()-1) or not v[2] is String or not GameState.Director.GOALS.has(v[2]):
		return {}
	if not _whole(v[3],1,1000000) or not _whole(v[4],15,60) or int(v[4]) not in GameState.Director.CHAPTERS or not v[5] is bool:
		return {}
	if v[5] != (v[3] > v[4]) or v[4] < GameState.Director.GOALS[v[2]]:
		return {}
	if not _whole(v[6],1,200) or not _whole(v[7],50,5000) or not _whole(v[8],0,10000000):
		return {}
	if not _whole(v[9],1,100) or not _whole(v[10],1,100) or not _number(v[11],0,1000000000):
		return {}
	for i in [12,13]:
		if not v[i] is String or not v[i].is_valid_int() or str(int(v[i])) != v[i]:
			return {}
	if not v[14] is Array or v[14].size()>2 or not v[15] is Array or v[15].size()>6:
		return {}
	for id in v[14]:
		if not id is String or not progression.MODIFIER_RP_MULT.has(id):
			return {}
	if v[14].size() == 2 and (v[14][0] == v[14][1] or not progression._modifiers_compatible(v[14][0],v[14][1])):
		return {}
	var variants := {}
	for key in v[15]:
		if not key is String:
			return {}
		var found := false
		for variant in progression.TOWER_VARIANTS:
			if variant.variant_key == key:
				if variants.has(variant.tower_type):
					return {}
				variants[variant.tower_type] = variant
				found = true
		if not found:
			return {}
	if not v[16] is String or v[16] not in Maps.TARGET_MODES or not v[17] is bool or not v[18] is Array or v[18].size()!=EFFECTS.size():
		return {}
	var flags := {}
	for key in EFFECTS:
		var limit: Array = EFFECTS[key]
		var value = v[18][flags.size()]
		if not _number(value,limit[0],limit[1]):
			return {}
		if limit[0] is int and int(value) != value:
			return {}
		if limit[0] is int:
			flags[key] = int(value)
		else:
			flags[key] = float(value)
	if not v[19] is Array or v[19].size()>256:
		return {}
	for row in v[19]:
		if not _tower_ok(row):
			return {}
	var hits := []
	var protocols := []
	if v.size() == 22:
		var extra = v[21]
		if not extra is Array or extra.size() != 3 or not _whole(extra[0], 1, 1):
			return {}
		if not extra[1] is Array or extra[1].size() != v[19].size() or not extra[2] is Array:
			return {}
		for count in extra[1]:
			if not _whole(count, 0, 1000000000):
				return {}
			hits.append(int(count))
		for protocol in extra[2]:
			if not v[5] or not protocol is String or not GameState.Protocols.can_add(protocols, protocol):
				return {}
			protocols.append(protocol)
	var cfg: Dictionary = progression.exercise_config(v[14])
	cfg.rng_seed = int(v[12])
	cfg.run_id = "challenge"
	cfg.mana_network_enabled = v.size() >= 21 and v[20]
	cfg.mode = v[2]
	cfg.default_target_mode = v[16]
	var gs := GameState.new(Maps.MAPS[int(v[1])].path,cfg,int(v[1]))
	gs.wave = int(v[3])
	gs.goal = int(v[4])
	gs.endless = v[5]
	gs.active_protocols = protocols
	gs.entry_goal = gs.goal if gs.endless else 0
	gs.stat_waves_survived = gs.wave-1
	gs.wave_enemy_total = int(v[6])
	gs.spawn_interval_ms = int(v[7])
	gs.gold = int(v[8])
	gs.lives = int(v[9])
	gs.starting_capacity = int(v[10])
	gs._sim_ms = float(v[11])
	gs.rng.state = int(v[13])
	gs._variant_deltas = variants
	gs._ws_expose_active = v[17]
	for key in flags:
		gs.set(key,flags[key])
	for row in v[19]:
		var t := gs._configure_tower(Tower.new(Vector2(row[1],row[2]),row[0],gs.tower_id_counter))
		gs.tower_id_counter += 1
		t.level = int(row[3])
		t.spent_gold = int(row[4])
		t.target_mode = row[5]
		t.tracker.primary_path = row[9]
		t.tracker.secondary_path = row[10]
		for i in Maps.PATH_KEYS.size():
			var key: String = Maps.PATH_KEYS[i]
			t.tracker.path_levels[key] = int(row[6+i])
			if row[10]!="" and key!=row[9] and key!=row[10]:
				t.tracker.locked_paths.append(key)
		t.last_shot_ms = int(row[11])
		t.burst_until = int(row[12])
		t.volley_counter = int(row[13])
		if not hits.is_empty():
			t.hit_counter = hits[gs.towers.size()]
		t.drained_until = int(row[14])
		t.suppressed_until = int(row[15])
		gs.towers.append(t)
	var record := Snapshot.encode(gs)
	gs.dispose()
	return record
