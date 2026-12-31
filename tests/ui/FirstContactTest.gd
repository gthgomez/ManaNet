extends Node

const Lab := preload("res://simulation/core/BreachLab.gd")
const Net := preload("res://simulation/core/ManaNetwork.gd")
const Coach := preload("res://ui/controllers/OnboardingOverlay.gd")
const Maps := preload("res://data/maps.gd")
const Types := preload("res://data/tower_types.gd")
var passed := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error(what)

func _ready() -> void:
	var path := OS.get_temp_dir().path_join("mananet-first-%d.json" % Time.get_ticks_usec())
	Progression.initialize(path)
	_links()
	_opening()
	_sandbox()
	_controls()
	await _sandbox_results()
	await _recover_story()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	print("FirstContactTest passed=%d failed=%d" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func _links() -> void:
	var view := ViewState.new()
	view.enter_placement("lightning")
	check(not view.can_preview_links(), "Invalid ghost cannot invent a Link")
	view.placement_ghost_valid = true
	check(view.can_preview_links(), "Valid ghost can preview Links")
	view.set_pending_placement(Vector2(440,240), "lightning", false)
	check(not view.can_preview_links(), "Invalid pin overrides a valid ghost")
	view.placement_ghost_valid = false
	view.set_pending_placement(Vector2(360,240), "lightning", true)
	check(view.can_preview_links(), "Valid pin overrides a stale ghost")
	view.clear_pending_placement()
	view.placement_ghost_valid = true
	view.waiting_for_move = true
	check(not view.can_preview_links(), "No second Link until the ghost moves")
	var towers := [
		Tower.new(Vector2(100,200), "conduit", 0),
		Tower.new(Vector2(200,200), "sniper", 1),
		Tower.new(Vector2(100,300), "mage", 2)]
	var existing := Net.compute_links(towers)
	var next := Net.preview(towers, existing, 3, Vector2(100,100), "prism")
	check(next.gained.is_empty() and next.lost.is_empty(), "Equal distance keeps older IDs")
	next = Net.preview(towers, existing, 3, Vector2(100,132), "prism")
	check(next.gained.size() == 1 and next.lost.size() == 1, "Warn about a displaced relay")
	check(towers.size() == 3 and existing.size() == 2, "No preview mutation")
	var staged := [{"tower_type":"archer", "pos":Vector2(440,240)}]
	var planned := Net.preview([], [], 27, Vector2(360,240), "lightning", staged)
	check(planned.gained.size() == 1 and planned.gained[0].a == 27 and planned.gained[0].b == 28 and planned.gained[0].synergy == "overcharge", "Planning forecast includes staged defenders with the next placement IDs")
	towers.append(Tower.new(Vector2(100,132), "prism", 3))
	var built := Net.compute_links(towers)
	check(next.gained[0] in built and next.lost[0] not in built, "Predicted links match after purchase")

func _opening() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var coach := Coach.new(layer)
	coach.maybe_start(false, false)
	coach.notify("purchase_upgrade")
	coach.notify("claim_reward")
	check(not Progression.is_tutorial_completed(), "Cannot claim on launch")
	var gs := GameState.new(Maps.MAPS[2].path, {"mode":"beginner", "run_id":"open-test", "rng_seed":4242, "mana_network_enabled":true}, 2)
	for row in [["archer",Vector2(440,240)], ["lightning",Vector2(360,240)]]:
		var result := gs.apply_action({"type":"place_tower", "tower_type":row[0], "pos":row[1]}, 0)
		check(result.success, "Valid opening purchase")
	check(gs.network_links.size() == 1, "Live opening link")
	gs.network_pulses[gs.towers[0].id] = {"overcharge": 123}
	gs.recompute_network_links()
	check(gs.network_pulses.is_empty(), "Changed layout drops stale pulses")
	gs.start_wave()
	coach.observe(gs)
	check(coach.tracker.current_step().id == "observe_combat", "No forced inspection after launch")
	gs.enemies_spawned = 1
	gs.stat_kill_gold = 3
	coach.observe(gs)
	check(coach.tracker.current_step().id == "spot_cluster", "Earlier upgrades count")
	gs.wave = 5
	gs.stat_waves_survived = 4
	gs.wave_ready = true
	coach.observe(gs)
	check(coach.skip_btn.text != "Claim" and coach.prompt_lbl.text.contains("3 hits"), "Arrival is not victory")
	gs.wave_ready = false
	coach.observe(gs)
	check(coach.skip_btn.text == "Skip", "No mid-boss reward")
	gs.wave = 6
	gs.wave_shop_pending = true
	gs.stat_waves_survived = 5
	coach.observe(gs)
	check(coach.skip_btn.text == "Claim", "Creative builds can finish")
	var temp := Progression._save_path + ".tmp"
	check(DirAccess.make_dir_absolute(temp) == OK, "Simulate reward write failure")
	coach.skip_btn.pressed.emit()
	check(coach.tracker.active and not coach.tracker.reward_claimed and not Progression.is_tutorial_completed(), "Failed claim remains retryable")
	check(DirAccess.remove_absolute(temp) == OK, "Remove reward obstruction")
	coach.skip_btn.pressed.emit()
	var bank := int(Progression.get_profile().banked_rp)
	check(Progression.is_tutorial_completed() and bank == 15, "Reward after first clear")
	coach.replay()
	coach.observe(gs)
	check(coach.tracker.active and not coach.tracker.completed and coach.skip_btn.text == "Done", "Replay waits for Done")
	coach.skip_btn.pressed.emit()
	check(coach.tracker.completed and not coach.tracker.active, "Replay finishes only after Done")
	check(Progression.get_profile().banked_rp == bank, "No duplicate reward")
	coach.maybe_start(false, true)
	check(not coach.panel.visible and not coach.tracker.active, "No guide in sandbox")
	gs.dispose()
	layer.queue_free()

func _sandbox() -> void:
	var code := preload("res://simulation/core/ChallengeCode.gd")
	var lab := Lab.new()
	var before := Progression.get_profile().duplicate(true)
	check(Lab.sandbox(12,5,true).is_empty() and Lab.sandbox(0,61,true).is_empty(), "Reject invalid selectors")
	for id in Maps.MAPS.size():
		var wave := (id + 1) * 5
		var linked := id % 2 == 0
		var record := Lab.sandbox(id, wave, linked)
		var imported := code.parse(code.export_code(record), Progression)
		check(lab.queue(imported, "Challenge"), "Share new and classic challenge codes")
		var shared := lab.take()
		check(shared != null and shared.mana_network_enabled == linked, "Sharing preserves Links")
		if shared != null:
			shared.dispose()
		check(lab.queue(record, "Sandbox"), "Queue district %d" % id)
		var gs := lab.take()
		if gs == null:
			check(false, "Decode sandbox wave")
			continue
		check(gs.wave == wave and gs.map_id == id and gs.gold == 50000 and gs.mana_network_enabled == linked, "Sandbox entry")
		check(gs._is_boss_wave() and gs.wave_ready and gs.changes_left < 0 and not gs.schedule().is_empty(), "Real boss and free changes")
		check(not Progression.store_checkpoint(gs) and Progression.record_run(gs, id).rp == 0, "No checkpoint or payout")
		gs.dispose()
	check(Progression.get_profile() == before, "Practice cannot change profile")
	var linked_gs := Lab.Snapshot.decode(Lab.sandbox(2,1,true))
	for row in [["archer",Vector2(440,240)],["lightning",Vector2(360,240)]]:
		linked_gs.apply_action({"type":"place_tower", "tower_type":row[0], "pos":row[1]},0)
	linked_gs.towers[0].hit_counter = 3
	linked_gs.wave = 61
	linked_gs.stat_waves_survived = 60
	linked_gs.endless = true
	linked_gs.entry_goal = 60
	linked_gs.active_protocols = ["echo_strike", "network_amp"]
	var shared_code := code.export_code(Lab.Snapshot.encode(linked_gs))
	var copy := Lab.Snapshot.decode(code.parse(shared_code, Progression))
	check(copy != null and copy.network_links.size() == 1 and copy.towers[0].hit_counter == 3 and copy.active_protocols == linked_gs.active_protocols, "Shared encounter keeps Overcharge cadence and protocols")
	if copy:
		copy.dispose()
	linked_gs.dispose()

func _sandbox_results() -> void:
	var tree := get_tree()
	await tree.process_frame
	if tree.current_scene == self:
		tree.current_scene = null
	var baseline := Progression.get_profile().duplicate(true)
	var bytes := FileAccess.get_file_as_bytes(Progression._save_path)
	for held in [false, true]:
		var wave := 1 if held else 60
		check(Progression.lab.queue(Lab.sandbox(2, wave, true), "Sandbox"), "Open sandbox")
		tree.change_scene_to_file("res://scenes/GameScreen.tscn")
		await tree.scene_changed
		var battle := tree.current_scene
		var gs: GameState = battle.game_state
		battle._plan_ctrl.enter_mode()
		battle._plan_ctrl.stage_ghost("archer", Vector2(440,240))
		battle._on_wave_btn_pressed()
		check(gs.wave_ready and battle._plan_ctrl.active and gs.towers.is_empty(), "Start shortcut cannot silently discard a plan")
		battle._plan_ctrl.exit_mode()
		battle._dispatch({"type":"place_tower", "tower_type":"archer", "pos":Vector2(440,240)}, Time.get_ticks_msec())
		if held:
			battle._dispatch({"type":"place_tower", "tower_type":"lightning", "pos":Vector2(360,240)}, Time.get_ticks_msec())
		battle._wave_btn.pressed.emit()
		for _tick in 6000:
			if gs.game_state != "playing" or gs.stat_waves_survived >= wave:
				break
			gs.update_simulation(gs.wall_now() + 50)
		check(gs.game_state == "game_over" or gs.stat_waves_survived == wave, "Sandbox resolved")
		battle._on_run_ended()
		await tree.scene_changed
		var result := tree.current_scene
		check(result._title_lbl.text == ("WAVE HELD" if held else "BREACH"), "Sandbox outcome")
		var labels: Array = result._stats_box.find_children("*", "Label", true, false)
		check(labels.any(func(node): return node.text.contains(" damage  /  ")), "Damage report on both outcomes")
		check(Progression.get_profile() == baseline, "Results preserve campaign")
		check(bytes == FileAccess.get_file_as_bytes(Progression._save_path), "Exercise does not write to disk")
		tree.current_scene = null
		result.queue_free()
		await tree.process_frame

func _recover_story() -> void:
	var tree := get_tree()
	Progression.pending_map_id = 2
	Progression.pending_mode = "beginner"
	Progression.pending_story_mission_id = "1-1"
	tree.change_scene_to_file("res://scenes/GameScreen.tscn")
	await tree.scene_changed
	var battle := tree.current_scene
	var gs: GameState = battle.game_state
	battle._dispatch({"type":"place_tower", "tower_type":"archer", "pos":Vector2(440,240)}, Time.get_ticks_msec())
	battle._wave_btn.pressed.emit()
	check(not battle.view_state.waiting_for_move, "Start releases idle continuous placement")
	var run_id := gs.run_id
	gs.wave = gs.goal
	gs.stat_waves_survived = gs.goal
	gs.wave_ready = false
	gs.game_state = "won"
	var bank := Progression.get_banked_rp()
	var temp := Progression._save_path + ".tmp"
	check(DirAccess.make_dir_absolute(temp) == OK, "Simulate failed Story save")
	battle._on_run_ended()
	await tree.scene_changed
	var result := tree.current_scene
	check(result._retry_btn.disabled and result._map_btn.disabled and not result._next_btn, "No second run or next mission during failed save")
	result._on_retry()
	check(Progression.pending_matches_run(run_id) and not result.has_meta("leaving") and not Progression.is_story_mission_completed("1-1"), "Retry Run does not replace a pending save")
	check(DirAccess.remove_absolute(temp) == OK, "Unblock Story save")
	result.get_node("Panel/VBox/RetrySaveBtn").pressed.emit()
	await tree.scene_changed
	result = tree.current_scene
	check(not Progression.has_pending_run() and Progression.checkpoint().get("id") == run_id, "Retry saved the original Story run")
	check(Progression.is_story_mission_completed("1-1") and result._next_btn != null and result._next_btn.text == "Next Mission", "Next Mission available only after retry")
	# The menu schedules its initial focus after layout. Let that production
	# action finish before tearing down the result scene, even in fast CI.
	for _frame in 120:
		if result._next_btn == null or result._next_btn.has_focus():
			break
		await tree.process_frame
	check(result._next_btn != null and result._next_btn.has_focus(), "Next Mission receives focus after recovery")
	check(Progression.get_banked_rp() == bank + Progression.pending_end_stats.rp_earned and Progression.pending_end_stats.story_bonus_shards == 15, "Retry displays the banked Story bonus")
	tree.current_scene = null
	result.queue_free()
	await tree.process_frame

func _controls() -> void:
	var view := ViewState.new()
	view.configure_from_settings({"combat_view":"tactical", "particles":true, "damage_numbers":true})
	check(not view.particles and not view.numbers, "Tactical declutter")
	view.configure_from_settings({"combat_view":"cinematic", "reduce_motion":true})
	view.start_screen_shake(40)
	check(view.get_screen_shake_offset(42) == Vector2.ZERO, "Reduce motion wins")
	for key in Types.TOWER_TYPES_LIST:
		check(JuiceManager.WEAPON_GROUPS.has(key), "Weapon cue for " + key)
	check(JuiceManager.cue_for(JuiceManager.Music.COMBAT, 3, 2, false) == "access", "Early tension")
	check(JuiceManager.cue_for(JuiceManager.Music.COMBAT, 16, 6, false) == "dead_channel", "Blackout")
	check(JuiceManager.cue_for(JuiceManager.Music.COMBAT, 16, 6, true) == "collapse", "Emergency takes priority")
	check(JuiceManager.cue_for(JuiceManager.Music.BOSS, 60, 11, true) == "singularity", "Finale takes priority")
