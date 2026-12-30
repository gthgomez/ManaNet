extends Node

## Automated verification suite for the Map Explorer, difficulty selection,
## completion medals, mastery frame, favorites, filters, save continuity,
## strategic intel, and responsive geometry across supported viewports.

const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const Data := preload("res://ui/MapExplorerData.gd")

const VIEWPORTS := [
	Vector2i(568, 320),
	Vector2i(667, 375),
	Vector2i(844, 390),
	Vector2i(900, 600),
	Vector2i(1024, 768),
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
]

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + msg)
		print("FAIL: ", msg)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_data_models_and_prefs()
	_test_shared_starting_conditions()
	_test_all_16_data_comparisons()
	await _test_all_16_ui_launches()
	await _test_gallery_and_filters()
	await _test_detail_and_save_protection()
	await _test_viewports()
	print("MAP_EXPLORER_TEST passed=%d failed=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _test_data_models_and_prefs() -> void:
	# Fresh profile yields zero medals and unmastered
	var fresh := {"records": {}, "run_history": []}
	var fp := Data.map_progress(fresh, 0)
	_check(fp.earned_count == 0 and not fp.mastered and not fp.has_endless, "fresh profile has no medals")

	# Mastered + endless profile
	var mastered := {
		"records": {
			"2/beginner/direct": 15,
			"2/standard/direct": 30,
			"2/hard/direct": 45,
			"2/expert/direct": 60,
			"2/expert/endless/continued": 75,
		},
		"run_history": [
			{"map_id": 2, "won": true},
			{"map_id": 2, "won": false},
		],
	}
	var mp := Data.map_progress(mastered, 2)
	_check(mp.earned_count == 4 and mp.mastered, "all four completions trigger mastery")
	_check(mp.has_endless and mp.endless_best == 75, "endless record extracted accurately")
	_check(mp.runs == 2 and mp.wins == 1, "run history summary derived from real entries")

	# Favorites persistence & corruption recovery
	var prefs := Data.load_prefs()
	var initial_fav := Data.is_favorite(0, prefs)
	var after := Data.toggle_favorite(0)
	_check(after != initial_fav, "toggle_favorite flips state")
	Data.toggle_favorite(0)

	var corrupt_file := FileAccess.open(Data._prefs_path(), FileAccess.WRITE)
	if corrupt_file != null:
		corrupt_file.store_string("{not json")
		corrupt_file.close()
	var recovered := Data.load_prefs()
	_check(recovered.favorites is Array and recovered.last_mode == "beginner", "corrupt prefs recover cleanly")
	Data.save_prefs(recovered)

	# Route metrics match canonical geometry
	for map_def in Maps.MAPS:
		var metrics := Data.route_metrics(map_def)
		_check(metrics.length_px > 500 and metrics.turns >= 2, "route metrics valid for " + str(map_def.name))

func _test_shared_starting_conditions() -> void:
	var cases := [
		{"name": "default", "map_id": 0, "mode": "beginner", "cfg": {}},
		{"name": "plaza_bonus", "map_id": 3, "mode": "standard", "cfg": {}},
		{"name": "extra_gold", "map_id": 1, "mode": "hard", "cfg": {"extra_gold": 150}},
		{"name": "extra_lives", "map_id": 2, "mode": "expert", "cfg": {"extra_lives": 5}},
		{"name": "lives_override", "map_id": 3, "mode": "hard", "cfg": {"starting_lives_override": 1, "extra_lives": 10}},
		{"name": "negative_gold_clamp", "map_id": 0, "mode": "beginner", "cfg": {"extra_gold": -500}},
		{"name": "modifiers_combo", "map_id": 3, "mode": "standard", "cfg": {
			"extra_gold": 100,
			"rp_mult": 2.0,
			"hp_mult_enemies": 1.4,
			"speed_mult_enemies": 1.2,
			"kill_reward_mult": 0.85,
			"wave_bonus_mult": 1.5,
			"sell_disabled": true,
			"disabled_towers": ["sniper"],
			"starting_tower_type": "archer",
		}},
	]
	for c in cases:
		var cfg: Dictionary = (c.cfg as Dictionary).duplicate()
		cfg["mode"] = c.mode
		var s := Data.starting_summary(c.map_id, c.mode, cfg)
		var gs := GameState.new(Maps.MAPS[c.map_id].path, cfg, c.map_id)
		_check(s.gold == gs.gold, "shared[%s] gold %d == %d" % [c.name, s.gold, gs.gold])
		_check(s.lives == gs.lives, "shared[%s] lives %d == %d" % [c.name, s.lives, gs.lives])
		_check(s.waves == gs.goal, "shared[%s] goal %d == %d" % [c.name, s.waves, gs.goal])
		_check(bool(s.sell_disabled) == gs.sell_disabled, "shared[%s] sell_disabled matches" % c.name)
		_check(is_equal_approx(float(s.rp_mult), gs._rp_mult), "shared[%s] rp_mult matches" % c.name)
		_check(is_equal_approx(float(s.enemy_hp_mult), gs._enemy_hp_mult), "shared[%s] hp_mult matches" % c.name)
		_check(is_equal_approx(float(s.enemy_speed_mult), gs._enemy_speed_mult), "shared[%s] speed_mult matches" % c.name)
		_check(is_equal_approx(float(s.kill_reward_mult), gs._kill_reward_mult), "shared[%s] kill_reward_mult matches" % c.name)
		_check(is_equal_approx(float(s.wave_bonus_mult), gs._wave_bonus_mult), "shared[%s] wave_bonus_mult matches" % c.name)
		gs.dispose()
	print("SHARED_CALC_CASES count=%d" % cases.size())

func _test_all_16_data_comparisons() -> void:
	var cfg := Progression.get_run_config()
	var checked := 0
	for map_id in Maps.MAPS.size():
		for mode in Data.DIFFICULTY_ORDER:
			var s := Data.starting_summary(map_id, mode, cfg)
			var gs := GameState.new(Maps.MAPS[map_id].path, {"mode": mode}, map_id)
			_check(s.gold == gs.gold, "data map %d %s gold matches GameState (%d == %d)" % [map_id, mode, s.gold, gs.gold])
			_check(s.lives == gs.lives, "data map %d %s lives matches GameState (%d == %d)" % [map_id, mode, s.lives, gs.lives])
			_check(s.waves == gs.goal, "data map %d %s waves matches GameState (%d == %d)" % [map_id, mode, s.waves, gs.goal])
			gs.dispose()
			checked += 1
	print("MATRIX_DATA_COMPARISONS count=%d" % checked)

func _test_all_16_ui_launches() -> void:
	# Ensure no checkpoint blocks direct launch during the 16-config matrix.
	Progression.get_profile()["checkpoint"] = {}
	Progression.save_profile()
	var launches := 0
	for map_id in Maps.MAPS.size():
		for mode in Data.DIFFICULTY_ORDER:
			var screen: Node = await _mount()
			var card_idx: int = screen.ORDER.find(map_id)
			_check(card_idx >= 0, "matrix card index valid for map %d" % map_id)
			screen._reveal_map(map_id)
			await get_tree().process_frame
			screen._play_btns[card_idx].emit_signal("pressed")
			await get_tree().process_frame
			var d = screen._detail
			_check(is_instance_valid(d) and d.map_id == map_id, "matrix UI opened detail for map %d (%s)" % [map_id, mode])
			if is_instance_valid(d):
				d._select_mode(mode)
				_check(d.selected_mode == mode, "matrix UI selected mode %s on map %d" % [mode, map_id])
				var s := Data.starting_summary(map_id, mode, Progression.get_run_config())
				_check(str(Maps.MAPS[map_id].name) in d._summary_lbl.text, "matrix summary includes map name for %d/%s" % [map_id, mode])
				_check(str(s.gold) + "c" in d._summary_lbl.text, "matrix summary includes gold %dc for %d/%s" % [s.gold, map_id, mode])
				_check(str(s.lives) + " HP" in d._summary_lbl.text, "matrix summary includes lives %d for %d/%s" % [s.lives, map_id, mode])
			await _unmount(screen)
			# Launch the real GameScreen scene with the selected configuration.
			Progression.pending_map_id = map_id
			Progression.pending_mode = mode
			Progression.pending_resume = ""
			var game: Node = load("res://scenes/GameScreen.tscn").instantiate()
			get_tree().root.add_child(game)
			await get_tree().process_frame
			await get_tree().process_frame
			var expected := Data.starting_summary(map_id, mode, Progression.get_run_config())
			var gs = game.game_state
			_check(gs != null and gs.map_id == map_id and gs.mode == mode, "matrix GameScreen launched %d/%s" % [map_id, mode])
			if gs != null:
				_check(gs.gold == expected.gold and gs.lives == expected.lives and gs.goal == expected.waves,
					"matrix GameScreen resources match preview for %d/%s (gold=%d/%d lives=%d/%d goal=%d/%d)" % [
						map_id, mode, gs.gold, expected.gold, gs.lives, expected.lives, gs.goal, expected.waves])
			game.queue_free()
			await get_tree().process_frame
			launches += 1
	print("MATRIX_UI_GAMEPLAY_LAUNCHES count=%d" % launches)

func _mount() -> Node:
	var screen: Node = load("res://scenes/MapSelectScreen.tscn").instantiate()
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	return screen

func _unmount(screen: Node) -> void:
	screen.queue_free()
	await get_tree().process_frame

func _test_gallery_and_filters() -> void:
	var screen: Node = await _mount()
	_check(screen._cards.size() == Maps.MAPS.size(), "all %d playable maps rendered" % Maps.MAPS.size())
	_check(screen._title.text == "MAP EXPLORER", "Map Explorer header title shown")
	_check(screen._filter_btns.size() == 4, "4 lightweight filter buttons shown")

	# Favorites empty state and recovery
	screen._set_filter("favorites")
	await get_tree().process_frame
	_check(screen._empty_lbl.visible and screen._show_all_btn.visible, "empty favorites filter shows recovery state")
	screen._set_filter("all")
	await get_tree().process_frame
	_check(screen._scroll.visible and screen._visible_order.size() == Maps.MAPS.size(), "Show All restores all %d maps" % Maps.MAPS.size())

	# Toggle favorite on S-Curve (map_id 0) and filter
	Data.toggle_favorite(0)
	screen._prefs = Data.load_prefs()
	screen._set_filter("favorites")
	await get_tree().process_frame
	_check(screen._visible_order == [0], "Favorites filter shows only favorited map")
	Data.toggle_favorite(0)
	screen._prefs = Data.load_prefs()
	screen._set_filter("all")
	await _unmount(screen)

func _test_detail_and_save_protection() -> void:
	# Seed a real checkpoint on Spiral (map_id 2)
	var gs := GameState.new(Maps.MAPS[2].path, {"mode": "standard", "run_id": "test-save-01"}, 2)
	gs.wave = 7
	gs.stat_waves_survived = 6
	var saved_ok := Progression.store_checkpoint(gs)
	gs.dispose()
	_check(saved_ok, "seeded valid checkpoint on Spiral")
	var before_snap := Progression.checkpoint().duplicate(true)

	var screen: Node = await _mount()
	# Quick Play with an active save must route to detail view (never silently overwrite).
	Data.remember_selection(0, "hard")
	screen._prefs = Data.load_prefs()
	if screen._quick_play_btn != null:
		screen._quick_play()
		await get_tree().process_frame
		_check(is_instance_valid(screen._detail) and screen._detail.map_id == 0, "Quick Play with existing save opens detail view safely")
		if is_instance_valid(screen._detail):
			screen._detail._handle_back()
			await get_tree().process_frame

	var s_curve_idx: int = screen.ORDER.find(0)
	screen._play_btns[s_curve_idx].emit_signal("pressed")
	await get_tree().process_frame
	_check(is_instance_valid(screen._detail), "selecting map opens MapDetailView")
	if is_instance_valid(screen._detail):
		var d = screen._detail
		_check(d.map_id == 0, "MapDetailView opened for S-Curve")
		_check(d._diff_btns.size() == 4, "MapDetailView shows all 4 difficulty cards")
		d._select_mode("hard")
		_check(d.selected_mode == "hard", "changing difficulty updates selection")
		# Cancel branch via Cancel button
		d._handle_start_pressed()
		_check(d._confirming_overwrite and d._confirm_row.visible, "overwrite confirmation shown when checkpoint exists")
		d._cancel_overwrite()
		_check(not d._confirming_overwrite and not Progression.checkpoint().is_empty(), "canceling overwrite preserves checkpoint")
		# Cancel branch via Escape / handle_cancel keeps detail open and save intact
		d._handle_start_pressed()
		_check(d._confirming_overwrite, "overwrite confirmation re-opened for Escape test")
		var handled: bool = d.handle_cancel()
		_check(handled and not d._confirming_overwrite and is_instance_valid(screen._detail), "Escape cancels confirmation without closing detail view")
		Progression.load_profile()
		var after_cancel := Progression.checkpoint()
		_check(int(after_cancel.get("map", -1)) == int(before_snap.get("map", -2))
			and str(after_cancel.get("mode", "")) == str(before_snap.get("mode", ""))
			and int(after_cancel.get("wave", -1)) == int(before_snap.get("wave", -2))
			and str(after_cancel.get("id", "")) == str(before_snap.get("id", "")),
			"reloaded profile preserves original checkpoint verbatim after cancel")
		# Strategic intel toggle
		d._toggle_intel()
		_check(d._intel_box.visible, "strategic intel toggles open")
		# Tower Codex opens and closes cleanly
		screen._open_codex()
		await get_tree().process_frame
		_check(is_instance_valid(screen._codex), "Tower Codex opens from MapDetailView")
		screen._close_codex()
		await get_tree().process_frame
		_check(not is_instance_valid(screen._codex) and is_instance_valid(screen._detail), "Tower Codex closes back to MapDetailView")
		# Confirm replacement branch: verify callback receives intended new map/mode
		var replaced := {}
		d._on_start = func(mid: int, m: String):
			replaced["map_id"] = mid
			replaced["mode"] = m
		d._handle_start_pressed()
		_check(d._confirming_overwrite, "overwrite confirmation shown before confirm branch")
		d._confirm_overwrite()
		_check(int(replaced.get("map_id", -1)) == 0 and str(replaced.get("mode", "")) == "hard",
			"confirming replacement dispatches new map/mode (S-Curve / hard)")
		# Back returns to gallery and preserves focus
		d._handle_back()
		await get_tree().process_frame
		_check(not is_instance_valid(screen._detail) and screen._scroll.visible, "back returns to Map Explorer gallery")
		_check(screen._play_btns[s_curve_idx].has_focus(), "focus restored to previously selected map")
	await _unmount(screen)
	# Persist the replacement run and verify reload returns the NEW checkpoint.
	var new_gs := GameState.new(Maps.MAPS[0].path, {"mode": "hard", "run_id": "test-save-02"}, 0)
	new_gs.wave = 3
	new_gs.stat_waves_survived = 2
	var replaced_ok := Progression.store_checkpoint(new_gs)
	new_gs.dispose()
	_check(replaced_ok, "stored replacement checkpoint on S-Curve")
	Progression.load_profile()
	var after_replace := Progression.checkpoint()
	_check(int(after_replace.get("map", -1)) == 0 and str(after_replace.get("mode", "")) == "hard"
		and int(after_replace.get("wave", -1)) == 3 and str(after_replace.get("id", "")) == "test-save-02",
		"reloaded profile returns replacement checkpoint (S-Curve / hard / wave 3)")
	# Verify Resume from MapDetailView on matching map sets resume intent without clearing save.
	var screen2: Node = await _mount()
	screen2._open_detail(0, "hard")
	await get_tree().process_frame
	if is_instance_valid(screen2._detail):
		var resume_state := {"called": false}
		screen2._detail._on_resume = func(): resume_state["called"] = true
		_check(screen2._detail._resume_btn.visible, "Resume button visible on map matching active checkpoint")
		screen2._detail._handle_resume()
		_check(bool(resume_state["called"]) and not Progression.checkpoint().is_empty(), "Resume triggers continuation and preserves checkpoint")
	await _unmount(screen2)
	# Clear seeded checkpoint so subsequent tests start clean
	Progression.get_profile()["checkpoint"] = {}
	Progression.save_profile()

func _test_viewports() -> void:
	for vp in VIEWPORTS:
		get_tree().root.content_scale_size = vp
		get_tree().root.size = vp
		var screen: Node = await _mount()
		await get_tree().process_frame
		_check(screen._top_bar.get_global_rect().end.y <= vp.y, "%s gallery header on screen" % str(vp))
		screen._open_detail(2, "standard")
		await get_tree().process_frame
		await get_tree().process_frame
		_check(is_instance_valid(screen._detail) and screen._detail.size.x <= vp.x + 1.0, "%s detail fits viewport width" % str(vp))
		_check(screen._detail._start_btn.get_global_rect().end.y <= vp.y + 1.0, "%s Start CTA visible inside viewport" % str(vp))
		await _unmount(screen)
