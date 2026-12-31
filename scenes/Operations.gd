extends Control

const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Network := preload("res://ui/widgets/CityNetwork.gd")
const Maps := preload("res://data/maps.gd")
const Types := preload("res://data/tower_types.gd")
const Explorer := preload("res://ui/MapExplorerData.gd")
const Mastery := preload("res://ui/DefenderProgress.gd")
const Deck := preload("res://ui/ArcanaDeck.gd")
const Weekly := preload("res://simulation/core/WeeklyOperations.gd")
const TITLES := ["City grid", "Records", "Challenges", "Mastery"]
var tabs := HBoxContainer.new()
var scroll := ScrollContainer.new()
var body := VBoxContainer.new()
var sections := []
var active := 0
var back := UI.button("Back",_back,"quiet",15)

func _ready() -> void:
	UI.city(self)
	add_child(tabs)
	tabs.add_child(back)
	for title in TITLES:
		var btn := UI.button(title,_show_page.bind(sections.size()),"nav",15)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(btn)
		var section := VBoxContainer.new()
		section.add_theme_constant_override("separation",10)
		body.add_child(section)
		sections.append(section)
	add_child(scroll)
	UI.list(scroll)
	scroll.follow_focus = true
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(body)
	_build_city(sections[0])
	_build_records(sections[1])
	_build_challenges(sections[2])
	_build_mastery(sections[3])
	FocusManager.setup_dpad_neighbors(tabs.get_children(), false)
	resized.connect(_arrange)
	_arrange()
	_show_page(0)
	tabs.get_child(1).grab_focus()

func _arrange() -> void:
	var area := Layout.centered_rect(size,Layout.top_margin(size,self),Layout.bottom_margin(size,self),970,self)
	tabs.position = area.position
	tabs.size = Vector2(area.size.x,48)
	scroll.position = area.position+Vector2(0,59)
	scroll.size = area.size-Vector2(0,59)
	for btn in tabs.get_children():
		btn.add_theme_font_size_override("font_size",12 if area.size.x<510 else 16)
	for i in TITLES.size():
		var btn: Button = tabs.get_child(i+1)
		btn.text = ["City","Runs","Trials","Mastery"][i] if area.size.x < 390 else TITLES[i]

func _show_page(i: int) -> void:
	active = i
	if i == 2 and _challenge_date != Time.get_date_string_from_system(true):
		_refresh_schedule()
	for n in sections.size():
		sections[n].visible = i == n
		UI.style(tabs.get_child(n+1),"selected" if n==i else "quiet",12 if size.x<550 else 16)
	scroll.scroll_vertical = 0

func _build_city(root: VBoxContainer) -> void:
	var grid := Network.new()
	root.add_child(UI.section("SELECT A DISTRICT   /   15   ·   30   ·   45   ·   60",UI.SUN))
	root.add_child(grid)
	var medals := 0
	var mastered := 0
	for i in Maps.MAPS.size():
		var score: Dictionary = grid.scores[i]
		var progress := Explorer.map_progress(Progression.get_profile(), i)
		medals += int(progress.earned_count)
		mastered += int(progress.mastered)
		var status := "Offline" if score.best == 0 else "Best %d" % score.best
		if score.saved > 0:
			status = "Mastered" if progress.mastered else "Online · %d/4" % progress.earned_count
		var btn := UI.button("%s\n%s" % [Maps.MAPS[i].name,status],_choose.bind(i),"on" if score.saved else "nav",14)
		grid.add_child(btn)
		grid.routes.append(btn)
	grid._arrange()
	root.add_child(UI.label("%d / %d medals   ·   %d / %d districts mastered" % [
		medals, Maps.MAPS.size() * Explorer.DIFFICULTY_ORDER.size(), mastered, Maps.MAPS.size()], 17, UI.MINT, true, true))
	root.add_child(UI.label("Win a chapter to restore its district. Clear all four difficulties for mastery. Select a district to plan your next medal.",15,UI.BODY,false,true))
	root.add_child(UI.section("FIRST DEPLOYMENT"))
	root.add_child(UI.label("Try Spiral. Drag a Rail Ballista toward the inner bends and watch the lane light up. Compare the same spot with Cryo. Pause to inspect targeting or undo a placement before starting the wave.",15,UI.ICE,false,true))

func _choose(i: int) -> void:
	Progression.focus_sector = i
	UI.go(self,"res://scenes/MapSelectScreen.tscn")

