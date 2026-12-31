class_name OnboardingOverlay
extends RefCounted
## Compact, non-blocking interactive tutorial overlay backed by OnboardingTracker.
## Advances only on real production gameplay events and awards a one-time Shards
## bonus on completion (persisted in Progression to prevent duplicates).

const Tracker := preload("res://ui/controllers/OnboardingTracker.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")

var tracker := Tracker.new()
var panel := PanelContainer.new()
var title_lbl := UI.label("", 15, UI.SUN, true, true)
var prompt_lbl := UI.label("", 15, UI.ICE, false, true)
var skip_btn: Button
var _observed := {}
var _last_tip := ""
var _on_complete: Callable = Callable()

func _init(hud_layer: CanvasLayer, on_complete: Callable = Callable()) -> void:
	_on_complete = on_complete
	panel.visible = false
	panel.z_index = 56
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.plate(Color("0d1c2ee8"), UI.SUN, 1, 6, 8))
	hud_layer.add_child(panel)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title_lbl)
	col.add_child(prompt_lbl)

	skip_btn = UI.button("Skip", _on_skip, "quiet", 15)
	skip_btn.custom_minimum_size = Vector2(72, 48)
	skip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(skip_btn)

func maybe_start(_is_story: bool, is_exercise: bool) -> void:
	_observed.clear()
	_last_tip = ""
	tracker = Tracker.new()
	panel.visible = false
	if is_exercise:
		return
	var enabled := bool(Progression.get_settings().get("show_upgrade_tutorial", true))
	var already_done := Progression.is_tutorial_completed()
	if enabled and not already_done:
		tracker.reward_claimed = Progression.is_tutorial_reward_claimed()
		tracker.start(false)
		_refresh()

func replay() -> void:
	tracker.reward_claimed = Progression.is_tutorial_reward_claimed()
	_observed.clear()
	_last_tip = ""
	tracker.start(true)
	_refresh()

func notify(event_id: String) -> void:
	if not tracker.active:
		return
	# A good opening is valid in any order. Keep real actions, never an early Claim.
	if event_id == "claim_reward" and tracker.current_step().id != event_id:
		return
	var bonus := 0
	if event_id == "claim_reward" and not tracker.reward_claimed:
		var res := Progression.mark_tutorial_completed(15)
		if not res.ok:
			_last_tip = "Save failed. Tap Claim to retry."
			prompt_lbl.text = _last_tip
			return
		bonus = int(res.bonus_shards)
	_observed[event_id] = true
	var changed := false
	while tracker.active and _observed.has(tracker.current_step().id):
		changed = tracker.advance_for_event(tracker.current_step().id)
	if not changed:
		return
	if tracker.completed:
		tracker.mark_reward_claimed()
		panel.visible = false
		if _on_complete.is_valid():
			_on_complete.call(bonus)
	else:
		_refresh()

