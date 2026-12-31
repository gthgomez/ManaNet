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
	# Detach self from current_scene slot so production change_scene_to_file()
	# transitions can run freely without freeing the test runner.
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_test_data_models_and_prefs()
	_test_shared_starting_conditions()
	_test_all_16_data_comparisons()
	await _test_all_16_ui_launches()
	await _test_gallery_and_filters()
	await _test_detail_and_save_protection()
	await _test_viewports()
	if is_instance_valid(get_tree().current_scene):
		get_tree().current_scene.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame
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

func _wait_for_scene(expected_name: String, max_frames := 90) -> Node:
	for _i in range(max_frames):
		await get_tree().process_frame
		var cur := get_tree().current_scene
		if is_instance_valid(cur) and str(cur.name) == expected_name:
			await get_tree().process_frame
			return cur
	return null

func _open_explorer_scene() -> Node:
	Progression.pending_map_id = -1
	Progression.pending_mode = ""
	Progression.pending_resume = ""
	get_tree().change_scene_to_file("res://scenes/MapSelectScreen.tscn")
	var screen := await _wait_for_scene("MapSelectScreen")
	_check(is_instance_valid(screen), "transitioned to real MapSelectScreen")
	return screen

func _test_all_16_ui_launches() -> void:
	# Ensure no checkpoint blocks direct launch during the full map x difficulty matrix.
	Progression.get_profile()["checkpoint"] = {}
	Progression.save_profile()
	var launches := 0
	for map_id in Maps.MAPS.size():
		for mode in Data.DIFFICULTY_ORDER:
			var screen: Node = await _open_explorer_scene()
			if not is_instance_valid(screen):
				continue
			var card_idx: int = screen.ORDER.find(map_id)
			_check(card_idx >= 0, "matrix card index valid for map %d" % map_id)
			screen._reveal_map(map_id)
			await get_tree().process_frame
			screen._play_btns[card_idx].emit_signal("pressed")
			await get_tree().process_frame
			var d = screen._detail
			_check(is_instance_valid(d) and d.map_id == map_id, "matrix UI opened detail for map %d (%s)" % [map_id, mode])
			_check(get_tree().current_scene == screen, "gameplay did not start prematurely before Start press for %d/%s" % [map_id, mode])
			if not is_instance_valid(d):
				continue
			_check(d._preview._terrain._map.path == Maps.MAPS[map_id].path,
				"detail preview tracks district %d" % map_id)
			_check(d._network_btn.is_visible_in_tree() and d._network_btn.get_parent() == d._cta_row,
				"Links are discoverable alongside Start on a fresh run")
			if map_id == 0 and mode == "beginner":
				var before_links := bool(Progression.get_run_config().get("mana_network_enabled", false))
				d._network_btn.pressed.emit()
				_check(bool(Progression.get_run_config().mana_network_enabled) != before_links, "Links toggle updates actual run rules")
				d._network_btn.pressed.emit()
				_check(bool(Progression.get_run_config().mana_network_enabled) == before_links, "Links toggle restores Classic")
			d._customize.pressed.emit()
			_check(d._network_btn.visible and d._mod_note.visible, "customization reveals optional rules")
			d._customize.pressed.emit()
			# Press the real difficulty control button (not internal _select_mode).
			var diff_btn: Button = d._diff_btns.get(mode)
			_check(is_instance_valid(diff_btn), "real difficulty button exists for %s" % mode)
			if is_instance_valid(diff_btn):
				diff_btn.emit_signal("pressed")
				await get_tree().process_frame
			_check(d.selected_mode == mode, "matrix UI selected mode %s on map %d" % [mode, map_id])
			var expected := Data.starting_summary(map_id, mode, Progression.get_run_config())
			_check(str(Maps.MAPS[map_id].name).to_upper() == d._title_lbl.text, "briefing identifies map %d" % map_id)
			_check(d._credits.text == "%d starting Credits" % expected.gold, "starting Credits match %d/%s" % [map_id, mode])
			_check("%d Integrity" % expected.lives in diff_btn.text and "%d waves" % expected.waves in diff_btn.text, "card shows real run conditions")
			_check(d._start_btn.text == "Start " + mode.capitalize() and diff_btn.button_pressed, "Start names selected difficulty")
			_check(not d._detail_panel.visible and not d._mode_row.visible, "advanced details collapsed")
			d._rules.pressed.emit()
			_check(d._detail_panel.visible and "Wave %d boss" % expected.waves in d._detail_lbl.text, "boss details match selected goal")
			d._rules.pressed.emit()
			# Press the real Start button and wait for the production scene transition.
			d._start_btn.emit_signal("pressed")
			var game := await _wait_for_scene("GameScreen")
			_check(is_instance_valid(game), "production Start transitioned to GameScreen for %d/%s" % [map_id, mode])
			if is_instance_valid(game):
				var gs = game.game_state
				_check(gs != null and gs.map_id == map_id and gs.mode == mode, "matrix GameScreen launched %d/%s via Start" % [map_id, mode])
				if gs != null:
					_check(gs.gold == expected.gold and gs.lives == expected.lives and gs.goal == expected.waves,
						"matrix GameScreen resources match preview for %d/%s (gold=%d/%d lives=%d/%d goal=%d/%d)" % [
							map_id, mode, gs.gold, expected.gold, gs.lives, expected.lives, gs.goal, expected.waves])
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

	for card in screen._cards:
		_check(card.thumb._map.path == Maps.MAPS[card.map_id].path and card.thumb._road.mesh != null,
			"district %d uses the playable road" % card.map_id)
	screen._seek(0, false)
	screen._step_by(1)
	_check(screen._destination == 6, "Next moves one full gallery page")
	screen._seek(0, false)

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

