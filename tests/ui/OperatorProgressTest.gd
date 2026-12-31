extends Node
## Run with MANANET_PROFILE_PATH set to an isolated test profile.

const Story := preload("res://simulation/core/StoryCampaign.gd")
const Weekly := preload("res://simulation/core/WeeklyOperations.gd")
const Code := preload("res://simulation/core/ChallengeCode.gd")
const Explorer := preload("res://ui/MapExplorerData.gd")
const Mastery := preload("res://ui/DefenderProgress.gd")
const Types := preload("res://data/tower_types.gd")

var passed := 0
var failed := 0

func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + label)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var path := OS.get_temp_dir().path_join("mananet-operator-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	Progression.initialize(path)
	_goals()
	_schedule()
	var window := get_tree().root
	window.content_scale_size = Vector2i(568, 320)
	window.size = Vector2i(568, 320)
	await _settle()
	await _story()
	await _deck()
	await _operations()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	print("OperatorProgressTest passed=%d failed=%d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func _goals() -> void:
	var profile := {"banked_rp": 500, "unlocked": [], "tower_use_counts": {"frost": 14}, "tower_kill_counts": {"frost": 149}}
	_check(Explorer.next_unlock_summary(profile).key == "bonus_gold_10", "fresh profile offers the cheapest usable upgrade")
	_check(Explorer.next_unlock_summary(profile, "shop").key == "start_archer", "starter path begins with Plasma")
	for catalog in [Progression.STARTING_TOWER_CHAIN, Progression.CONVENIENCE_UPGRADES, Progression.MAP_MODIFIERS]:
		for row in catalog:
			if row[0] not in ["start_choice", "unlock_geomancer"]:
				profile.unlocked.append(row[0])
	_check(Explorer.next_unlock_summary(profile).cost == 0, "reserved and play-earned rewards never advertised for purchase")
	var next := Mastery.nearest_variant(profile)
	_check(next.key == "frost_permafrost" and next.remaining == "1 more kill", "both mastery thresholds drive nearest reward")
	profile.unlocked_variants = [next.key]
	_check(Mastery.variant_goals(profile, "frost").is_empty(), "earned variants leave the goal list")

func _schedule() -> void:
	var week := Weekly.schedule("2026-12-28")
	_check(week == Weekly.schedule("2027-01-03"), "weekly operations stable across Sunday and the year boundary")
	_check(week != Weekly.schedule("2027-01-04"), "new Monday rotates the operation set")
	var before := Progression.get_profile().duplicate(true)
	var seeds := {}
	for record in week.missions:
		seeds[record.seed] = true
		_check(Progression.lab.queue(record, "Challenge"), "weekly snapshot accepted by the actual challenge queue")
		var gs := Progression.lab.take()
		_check(gs != null and gs.changes_left == 3 and gs.lives == 1 and gs.exercise == "Challenge", "weekly starts on challenge terms")
		if gs != null:
			_check(not Progression.store_checkpoint(gs) and Progression.record_run(gs, gs.map_id).rp == 0, "weekly awards no Shards or campaign checkpoint")
			gs.dispose()
	Progression.lab.reset()
	_check(seeds.size() == 3 and before == Progression.get_profile(), "three distinct weekly seeds leave the save unchanged")

func _story() -> void:
	var seen := {}
	var previous := ""
	for m in Story.all_missions():
		_check(m.previous_id == previous and m.goal_waves == GameState.Director.GOALS[m.mode], "ordered mission prerequisites and mode goal " + m.id)
		_check(not seen.has(m.transmission) and not seen.has(m.debrief) and not m.tactic.is_empty(), "unique dispatch and recovered log " + m.id)
		previous = m.id
		seen[m.transmission] = true
		seen[m.debrief] = true
	var profile := Progression.get_profile()
	profile.story_completed_missions = ["1-1", "1-2", "2-1", "2-2"]
	var screen := preload("res://scenes/StoryCampaignScreen.tscn").instantiate() as StoryCampaignScreen
	add_child(screen)
	await _settle()
	_check(screen._active_chapter == 2 and screen._progress_lbl.text == "4 / 11", "browser opens at first incomplete chapter")
	_controls(screen._tabs)
	var reveal: String = Story.all_missions()[4].debrief
	_check(not _contains(screen._list, reveal) and _contains(screen._list, "Clear 3-1"), "locked transmissions do not reveal future logs")
	profile.story_completed_missions.append("3-1")
	profile.story_rewarded_missions = profile.story_completed_missions.duplicate()
	screen._select_chapter(2)
	_check(_contains(screen._list, reveal) and _contains(screen._list, "Bonus claimed"), "clear reveals the source of the incident")
	screen.queue_free()
	await _settle()

func _deck() -> void:
	var deck := preload("res://scenes/CyberDeckScreen.tscn").instantiate() as CyberDeckScreen
	add_child(deck)
	await _settle()
	_controls(deck._tab_bar)
	_check(deck._find.visible and deck._target.key == "start_archer", "Deck Find targets a real starter")
	deck._show_tab("variants")
	deck._find.pressed.emit()
	await _settle()
	_check(deck._scroll.get_global_rect().intersects(deck._cards[deck._target.key].panel.get_global_rect()), "Find reveals the next variant")
	deck._tab_btns.links.pressed.emit()
	await _settle()
	var guide := deck._recipes
	_check(guide.is_visible_in_tree() and not deck._find.visible, "Links opens the pairing guide")
	_controls(guide.previous.get_parent() as Control)
	var count := 0
	for kind in Types.TOWER_TYPES_LIST:
		guide._show_defender(kind)
		count += guide.recipes.get_child_count()
	_check(count == 2 * ManaNetwork.SYNERGIES.size(), "all combat pairs accessible in both directions")
	var enabled := bool(Progression.get_run_config().mana_network_enabled)
	guide.toggle.pressed.emit()
	Progression.load_profile()
	_check(bool(Progression.get_run_config().mana_network_enabled) != enabled, "Links control persists for new runs")
	deck.queue_free()
	await _settle()

func _operations() -> void:
	var profile := Progression.get_profile()
	profile.tower_use_counts.frost = 7
	profile.tower_kill_counts.frost = 88
	profile.records = {"2/beginner/direct": 14}
	profile.run_history = [{"map_id": 2, "route": "2/beginner/direct", "waves": 11, "perfect": 8}]
	var lab := Progression.lab
	var wave := Progression.Snapshot.decode(lab.daily("2026-12-29"))
	lab.begin(wave)
	lab.finish(wave)
	wave.dispose()
	var city := preload("res://scenes/Operations.tscn").instantiate()
	add_child(city)
	await _settle()
	_controls(city.tabs)
	city._show_page(1)
	_check(_contains(city.sections[1], "3 waves short"), "records compare against the same route")
	_check(_contains(city.sections[1], "LAST WAVE"), "an in-session wave with a real boundary offers practice")
	city._show_page(3)
	_check(_contains(city.sections[3], "7 placements") and _contains(city.sections[3], "88 kills"), "mastery shows lifetime defender counters")
	city._show_page(2)
	await _settle()
	city._daily_code()
	var record := Code.parse(city.code.text, Progression)
	_check(not record.is_empty() and record.seed == city.daily.seed and record.wave == city.daily.wave, "daily code round-trips the live seed and wave")
	city.code.text = "invalid"
	city._import_code()
	_check(city.notice.visible and city.notice.text.contains("Invalid") and Progression.lab.pending.is_empty(), "invalid code cannot queue an exercise")
	city.queue_free()
	lab.reset()
	await _settle()

func _controls(row: Control) -> void:
	var viewport := get_viewport().get_visible_rect()
	for child in row.get_children():
		if child is Button:
			_check(child.size.y >= 48 and viewport.encloses(child.get_global_rect()), "touch target fits compact screen: " + child.text)

func _contains(parent: Node, text: String) -> bool:
	for child in parent.get_children():
		if child is Label and child.text.contains(text):
			return true
		if _contains(child, text):
			return true
	return false