func observe(gs: GameState) -> void:
	if not tracker.active:
		return
	# An inspection is optional once combat has started. Resume from the
	# evidence in a checkpoint instead of asking for wave one again.
	var launched := gs.stat_waves_survived > 0 or (not gs.wave_ready and not gs.wave_shop_pending)
	if gs.stat_towers_placed > 0 or not gs.towers.is_empty():
		if not _observed.has("place_defender"):
			notify("place_defender")
		if launched and not _observed.has("check_coverage"):
			notify("check_coverage")
	if launched and not _observed.has("start_wave"):
		notify("start_wave")
	if (gs.enemies_spawned > 0 or gs.stat_waves_survived > 0) and not _observed.has("observe_combat"):
		notify("observe_combat")
	if gs.stat_kill_gold > 0 and not _observed.has("learn_resources"):
		notify("learn_resources")
	if gs.stat_waves_survived >= 2 or (gs.wave == 2 and gs.enemies_spawned >= 2):
		if not _observed.has("spot_cluster"):
			notify("spot_cluster")
	if gs.wave_ready and (not _observed.has("purchase_upgrade") or not _observed.has("area_damage")) and gs.towers.size() != _observed.get("tower_count", -1):
		_observed["tower_count"] = gs.towers.size()
		for tower in gs.towers:
			if tower.level > 1 or tower.tracker.path_levels.values().max() > 0:
				notify("purchase_upgrade")
			if tower.ttype in ["cannon", "mage", "firewall", "entropy"]:
				notify("area_damage")
	# Never declare victory on entering the boss wave. Its clear is the
	# objective, even for a player who used a different build successfully.
	if gs.stat_waves_survived >= 5 and not _observed.has("boss_encounter"):
		# The learner may have used single-target defenses. Skip optional
		# lessons without claiming they bought a tower or an upgrade.
		tracker.finish_opening()
		_observed["boss_encounter"] = true
		_refresh()
	var step := tracker.current_step()
	if step.is_empty():
		return
	var tip := str(step.prompt)
	if step.id == "claim_reward":
		if tracker.reward_claimed:
			prompt_lbl.text = "Perimeter secure. You already earned the reward."
		return
	if gs.wave == 5:
		tip = "Gatekeeper blocks 3 hits. Use rapid fire."
	elif gs.wave == 4:
		tip = "Ironclads have armor. Try a piercing upgrade."
	elif gs.wave == 3:
		tip = "Dashlings rush the exit. Cover the last bend." if "frost" in gs._disabled_towers else "Dashlings rush the exit. Slow them with Cryo."
	elif gs.wave == 2 and gs.mana_network_enabled and gs.network_links.is_empty():
		tip = "Try Flux beside Nova for Arc Residue." if "archer" in gs._disabled_towers else "Try Tesla beside Plasma for Overcharge."
	elif gs.wave == 2 and not gs.network_links.is_empty():
		tip = "Link active  /  " + str(gs.network_links[0].name)
	elif step.id == "place_defender" and "archer" in gs._disabled_towers:
		tip = "Try Tesla Spire on the inside of a bend."
	elif step.id == "boss_encounter":
		tip = "Guard both bends. Gatekeeper arrives on 5."
	elif gs.wave == 1 and not gs.wave_ready and gs.stat_kill_gold > 0:
		tip = "Kills pay Credits. Escapes cost Integrity."
	if tip != _last_tip:
		_last_tip = tip
		var headline := str(step.title)
		if gs.wave in [2,3,4,5] and step.id != "claim_reward":
			headline = ["Link test" if gs.mana_network_enabled else "Fragments", "Dashlings", "Ironclads", "Gatekeeper"][gs.wave-2]
		title_lbl.text = "SENTINEL-07   /   " + headline
		prompt_lbl.text = tip

func _refresh() -> void:
	_last_tip = ""
	var step := tracker.current_step()
	if step.is_empty():
		panel.visible = false
		return
	panel.visible = true
	var step_id := str(step.get("id", ""))
	title_lbl.text = "GUIDE %d/%d · %s" % [tracker.step_index + 1, Tracker.STEPS.size(), str(step.title)]
	prompt_lbl.text = str(step.prompt)
	if step_id == "claim_reward":
		skip_btn.text = "Claim" if not tracker.reward_claimed else "Done"
		skip_btn.custom_minimum_size = Vector2(80, 48)
	else:
		skip_btn.text = "Skip"
		skip_btn.custom_minimum_size = Vector2(72, 48)

func _on_skip() -> void:
	var step := tracker.current_step()
	if str(step.get("id", "")) == "claim_reward":
		notify("claim_reward")
		return
	tracker.skip()
	panel.visible = false

func layout(viewport: Vector2, top_bar_end_y: float) -> void:
	var tiny := viewport.y < 400.
	var w := minf(440.0, viewport.x - 16.0)
	var h := 48.0 if tiny else 60.0
	title_lbl.add_theme_font_size_override("font_size", 12 if tiny else 15)
	prompt_lbl.add_theme_font_size_override("font_size", 12 if tiny else 15)
	panel.add_theme_stylebox_override("panel", UI.plate(Color("0d1c2ee8"), UI.SUN, 1, 6, 2 if tiny else 6))
	Layout.apply_rect(panel, Rect2(Vector2(8.0, top_bar_end_y + 4.0), Vector2(w, h)))
