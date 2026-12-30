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
	_test_all_16_combinations()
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

func _test_all_16_combinations() -> void:
	var cfg := Progression.get_run_config()
	for map_id in Maps.MAPS.size():
		for mode in Data.DIFFICULTY_ORDER:
			var s := Data.starting_summary(map_id, mode, cfg)
			var gs := GameState.new(Maps.MAPS[map_id].path, {"mode": mode}, map_id)
			_check(s.gold == gs.gold, "map %d %s gold matches GameState (%d == %d)" % [map_id, mode, s.gold, gs.gold])
			_check(s.lives == gs.lives, "map %d %s lives matches GameState (%d == %d)" % [map_id, mode, s.lives, gs.lives])
			_check(s.waves == gs.goal, "map %d %s waves matches GameState (%d == %d)" % [map_id, mode, s.waves, gs.goal])
			gs.dispose()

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
	_check(screen._cards.size() == 4, "all 4 playable maps rendered")
	_check(screen._title.text == "MAP EXPLORER", "Map Explorer header title shown")
	_check(screen._filter_btns.size() == 4, "4 lightweight filter buttons shown")

	# Favorites empty state and recovery
	screen._set_filter("favorites")
	await get_tree().process_frame
	_check(screen._empty_lbl.visible and screen._show_all_btn.visible, "empty favorites filter shows recovery state")
	screen._set_filter("all")
	await get_tree().process_frame
	_check(screen._scroll.visible and screen._visible_order.size() == 4, "Show All restores all 4 maps")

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

	var screen: Node = await _mount()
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
		# Trigger overwrite guard
		d._handle_start_pressed()
		_check(d._confirming_overwrite and d._confirm_row.visible, "overwrite confirmation shown when checkpoint exists")
		d._cancel_overwrite()
		_check(not d._confirming_overwrite and not Progression.checkpoint().is_empty(), "canceling overwrite preserves checkpoint")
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
		# Back returns to gallery and preserves focus
		d._handle_back()
		await get_tree().process_frame
		_check(not is_instance_valid(screen._detail) and screen._scroll.visible, "back returns to Map Explorer gallery")
		_check(screen._play_btns[s_curve_idx].has_focus(), "focus restored to previously selected map")
	await _unmount(screen)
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