func _build_records(root: VBoxContainer) -> void:
	var profile := Progression.get_profile()
	var history: Array = profile.run_history.duplicate()
	history.reverse()
	_last_wave(root)
	if history.is_empty():
		root.add_child(UI.label("Finish a run to record your defense here.",16,UI.ICE,false,true))
	else:
		root.add_child(UI.section("RECENT RESULTS   /   %d" % history.size(), UI.SUN))
	for entry in history:
		var id := int(entry.get("map_id",-1))
		if id < 0 or id >= Maps.MAPS.size():
			continue
		var plate := PanelContainer.new()
		plate.focus_mode = FOCUS_ALL
		plate.add_theme_stylebox_override("panel",UI.plate(UI.SURFACE,UI.EDGE,1,12))
		root.add_child(plate)
		var card := VBoxContainer.new()
		plate.add_child(card)
		var label := "Victory" if entry.get("won",false) else ("Retired" if entry.get("abandoned",false) else "Breach")
		var route := str(entry.get("route","")).split("/")
		var mode := route[1].capitalize() if route.size()>1 else "Campaign"
		if "endless" in route:
			mode += " · Endless"
		if "continued" in route:
			mode += " · Continued"
		card.add_child(UI.label("%s   /   %s   ·   %s" % [Maps.MAPS[id].name,mode,label],17,UI.SUN,true,true))
		card.add_child(UI.label("%d cleared   ·   %d perfect   ·   +%d Shards   ·   #%s" % [entry.get("waves",0),entry.get("perfect",0),entry.get("rp_earned",0),entry.get("seed","—")],14,UI.BODY,false,true))
		var best := int(profile.get("records", {}).get(entry.get("route", ""), 0))
		if best > 0 and best >= int(entry.get("waves", 0)):
			var behind := best - int(entry.get("waves", 0))
			var note := "Matched" if behind == 0 else "%d wave%s short" % [behind, "" if behind == 1 else "s"]
			card.add_child(UI.label("Route best   /   %d waves   ·   %s" % [best, note], 14, UI.MINT, true, true))
		var lineup := PackedStringArray()
		if entry.get("lineup") is Dictionary:
			for key in entry.lineup:
				if Types.TOWER_TYPES.has(key):
					lineup.append("%s ×%d" % [Types.TOWER_TYPES[key].name,entry.lineup[key]])
		if not lineup.is_empty():
			card.add_child(UI.label("  ·  ".join(lineup),14,UI.ICE,false,true))
		var choose := UI.button("Revisit " + str(Maps.MAPS[id].name), _choose.bind(id), "nav", 14)
		choose.accessibility_name = "Choose difficulty and modifiers on " + str(Maps.MAPS[id].name)
		card.add_child(choose)

func _last_wave(root: VBoxContainer) -> void:
	# Unlike the historical lineup, the lab keeps a real restorable snapshot.
	var lab := Progression.lab
	if lab.outcome.is_empty():
		return
	var result := lab.outcome
	var kind := str(result.kind)
	var attempt := lab.boundary if kind.is_empty() else lab.origin
	if attempt.is_empty() or attempt.map != result.map or attempt.wave != result.wave or str(attempt.seed) != str(result.seed):
		return
	if kind.is_empty():
		kind = "Practice"
	root.add_child(UI.section("LAST WAVE   /   THIS SESSION", UI.MINT))
	root.add_child(UI.label("%s  ·  Wave %d  ·  %s  ·  %d kills  ·  %d leaks" % [
		Maps.MAPS[result.map].name, result.wave, "Held" if result.cleared else "Breach",
		result.kills, result.leaks.size()], 16, UI.ICE, true, true))
	var retry := UI.button("Practice last wave" if kind == "Practice" else "Retry " + kind,
		_launch.bind(attempt, kind), "nav", 15)
	root.add_child(retry)
	root.add_child(UI.label("Try a new plan from the same starting position. Campaign progress stays unchanged.", 14, UI.BODY, false, true))

