extends SceneTree
## Two identical seeds. Only the shifted wave should traverse the south bend.
const Maps := preload("res://data/maps.gd")
const Snapshot := preload("res://simulation/core/RunSnapshot.gd")
const Lab := preload("res://simulation/core/BreachLab.gd")
const SHIFT := {"type":"start_wave","phase_shift":true}
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func state(id := 2) -> GameState:
	return GameState.new(Maps.MAPS[id].path, {"mode":"beginner","run_id":"spiral","rng_seed":952}, id)

func play(shift: bool) -> int:
	var gs := state()
	var lab := Lab.new()
	lab.begin(gs)
	var action := SHIFT if shift else {"type":"start_wave"}
	check(gs.apply_action(action, 0).success, "launch")
	check(not gs.apply_action(SHIFT, 0).success, "no mid-wave reroute")
	check(not gs.can_place_tower(Vector2(140,300),"archer")[0], "original road must remain clear")
	check(gs.can_place_tower(Vector2(140,420),"archer")[0] == (not shift), "detour clearance")
	check(Snapshot.encode(gs).is_empty(), "no mid-wave checkpoint")
	var touched := false
	var ms := 0
	while not gs.wave_ready and gs.game_state == "playing" and ms < 180000:
		ms += 16
		gs.update_simulation(ms)
		lab.sample(gs)
		if not touched:
			for enemy in gs.enemies:
				if enemy.pos.y > 400 and enemy.pos.x < 180:
					touched = true
	check(touched == shift, "enemy movement follows route")
	check(gs.wave == 2 and gs.wave_ready, "returned to build")
	check(not gs.phase_shifted and gs.path == Maps.MAPS[2].path and gs.path.size() == 12, "original lane restored")
	lab.finish(gs)
	check(lab.replay_lane.size() == (15 if shift else 12), "replay preserves lane")
	var restored := Snapshot.decode(Snapshot.encode(gs))
	check(restored != null and restored.path == Maps.MAPS[2].path and restored.wave == 2, "checkpoint round trip")
	if restored != null:
		restored.dispose()
	gs.dispose()
	return ms

# A southern defense benefits from the shift. An upper one loses time on
# target. Paired outcomes guard against a cosmetic route or a flat buff.
func kills(spot: Vector2, shifted: bool) -> int:
	var gs := state()
	check(gs.apply_action({"type":"place_tower","tower_type":"archer","pos":spot},0).success, "paired purchase")
	check(gs.apply_action({"type":"start_wave","phase_shift":shifted},0).success, "paired launch")
	for tick in range(1, 5000):
		gs.update_simulation(tick * 16)
		if gs.wave_ready:
			break
	check(gs.wave_ready and gs.wave == 2, "paired wave completion")
	var result := gs.stat_enemies_killed
	print("Repeater ",spot," shifted=",shifted," kills=",result," lives=",gs.lives)
	gs.dispose()
	return result

func _init() -> void:
	var normal := play(false)
	var shifted := play(true)
	check(shifted > normal, "detour must extend enemy transit time")
	var south := Vector2(140,365)
	var north := Vector2(140,180)
	check(kills(south,false) < kills(south,true), "south tower gains a kill")
	check(kills(north,false) > kills(north,true), "north tower loses a kill")
	var gs := state()
	gs._run_config.story_mission_id = "story"
	check(not gs.apply_action(SHIFT,0).success, "Story lane remains canonical")
	gs._run_config.erase("story_mission_id")
	check(gs.apply_action({"type":"place_tower","tower_type":"archer","pos":Vector2(140,420)},0).success, "stage obstruction")
	check(not gs.apply_action(SHIFT,0).success and gs.wave_ready and not gs.phase_shifted, "blocked shift atomic")
	check(gs.apply_action({"type":"undo_placement"},0).success, "remove obstruction")
	for kind in ["Daily","Challenge"]:
		gs.exercise = kind
		check(not gs.apply_action(SHIFT,0).success, "no challenge mutation")
	gs.exercise = ""
	gs.paused = true
	check(not gs.apply_action(SHIFT,0).success, "no shift while paused")
	gs.paused = false
	check(gs.apply_action(SHIFT,0).success, "retry after clearing obstruction")
	gs.apply_action({"type":"restart_game"},0)
	check(not gs.phase_shifted and gs.path.size() == 12, "restart clears detour")
	gs.dispose()
	var other := state(0)
	check(not other.apply_action(SHIFT,0).success, "Spiral only")
	other.dispose()
	print("Reality Engine ",checks-failures,"/",checks,". Normal ",normal," ms, shifted ",shifted," ms.")
	quit(1 if failures else 0)
