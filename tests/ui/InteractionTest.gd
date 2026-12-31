extends Node

# Interaction test: pushes real mouse events at real control rects and verifies
# the resulting state. This is the layer headless geometry tests cannot cover:
# a control that is on-screen and correctly sized but does not receive clicks.
#
# Run: godot --headless --path . res://tests/ui/InteractionTest.tscn

const Guide := preload("res://ui/TowerGuide.gd")
const REAL_SAVE_PATH := "user://td_progression.json"
const SANDBOX_PATH := "user://td_progression.interaction.json"

var _pass: int = 0
var _fail: int = 0
var _real_before: PackedByteArray = PackedByteArray()
var _real_existed: bool = false

func _ready() -> void:
	var root: Window = get_tree().root
	root.content_scale_size = Vector2i(900, 600)
	root.size = Vector2i(900, 600)
	await get_tree().process_frame
	await get_tree().process_frame
	_real_existed = FileAccess.file_exists(REAL_SAVE_PATH)
	if _real_existed:
		_real_before = FileAccess.get_file_as_bytes(REAL_SAVE_PATH)
	Progression.set_save_path(SANDBOX_PATH)
	Progression.load_profile()
	Progression.reset_settings()
	_test_music()
	await _run()
	_verify_real_save_untouched()
	print("--- RESULTS ---")
	print("PASS: %d" % _pass)
	print("FAIL: %d" % _fail)
	get_tree().quit(1 if _fail > 0 else 0)

func _test_music() -> void:
	# Exercise the playback path even on the headless dummy driver.
	JuiceManager._configure_music(true, -6.)
	var layers := JuiceManager._music
	_check(layers.size() == 3, "Music starts three layers")
	JuiceManager._configure_music(true, -6.)
	_check(layers.size() == 3, "Settings refresh does not duplicate players")
	for player in layers:
		_check(player.playing and player.stream.loop, "Music loops across phase changes")
	JuiceManager.set_music_phase(JuiceManager.Music.BUILD)
	JuiceManager._process(2.)
	_check(layers[1].volume_db < -70., "Planning keeps percussion quiet")
	JuiceManager.set_music_phase(JuiceManager.Music.BOSS)
	JuiceManager._process(2.)
	_check(is_equal_approx(layers[1].volume_db, -6.), "Boss brings in full percussion at chosen volume")
	JuiceManager._configure_music(true, 0.)
	JuiceManager._process(1.)
	JuiceManager._configure_music(true, -24.)
	JuiceManager._process(1.)
	_check(is_equal_approx(layers[1].volume_db, -24.), "Music reaches quiet volume within one second")
	JuiceManager.set_music_phase(JuiceManager.Music.MENU)
	JuiceManager._configure_music(false, -6.)
	_check(layers.is_empty(), "Disabling music releases all layers")
	JuiceManager.configure_from_progression()

func _check(ok: bool, message: String) -> void:
	if ok:
		_pass += 1
		print("[PASS] %s" % message)
	else:
		_fail += 1
		push_error("[FAIL] %s" % message)

func _mount(path: String) -> Node:
	var scene: Node = load(path).instantiate()
	get_tree().root.add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	return scene

func _unmount(scene: Node) -> void:
	scene.queue_free()
	await get_tree().process_frame

func _click_control(ctrl: Control, hold_for_refresh := false) -> void:
	var pos: Vector2 = ctrl.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	get_viewport().push_input(down)
	if hold_for_refresh:
		await get_tree().process_frame
		await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	get_viewport().push_input(up)
	await get_tree().process_frame
	await get_tree().process_frame