func _build_mastery(root: VBoxContainer) -> void:
	var profile := Progression.get_profile()
	var best := Mastery.nearest_variant(profile)
	var equipped := 0
	var earned := 0
	for variant in Progression.TOWER_VARIANTS:
		earned += int(variant.variant_key in profile.unlocked_variants)
		equipped += int(variant.variant_key == profile.active_variants.get(variant.tower_type, ""))
	root.add_child(UI.section("DEFENDER MASTERY   /   %d OF %d VARIANTS   ·   %d EQUIPPED" % [
		earned, Progression.TOWER_VARIANTS.size(), equipped], UI.SUN))
	if not best.is_empty():
		root.add_child(UI.label("Next   /   %s   ·   %s   ·   %s" % [
			best.label, best.tower, best.remaining], 15, UI.MINT, true, true))
	root.add_child(UI.button("View variants in Cyber-Deck", _variants, "nav", 15))
	var roster := Types.TOWER_TYPES_LIST.duplicate()
	roster.sort_custom(func(a, b): return int(profile.tower_use_counts.get(a, 0)) > int(profile.tower_use_counts.get(b, 0)))
	for kind in roster:
		var uses := int(profile.tower_use_counts.get(kind, 0))
		var kills := int(profile.tower_kill_counts.get(kind, 0))
		var plate := PanelContainer.new()
		plate.focus_mode = FOCUS_ALL
		plate.mouse_filter = MOUSE_FILTER_PASS
		plate.add_theme_stylebox_override("panel", UI.plate(UI.SURFACE, UI.EDGE, 1, 10))
		root.add_child(plate)
		var row := HBoxContainer.new()
		plate.add_child(row)
		var icon := Deck.tower_icon(kind)
		icon.custom_minimum_size = Vector2(56, 54)
		row.add_child(icon)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(copy)
		var title := "%s   /   %d placements   ·   %d kills" % [Types.TOWER_TYPES[kind].name, uses, kills]
		plate.accessibility_name = title
		copy.add_child(UI.label(title, 15, UI.ICE, true, true))
		for variant in Progression.TOWER_VARIANTS:
			if variant.tower_type == kind and variant.variant_key in profile.unlocked_variants:
				var active_variant: bool = variant.variant_key == profile.active_variants.get(kind, "")
				copy.add_child(UI.label("%s   ·   %s" % [variant.label, "Equipped" if active_variant else "Earned"], 14, UI.MINT, true, true))
		for goal in Mastery.variant_goals(profile, kind):
			copy.add_child(UI.label("%s   ·   %s" % [goal.label, goal.remaining], 14, UI.BODY, false, true))
		if kind in Types.TECH_TYPES_LIST:
			var partners := PackedStringArray()
			for other in Types.TOWER_TYPES_LIST:
				if not ManaNetwork.describe_pair(kind, other).is_empty():
					partners.append(Types.TOWER_TYPES[other].name)
			var links := "Links with every other defender" if partners.size() == roster.size() - 1 else "Link with " + " or ".join(partners)
			copy.add_child(UI.label(links, 14, UI.CYAN, false, true))

func _variants() -> void:
	CyberDeckScreen.open_variants(self)

const Code := preload("res://simulation/core/ChallengeCode.gd")
var code := LineEdit.new()
var notice := UI.label("",15,UI.ROSE,true,true)
var daily: Dictionary
var weekly: Dictionary
var _challenge_date := ""
var _schedule := VBoxContainer.new()
var _arena := OptionButton.new()
var _encounter := OptionButton.new()
var _connections := CheckButton.new()

func _build_challenges(root: VBoxContainer) -> void:
	_schedule.add_theme_constant_override("separation", 8)
	root.add_child(_schedule)
	root.add_child(UI.section("DEFENSE SANDBOX", UI.MINT))
	root.add_child(UI.label("One Expert wave, 50,000 Credits and unlimited moves. No rewards or checkpoint changes.", 15, UI.BODY, false, true))
	var setup := HBoxContainer.new()
	root.add_child(setup)
	for district in Maps.MAPS:
		_arena.add_item(district.name, district.id)
	for wave in range(1, 61):
		var featured: String = GameState.Director.FEATURE[wave-1]
		_encounter.add_item("W%d   /   %s" % [wave, GameState.Director.ROSTER[featured][0]], wave)
	for picker in [_arena, _encounter]:
		picker.fit_to_longest_item = false
		picker.clip_text = true
		picker.custom_minimum_size = Vector2(0, 50)
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.style(picker, "nav", 15)
		setup.add_child(picker)
	_arena.select(2)
	_encounter.select(4)
	_arena.accessibility_name = "Sandbox district"
	_encounter.accessibility_name = "Sandbox wave and featured threat"
	_connections.text = "Mana Network"
	_connections.button_pressed = true
	_connections.custom_minimum_size.y = 50
	_connections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var play := HBoxContainer.new()
	root.add_child(play)
	play.add_child(_connections)
	play.add_child(UI.button("Test defense", _sandbox, "gold", 15))
	root.add_child(UI.section("RESCUE A SHARED DEFENSE"))
	code.placeholder_text = "Paste an MN1 challenge code"
	code.custom_minimum_size.y = 48
	code.max_length = Code.MAX_LENGTH+1
	code.virtual_keyboard_enabled = true
	code.accessibility_name = "Shared challenge code"
	root.add_child(code)
	root.add_child(UI.button("Load challenge", _import_code))
	notice.visible = false
	root.add_child(notice)