func _find_legal_spot(gs: GameState, ttype: String = "archer") -> Vector2:
	for y in range(100, 500, 30):
		for x in range(100, 800, 30):
			var p := Vector2(x, y)
			if gs.can_place_tower(p, ttype)[0]:
				return p
	return Vector2(-1, -1)

func _test_detail_and_save_protection() -> void:
	# 1. Start a real campaign on Spiral (map_id 2, standard) through production UI.
	Progression.get_profile()["checkpoint"] = {}
	Progression.save_profile()
	var start_screen: Node = await _open_explorer_scene()
	var spiral_idx: int = start_screen.ORDER.find(2)
	start_screen._reveal_map(2)
	await get_tree().process_frame
	start_screen._play_btns[spiral_idx].emit_signal("pressed")
	await get_tree().process_frame
	_check(is_instance_valid(start_screen._detail) and start_screen._detail.map_id == 2, "opened Spiral detail for real campaign start")
	start_screen._detail._diff_btns["standard"].emit_signal("pressed")
	await get_tree().process_frame
	start_screen._detail._start_btn.emit_signal("pressed")
	var spiral_game := await _wait_for_scene("GameScreen")
	_check(is_instance_valid(spiral_game) and spiral_game.game_state != null and spiral_game.game_state.map_id == 2, "real Start launched Spiral GameScreen")
	if not is_instance_valid(spiral_game) or spiral_game.game_state == null:
		return
	var s_gs: GameState = spiral_game.game_state
	var s_spot := _find_legal_spot(s_gs, "archer")
	var s_place := s_gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": s_spot}, 0)
	_check(bool(s_place.get("success", false)), "placed real archer on Spiral before checkpoint save")
	# Save via the production Save & Exit button inside pause modal.
	spiral_game._pause_btn.emit_signal("pressed")
	await get_tree().process_frame
	spiral_game._save_btn.emit_signal("pressed")
	var after_save_scene := await _wait_for_scene("MapSelectScreen", 120)
	if not is_instance_valid(after_save_scene):
		# Some builds return to MenuScreen on save & exit; navigate to MapSelectScreen.
		await _open_explorer_scene()
	Progression.load_profile()
	var before_snap := Progression.checkpoint().duplicate(true)
	_check(not before_snap.is_empty() and int(before_snap.get("map", -1)) == 2 and str(before_snap.get("mode", "")) == "standard",
		"production Save & Exit persisted real Spiral/standard checkpoint")

	# 2. Browse S-Curve, test Cancel button and Escape/Back keep original checkpoint intact.
	var screen: Node = get_tree().current_scene
	if not is_instance_valid(screen) or str(screen.name) != "MapSelectScreen":
		screen = await _open_explorer_scene()
	# A save takes priority over the home shortcut, including after selecting another map.
	Data.remember_selection(0, "hard")
	var home = load("res://scenes/MenuScreen.tscn").instantiate()
	get_tree().root.add_child(home)
	await get_tree().process_frame
	_check(home._quick_play == null and is_instance_valid(home._resume), "Continue replaces Quick Play when a checkpoint exists")
	await _unmount(home)
	var s_curve_idx: int = screen.ORDER.find(0)
	screen._reveal_map(0)
	await get_tree().process_frame
	screen._play_btns[s_curve_idx].emit_signal("pressed")
	await get_tree().process_frame
	_check(is_instance_valid(screen._detail), "selecting map opens MapDetailView")
	if is_instance_valid(screen._detail):
		var d = screen._detail
		_check(d.map_id == 0, "MapDetailView opened for S-Curve")
		_check(d._diff_btns.size() == 4, "MapDetailView shows all 4 difficulty cards")
		d._diff_btns["hard"].emit_signal("pressed")
		await get_tree().process_frame
		_check(d.selected_mode == "hard", "changing difficulty updates selection")
		# Cancel branch via real Cancel button
		d._start_btn.emit_signal("pressed")
		await get_tree().process_frame
		_check(d._confirming_overwrite and d._confirm_row.visible, "overwrite confirmation shown when checkpoint exists")
		d._confirm_cancel_btn.emit_signal("pressed")
		await get_tree().process_frame
		_check(not d._confirming_overwrite and not Progression.checkpoint().is_empty(), "canceling overwrite preserves checkpoint")
		# Cancel branch via Escape / handle_cancel keeps detail open and save intact
		d._start_btn.emit_signal("pressed")
		await get_tree().process_frame
		_check(d._confirming_overwrite, "overwrite confirmation re-opened for Escape test")
		await _escape()
		_check(is_instance_valid(screen._detail) and not d._confirming_overwrite, "Escape cancels confirmation without closing detail view")
		Progression.load_profile()
		var after_cancel := Progression.checkpoint()
		_check(int(after_cancel.get("map", -1)) == int(before_snap.get("map", -2))
			and str(after_cancel.get("mode", "")) == str(before_snap.get("mode", ""))
			and int(after_cancel.get("wave", -1)) == int(before_snap.get("wave", -2))
			and str(after_cancel.get("id", "")) == str(before_snap.get("id", "")),
			"reloaded profile preserves original checkpoint verbatim after cancel")
		d._rules.pressed.emit()
		await _escape()
		_check(is_instance_valid(screen._detail) and not d._detail_panel.visible, "Escape closes only boss details")
		d._customize.pressed.emit()
		d._intel_toggle.pressed.emit()
		_check(d._intel_box.visible, "strategic intel toggles open")
		# Tower Codex opens and closes cleanly
		d._codex_btn.pressed.emit()
		await get_tree().process_frame
		_check(is_instance_valid(screen._codex), "Tower Codex opens from MapDetailView")
		await _escape()
		await get_tree().process_frame
		_check(not is_instance_valid(screen._codex) and is_instance_valid(screen._detail), "Tower Codex closes back to MapDetailView")
		await _escape()
		_check(is_instance_valid(screen._detail) and d._diff_grid.visible and d.selected_mode == "hard", "Escape leaves Customize and restores selection")
		# Back returns to gallery and preserves focus
		d._back_btn.emit_signal("pressed")
		await get_tree().process_frame
		_check(not is_instance_valid(screen._detail) and screen._scroll.visible, "back returns to Map Explorer gallery")
		_check(screen._play_btns[s_curve_idx].has_focus(), "focus restored to previously selected map")

		# 3. Confirm replacement through REAL production buttons (no fake callbacks!).
		screen._play_btns[s_curve_idx].emit_signal("pressed")
		await get_tree().process_frame
		var d2 = screen._detail
		d2._diff_btns["hard"].emit_signal("pressed")
		await get_tree().process_frame
		d2._start_btn.emit_signal("pressed")
		await get_tree().process_frame
		_check(d2._confirming_overwrite, "overwrite confirmation shown before real Replace Save")
		d2._confirm_go_btn.emit_signal("pressed")
		var new_game := await _wait_for_scene("GameScreen")
		_check(is_instance_valid(new_game) and new_game.game_state != null
			and new_game.game_state.map_id == 0 and new_game.game_state.mode == "hard",
			"real Replace Save launched S-Curve/hard GameScreen")
		if is_instance_valid(new_game) and new_game.game_state != null:
			var n_gs: GameState = new_game.game_state
			var n_spot := _find_legal_spot(n_gs, "archer")
			var n_place := n_gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": n_spot}, 0)
			_check(bool(n_place.get("success", false)), "placed real archer on replacement S-Curve/hard run")
			var expected_gold := n_gs.gold
			var expected_towers := n_gs.towers.size()
			new_game._pause_btn.emit_signal("pressed")
			await get_tree().process_frame
			new_game._save_btn.emit_signal("pressed")
			await _wait_for_scene("MapSelectScreen", 90)
			Progression.load_profile()
			var after_replace := Progression.checkpoint()
			_check(int(after_replace.get("map", -1)) == 0 and str(after_replace.get("mode", "")) == "hard"
				and str(after_replace.get("id", "")) != str(before_snap.get("id", "")),
				"reloaded profile returns real replacement checkpoint (S-Curve / hard, new run id)")
			# 4. Resume through REAL Resume button on MapDetailView and verify board + action.
			var screen2: Node = await _open_explorer_scene()
			var idx2: int = screen2.ORDER.find(0)
			screen2._reveal_map(0)
			await get_tree().process_frame
			screen2._play_btns[idx2].emit_signal("pressed")
			await get_tree().process_frame
			_check(is_instance_valid(screen2._detail) and screen2._detail._resume_btn.visible,
				"Resume button visible on map matching active replacement checkpoint")
			screen2._detail._resume_btn.emit_signal("pressed")
			var resumed := await _wait_for_scene("GameScreen")
			_check(is_instance_valid(resumed) and resumed.game_state != null, "real Resume transitioned back into GameScreen")
			if is_instance_valid(resumed) and resumed.game_state != null:
				var r_gs: GameState = resumed.game_state
				_check(r_gs.map_id == 0 and r_gs.mode == "hard" and r_gs.towers.size() == expected_towers and r_gs.gold == expected_gold,
					"resumed run matches replacement board (map=%d mode=%s towers=%d/%d gold=%d/%d)" % [
						r_gs.map_id, r_gs.mode, r_gs.towers.size(), expected_towers, r_gs.gold, expected_gold])
				var second_spot := _find_legal_spot(r_gs, "archer")
				var second_place := r_gs.apply_action({"type": "place_tower", "tower_type": "archer", "pos": second_spot}, 0)
				_check(bool(second_place.get("success", false)) and r_gs.gold < expected_gold,
					"resumed run allows follow-up purchase and deducts Credits")

	# Clear seeded checkpoint so subsequent tests start clean
	Progression.get_profile()["checkpoint"] = {}
	Progression.save_profile()

func _escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		get_viewport().push_input(event)
		await get_tree().process_frame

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
		var detail = screen._detail
		for card in detail._diff_btns.values():
			_check(detail._right_scroll.get_global_rect().grow(1).encloses(card.get_global_rect()), "%s visible %s" % [vp, card.text])
		_check(detail._right_scroll.get_global_rect().grow(1).encloses(detail._rules.get_global_rect()), "%s rules visible without scrolling" % str(vp))
		await _unmount(screen)
