extends Node

# Interaction test: pushes real mouse events at real control rects and verifies
# the resulting state. This is the layer headless geometry tests cannot cover:
# a control that is on-screen and correctly sized but does not receive clicks.
#
# Run: godot --headless --path . res://tests/ui/InteractionTest.tscn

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
	await _run()
	_verify_real_save_untouched()
	print("--- RESULTS ---")
	print("PASS: %d" % _pass)
	print("FAIL: %d" % _fail)
	get_tree().quit(1 if _fail > 0 else 0)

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

	# Click the tower and upgrade it through the panel button.
	await _click_control(game._shop_btns["archer"])   # placement on; click tower cancels into selection
	await _click_at(game._world_to_screen(tower.pos))
	_check(game.view_state.selected_tower_id == tower.id, "clicking a placed tower selects it")
	await get_tree().process_frame
	game._update_hud(Time.get_ticks_msec())
	await get_tree().process_frame
	_check(game.renderer.arcana, "the complete Blender roster loads in the real scene")
	await _click_control(game._close_panel_btn)
	await _click_control(game._shop_btns["archer"])
	await _click_at(game._world_to_screen(tower.pos + Vector2(0,-40)))
	_check(game.view_state.selected_tower_id == tower.id, "the visible weapon selects its tower above the base")
	await get_tree().process_frame
	var level_before: int = tower.level
	await _click_control(game._base_upg_btn)
	_check(tower.level > level_before, "clicking the upgrade button raises the tower level")
	var path_texts: Array = game._path_upg_btns.map(func(b): return (b as Button).text)
	_check(path_texts.any(func(t): return str(t).contains("Top +")),
		"path upgrade buttons show the full branch choice, not a 7-char truncation")
	_check(game._tower_stats_label.text.contains("DMG") and not game._tower_stats_label.text.contains("⚔"),
		"tower stats use readable labels instead of missing emoji glyphs")

	await _click_control(game._info_btn)
	_check(game._details.is_open() and gs.paused and not game._pause_modal.visible,
		"the details overlay owns the pause")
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
	_check(deck._cards.unlock_geomancer.action.disabled, "play-earned Geomancer cannot charge Shards")
	await _click_control(deck._tab_btns["variants"])
	var equip: Button = deck._cards.archer_veteran.action
	await _click_control(equip)
	_check(Progression.get_variant_for_type("archer").get("variant_key","") == "archer_veteran" and equip.text == "Unequip",
		"earned variant equips and updates its own control")
	await _click_control(equip)
	_check(Progression.get_variant_for_type("archer").is_empty(), "variant unequips")
	deck._scroll.scroll_vertical = 174
	await get_tree().process_frame
	await _click_control(deck._tab_btns["shop"])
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
	_check(maps._mod_btns.has("mod_iron_economy"), "map select renders owned modifier chips")
	if maps._mod_btns.has("mod_iron_economy"):
		await _click_control(maps._mod_btns["mod_iron_economy"])
		_check(Progression.get_active_modifier() == "mod_iron_economy",
			"clicking a modifier chip activates it")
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
	await _click_control(maps._previous)
	_check(maps._scroll.scroll_horizontal < maps._step * (4-maps._columns), "Previous browses back without launching a map")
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