func _sandbox() -> void:
	_launch(Progression.lab.sandbox(_arena.get_selected_id(), _encounter.get_selected_id(), _connections.button_pressed), "Sandbox")

func _refresh_schedule() -> void:
	for child in _schedule.get_children():
		_schedule.remove_child(child)
		child.queue_free()
	_challenge_date = Time.get_date_string_from_system(true)
	daily = Progression.lab.daily(_challenge_date)
	weekly = Weekly.schedule(_challenge_date)
	_schedule.add_child(UI.section("DAILY BREACH   /   " + _challenge_date + " UTC", UI.SUN))
	_schedule.add_child(UI.label("%s  ·  Wave %d  ·  1 Integrity  ·  Seed %s" % [
		Maps.MAPS[daily.map].name, daily.wave, daily.seed], 18, UI.ICE, true, true))
	_schedule.add_child(UI.label("Everyone gets the same equipment and three moves. Placing, upgrading, selling or changing targets costs one move. Undo refunds a fresh placement.", 14, UI.BODY, false, true))
	var actions := HBoxContainer.new()
	_schedule.add_child(actions)
	var launch := UI.button("Start daily", _launch.bind(daily, "Daily"), "gold")
	launch.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(launch)
	var share := UI.button("Get daily code", _daily_code, "nav")
	share.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(share)
	_schedule.add_child(UI.label("One wave per trial. No Shards or changes to your campaign checkpoint.", 14, UI.MINT, false, true))
	_schedule.add_child(UI.section("WEEKLY OPERATIONS   /   %s   –   %s" % [weekly.start, weekly.end], UI.SUN))
	_schedule.add_child(UI.label("Rescue three distress calls from last week. Each starts with 1 Integrity and three moves. A new trio arrives Monday at 00:00 UTC.", 14, UI.BODY, false, true))
	for i in weekly.missions.size():
		var mission: Dictionary = weekly.missions[i]
		var heading := "%02d   /   %s   ·   Wave %d   ·   Seed %s" % [
			i+1, Maps.MAPS[mission.map].name, mission.wave, mission.seed]
		var play := UI.button(heading, _launch.bind(mission, "Challenge"), "nav", 15)
		play.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		play.accessibility_name = "Play weekly operation " + heading
		_schedule.add_child(play)
		_schedule.add_child(UI.label(Explorer.MAP_RECOMMEND_REASON[mission.map], 14, UI.DIM, false, true))

func _daily_code() -> void:
	if _challenge_date != Time.get_date_string_from_system(true):
		_refresh_schedule()
	var exported := Code.export_code(daily)
	if exported.is_empty():
		_message("Could not create a challenge code for this breach.")
		return
	code.text = exported
	code.grab_focus()
	code.select_all()
	_message("Daily code selected. Copy it to share the same wave.", false)

func _message(text: String, failed := true) -> void:
	if active != 2:
		_show_page(2)
	notice.visible = true
	notice.text = text
	notice.add_theme_color_override("font_color", UI.ROSE if failed else UI.MINT)
	scroll.ensure_control_visible.call_deferred(notice)

func _import_code() -> void:
	var record := Code.parse(code.text,Progression)
	if record.is_empty():
		_message("Invalid or incompatible challenge. Copy the entire code.")
		return
	_launch(record,"Challenge")

func _launch(record: Dictionary, kind: String) -> void:
	if has_meta("leaving"):
		return
	if active == 2 and _challenge_date != Time.get_date_string_from_system(true) and (record == daily or record in weekly.missions):
		_refresh_schedule()
		_message("The UTC date changed. Choose a trial from the new schedule.", false)
		return
	if Progression.has_pending_run():
		_message("Retry your unsaved run first from the main menu.")
	elif Progression.lab.queue(record,kind):
		UI.go(self,"res://scenes/GameScreen.tscn")
	else:
		_message("Unable to restore this exercise.")

func _back() -> void:
	UI.go(self,"res://scenes/MenuScreen.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