func _click_at(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	get_viewport().push_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	get_viewport().push_input(up)
	await get_tree().process_frame
	await get_tree().process_frame

func _run() -> void:
	await _test_game_screen_clicks()
	await _test_settings_and_deck_clicks()
	await _test_modifier_clicks()
	await _test_city()
	await _test_exercises()

func _test_exercises() -> void:
	const Lab := preload("res://simulation/core/BreachLab.gd")
	const Code := preload("res://simulation/core/ChallengeCode.gd")
	const Snapshot := preload("res://simulation/core/RunSnapshot.gd")
	var before := Progression.get_profile().duplicate(true)
	var previous := before.duplicate(true)
	for key in Progression.COMMAND_SETTINGS:
		previous.settings.erase(key)
	var path := SANDBOX_PATH + ".previous"
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(previous))
	file.close()
	var restored := Progression._inspect_save_file(path,true)
	_check(restored.kind == "supported" and restored.profile.settings.hud_scale == 1.0 and restored.profile.banked_rp == before.banked_rp,
		"recovery accepts a complete previous-release profile without changing Shards")
	previous.settings.hud_scale = 1.0
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(previous))
	file.close()
	_check(Progression._inspect_save_file(path,true).kind == "corrupt", "a partially written settings group is still rejected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var lab := Progression.lab
	lab.reset()
	var daily := Lab.daily("2026-12-29")
	_check(not daily.is_empty() and daily == Lab.daily("2026-12-29"), "UTC daily starts from a fixed seed and equipment")
	_check(daily.seed != Lab.daily("2026-12-30").seed, "daily rotates by date")
	_check(lab.queue(daily,"Daily"), "valid daily queues once")
	var game := await _mount("res://scenes/GameScreen.tscn")
	var gs: GameState = game.game_state
	_check(gs.map_id == daily.map and gs.wave == daily.wave and gs.lives == 1 and gs.starting_capacity == 1 and gs.exercise == "Daily" and gs.changes_left == 3, "daily opens correct exercise")
	_check(not Progression.store_checkpoint(gs) and Progression.record_run(gs,gs.map_id).rp == 0, "practice cannot commit a checkpoint or a payout")
	# An unpaid second path must not prevent a loss from being replayed.
	gs.gold = 1000
	for y in range(70,440,50):
		var pos := Vector2(180,y)
		if gs.can_place_tower(pos,"sniper")[0]:
			game._dispatch({"type":"place_tower","tower_type":"sniper","pos":pos},0)
			break
	game.view_state.selected_tower_id = 0
	game._on_path_upgrade_pressed("Top")
	game._on_path_upgrade_pressed("Middle")
	_check(gs.towers[0].tracker.has_pending_promotion() and Snapshot.encode(gs).is_empty(),
		"an unpaid secondary path still blocks raw snapshots")
	var balance := gs.gold
	var moves := gs.changes_left
	game._on_close_panel_pressed()
	_check(not gs.towers[0].tracker.has_pending_promotion() and not game.view_state.promotion_pending,
		"dismissing a defender releases the unpaid preview")
	game.view_state.selected_tower_id = 0
	game._on_path_upgrade_pressed("Middle")
	game._dispatch({"type":"start_wave"},Time.get_ticks_msec())
	_check(not lab.boundary.is_empty() and gs.gold == balance and gs.changes_left == moves and gs.towers[0].tracker.secondary_path == "",
		"wave start captures the paid build without charging for a preview")
	for step in range(130):
		gs._sim_ms += 101.
		lab.sample(gs)
	_check(lab.frames.size() == Lab.LIMIT, "replay storage is bounded")
	gs.leaks.append({"ms":gs.sim_now(),"kind":"Restorer","hp":18,"shield":0,"veiled":false,"supported":false})
	lab.finish(gs)
	await _unmount(game)
	var old_stats := Progression.pending_end_stats
	Progression.pending_end_stats = {"won":false,"lab":"Daily","map_id":daily.map,"goal":daily.wave}
	var result := await _mount("res://scenes/EndScreen.tscn")
	await _click_control(result._lab_btn)
	_check(result._review != null, "breach opens the replay")
	if result._review != null:
		var review: Control = result._review
		_check(review.caption.text.contains("escaped"),"replay identifies a leaking enemy")
		await _click_control(review.mode)
		_check(review.detecting,"replay toggles detection coverage")
		await _click_control(review.play)
		_check(review.playing and review.seek.value < review.seek.max_value, "half speed replay starts")
		review.set_meta("leaving",true)
		result._dismiss_review()
		_check(result._review == review and not review.is_queued_for_deletion(),"Back cannot cancel a queued Practice transition")
		review.remove_meta("leaving")
		await _click_control(review.exit_btn)
		_check(result._review == null and result._panel.visible,"closing replay returns to the same result")
	await _unmount(result)
	Progression.pending_end_stats = old_stats
	var cfg := Progression.exercise_config(["mod_hardened"])
	cfg.mode = "expert"
	cfg.rng_seed = 37503927
	cfg.run_id = "local-only"
	var setup := GameState.new(preload("res://data/maps.gd").MAPS[2].path,cfg,2)
	setup.gold = 1000
	setup._apply_wave_shop_card("targeting_matrix",0)
	setup.apply_action({"type":"place_tower","tower_type":"sniper","pos":Vector2(406,267)},0)
	setup.apply_action({"type":"upgrade_path","path":"Top","tower_id":0},0)
	var record := Snapshot.encode(setup)
	var text := Code.export_code(record)
	_check(text.begins_with("MN1.") and not text.contains("local-only"),"challenge contains no private run identifier")
	var imported := Code.parse(text, Progression)
	_check(lab.queue(imported,"Challenge"),"challenge round trip accepts a one-branch build")
	var trial := lab.take()
	if trial:
		_check(trial.gold==setup.gold and trial.wave==setup.wave and trial.schedule()==setup.schedule() and trial.rng.state==setup.rng.state,"shared economy, formations and random state")
		_check(trial.towers.size()==1 and trial.towers[0].tracker.path_levels.Top==1 and trial.towers[0].effective_range()==setup.towers[0].effective_range() and trial._enemy_hp_mult==1.4,"shared tower stats, patches and Hardened")
		var cycle := {"type":"cycle_target_mode","tower_id":0}
		_check(not trial.apply_action({"type":"sell_tower","tower_id":88},0).success and trial.changes_left==3,"rejected moves are free")
		for i in 3:
			_check(trial.apply_action(cycle,0).success, "challenge move %d" % (i+1))
		_check(not trial.apply_action(cycle,0).success and trial.changes_left==0,"fourth change is blocked")
		trial.dispose()
	_check(Code.parse(text+"!",Progression).is_empty() and Code.parse("old",Progression).is_empty(),"damaged and incompatible codes rejected")
	var fields = JSON.parse_string(text.substr(17))
	if fields is Array:
		for bad in [[0,-1], [1,99], [5,1], [7,0], [12,"1e6"], [14,["mod_hardened","mod_blitz"]],
				[14,["mod_hardened","mod_hardened"]], [15,["unknown"]], [18,[]]]:
			var changed: Array = fields.duplicate(true)
			changed[bad[0]] = bad[1]
			_check(Code.parse(_pack_challenge(changed),Progression).is_empty(),"reject invalid challenge field %d with valid checksum" % bad[0])
		for bad in [[0,"unavailable"], [1,-10], [3,9], [6,[]], [10,"Top"]]:
			var changed: Array = fields.duplicate(true)
			changed[19][0][bad[0]] = bad[1]
			_check(Code.parse(_pack_challenge(changed),Progression).is_empty(),"reject invalid shared tower field %d with valid checksum" % bad[0])
	_check(lab.queue(record,"Practice"),"restore a lost wave without altering campaign")
	var practice := lab.take()
	if practice:
		_check(practice.exercise=="Practice" and practice.changes_left==-1 and practice.run_seed==setup.run_seed,"practice restores the seed without a move limit")
		practice.dispose()
	setup.dispose()
	_check(Progression.get_profile() == before, "practice leaves every profile field intact")
	lab.reset()

func _pack_challenge(fields: Array) -> String:
	var body := JSON.stringify(fields)
	return "MN1." + body.sha256_text().left(12) + "." + body

func _test_city() -> void:
	var city := await _mount("res://scenes/Operations.tscn")
	await _click_control(city.tabs.get_child(2))
	_check(city.sections[1].visible and not city.sections[0].visible, "city grid opens personal records")
	await _click_control(city.tabs.get_child(1))
	var expected_districts: int = preload("res://data/maps.gd").MAPS.size()
	_check(city.sections[0].get_child(1).routes.size() == expected_districts, "all %d districts open campaign routes" % expected_districts)
	await _unmount(city)
	Progression.focus_sector = 3
	var maps := await _mount("res://scenes/MapSelectScreen.tscn")
	var plaza: Button = maps._play_btns[maps.ORDER.find(3)]
	_check(plaza.has_focus() and maps._scroll.get_global_rect().has_point(plaza.get_global_rect().get_center()),
		"city district remains selected and visible after first layout")
	await _unmount(maps)
	var menu := await _mount("res://scenes/MenuScreen.tscn")
	await _click_control(menu._archive)
	_check(menu._library != null and menu._summary.text.contains("/ 30"), "archive shows discovery progress")
	await _click_control(menu._codex_btn)
	var codex = menu._codex
	var names := {}
	for kind in Guide.Types.TOWER_TYPES_LIST:
		var specimen := Tower.new(Vector2.ZERO,kind,0)
		for path in Guide.PATHS:
			var detail := Guide.detail(specimen,path)
			for level in range(1,6):
				var caption := Guide.title(specimen,path,level)
				if detail.contains(caption):
					names["%s:%s:%d" % [kind, path, level]] = true
	var expected_tiers := Guide.Types.TOWER_TYPES_LIST.size() * Guide.PATHS.size() * 5
	_check(names.size() == expected_tiers, "all %d named tiers appear in the guide" % expected_tiers)
	_check(codex.visible and not menu._library.visible, "Codex opens from Intel")
	await _click_control(codex.cards.Top[1])
	codex._add("Middle")
	_check(codex.sample.spent_gold == 240 and codex.cards.Bottom[1].disabled, "sandbox locks the third path and totals both purchases")
	codex._undo()
	_check(codex.sample.spent_gold == 160 and not codex.cards.Bottom[1].disabled, "sandbox undo releases the path")
	await _click_control(codex.back)
	await _click_control(menu._close)
	_check(menu._operations.is_visible_in_tree(), "archive restores city navigation")
	await _unmount(menu)
	Progression.set_setting("placement_mode","drop")
	Progression.load_profile()
	_check(Progression.get_settings().placement_mode == "drop", "tap placement survives a settings reload")
	Progression.reset_settings()

# ---------------------------------------------------------------------------
# Gameplay HUD: shop -> placement -> select -> upgrade -> speed -> pause ->
# sell confirmation -> wave shop -> modal input priority.
# ---------------------------------------------------------------------------

func _test_game_screen_clicks() -> void:
	print("--- GAMEPLAY HUD CLICKS ---")
	Progression.pending_map_id = 0
	var game: Node = await _mount("res://scenes/GameScreen.tscn")
	await get_tree().process_frame
	var gs: GameState = game.game_state
	gs.gold = 0
	await _click_control(game._shop_btns["archer"])
	_check(not game.view_state.placement_active
			and game.view_state.get_toast(Time.get_ticks_msec()).contains("Need"),
		"clicking an unaffordable shop card explains the shortfall")
	gs.gold = 1000

	# Shop click enters placement.
	await _click_control(game._shop_btns["archer"])
	_check(game.view_state.placement_active and game.view_state.placement_tower_type == "archer",
		"clicking a shop card enters placement for that tower")

	# A second click on the same card cancels, and a third re-enters.
	await _click_control(game._shop_btns["archer"])
	_check(not game.view_state.placement_active,
		"clicking the active shop card again cancels placement")
	await _click_control(game._shop_btns["archer"])
	_check(game.view_state.placement_active,
		"clicking the shop card after cancelling re-enters placement")

	# World click places at the clicked location.
	var world_pos := Vector2(300, 240)
	await _click_at(game._world_to_screen(world_pos))
	_check(gs.towers.size() == 1, "clicking the map places the selected tower (got %d)" % gs.towers.size())
	if gs.towers.size() != 1:
		await _unmount(game)
		return
	var tower: Tower = gs.towers[0]
	_check(tower.pos.distance_to(world_pos) < 40.0,
		"tower lands near the clicked map position (%.1f px)" % tower.pos.distance_to(world_pos))

	_check(game.view_state.waiting_for_move and not game._placement_hint_text().contains("INVALID"),
		"successful repeat placement leaves a neutral cursor")
	game.view_state.placement_ghost_pos += Vector2(20, 10)
	_check(not game.view_state.waiting_for_move, "moving resumes placement validation")

	# Click the tower and upgrade it through the panel button.
	await _click_control(game._shop_btns["archer"])   # placement on; click tower cancels into selection
	await _click_at(game._world_to_screen(tower.pos))
	_check(game.view_state.selected_tower_id == tower.id, "clicking a placed tower selects it")
	await get_tree().process_frame
	game._update_hud(Time.get_ticks_msec())
	await get_tree().process_frame
	_check(game.renderer.arcana, "the complete Blender roster loads in the real scene")
	var panel: Control = game._tower_panel
	var start: Vector2 = game._tower_name_label.get_global_rect().get_center()
	var initial := panel.position
	var shift := Vector2(44 if panel.position.x < 100 else -44,0)
	var touch := InputEventScreenTouch.new()
	touch.position = start
	touch.pressed = true
	get_viewport().push_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.relative = shift
	drag.position = start + shift
	get_viewport().push_input(drag)
	var release := InputEventScreenTouch.new()
	release.position = drag.position
	get_viewport().push_input(release)
	await get_tree().process_frame
	_check(panel.position.distance_to(initial) > 20 and not game._sheet_drag and gs.towers.size()==1,
		"dragging the upgrade title moves the sheet and releases the battlefield")
	await _click_control(game._close_panel_btn)
	await _click_control(game._shop_btns["archer"])
	await _click_at(game._world_to_screen(tower.pos + Vector2(0,-40)))
	_check(game.view_state.selected_tower_id == tower.id, "the visible weapon selects its tower above the base")
	await get_tree().process_frame
	var level_before: int = tower.level
	await _click_control(game._base_upg_btn)
	_check(tower.level > level_before, "clicking the upgrade button raises the tower level")
	var path_texts: Array = game._path_upg_btns.map(func(b): return (b as Button).text)
	_check(path_texts[0].contains("Grid-Toxin") and path_texts[0].contains("8%") and path_texts[1].contains("Bolts") and path_texts[2].contains("Detect"),
		"path cards show branch names, numerical effects and detection")
	_check(game._tower_stats_label.text.contains("DMG") and not game._tower_stats_label.text.contains("⚔"),
		"tower stats use readable labels instead of missing emoji glyphs")

	await _click_control(game._info_btn)
	_check(game._details.is_open() and gs.paused and not game._pause_modal.visible,
		"the details overlay owns the pause")
	for branch in Guide.PATHS:
		var expand = game._details._purchases[branch].get_parent().get_child(0)
		_check(expand is Button, "tier inspection is the first action in the row")
		if expand is Button:
			await _click_control(expand)
			_check(game._details._tier_text.text.contains("5 · " + Guide.title(tower,branch,5)), "tier list includes the named fifth tier")
	await _click_control(game._details.close_btn)
	_check(not game._details.is_open() and not gs.paused, "closing defender info restores the run")

	# A real tap can span HUD refreshes between press and release.
	await _click_control(game._info_btn)
	var credits_before: int = gs.gold
	var price := tower.path_upgrade_cost("Top")
	await _click_control(game._details._purchases["Top"], true)
	_check(not game._details.is_open() and tower.tracker.path_levels.Top == 1
		and gs.gold == credits_before - price, "held path purchase closes and charges exactly once")
	if game._details.is_open():
		await _click_control(game._details.close_btn)

	# Speed and pause/resume.
	await _click_control(game._speed_btns[1])
	_check(gs.speed_multiplier == 2.0, "clicking x2 sets run speed to 2x")
	await _click_control(game._pause_btn)
	_check(gs.paused, "clicking pause pauses the simulation")
	var pause_scroll: ScrollContainer = game._pause_body.get_parent()
	pause_scroll.ensure_control_visible(game._auto_patch_btn)
	await get_tree().process_frame
	await _click_control(game._auto_patch_btn)
	_check(Progression.get_settings().smart_auto_patch and gs.paused, "toggle automatic Patches without leaving Pause")
	await _click_control(game._auto_patch_btn)
	_check(not Progression.get_settings().smart_auto_patch, "switch back to manual Patches")
	pause_scroll.ensure_control_visible(game._resume_btn)
	await get_tree().process_frame
	var frozen := gs.sim_now()
	await _click_control(game._scan_btn)
	_check(game._tactical != null and not game.hud_layer.visible, "tactics replaces the HUD")
	if game._tactical != null:
		var schematic: Control = game._tactical.get_child(0)
		await _click_control(schematic.mode)
		await _click_control(schematic.controls.get_child(2))
		_check(schematic.layer == 1 and schematic.selected == tower, "inspect a defender in detection mode")
		var reach := roundi(tower.effective_range())
		_check(schematic.summary.text.contains("%d range" % reach) and game._tower_stats_label.text.ends_with("RANGE %d" % reach),
			"the HUD and Tactical View report range in the same units")
		for layer in range(2,7):
			await _click_control(schematic.mode)
			_check(schematic.layer == layer and not schematic.summary.text.is_empty(), "Tactical layer %d has a legend" % layer)
		await _click_control(schematic.back)
		_check(gs.paused and game.hud_layer.visible and gs.sim_now() == frozen, "tactics returns to true pause")
		await _click_control(game._scan_btn)
		game.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await get_tree().process_frame
		_check(game._tactical == null and gs.paused and game.hud_layer.visible and gs.sim_now() == frozen,
			"system Back exits Tactical View without resuming combat")

	await _click_control(game._resume_btn)
	_check(not gs.paused, "clicking Resume resumes the simulation")

	# Sell confirmation: first click arms, second sells.
	var towers_before: int = gs.towers.size()
	await _click_control(game._sell_btn)
	_check(gs.towers.size() == towers_before and game.view_state.confirm_sell,
		"first Sell click arms confirmation without selling")
	await _click_control(game._sell_btn)
	_check(gs.towers.size() == towers_before - 1, "second Sell click sells the tower")

	# Wave button starts the wave.
	gs.wave_ready = true
	game._update_hud(Time.get_ticks_msec())
	await get_tree().process_frame
	await _click_control(game._wave_btn)
	_check(not gs.wave_ready, "clicking Start Wave begins the wave")

	game._update_hud(Time.get_ticks_msec())
	_check(game._prev_wave == gs.wave, "the inbound cue belongs to the active wave")
	var fill: StyleBox = game._integrity_bar.get_theme_stylebox("fill")
	game._update_hud(Time.get_ticks_msec())
	_check(game._integrity_bar.get_theme_stylebox("fill") == fill, "unchanged Integrity reuses the existing fill")

	# Wave shop: click the real Choose button.
	gs.wave_shop_pending = true
	gs.wave_ready = false
	game._update_hud(Time.get_ticks_msec())
	await get_tree().process_frame
	_check(game._wave_shop_modal.visible, "wave-shop modal opens from the simulation gate")
	_check(not game._wave_banner.visible, "the incoming wave banner stays out of the Patch menu")
	if game._wave_shop_modal.visible:
		game._wave_shop._card_btns[0].grab_focus()
		await _click_control(game._wave_shop._card_btns[0])
		_check(not gs.wave_shop_pending, "clicking Choose accepts the offered wave-shop card")

	# An unresolved milestone is consumed once, without showing the modal.
	Progression.set_setting("smart_auto_patch", true)
	gs.enemies.clear()
	gs.wave = 6
	gs.stat_waves_survived = 5
	gs.lives = 1
	gs.gold = 0
	gs.wave_shop_pending = true
	gs.wave_ready = false
	gs._wave_shop_offers = [{"id":"war_chest","label":"War Chest"},{"id":"emergency_protocol","label":"Emergency Protocol"}]
	await get_tree().process_frame
	await get_tree().process_frame
	_check(gs.wave_ready and not game._wave_shop_modal.visible and gs.lives == 3 and gs.gold == 0,
		"Auto Patch prioritizes emergency repair exactly once without starting combat")
	_check(game.view_state.get_toast(Time.get_ticks_msec()).contains("Low Integrity"), "automatic choice explains its reason")
	var saved := preload("res://simulation/core/RunSnapshot.gd").decode(Progression.checkpoint())
	_check(saved != null and saved.wave_ready and not saved.wave_shop_pending and saved.lives == 3, "automatic choice saved after the milestone")
	if saved != null:
		saved.dispose()
	Progression.set_setting("smart_auto_patch", false)
	# Modal priority: a click on the HUD behind the modal must do nothing.
	gs.wave_shop_pending = true
	gs.wave_ready = false
	game._update_hud(Time.get_ticks_msec())
	await get_tree().process_frame
	var speed_before: float = gs.speed_multiplier
	var gold_before: int = gs.gold
	await _click_control(game._speed_btns[0])
	_check(gs.speed_multiplier == speed_before,
		"a modal backdrop blocks HUD clicks behind the wave-shop dialog")
	_check(gs.gold == gold_before and game._wave_shop_modal.visible,
		"a blocked HUD click does not trigger a secondary action")

	await _unmount(game)

# ---------------------------------------------------------------------------
# Settings toggle and Cyber-Deck buy through real button clicks.
# ---------------------------------------------------------------------------

func _test_settings_and_deck_clicks() -> void:
	print("--- SETTINGS / CYBER-DECK CLICKS ---")
	Progression.reset_settings()
	var settings: Node = await _mount("res://scenes/SettingsScreen.tscn")
	_check(not Progression.get_settings().smart_auto_patch, "manual Patch selection is the default")
	var auto: Button = settings._buttons.smart_auto_patch
	settings._scroll.ensure_control_visible(auto)
	await get_tree().process_frame
	await _click_control(auto)
	Progression.load_profile()
	_check(Progression.get_settings().smart_auto_patch, "Smart Auto Patch persists after reload")
	settings._scroll.scroll_vertical = 0
	await get_tree().process_frame
	var before: bool = Progression.get_settings().get("fast_promotion_enabled", false)
	var toggle: Button = null
	for row in settings._rows_box.get_children():
		if not row is HBoxContainer:
			continue
		var row_text := ""
		for node in row.get_children():
			for lbl in _find_labels(node, []):
				row_text += lbl.text + "\n"
		if row_text.contains("Fast Promotion"):
			for child in row.get_children():
				if child is Button:
					toggle = child
					break
		if toggle != null:
			break
	_check(toggle != null, "settings exposes a clickable toggle")
	if toggle != null:
		await _click_control(toggle)
		var after: bool = Progression.get_settings().get("fast_promotion_enabled", false)
		_check(after != before, "clicking a settings toggle flips the persisted setting")
		_check(is_instance_valid(toggle) and toggle == settings._buttons.fast_promotion_enabled,
			"changing a setting keeps the same control mounted")
		await _click_control(settings._tab_buttons["Controls"])
		var sensitivity: Button = settings._buttons.cursor_sensitivity
		settings._scroll.ensure_control_visible(sensitivity)
		await get_tree().process_frame
		var offset: int = settings._scroll.scroll_vertical
		await _click_control(sensitivity)
		_check(Progression.get_settings().cursor_sensitivity == 1.6 and settings._scroll.scroll_vertical == offset,
			"changing cursor speed preserves scroll position")
		settings._scroll.ensure_control_visible(settings._reset)
		await get_tree().process_frame
		await _click_control(settings._reset)
		_check(Progression.get_settings().cursor_sensitivity == 1.6, "first reset click leaves preferences unchanged")
		await _click_control(settings._reset)
		_check(Progression.get_settings().cursor_sensitivity == 1., "second reset click restores default cursor speed")
	await _unmount(settings)

	# Seed Shards so the first shop purchase is affordable.
	Progression.get_profile()["banked_rp"] = 500
	Progression.get_profile()["unlocked"] = []
	Progression.get_profile()["unlocked_variants"] = ["archer_veteran"]
	Progression.get_profile().active_variants.archer = ""
	Progression.save_profile()
	Progression.load_profile()
	var deck: Node = await _mount("res://scenes/CyberDeckScreen.tscn")
	await get_tree().process_frame
	var buy: Button = null
	for btn in _find_buttons(deck, []):
		if btn.text == "Buy":
			buy = btn
			break
	_check(buy != null, "Cyber-Deck exposes a clickable Buy button")
	if buy != null:
		deck._scroll.ensure_control_visible(buy)
		await get_tree().process_frame
		var rp_before: int = Progression.get_banked_rp()
		await _click_control(buy)
		_check(Progression.get_banked_rp() < rp_before,
			"clicking Buy spends Shards (%d -> %d)" % [rp_before, Progression.get_banked_rp()])
		_check(Progression.get_profile().get("unlocked", []).size() > 0,
			"clicking Buy unlocks the first starting-tower upgrade")
		_check(is_instance_valid(buy) and buy.text == "Equip", "the same button offers Equip after buying")
		await _click_control(buy)
		_check(Progression.get_run_config().starting_tower_type == "archer", "equipped starter reaches run config")
		_check(deck._cards.start_choice.action.disabled, "unimplemented choice cannot spend Shards")
	await _click_control(deck._tab_btns["perks"])
	await get_tree().process_frame
	deck._scroll.ensure_control_visible(deck._bonus)
	await get_tree().process_frame
	var bonus_before: bool = Progression.get_settings().gold_efficiency_enabled
	await _click_control(deck._bonus)
	_check(Progression.get_settings().gold_efficiency_enabled != bonus_before, "Cyber-Deck toggles the spending bonus")
	await _click_control(deck._bonus)
	_check(Progression.get_settings().gold_efficiency_enabled == bonus_before, "spending bonus can be restored")
	_check(deck._cards.unlock_geomancer.action.disabled, "play-earned Geomancer cannot charge Shards")
	await _click_control(deck._tab_btns["variants"])
	var equip: Button = deck._cards.archer_veteran.action
	await _click_control(equip)
	_check(Progression.get_variant_for_type("archer").get("variant_key","") == "archer_veteran" and equip.text == "Unequip",
		"earned variant equips and updates its own control")
	await _click_control(deck._tab_btns["shop"])
	var card: Label = deck._cards.start_archer.stats
	_check(card.text == deck._cards.archer_veteran.stats.text, "starter preview follows newly equipped variant")
	var equipped_text := card.text
	await _click_control(deck._tab_btns["variants"])
	await _click_control(equip)
	_check(Progression.get_variant_for_type("archer").is_empty(), "variant unequips")
	deck._scroll.scroll_vertical = 174
	await get_tree().process_frame
	await _click_control(deck._tab_btns["shop"])
	_check(card.text != equipped_text, "starter preview resets when variant is removed")
	await _click_control(deck._tab_btns["variants"])
	_check(deck._scroll.scroll_vertical == 174, "each Cyber-Deck tab remembers where you were")
	await _unmount(deck)

func _find_labels(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is Label:
			out.append(child)
		_find_labels(child, out)
	return out

func _find_buttons(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is Button:
			out.append(child)
		_find_buttons(child, out)
	return out

# ---------------------------------------------------------------------------
# Map modifier chips are real toggle controls, not decoration.
# ---------------------------------------------------------------------------

func _test_modifier_clicks() -> void:
	print("--- MAP MODIFIER CLICKS ---")
	var profile: Dictionary = Progression.get_profile()
	for mod_id in ["mod_iron_economy", "mod_glass_cannon"]:
		if not mod_id in profile["unlocked"]:
			profile["unlocked"].append(mod_id)
	Progression.save_profile()
	Progression.load_profile()
	Progression.set_active_modifier("")
	var maps: Node = await _mount("res://scenes/MapSelectScreen.tscn")
	await get_tree().process_frame
	await _click_control(maps._play_btns[0])
	var detail = maps._detail
	_check(is_instance_valid(detail) and detail._mod_btns.has("mod_iron_economy"), "briefing offers owned modifiers")
	await _click_control(detail._customize)
	var modifier: Button = detail._mod_btns["mod_iron_economy"]
	detail._right_scroll.ensure_control_visible(modifier)
	await get_tree().process_frame
	await _click_control(modifier)
	_check(Progression.get_active_modifier() == "mod_iron_economy", "clicking a modifier chip activates it")
	await _click_control(detail._back_btn)
	await _click_control(maps._filter_toggle)
	var last_filter: Button = maps._filter_btns.uncompleted
	_check(last_filter.get_node(last_filter.focus_next) == maps._filter_btns.all, "filter Tab wraps without entering the gallery")
	await _click_control(maps._filter_btns.all)
	_check(not maps._filter_popup.visible and maps._active_filter == "all", "filter collapses after selection")
	Progression.set_setting("reduce_motion",true)
	var first: Button = maps._play_btns[0]
	var plaza: Button = maps._play_btns[3]
	first.grab_focus()
	var wheel := InputEventMouseButton.new()
	wheel.position = maps._scroll.get_global_rect().get_center()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	get_viewport().push_input(wheel)
	await get_tree().process_frame
	_check(maps._scroll.scroll_horizontal > 0 and not first.has_focus(),
		"wheel navigation moves keyboard focus away from hidden Play buttons")
	plaza.grab_focus()
	await get_tree().process_frame
	_check(maps._scroll.get_global_rect().encloses(plaza.get_global_rect()),"keyboard focus reveals the full Plaza action")
	_check(maps._cards[0].mouse_filter == Control.MOUSE_FILTER_PASS, "card passes touch drag to gallery")
	maps._scroll.scroll_horizontal = int(maps._step * 0.12)
	maps._snap()
	_check(maps._destination == 0, "small drags stay on this page")
	maps._scroll.scroll_horizontal = int(maps._step * 0.33)
	maps._snap()
	_check(maps._destination == 6, "one card swipe advances a page")
	maps._scroll.scroll_horizontal = int(maps._step * 0.67)
	maps._snap()
	_check(maps._destination == 0, "one card swipe returns a page")
	maps._seek(0, false)
	maps._cards[0].fav_btn.grab_focus()
	maps._step_by(1)
	await get_tree().process_frame
	_check(maps._cards[6].fav_btn.has_focus(), "paging keeps favorite focus on the visible page")
	_check(maps._scroll.scroll_horizontal == maps._step, "Next opens districts 7 to 12")
	await _click_control(maps._previous)
	_check(maps._scroll.scroll_horizontal == 0, "Previous browses back without launching a map")
	Progression.set_setting("reduce_motion",false)
	await _unmount(maps)
	Progression.set_active_modifier("")

func _verify_real_save_untouched() -> void:
	var now := PackedByteArray()
	var exists_now: bool = FileAccess.file_exists(REAL_SAVE_PATH)
	if exists_now:
		now = FileAccess.get_file_as_bytes(REAL_SAVE_PATH)
	_check(exists_now == _real_existed, "real profile existence unchanged by interaction test")
	_check(now == _real_before, "real profile byte-identical after interaction test")
	for path in [SANDBOX_PATH, SANDBOX_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
